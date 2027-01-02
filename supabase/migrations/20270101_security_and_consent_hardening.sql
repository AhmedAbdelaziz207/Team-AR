-- =============================================================================
-- Team-AR Security & Explicit Opt-In Dataset Consent Hardening
-- 1. Adds consent_for_dataset (default FALSE!) on food_ai_learning_events
--    so unconsented user food photos/calibrations are NEVER exported as gold data.
-- 2. Restricts v_food_vision_gold_export strictly to consent_for_dataset = true
--    (or coach-verified entries only when explicitly consented).
-- 3. Keeps all existing rows and clients 100% backward-compatible.
-- =============================================================================

ALTER TABLE public.food_ai_learning_events
  ADD COLUMN IF NOT EXISTS consent_for_dataset boolean NOT NULL DEFAULT false;

ALTER TABLE public.food_learned_priors
  ADD COLUMN IF NOT EXISTS consent_count integer NOT NULL DEFAULT 0;

DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.tables
    WHERE table_schema = 'public' AND table_name = 'food_ai_learning_events'
  ) THEN
    EXECUTE $view$
      CREATE OR REPLACE VIEW public.v_food_vision_gold_export AS
      SELECT
        e.scan_id,
        e.trainee_id,
        e.actor_role,
        e.food_key,
        e.display_name_ar,
        e.display_name_en,
        e.scan_mode,
        e.model_used,
        e.provider_used,
        e.ai_grams,
        e.corrected_grams,
        e.kcal_per_100g,
        e.protein_per_100g,
        e.carbs_per_100g,
        e.fats_per_100g,
        e.consent_for_dataset,
        e.created_at
      FROM public.food_ai_learning_events e
      WHERE e.consent_for_dataset = true;
    $view$;
  END IF;
END $$;
