-- Add heartbeat tracking to fortress_sessions
-- Prevents stale-session residue after app kill / network loss.

ALTER TABLE public.fortress_sessions
  ADD COLUMN IF NOT EXISTS heartbeat_at TIMESTAMPTZ;
