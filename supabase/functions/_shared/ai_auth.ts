import { createClient, type SupabaseClient, type User } from "@supabase/supabase-js";

export const corsHeaders: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

export const PRO_CACHE_TTL_MS = 15 * 60 * 1000; // 15 minutes

export interface AiAuthContext {
  supabaseAdmin: SupabaseClient;
  user: User;
  isAnonymous: boolean;
  countryCode: string;
  geminiApiKey: string;
}

export function jsonResponse(body: Record<string, unknown>, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

export function parseIntEnv(name: string, fallback: number, min = 0): number {
  const raw = Deno.env.get(name);
  if (!raw) return fallback;
  const parsed = Number.parseInt(raw.trim(), 10);
  if (!Number.isFinite(parsed) || parsed < min) return fallback;
  return parsed;
}

/**
 * Verifies required Supabase & Gemini env vars and authenticates the caller's JWT.
 * Returns either a ready AiAuthContext or an HTTP error Response.
 */
export async function requireAiAuthContext(
  req: Request,
  functionName: string,
): Promise<{ ctx: AiAuthContext } | { response: Response }> {
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const geminiApiKey = Deno.env.get("GEMINI_API_KEY");

  if (!supabaseUrl || !supabaseAnonKey || !serviceRoleKey || !geminiApiKey) {
    console.error(`Missing required environment variables for ${functionName}`);
    return { response: jsonResponse({ error: "Server misconfigured" }, 500) };
  }

  const authHeader = req.headers.get("Authorization");
  if (!authHeader) {
    return { response: jsonResponse({ error: "Missing authorization header" }, 401) };
  }

  const supabaseUser = createClient(supabaseUrl, supabaseAnonKey, {
    global: { headers: { Authorization: authHeader } },
  });
  const { data: userData, error: userError } = await supabaseUser.auth.getUser();
  if (userError || !userData?.user) {
    return { response: jsonResponse({ error: "Unauthorized" }, 401) };
  }

  const user = userData.user;
  const isAnonymous = Boolean(user.is_anonymous);
  const countryCode = (req.headers.get("cf-ipcountry") ?? "UNKNOWN").toUpperCase();
  const supabaseAdmin = createClient(supabaseUrl, serviceRoleKey);

  return {
    ctx: {
      supabaseAdmin,
      user,
      isAnonymous,
      countryCode,
      geminiApiKey,
    },
  };
}

/**
 * Validates RevenueCat "WristCheck Pro" entitlement server-side with a short DB cache.
 */
export async function checkIsProServerSide(
  supabaseAdmin: SupabaseClient,
  userId: string,
  isAnonymous: boolean,
  rcAppUserIdFromClient: string | undefined,
): Promise<{ isPro: boolean }> {
  const revenueCatSecret = Deno.env.get("REVENUECAT_SECRET_KEY");
  const entitlementId = Deno.env.get("REVENUECAT_ENTITLEMENT_ID") ?? "WristCheck Pro";

  if (!revenueCatSecret) {
    return { isPro: false };
  }

  // Signed-in accounts MUST verify against their JWT user_id; anonymous sessions may pass their RC anonymous ID.
  const subscriberId = !isAnonymous
    ? userId
    : rcAppUserIdFromClient?.trim() || "";

  if (!subscriberId) {
    return { isPro: false };
  }

  // Check short-lived cache first
  const { data: cached } = await supabaseAdmin
    .from("ai_pro_status_cache")
    .select("is_pro, checked_at, rc_app_user_id")
    .eq("user_id", userId)
    .maybeSingle();

  if (cached?.checked_at && cached?.rc_app_user_id === subscriberId) {
    const ageMs = Date.now() - new Date(cached.checked_at).getTime();
    if (ageMs >= 0 && ageMs < PRO_CACHE_TTL_MS) {
      return { isPro: Boolean(cached.is_pro) };
    }
  }

  // Query RevenueCat REST API
  try {
    const rcRes = await fetch(
      `https://api.revenuecat.com/v1/subscribers/${encodeURIComponent(subscriberId)}`,
      {
        headers: {
          Authorization: `Bearer ${revenueCatSecret}`,
          Accept: "application/json",
        },
      },
    );

    let isPro = false;
    if (rcRes.ok) {
      const rcJson = await rcRes.json();
      const entitlement = rcJson?.subscriber?.entitlements?.[entitlementId];
      if (entitlement) {
        if (entitlement.expires_date === null || entitlement.expires_date === undefined) {
          isPro = true;
        } else {
          isPro = new Date(entitlement.expires_date).getTime() > Date.now();
        }
      }
    } else if (rcRes.status !== 404) {
      console.warn("RevenueCat API non-OK status:", rcRes.status);
    }

    await supabaseAdmin.from("ai_pro_status_cache").upsert({
      user_id: userId,
      rc_app_user_id: subscriberId,
      is_pro: isPro,
      checked_at: new Date().toISOString(),
    });

    return { isPro };
  } catch (err) {
    console.error("RevenueCat validation error:", err);
    return { isPro: false };
  }
}

/**
 * Enforces a rolling 24-hour fair-use cap for Pro users using ai_lookup_logs.
 */
export async function enforceProDailyLimit(
  supabaseAdmin: SupabaseClient,
  userId: string,
  defaultLimit = 50,
  envVarName = "PRO_DAILY_LIMIT",
): Promise<Response | null> {
  const proDailyLimit = parseIntEnv(envVarName, defaultLimit, 1);
  const since = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();
  const { count } = await supabaseAdmin
    .from("ai_lookup_logs")
    .select("id", { count: "exact", head: true })
    .eq("user_id", userId)
    .gte("created_at", since);

  if ((count ?? 0) >= proDailyLimit) {
    return jsonResponse({ error: "daily_limit_reached" }, 429);
  }
  return null;
}

/**
 * Reads a user's current AI credit wallet balance (returns 0 if no wallet exists yet).
 */
export async function getCreditBalance(
  supabaseAdmin: SupabaseClient,
  userId: string,
): Promise<number> {
  const { data: wallet } = await supabaseAdmin
    .from("ai_credit_wallets")
    .select("balance")
    .eq("user_id", userId)
    .maybeSingle();

  return typeof wallet?.balance === "number" ? wallet.balance : 0;
}

/**
 * Atomically debits credits using the consume_ai_credit RPC.
 */
export async function consumeAiCredits(
  supabaseAdmin: SupabaseClient,
  userId: string,
  cost: number,
): Promise<
  | { ok: true; remainingCredits: number }
  | { ok: false; response: Response }
> {
  const { data: debitData, error: debitError } = await supabaseAdmin.rpc(
    "consume_ai_credit",
    { p_user_id: userId, p_cost: cost },
  );
  const debitRes = Array.isArray(debitData) ? debitData[0] : debitData;
  if (debitError || !debitRes?.success) {
    return {
      ok: false,
      response: jsonResponse(
        {
          error: "insufficient_credits",
          requiredCredits: cost,
          balance: debitRes?.remaining_balance ?? 0,
        },
        402,
      ),
    };
  }
  return { ok: true, remainingCredits: debitRes.remaining_balance };
}
