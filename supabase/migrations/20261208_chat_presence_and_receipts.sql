-- WhatsApp-style Presence (online / last seen) and 3-stage Message Receipts
-- Idempotent migration safe to execute in Team-AR Supabase SQL Editor.

CREATE TABLE IF NOT EXISTS public.user_presence (
  user_id text PRIMARY KEY,
  is_online boolean NOT NULL DEFAULT false,
  last_seen_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.user_presence ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'user_presence'
      AND policyname = 'team_ar_user_presence_all'
  ) THEN
    CREATE POLICY team_ar_user_presence_all
      ON public.user_presence
      FOR ALL
      TO anon, authenticated
      USING (true)
      WITH CHECK (true);
  END IF;
END
$$;

ALTER TABLE public.chats
  ADD COLUMN IF NOT EXISTS is_delivered boolean NOT NULL DEFAULT false;

ALTER TABLE public.chats
  ADD COLUMN IF NOT EXISTS delivered_at timestamptz;

ALTER TABLE public.chats
  ADD COLUMN IF NOT EXISTS read_at timestamptz;

ALTER TABLE public.chats
  ALTER COLUMN is_read SET DEFAULT false;

UPDATE public.chats
SET is_read = false
WHERE is_read IS NULL;

CREATE INDEX IF NOT EXISTS idx_chats_receiver_sender_read
  ON public.chats (receiver_id, sender_id, is_read);

CREATE INDEX IF NOT EXISTS idx_chats_receiver_delivered
  ON public.chats (receiver_id, is_delivered);

ALTER TABLE public.chats ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'chats'
      AND policyname = 'team_ar_chats_all'
  ) THEN
    CREATE POLICY team_ar_chats_all
      ON public.chats
      FOR ALL
      TO anon, authenticated
      USING (true)
      WITH CHECK (true);
  END IF;
END
$$;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime'
        AND schemaname = 'public'
        AND tablename = 'user_presence'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.user_presence;
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime'
        AND schemaname = 'public'
        AND tablename = 'chats'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.chats;
    END IF;
  END IF;
END
$$;
