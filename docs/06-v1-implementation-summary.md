# Family Expense Tracker V1: implementation summary

Status as of 2026-12-19. This document records what has been built for V1, how it is built, and what is still open. The design targets are in `01` to `03`; the feature list comes from `expense_tracker_prd.md`; day-to-day working rules for contributors are in `CLAUDE.md`.

## 1. Key points

- **Product:** A shared expense tracker for one household. Every member of a family sees every expense and income entry; only the person who added an entry can change or delete it.
- **Stack:** Flutter (Dart `^3.12.2`, Android first), Riverpod for state, go_router for navigation, Supabase for everything on the server (auth, Postgres, row security, SQL functions, Realtime). There is no application server.
- **Security boundary:** Supabase row security and a few `security definer` functions. The app holds only the publishable key; the service-role key never ships.
- **Money rule:** Amounts are `numeric(12,2)` in Postgres. Dart uses `double` only at the boundary (parse the form, display the result). Every total, percentage, balance and budget figure is calculated in SQL. Dart never adds, subtracts or compares amounts.
- **Status:** Phases 0 to 6 are complete in code and in the database. Phase 7 (hardening and release) is partly done. 137 automated tests pass. Nothing from Phases 1 to 6 has been confirmed on a real device yet, and the two-user test has not been run.
- **PRD adaptation:** The PRD describes a single-user, offline app built on Hive. We use only its feature list and acceptance criteria. Guest mode and offline storage are dropped, and an app lock and data export are deferred.

## 2. Architecture

```
Screen (ConsumerWidget)  ->  Riverpod provider  ->  Repository  ->  Supabase (auth / from / rpc / stream)
```

| Layer | Where | Notes |
|---|---|---|
| Entry point | `lib/main.dart` | Initialises Supabase from `DevEnv` (`url`, `publishableKey`), loads `SharedPreferences`, wraps the app in `ProviderScope`. |
| Configuration | `.dev.env` to `lib/config/dev_env.g.dart` (envied) | Both are gitignored. Points at Supabase project `family_expense` (ref `yidvxtmpwusynjzdmkku`). |
| Navigation | `lib/app/router.dart`, `lib/app/app_shell.dart` | One `GoRouter`; four tabs in a `StatefulShellRoute.indexedStack`; redirect rules in the pure, tested function `redirectFor`. |
| Theme | `lib/app/theme.dart` | Light and dark themes; the choice is saved on the device. |
| Shared code | `lib/core/` | `app_failure.dart` (one error mapper), `money.dart` (`formatAmount`, tabular figures), `amount.dart` (`validateAmount`), `dates.dart`, `colors.dart`, `undo_delete.dart`. |
| Features | `lib/features/<feature>/` | Each feature owns its model, repository, providers and screens. Repositories are the only code that calls Supabase. |

**State management rules**
- Repositories are plain `Provider`s; async data uses `FutureProvider` or `StreamProvider` (`.family` when keyed by family or month).
- Server data lives only in providers. Form fields, spinners and inline errors stay in the widget with `setState`.
- After a write, the code calls `ref.invalidate(...)` on the providers it affects. Only the expense feed updates by itself, through Realtime.

**Navigation rules**
- Signed out goes to `/login`. Signed in without a family goes to `/family-setup`. Signed in with a family is sent away from the auth and setup screens.
- While the family is still loading, or fails to load, the router does not redirect.
- Screens read the family id from `myFamilyProvider`; it is never passed through the route.

## 3. Features delivered

### Phase 0: gaps in the first scaffold
- Category is required on the expense form; future dates are blocked.
- All screens report errors through `AppFailure`, including "Invalid invite code".
- Invite dialog shows the family's 8-character code with a Copy button.
- Schema and migrations captured in `supabase/migrations/`; two-user test script written (`05-two-user-test-script.md`).

### Account and family (before and during Phase 0)
- Email and password sign up and log in. Email confirmation is on in the Supabase project, so a new user must open the emailed link first.
- A database trigger creates each user's `profiles` row at sign-up.
- Family setup: create a family (with 8 default categories, creator becomes admin) or join one with an invite code.

### Phase 1: expenses and history
- Add, edit and delete expenses (amount, category, note, date).
- Only the payer can edit or delete. Delete asks first, then gives a 5-second Undo before the row is really removed. Rows also have a long-press menu.
- History tab: search by note or category name (300 ms debounce), category multi-select, date presets (this week, this month, last month, this year, custom range), four sort orders, Clear filters, and Load more (50 per page). It queries the database directly, so it is not limited to the live feed's 200 rows.

### Phase 2: dashboard and navigation
- Bottom navigation: Home, History, Reports, Settings. The Add button (on Home and History) opens a sheet with Add expense and Add income.
- Home: month picker, Income, Spent (with count), Saved or Overspent, the budget card, and the 5 most recent expenses with View all.
- Loading placeholders, empty state, and Retry on each part.

### Phase 3: reports
- Reports tab with a month picker and a total card (spent, income, savings).
- By category (pie chart and list), by person (bars and list), month by month (6 or 12 months), day by day (line chart).
- Tapping a category or a month opens History with that filter already applied.
- Every chart has a text list beside it for screen readers.

### Phase 4: budgets
- One total budget per family per month, which any member can set, change or remove.
- Budget screen and a Home card with a progress bar, spent, and what is left or how far over.
- In-app alerts: amber from 90% used, red once spending goes past 100%. These are on-screen messages, not phone notifications.

### Phase 5: income and savings
- Add, edit and delete income with a source (Salary, Freelance, Business, Gift, Interest, or a custom name under Other).
- Income is visible to the whole family; only the person who added it can change it.
- Income list screen (opened from the Home Income card); savings or overspend shown on Home and in Reports.

### Phase 6: settings
- Account: change your display name, see your email.
- Family: name, your role, Invite someone, member list with an Admin label.
- Appearance: System, Light or Dark, saved on the device.
- Currency: only the family admin can change it. It changes the label shown; amounts are not converted.
- Privacy note and sign out (with confirmation).

### Phase 7 part 1: hardening
- No-network errors show "No connection" for auth, database and function calls.
- Redirect rules extracted and covered by 8 tests.
- Amounts use fixed-width digits so columns line up.
- A 130% large-text test on a small phone found and fixed five layout overflows; the test stays in the suite.
- Android app label is "Family Expense".
- Checked: the publishable key appears only in the two gitignored config files; no service-role key exists in the project.

## 4. Database (Supabase project `family_expense`)

All tables are in `public` with row security on. Family-scoped access goes through `is_family_member()`.

| Table | Purpose |
|---|---|
| `profiles` | Display name per user, created by trigger at sign-up. |
| `families` | Family name, invite code, currency (three capital letters). |
| `family_members` | Membership and role (`admin` or `member`). |
| `categories` | Per-family categories with icon and colour; 8 defaults on creation. |
| `expenses` | Amount, category, note, `spent_on` date, payer. In the Realtime publication. |
| `income` | Amount, source, note, `received_on` date, payer. Same access rules as expenses. |
| `monthly_budgets` | One total budget per family per month. |
| `budgets` | Older per-category limit with no month. Not used by the app. |

**SQL functions used by the app**
- Family: `create_family`, `join_family`, `set_family_currency` (admin only).
- Dashboard and reports: `month_balance`, `category_totals`, `member_totals`, `monthly_trend`, `daily_totals`.
- Budget: `budget_status`.
- The report and budget functions run with the caller's rights (so row security applies), use an empty `search_path`, and can be called only by signed-in users.

**Migrations applied** (files in `supabase/migrations/`, each checked after applying):

| Version | Name |
|---|---|
| 20261216070802 | `create_profile_on_signup` |
| 20261217051326 | `fix_expenses_update_policy_with_check` |
| 20261218022655 | `enable_expenses_realtime_and_touch_updated_at` |
| 20261219023022 | `add_month_total_function` (no longer used by the app) |
| 20261219035810 | `add_report_functions` |
| 20261219043150 | `add_monthly_budgets` |
| 20261219074610 | `add_income` |
| 20261219085303 | `add_set_family_currency` |

`00000000000000_baseline_schema.sql` is a reconstructed reference snapshot and is never run. Undo statements for each migration are recorded in `CLAUDE.md`.

## 5. Decisions made

| Topic | Decision |
|---|---|
| Direction | Family app on Supabase, not the PRD's single-user offline app. |
| Keys | Loaded through envied `DevEnv`; `Supabase.initialize` uses `publishableKey`. |
| Money in Dart | `double` at the boundary only; all arithmetic in SQL. |
| Categories | The database's 8 defaults, created inside `create_family`. |
| Budget | One total per family per month; alerts at 90% and above 100% (PRD values). |
| Income | In V1, visible to the whole family, editable only by its author. |
| Currency | Admin only, symbol change without conversion. |
| Settings scope | Core only; app lock and export deferred. |
| Site URL | Option C (leave the default) until all features are done. |

## 6. Testing

- `flutter test`: 138 tests pass in 20 files. They cover the error mapper, money and amount rules, dates, the redirect rules, every main screen (with fake repositories injected through provider overrides), and the 130% large-text check.
- `flutter analyze`: only the Flutter 3.50 `material.dart` deprecation notices, which come from the SDK.
- Database: every migration was read back and its functions checked against live data with read-only queries.
- **Not done yet:** a run of Phases 1 to 6 on a real device, and the two-user script (`05-two-user-test-script.md`), including joining by invite code, Realtime between two phones, and row security with a second user.

## 7. Known limits in V1

- History shows expenses only; income is on its own screen.
- Income is not in the month-by-month chart and is not live (Realtime covers expenses only).
- On another phone, deletes and budget or income changes may need a pull to refresh.
- Budget alerts are on-screen only and show whenever the condition holds.
- No per-category budgets, no grouping of small categories into "Other", no tap-through from a person in Reports.
- A half-filled form is lost if the app is killed (PRD 8.4).
- The invite dialog copies the code but has no share sheet.

## 8. Pending work

**Proposed, waiting for approval (database)**
1. Security migration: stop signed-out callers from running `create_family`, `join_family`, `is_family_member` and `monthly_summary`, and give `monthly_summary` a fixed `search_path`. Flagged by the Supabase security advisor.
2. Optional performance migration: rewrite eight row-security policies to check the user once per query, and index seven foreign keys.

**Needs the project owner (accounts and decisions)**
- Final application id: done (`com.padmaojha.familyexpense`).
- Release signing key (release builds use the debug key).
- Generate the launcher icon (`flutter_launcher_icons` is configured for Android).
- An SMTP provider for confirmation emails.
- Site URL: option A (hosted "Email confirmed" page) or B (deep link into the app) before inviting family. Today links land on `localhost:3000`; confirmation still works.
- Supabase staging project, backups, and leaked-password protection.
- The device test and the two-user test.

**Open design decisions** (do not implement without asking)
- Who paid (an expense for someone else), admin-only writes for categories and budgets, voice vendor, iOS scope, email confirmation, invite-code strength.

**Deferred and post-V1**
- App lock (PIN or fingerprint) and data export.
- Voice entry, AI insights, receipt scanning, bank sync, multiple wallets, savings goals, recurring entries, push notifications, a family switcher.
