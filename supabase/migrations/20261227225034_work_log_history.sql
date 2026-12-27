alter table public.work_logs add column revision integer not null default 1;

create table public.work_log_history (
  id bigint generated always as identity primary key,
  log_id uuid not null references public.work_logs(id) on delete cascade,
  recorded_at timestamptz not null default clock_timestamp(),
  actor uuid references auth.users(id),
  details jsonb not null
);
create index history_log_idx on public.work_log_history(log_id,id);
alter table public.work_log_history enable row level security;
revoke all on public.work_log_history from public, anon, authenticated;
grant select on public.work_log_history to authenticated;
create policy read_visible_log_history on public.work_log_history
  for select to authenticated using (exists(select 1 from public.work_logs l where l.id = log_id));

-- Capture the known state on upgrade. Earlier edits cannot be reconstructed.
insert into public.work_log_history(log_id, recorded_at, actor, details)
  select l.id, coalesce(l.reviewed_at,l.created_at), coalesce(l.reviewed_by,m.user_id), to_jsonb(l)
  from public.work_logs l join public.business_members m on m.id=l.member_id;

create function private.log_revision() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.revision := case when tg_op='INSERT' then 1 else old.revision+1 end;
  return new;
end;
$$;
create trigger log_version before insert or update on public.work_logs
  for each row execute function private.log_revision();

create function private.record_log_history() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.work_log_history(log_id,actor,details) values(new.id,auth.uid(),to_jsonb(new));
  return new;
end;
$$;
create trigger log_history after insert or update on public.work_logs
  for each row execute function private.record_log_history();

create function private.revise_work_log(log_id uuid, expected_revision int, starts timestamptz,
  ends timestamptz, pause int, comment_text text) returns void
language plpgsql security definer set search_path = '' as $$
declare entry public.work_logs; owner_edit boolean;
begin
  -- Same company lock as new submissions serializes overlap checks.
  perform 1 from public.businesses b join public.work_logs l on l.business_id=b.id
    join public.business_members m on m.id=l.member_id where l.id=log_id
    and auth.uid() in (b.owner_id,m.user_id) for update of b;
  if not found then raise exception 'Dostop zavrnjen'; end if;
  select * into strict entry from public.work_logs where id=log_id for update;
  owner_edit := private.owns(entry.business_id);
  if expected_revision is distinct from entry.revision or
     (owner_edit and entry.status <> 'pending') or (not owner_edit and entry.status <> 'rejected') then
    raise exception 'Evidenca je spremenjena. Osveži podatke.';
  end if;
  if ends>now() or exists(select 1 from public.work_logs where member_id=entry.member_id
      and id<>entry.id and starts_at<ends and ends_at>starts) then
    raise exception 'Preveri konec dela in prekrivanje evidenc.';
  end if;
  update public.work_logs set starts_at=starts, ends_at=ends, break_minutes=pause, note=comment_text,
    status=case when owner_edit then 'approved' else 'pending' end, rejection_reason='',
    reviewed_by=case when owner_edit then auth.uid() end,
    reviewed_at=case when owner_edit then now() end where id=log_id;
end;
$$;
create function public.revise_work_log(log_id uuid, expected_revision int, starts timestamptz,
  ends timestamptz, pause int, comment_text text) returns void language sql security invoker set search_path='' as $$
  select private.revise_work_log(log_id,expected_revision,starts,ends,pause,comment_text);
$$;
revoke all on function private.log_revision(), private.record_log_history(),
 private.revise_work_log(uuid,int,timestamptz,timestamptz,int,text),
 public.revise_work_log(uuid,int,timestamptz,timestamptz,int,text) from public,anon,authenticated;
grant execute on function private.revise_work_log(uuid,int,timestamptz,timestamptz,int,text),
 public.revise_work_log(uuid,int,timestamptz,timestamptz,int,text) to authenticated;
