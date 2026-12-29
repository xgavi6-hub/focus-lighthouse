-- Cross-device pause/resume. The snapshot belongs to the device and start
-- time identified by lock_id. Legacy clients can continue using the row.
-- No policies or permissions change. Safe to run again.
ALTER TABLE public.fortress_sessions
  ADD COLUMN IF NOT EXISTS heartbeat_at timestamptz,
  ADD COLUMN IF NOT EXISTS timer_state jsonb;
