create function public.month_total(fid uuid, month_start date)
returns table(total numeric, expense_count bigint)
language sql
stable
set search_path = ''
as $$
  select coalesce(sum(e.amount), 0), count(*)
  from public.expenses e
  where e.family_id = fid
    and e.spent_on >= month_start
    and e.spent_on < (month_start + interval '1 month');
$$;

revoke execute on function public.month_total(uuid, date) from public, anon;
grant execute on function public.month_total(uuid, date) to authenticated;
