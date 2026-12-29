-- Disposable test database only. Requires the migration and the test fixture.
BEGIN;
INSERT INTO public.fortress_sessions (user_id, is_active, started_by_device_id, started_at)
VALUES ('one', true, 'dev', '2026-12-22T12:00:00.123456Z'),
       ('two', true, 'dev', '2026-12-22T12:00:00.123456Z');
UPDATE public.fortress_sessions
SET timer_state = '{"paused":true,"remaining_seconds":30}'::jsonb,
    heartbeat_at = '2026-12-22T12:01:30Z'
WHERE user_id = 'one' AND is_active AND started_by_device_id = 'dev'
  AND started_at = '2026-12-22T12:00:00.123456Z';
UPDATE public.fortress_sessions SET is_active = false
WHERE user_id = 'one' AND is_active AND started_by_device_id = 'dev'
  AND started_at = '2026-12-22T12:00:00.123455Z';
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.fortress_sessions WHERE user_id = 'one'
     AND is_active AND timer_state ->> 'paused' = 'true'
     AND timer_state ->> 'remaining_seconds' = '30' AND heartbeat_at IS NOT NULL) THEN
    RAISE EXCEPTION 'Clock update missing or stale unlock applied';
  END IF;
  IF EXISTS (SELECT 1 FROM public.fortress_sessions WHERE user_id <> 'one'
     AND timer_state IS NOT NULL) THEN
    RAISE EXCEPTION 'Updated a different user';
  END IF;
END $$;
ROLLBACK;
