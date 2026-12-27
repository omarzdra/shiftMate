alter table public.business_members add column notify_updates boolean not null default true;
create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null,
  member_id uuid not null,
  message text not null,
  event_time timestamptz not null,
  created_at timestamptz not null default clock_timestamp(),
  seen boolean not null default false,
  foreign key (business_id,member_id) references public.business_members(business_id,id)
);
create index notifications_recipient on public.notifications(member_id,created_at desc);
alter table public.notifications enable row level security;
revoke all on public.notifications from public,anon,authenticated;
grant select,update(seen) on public.notifications to authenticated;
create policy recipient_read on public.notifications for select to authenticated using
(member_id in (select id from public.business_members where user_id=(select auth.uid())));
create policy recipient_ack on public.notifications for update to authenticated using
(member_id in (select id from public.business_members where user_id=(select auth.uid())));

create function private.notification_preference(enabled boolean) returns void
language sql security definer set search_path='' as $$
  update public.business_members set notify_updates=enabled where user_id=auth.uid();
$$;
create function public.notification_preference(enabled boolean) returns void
language sql security invoker set search_path='' as $$ select private.notification_preference(enabled); $$;

create function private.notify_member(recipient uuid, body text, at_time timestamptz) returns void
language sql security definer set search_path='' as $$
  insert into public.notifications(business_id,member_id,message,event_time)
  select business_id,id,body,at_time from public.business_members where id=recipient and notify_updates;
$$;
create function private.shift_notice() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  if tg_op='DELETE' then
    perform private.notify_member(old.member_id,'Izmena je preklicana.',old.starts_at);
  elsif tg_op='INSERT' then
    perform private.notify_member(new.member_id,'Dodeljena ti je nova izmena.',new.starts_at);
  elsif old.member_id is distinct from new.member_id then
    perform private.notify_member(old.member_id,'Izmena ti ni več dodeljena.',old.starts_at);
    perform private.notify_member(new.member_id,'Dodeljena ti je nova izmena.',new.starts_at);
  elsif (old.position,old.starts_at,old.ends_at) is distinct from (new.position,new.starts_at,new.ends_at) then
    perform private.notify_member(new.member_id,'Tvoja izmena je spremenjena.',new.starts_at);
  end if;
  return null;
end;
$$;
create trigger shift_notice after insert or update or delete on public.shifts for each row execute function private.shift_notice();

create function private.hours_notice() returns trigger
language plpgsql security definer set search_path='' as $$
declare recipient uuid;
begin
  if tg_op='UPDATE' and old.status=new.status then return null; end if;
  if new.status='pending' then
    select id into recipient from public.business_members where business_id=new.business_id and role='employer';
    perform private.notify_member(recipient,'Nova evidenca čaka na pregled.',new.starts_at);
  else
    perform private.notify_member(new.member_id,
      case when new.status='approved' then 'Delovne ure so potrjene.' else 'Delovne ure so zavrnjene.' end,new.starts_at);
  end if;
  return null;
end;
$$;
create trigger hours_notice after insert or update on public.work_logs for each row execute function private.hours_notice();
revoke all on function private.notify_member(uuid,text,timestamptz),private.shift_notice(),private.hours_notice(),
  private.notification_preference(boolean),public.notification_preference(boolean) from public,anon,authenticated;
grant execute on function private.notification_preference(boolean),public.notification_preference(boolean) to authenticated;
