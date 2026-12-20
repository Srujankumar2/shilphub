-- ShilpHub Migration 009: Atomic route rate limiting.
-- Fixed server-controlled limit: 20 requests per 60-second window.

BEGIN;

CREATE TABLE IF NOT EXISTS private.route_rate_limits (
    user_id uuid PRIMARY KEY
        REFERENCES public.profiles(id) ON DELETE CASCADE,
    window_start timestamptz NOT NULL DEFAULT now(),
    request_count integer NOT NULL DEFAULT 1
        CHECK (request_count >= 0)
);

ALTER TABLE private.route_rate_limits
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE private.route_rate_limits
    FROM PUBLIC, anon, authenticated;

-- Remove the client-configurable overload if present.
DROP FUNCTION IF EXISTS
    public.consume_route_rate_limit(integer, integer);

CREATE OR REPLACE FUNCTION public.consume_route_rate_limit()
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_uid uuid := auth.uid();
    v_now timestamptz := clock_timestamp();
    v_count integer;
BEGIN
    IF v_uid IS NULL
       OR NOT COALESCE(public.is_active_account(), false) THEN
        RETURN false;
    END IF;

    INSERT INTO private.route_rate_limits AS rl
        (user_id, window_start, request_count)
    VALUES (v_uid, v_now, 1)
    ON CONFLICT (user_id) DO UPDATE SET
        window_start = CASE
            WHEN rl.window_start + interval '60 seconds' <= v_now
                THEN v_now
            ELSE rl.window_start
        END,
        request_count = CASE
            WHEN rl.window_start + interval '60 seconds' <= v_now
                THEN 1
            WHEN rl.request_count >= 20
                THEN 21
            ELSE rl.request_count + 1
        END
    RETURNING request_count INTO v_count;

    RETURN v_count <= 20;
END;
$$;

REVOKE ALL ON FUNCTION public.consume_route_rate_limit()
    FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.consume_route_rate_limit()
    TO authenticated;

COMMIT;