-- Requires migration_offline_sync.sql and existing per-user task RLS.
-- Run on a test database first; this does not modify authentication or RLS.
begin;
alter table public.tasks add column if not exists due_date date;
alter table public.tasks add column if not exists repeat_interval_days int not null default 0;
alter table public.tasks add column if not exists recurrence_parent_id text;
alter table public.tasks add column if not exists completed_on date;

-- Include tombstones; an old occurrence can never produce a second successor.
create unique index if not exists focus_task_repeat_parent
  on public.tasks(user_id, recurrence_parent_id)
  where recurrence_parent_id is not null;

do $$
begin
  if not exists (
    select 1 from pg_constraint
      where conrelid = 'public.tasks'::regclass
        and conname = 'focus_task_repeat_interval'
  ) then
    alter table public.tasks
      add constraint focus_task_repeat_interval
      check (repeat_interval_days in (0, 1, 7)
        and (repeat_interval_days = 0 or due_date is not null));
  end if;
end;
$$;
notify pgrst, 'reload schema';
commit;
