-- Food & Water Smart Scanner V4: Closed-Loop Self-Learning Flywheel
-- 1. food_ai_learning_events: Immutable per-scan delta ledger (AI prediction vs human calibration).
-- 2. food_learned_priors: Self-growing reference table powered by Coach Verification + >=5 User Median Consensus.
-- 3. food_model_accuracy_stats: Live empirical accuracy leaderboard per Vision AI model.
-- 4. record_food_learning_feedback(jsonb): Atomic anti-poisoning RPC with physics bounds & cache self-healing.

CREATE TABLE IF NOT EXISTS public.food_ai_learning_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  scan_id text NOT NULL,
  trainee_id text NOT NULL,
  actor_role text NOT NULL DEFAULT 'trainee',
  event_type text NOT NULL,
  food_key text NOT NULL,
  display_name_ar text NOT NULL,
  display_name_en text NOT NULL DEFAULT '',
  scan_mode text NOT NULL DEFAULT 'plate',
  model_used text,
  provider_used text,
  image_hash text,
  ai_grams double precision NOT NULL DEFAULT 0,
  corrected_grams double precision NOT NULL DEFAULT 0,
  kcal_per_100g double precision NOT NULL DEFAULT 0,
  protein_per_100g double precision NOT NULL DEFAULT 0,
  carbs_per_100g double precision NOT NULL DEFAULT 0,
  fats_per_100g double precision NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT uq_learning_scan_user_food_type UNIQUE (scan_id, trainee_id, food_key, event_type)
);

CREATE INDEX IF NOT EXISTS idx_food_learning_events_food_key
  ON public.food_ai_learning_events (food_key, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_food_learning_events_trainee
  ON public.food_ai_learning_events (trainee_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_food_learning_events_model
  ON public.food_ai_learning_events (model_used, created_at DESC)
  WHERE model_used IS NOT NULL;

CREATE TABLE IF NOT EXISTS public.food_learned_priors (
  food_key text PRIMARY KEY,
  display_name_ar text NOT NULL,
  display_name_en text NOT NULL DEFAULT '',
  scan_mode text NOT NULL DEFAULT 'plate',
  kcal_per_100g double precision NOT NULL DEFAULT 0,
  protein_per_100g double precision NOT NULL DEFAULT 0,
  carbs_per_100g double precision NOT NULL DEFAULT 0,
  fats_per_100g double precision NOT NULL DEFAULT 0,
  portion_scale_factor double precision NOT NULL DEFAULT 1.0,
  typical_grams double precision NOT NULL DEFAULT 100,
  distinct_contributors integer NOT NULL DEFAULT 1,
  is_coach_verified boolean NOT NULL DEFAULT false,
  status text NOT NULL DEFAULT 'candidate',
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_food_learned_priors_active
  ON public.food_learned_priors (status, is_coach_verified DESC, distinct_contributors DESC);

CREATE TABLE IF NOT EXISTS public.food_model_accuracy_stats (
  model_used text PRIMARY KEY,
  confirmed_accurate_count integer NOT NULL DEFAULT 0,
  corrected_count integer NOT NULL DEFAULT 0,
  avg_abs_weight_error_pct double precision NOT NULL DEFAULT 0,
  accuracy_score double precision NOT NULL DEFAULT 90.0,
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.food_ai_learning_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.food_learned_priors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.food_model_accuracy_stats ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'food_ai_learning_events'
      AND policyname = 'team_ar_food_learning_events_all'
  ) THEN
    CREATE POLICY team_ar_food_learning_events_all
      ON public.food_ai_learning_events FOR ALL TO anon, authenticated
      USING (true) WITH CHECK (true);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'food_learned_priors'
      AND policyname = 'team_ar_food_learned_priors_read'
  ) THEN
    CREATE POLICY team_ar_food_learned_priors_read
      ON public.food_learned_priors FOR SELECT TO anon, authenticated
      USING (true);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'food_model_accuracy_stats'
      AND policyname = 'team_ar_food_model_stats_read'
  ) THEN
    CREATE POLICY team_ar_food_model_stats_read
      ON public.food_model_accuracy_stats FOR SELECT TO anon, authenticated
      USING (true);
  END IF;
END
$$;

CREATE OR REPLACE FUNCTION public.record_food_learning_feedback(
  p_payload jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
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
      kcal_per_100g, protein_per_100g, carbs_per_100g, fats_per_100g, created_at
    )
    VALUES (
      v_scan_id, v_trainee_id, v_role, v_event_type, v_food_key,
      v_name_ar, v_name_en, v_scan_mode, v_model, v_provider,
      v_hash, GREATEST(0, v_ai_g), v_corr_g,
      v_kcal100, v_p100, v_c100, v_f100, now()
    )
    ON CONFLICT (scan_id, trainee_id, food_key, event_type)
    DO UPDATE SET
      corrected_grams = EXCLUDED.corrected_grams,
      kcal_per_100g = EXCLUDED.kcal_per_100g,
      protein_per_100g = EXCLUDED.protein_per_100g,
      carbs_per_100g = EXCLUDED.carbs_per_100g,
      fats_per_100g = EXCLUDED.fats_per_100g,
      created_at = now();

    v_recorded := v_recorded + 1;

    -- Immediate Golden Promotion when verified by Coach/Admin
    IF v_is_coach AND v_event_type = 'coach_verified' THEN
      v_med_scale := CASE
        WHEN v_ai_g > 5 THEN LEAST(1.65, GREATEST(0.55, v_corr_g / v_ai_g))
        ELSE 1.0
      END;

      INSERT INTO public.food_learned_priors (
        food_key, display_name_ar, display_name_en, scan_mode,
        kcal_per_100g, protein_per_100g, carbs_per_100g, fats_per_100g,
        portion_scale_factor, typical_grams, distinct_contributors,
        is_coach_verified, status, updated_at
      )
      VALUES (
        v_food_key, v_name_ar, v_name_en, v_scan_mode,
        round(v_kcal100::numeric, 1), round(v_p100::numeric, 1),
        round(v_c100::numeric, 1), round(v_f100::numeric, 1),
        round(v_med_scale::numeric, 3), round(v_corr_g::numeric, 1),
        1, true, 'active', now()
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
        is_coach_verified = true,
        status = 'active',
        updated_at = now();
    ELSE
      -- Anti-Poisoning Crowd Median across DISTINCT trainees (1 vote per trainee)
      WITH per_user_latest AS (
        SELECT DISTINCT ON (trainee_id)
          trainee_id, ai_grams, corrected_grams,
          kcal_per_100g, protein_per_100g, carbs_per_100g, fats_per_100g
        FROM public.food_ai_learning_events
        WHERE food_key = v_food_key AND trainee_id <> 'guest'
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
          is_coach_verified, status, updated_at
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
          status = CASE
            WHEN public.food_learned_priors.is_coach_verified OR EXCLUDED.distinct_contributors >= 5 THEN 'active'
            ELSE 'candidate'
          END,
          updated_at = now();
      END IF;
    END IF;
  END LOOP;

  -- Update Model Accuracy Leaderboard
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
    WHERE model_used = v_model;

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

  -- Self-Healing SHA-256 Image Cache when Coach/Admin verifies or calibrates
  IF v_is_coach AND v_cache_key IS NOT NULL AND (p_payload ? 'healed_response_json') THEN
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

GRANT EXECUTE ON FUNCTION public.record_food_learning_feedback(jsonb)
  TO anon, authenticated, service_role;
