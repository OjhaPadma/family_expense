# Version 1 Supabase Backend Guide

This guide sets up the Supabase project for the Family Expense Tracker. The generated plan is the roadmap. The Claude reference supplies the schema, policies, and RPC functions. Flutter behavior is in the Flutter guide. Shared conflicts and the voice payload are in the system design guide.

Version 1 does not create a Storage bucket, a receipt policy, a `device_tokens` table, or a push Edge Function. An Edge Function is optional and exists only after the voice spike chooses a remote interpreter.

## Sources

Both source files were readable and sit outside this repository. Paths and conflicts 1 through 11 are in the system design guide. This guide does not close them.

There is no `supabase/` directory in the app repo yet. SQL belongs in migrations applied with the Supabase CLI. Do not leave the only copy in the dashboard.

The dashboard SQL editor runs with a privileged role. A query that returns rows there does not prove RLS. RLS tests use two real Auth users.

## Names this guide owns

Tables: `profiles`, `families`, `family_members`, `categories`, `expenses`, `budgets`.

Functions: `handle_new_user`, `is_family_member`, `create_family`, `join_family`, `monthly_summary`, `touch_updated_at`.

Triggers: `on_auth_user_created`, `expenses_touch`.

Seeded categories: Groceries, Rent, Utilities, Transport, Health, Education, Entertainment, Other.

The Flutter app calls `create_family` with `family_name`, `join_family` with `code`, and `monthly_summary` with `fid` and `month_start`.

## Stage A. Project and environments

**Purpose:** Separate local, staging, and production before any real household data exists.

**Dependencies:** A Supabase account. The CLI installed locally. Conflict 3 is not required to create projects. It is required before the Flutter app points at one.

**Tasks:**

1. Create three hosted projects, or two if the team explicitly skips staging. Suggested names: `family-expense-staging` and `family-expense-prod`. Use a local stack for development rather than pointing every debug build at production.
2. Choose a region close to the users. The reference suggestion for users in India is Mumbai or Singapore. Use one region for staging and production so timing and backups behave the same. Record the choice.
3. Save each database password in a team password store. Do not put it in Git or in the Flutter app.
4. In **Project Settings > API** for each hosted project, copy the project URL and the anon (publishable) key into the secret mechanism the Flutter guide is using. Copy the service-role key only into the password store and, if needed later, Edge Function secrets. Never into Dart defines, `.dev.env`, or the client.
5. In the repo root, start the CLI layout:

```bash
supabase init
```

Commit `supabase/config.toml` and `supabase/migrations`. Do not commit `.temp` or linked service keys.

6. Local stack:

```bash
supabase start
```

Use the local URL and local anon key from the CLI output for day-to-day Flutter debug builds when the secret mechanism is ready.

7. Link staging and production only when you intend to push. Example placeholders:

```bash
supabase link --project-ref <STAGING_PROJECT_REF>
supabase db push
```

Run `db push` against production only after the same migration files have been applied to staging and the Stage F tests have passed there.

8. Leave email confirmation off only on local and, if the decision log allows it, staging. Production follows conflict 9. The reference default mailer is rate-limited. Before anyone outside the team signs up on production, configure custom SMTP in **Authentication > Emails**. Do not invent an SMTP vendor here.
9. The free tier pauses after inactivity. The reference says to move the project households will rely on to Pro and to enable daily backups before real use. Do that for production before the family beta. Staging can stay on a smaller plan if the team accepts pauses.

**Expected result:** Local, staging, and production each have a URL and an anon key stored outside Git. Migrations are the source of truth. The service-role key is not in the app repo.

**Definition of done:** `supabase start` works. Staging has been linked once. Production has not received scratch SQL that is missing from `supabase/migrations`.

## Stage B. Initial migration

**Purpose:** Create the Version 1 schema from the reference, in an order that can be replayed.

**Dependencies:** Stage A. Conflicts 2 and 11 are not applied in this stage. They are written as follow-up migrations only after confirmation.

**Tasks:**

1. Create the migration with the CLI so the timestamp is valid:

```bash
supabase migration new init_family_expense
```

2. Put the reference SQL into that file, in this order: tables and index, profile trigger, helper and policies, RPCs, realtime and `updated_at`. The SQL below is the reference schema. Apply it as written for the first migration.

Tables:

```sql
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  avatar_url text,
  created_at timestamptz not null default now()
);

create table public.families (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  invite_code text not null unique default substr(md5(random()::text), 1, 8),
  currency text not null default 'INR',
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);

create table public.family_members (
  family_id uuid references public.families(id) on delete cascade,
  user_id uuid references auth.users(id) on delete cascade,
  role text not null default 'member' check (role in ('admin','member')),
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
  user_id uuid not null references auth.users(id) default auth.uid(),
  category_id uuid references public.categories(id) on delete set null,
  amount numeric(12,2) not null check (amount > 0),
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
  amount numeric(12,2) not null check (amount > 0),
  unique (family_id, category_id)
);
```

`receipt_path` stays null in Version 1. Do not add a bucket for it.

Profile trigger:

```sql
create function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, coalesce(new.raw_user_meta_data->>'display_name', split_part(new.email, '@', 1)));
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();
```

3. Reset the local database and confirm the migration applies cleanly:

```bash
supabase db reset
```

**Expected result:** Local Postgres has the six tables, the amount checks, the date column, the unique invite code, the unique budget, and the expense index. No storage objects exist.

**Definition of done:** A second `supabase db reset` from an empty local volume succeeds without hand edits in the dashboard.

## Stage C. RLS and reference policies

**Purpose:** Turn on RLS and add the reference policies before any client is pointed at the project.

**Dependencies:** Stage B.

**Tasks:**

1. Append the reference helper and policies to the same initial migration if it has not been shared yet. If it has already been applied on staging, add a new migration instead of editing a pushed file.

```sql
create function public.is_family_member(fid uuid)
returns boolean language sql security definer stable set search_path = public as $$
  select exists (
    select 1 from public.family_members
    where family_id = fid and user_id = auth.uid()
  );
$$;

alter table public.profiles enable row level security;
alter table public.families enable row level security;
alter table public.family_members enable row level security;
alter table public.categories enable row level security;
alter table public.expenses enable row level security;
alter table public.budgets enable row level security;

create policy profiles_select on public.profiles for select using (
  id = auth.uid() or exists (
    select 1 from public.family_members a
    join public.family_members b on a.family_id = b.family_id
    where a.user_id = auth.uid() and b.user_id = profiles.id)
);
create policy profiles_update on public.profiles for update using (id = auth.uid());

create policy families_select on public.families for select using (public.is_family_member(id));
create policy members_select on public.family_members for select using (public.is_family_member(family_id));

create policy categories_all on public.categories for all
  using (public.is_family_member(family_id)) with check (public.is_family_member(family_id));
create policy budgets_all on public.budgets for all
  using (public.is_family_member(family_id)) with check (public.is_family_member(family_id));

create policy expenses_select on public.expenses for select using (public.is_family_member(family_id));
create policy expenses_insert on public.expenses for insert
  with check (public.is_family_member(family_id) and user_id = auth.uid());
create policy expenses_update on public.expenses for update using (user_id = auth.uid());
create policy expenses_delete on public.expenses for delete using (user_id = auth.uid());
```

2. Do not add client insert or update policies on `families` or `family_members`. Membership changes go through the RPCs in Stage D.
3. There is no profile insert policy. The trigger inserts the profile as a definer function. Confirm a signed-up user can read their own profile. If they cannot, fix that with a migration that still limits insert to the trigger or to `id = auth.uid()`. Do not open profiles to all users.
4. Leave `categories_all` and `budgets_all` as any-member writes until conflict 2 is confirmed. Document that the Flutter budget screen must not claim an admin-only rule while these policies are live.
5. After every future table, enable RLS in the same migration. A public table without RLS is readable with the anon key.

**Expected result:** All six tables have RLS enabled. A user with no membership cannot select families.

**Definition of done:** Stage F tests pass against this SQL on local or staging.

## Stage D. Functions for create, join, and summary

**Purpose:** Put privileged writes and monthly totals in Postgres, as the reference specifies.

**Dependencies:** Stage C. Conflict 11 may add a later migration. It does not change the function bodies below.

**Tasks:**

1. Add the reference functions.

```sql
create function public.create_family(family_name text, family_currency text default 'INR')
returns uuid language plpgsql security definer set search_path = public as $$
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
returns uuid language plpgsql security definer set search_path = public as $$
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
returns table (category_id uuid, category_name text, user_id uuid, total numeric)
language sql security invoker stable as $$
  select e.category_id, c.name, e.user_id, sum(e.amount)
  from expenses e left join categories c on c.id = e.category_id
  where e.family_id = fid
    and e.spent_on >= month_start
    and e.spent_on < (month_start + interval '1 month')
  group by e.category_id, c.name, e.user_id;
$$;
```

2. Keep `monthly_summary` as `security invoker`. Do not change it to definer to “make reports easier”. Invoker is what keeps another family’s totals closed.
3. `create_family` stores `auth.uid()` as `created_by` and as the admin member. If `auth.uid()` is null, the insert fails the foreign key. Do not replace that with the service role.
4. `join_family` returns the family id even when the membership already existed (`on conflict do nothing`). The Flutter guide maps a duplicate join in the UI when it can detect one. The database must not create a second membership row. The primary key already prevents that.
5. Invite codes stay on the reference default until conflict 10 is confirmed. Do not describe them as unguessable. A later migration can change the default for new families without rewriting history.
6. **Proposed grant change, apply only after conflict 11 is confirmed.** Do not put this in the first migration until then. The reference SQL does not include it. Function signatures must match what Postgres created, including the defaulted argument.

```sql
revoke all on function public.create_family(text, text) from public, anon;
revoke all on function public.join_family(text) from public, anon;
grant execute on function public.create_family(text, text) to authenticated;
grant execute on function public.join_family(text) to authenticated;
```

If `revoke` fails because the signature differs, inspect the function in `pg_proc` and fix the migration. Do not grant these functions to `anon` to silence the error.

**Expected result:** A signed-in user can create a family, receive eight categories, and join another family by code. `monthly_summary` for a family the user does not belong to returns no rows.

**Definition of done:** The Stage F script covers create, bad code, cross-family summary, and the eight seed names.

## Stage E. Realtime and expense updates

**Purpose:** Let the Flutter stream see `expenses` changes, and keep `updated_at` current.

**Dependencies:** Stage B.

**Tasks:**

1. Add the reference publication and trigger.

```sql
alter publication supabase_realtime add table public.expenses;

create function public.touch_updated_at() returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end; $$;

create trigger expenses_touch before update on public.expenses
  for each row execute function public.touch_updated_at();
```

2. If `alter publication` fails because the table is already a member, stop and check the publication. Do not drop the publication.
3. The Flutter stream reads through `expenses_select`. Do not add a second select policy unless a device test shows the stream is unauthorized. If you add one, it must still require `is_family_member(family_id)`.
4. Do not add `families` or `budgets` to the publication in Version 1. The plan only requires a live expense feed. Reports and budgets reload when the screen opens.

**Expected result:** An insert from user A appears in user B’s stream for the same family without a restart. An update changes `updated_at`.

**Definition of done:** The two-device check in the Flutter guide passes against this project.

## Stage F. Auth settings and client contract

**Purpose:** Make Auth match what the Flutter app expects.

**Dependencies:** Stages A and B. The app sends `display_name` in sign-up metadata.

**Tasks:**

1. In **Authentication > Providers**, keep Email enabled. Leave other providers off. Version 1 has no social login.
2. Set the site URL and redirect URLs only if email confirmation or password recovery needs them. Password recovery is not a required Version 1 screen in the plan. Do not build it unless the team adds it to the decision log.
3. Confirm the sign-up payload the app sends:

```dart
supabase.auth.signUp(
  email: email,
  password: password,
  data: {'display_name': name},
);
```

The trigger reads `raw_user_meta_data->>'display_name'`. If that key is missing, it falls back to the email local-part.

4. Confirm a new user has exactly one `profiles` row and no family. The app then sends them to `/family-setup`.
5. Confirm the session JWT is what RLS sees as `auth.uid()`. Create the user in the Auth UI or through the app, not by inserting into `auth.users` by hand, or the trigger and password hashing will not match the client.
6. Local and staging may disable confirmation. Production follows the decision log. When confirmation is on, the Flutter app must tolerate a sign-up with no session. Do not “fix” that by turning confirmation off on production without a recorded decision.
7. Tell the Flutter guide’s secret store which URL and anon key match this stage. Rotating the anon key means rebuilding the app.

**Expected result:** Sign-up creates `auth.users` and `profiles`. Sign-in returns a session. A user with no `family_members` row can call `create_family` and then select that family.

**Definition of done:** One user completes this on staging using the Flutter app, not only the SQL editor.

## Stage G. Expense validation and summary behavior

**Purpose:** Define the writes and reads the repositories are allowed to make.

**Dependencies:** Stages C through E.

**Tasks:**

1. Accept an expense insert only when it includes `family_id`, a positive `amount`, and a `spent_on` date. `note` may be null. `category_id` may be null only if the category was removed later. The add form still requires a category. `user_id` defaults to `auth.uid()` and the insert policy rejects any other user.
2. Reject `amount <= 0` in the database. The check already does that. Do not add a second app-only limit and forget the constraint.
3. Updates and deletes succeed only for the payer. A family member may still read the row.
4. `monthly_summary` arguments are the family id and the first day of the month. The window is half-open: `spent_on >= month_start` and `spent_on < month_start + 1 month`. The app must pass a date, not a timestamp, so time zones do not move the month boundary. `spent_on` is already a `date`.
5. The function returns one row per category and payer, with `sum(e.amount)`. The app groups those rows into charts. Do not add a second summary function for voice. Voice calls this same function.
6. Budget upsert from the app uses `onConflict: 'family_id,category_id'`. The unique constraint is what makes that valid. Budget `amount` must be `> 0`.
7. There is no month column on `budgets`. Comparing a budget to March and then to April uses the same limit. That is intentional.
8. Optional admin-only replacement, **only after conflict 2 is confirmed**. Do not apply it in the initial migration. Drop the any-member write paths and add member reads plus admin writes. Reads stay for every member.

```sql
drop policy categories_all on public.categories;
drop policy budgets_all on public.budgets;

create policy categories_select on public.categories for select
  using (public.is_family_member(family_id));
create policy budgets_select on public.budgets for select
  using (public.is_family_member(family_id));

create policy categories_admin_write on public.categories for all
  using (public.is_family_member(family_id) and exists (
    select 1 from public.family_members m
    where m.family_id = categories.family_id
      and m.user_id = auth.uid()
      and m.role = 'admin'))
  with check (public.is_family_member(family_id) and exists (
    select 1 from public.family_members m
    where m.family_id = categories.family_id
      and m.user_id = auth.uid()
      and m.role = 'admin'));

create policy budgets_admin_write on public.budgets for all
  using (public.is_family_member(family_id) and exists (
    select 1 from public.family_members m
    where m.family_id = budgets.family_id
      and m.user_id = auth.uid()
      and m.role = 'admin'))
  with check (public.is_family_member(family_id) and exists (
    select 1 from public.family_members m
    where m.family_id = budgets.family_id
      and m.user_id = auth.uid()
      and m.role = 'admin'));
```

Review this against recursion before applying it. `is_family_member` is already `security definer`. The extra `family_members` lookup in the policy must be checked with the Stage F non-admin test. If it recurses, stop and keep the reference policies until a corrected migration exists. Do not disable RLS to finish the test.

**Expected result:** Invalid amounts never persist. Summary rows for a fixture month match a hand calculation. Voice and Reports cannot drift onto different SQL.

**Definition of done:** The fixture month is written into the test notes: inputs, expected totals by category, expected totals by member.

## Stage H. Optional voice interpreter function

**Purpose:** Provide a server-side interpreter only if the Flutter spike chooses one.

**Dependencies:** The spike decision. Stages C and D are already enough for on-device parsing. Skip this entire stage if the on-device parser ships.

**Tasks:**

1. Do not create the function “just in case”. A deployed function with a provider key is a cost and a privacy surface.
2. When the spike names a provider, add one Edge Function, for example `interpret_command`. Secrets for that provider are set with the CLI or dashboard secrets, not in the repo:

```bash
supabase secrets set MODEL_API_KEY=<MODEL_API_KEY>
```

Use the provider’s real variable name in the decision log. The placeholder above is not a real key.

3. The function verifies the caller’s JWT. It accepts the transcript and the category names, and display names only for a member query. It returns the JSON intent from the system design guide. It does not insert into `expenses`, does not read the ledger, and does not use the service-role key to bypass RLS.
4. Log the intent name and an error code. Do not log the transcript.
5. Set the function’s log retention to the shortest period the team accepts, and name the provider in the privacy note the Flutter app shows.
6. If the provider is later rejected, delete the function and the secret. Ship the on-device parser instead.

**Expected result:** Either this stage is skipped and the decision log says so, or the function returns `add_expense`, `query_summary`, or `unknown` without writing a row.

**Definition of done:** A test JWT for user A cannot make the function insert an expense. A missing or bad provider response becomes `unknown` or a function error, and the app writes nothing.

## Stage I. Errors, logging, backups, retention

**Purpose:** Make failures diagnosable without storing household speech or leaking the service role.

**Dependencies:** Stages A through G. Stage H only if it exists.

**Tasks:**

1. Expected client-visible errors:
   - `Invalid invite code` from `join_family`
   - check violation on `amount`
   - unique violation on a duplicate category name or duplicate budget
   - RLS denial when a user writes another family’s row or another user’s expense
   - Auth errors for bad passwords and duplicate emails
2. Keep Postgres error text short enough for the Flutter mapper. Do not embed row contents in `raise exception`.
3. Use Supabase logs for Auth and API failures during the beta. Do not turn on extra request logging of bodies if that would store notes or transcripts.
4. The sources do not define a retention period for expenses. Until a decision exists: keep expense rows until a member deletes their own row; do not add a purge job; do not store raw transcripts in a table.
5. Enable daily backups on the production plan before real use, as the reference requires for Pro. Restore one staging backup once so the steps are known. Do not test restore on production.
6. After each migration, record who applied it and to which project. `supabase db diff` can show drift between the dashboard and Git. If someone edits production in the dashboard, capture that drift into a migration or revert it. Do not leave drift.

**Expected result:** A bad invite code and a bad amount fail in a way the app can show. Production has backups before family data depends on it. No transcript table exists.

**Definition of done:** The decision log states backup status and that transcript retention is “not stored”.

## Stage J. Tests

**Purpose:** Prove RLS and the RPCs the way the reference describes: two families, two users.

**Dependencies:** Stages B through E on the environment under test. Use the Flutter app or a small script that signs in with `signInWithPassword`. Do not use the SQL editor as the test client.

**Tasks:**

1. Create user A and user B through Auth.
2. A creates a family and adds one expense in Groceries. B creates a different family and adds one expense.
3. As A, select `expenses`, `families`, `categories`, and `budgets`. Only A’s family is returned.
4. As A, insert an expense with B’s `family_id`. The insert fails.
5. As A, insert an expense in A’s family with `user_id` set to B. The insert fails.
6. As A, update or delete B’s expense id. The call fails or changes zero rows.
7. As A, call `monthly_summary` with B’s family id and the current month start. The result is empty.
8. As A, call `join_family` with a wrong code. The call errors and A still has one membership.
9. As B, join A’s real code. B can then read A’s expenses. B still cannot delete A’s expense.
10. Create a known three-row month and compare `monthly_summary` to the hand totals.
11. If the admin-only migration was confirmed and applied, repeat a budget upsert as the non-admin and expect failure. If it was not applied, record that any member can upsert, and do not fail the test for that.
12. If the grant migration was confirmed, call `create_family` without a session and expect failure.
13. Store this script in the repo as a checklist the team can repeat, or as an automated test if the team already has a harness. The sources do not require a specific test package. A written script that was executed counts for the first beta. Automate it before a public release if the team can do so without a new backend.

**Expected result:** Cross-family reads and writes fail. Same-family reads work. Summary fails closed. The seed categories exist for the family A created.

**Definition of done:** The latest staging run of this script is dated and attached to the release notes. Production is not the first place the script runs.

## Stage K. Deploy and verify

**Purpose:** Apply the same files to production that passed staging.

**Dependencies:** Stages A through G and J. Stage H only if the spike needs it. Flutter release builds point at the production URL and anon key.

**Tasks:**

1. On staging, run `supabase db push` from a clean Git revision. Run Stage J.
2. On production, enable backups and the confirmed Auth email settings before push.
3. Push the same revision to production. Do not paste SQL into the production editor as a substitute.
4. Smoke-test production with two new users, not with copies of staging passwords:
   - sign-up creates a profile
   - create family returns an id and eight categories
   - join with the code works
   - an expense insert from the app is visible to the other member through realtime
   - `monthly_summary` matches that expense
   - a cross-family read returns nothing
5. If voice uses an Edge Function, deploy that function to production only after the staging function passed Stage H. Set the production secret separately from staging.
6. Rotate any key that was pasted into a chat, a screenshot, or a commit. Rebuild the app after rotating the anon key.
7. Post-launch work stays out of this deploy: receipt bucket and policies, `device_tokens`, budget alert function, offline sync, recurring jobs, CSV, and payer-on-behalf policies.

**Expected result:** Production schema matches Git. Two beta users can share a family and a monthly total. No service-role key was required by the app.

**Definition of done:** The smoke test is checked off on production. Dashboard drift is empty. The Flutter beta points at this project.

## Completion checklist

- [ ] Local, staging, and production are identified, and only production holds real family data.
- [ ] Migrations in Git create the six tables, checks, index, triggers, reference policies, and three RPCs.
- [ ] RLS is enabled on every public table from Stage B.
- [ ] `monthly_summary` is still `security invoker`.
- [ ] Realtime includes `expenses` only.
- [ ] The Stage J two-user script passed on staging, then the production smoke test passed.
- [ ] Service-role and database passwords are outside the app and outside Git.
- [ ] Conflict 2 and conflict 11 are either still on the reference behavior, with that fact recorded, or applied as extra migrations that passed Stage J.
- [ ] No storage bucket and no `device_tokens` table were created.
- [ ] The voice Edge Function is absent unless the spike selected it, and it cannot write expenses.

## Unresolved questions

- Are category and budget writes admin-only, and did the extra policy pass a recursion check?
- Are execute grants on `create_family` and `join_family` restricted to `authenticated`?
- Should new invite codes be longer than the 8-character default before the external beta?
- Is email confirmation on for production testers, and which SMTP provider will send the mail?
- Which region is confirmed for production?
- Does the voice spike require an Edge Function and, if so, which model provider and log retention?
- How long are expense rows kept beyond “until the payer deletes them”?
- When does this project move to Pro and daily backups relative to the first real household?

## Related guides

- [System design guide](01-system-design-guide.md)
- [Flutter implementation guide](02-flutter-implementation-guide.md)
