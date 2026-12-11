import {
  checkIsProServerSide,
  consumeAiCredits,
  corsHeaders,
  enforceProDailyLimit,
  getCreditBalance,
  jsonResponse,
  parseIntEnv,
  requireAiAuthContext,
} from "../_shared/ai_auth.ts";

const MAX_PAYLOAD_BYTES = 24_576; // 24 KB hard ceiling on consolidated summary JSON
const MONTHLY_KEY_RE = /^(\d{4})-(0[1-9]|1[0-2])$/;
const ANNUAL_KEY_RE = /^(\d{4})$/;
const LOCALE_RE = /^[a-z]{2}([_-][A-Za-z]{2})?$/;
const HASH_RE = /^[a-f0-9]{16,128}$/i;

const LOCALE_LANGUAGE_NAMES: Record<string, string> = {
  en: "English",
  fr: "French",
  de: "German",
  es: "Spanish",
  it: "Italian",
  cs: "Czech",
  pl: "Polish",
  pt: "Portuguese",
  pt_BR: "Brazilian Portuguese",
  ru: "Russian",
};

type RecapPeriodType = "monthly" | "annually";

interface RecapInsightRequest {
  periodType?: string;
  periodKey?: string;
  locale?: string;
  inputHash?: string;
  forceRefresh?: boolean;
  rcAppUserId?: string;
  summaryData?: Record<string, unknown>;
}

interface RecapInsightPayload {
  headline: string;
  summary: string;
  highlights: string[];
  unwornSpotlight: string | null;
  rotationTip: string | null;
}

interface CachedInsightRow {
  input_hash: string;
  insight_json: RecapInsightPayload;
  regen_count: number;
  created_at: string;
  updated_at: string;
}

function normalizeLocale(raw: unknown): string {
  if (typeof raw !== "string") return "en";
  const trimmed = raw.trim().replace("-", "_");
  if (!LOCALE_RE.test(trimmed)) return "en";
  const parts = trimmed.split("_");
  if (parts.length === 2) {
    return `${parts[0].toLowerCase()}_${parts[1].toUpperCase()}`;
  }
  return parts[0].toLowerCase();
}

function getLanguageName(locale: string): string {
  if (LOCALE_LANGUAGE_NAMES[locale]) return LOCALE_LANGUAGE_NAMES[locale];
  const base = locale.split("_")[0];
  return LOCALE_LANGUAGE_NAMES[base] ?? "English";
}

function daysInMonthUtc(year: number, month1Based: number): number {
  return new Date(Date.UTC(year, month1Based, 0)).getUTCDate();
}

/**
 * Allows generating for any completed period OR on the final day of the period,
 * using UTC+14 tolerance so users in easternmost local timezones are never blocked on the final day.
 */
function isPeriodEligibleServerSide(
  periodType: RecapPeriodType,
  periodKey: string,
  nowMs = Date.now(),
): boolean {
  const maxLocalNow = new Date(nowMs + 14 * 60 * 60 * 1000);
  const maxYear = maxLocalNow.getUTCFullYear();
  const maxMonth = maxLocalNow.getUTCMonth() + 1;
  const maxDay = maxLocalNow.getUTCDate();

  if (periodType === "monthly") {
    const match = MONTHLY_KEY_RE.exec(periodKey);
    if (!match) return false;
    const year = Number.parseInt(match[1], 10);
    const month = Number.parseInt(match[2], 10);
    if (year < 1900 || year > maxYear) return false;
    if (year < maxYear) return true;
    if (month < maxMonth) return true;
    if (month > maxMonth) return false;
    return maxDay >= daysInMonthUtc(year, month);
  }

  const match = ANNUAL_KEY_RE.exec(periodKey);
  if (!match) return false;
  const year = Number.parseInt(match[1], 10);
  if (year < 1900 || year > maxYear) return false;
  if (year < maxYear) return true;
  return maxMonth === 12 && maxDay === 31;
}

function getPreviousPeriodKey(
  periodType: RecapPeriodType,
  periodKey: string,
): string | null {
  if (periodType === "monthly") {
    const match = MONTHLY_KEY_RE.exec(periodKey);
    if (!match) return null;
    const year = Number.parseInt(match[1], 10);
    const month = Number.parseInt(match[2], 10);
    if (month === 1) {
      return `${year - 1}-12`;
    }
    return `${year}-${String(month - 1).padStart(2, "0")}`;
  }

  const match = ANNUAL_KEY_RE.exec(periodKey);
  if (!match) return null;
  const year = Number.parseInt(match[1], 10);
  return String(year - 1);
}

function cleanText(value: unknown, maxLen: number): string | null {
  if (typeof value !== "string") return null;
  const trimmed = value.trim().replace(/\s+/g, " ");
  if (!trimmed) return null;
  return trimmed.slice(0, maxLen);
}

function sanitizeInsight(raw: Record<string, unknown>): RecapInsightPayload | null {
  const headline = cleanText(raw.headline, 120);
  const summary = cleanText(raw.summary, 600);
  if (!headline || !summary) return null;

  const rawHighlights = Array.isArray(raw.highlights) ? raw.highlights : [];
  const highlights = rawHighlights
    .map((item) => cleanText(item, 220))
    .filter((item): item is string => item !== null)
    .slice(0, 4);

  if (highlights.length === 0) return null;

  return {
    headline,
    summary,
    highlights,
    unwornSpotlight: cleanText(raw.unwornSpotlight, 280),
    rotationTip: cleanText(raw.rotationTip, 220),
  };
}

function buildRecapGeminiSchema() {
  return {
    type: "OBJECT",
    properties: {
      headline: {
        type: "STRING",
        description: "A punchy, playful watch-collector headline for the period (max 10 words).",
      },
      summary: {
        type: "STRING",
        description:
          "2 to 3 friendly, engaging sentences capturing the story of the user's watch rotation this period, grounded in exact numbers.",
      },
      highlights: {
        type: "ARRAY",
        description:
          "3 to 4 crisp bullet takeaways citing specific watches, streaks, brand/category shifts, weekend vs weekday habits, or multi-month/YoY evolution.",
        items: { type: "STRING" },
      },
      unwornSpotlight: {
        type: "STRING",
        nullable: true,
        description:
          "Optional 1-2 sentence playful nudge highlighting a neglected 'In Collection' watch strictly from summaryData.unwornWatches (with last-worn context). Never spotlight or suggest wearing 'On Loan', 'Sold', or any watch not listed in unwornWatches. Null if unwornWatches is empty or nothing noteworthy.",
      },
      rotationTip: {
        type: "STRING",
        nullable: true,
        description:
          "Optional single-sentence friendly, actionable rotation suggestion for the next period based on 'In Collection' watches. Never suggest wearing 'On Loan' or 'Sold' watches. Null if not needed.",
      },
    },
    required: ["headline", "summary", "highlights"],
  };
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  const authResult = await requireAiAuthContext(req, "watch-ai-recap-insight");
  if ("response" in authResult) {
    return authResult.response;
  }
  const { supabaseAdmin, user, isAnonymous, countryCode, geminiApiKey } = authResult.ctx;

  let body: RecapInsightRequest;
  try {
    body = (await req.json()) as RecapInsightRequest;
  } catch {
    return jsonResponse({ error: "Invalid JSON body" }, 400);
  }

  const periodTypeRaw = body.periodType?.trim();
  if (periodTypeRaw !== "monthly" && periodTypeRaw !== "annually") {
    return jsonResponse({ error: "periodType must be 'monthly' or 'annually'" }, 400);
  }
  const periodType: RecapPeriodType = periodTypeRaw;

  const periodKey = body.periodKey?.trim() ?? "";
  const keyValid =
    periodType === "monthly" ? MONTHLY_KEY_RE.test(periodKey) : ANNUAL_KEY_RE.test(periodKey);
  if (!keyValid) {
    return jsonResponse({ error: "Invalid periodKey format" }, 400);
  }

  if (!isPeriodEligibleServerSide(periodType, periodKey)) {
    return jsonResponse({ error: "period_not_eligible" }, 400);
  }

  const locale = normalizeLocale(body.locale);
  const inputHash = body.inputHash?.trim().toLowerCase() ?? "";
  if (!HASH_RE.test(inputHash)) {
    return jsonResponse({ error: "Invalid inputHash" }, 400);
  }

  const forceRefresh = Boolean(body.forceRefresh);
  const summaryData = body.summaryData;
  if (!summaryData || typeof summaryData !== "object" || Array.isArray(summaryData)) {
    return jsonResponse({ error: "Missing summaryData object" }, 400);
  }

  const serializedSummary = JSON.stringify(summaryData);
  const payloadBytes = new TextEncoder().encode(serializedSummary).length;
  if (payloadBytes > MAX_PAYLOAD_BYTES) {
    return jsonResponse({ error: "Summary payload too large" }, 413);
  }

  const minWears =
    periodType === "monthly"
      ? parseIntEnv("RECAP_MIN_WEARS_MONTHLY", 3, 1)
      : parseIntEnv("RECAP_MIN_WEARS_ANNUAL", 10, 1);

  const totalWears =
    typeof summaryData.totalWears === "number" && Number.isFinite(summaryData.totalWears)
      ? summaryData.totalWears
      : 0;
  if (totalWears < minWears) {
    return jsonResponse({ error: "insufficient_wear_data", minWears }, 400);
  }

  const mode = periodType === "monthly" ? "recap_monthly" : "recap_annual";

  // 1. Validate Pro status server-side
  const { isPro } = await checkIsProServerSide(
    supabaseAdmin,
    user.id,
    isAnonymous,
    body.rcAppUserId,
  );

  // 2. Check existing server cache row first
  const { data: existingRow } = await supabaseAdmin
    .from("ai_recap_insights")
    .select("input_hash, insight_json, regen_count, created_at, updated_at")
    .eq("user_id", user.id)
    .eq("period_type", periodType)
    .eq("period_key", periodKey)
    .eq("locale", locale)
    .maybeSingle<CachedInsightRow>();

  if (existingRow) {
    const hashMatches = existingRow.input_hash.toLowerCase() === inputHash;

    // Never regenerate or bill when consolidated input_hash is unchanged
    if (hashMatches) {
      return jsonResponse({
        insight: existingRow.insight_json,
        inputHash: existingRow.input_hash,
        generatedAt: existingRow.updated_at,
        regenCount: existingRow.regen_count,
        remainingCredits: null,
        costCharged: 0,
        cacheHit: true,
        dataChanged: false,
        isPro,
      });
    }

    // Input hash changed, but caller did not explicitly request refresh -> return cached copy & flag dataChanged
    if (!forceRefresh) {
      return jsonResponse({
        insight: existingRow.insight_json,
        inputHash: existingRow.input_hash,
        generatedAt: existingRow.updated_at,
        regenCount: existingRow.regen_count,
        remainingCredits: null,
        costCharged: 0,
        cacheHit: true,
        dataChanged: true,
        isPro,
      });
    }

    // Explicit refresh requested after data change -> enforce max regens & cooldown
    const maxRegens = parseIntEnv("RECAP_MAX_REGENS_PER_PERIOD", 3, 1);
    if (existingRow.regen_count >= maxRegens) {
      return jsonResponse(
        {
          error: "regen_limit_reached",
          maxRegens,
          regenCount: existingRow.regen_count,
        },
        429,
      );
    }

    const cooldownMs = isPro
      ? parseIntEnv("RECAP_PRO_REGEN_COOLDOWN_HOURS", 24, 0) * 60 * 60 * 1000
      : parseIntEnv("RECAP_NON_PRO_REGEN_COOLDOWN_MINUTES", 5, 0) * 60 * 1000;

    const elapsedMs = Date.now() - new Date(existingRow.updated_at).getTime();
    if (cooldownMs > 0 && elapsedMs >= 0 && elapsedMs < cooldownMs) {
      return jsonResponse(
        {
          error: "regen_cooldown_active",
          retryAfterSeconds: Math.ceil((cooldownMs - elapsedMs) / 1000),
        },
        429,
      );
    }
  }

  // 3. Enforce Pro daily cap OR free-user credit balance pre-check
  const requiredCost = isPro
    ? 0
    : periodType === "monthly"
      ? parseIntEnv("RECAP_MONTHLY_COST", 1, 0)
      : parseIntEnv("RECAP_ANNUAL_COST", 1, 0);

  if (isPro) {
    const limitResp = await enforceProDailyLimit(supabaseAdmin, user.id, 50, "PRO_DAILY_LIMIT");
    if (limitResp) return limitResp;
  } else if (requiredCost > 0) {
    const currentBalance = await getCreditBalance(supabaseAdmin, user.id);
    if (currentBalance < requiredCost) {
      return jsonResponse(
        {
          error: "insufficient_credits",
          requiredCredits: requiredCost,
          balance: currentBalance,
        },
        402,
      );
    }
  }

  // 4. Optional 1-row continuity lookup of previous period's headline & rotationTip
  // Excluded from inputHash so regenerating an older month never invalidates a newer month.
  let previousContinuity: { previousPeriodKey: string; previousHeadline?: string; previousRotationTip?: string } | null = null;
  const prevKey = getPreviousPeriodKey(periodType, periodKey);
  if (prevKey) {
    const { data: prevRow } = await supabaseAdmin
      .from("ai_recap_insights")
      .select("insight_json")
      .eq("user_id", user.id)
      .eq("period_type", periodType)
      .eq("period_key", prevKey)
      .eq("locale", locale)
      .maybeSingle<{ insight_json: Record<string, unknown> }>();

    if (prevRow?.insight_json) {
      const prevHeadline = cleanText(prevRow.insight_json.headline, 120);
      const prevTip = cleanText(prevRow.insight_json.rotationTip, 200);
      if (prevHeadline || prevTip) {
        previousContinuity = {
          previousPeriodKey: prevKey,
          ...(prevHeadline ? { previousHeadline: prevHeadline } : {}),
          ...(prevTip ? { previousRotationTip: prevTip } : {}),
        };
      }
    }
  }

  // 5. Call Gemini 3.5 Flash-Lite with Structured Output
  const geminiModel = Deno.env.get("GEMINI_INSIGHT_MODEL") ?? "gemini-3.5-flash-lite";
  const languageName = getLanguageName(locale);

  const systemPrompt = [
    "You are WristTrack's friendly, enthusiastic horology companion writing a personalised watch-wearing recap for a collector.",
    "Tone: warm, playful, enthusiast-focused, and genuinely insightful — celebrate interesting patterns without sounding dry or robotic.",
    `Language: write every output field strictly in ${languageName} (locale: ${locale}). Keep watch manufacturer and model names verbatim.`,
    "Accuracy rules: ONLY reference watches, counts, percentages, streaks, statuses, dates, and trends explicitly present in the JSON data. Never invent specs, prices, dates, or watches.",
    "Completeness rules: if categoriesComplete, coloursComplete, or statusComplete is false, do not scold the user or draw sweeping conclusions from missing tags.",
    "Highlight interesting stories when present: dominant daily drivers, longest wear streaks, multi-month evolution or YoY shifts, comeback watches, honeymoon phases for newly purchased pieces, farewell wears for sold watches, and weekday vs weekend habits.",
    "Status rules: 'On Loan' is ambiguous across collectors (it may mean a watch loaned to the user or lent out to someone else). Never assume loan direction or ownership of 'On Loan' watches, and NEVER include 'On Loan' or 'Sold' watches in unwornSpotlight or recommend wearing them in rotationTip. Keep unwornSpotlight strictly to 'In Collection' watches present in summaryData.unwornWatches (or null if none).",
    "If previousPeriodContinuity is provided, avoid repeating the previous headline's phrasing, and if the user clearly followed (or playfully ignored!) the previousRotationTip, give a quick nod to it.",
    "Keep every field tight and punchy so it reads great inside a mobile summary banner.",
  ].join(" ");

  const promptPayload: Record<string, unknown> = {
    periodType,
    periodKey,
    summaryData,
    ...(previousContinuity ? { previousPeriodContinuity: previousContinuity } : {}),
  };

  let geminiJson: Record<string, unknown>;
  try {
    const geminiRes = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(geminiModel)}:generateContent`,
      {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "x-goog-api-key": geminiApiKey,
        },
        body: JSON.stringify({
          systemInstruction: {
            parts: [{ text: systemPrompt }],
          },
          contents: [
            {
              role: "user",
              parts: [
                {
                  text: `Generate a structured WristRecap AI insight from this consolidated wear summary:\n${JSON.stringify(promptPayload)}`,
                },
              ],
            },
          ],
          generationConfig: {
            responseMimeType: "application/json",
            responseSchema: buildRecapGeminiSchema(),
            maxOutputTokens: 600,
            thinkingConfig: {
              thinkingLevel: "minimal",
            },
          },
        }),
      },
    );

    if (!geminiRes.ok) {
      const errText = await geminiRes.text();
      console.error("Gemini recap API error:", geminiRes.status, errText);
      await supabaseAdmin.from("ai_lookup_logs").insert({
        user_id: user.id,
        mode,
        country_code: countryCode,
        cache_hit: false,
        is_pro: isPro,
        credits_charged: 0,
        status: `gemini_http_${geminiRes.status}`,
        error_detail: errText.slice(0, 500),
      });
      return jsonResponse({ error: "AI recap service temporarily unavailable" }, 502);
    }

    geminiJson = (await geminiRes.json()) as Record<string, unknown>;
  } catch (err) {
    console.error("Gemini recap fetch exception:", err);
    await supabaseAdmin.from("ai_lookup_logs").insert({
      user_id: user.id,
      mode,
      country_code: countryCode,
      cache_hit: false,
      is_pro: isPro,
      credits_charged: 0,
      status: "gemini_network_error",
      error_detail: String(err).slice(0, 500),
    });
    return jsonResponse({ error: "AI recap request failed" }, 502);
  }

  const usageMetadata = (geminiJson.usageMetadata ?? {}) as Record<string, unknown>;
  const inputTokens =
    typeof usageMetadata.promptTokenCount === "number" ? usageMetadata.promptTokenCount : 0;
  const outputTokens =
    typeof usageMetadata.candidatesTokenCount === "number"
      ? usageMetadata.candidatesTokenCount
      : 0;

  let insight: RecapInsightPayload | null = null;
  try {
    const rawText = (geminiJson as {
      candidates?: Array<{ content?: { parts?: Array<{ text?: string }> } }>;
    }).candidates?.[0]?.content?.parts?.[0]?.text;

    if (rawText) {
      const parsed = JSON.parse(rawText) as Record<string, unknown>;
      insight = sanitizeInsight(parsed);
    }
  } catch (err) {
    console.error("Failed to parse Gemini recap JSON output:", err);
  }

  if (!insight) {
    await supabaseAdmin.from("ai_lookup_logs").insert({
      user_id: user.id,
      mode,
      country_code: countryCode,
      cache_hit: false,
      is_pro: isPro,
      credits_charged: 0,
      input_tokens: inputTokens,
      output_tokens: outputTokens,
      status: "invalid_recap_output",
    });
    return jsonResponse({ error: "Unable to generate recap insight right now" }, 502);
  }

  // 6. Charge credit only after valid Gemini response
  let remainingCredits: number | null = null;
  if (!isPro && requiredCost > 0) {
    const debit = await consumeAiCredits(supabaseAdmin, user.id, requiredCost);
    if (!debit.ok) return debit.response;
    remainingCredits = debit.remainingCredits;
  }

  // 7. Upsert into server cache & log telemetry
  const nowIso = new Date().toISOString();
  const nextRegenCount = existingRow ? existingRow.regen_count + 1 : 0;

  const { error: upsertError } = await supabaseAdmin.from("ai_recap_insights").upsert({
    user_id: user.id,
    period_type: periodType,
    period_key: periodKey,
    locale,
    input_hash: inputHash,
    insight_json: insight,
    model: geminiModel,
    regen_count: nextRegenCount,
    created_at: existingRow?.created_at ?? nowIso,
    updated_at: nowIso,
  });

  if (upsertError) {
    console.error("Failed to persist ai_recap_insights cache:", upsertError);
  }

  await supabaseAdmin.from("ai_lookup_logs").insert({
    user_id: user.id,
    mode,
    country_code: countryCode,
    cache_hit: false,
    is_pro: isPro,
    credits_charged: isPro ? 0 : requiredCost,
    input_tokens: inputTokens,
    output_tokens: outputTokens,
    status: existingRow ? "success_gemini_refresh" : "success_gemini",
  });

  return jsonResponse({
    insight,
    inputHash,
    generatedAt: nowIso,
    regenCount: nextRegenCount,
    remainingCredits,
    costCharged: isPro ? 0 : requiredCost,
    cacheHit: false,
    dataChanged: false,
    isPro,
  });
});
