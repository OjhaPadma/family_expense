create function public.category_totals(fid uuid, month_start date)
returns table(category_id uuid, category_name text, total numeric, share numeric)
language sql stable set search_path = '' as $$
  select e.category_id, c.name, sum(e.amount),
         round(100 * sum(e.amount) / nullif(sum(sum(e.amount)) over (), 0), 1)
  from public.expenses e
  left join public.categories c on c.id = e.category_id
  where e.family_id = fid
    and e.spent_on >= month_start
    and e.spent_on < (month_start + interval '1 month')
  group by e.category_id, c.name
  order by sum(e.amount) desc;
$$;

create function public.member_totals(fid uuid, month_start date)
returns table(user_id uuid, total numeric, share numeric)
language sql stable set search_path = '' as $$
  select e.user_id, sum(e.amount),
         round(100 * sum(e.amount) / nullif(sum(sum(e.amount)) over (), 0), 1)
  from public.expenses e
  where e.family_id = fid
    and e.spent_on >= month_start
    and e.spent_on < (month_start + interval '1 month')
  group by e.user_id
  order by sum(e.amount) desc;
$$;

create function public.monthly_trend(fid uuid, end_month date, month_count int)
returns table(month date, total numeric)
language sql stable set search_path = '' as $$
  select m::date, coalesce(sum(e.amount), 0)
  from generate_series(
         (date_trunc('month', end_month)
            - (greatest(least(month_count, 24), 1) - 1) * interval '1 month')::date,
         date_trunc('month', end_month)::date,
         interval '1 month') as m
  left join public.expenses e
    on e.family_id = fid
   and e.spent_on >= m::date
   and e.spent_on < (m + interval '1 month')::date
  group by m
  order by m;
$$;

create function public.daily_totals(fid uuid, month_start date)
returns table(day date, total numeric)
language sql stable set search_path = '' as $$
  select d::date, coalesce(sum(e.amount), 0)
  from generate_series(
         date_trunc('month', month_start)::date,
         (date_trunc('month', month_start) + interval '1 month' - interval '1 day')::date,
         interval '1 day') as d
  left join public.expenses e on e.family_id = fid and e.spent_on = d::date
  group by d
  order by d;
$$;

revoke execute on function public.category_totals(uuid, date) from public, anon;
revoke execute on function public.member_totals(uuid, date) from public, anon;
revoke execute on function public.monthly_trend(uuid, date, int) from public, anon;
revoke execute on function public.daily_totals(uuid, date) from public, anon;
grant execute on function public.category_totals(uuid, date) to authenticated;
grant execute on function public.member_totals(uuid, date) to authenticated;
grant execute on function public.monthly_trend(uuid, date, int) to authenticated;
grant execute on function public.daily_totals(uuid, date) to authenticated;
