-- Smart Athletic Record (السجل الرياضي الذكي) tables for Team-AR
-- Idempotent migration for body/recovery check-ins and coach record guidance notes.

CREATE TABLE IF NOT EXISTS public.trainee_body_checkins (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trainee_id text NOT NULL,
  recorded_at timestamptz NOT NULL DEFAULT now(),
  date_key text NOT NULL,
  weight_kg double precision,
  body_fat_pct double precision,
  waist_cm double precision,
  chest_cm double precision,
  arm_cm double precision,
  thigh_cm double precision,
  water_liters double precision,
  sleep_hours double precision,
  steps integer,
  energy_level integer,
  mood_level integer,
  pain_flag boolean NOT NULL DEFAULT false,
  pain_note text,
  notes text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_trainee_body_checkins_trainee_date
  ON public.trainee_body_checkins (trainee_id, recorded_at DESC);

CREATE TABLE IF NOT EXISTS public.coach_record_notes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trainee_id text NOT NULL,
  coach_id text,
  note text NOT NULL,
  category text NOT NULL DEFAULT 'general',
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_coach_record_notes_trainee_date
  ON public.coach_record_notes (trainee_id, created_at DESC);

ALTER TABLE public.trainee_body_checkins ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.coach_record_notes ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'trainee_body_checkins'
      AND policyname = 'team_ar_body_checkins_all'
  ) THEN
    CREATE POLICY team_ar_body_checkins_all
      ON public.trainee_body_checkins
      FOR ALL
      TO anon, authenticated
      USING (true)
      WITH CHECK (true);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'coach_record_notes'
      AND policyname = 'team_ar_coach_notes_all'
  ) THEN
    CREATE POLICY team_ar_coach_notes_all
      ON public.coach_record_notes
      FOR ALL
      TO anon, authenticated
      USING (true)
      WITH CHECK (true);
  END IF;
END
$$;
