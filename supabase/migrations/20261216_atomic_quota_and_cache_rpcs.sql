-- Atomic RPC helpers for high-concurrency Food & Water Smart Scanner burst load.
-- Eliminates read-modify-write quota race conditions and cache hit-count contention.

CREATE OR REPLACE FUNCTION public.increment_trainee_ai_scan_usage(
  p_trainee_id text,
  p_date_key text
)
RETURNS integer
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  INSERT INTO public.trainee_ai_scan_usage (trainee_id, date_key, ai_calls_used, last_call_at)
  VALUES (p_trainee_id, p_date_key, 1, now())
  ON CONFLICT (trainee_id, date_key)
  DO UPDATE SET
    ai_calls_used = public.trainee_ai_scan_usage.ai_calls_used + 1,
    last_call_at = now()
  RETURNING ai_calls_used;
$$;

CREATE OR REPLACE FUNCTION public.bump_food_scan_cache_hit(
  p_cache_key text
)
RETURNS void
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  UPDATE public.food_scan_cache
  SET
    hit_count = COALESCE(hit_count, 0) + 1,
    last_hit_at = now()
  WHERE cache_key = p_cache_key;
$$;

GRANT EXECUTE ON FUNCTION public.increment_trainee_ai_scan_usage(text, text)
  TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.bump_food_scan_cache_hit(text)
  TO anon, authenticated, service_role;
