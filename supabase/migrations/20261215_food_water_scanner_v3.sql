-- Food & Water Smart Scanner V3 (Team-AR)
-- Zero-downtime additive migration:
-- 1. Extends trainee_food_scans with hydration, source transparency, barcode, and image hash.
-- 2. Adds unified trainee_hydration_logs synced across FoodScanner, DietDashboard, and AthleticRecord.
-- 3. Adds shared nutrition_barcode_cache (Zero-AI OpenFoodFacts cache).
-- 4. Adds food_scan_cache (SHA-256 image deduplication cache).
-- 5. Adds trainee_ai_scan_usage (fair daily AI quota per trainee).

-- 1. Expand trainee_food_scans (additive & backward-compatible)
ALTER TABLE public.trainee_food_scans
  ADD COLUMN IF NOT EXISTS water_ml double precision NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS hydration_factor double precision NOT NULL DEFAULT 1.0,
  ADD COLUMN IF NOT EXISTS drink_type text,
  ADD COLUMN IF NOT EXISTS source_type text NOT NULL DEFAULT 'ai_plate',
  ADD COLUMN IF NOT EXISTS image_hash text,
  ADD COLUMN IF NOT EXISTS barcode text;

CREATE INDEX IF NOT EXISTS idx_trainee_food_scans_image_hash
  ON public.trainee_food_scans (image_hash)
  WHERE image_hash IS NOT NULL;

-- 2. Unified daily hydration log table
CREATE TABLE IF NOT EXISTS public.trainee_hydration_logs (
  id text PRIMARY KEY,
  trainee_id text NOT NULL,
  date_key text NOT NULL,
  water_ml double precision NOT NULL DEFAULT 0,
  raw_volume_ml double precision NOT NULL DEFAULT 0,
  drink_type text NOT NULL DEFAULT 'pure_water',
  label_ar text NOT NULL DEFAULT 'مياه',
  source_type text NOT NULL DEFAULT 'quick_tap',
  calories double precision NOT NULL DEFAULT 0,
  sugar_g double precision NOT NULL DEFAULT 0,
  logged_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_trainee_hydration_trainee_date
  ON public.trainee_hydration_logs (trainee_id, date_key, logged_at DESC);

-- 3. Shared verified barcode nutrition cache (0 AI cost)
CREATE TABLE IF NOT EXISTS public.nutrition_barcode_cache (
  barcode text PRIMARY KEY,
  product_name_ar text NOT NULL,
  product_name_en text,
  brand text,
  is_drink boolean NOT NULL DEFAULT false,
  water_ml double precision NOT NULL DEFAULT 0,
  serving_grams double precision NOT NULL DEFAULT 100,
  calories_per_100g double precision NOT NULL DEFAULT 0,
  protein_per_100g double precision NOT NULL DEFAULT 0,
  carbs_per_100g double precision NOT NULL DEFAULT 0,
  fats_per_100g double precision NOT NULL DEFAULT 0,
  saturated_fat_per_100g double precision NOT NULL DEFAULT 0,
  fiber_per_100g double precision NOT NULL DEFAULT 0,
  sugar_per_100g double precision NOT NULL DEFAULT 0,
  sodium_mg_per_100g double precision NOT NULL DEFAULT 0,
  allergens jsonb NOT NULL DEFAULT '[]'::jsonb,
  processing_level text NOT NULL DEFAULT 'minimally_processed',
  payload_json jsonb NOT NULL DEFAULT '{}'::jsonb,
  hits integer NOT NULL DEFAULT 1,
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 4. SHA-256 image analysis cache (prevents duplicate Vision AI calls)
CREATE TABLE IF NOT EXISTS public.food_scan_cache (
  cache_key text PRIMARY KEY,
  scan_mode text NOT NULL DEFAULT 'plate',
  locale text NOT NULL DEFAULT 'ar',
  model_used text,
  response_json jsonb NOT NULL,
  hit_count integer NOT NULL DEFAULT 1,
  created_at timestamptz NOT NULL DEFAULT now(),
  last_hit_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_food_scan_cache_last_hit
  ON public.food_scan_cache (last_hit_at DESC);

-- 5. Per-trainee daily AI quota counter (cached / barcode / water quick-tap are unlimited)
CREATE TABLE IF NOT EXISTS public.trainee_ai_scan_usage (
  trainee_id text NOT NULL,
  date_key text NOT NULL,
  ai_calls_used integer NOT NULL DEFAULT 0,
  last_call_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (trainee_id, date_key)
);

-- Enable Row Level Security
ALTER TABLE public.trainee_hydration_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.nutrition_barcode_cache ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.food_scan_cache ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.trainee_ai_scan_usage ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'trainee_hydration_logs'
      AND policyname = 'team_ar_hydration_logs_all'
  ) THEN
    CREATE POLICY team_ar_hydration_logs_all
      ON public.trainee_hydration_logs
      FOR ALL
      TO anon, authenticated
      USING (true)
      WITH CHECK (true);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'nutrition_barcode_cache'
      AND policyname = 'team_ar_barcode_cache_all'
  ) THEN
    CREATE POLICY team_ar_barcode_cache_all
      ON public.nutrition_barcode_cache
      FOR ALL
      TO anon, authenticated
      USING (true)
      WITH CHECK (true);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'food_scan_cache'
      AND policyname = 'team_ar_food_scan_cache_all'
  ) THEN
    CREATE POLICY team_ar_food_scan_cache_all
      ON public.food_scan_cache
      FOR ALL
      TO anon, authenticated
      USING (true)
      WITH CHECK (true);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'trainee_ai_scan_usage'
      AND policyname = 'team_ar_ai_scan_usage_all'
  ) THEN
    CREATE POLICY team_ar_ai_scan_usage_all
      ON public.trainee_ai_scan_usage
      FOR ALL
      TO anon, authenticated
      USING (true)
      WITH CHECK (true);
  END IF;
END
$$;
