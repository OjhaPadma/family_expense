-- Reconstructed snapshot of the schema as it existed before the first migration.
-- Reference only: do not run against the live project (all of it already exists).
-- Generated from the live catalog on 2026-12-18. Later changes are in the files
-- that follow: profile trigger, expenses_update policy, realtime + updated_at.

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  avatar_url text,
  created_at timestamptz not null default now()
);

create table public.families (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  invite_code text not null unique default substr(md5((random())::text), 1, 8),
  currency text not null default 'INR',
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);

create table public.family_members (
  family_id uuid not null references public.families(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'member' check (role = any (array['admin','member'])),
  joined_at timestamptz not null default now(),
  primary key (family_id, user_id)
);

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families(id) on delete cascade,
  name text not null,
  icon text,
  color text,
  unique (family_id, name)
);

create table public.expenses (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families(id) on delete cascade,
  user_id uuid not null default auth.uid() references auth.users(id),
  category_id uuid references public.categories(id) on delete set null,
  amount numeric not null check (amount > 0),
  note text,
  spent_on date not null default current_date,
  receipt_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index expenses_family_date_idx on public.expenses (family_id, spent_on desc);

create table public.budgets (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families(id) on delete cascade,
  category_id uuid not null references public.categories(id) on delete cascade,
  amount numeric not null check (amount > 0),
  unique (family_id, category_id)
);

alter table public.profiles enable row level security;
alter table public.families enable row level security;
alter table public.family_members enable row level security;
alter table public.categories enable row level security;
alter table public.expenses enable row level security;
alter table public.budgets enable row level security;

create function public.is_family_member(fid uuid) returns boolean
language sql stable security definer set search_path to 'public' as $$
  select exists (
    select 1 from public.family_members
    where family_id = fid and user_id = auth.uid()
  );
$$;

create function public.create_family(family_name text, family_currency text default 'INR')
returns uuid language plpgsql security definer set search_path to 'public' as $$
declare fid uuid;
begin
  insert into families (name, currency, created_by)
  values (family_name, family_currency, auth.uid()) returning id into fid;

  insert into family_members (family_id, user_id, role) values (fid, auth.uid(), 'admin');

  insert into categories (family_id, name, icon, color) values
    (fid, 'Groceries', 'shopping_cart', '#4CAF50'),
    (fid, 'Rent', 'home', '#3F51B5'),
    (fid, 'Utilities', 'bolt', '#FF9800'),
    (fid, 'Transport', 'directions_car', '#009688'),
    (fid, 'Health', 'favorite', '#E91E63'),
    (fid, 'Education', 'school', '#9C27B0'),
    (fid, 'Entertainment', 'movie', '#F44336'),
    (fid, 'Other', 'category', '#607D8B');
  return fid;
end;
$$;

create function public.join_family(code text)
returns uuid language plpgsql security definer set search_path to 'public' as $$
declare fid uuid;
begin
  select id into fid from families where invite_code = code;
  if fid is null then raise exception 'Invalid invite code'; end if;
  insert into family_members (family_id, user_id) values (fid, auth.uid())
  on conflict do nothing;
  return fid;
end;
$$;

create function public.monthly_summary(fid uuid, month_start date)
returns table(category_id uuid, category_name text, user_id uuid, total numeric)
language sql stable as $$
  select e.category_id, c.name, e.user_id, sum(e.amount)
  from expenses e left join categories c on c.id = e.category_id
  where e.family_id = fid
    and e.spent_on >= month_start
    and e.spent_on < (month_start + interval '1 month')
  group by e.category_id, c.name, e.user_id;
$$;

create policy budgets_all on public.budgets for all
  using (is_family_member(family_id)) with check (is_family_member(family_id));
create policy categories_all on public.categories for all
  using (is_family_member(family_id)) with check (is_family_member(family_id));
create policy expenses_select on public.expenses for select
  using (is_family_member(family_id));
create policy expenses_insert on public.expenses for insert
  with check (is_family_member(family_id) and user_id = auth.uid());
create policy expenses_update on public.expenses for update
  using (user_id = auth.uid());
create policy expenses_delete on public.expenses for delete
  using (user_id = auth.uid());
create policy families_select on public.families for select
  using (is_family_member(id));
create policy members_select on public.family_members for select
  using (is_family_member(family_id));
create policy profiles_select on public.profiles for select
  using (id = auth.uid() or exists (
    select 1 from family_members a join family_members b on a.family_id = b.family_id
    where a.user_id = auth.uid() and b.user_id = profiles.id));
create policy profiles_update on public.profiles for update
  using (id = auth.uid());
