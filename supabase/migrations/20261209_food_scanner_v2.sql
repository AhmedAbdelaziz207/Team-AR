-- Food Scanner V2 (تطوير ميزة تصوير الأكل بدقة >95% ومطابقة الخطة الغذائية)
-- Idempotent migration storing synced food scans and smart meal swaps for Trainee & Coach.

CREATE TABLE IF NOT EXISTS public.trainee_food_scans (
  id text PRIMARY KEY,
  trainee_id text NOT NULL,
  scanned_at timestamptz NOT NULL DEFAULT now(),
  date_key text NOT NULL,
  scan_mode text NOT NULL DEFAULT 'plate',
  meal_name_ar text NOT NULL,
  meal_name_en text,
  estimated_weight_grams double precision NOT NULL DEFAULT 0,
  total_calories double precision NOT NULL DEFAULT 0,
  protein_g double precision NOT NULL DEFAULT 0,
  carbs_g double precision NOT NULL DEFAULT 0,
  fats_g double precision NOT NULL DEFAULT 0,
  saturated_fat_g double precision NOT NULL DEFAULT 0,
  fiber_g double precision NOT NULL DEFAULT 0,
  sugar_g double precision NOT NULL DEFAULT 0,
  sodium_mg double precision NOT NULL DEFAULT 0,
  health_score integer NOT NULL DEFAULT 7,
  confidence_score integer NOT NULL DEFAULT 85,
  health_verdict text NOT NULL DEFAULT 'moderate',
  plan_match_status text NOT NULL DEFAULT 'no_plan',
  matched_meal_label text,
  adopted_as_meal_id text,
  adopted_as_meal_label text,
  allergy_warnings jsonb NOT NULL DEFAULT '[]'::jsonb,
  payload_json jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_trainee_food_scans_trainee_date
  ON public.trainee_food_scans (trainee_id, scanned_at DESC);

CREATE INDEX IF NOT EXISTS idx_trainee_food_scans_trainee_date_key
  ON public.trainee_food_scans (trainee_id, date_key);

ALTER TABLE public.trainee_food_scans ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'trainee_food_scans'
      AND policyname = 'team_ar_food_scans_all'
  ) THEN
    CREATE POLICY team_ar_food_scans_all
      ON public.trainee_food_scans
      FOR ALL
      TO anon, authenticated
      USING (true)
      WITH CHECK (true);
  END IF;
END
$$;
