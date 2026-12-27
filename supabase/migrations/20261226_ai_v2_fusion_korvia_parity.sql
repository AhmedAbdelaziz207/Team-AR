-- =============================================================================
-- Team-AR x KORVIA AI 2.5 Fusion Migration
-- 1. Expanded Egyptian & Arabic Food Catalog (household units + cooking modifiers)
-- 2. Private Trainee AI Threads (strict owner-only RLS — Coach cannot SELECT)
-- 3. Structured Coach-First Change & Swap Requests (ai_change_requests)
-- 4. Hybrid Coach DNA Vault + Auto-Extracted Rule Proposals (ai_coach_dna_rules)
-- 5. Layer-3 Gold Dataset View for VLM Fine-Tuning Export (v_food_vision_gold_export)
-- 6. New Feature Flags (default OFF — kill_switch remains true!)
-- =============================================================================

-- 1) Upgrade ai_food_catalog with household grams & cooking modifiers + Egyptian dishes
ALTER TABLE public.ai_food_catalog
  ADD COLUMN IF NOT EXISTS household_grams numeric NOT NULL DEFAULT 100,
  ADD COLUMN IF NOT EXISTS cooking_modifiers jsonb NOT NULL DEFAULT '{}'::jsonb;

INSERT INTO public.ai_food_catalog (
  id, name_ar, category, serving_label, household_grams,
  calories, protein_g, carbs_g, fat_g, diet_tags, cooking_modifiers
) VALUES
  ('eg_foul_plain', 'فول مدمس سادة', 'protein', 'طبق متوسط (180 جم)', 180, 198, 13.7, 35.3, 0.9, ARRAY['vegan','vegetarian','dairy_free','gluten_free','halal'], '{"oil_1tsp_kcal":45,"tahini_1tbsp_kcal":89}'),
  ('eg_foul_oil', 'فول بالزيت والليمون', 'protein', 'طبق متوسط (190 جم)', 190, 295, 14.1, 35.7, 10.6, ARRAY['vegan','vegetarian','dairy_free','gluten_free','halal'], '{"no_oil_delta_kcal":-85}'),
  ('eg_foul_eggs', 'فول بالبيض المسلوق', 'protein', 'طبق متوسط (220 جم)', 220, 326, 22.4, 30.8, 12.8, ARRAY['vegetarian','dairy_free','gluten_free','halal'], '{"ghee_1tsp_kcal":45}'),
  ('eg_taameya_fried', 'طعمية مصرية مقلية', 'protein', '3 أقراص (105 جم)', 105, 350, 14.0, 33.4, 18.7, ARRAY['vegan','vegetarian','dairy_free','gluten_free','halal'], '{"air_fried_ratio":0.65}'),
  ('eg_taameya_airfried', 'طعمية إيرفراير / فرن', 'protein', '3 أقراص (105 جم)', 105, 226, 14.5, 33.6, 4.4, ARRAY['vegan','vegetarian','dairy_free','gluten_free','halal'], '{}'),
  ('eg_baladi_bread', 'عيش بلدي مصري', 'carbs', 'رغيف متوسط (90 جم)', 90, 230, 7.9, 46.4, 1.4, ARRAY['vegan','vegetarian','dairy_free','halal'], '{"half_loaf_g":45,"quarter_loaf_g":22.5}'),
  ('eg_sinn_bread', 'عيش سن بالردة', 'carbs', 'رغيف سن (65 جم)', 65, 151, 6.4, 28.9, 1.4, ARRAY['vegan','vegetarian','dairy_free','halal'], '{}'),
  ('eg_rice_vermicelli', 'أرز مصري بالشعرية', 'carbs', 'طبق صغير (150 جم)', 150, 243, 4.8, 45.8, 4.7, ARRAY['vegan','vegetarian','dairy_free','gluten_free','halal'], '{"no_oil_delta_kcal":-35}'),
  ('eg_sayadia_rice', 'أرز صيادية بالبصل', 'carbs', 'طبق متوسط (180 جم)', 180, 302, 5.6, 55.8, 6.5, ARRAY['vegan','vegetarian','dairy_free','gluten_free','halal'], '{}'),
  ('eg_koshary_plate', 'كشري مصري متكامل', 'carbs', 'علبة متوسطة (350 جم)', 350, 574, 19.6, 105.7, 8.4, ARRAY['vegan','vegetarian','dairy_free','halal'], '{"fried_onion_extra_kcal":65}'),
  ('eg_pasta_red', 'مكرونة بالصلصة الحمراء', 'carbs', 'طبق متوسط (220 جم)', 220, 326, 10.6, 60.5, 4.8, ARRAY['vegan','vegetarian','dairy_free','halal'], '{}'),
  ('eg_macaroni_bechamel', 'مكرونة بالبشاميل', 'carbs', 'قطعة متوسطة (240 جم)', 240, 516, 22.1, 51.6, 24.5, ARRAY['halal'], '{}'),
  ('eg_quraish_cheese', 'جبنة قريش فلاحي', 'protein', 'قطعة متوسطة (150 جم)', 150, 147, 25.8, 5.1, 2.7, ARRAY['vegetarian','gluten_free','halal'], '{"olive_oil_1tsp_kcal":45}'),
  ('eg_shakshuka', 'شكشوكة بالبيض والطماطم', 'protein', 'طبق متوسط (200 جم)', 200, 264, 17.0, 11.6, 16.8, ARRAY['vegetarian','gluten_free','halal'], '{}'),
  ('eg_grilled_chicken', 'صدور فراخ مشوية صافي', 'protein', 'صدر متوسط (160 جم)', 160, 264, 49.6, 0.0, 5.8, ARRAY['dairy_free','gluten_free','halal'], '{}'),
  ('eg_shish_tawook', 'شيش طاووق مشوي', 'protein', 'سيخان (180 جم)', 180, 333, 45.9, 4.5, 14.0, ARRAY['dairy_free','gluten_free','halal'], '{}'),
  ('eg_pane_airfried', 'فراخ بانيه إيرفراير', 'protein', 'قطعتان (160 جم)', 160, 328, 40.0, 21.6, 8.6, ARRAY['dairy_free','halal'], '{}'),
  ('eg_kofta_grilled', 'كفتة لحم مشوية على الفحم', 'protein', '3 أصابع (150 جم)', 150, 383, 34.2, 3.8, 25.2, ARRAY['dairy_free','gluten_free','halal'], '{}'),
  ('eg_alex_liver', 'كبدة إسكندراني بالفلفل', 'protein', 'طبق متوسط (160 جم)', 160, 312, 38.1, 7.2, 14.1, ARRAY['dairy_free','gluten_free','halal'], '{}'),
  ('eg_tilapia_grilled', 'سمك بلطي مشوي بالردة', 'protein', 'سمكة متوسطة (180 جم)', 180, 230, 47.2, 0.0, 4.7, ARRAY['dairy_free','gluten_free','halal'], '{}'),
  ('eg_tuna_drained', 'تونة قطع مصفاة من الزيت', 'protein', 'علبة مصفاة (120 جم)', 120, 146, 32.4, 0.0, 1.7, ARRAY['dairy_free','gluten_free','halal'], '{}'),
  ('eg_molokhia', 'ملوخية خضراء مطبوخة', 'veggies', 'طبق متوسط (200 جم)', 200, 118, 6.4, 11.2, 5.4, ARRAY['dairy_free','gluten_free','halal'], '{"ghee_tasha_kcal":55}'),
  ('eg_okra_stew', 'بامية بالصلصة بدون لحم', 'veggies', 'طبق متوسط (200 جم)', 200, 134, 4.2, 20.6, 4.0, ARRAY['vegan','vegetarian','dairy_free','gluten_free','halal'], '{}'),
  ('eg_lentil_soup', 'شوربة عدس أصفر', 'protein', 'سلطانية (250 جم)', 250, 230, 13.5, 35.5, 4.5, ARRAY['vegan','vegetarian','dairy_free','gluten_free','halal'], '{}'),
  ('eg_mahshi_mix', 'محشي مشكل (كرنب/ورق عنب/كوسة)', 'carbs', '8 أصابع (200 جم)', 200, 290, 6.2, 46.0, 9.0, ARRAY['vegetarian','dairy_free','gluten_free','halal'], '{}'),
  ('eg_hawawshi', 'حواوشي بلدي في الفرن', 'protein', 'رغيف متوسط (210 جم)', 210, 525, 29.0, 54.0, 21.0, ARRAY['dairy_free','halal'], '{}'),
  ('ar_kabsa_chicken', 'كبسة دجاج بالأرز البسمتي', 'carbs', 'وجبة متوسطة (320 جم)', 320, 545, 36.0, 62.0, 16.0, ARRAY['dairy_free','gluten_free','halal'], '{}'),
  ('ar_hummus', 'حمص بالطحينة', 'fats', '3 ملاعق (90 جم)', 90, 189, 7.1, 14.9, 11.9, ARRAY['vegan','vegetarian','dairy_free','gluten_free','halal'], '{}'),
  ('eg_whey_scoop', 'سكوب واي بروتين بالماء', 'protein', 'سكوب (32 جم)', 32, 122, 24.5, 2.8, 1.4, ARRAY['vegetarian','gluten_free','halal'], '{}')
ON CONFLICT (id) DO UPDATE SET
  household_grams = EXCLUDED.household_grams,
  cooking_modifiers = EXCLUDED.cooking_modifiers;

-- 2) Private Trainee AI Companion Threads & Messages (Coach NEVER has SELECT!)
CREATE TABLE IF NOT EXISTS public.trainee_ai_threads (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trainee_id text NOT NULL,
  title text NOT NULL DEFAULT 'محادثتي الخاصة مع المساعد',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_trainee_ai_threads_owner
  ON public.trainee_ai_threads (trainee_id, updated_at DESC);

CREATE TABLE IF NOT EXISTS public.trainee_ai_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  thread_id uuid NOT NULL REFERENCES public.trainee_ai_threads(id) ON DELETE CASCADE,
  trainee_id text NOT NULL,
  sender_role text NOT NULL CHECK (sender_role IN ('trainee', 'assistant')),
  body text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_trainee_ai_messages_thread
  ON public.trainee_ai_messages (thread_id, created_at ASC);

-- 3) Structured Coach-First Change & Food-Swap Requests
CREATE TABLE IF NOT EXISTS public.ai_change_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  coach_id text NOT NULL,
  trainee_id text NOT NULL,
  trainee_name text NOT NULL DEFAULT 'متدرب',
  request_type text NOT NULL CHECK (request_type IN ('workout_swap', 'nutrition_swap', 'plan_adjustment', 'pain_alert')),
  title text NOT NULL,
  details text NOT NULL DEFAULT '',
  structured_context jsonb NOT NULL DEFAULT '{}'::jsonb,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'declined')),
  coach_reply text,
  created_at timestamptz NOT NULL DEFAULT now(),
  resolved_at timestamptz
);
CREATE INDEX IF NOT EXISTS idx_ai_change_requests_coach
  ON public.ai_change_requests (coach_id, status, created_at DESC);

-- 4) Hybrid Coach DNA Rules (Explicit + Auto-Extracted from >=3 repeated Coach Edits)
CREATE TABLE IF NOT EXISTS public.ai_coach_dna_rules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  coach_id text NOT NULL,
  category text NOT NULL DEFAULT 'general' CHECK (category IN ('training', 'nutrition', 'communication', 'general')),
  rule_text text NOT NULL,
  source text NOT NULL DEFAULT 'manual' CHECK (source IN ('manual', 'auto_extracted')),
  evidence_count integer NOT NULL DEFAULT 1,
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'proposed', 'dismissed')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_ai_coach_dna_coach_status
  ON public.ai_coach_dna_rules (coach_id, status, updated_at DESC);

-- 5) Layer-3 Gold Dataset Export View (Coach-verified or >=5 contributor consensus)
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.tables
    WHERE table_schema = 'public' AND table_name = 'food_learned_priors'
  ) THEN
    EXECUTE $view$
      CREATE OR REPLACE VIEW public.v_food_vision_gold_export AS
      SELECT
        food_key,
        display_name_ar,
        display_name_en,
        scan_mode,
        kcal_per_100g,
        protein_per_100g,
        carbs_per_100g,
        fats_per_100g,
        portion_scale_factor,
        typical_grams,
        distinct_contributors,
        is_coach_verified,
        updated_at
      FROM public.food_learned_priors
      WHERE is_coach_verified = true OR distinct_contributors >= 5;
    $view$;
  END IF;
END $$;

-- 6) Extend default ai_feature_configs JSON flags with new fusion capabilities (ALL DEFAULT FALSE!)
UPDATE public.ai_feature_configs
SET flags = COALESCE(flags, '{}'::jsonb) || '{
  "ai_exercise_explainer": false,
  "ai_change_requests": false,
  "ai_coach_dna_vault": false,
  "ai_friday_triage": false,
  "ai_macro_rescue": false
}'::jsonb
WHERE id = 'default';

-- 7) Enable RLS (Gateway service_role enforces strict ownership; zero public SELECT on private threads)
ALTER TABLE public.trainee_ai_threads ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.trainee_ai_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_change_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_coach_dna_rules ENABLE ROW LEVEL SECURITY;
