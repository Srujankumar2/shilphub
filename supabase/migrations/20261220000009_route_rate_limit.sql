-- ============================================================================
-- ShilpHub Phase 6 — Migration 009: Concurrent Route Rate Limiting
-- ============================================================================
-- Provides atomic, concurrency-safe per-user rate limiting for the
-- `calculate-route` Edge Function so OpenRouteService API quotas cannot be
-- exhausted by rapid parallel requests.
--
-- Apply ONLY to shilphub-staging (apmdfqjbyujecrvvyvco) first.
-- Do NOT re-run migrations 001–008.
-- ============================================================================

CREATE TABLE IF NOT EXISTS private.route_rate_limits (
  user_id uuid PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  window_start timestamptz NOT NULL DEFAULT now(),
  request_count integer NOT NULL DEFAULT 1 CHECK (request_count >= 0)
);

REVOKE ALL ON TABLE private.route_rate_limits FROM PUBLIC, anon, authenticated;

-- Atomic sliding-window counter (default: 20 requests per 60 seconds).
-- Uses INSERT ... ON CONFLICT DO UPDATE for strict row-level serialization.
CREATE OR REPLACE FUNCTION public.consume_route_rate_limit(
  p_max_requests integer DEFAULT 20,
  p_window_seconds integer DEFAULT 60
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private, pg_temp
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_count integer;
BEGIN
  IF v_uid IS NULL OR NOT public.is_active_account() THEN
    RETURN false;
  END IF;

  INSERT INTO private.route_rate_limits (user_id, window_start, request_count)
  VALUES (v_uid, now(), 1)
  ON CONFLICT (user_id) DO UPDATE SET
    window_start = CASE
      WHEN private.route_rate_limits.window_start + make_interval(secs => p_window_seconds) <= now()
        THEN now()
      ELSE private.route_rate_limits.window_start
    END,
    request_count = CASE
      WHEN private.route_rate_limits.window_start + make_interval(secs => p_window_seconds) <= now()
        THEN 1
      ELSE private.route_rate_limits.request_count + 1
    END
  RETURNING request_count INTO v_count;

  RETURN v_count <= p_max_requests;
END;
$$;

REVOKE ALL ON FUNCTION public.consume_route_rate_limit(integer, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.consume_route_rate_limit(integer, integer) TO authenticated;
