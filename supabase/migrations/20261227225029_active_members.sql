alter table public.business_members add column active boolean not null default true;
grant update(active) on public.business_members to authenticated;

-- Existing assignments and hour records are kept for reporting.
create function private.check_active_assignment() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.member_id is not null and exists (
    select 1 from public.business_members where id = new.member_id and not active
  ) then
    raise exception 'Zaposleni je neaktiven. Izberi drugega zaposlenega.';
  end if;
  return new;
end;
$$;
revoke all on function private.check_active_assignment() from public, anon, authenticated;
create trigger shifts_require_active before insert or update on public.shifts
  for each row execute function private.check_active_assignment();
