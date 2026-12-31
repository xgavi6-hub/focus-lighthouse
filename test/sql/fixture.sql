-- Disposable test database only. Do not run in an application project.
create table public.tasks (
  id text primary key, user_id text not null, title text, updated_at timestamptz,
  description text, priority int, estimated_duration_minutes int,
  is_completed boolean default false, sort_order int, created_at timestamptz
);
create table public.focus_sessions (
  id text primary key, user_id text not null, completed_at timestamptz
);
create table public.task_group_state (
  user_id text primary key, data jsonb, updated_at timestamptz
);
create publication supabase_realtime;

create table public.fortress_sessions (
  user_id text primary key, is_active boolean, started_by_device_id text, started_at timestamptz
);
