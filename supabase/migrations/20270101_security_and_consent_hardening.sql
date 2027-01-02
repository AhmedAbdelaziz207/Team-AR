-- =============================================================================
-- Team-AR Security & Explicit Opt-In Dataset Consent Hardening
-- 1. Adds consent_for_dataset (default FALSE!) on food_ai_learning_events
--    and consent_count on food_learned_priors.
-- 2. Closes insecure open RLS policy on food_ai_learning_events (service_role only).
-- 3. Restricts record_food_learning_feedback(jsonb) strictly to service_role
--    AND enforces consent_for_dataset = true inside the RPC itself (Defense in Depth).
-- 4. Restricts v_food_vision_gold_export strictly to consent_for_dataset = true
--    and revokes direct anon/authenticated SELECT access.
-- =============================================================================

ALTER TABLE public.food_ai_learning_events
  ADD COLUMN IF NOT EXISTS consent_for_dataset boolean NOT NULL DEFAULT false;

ALTER TABLE public.food_learned_priors
  ADD COLUMN IF NOT EXISTS consent_count integer NOT NULL DEFAULT 0;

ALTER TABLE public.food_ai_learning_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.food_learned_priors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.food_model_accuracy_stats ENABLE ROW LEVEL SECURITY;

-- Close open read/write/delete access on raw learning events (service_role bypasses RLS)
DROP POLICY IF EXISTS team_ar_food_learning_events_all
  ON public.food_ai_learning_events;

CREATE INDEX IF NOT EXISTS idx_food_learning_events_consented
  ON public.food_ai_learning_events (food_key, created_at DESC)
  WHERE consent_for_dataset = true;

CREATE OR REPLACE FUNCTION public.record_food_learning_feedback(
  p_payload jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_consent boolean := lower(trim(coalesce(p_payload->>'consent_for_dataset', 'false'))) = 'true';
  v_scan_id text := trim(coalesce(p_payload->>'scan_id', ''));
  v_trainee_id text := trim(coalesce(p_payload->>'trainee_id', 'guest'));
  v_role text := lower(trim(coalesce(p_payload->>'actor_role', 'trainee')));
  v_event_type text := lower(trim(coalesce(p_payload->>'event_type', 'meal_calibrate')));
  v_scan_mode text := lower(trim(coalesce(p_payload->>'scan_mode', 'plate')));
  v_model text := nullif(trim(coalesce(p_payload->>'model_used', '')), '');
  v_provider text := nullif(trim(coalesce(p_payload->>'provider_used', '')), '');
  v_hash text := nullif(trim(coalesce(p_payload->>'image_hash', '')), '');
  v_cache_key text := nullif(trim(coalesce(p_payload->>'cache_key', '')), '');
  v_is_coach boolean := v_role IN ('admin', 'adimn', 'administrator', 'trainer');
  v_item jsonb;
  v_food_key text;
  v_name_ar text;
  v_name_en text;
  v_ai_g double precision;
  v_corr_g double precision;
  v_kcal100 double precision;
  v_p100 double precision;
  v_c100 double precision;
  v_f100 double precision;
  v_recorded integer := 0;
  v_contributors integer;
  v_consent_cnt integer;
  v_med_kcal double precision;
  v_med_p double precision;
  v_med_c double precision;
  v_med_f double precision;
  v_med_grams double precision;
  v_med_scale double precision;
  v_acc_cnt integer;
  v_corr_cnt integer;
  v_avg_err double precision;
  v_score double precision;
BEGIN
  -- Defense in Depth: NEVER persist feedback unless explicit opt-in consent is true
  IF NOT v_consent THEN
    RETURN jsonb_build_object('ok', true, 'skipped', true, 'reason', 'consent_not_granted');
  END IF;

  IF v_scan_id = '' THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'missing_scan_id');
  END IF;
  IF v_trainee_id = '' THEN
    v_trainee_id := 'guest';
  END IF;

  FOR v_item IN
    SELECT value FROM jsonb_array_elements(coalesce(p_payload->'events', '[]'::jsonb))
  LOOP
    v_food_key := trim(coalesce(v_item->>'food_key', ''));
    v_name_ar := trim(coalesce(v_item->>'display_name_ar', v_food_key));
    v_name_en := trim(coalesce(v_item->>'display_name_en', ''));
    v_ai_g := coalesce((v_item->>'ai_grams')::double precision, 0);
    v_corr_g := coalesce((v_item->>'corrected_grams')::double precision, 0);
    v_kcal100 := coalesce((v_item->>'kcal_per_100g')::double precision, 0);
    v_p100 := coalesce((v_item->>'protein_per_100g')::double precision, 0);
    v_c100 := coalesce((v_item->>'carbs_per_100g')::double precision, 0);
    v_f100 := coalesce((v_item->>'fats_per_100g')::double precision, 0);

    -- Physics & Anti-Poisoning Sanity Gate
    IF length(v_food_key) < 2
       OR v_corr_g <= 0 OR v_corr_g > 5000
       OR v_kcal100 < 0 OR v_kcal100 > 920
       OR v_p100 < 0 OR v_c100 < 0 OR v_f100 < 0
       OR (v_p100 + v_c100 + v_f100) > 105 THEN
      CONTINUE;
    END IF;

    INSERT INTO public.food_ai_learning_events (
      scan_id, trainee_id, actor_role, event_type, food_key,
      display_name_ar, display_name_en, scan_mode, model_used, provider_used,
      image_hash, ai_grams, corrected_grams,
      kcal_per_100g, protein_per_100g, carbs_per_100g, fats_per_100g,
      consent_for_dataset, created_at
    )
    VALUES (
      v_scan_id, v_trainee_id, v_role, v_event_type, v_food_key,
      v_name_ar, v_name_en, v_scan_mode, v_model, v_provider,
      v_hash, GREATEST(0, v_ai_g), v_corr_g,
      v_kcal100, v_p100, v_c100, v_f100,
      true, now()
    )
    ON CONFLICT (scan_id, trainee_id, food_key, event_type)
    DO UPDATE SET
      corrected_grams = EXCLUDED.corrected_grams,
      kcal_per_100g = EXCLUDED.kcal_per_100g,
      protein_per_100g = EXCLUDED.protein_per_100g,
      carbs_per_100g = EXCLUDED.carbs_per_100g,
      fats_per_100g = EXCLUDED.fats_per_100g,
      consent_for_dataset = true,
      created_at = now();

    v_recorded := v_recorded + 1;

    SELECT count(DISTINCT trainee_id)::integer
    INTO v_consent_cnt
    FROM public.food_ai_learning_events
    WHERE food_key = v_food_key
      AND trainee_id <> 'guest'
      AND consent_for_dataset = true;

    -- Immediate Golden Promotion when verified by authenticated Coach/Admin
    IF v_is_coach AND v_event_type = 'coach_verified' THEN
      v_med_scale := CASE
        WHEN v_ai_g > 5 THEN LEAST(1.65, GREATEST(0.55, v_corr_g / v_ai_g))
        ELSE 1.0
      END;

      INSERT INTO public.food_learned_priors (
        food_key, display_name_ar, display_name_en, scan_mode,
        kcal_per_100g, protein_per_100g, carbs_per_100g, fats_per_100g,
        portion_scale_factor, typical_grams, distinct_contributors,
        consent_count, is_coach_verified, status, updated_at
      )
      VALUES (
        v_food_key, v_name_ar, v_name_en, v_scan_mode,
        round(v_kcal100::numeric, 1), round(v_p100::numeric, 1),
        round(v_c100::numeric, 1), round(v_f100::numeric, 1),
        round(v_med_scale::numeric, 3), round(v_corr_g::numeric, 1),
        GREATEST(1, coalesce(v_consent_cnt, 1)),
        GREATEST(1, coalesce(v_consent_cnt, 1)),
        true, 'active', now()
      )
      ON CONFLICT (food_key)
      DO UPDATE SET
        display_name_ar = EXCLUDED.display_name_ar,
        display_name_en = CASE WHEN EXCLUDED.display_name_en <> '' THEN EXCLUDED.display_name_en ELSE public.food_learned_priors.display_name_en END,
        scan_mode = EXCLUDED.scan_mode,
        kcal_per_100g = EXCLUDED.kcal_per_100g,
        protein_per_100g = EXCLUDED.protein_per_100g,
        carbs_per_100g = EXCLUDED.carbs_per_100g,
        fats_per_100g = EXCLUDED.fats_per_100g,
        portion_scale_factor = EXCLUDED.portion_scale_factor,
        typical_grams = EXCLUDED.typical_grams,
        distinct_contributors = GREATEST(public.food_learned_priors.distinct_contributors, EXCLUDED.distinct_contributors),
        consent_count = EXCLUDED.consent_count,
        is_coach_verified = true,
        status = 'active',
        updated_at = now();
    ELSE
      -- Anti-Poisoning Crowd Median across DISTINCT consented trainees (1 vote per trainee)
      WITH per_user_latest AS (
        SELECT DISTINCT ON (trainee_id)
          trainee_id, ai_grams, corrected_grams,
          kcal_per_100g, protein_per_100g, carbs_per_100g, fats_per_100g
        FROM public.food_ai_learning_events
        WHERE food_key = v_food_key
          AND trainee_id <> 'guest'
          AND consent_for_dataset = true
        ORDER BY trainee_id, created_at DESC
      )
      SELECT
        count(*)::integer,
        percentile_cont(0.5) WITHIN GROUP (ORDER BY kcal_per_100g),
        percentile_cont(0.5) WITHIN GROUP (ORDER BY protein_per_100g),
        percentile_cont(0.5) WITHIN GROUP (ORDER BY carbs_per_100g),
        percentile_cont(0.5) WITHIN GROUP (ORDER BY fats_per_100g),
        percentile_cont(0.5) WITHIN GROUP (ORDER BY corrected_grams),
        percentile_cont(0.5) WITHIN GROUP (
          ORDER BY CASE WHEN ai_grams > 5 THEN LEAST(1.65, GREATEST(0.55, corrected_grams / ai_grams)) ELSE 1.0 END
        )
      INTO
        v_contributors, v_med_kcal, v_med_p, v_med_c, v_med_f, v_med_grams, v_med_scale
      FROM per_user_latest;

      IF coalesce(v_contributors, 0) >= 1 THEN
        INSERT INTO public.food_learned_priors (
          food_key, display_name_ar, display_name_en, scan_mode,
          kcal_per_100g, protein_per_100g, carbs_per_100g, fats_per_100g,
          portion_scale_factor, typical_grams, distinct_contributors,
          consent_count, is_coach_verified, status, updated_at
        )
        VALUES (
          v_food_key, v_name_ar, v_name_en, v_scan_mode,
          round(coalesce(v_med_kcal, v_kcal100)::numeric, 1),
          round(coalesce(v_med_p, v_p100)::numeric, 1),
          round(coalesce(v_med_c, v_c100)::numeric, 1),
          round(coalesce(v_med_f, v_f100)::numeric, 1),
          round(coalesce(v_med_scale, 1.0)::numeric, 3),
          round(coalesce(v_med_grams, v_corr_g)::numeric, 1),
          v_contributors,
          v_contributors,
          false,
          CASE WHEN v_contributors >= 5 THEN 'active' ELSE 'candidate' END,
          now()
        )
        ON CONFLICT (food_key)
        DO UPDATE SET
          kcal_per_100g = CASE WHEN public.food_learned_priors.is_coach_verified THEN public.food_learned_priors.kcal_per_100g ELSE EXCLUDED.kcal_per_100g END,
          protein_per_100g = CASE WHEN public.food_learned_priors.is_coach_verified THEN public.food_learned_priors.protein_per_100g ELSE EXCLUDED.protein_per_100g END,
          carbs_per_100g = CASE WHEN public.food_learned_priors.is_coach_verified THEN public.food_learned_priors.carbs_per_100g ELSE EXCLUDED.carbs_per_100g END,
          fats_per_100g = CASE WHEN public.food_learned_priors.is_coach_verified THEN public.food_learned_priors.fats_per_100g ELSE EXCLUDED.fats_per_100g END,
          portion_scale_factor = CASE WHEN public.food_learned_priors.is_coach_verified THEN public.food_learned_priors.portion_scale_factor ELSE EXCLUDED.portion_scale_factor END,
          typical_grams = CASE WHEN public.food_learned_priors.is_coach_verified THEN public.food_learned_priors.typical_grams ELSE EXCLUDED.typical_grams END,
          distinct_contributors = EXCLUDED.distinct_contributors,
          consent_count = EXCLUDED.consent_count,
          status = CASE
            WHEN public.food_learned_priors.is_coach_verified OR EXCLUDED.distinct_contributors >= 5 THEN 'active'
            ELSE 'candidate'
          END,
          updated_at = now();
      END IF;
    END IF;
  END LOOP;

  -- Update Model Accuracy Leaderboard strictly from consented rows
  IF v_model IS NOT NULL AND v_recorded > 0 THEN
    SELECT
      count(DISTINCT scan_id) FILTER (
        WHERE event_type IN ('accurate_confirm', 'coach_verified')
          AND abs(corrected_grams - ai_grams) / GREATEST(ai_grams, 1.0) <= 0.08
      )::integer,
      count(DISTINCT scan_id) FILTER (
        WHERE abs(corrected_grams - ai_grams) / GREATEST(ai_grams, 1.0) > 0.08
      )::integer,
      coalesce(avg(
        CASE WHEN ai_grams > 5 THEN LEAST(100.0, abs(corrected_grams - ai_grams) / ai_grams * 100.0) ELSE 0 END
      ), 0)
    INTO v_acc_cnt, v_corr_cnt, v_avg_err
    FROM public.food_ai_learning_events
    WHERE model_used = v_model
      AND consent_for_dataset = true;

    v_score := GREATEST(40.0, LEAST(99.5, 100.0 - (coalesce(v_avg_err, 0) * 0.65)));

    INSERT INTO public.food_model_accuracy_stats (
      model_used, confirmed_accurate_count, corrected_count,
      avg_abs_weight_error_pct, accuracy_score, updated_at
    )
    VALUES (
      v_model, coalesce(v_acc_cnt, 0), coalesce(v_corr_cnt, 0),
      round(coalesce(v_avg_err, 0)::numeric, 2), round(v_score::numeric, 2), now()
    )
    ON CONFLICT (model_used)
    DO UPDATE SET
      confirmed_accurate_count = EXCLUDED.confirmed_accurate_count,
      corrected_count = EXCLUDED.corrected_count,
      avg_abs_weight_error_pct = EXCLUDED.avg_abs_weight_error_pct,
      accuracy_score = EXCLUDED.accuracy_score,
      updated_at = now();
  END IF;

  -- Self-Healing SHA-256 Image Cache when server-verified Coach/Admin calibrates
  IF v_is_coach AND v_event_type = 'coach_verified' AND v_cache_key IS NOT NULL AND (p_payload ? 'healed_response_json') THEN
    UPDATE public.food_scan_cache
    SET
      response_json = p_payload->'healed_response_json',
      last_hit_at = now()
    WHERE cache_key = v_cache_key;
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'recorded', v_recorded,
    'coach_verified', (v_is_coach AND v_event_type = 'coach_verified')
  );
END;
$$;

-- Restrict RPC strictly to service_role (Edge Function analyzes JWT & consent first)
REVOKE EXECUTE ON FUNCTION public.record_food_learning_feedback(jsonb)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.record_food_learning_feedback(jsonb)
  TO service_role;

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

REVOKE ALL ON public.v_food_vision_gold_export FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.v_food_vision_gold_export TO service_role;
