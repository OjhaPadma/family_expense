create table public.monthly_budgets (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families(id) on delete cascade,
  month date not null check (extract(day from month) = 1),
  amount numeric not null check (amount > 0 and amount <= 99999999.99),
  created_by uuid default auth.uid() references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (family_id, month)
);

alter table public.monthly_budgets enable row level security;

create policy monthly_budgets_all on public.monthly_budgets for all
  using (public.is_family_member(family_id))
  with check (public.is_family_member(family_id));

create trigger monthly_budgets_touch
  before update on public.monthly_budgets
  for each row execute function public.touch_updated_at();

create function public.budget_status(fid uuid, month_start date)
returns table(budget numeric, spent numeric, remaining numeric,
              over_by numeric, used_percent numeric, status text)
language sql stable set search_path = '' as $$
  with m as (select date_trunc('month', month_start)::date as ms),
  b as (
    select mb.amount from public.monthly_budgets mb, m
    where mb.family_id = fid and mb.month = m.ms
  ),
  s as (
    select coalesce(sum(e.amount), 0) as spent
    from public.expenses e, m
    where e.family_id = fid
      and e.spent_on >= m.ms
      and e.spent_on < m.ms + interval '1 month'
  )
  select b.amount, s.spent,
         case when b.amount is null then null else greatest(b.amount - s.spent, 0) end,
         case when b.amount is null then null else greatest(s.spent - b.amount, 0) end,
         round(100 * s.spent / b.amount, 1),
         case when b.amount is null then 'none'
              when s.spent > b.amount then 'over'
              when s.spent >= b.amount * 0.9 then 'warning'
              else 'ok' end
  from s left join b on true;
$$;

revoke execute on function public.budget_status(uuid, date) from public, anon;
grant execute on function public.budget_status(uuid, date) to authenticated;
