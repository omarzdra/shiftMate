-- Compare the recorded baseline while holding the row lock. RLS applies to every statement.
create function public.sync_availability(entry_id uuid, baseline jsonb, desired jsonb)
returns boolean language plpgsql security invoker set search_path='' as $$
declare current_row public.availabilities; original public.availabilities; wanted public.availabilities;
begin
  select a.* into current_row from public.availabilities a
    join public.business_members m on m.id=a.member_id
    where a.id=entry_id and m.user_id=auth.uid() and m.role='employee' for update of a;
  if not found then return false; end if;
  original := jsonb_populate_record(null::public.availabilities,baseline);
  wanted := jsonb_populate_record(null::public.availabilities,desired);
  if (current_row.starts_at,current_row.ends_at,current_row.available,current_row.preference)
     is not distinct from (wanted.starts_at,wanted.ends_at,wanted.available,wanted.preference) then return true; end if;
  if (current_row.starts_at,current_row.ends_at,current_row.available,current_row.preference)
     is distinct from (original.starts_at,original.ends_at,original.available,original.preference) then return false; end if;
  update public.availabilities set starts_at=wanted.starts_at, ends_at=wanted.ends_at,
    available=wanted.available, preference=wanted.preference where id=entry_id;
  return found;
end;
$$;
revoke all on function public.sync_availability(uuid,jsonb,jsonb) from public,anon;
grant execute on function public.sync_availability(uuid,jsonb,jsonb) to authenticated;
