import { createClient } from "@supabase/supabase-js";

const VERIFIER_KEYS_URL = "https://www.gstatic.com/admob/reward/verifier-keys.json";
const KEY_CACHE_TTL_MS = 60 * 60 * 1000; // 1 hour

interface AdMobVerifierKey {
  keyId: number;
  pem: string;
  base64: string;
}

let cachedKeys: AdMobVerifierKey[] = [];
let cachedKeysAt = 0;

function jsonResponse(body: Record<string, unknown>, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function isUuid(value: string): boolean {
  return /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(
    value,
  );
}

function normalizeAdUnitId(raw: string): string {
  const trimmed = raw.trim();
  const slashIdx = trimmed.lastIndexOf("/");
  return slashIdx >= 0 ? trimmed.slice(slashIdx + 1).trim() : trimmed;
}

function parseAdUnitSet(raw: string | undefined): Set<string> {
  if (!raw) return new Set();
  return new Set(
    raw
      .split(",")
      .map((s) => normalizeAdUnitId(s))
      .filter((s) => s.length > 0),
  );
}

function base64UrlToBytes(input: string): Uint8Array {
  const base64 = input.replace(/-/g, "+").replace(/_/g, "/");
  const padLen = (4 - (base64.length % 4)) % 4;
  const padded = base64 + "=".repeat(padLen);
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

function base64ToBytes(base64: string): Uint8Array {
  const binary = atob(base64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

/**
 * Converts an ASN.1 DER-encoded ECDSA signature into IEEE P1363 raw (r || s) 64-byte format
 * required by Web Crypto's ECDSA P-256 verify().
 */
function derToP1363(der: Uint8Array, componentBytes = 32): Uint8Array {
  if (der.length < 8 || der[0] !== 0x30) {
    throw new Error("Invalid DER signature header");
  }

  let offset = 2;
  if ((der[1] & 0x80) !== 0) {
    const lenBytes = der[1] & 0x7f;
    offset = 2 + lenBytes;
  }

  if (der[offset] !== 0x02) {
    throw new Error("Invalid DER signature: missing r integer");
  }
  const rLen = der[offset + 1];
  const rStart = offset + 2;
  const rRaw = der.slice(rStart, rStart + rLen);
  offset = rStart + rLen;

  if (der[offset] !== 0x02) {
    throw new Error("Invalid DER signature: missing s integer");
  }
  const sLen = der[offset + 1];
  const sStart = offset + 2;
  const sRaw = der.slice(sStart, sStart + sLen);

  const out = new Uint8Array(componentBytes * 2);

  const copyComponent = (src: Uint8Array, destOffset: number) => {
    // Strip leading zero sign byte if present
    let start = 0;
    while (start < src.length && src[start] === 0 && src.length - start > componentBytes) {
      start++;
    }
    const trimmed = src.slice(start);
    if (trimmed.length > componentBytes) {
      throw new Error("ECDSA component exceeds expected byte length");
    }
    out.set(trimmed, destOffset + (componentBytes - trimmed.length));
  };

  copyComponent(rRaw, 0);
  copyComponent(sRaw, componentBytes);
  return out;
}

async function getVerifierKeys(forceRefresh = false): Promise<AdMobVerifierKey[]> {
  const now = Date.now();
  if (!forceRefresh && cachedKeys.length > 0 && now - cachedKeysAt < KEY_CACHE_TTL_MS) {
    return cachedKeys;
  }

  const res = await fetch(VERIFIER_KEYS_URL);
  if (!res.ok) {
    throw new Error(`Failed to fetch AdMob verifier keys: ${res.status}`);
  }
  const json = (await res.json()) as { keys?: AdMobVerifierKey[] };
  if (!Array.isArray(json.keys) || json.keys.length === 0) {
    throw new Error("AdMob verifier keys payload was empty");
  }
  cachedKeys = json.keys;
  cachedKeysAt = now;
  return cachedKeys;
}

async function verifyAdMobSignature(rawQuery: string, keyId: string, signatureB64Url: string): Promise<boolean> {
  // Per AdMob SSV spec, query params are alphabetical with signature & key_id last.
  // The signed payload is the query string before `&signature=`, percent-decoded (like Java URI.getQuery()).
  const sigMarker = "&signature=";
  const sigIdx = rawQuery.indexOf(sigMarker);
  if (sigIdx <= 0) {
    return false;
  }
  const rawSignedContent = rawQuery.slice(0, sigIdx);
  let decodedSignedContent = rawSignedContent;
  try {
    decodedSignedContent = decodeURIComponent(rawSignedContent);
  } catch {
    // Keep raw if malformed percent-encoding
  }

  const derSig = base64UrlToBytes(signatureB64Url);
  const rawSig = derToP1363(derSig, 32);

  let keys = await getVerifierKeys(false);
  let keyEntry = keys.find((k) => String(k.keyId) === keyId);
  if (!keyEntry) {
    keys = await getVerifierKeys(true);
    keyEntry = keys.find((k) => String(k.keyId) === keyId);
  }
  if (!keyEntry?.base64) {
    return false;
  }

  const spkiBytes = base64ToBytes(keyEntry.base64);
  const cryptoKey = await crypto.subtle.importKey(
    "spki",
    spkiBytes.buffer as ArrayBuffer,
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["verify"],
  );

  const encoder = new TextEncoder();
  const candidates =
    decodedSignedContent !== rawSignedContent
      ? [decodedSignedContent, rawSignedContent]
      : [rawSignedContent];

  for (const content of candidates) {
    const messageBytes = encoder.encode(content);
    const verified = await crypto.subtle.verify(
      { name: "ECDSA", hash: "SHA-256" },
      cryptoKey,
      rawSig.buffer as ArrayBuffer,
      messageBytes.buffer as ArrayBuffer,
    );
    if (verified) return true;
  }

  return false;
}

Deno.serve(async (req: Request) => {
  if (req.method !== "GET") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  const url = new URL(req.url);
  const rawQuery = url.search.startsWith("?") ? url.search.slice(1) : url.search;
  const params = url.searchParams;

  const signature = params.get("signature");
  const keyId = params.get("key_id");
  const transactionId = params.get("transaction_id");
  const rawAdUnit = params.get("ad_unit") ?? "";
  const adUnit = normalizeAdUnitId(rawAdUnit);
  const userId = params.get("user_id") ?? "";

  if (!signature || !keyId) {
    return jsonResponse({ error: "Missing signature or key_id" }, 400);
  }

  try {
    const valid = await verifyAdMobSignature(rawQuery, keyId, signature);
    if (!valid) {
      return jsonResponse({ error: "Invalid AdMob SSV signature" }, 403);
    }
  } catch (err) {
    console.error("SSV signature verification error:", err);
    return jsonResponse({ error: "Signature verification failed" }, 400);
  }

  // AdMob Console "Verify URL" pings send a valid signed request without a real user UUID.
  if (!isUuid(userId)) {
    return jsonResponse({ ok: true, verified: true, testPing: true }, 200);
  }

  if (!transactionId) {
    return jsonResponse({ error: "Missing transaction_id" }, 400);
  }

  const tier1Units = parseAdUnitSet(Deno.env.get("ADMOB_TIER1_UNIT_IDS"));
  const standardUnits = parseAdUnitSet(Deno.env.get("ADMOB_STANDARD_UNIT_IDS"));
  const tier1Reward = Number.parseInt(Deno.env.get("ADMOB_TIER1_REWARD") ?? "2", 10);
  const standardReward = Number.parseInt(Deno.env.get("ADMOB_STANDARD_REWARD") ?? "1", 10);
  const maxBank = Number.parseInt(Deno.env.get("AI_MAX_CREDIT_BANK") ?? "10", 10);

  let rewardToGrant: number | null = null;
  if (tier1Units.has(adUnit)) {
    rewardToGrant = tier1Reward;
  } else if (standardUnits.has(adUnit)) {
    rewardToGrant = standardReward;
  }

  if (rewardToGrant === null || !Number.isFinite(rewardToGrant) || rewardToGrant <= 0) {
    console.warn("Received SSV callback for unconfigured ad_unit:", adUnit);
    return jsonResponse({ error: "Unknown ad_unit" }, 400);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) {
    console.error("Missing Supabase environment variables");
    return jsonResponse({ error: "Server misconfigured" }, 500);
  }

  const supabaseAdmin = createClient(supabaseUrl, serviceRoleKey);
  const { data, error } = await supabaseAdmin.rpc("grant_ai_credits", {
    p_user_id: userId,
    p_transaction_id: transactionId,
    p_ad_unit_id: adUnit,
    p_amount: rewardToGrant,
    p_max_bank: Number.isFinite(maxBank) && maxBank > 0 ? maxBank : 10,
  });

  if (error) {
    console.error("grant_ai_credits RPC error:", error);
    return jsonResponse({ error: "Failed to grant credits" }, 500);
  }

  const result = Array.isArray(data) ? data[0] : data;
  return jsonResponse({
    ok: true,
    verified: true,
    granted: result?.granted ?? false,
    alreadyProcessed: result?.already_processed ?? false,
    newBalance: result?.new_balance ?? null,
  });
});
