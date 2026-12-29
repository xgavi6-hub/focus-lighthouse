-- Disposable fixture only.
begin;
insert into public.tasks(id, user_id, title, updated_at, due_date, repeat_interval_days)
values ('repeat-parent', 'A', 'Read', '2026-02-03T00:00:00Z', '2026-02-03', 1);

-- Equal seed version from another offline device is ignored. A genuine edit
-- wins over a subsequent seed attempt.
insert into public.tasks(id, user_id, title, updated_at, due_date, repeat_interval_days, recurrence_parent_id)
values ('stable-child', 'A', 'Read', '1970-01-01T00:00:00Z', '2026-02-04', 1, 'repeat-parent');
update public.tasks set title='Edited', updated_at='2026-02-04T01:00:00Z'
where id='stable-child';
insert into public.tasks(id, user_id, title, updated_at, due_date, repeat_interval_days, recurrence_parent_id)
values ('stable-child', 'A', 'Stale seed', '1970-01-01T00:00:00Z', '2026-02-04', 1, 'repeat-parent')
on conflict (id) do update set title=excluded.title, updated_at=excluded.updated_at;
do $$
begin
  if (select title from public.tasks where id='stable-child') <> 'Edited' then
    raise exception 'Generated seed overwrote edited occurrence';
  end if;
  if (select count(*) from public.tasks where recurrence_parent_id='repeat-parent') <> 1 then
    raise exception 'Duplicated recurring occurrence';
  end if;
  begin
    insert into public.tasks(id,user_id,title,due_date,repeat_interval_days,recurrence_parent_id)
      values ('another-child','A','Duplicate','2026-02-04',1,'repeat-parent');
    raise exception 'Second successor accepted';
  exception when unique_violation then null;
  end;
  begin
    insert into public.tasks(id, user_id, title, repeat_interval_days) values ('invalid-repeat','A','Invalid',1);
    raise exception 'Repeat without deadline accepted';
  exception when check_violation then null;
  end;
end;
$$;
insert into public.tasks(id,user_id,title) values ('untimed','A','Ordinary');
do $$
begin
  if (select repeat_interval_days from public.tasks where id='untimed') <> 0 then
    raise exception 'Legacy default should be non-repeating';
  end if;
end;
$$;
rollback;
