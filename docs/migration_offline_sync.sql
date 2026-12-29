-- Prerequisites: the three tables in firebase_schema.md with per-user RLS.
-- Apply before rolling out the new clients. All statements are repeatable.
begin;

alter table public.tasks add column if not exists deleted_at timestamptz;
alter table public.tasks add column if not exists updated_at timestamptz;

-- The order matches the client's per-account keyset pagination.
create index if not exists tasks_sync_owner_id on public.tasks (user_id, id);
create index if not exists focus_sessions_sync_owner_id on public.focus_sessions (user_id, id);

-- Run under the caller's privileges. A stale UPSERT affects zero rows.
-- Deletion is terminal for that ID, including edits made offline after a delete.
create or replace function public.focus_guard_sync_update()
returns trigger language plpgsql security invoker set search_path = ''
as $$
begin
  if new.user_id is distinct from old.user_id then
    raise exception 'Cannot change sync record owner' using errcode = '42501';
  end if;

  if tg_table_name = 'focus_sessions' then
    if old.completed_at is not null and
       (new.completed_at is null or new.completed_at <= old.completed_at) then
      return null;
    end if;
    return new;
  end if;

  if tg_table_name = 'tasks' then
    if old.deleted_at is not null then
      return null;
    end if;
    if new.deleted_at is not null then
      return new;
    end if;
  end if;

  if old.updated_at is not null and
     (new.updated_at is null or new.updated_at <= old.updated_at) then
    return null;
  end if;
  return new;
end;
$$;

create or replace trigger focus_guard_task_update
before update on public.tasks for each row
execute function public.focus_guard_sync_update();

create or replace trigger focus_guard_session_update
before update on public.focus_sessions for each row
execute function public.focus_guard_sync_update();

create or replace trigger focus_guard_group_update
before update on public.task_group_state for each row
execute function public.focus_guard_sync_update();

-- Supabase instances can already have some or all of these tables published.
-- A plain PostgreSQL database needs no realtime publication for catch-up.
do $$
declare
  relation_name text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime' and not puballtables) then
    foreach relation_name in array array['tasks','focus_sessions','task_group_state'] loop
      if not exists (
        select 1 from pg_publication_tables
        where pubname = 'supabase_realtime' and schemaname = 'public'
          and tablename = relation_name
      ) then
        execute format('alter publication supabase_realtime add table public.%I', relation_name);
      end if;
    end loop;
  end if;
end;
$$;

notify pgrst, 'reload schema';
commit;
