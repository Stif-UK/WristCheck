-- Migration: Add AI Watch Search, Credit Wallets, AdMob SSV & Catalog Cache
-- Safe to run on existing Dev and Prod databases with live user data.

-- 1. Prevent anonymous Supabase users (created for AI Search) from syncing watches or measurements.
-- Using RESTRICTIVE policies leaves existing PERMISSIVE policies and user data untouched.
DROP POLICY IF EXISTS "Deny anonymous users on watches" ON "public"."watches";
CREATE POLICY "Deny anonymous users on watches"
  ON "public"."watches"
  AS RESTRICTIVE
  TO "authenticated"
  USING ((COALESCE((("auth"."jwt"() ->> 'is_anonymous'::"text"))::boolean, false) IS FALSE))
  WITH CHECK ((COALESCE((("auth"."jwt"() ->> 'is_anonymous'::"text"))::boolean, false) IS FALSE));

DROP POLICY IF EXISTS "Deny anonymous users on measurements" ON "public"."measurements";
CREATE POLICY "Deny anonymous users on measurements"
  ON "public"."measurements"
  AS RESTRICTIVE
  TO "authenticated"
  USING ((COALESCE((("auth"."jwt"() ->> 'is_anonymous'::"text"))::boolean, false) IS FALSE))
  WITH CHECK ((COALESCE((("auth"."jwt"() ->> 'is_anonymous'::"text"))::boolean, false) IS FALSE));

-- 2. AI Credit Wallets (Server-authoritative balance; users can only read their own row)
CREATE TABLE IF NOT EXISTS "public"."ai_credit_wallets" (
  "user_id" "uuid" NOT NULL REFERENCES "auth"."users"("id") ON DELETE CASCADE,
  "balance" integer NOT NULL DEFAULT 0 CHECK ("balance" >= 0),
  "lifetime_earned" integer NOT NULL DEFAULT 0 CHECK ("lifetime_earned" >= 0),
  "lifetime_spent" integer NOT NULL DEFAULT 0 CHECK ("lifetime_spent" >= 0),
  "updated_at" timestamp with time zone NOT NULL DEFAULT "timezone"('utc'::"text", "now"()),
  CONSTRAINT "ai_credit_wallets_pkey" PRIMARY KEY ("user_id")
);

ALTER TABLE "public"."ai_credit_wallets" ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view their own ai credit wallet" ON "public"."ai_credit_wallets";
CREATE POLICY "Users can view their own ai credit wallet"
  ON "public"."ai_credit_wallets"
  FOR SELECT
  TO "authenticated"
  USING (("auth"."uid"() = "user_id"));

-- 3. AdMob SSV Idempotency Log (prevents replay of transaction_id callbacks)
CREATE TABLE IF NOT EXISTS "public"."ai_ad_reward_events" (
  "transaction_id" "text" NOT NULL,
  "user_id" "uuid" NOT NULL REFERENCES "auth"."users"("id") ON DELETE CASCADE,
  "ad_unit_id" "text" NOT NULL,
  "reward_amount" integer NOT NULL CHECK ("reward_amount" > 0),
  "created_at" timestamp with time zone NOT NULL DEFAULT "timezone"('utc'::"text", "now"()),
  CONSTRAINT "ai_ad_reward_events_pkey" PRIMARY KEY ("transaction_id")
);

CREATE INDEX IF NOT EXISTS "ai_ad_reward_events_user_id_idx"
  ON "public"."ai_ad_reward_events" USING "btree" ("user_id", "created_at" DESC);

ALTER TABLE "public"."ai_ad_reward_events" ENABLE ROW LEVEL SECURITY;

-- 4. Server-side RevenueCat Pro status cache (service_role only)
CREATE TABLE IF NOT EXISTS "public"."ai_pro_status_cache" (
  "user_id" "uuid" NOT NULL REFERENCES "auth"."users"("id") ON DELETE CASCADE,
  "rc_app_user_id" "text",
  "is_pro" boolean NOT NULL DEFAULT false,
  "checked_at" timestamp with time zone NOT NULL DEFAULT "timezone"('utc'::"text", "now"()),
  CONSTRAINT "ai_pro_status_cache_pkey" PRIMARY KEY ("user_id")
);

CREATE INDEX IF NOT EXISTS "ai_pro_status_cache_rc_id_idx"
  ON "public"."ai_pro_status_cache" USING "btree" ("rc_app_user_id");

ALTER TABLE "public"."ai_pro_status_cache" ENABLE ROW LEVEL SECURITY;

-- 5. Shared Watch Catalog Cache (reduces repeat Gemini API calls)
CREATE TABLE IF NOT EXISTS "public"."watch_catalog_cache" (
  "cache_key" "text" NOT NULL,
  "make" "text" NOT NULL,
  "model" "text" NOT NULL,
  "reference_number" "text",
  "candidates_json" "jsonb" NOT NULL,
  "hit_count" integer NOT NULL DEFAULT 0 CHECK ("hit_count" >= 0),
  "created_at" timestamp with time zone NOT NULL DEFAULT "timezone"('utc'::"text", "now"()),
  "expires_at" timestamp with time zone NOT NULL DEFAULT ("timezone"('utc'::"text", "now"()) + interval '90 days'),
  CONSTRAINT "watch_catalog_cache_pkey" PRIMARY KEY ("cache_key")
);

CREATE INDEX IF NOT EXISTS "watch_catalog_cache_make_model_idx"
  ON "public"."watch_catalog_cache" USING "btree" (lower("make"), lower("model"));

CREATE INDEX IF NOT EXISTS "watch_catalog_cache_expires_at_idx"
  ON "public"."watch_catalog_cache" USING "btree" ("expires_at");

ALTER TABLE "public"."watch_catalog_cache" ENABLE ROW LEVEL SECURITY;

-- 6. AI Lookup Logs (cost monitoring & daily Pro fair-use enforcement)
CREATE TABLE IF NOT EXISTS "public"."ai_lookup_logs" (
  "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
  "user_id" "uuid" NOT NULL REFERENCES "auth"."users"("id") ON DELETE CASCADE,
  "mode" "text" NOT NULL CHECK ("mode" IN ('image', 'text', 'hybrid')),
  "country_code" "text",
  "cache_hit" boolean NOT NULL DEFAULT false,
  "is_pro" boolean NOT NULL DEFAULT false,
  "credits_charged" integer NOT NULL DEFAULT 0 CHECK ("credits_charged" >= 0),
  "input_tokens" integer NOT NULL DEFAULT 0 CHECK ("input_tokens" >= 0),
  "output_tokens" integer NOT NULL DEFAULT 0 CHECK ("output_tokens" >= 0),
  "status" "text" NOT NULL,
  "error_detail" "text",
  "created_at" timestamp with time zone NOT NULL DEFAULT "timezone"('utc'::"text", "now"()),
  CONSTRAINT "ai_lookup_logs_pkey" PRIMARY KEY ("id")
);

CREATE INDEX IF NOT EXISTS "ai_lookup_logs_user_created_idx"
  ON "public"."ai_lookup_logs" USING "btree" ("user_id", "created_at" DESC);

ALTER TABLE "public"."ai_lookup_logs" ENABLE ROW LEVEL SECURITY;

-- 7. Atomic Credit Grant RPC (called only by service_role from admob-ssv-callback)
CREATE OR REPLACE FUNCTION "public"."grant_ai_credits"(
  "p_user_id" "uuid",
  "p_transaction_id" "text",
  "p_ad_unit_id" "text",
  "p_amount" integer,
  "p_max_bank" integer DEFAULT 10
)
RETURNS TABLE (
  "granted" boolean,
  "new_balance" integer,
  "already_processed" boolean
)
LANGUAGE "plpgsql"
SECURITY DEFINER
SET "search_path" TO 'public'
AS $$
DECLARE
  v_inserted_tx text;
  v_balance integer;
BEGIN
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'p_amount must be positive';
  END IF;

  IF p_max_bank IS NULL OR p_max_bank <= 0 THEN
    RAISE EXCEPTION 'p_max_bank must be positive';
  END IF;

  INSERT INTO public.ai_ad_reward_events (transaction_id, user_id, ad_unit_id, reward_amount)
  VALUES (p_transaction_id, p_user_id, p_ad_unit_id, p_amount)
  ON CONFLICT (transaction_id) DO NOTHING
  RETURNING transaction_id INTO v_inserted_tx;

  IF v_inserted_tx IS NULL THEN
    SELECT w.balance INTO v_balance
    FROM public.ai_credit_wallets w
    WHERE w.user_id = p_user_id;

    RETURN QUERY SELECT false, COALESCE(v_balance, 0), true;
    RETURN;
  END IF;

  INSERT INTO public.ai_credit_wallets (user_id, balance, lifetime_earned, lifetime_spent, updated_at)
  VALUES (
    p_user_id,
    LEAST(p_amount, p_max_bank),
    p_amount,
    0,
    timezone('utc'::text, now())
  )
  ON CONFLICT (user_id) DO UPDATE
  SET
    balance = LEAST(public.ai_credit_wallets.balance + p_amount, p_max_bank),
    lifetime_earned = public.ai_credit_wallets.lifetime_earned + p_amount,
    updated_at = timezone('utc'::text, now())
  RETURNING public.ai_credit_wallets.balance INTO v_balance;

  RETURN QUERY SELECT true, v_balance, false;
END;
$$;

-- 8. Atomic Credit Consumption RPC (called only by service_role from watch-ai-lookup)
CREATE OR REPLACE FUNCTION "public"."consume_ai_credit"(
  "p_user_id" "uuid",
  "p_cost" integer
)
RETURNS TABLE (
  "success" boolean,
  "remaining_balance" integer
)
LANGUAGE "plpgsql"
SECURITY DEFINER
SET "search_path" TO 'public'
AS $$
DECLARE
  v_current_balance integer;
BEGIN
  IF p_cost IS NULL OR p_cost < 0 THEN
    RAISE EXCEPTION 'p_cost must be non-negative';
  END IF;

  SELECT w.balance INTO v_current_balance
  FROM public.ai_credit_wallets w
  WHERE w.user_id = p_user_id
  FOR UPDATE;

  IF v_current_balance IS NULL THEN
    IF p_cost = 0 THEN
      RETURN QUERY SELECT true, 0;
    ELSE
      RETURN QUERY SELECT false, 0;
    END IF;
    RETURN;
  END IF;

  IF v_current_balance < p_cost THEN
    RETURN QUERY SELECT false, v_current_balance;
    RETURN;
  END IF;

  IF p_cost = 0 THEN
    RETURN QUERY SELECT true, v_current_balance;
    RETURN;
  END IF;

  UPDATE public.ai_credit_wallets
  SET
    balance = balance - p_cost,
    lifetime_spent = lifetime_spent + p_cost,
    updated_at = timezone('utc'::text, now())
  WHERE user_id = p_user_id
  RETURNING balance INTO v_current_balance;

  RETURN QUERY SELECT true, v_current_balance;
END;
$$;

-- 9. Explicit Grants & Restrictions
REVOKE ALL ON FUNCTION "public"."grant_ai_credits"("uuid", "text", "text", integer, integer) FROM PUBLIC, "anon", "authenticated";
GRANT EXECUTE ON FUNCTION "public"."grant_ai_credits"("uuid", "text", "text", integer, integer) TO "service_role";

REVOKE ALL ON FUNCTION "public"."consume_ai_credit"("uuid", integer) FROM PUBLIC, "anon", "authenticated";
GRANT EXECUTE ON FUNCTION "public"."consume_ai_credit"("uuid", integer) TO "service_role";

GRANT SELECT ON TABLE "public"."ai_credit_wallets" TO "authenticated";
GRANT ALL ON TABLE "public"."ai_credit_wallets" TO "service_role";
GRANT ALL ON TABLE "public"."ai_ad_reward_events" TO "service_role";
GRANT ALL ON TABLE "public"."ai_pro_status_cache" TO "service_role";
GRANT ALL ON TABLE "public"."watch_catalog_cache" TO "service_role";
GRANT ALL ON TABLE "public"."ai_lookup_logs" TO "service_role";
