create table public.income (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families(id) on delete cascade,
  user_id uuid not null default auth.uid() references auth.users(id),
  amount numeric not null check (amount > 0 and amount <= 99999999.99),
  source text not null check (char_length(btrim(source)) between 1 and 50),
  note text check (note is null or char_length(note) <= 200),
  received_on date not null default current_date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index income_family_date_idx on public.income (family_id, received_on desc);

alter table public.income enable row level security;

create policy income_select on public.income for select
  using (public.is_family_member(family_id));
create policy income_insert on public.income for insert
  with check (public.is_family_member(family_id) and user_id = auth.uid());
create policy income_update on public.income for update
  using (user_id = auth.uid())
  with check (user_id = auth.uid() and public.is_family_member(family_id));
create policy income_delete on public.income for delete
  using (user_id = auth.uid());

create trigger income_touch
  before update on public.income
  for each row execute function public.touch_updated_at();

create function public.month_balance(fid uuid, month_start date)
returns table(income numeric, spent numeric, balance numeric, saved boolean,
              income_count bigint, expense_count bigint)
language sql stable set search_path = '' as $$
  with m as (select date_trunc('month', month_start)::date as ms),
  i as (
    select coalesce(sum(x.amount), 0) as total, count(*) as n
    from public.income x, m
    where x.family_id = fid
      and x.received_on >= m.ms
      and x.received_on < m.ms + interval '1 month'
  ),
  e as (
    select coalesce(sum(x.amount), 0) as total, count(*) as n
    from public.expenses x, m
    where x.family_id = fid
      and x.spent_on >= m.ms
      and x.spent_on < m.ms + interval '1 month'
  )
  select i.total, e.total, i.total - e.total, i.total >= e.total, i.n, e.n
  from i, e;
$$;

revoke execute on function public.month_balance(uuid, date) from public, anon;
grant execute on function public.month_balance(uuid, date) to authenticated;
