-- =============================================================================
-- Team-AR AI Assistant — Full Pre-Baked Dark Launch Schema (17 Features)
-- Hard Rule: Default state is 100% OFF (kill_switch = true, all flags = false).
-- Flip flags later in seconds WITHOUT any app store update or Shorebird patch.
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1) Remote Feature Flag Config (Singleton Row: id = 'default')
CREATE TABLE IF NOT EXISTS public.ai_feature_configs (
  id text PRIMARY KEY DEFAULT 'default',
  kill_switch boolean NOT NULL DEFAULT true,
  ai_enabled_android boolean NOT NULL DEFAULT false,
  ai_enabled_ios boolean NOT NULL DEFAULT false,
  rollout_percent integer NOT NULL DEFAULT 0 CHECK (rollout_percent BETWEEN 0 AND 100),
  allowed_user_ids text[] NOT NULL DEFAULT ARRAY[]::text[],
  prompt_version text NOT NULL DEFAULT 'v1',
  inactivity_hours integer NOT NULL DEFAULT 48,
  high_risk_days integer NOT NULL DEFAULT 7,
  medium_risk_days integer NOT NULL DEFAULT 4,
  hourly_rate_limit integer NOT NULL DEFAULT 60,
  flags jsonb NOT NULL DEFAULT '{
    "ai_suggest_reply": false,
    "ai_tone_adaptation": false,
    "ai_workout_reminder": false,
    "ai_meal_appointment_reminder": false,
    "ai_faq_auto_reply": false,
    "ai_inactivity_nudge": false,
    "ai_trainee_status": false,
    "ai_priority_alerts": false,
    "ai_weekly_summary": false,
    "ai_compare_weeks": false,
    "ai_plan_workout": false,
    "ai_plan_nutrition": false,
    "ai_plan_edit": false,
    "ai_exercise_alternatives": false,
    "ai_metrics": false,
    "ai_trainee_lookup": false,
    "ai_voice_commands": false
  }'::jsonb,
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.ai_feature_configs (id)
VALUES ('default')
ON CONFLICT (id) DO NOTHING;

-- 2) Server-side versioned prompts (editable with zero app release)
CREATE TABLE IF NOT EXISTS public.ai_prompt_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  version text NOT NULL,
  prompt_key text NOT NULL,
  system_text text NOT NULL,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (version, prompt_key)
);

-- 3) Coach-approved FAQ library (Feature 5) & unmatched escalations
CREATE TABLE IF NOT EXISTS public.ai_coach_faqs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  coach_id text NOT NULL,
  question text NOT NULL,
  answer text NOT NULL,
  keywords text[] NOT NULL DEFAULT ARRAY[]::text[],
  is_active boolean NOT NULL DEFAULT true,
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_ai_coach_faqs_coach
  ON public.ai_coach_faqs (coach_id, is_active);

CREATE TABLE IF NOT EXISTS public.ai_faq_escalations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  coach_id text NOT NULL,
  trainee_id text NOT NULL,
  question text NOT NULL,
  status text NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'answered', 'dismissed')),
  created_at timestamptz NOT NULL DEFAULT now()
);

-- 4) Authoritative Exercise Catalog (Features 11 & 14 — zero hallucinated IDs)
CREATE TABLE IF NOT EXISTS public.ai_exercise_catalog (
  id text PRIMARY KEY,
  name_ar text NOT NULL,
  name_en text NOT NULL,
  primary_muscle text NOT NULL,
  equipment text NOT NULL,
  level text NOT NULL DEFAULT 'beginner' CHECK (level IN ('beginner', 'intermediate', 'advanced')),
  default_sets integer NOT NULL DEFAULT 3,
  default_reps text NOT NULL DEFAULT '10-12',
  rest_seconds integer NOT NULL DEFAULT 90,
  video_url text,
  tip_ar text
);
CREATE INDEX IF NOT EXISTS idx_ai_ex_catalog_muscle
  ON public.ai_exercise_catalog (primary_muscle, equipment, level);

INSERT INTO public.ai_exercise_catalog (id, name_ar, name_en, primary_muscle, equipment, level, default_sets, default_reps, rest_seconds, tip_ar) VALUES
  ('ex_chest_bb_bench', 'ضغط صدر بالبار مستوي', 'Barbell Bench Press', 'chest', 'barbell', 'intermediate', 4, '8-10', 120, 'ثبّت لوحي الكتف للخلف وتحكم بالنزول.'),
  ('ex_chest_db_press', 'ضغط صدر بالدمبل مستوي', 'Dumbbell Bench Press', 'chest', 'dumbbell', 'beginner', 3, '10-12', 90, 'انزل ببطء حتى مستوى الصدر ثم ادفع للأعلى بثبات.'),
  ('ex_chest_pushup', 'ضغط بوزن الجسم', 'Push Up', 'chest', 'bodyweight', 'beginner', 3, '10-15', 60, 'حافظ على استقامة الظهر والبطن مشدودة.'),
  ('ex_chest_band_press', 'ضغط صدر بحبل المقاومة', 'Resistance Band Chest Press', 'chest', 'band', 'beginner', 3, '12-15', 60, 'اعصر عضلة الصدر في نهاية الحركة.'),
  ('ex_chest_incline_db', 'ضغط صدر عالي بالدمبل', 'Incline Dumbbell Press', 'chest', 'dumbbell', 'intermediate', 3, '10-12', 90, 'اضبط الدكة على زاوية 30 درجة.'),
  ('ex_back_pullup', 'عقلة', 'Pull Up', 'back', 'bodyweight', 'intermediate', 3, '6-10', 120, 'اسحب صدرك نحو البار بدون أرجحة.'),
  ('ex_back_db_row', 'تجديف دمبل فردي', 'One-Arm Dumbbell Row', 'back', 'dumbbell', 'beginner', 3, '10-12', 75, 'اسحب الكوع نحو الخصر وثبّت الجذع.'),
  ('ex_back_bb_row', 'تجديف بالبار', 'Barbell Bent-Over Row', 'back', 'barbell', 'intermediate', 4, '8-10', 120, 'حافظ على الظهر مستقيماً ومشدوداً.'),
  ('ex_back_band_row', 'تجديف بحبل المقاومة', 'Resistance Band Row', 'back', 'band', 'beginner', 3, '12-15', 60, 'ثبّت الكتفين للأسفل واسحب ببطء.'),
  ('ex_back_lat_pulldown', 'سحب علوي للظهر', 'Lat Pulldown', 'back', 'machine', 'beginner', 3, '10-12', 90, 'اسحب البار لأعلى الصدر مع فتح المرفقين قليلاً.'),
  ('ex_legs_bb_squat', 'سكوات بالبار', 'Barbell Back Squat', 'legs', 'barbell', 'intermediate', 4, '6-10', 150, 'وزّع الوزن على كامل القدم وحافظ على الركبة بمحاذاة الأصابع.'),
  ('ex_legs_goblet_squat', 'جوبلت سكوات بالدمبل', 'Goblet Squat', 'legs', 'dumbbell', 'beginner', 3, '10-12', 90, 'امسك الدمبل قريباً من الصدر وانزل بتحكم.'),
  ('ex_legs_bw_squat', 'سكوات بوزن الجسم', 'Bodyweight Squat', 'legs', 'bodyweight', 'beginner', 3, '15-20', 60, 'انزل ببطء واصعد بدفع من الكعبين.'),
  ('ex_legs_lunge_bw', 'لانجز بوزن الجسم', 'Bodyweight Walking Lunges', 'legs', 'bodyweight', 'beginner', 3, '12 لكل رجل', 75, 'حافظ على توازن الجذع والركبة الخلفية قريبة من الأرض.'),
  ('ex_legs_db_rdl', 'ديدلفت روماني بالدمبل', 'Dumbbell RDL', 'legs', 'dumbbell', 'beginner', 3, '10-12', 90, 'ارجع بالحوض للخلف مع ثني خفيف في الركبة.'),
  ('ex_legs_band_squat', 'سكوات بحبل المقاومة', 'Banded Squat', 'legs', 'band', 'beginner', 3, '12-15', 60, 'ادفع الركبتين للخارج قليلاً ضد المقاومة.'),
  ('ex_shoulders_ohp_bb', 'ضغط كتف بالبار واقف', 'Barbell Overhead Press', 'shoulders', 'barbell', 'intermediate', 4, '8-10', 120, 'شد عضلات البطن ولا تقوّس أسفل الظهر.'),
  ('ex_shoulders_db_press', 'ضغط كتف بالدمبل', 'Dumbbell Shoulder Press', 'shoulders', 'dumbbell', 'beginner', 3, '10-12', 90, 'ادفع للأعلى بسلاسة دون قفل المرفق.'),
  ('ex_shoulders_lat_raise', 'رفرفة جانبي بالدمبل', 'Dumbbell Lateral Raise', 'shoulders', 'dumbbell', 'beginner', 3, '12-15', 60, 'استخدم وزناً خفيفاً وتحكم في النزول.'),
  ('ex_shoulders_pike', 'ضغط بايك بوزن الجسم', 'Pike Push Up', 'shoulders', 'bodyweight', 'intermediate', 3, '8-12', 75, 'ارفع الحوض للأعلى وانزل برأسك بين اليدين.'),
  ('ex_shoulders_band_raise', 'رفرفة جانبي بحبل المقاومة', 'Banded Lateral Raise', 'shoulders', 'band', 'beginner', 3, '15', 60, 'حافظ على شد الحبل طوال الحركة.'),
  ('ex_arms_bb_curl', 'بايسبس بالبار', 'Barbell Curl', 'arms', 'barbell', 'beginner', 3, '10-12', 60, 'ثبّت المرفقين بجانب الجسم.'),
  ('ex_arms_db_curl', 'بايسبس بالدمبل', 'Dumbbell Curl', 'arms', 'dumbbell', 'beginner', 3, '10-12', 60, 'تجنب أرجحة الظهر أثناء الرفع.'),
  ('ex_arms_tricep_dips', 'ترايسبس ديبس على بنش', 'Bench Dips', 'arms', 'bodyweight', 'beginner', 3, '10-15', 60, 'انزل ببطء بزاوية مريحة للكتف.'),
  ('ex_arms_band_curl', 'بايسبس بحبل المقاومة', 'Band Bicep Curl', 'arms', 'band', 'beginner', 3, '12-15', 60, 'توقف ثانية في أعلى نقطة للانقباض.'),
  ('ex_core_plank', 'بلانك', 'Plank', 'core', 'bodyweight', 'beginner', 3, '40-60 ثانية', 45, 'تنفس بهدوء وحافظ على خط مستقيم.'),
  ('ex_core_crunch', 'طحن بطن', 'Ab Crunch', 'core', 'bodyweight', 'beginner', 3, '15-20', 45, 'لا تسحب رقبتك بيديك.'),
  ('ex_cardio_brisk_walk', 'مشي سريع', 'Brisk Walk', 'cardio', 'bodyweight', 'beginner', 1, '25 دقيقة', 0, 'إيقاع ثابت يسمح بالكلام بجمل قصيرة.')
ON CONFLICT (id) DO NOTHING;

-- 5) Authoritative Local Food Catalog (Feature 12)
CREATE TABLE IF NOT EXISTS public.ai_food_catalog (
  id text PRIMARY KEY,
  name_ar text NOT NULL,
  category text NOT NULL,
  serving_label text NOT NULL,
  calories numeric NOT NULL,
  protein_g numeric NOT NULL,
  carbs_g numeric NOT NULL,
  fat_g numeric NOT NULL,
  diet_tags text[] NOT NULL DEFAULT ARRAY[]::text[]
);

INSERT INTO public.ai_food_catalog (id, name_ar, category, serving_label, calories, protein_g, carbs_g, fat_g, diet_tags) VALUES
  ('fd_oats', 'شوفان بالماء', 'carbs', '60 جم', 230, 8, 40, 4, ARRAY['vegetarian','dairy_free','halal']),
  ('fd_eggs', 'بيض مسلوق', 'protein', '3 بيضات', 230, 19, 1, 16, ARRAY['vegetarian','gluten_free','halal']),
  ('fd_foul', 'فول مدمس بدون زيت زائد', 'protein', '150 جم', 180, 11, 28, 2, ARRAY['vegan','vegetarian','dairy_free','gluten_free','halal']),
  ('fd_cottage', 'جبن قريش', 'protein', '150 جم', 145, 21, 5, 4, ARRAY['vegetarian','gluten_free','halal']),
  ('fd_chicken', 'صدور فراخ مشوية', 'protein', '150 جم', 248, 46, 0, 5, ARRAY['dairy_free','gluten_free','halal']),
  ('fd_fish', 'سمك مشوي (بلطي/ماكريل)', 'protein', '180 جم', 260, 38, 0, 11, ARRAY['dairy_free','gluten_free','halal']),
  ('fd_beef_lean', 'لحم بقري قليل الدهن', 'protein', '150 جم', 280, 39, 0, 13, ARRAY['dairy_free','gluten_free','halal']),
  ('fd_rice', 'أرز بسمتي مطبوخ', 'carbs', '180 جم', 234, 5, 50, 1, ARRAY['vegan','vegetarian','dairy_free','gluten_free','halal']),
  ('fd_sweet_potato', 'بطاطا حلوة مشوية', 'carbs', '200 جم', 180, 4, 41, 0, ARRAY['vegan','vegetarian','dairy_free','gluten_free','halal']),
  ('fd_salad', 'سلطة خضراء مشكلة', 'veggies', 'طبق كبير', 65, 2, 12, 1, ARRAY['vegan','vegetarian','dairy_free','gluten_free','halal']),
  ('fd_greek_yogurt', 'زبادي يوناني لايت', 'protein', '170 جم', 120, 17, 7, 2, ARRAY['vegetarian','gluten_free','halal']),
  ('fd_almonds', 'لوز نيء', 'fats', '20 جم', 116, 4, 4, 10, ARRAY['vegan','vegetarian','dairy_free','gluten_free','halal']),
  ('fd_banana', 'موزة متوسطة', 'fruit', '1 حبة', 105, 1, 27, 0, ARRAY['vegan','vegetarian','dairy_free','gluten_free','halal']),
  ('fd_tuna', 'تونة مصفاة في ماء', 'protein', '140 جم', 165, 36, 0, 2, ARRAY['dairy_free','gluten_free','halal'])
ON CONFLICT (id) DO NOTHING;

-- 6) Plan Revisions for Preview -> Confirm -> Apply -> Undo (Features 13 & 17)
CREATE TABLE IF NOT EXISTS public.ai_plan_revisions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  plan_type text NOT NULL CHECK (plan_type IN ('workout', 'nutrition')),
  plan_id text NOT NULL,
  trainee_id text NOT NULL,
  coach_id text NOT NULL,
  version_number integer NOT NULL DEFAULT 1,
  previous_snapshot jsonb NOT NULL DEFAULT '{}'::jsonb,
  new_snapshot jsonb NOT NULL DEFAULT '{}'::jsonb,
  change_summary text NOT NULL DEFAULT '',
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'applied', 'undone', 'cancelled')),
  created_at timestamptz NOT NULL DEFAULT now(),
  applied_at timestamptz,
  undone_at timestamptz
);
CREATE INDEX IF NOT EXISTS idx_ai_plan_rev_lookup
  ON public.ai_plan_revisions (trainee_id, plan_type, created_at DESC);

-- 7) Stored Weekly Summary Snapshots (Feature 9)
CREATE TABLE IF NOT EXISTS public.ai_weekly_snapshots (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  coach_id text NOT NULL,
  trainee_id text,
  week_start date NOT NULL,
  metrics_json jsonb NOT NULL DEFAULT '{}'::jsonb,
  summary_text text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS idx_ai_weekly_snap_unique
  ON public.ai_weekly_snapshots (coach_id, COALESCE(trainee_id, '__all__'), week_start);

-- 8) Scheduled Reminders Digest Queue (Features 3, 4, 6 — capped at 3 attempts)
CREATE TABLE IF NOT EXISTS public.ai_reminders_queue (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  coach_id text NOT NULL,
  trainee_id text NOT NULL,
  reminder_type text NOT NULL CHECK (reminder_type IN ('workout', 'meal', 'appointment', 'inactivity')),
  title text NOT NULL,
  body text NOT NULL,
  scheduled_for timestamptz NOT NULL,
  deep_link text,
  status text NOT NULL DEFAULT 'scheduled' CHECK (status IN ('scheduled', 'sent', 'cancelled', 'stopped_max_attempts')),
  attempts integer NOT NULL DEFAULT 0 CHECK (attempts BETWEEN 0 AND 3),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_ai_reminders_due
  ON public.ai_reminders_queue (status, scheduled_for);

-- 9) Audit Logs, Feedback & Hourly Rate Limiter
CREATE TABLE IF NOT EXISTS public.ai_audit_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id text NOT NULL,
  coach_id text,
  trainee_id text,
  feature_flag text NOT NULL,
  prompt_version text NOT NULL DEFAULT 'v1',
  provider text,
  model text,
  latency_ms integer,
  outcome text NOT NULL DEFAULT 'ok' CHECK (outcome IN ('ok', 'accepted', 'edited', 'rejected', 'error', 'blocked_safety', 'rate_limited')),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_ai_audit_user_time
  ON public.ai_audit_logs (user_id, created_at DESC);

CREATE TABLE IF NOT EXISTS public.ai_feedback (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id text NOT NULL,
  feature_flag text NOT NULL,
  request_ref text,
  rating text NOT NULL CHECK (rating IN ('up', 'down', 'report')),
  reason text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.ai_rate_buckets (
  user_id text NOT NULL,
  hour_bucket timestamptz NOT NULL,
  request_count integer NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, hour_bucket)
);

CREATE OR REPLACE FUNCTION public.consume_ai_rate_limit(
  p_user_id text,
  p_limit_per_hour integer DEFAULT 60
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_bucket timestamptz := date_trunc('hour', now());
  v_count integer;
BEGIN
  INSERT INTO public.ai_rate_buckets (user_id, hour_bucket, request_count)
  VALUES (p_user_id, v_bucket, 1)
  ON CONFLICT (user_id, hour_bucket)
  DO UPDATE SET request_count = public.ai_rate_buckets.request_count + 1
  RETURNING request_count INTO v_count;

  RETURN v_count <= GREATEST(p_limit_per_hour, 1);
END;
$$;

-- 10) RLS (Service role bypasses; client reads only non-sensitive config/catalogs)
ALTER TABLE public.ai_feature_configs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_prompt_versions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_coach_faqs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_faq_escalations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_exercise_catalog ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_food_catalog ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_plan_revisions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_weekly_snapshots ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_reminders_queue ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_feedback ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_rate_buckets ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'ai_feature_configs' AND policyname = 'ai_config_read_public'
  ) THEN
    CREATE POLICY ai_config_read_public ON public.ai_feature_configs FOR SELECT TO anon, authenticated USING (true);
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'ai_exercise_catalog' AND policyname = 'ai_exercise_catalog_read'
  ) THEN
    CREATE POLICY ai_exercise_catalog_read ON public.ai_exercise_catalog FOR SELECT TO anon, authenticated USING (true);
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'ai_food_catalog' AND policyname = 'ai_food_catalog_read'
  ) THEN
    CREATE POLICY ai_food_catalog_read ON public.ai_food_catalog FOR SELECT TO anon, authenticated USING (true);
  END IF;
END
$$;

-- Quick activation example (DO NOT RUN until you are ready to go live after review):
-- 1) Preview for Coach/Reviewer ONLY (everyone else sees ZERO UI):
-- UPDATE public.ai_feature_configs
-- SET kill_switch = false,
--     ai_enabled_android = true,
--     ai_enabled_ios = true,
--     rollout_percent = 0,
--     allowed_user_ids = ARRAY['<COACH_OR_REVIEWER_USER_ID>'],
--     flags = flags || '{"ai_suggest_reply":true,"ai_trainee_status":true,"ai_voice_commands":true}'::jsonb,
--     updated_at = now()
-- WHERE id = 'default';
