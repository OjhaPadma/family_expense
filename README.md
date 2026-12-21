# Family Expense

[![CI](https://github.com/OjhaPadma/family_expense/actions/workflows/ci.yml/badge.svg)](https://github.com/OjhaPadma/family_expense/actions/workflows/ci.yml) ![Flutter](https://img.shields.io/badge/Flutter-Dart-02569B?logo=flutter) ![Supabase](https://img.shields.io/badge/Supabase-Postgres-3ECF8E?logo=supabase) ![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)

A shared expense, income and budget tracker for one household. Every family member sees every entry in real time; only the person who added an entry can change it. Built with Flutter and Riverpod on a Supabase backend, with no application server.

## Highlights

- **Real-time family sharing:** create a family, invite members with an 8-character code, and see new expenses appear live through Supabase Realtime.
- **Security in the database:** Postgres row-level security on every table, plus `security definer` functions for joining a family and changing currency. The app ships only the publishable key.
- **Money done right:** amounts are `numeric(12,2)` in Postgres and every total, percentage, balance and budget figure is calculated in SQL, so Dart never does floating-point money maths.
- **Tested:** 137 automated unit and widget tests, including a 130% large-text test on a small phone that fails on any layout overflow. CI runs analyze and tests on every push.

## Features

| Area | What you can do |
|---|---|
| Expenses | Add, edit and delete with category, note and date; 5-second undo on delete; payer-only edits |
| History | Search by note or category, multi-select categories, date presets or a custom range, four sort orders, paging |
| Home | Month picker, income, spent, saved or overspent, budget progress, latest 5 expenses |
| Reports | By category (pie), by person (bars), month by month (6 or 12 months), day by day (line); tap through to filtered history; text lists beside every chart for screen readers |
| Budgets | One monthly family budget with amber (90%) and red (over 100%) alerts |
| Income | Salary, freelance, business, gift, interest or a custom source; savings shown on Home and Reports |
| Settings | Display name, family members and invites, light/dark/system theme, family currency (admin only), sign out |

## Architecture

```
Screen (ConsumerWidget) -> Riverpod provider -> Repository -> Supabase (auth / tables / RPC / Realtime)
```

- `lib/app/`: router (go_router with a tested redirect function), four-tab shell, theme
- `lib/core/`: shared error mapping, money formatting, amount validation, dates
- `lib/features/<feature>/`: each feature owns its model, repository, providers and screens; repositories are the only code that talks to Supabase
- `supabase/migrations/`: schema, row-level security policies and SQL functions
- `docs/`: product requirements, system design, Flutter and Supabase guides, implementation summary

| Layer | Choice |
|---|---|
| UI | Flutter, Material 3, fl_chart |
| State | Riverpod 3 |
| Navigation | go_router (StatefulShellRoute) |
| Backend | Supabase: Auth, Postgres, RLS, SQL functions, Realtime |
| Config | envied (keys kept out of git) |
| CI | GitHub Actions: analyze and test |

## Run it

1. Create a Supabase project and apply the files in `supabase/migrations/` (see `supabase/README.md`).
2. Create `.dev.env` in the repo root (it is gitignored):

   ```
   SUPABASE_URL=https://<your-project>.supabase.co
   SUPABASE_ANON_KEY=<your publishable key>
   SUPABASE_PROJECT_ID=<your-project-ref>
   ```

3. Generate the config and run:

   ```bash
   flutter pub get
   dart run build_runner build --delete-conflicting-outputs
   flutter run
   ```

Tests need no network or keys: `flutter test`.

## License

MIT. See [LICENSE](LICENSE).
