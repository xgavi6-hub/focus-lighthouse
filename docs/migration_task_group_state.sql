-- ============================================================
-- Task Group State — cross-device sync for task groupings
-- ============================================================
-- Stores the full TaskGroupState JSON blob per user.
-- Last-write-wins conflict model (infrequent writes, acceptable).

CREATE TABLE IF NOT EXISTS public.task_group_state (
  user_id    UUID PRIMARY KEY,
  data       JSONB NOT NULL DEFAULT '{"taskToGroup":{},"groupOrder":[]}',
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Enable Realtime for this table
ALTER PUBLICATION supabase_realtime ADD TABLE public.task_group_state;

-- RLS: users can only access their own row
ALTER TABLE public.task_group_state ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can read own group state"
  ON public.task_group_state
  FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "Users can upsert own group state"
  ON public.task_group_state
  FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update own group state"
  ON public.task_group_state
  FOR UPDATE
  USING (auth.uid() = user_id);

CREATE POLICY "Users can delete own group state"
  ON public.task_group_state
  FOR DELETE
  USING (auth.uid() = user_id);

-- Also add group_name column to tasks if not already present
-- (likely already exists from prior schema)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'tasks' AND column_name = 'group_name'
  ) THEN
    ALTER TABLE public.tasks ADD COLUMN group_name TEXT;
  END IF;
END $$;
