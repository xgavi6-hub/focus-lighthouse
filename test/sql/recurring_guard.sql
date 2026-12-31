-- Disposable fixture only, after all three task migrations.
begin;
insert into public.tasks(id,user_id,title,due_date,repeat_interval_days,is_completed,completed_on)
values ('p','A','Original','2026-01-01',7,true,'2026-01-10'),
       ('q','A','Cancelled','2026-01-01',1,true,'2026-01-01');
do $$
declare result jsonb;
begin
  result := public.create_task_successor('A','p','c','2026-01-08');
  if not (result ? 'parent') then raise exception 'accepted stale date'; end if;
  result := public.create_task_successor('A','p','c','2026-01-15');
  if result#>>'{child,title}' is distinct from 'Original' then raise exception 'missing child'; end if;
  update public.tasks set title='Edited',updated_at=now() where id='c';
  result := public.create_task_successor('A','p','c','2026-01-15');
  if result#>>'{child,title}' is distinct from 'Edited' then raise exception 'lost edits'; end if;
  update public.tasks set deleted_at=now(),title='' where id in ('c','q');
  result := public.create_task_successor('A','p','c','2026-01-15');
  if result#>>'{child,deleted_at}' is null then raise exception 'lost tombstone'; end if;
  result := public.create_task_successor('A','q','orphan','2026-01-02');
  if result#>>'{parent,deleted_at}' is null or exists(select from public.tasks where id='orphan')
    then raise exception 'uploaded orphan'; end if;
  begin
    perform public.create_task_successor('B','p','other','2026-01-15');
    raise exception 'wrong owner accepted';
  exception when raise_exception then
    if sqlerrm <> 'Parent unavailable' then raise; end if;
  end;
end;
$$;
rollback;
