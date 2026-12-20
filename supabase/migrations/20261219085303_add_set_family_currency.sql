alter table public.families
  add constraint families_currency_check check (currency ~ '^[A-Z]{3}$');

create function public.set_family_currency(fid uuid, new_currency text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new_currency is null or new_currency !~ '^[A-Z]{3}$' then
    raise exception 'Invalid currency code' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.family_members m
    where m.family_id = fid and m.user_id = auth.uid() and m.role = 'admin'
  ) then
    raise exception 'Only the family admin can change the currency'
      using errcode = '42501';
  end if;
  update public.families set currency = new_currency where id = fid;
end;
$$;

revoke execute on function public.set_family_currency(uuid, text) from public, anon;
grant execute on function public.set_family_currency(uuid, text) to authenticated;
