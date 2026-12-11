-- Migration: Add AI WristRecap Insights cache & expand AI telemetry modes
-- Safe additive migration for Dev and Prod databases.

-- 1. Expand ai_lookup_logs.mode check constraint to support monthly & annual AI recaps
ALTER TABLE "public"."ai_lookup_logs"
  DROP CONSTRAINT IF EXISTS "ai_lookup_logs_mode_check";

ALTER TABLE "public"."ai_lookup_logs"
  ADD CONSTRAINT "ai_lookup_logs_mode_check"
  CHECK ("mode" IN ('image', 'text', 'hybrid', 'recap_monthly', 'recap_annual'));

-- 2. AI Recap Insights Cache (Server-authoritative per-user cache; client SELECT only)
-- Intentionally allows both anonymous and signed-in authenticated users to SELECT their own rows
-- so cached recaps hydrate across app restarts without invoking the Edge Function.
CREATE TABLE IF NOT EXISTS "public"."ai_recap_insights" (
  "user_id" "uuid" NOT NULL REFERENCES "auth"."users"("id") ON DELETE CASCADE,
  "period_type" "text" NOT NULL CHECK ("period_type" IN ('monthly', 'annually')),
  "period_key" "text" NOT NULL,
  "locale" "text" NOT NULL DEFAULT 'en',
  "input_hash" "text" NOT NULL,
  "insight_json" "jsonb" NOT NULL,
  "model" "text" NOT NULL,
  "regen_count" integer NOT NULL DEFAULT 0 CHECK ("regen_count" >= 0),
  "created_at" timestamp with time zone NOT NULL DEFAULT "timezone"('utc'::"text", "now"()),
  "updated_at" timestamp with time zone NOT NULL DEFAULT "timezone"('utc'::"text", "now"()),
  CONSTRAINT "ai_recap_insights_pkey" PRIMARY KEY ("user_id", "period_type", "period_key", "locale")
);

CREATE INDEX IF NOT EXISTS "ai_recap_insights_user_updated_idx"
  ON "public"."ai_recap_insights" USING "btree" ("user_id", "updated_at" DESC);

ALTER TABLE "public"."ai_recap_insights" ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view their own ai recap insights" ON "public"."ai_recap_insights";
CREATE POLICY "Users can view their own ai recap insights"
  ON "public"."ai_recap_insights"
  FOR SELECT
  TO "authenticated"
  USING (("auth"."uid"() = "user_id"));

-- 3. Explicit Grants
GRANT SELECT ON TABLE "public"."ai_recap_insights" TO "authenticated";
GRANT ALL ON TABLE "public"."ai_recap_insights" TO "service_role";
