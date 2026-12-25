-- Phase 1: Coach AI Copilot (Human-Voice Welcome, Style Fingerprint & Smart Replies)
-- Strictly Coach/Admin internal tooling; trainees only ever receive natural human messages.

CREATE TABLE IF NOT EXISTS public.coach_style_profiles (
  coach_id text PRIMARY KEY,
  dialect_ar text NOT NULL DEFAULT 'مصري ودي محفّز',
  tone_summary_ar text NOT NULL DEFAULT 'ودود، عملي، مباشر، مشجّع مثل مدرب شخصي حقيقي يتابع متدربه يومياً.',
  greeting_style text NOT NULL DEFAULT 'يا بطل / أهلاً يا {name}',
  emoji_usage text NOT NULL DEFAULT 'خفيف ومناسب (💪، 🔥، 👍)',
  avg_words integer NOT NULL DEFAULT 18,
  signature_phrases jsonb NOT NULL DEFAULT '[]'::jsonb,
  sample_messages jsonb NOT NULL DEFAULT '[]'::jsonb,
  sample_count integer NOT NULL DEFAULT 0,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.coach_welcome_dispatches (
  trainee_id text PRIMARY KEY,
  coach_id text NOT NULL,
  message_text text NOT NULL,
  sent_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.coach_ai_reply_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  coach_id text NOT NULL,
  trainee_id text NOT NULL,
  suggested_text text NOT NULL,
  final_sent_text text,
  was_edited boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_coach_reply_events_coach
  ON public.coach_ai_reply_events (coach_id, created_at DESC);

ALTER TABLE public.coach_style_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.coach_welcome_dispatches ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.coach_ai_reply_events ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'coach_style_profiles'
      AND policyname = 'team_ar_coach_style_all'
  ) THEN
    CREATE POLICY team_ar_coach_style_all
      ON public.coach_style_profiles FOR ALL TO anon, authenticated
      USING (true) WITH CHECK (true);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'coach_welcome_dispatches'
      AND policyname = 'team_ar_coach_welcome_all'
  ) THEN
    CREATE POLICY team_ar_coach_welcome_all
      ON public.coach_welcome_dispatches FOR ALL TO anon, authenticated
      USING (true) WITH CHECK (true);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'coach_ai_reply_events'
      AND policyname = 'team_ar_coach_reply_events_all'
  ) THEN
    CREATE POLICY team_ar_coach_reply_events_all
      ON public.coach_ai_reply_events FOR ALL TO anon, authenticated
      USING (true) WITH CHECK (true);
  END IF;
END
$$;

-- Diagnostic query (run manually if you want to inspect old shared buckets):
-- SELECT trainee_id, COUNT(*) FROM public.trainee_food_scans GROUP BY trainee_id ORDER BY 2 DESC;
-- DELETE FROM public.trainee_food_scans WHERE trainee_id IN ('guest', 'admin');
