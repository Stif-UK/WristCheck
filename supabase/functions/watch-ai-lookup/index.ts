import {
  checkIsProServerSide,
  consumeAiCredits,
  corsHeaders,
  enforceProDailyLimit,
  getCreditBalance,
  jsonResponse,
  requireAiAuthContext,
} from "../_shared/ai_auth.ts";

const ALLOWED_MIME_TYPES = new Set(["image/jpeg", "image/png", "image/webp"]);
const MAX_IMAGE_BASE64_LENGTH = 2_400_000; // ~1.75 MB decoded

// Exact WristCheck DB enum values (must stay in sync with Dart enums)
const MOVEMENTS = [
  "Not Entered",
  "Mechanical - Manual",
  "Mechanical - Automatic",
  "Analogue Quartz",
  "Digital Quartz",
  "Ana-Digi Quartz",
  "Kinetic",
  "Mecha-Quartz",
  "Spring Drive",
  "Smartwatch",
  "Tourbillon",
  "Solar Quartz",
  "Tuning Fork",
  "Other",
] as const;

const CATEGORIES = [
  "Not Selected",
  "Diver",
  "Sports",
  "Flight",
  "Field",
  "Dress",
  "Tool",
  "Chronograph",
  "Travel",
  "Digital",
  "General",
  "Casual",
  "Smart Watch",
  "Luxury",
] as const;

const CASE_MATERIALS = [
  "Not Entered",
  "Steel",
  "PVD/DLC Steel",
  "Titanium",
  "Gold",
  "White Gold",
  "Two-Tone",
  "Platinum",
  "Bronze",
  "Ceramic",
  "Carbon",
  "Tungsten",
  "Resin",
  "Plastic",
  "Other",
] as const;

const DATE_COMPLICATIONS = [
  "Not Entered",
  "Date",
  "No Date",
  "Day-Date",
  "Pointer Date",
  "Pointer Day-Date",
  "Sub-Dial Date",
  "Sub-Dial Day-Date",
  "Perpetual Date",
  "Digital Date",
  "Big Date",
] as const;

const WINDER_DIRECTIONS = [
  "",
  "Clockwise",
  "Counter-Clockwise",
  "Both",
] as const;

const GEMINI_WINDER_DIRECTIONS = [
  "Clockwise",
  "Counter-Clockwise",
  "Both",
] as const;

const MOVEMENT_SET = new Set<string>(MOVEMENTS);
const CATEGORY_SET = new Set<string>(CATEGORIES);
const CASE_MATERIAL_SET = new Set<string>(CASE_MATERIALS);
const DATE_COMPLICATION_SET = new Set<string>(DATE_COMPLICATIONS);
const WINDER_DIRECTION_SET = new Set<string>(WINDER_DIRECTIONS);

interface LookupRequest {
  make?: string;
  model?: string;
  referenceNumber?: string;
  extraDetails?: string;
  imageBase64?: string;
  mimeType?: string;
  rcAppUserId?: string;
}

interface WatchCandidate {
  confidence: "high" | "medium" | "low";
  matchSummary: string;
  manufacturer: string;
  model: string;
  referenceNumber: string | null;
  year: number | null;
  category: string;
  movement: string;
  caseMaterial: string;
  caseDiameter: number | null;
  caseThickness: number | null;
  lugWidth: number | null;
  lug2lug: number | null;
  waterResistance: number | null;
  weight: number | null;
  crystal: string | null;
  crown: string | null;
  dateComplication: string;
  primaryColour: string | null;
  secondaryColour: string | null;
  powerReserve: number | null;
  winderTPD: number | null;
  winderTPDmax: number | null;
  winderDirection: string;
}

function normalizeSegment(value: string): string {
  return value.trim().toLowerCase().replace(/\s+/g, " ");
}

function normalizeReference(value: string): string {
  return value.trim().toLowerCase().replace(/[^a-z0-9]/g, "");
}

function parseCsvUpperSet(raw: string | undefined): Set<string> {
  if (!raw) return new Set();
  return new Set(
    raw
      .split(",")
      .map((s) => s.trim().toUpperCase())
      .filter((s) => s.length > 0),
  );
}

function cleanString(value: unknown, maxLen = 120): string | null {
  if (typeof value !== "string") return null;
  const trimmed = value.trim();
  if (!trimmed) return null;
  return trimmed.slice(0, maxLen);
}

function cleanPositiveInt(value: unknown, min = 0, max = 100000): number | null {
  if (typeof value !== "number" || !Number.isFinite(value)) return null;
  const rounded = Math.round(value);
  if (rounded < min || rounded > max) return null;
  return rounded;
}

function cleanPositiveDouble(value: unknown, min = 0, max = 1000): number | null {
  if (typeof value !== "number" || !Number.isFinite(value)) return null;
  const rounded = Math.round(value * 100) / 100;
  if (rounded <= min || rounded > max) return null;
  return rounded;
}

function sanitizeCandidate(raw: Record<string, unknown>): WatchCandidate | null {
  const manufacturer = cleanString(raw.manufacturer, 80);
  const model = cleanString(raw.model, 120);
  if (!manufacturer || !model) return null;

  const currentYear = new Date().getUTCFullYear();
  const confidenceRaw = typeof raw.confidence === "string" ? raw.confidence.toLowerCase() : "medium";
  const confidence: "high" | "medium" | "low" =
    confidenceRaw === "high" || confidenceRaw === "low" ? confidenceRaw : "medium";

  const movement =
    typeof raw.movement === "string" && MOVEMENT_SET.has(raw.movement)
      ? raw.movement
      : "Not Entered";
  const category =
    typeof raw.category === "string" && CATEGORY_SET.has(raw.category)
      ? raw.category
      : "Not Selected";
  const caseMaterial =
    typeof raw.caseMaterial === "string" && CASE_MATERIAL_SET.has(raw.caseMaterial)
      ? raw.caseMaterial
      : "Not Entered";
  const dateComplication =
    typeof raw.dateComplication === "string" && DATE_COMPLICATION_SET.has(raw.dateComplication)
      ? raw.dateComplication
      : "Not Entered";
  const winderDirection =
    typeof raw.winderDirection === "string" && WINDER_DIRECTION_SET.has(raw.winderDirection)
      ? raw.winderDirection
      : "";

  return {
    confidence,
    matchSummary: cleanString(raw.matchSummary, 160) ?? `${manufacturer} ${model}`,
    manufacturer,
    model,
    referenceNumber: cleanString(raw.referenceNumber, 80),
    year: cleanPositiveInt(raw.year, 1850, currentYear + 1),
    category,
    movement,
    caseMaterial,
    caseDiameter: cleanPositiveDouble(raw.caseDiameter, 10, 80),
    caseThickness: cleanPositiveDouble(raw.caseThickness, 1, 40),
    lugWidth: cleanPositiveInt(raw.lugWidth, 4, 45),
    lug2lug: cleanPositiveDouble(raw.lug2lug, 15, 90),
    waterResistance: cleanPositiveInt(raw.waterResistance, 0, 12000),
    weight: cleanPositiveInt(raw.weight, 5, 1000),
    crystal: cleanString(raw.crystal, 60),
    crown: cleanString(raw.crown, 60),
    dateComplication,
    primaryColour: cleanString(raw.primaryColour, 40),
    secondaryColour: cleanString(raw.secondaryColour, 40),
    powerReserve: cleanPositiveInt(raw.powerReserve, 1, 1000),
    winderTPD: cleanPositiveInt(raw.winderTPD, 100, 3000),
    winderTPDmax: cleanPositiveInt(raw.winderTPDmax, 100, 3000),
    winderDirection,
  };
}

function buildGeminiSchema() {
  return {
    type: "OBJECT",
    properties: {
      candidates: {
        type: "ARRAY",
        description:
          "Top 1 to 3 matching watch variants ordered from highest to lowest confidence.",
        items: {
          type: "OBJECT",
          properties: {
            confidence: {
              type: "STRING",
              enum: ["high", "medium", "low"],
            },
            matchSummary: {
              type: "STRING",
              description:
                "Short 1-line summary helping the user distinguish variants (e.g. '38mm Black Dial, Steel Bracelet, Calibre 3861').",
            },
            manufacturer: { type: "STRING" },
            model: { type: "STRING" },
            referenceNumber: { type: "STRING", nullable: true },
            year: { type: "INTEGER", nullable: true },
            category: { type: "STRING", enum: [...CATEGORIES] },
            movement: { type: "STRING", enum: [...MOVEMENTS] },
            caseMaterial: { type: "STRING", enum: [...CASE_MATERIALS] },
            caseDiameter: {
              type: "NUMBER",
              nullable: true,
              description: "Case diameter in millimeters (e.g. 40.0).",
            },
            caseThickness: {
              type: "NUMBER",
              nullable: true,
              description: "Case thickness in millimeters (e.g. 12.5).",
            },
            lugWidth: {
              type: "INTEGER",
              nullable: true,
              description: "Lug width in millimeters as integer (e.g. 20).",
            },
            lug2lug: {
              type: "NUMBER",
              nullable: true,
              description: "Lug-to-lug distance in millimeters (e.g. 47.5).",
            },
            waterResistance: {
              type: "INTEGER",
              nullable: true,
              description: "Water resistance in METERS (e.g. 100, 300).",
            },
            weight: {
              type: "INTEGER",
              nullable: true,
              description: "Weight in grams as integer, or null if unknown.",
            },
            crystal: {
              type: "STRING",
              nullable: true,
              description: "e.g. Sapphire, Mineral, Hardlex, Acrylic.",
            },
            crown: {
              type: "STRING",
              nullable: true,
              description: "e.g. Screw-down, Push-pull, Twinlock.",
            },
            dateComplication: { type: "STRING", enum: [...DATE_COMPLICATIONS] },
            primaryColour: {
              type: "STRING",
              nullable: true,
              description: "Primary dial/watch colour in English (e.g. Black, Blue, Silver).",
            },
            secondaryColour: {
              type: "STRING",
              nullable: true,
              description: "Secondary accent/bezel/subdial colour in English, or null.",
            },
            powerReserve: {
              type: "INTEGER",
              nullable: true,
              description: "Power reserve in hours as integer (null for quartz unless applicable).",
            },
            winderTPD: {
              type: "INTEGER",
              nullable: true,
              description: "Recommended minimum watch winder turns per day (automatic only, else null).",
            },
            winderTPDmax: {
              type: "INTEGER",
              nullable: true,
              description: "Recommended maximum watch winder turns per day (automatic only, else null).",
            },
            winderDirection: {
              type: "STRING",
              enum: [...GEMINI_WINDER_DIRECTIONS],
              nullable: true,
              description: "Recommended watch winder direction (automatic only, else null).",
            },
          },
          required: [
            "confidence",
            "matchSummary",
            "manufacturer",
            "model",
            "category",
            "movement",
            "caseMaterial",
            "dateComplication",
          ],
        },
      },
    },
    required: ["candidates"],
  };
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  const authResult = await requireAiAuthContext(req, "watch-ai-lookup");
  if ("response" in authResult) {
    return authResult.response;
  }
  const { supabaseAdmin, user, isAnonymous, countryCode, geminiApiKey } = authResult.ctx;

  let body: LookupRequest;
  try {
    body = (await req.json()) as LookupRequest;
  } catch {
    return jsonResponse({ error: "Invalid JSON body" }, 400);
  }

  const make = body.make?.trim() ?? "";
  const model = body.model?.trim() ?? "";
  const referenceNumber = body.referenceNumber?.trim() ?? "";
  const extraDetails = body.extraDetails?.trim() ?? "";
  const imageBase64 = body.imageBase64?.trim() ?? "";
  const mimeType = body.mimeType?.trim() ?? "image/jpeg";

  const hasImage = imageBase64.length > 0;
  const hasMakeModel = make.length > 0 && model.length > 0;

  if (!hasImage && !hasMakeModel) {
    return jsonResponse(
      { error: "Provide either a watch photo or both manufacturer and model." },
      400,
    );
  }

  if (hasImage) {
    if (!ALLOWED_MIME_TYPES.has(mimeType)) {
      return jsonResponse({ error: "Unsupported image mimeType" }, 400);
    }
    if (imageBase64.length > MAX_IMAGE_BASE64_LENGTH) {
      return jsonResponse({ error: "Image payload too large" }, 413);
    }
  }

  const mode: "image" | "text" | "hybrid" =
    hasImage && (hasMakeModel || referenceNumber.length > 0 || extraDetails.length > 0)
      ? "hybrid"
      : hasImage
        ? "image"
        : "text";

  // 1. Validate Pro status server-side
  const { isPro } = await checkIsProServerSide(
    supabaseAdmin,
    user.id,
    isAnonymous,
    body.rcAppUserId,
  );

  // 2. Enforce Pro fair-use cap OR free-user credit check
  let requiredCost = 0;
  if (isPro) {
    const limitResp = await enforceProDailyLimit(supabaseAdmin, user.id, 50, "PRO_DAILY_LIMIT");
    if (limitResp) return limitResp;
  } else {
    const tier3Countries = parseCsvUpperSet(Deno.env.get("TIER3_COUNTRIES"));
    const isUncachedImageStyle = hasImage && referenceNumber.length === 0;
    requiredCost = isUncachedImageStyle && tier3Countries.has(countryCode) ? 2 : 1;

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

  // 3. Check shared catalog cache when safe to do so:
  // - Always check if referenceNumber is supplied (even if a photo is attached)
  // - Always check for text-only searches (make + model)
  // - Skip pre-lookup cache if a photo is supplied WITHOUT a referenceNumber
  let cacheKey: string | null = null;
  if (referenceNumber.length > 0) {
    cacheKey = `ref:${normalizeSegment(make)}:${normalizeReference(referenceNumber)}`;
  } else if (!hasImage && hasMakeModel) {
    cacheKey = `text:${normalizeSegment(make)}:${normalizeSegment(model)}:${normalizeSegment(extraDetails)}`;
  }

  if (cacheKey) {
    const { data: cacheRow } = await supabaseAdmin
      .from("watch_catalog_cache")
      .select("candidates_json, hit_count, expires_at")
      .eq("cache_key", cacheKey)
      .maybeSingle();

    if (cacheRow && new Date(cacheRow.expires_at).getTime() > Date.now()) {
      const cachedCandidates = Array.isArray(cacheRow.candidates_json)
        ? cacheRow.candidates_json
        : [];

      if (cachedCandidates.length > 0) {
        let remainingCredits: number | null = null;
        if (!isPro) {
          // Per product spec: cache hits still debit 1 credit from free users
          const cacheCost = 1;
          const debit = await consumeAiCredits(supabaseAdmin, user.id, cacheCost);
          if (!debit.ok) return debit.response;
          remainingCredits = debit.remainingCredits;
          requiredCost = cacheCost;
        }

        await supabaseAdmin
          .from("watch_catalog_cache")
          .update({ hit_count: (cacheRow.hit_count ?? 0) + 1 })
          .eq("cache_key", cacheKey);

        await supabaseAdmin.from("ai_lookup_logs").insert({
          user_id: user.id,
          mode,
          country_code: countryCode,
          cache_hit: true,
          is_pro: isPro,
          credits_charged: isPro ? 0 : requiredCost,
          input_tokens: 0,
          output_tokens: 0,
          status: "success_cache",
        });

        return jsonResponse({
          candidates: cachedCandidates,
          remainingCredits,
          costCharged: isPro ? 0 : requiredCost,
          cacheHit: true,
          isPro,
        });
      }
    }
  }

  // 4. Call Gemini 3.x Flash with Structured Output
  const geminiModel = Deno.env.get("GEMINI_MODEL") ?? "gemini-3-flash-preview";
  const systemPrompt = [
    "You are an expert horologist identifying wristwatches for a collector database app (WristCheck).",
    "Return the top 1 to 3 most likely watch matches ordered from highest to lowest confidence.",
    "Only return real, verifiable watch specifications. If a specific field is genuinely unknown, return null (or 'Not Entered'/'Not Selected'/'' for the constrained enum fields).",
    "Units MUST be: caseDiameter (mm), caseThickness (mm), lugWidth (integer mm), lug2lug (mm), waterResistance (integer METERS), weight (integer grams), powerReserve (integer hours).",
    "For winderTPD and winderTPDmax, only provide values for automatic watches; otherwise return null for winderTPD, winderTPDmax, and winderDirection.",
    "Strictly use the allowed enum values for category, movement, caseMaterial, dateComplication, and winderDirection.",
  ].join(" ");

  const userQueryParts: string[] = [];
  if (make) userQueryParts.push(`Manufacturer: ${make}`);
  if (model) userQueryParts.push(`Model: ${model}`);
  if (referenceNumber) userQueryParts.push(`Reference / SKU: ${referenceNumber}`);
  if (extraDetails) userQueryParts.push(`Additional user notes: ${extraDetails}`);
  if (hasImage && userQueryParts.length === 0) {
    userQueryParts.push("Identify the wristwatch shown in this photo and provide its complete specifications.");
  } else if (hasImage) {
    userQueryParts.push("Use both the attached photo and the user details above to identify the exact wristwatch variant(s).");
  }

  const parts: Record<string, unknown>[] = [{ text: userQueryParts.join("\n") }];
  if (hasImage) {
    parts.push({
      inlineData: {
        mimeType,
        data: imageBase64,
      },
    });
  }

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
          contents: [{ role: "user", parts }],
          generationConfig: {
            responseMimeType: "application/json",
            responseSchema: buildGeminiSchema(),
            temperature: 0.2,
            thinkingConfig: {
              thinkingLevel: "low",
            },
          },
        }),
      },
    );

    if (!geminiRes.ok) {
      const errText = await geminiRes.text();
      console.error("Gemini API error:", geminiRes.status, errText);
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
      return jsonResponse({ error: "AI lookup service temporarily unavailable" }, 502);
    }

    geminiJson = (await geminiRes.json()) as Record<string, unknown>;
  } catch (err) {
    console.error("Gemini fetch exception:", err);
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
    return jsonResponse({ error: "AI lookup request failed" }, 502);
  }

  const usageMetadata = (geminiJson.usageMetadata ?? {}) as Record<string, unknown>;
  const inputTokens = typeof usageMetadata.promptTokenCount === "number" ? usageMetadata.promptTokenCount : 0;
  const outputTokens =
    typeof usageMetadata.candidatesTokenCount === "number"
      ? usageMetadata.candidatesTokenCount
      : 0;

  let candidates: WatchCandidate[] = [];
  try {
    const rawText = (geminiJson as {
      candidates?: Array<{ content?: { parts?: Array<{ text?: string }> } }>;
    }).candidates?.[0]?.content?.parts?.[0]?.text;

    if (rawText) {
      const parsed = JSON.parse(rawText) as { candidates?: Array<Record<string, unknown>> };
      if (Array.isArray(parsed.candidates)) {
        candidates = parsed.candidates
          .slice(0, 3)
          .map(sanitizeCandidate)
          .filter((c): c is WatchCandidate => c !== null);
      }
    }
  } catch (err) {
    console.error("Failed to parse Gemini JSON output:", err);
  }

  if (candidates.length === 0) {
    await supabaseAdmin.from("ai_lookup_logs").insert({
      user_id: user.id,
      mode,
      country_code: countryCode,
      cache_hit: false,
      is_pro: isPro,
      credits_charged: 0,
      input_tokens: inputTokens,
      output_tokens: outputTokens,
      status: "no_candidates",
    });
    return jsonResponse({ error: "no_match_found", candidates: [] }, 422);
  }

  // 5. Cache valid results (always cache text query; also cache resolved ref numbers for future lookups)
  if (cacheKey && mode === "text") {
    await supabaseAdmin.from("watch_catalog_cache").upsert({
      cache_key: cacheKey,
      make,
      model,
      reference_number: referenceNumber || null,
      candidates_json: candidates,
      created_at: new Date().toISOString(),
      expires_at: new Date(Date.now() + 90 * 24 * 60 * 60 * 1000).toISOString(),
    });
  }

  for (const candidate of candidates) {
    if (
      (candidate.confidence === "high" || candidate.confidence === "medium") &&
      candidate.referenceNumber
    ) {
      const refCacheKey = `ref:${normalizeSegment(candidate.manufacturer)}:${normalizeReference(candidate.referenceNumber)}`;
      await supabaseAdmin.from("watch_catalog_cache").upsert({
        cache_key: refCacheKey,
        make: candidate.manufacturer,
        model: candidate.model,
        reference_number: candidate.referenceNumber,
        candidates_json: [candidate],
        created_at: new Date().toISOString(),
        expires_at: new Date(Date.now() + 90 * 24 * 60 * 60 * 1000).toISOString(),
      });
    }
  }

  // 6. Charge credit only on valid response
  let remainingCredits: number | null = null;
  if (!isPro) {
    const debit = await consumeAiCredits(supabaseAdmin, user.id, requiredCost);
    if (!debit.ok) return debit.response;
    remainingCredits = debit.remainingCredits;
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
    status: "success_gemini",
  });

  return jsonResponse({
    candidates,
    remainingCredits,
    costCharged: isPro ? 0 : requiredCost,
    cacheHit: false,
    isPro,
  });
});
