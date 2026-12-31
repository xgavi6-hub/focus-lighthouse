-- Run after migration_offline_sync.sql and migration_task_schedule.sql.
-- Keep RLS and existing table grants. No client-supplied title is copied.
begin;
do $$
begin
  if not exists (select 1 from pg_trigger where tgrelid = 'public.tasks'::regclass
    and tgname = 'focus_guard_task_update' and tgenabled in ('O','A')
    and tgfoid = to_regprocedure('public.focus_guard_sync_update()')) then
    raise exception 'Enable migration_offline_sync.sql before recurring sync';
  end if;
end;
$$;

create or replace function public.create_task_successor(
  p_owner text, p_parent text, p_id text, p_due date
) returns jsonb language plpgsql security invoker set search_path = ''
as $$
declare
  parent_row public.tasks%rowtype;
  child public.tasks%rowtype;
  expected date;
begin
  -- Lock before checking for a winner. A committed child has an independent
  -- lifetime even if its parent was subsequently deleted or rescheduled.
  select * into parent_row from public.tasks
    where id = p_parent and user_id::text = p_owner for update;
  if not found then raise exception 'Parent unavailable'; end if;
  select * into child from public.tasks where id = p_id and user_id::text = p_owner;
  if found then return jsonb_build_object('child',child); end if;

  if parent_row.deleted_at is null and parent_row.is_completed is true
      and parent_row.repeat_interval_days in (1,7) then
    expected := parent_row.due_date + parent_row.repeat_interval_days *
      (1 + greatest(0, parent_row.completed_on - parent_row.due_date)
          / parent_row.repeat_interval_days);
  end if;
  if expected is null or p_due is distinct from expected then
    return jsonb_build_object('parent',parent_row);
  end if;

  insert into public.tasks(id,user_id,title,description,priority,estimated_duration_minutes,
    is_completed,sort_order,due_date,repeat_interval_days,recurrence_parent_id,created_at,updated_at)
  values(p_id,parent_row.user_id,parent_row.title,parent_row.description,parent_row.priority,
    parent_row.estimated_duration_minutes,false,0,expected,parent_row.repeat_interval_days,
    p_parent,expected::timestamp at time zone 'UTC',timestamptz '1970-01-01 00:00:00+00')
  on conflict (id) do nothing;
  select * into strict child from public.tasks where id = p_id and user_id::text = p_owner;
  return jsonb_build_object('child',child);
end;
$$;
notify pgrst, 'reload schema';
commit;
