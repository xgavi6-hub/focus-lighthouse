-- Run only against a disposable test database after migration_offline_sync.sql.
-- The test fixture uses text primary keys and the minimal schema in the docs.
begin;
insert into public.tasks(id,user_id,title,updated_at)
values ('T','A','initial','2026-02-01Z');
insert into public.tasks(id,user_id,title,updated_at)
values ('T','A','new','2026-02-03Z')
on conflict (id) do update set title=excluded.title,updated_at=excluded.updated_at;
insert into public.tasks(id,user_id,title,updated_at)
values ('T','A','late','2026-02-02Z')
on conflict (id) do update set title=excluded.title,updated_at=excluded.updated_at;

do $$
begin
  if (select title from public.tasks where id='T') is distinct from 'new' then
    raise exception 'lost newer task';
  end if;
  begin
    update public.tasks set user_id='B' where id='T';
    raise exception 'owner was changed';
  exception when insufficient_privilege then null;
  end;
end;
$$;

update public.tasks set deleted_at='2026-02-04Z', title='' where id='T';
update public.tasks set deleted_at=null, title='resurrected', updated_at='2026-02-05Z' where id='T';
insert into public.focus_sessions(id,user_id,completed_at) values ('S','A',null);
update public.focus_sessions set completed_at='2026-02-05Z' where id='S';
update public.focus_sessions set completed_at=null where id='S';
insert into public.task_group_state(user_id,data,updated_at) values ('A','{"groupOrder":["one"]}','2026-02-05Z');
update public.task_group_state set data='{}', updated_at='2026-02-03Z' where user_id='A';

do $$
begin
  if (select deleted_at from public.tasks where id='T') is null then
    raise exception 'resurrected task';
  end if;
  if (select completed_at from public.focus_sessions where id='S') is null then
    raise exception 'late pause erased completion';
  end if;
  if (select data->'groupOrder'->>0 from public.task_group_state where user_id='A') is distinct from 'one' then
    raise exception 'overwrote newer group snapshot';
  end if;
end;
$$;
rollback;
