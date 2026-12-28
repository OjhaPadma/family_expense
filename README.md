<img src="docs/icon.png" width="88" alt="Family Expense app icon">

# Family Expense

[![CI](https://github.com/OjhaPadma/family_expense/actions/workflows/ci.yml/badge.svg)](https://github.com/OjhaPadma/family_expense/actions/workflows/ci.yml) ![Flutter](https://img.shields.io/badge/Flutter-Dart-02569B?logo=flutter) ![Supabase](https://img.shields.io/badge/Supabase-Postgres-3ECF8E?logo=supabase) ![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)

A shared expense tracker for a household. Everyone in the family adds expenses
and income to one ledger and sees the same totals, budget and reports.

Built with Flutter and Supabase (no application server). State management is
Riverpod and navigation is go_router.

## See it running

**[Watch the 21-second demo](docs/family-expense-demo.mp4)**: a parent adds a school
bus pass, the shared budget passes 90% and warns the family, and the reports
update. Android is on the left, iPhone on the right.

| | Home | Add expense | History | Reports | Family |
|---|---|---|---|---|---|
| **Android** | <img src="docs/screenshots/android/1-home.png" width="150" alt="Android: home with the budget warning"> | <img src="docs/screenshots/android/2-add.png" width="150" alt="Android: adding an expense"> | <img src="docs/screenshots/android/3-history.png" width="150" alt="Android: searching the history"> | <img src="docs/screenshots/android/4-reports.png" width="150" alt="Android: spending by category"> | <img src="docs/screenshots/android/5-family.png" width="150" alt="Android: family members and settings"> |
| **iPhone** | <img src="docs/screenshots/ios/1-home.png" width="150" alt="iPhone: home with the budget warning"> | <img src="docs/screenshots/ios/2-add.png" width="150" alt="iPhone: adding an expense"> | <img src="docs/screenshots/ios/3-history.png" width="150" alt="iPhone: searching the history"> | <img src="docs/screenshots/ios/4-reports.png" width="150" alt="iPhone: spending by category"> | <img src="docs/screenshots/ios/5-family.png" width="150" alt="iPhone: family members and settings"> |

The family, names and amounts are made up.

**Try it on Android:** download the sample app from the
[Releases page](https://github.com/OjhaPadma/family_expense/releases). On iPhone,
run it from source with the command below.

The sample app opens straight into that family, with no sign-in and no
backend. Changes reset when it closes:

```bash
flutter run -t lib/main_sample.dart
```

## Features

- **Family accounts:** sign up with email and password, create a family or join
  one with an 8-character invite code.
- **Expenses:** add, edit and delete with a category, note and date. Only the
  person who added an entry can change it. Deleting has a 5-second Undo.
- **Income:** record income by source (Salary, Freelance, Business, Gift,
  Interest, Other) and see savings for the month.
- **Home dashboard:** month picker, income, spending, savings, budget progress
  and the latest expenses grouped by day.
- **History:** search, category and date filters, sorting and paging.
- **Monthly budget:** one shared budget per month, with in-app warnings at 90%
  and when it is exceeded.
- **Reports:** spending by category (donut), by person, month by month and day
  by day. Charts link through to a pre-filtered History.
- **Settings:** display name, family members, invite code, light/dark/system
  theme, and the family currency (admin only).
- **Live updates:** the expense feed uses Supabase Realtime.

The UI follows a Stitch design (Teal & Slate theme, Poppins font).

Not in this version: receipts, push notifications, offline use, recurring
expenses, CSV export, settling up, app lock and per-category budgets.

## Documentation

| Document | What it covers |
| --- | --- |
| [User guide](docs/07-user-guide.md) | Step-by-step guide for family members |
| [V1 implementation summary](docs/06-v1-implementation-summary.md) | What is built, the database, decisions, testing, pending work |
| [System design](docs/01-system-design-guide.md) | Architecture, data model, open decisions |
| [Flutter guide](docs/02-flutter-implementation-guide.md) | Screens, routes and stages |
| [Supabase guide](docs/03-supabase-backend-guide.md) | Tables, row security and functions |
| [Two-user test script](docs/05-two-user-test-script.md) | Manual check with two accounts |
| [CLAUDE.md](CLAUDE.md) | Detailed project notes for contributors and coding assistants |

## Getting started

### Requirements

- Flutter with Dart SDK `^3.12.2`
- A Supabase project with the schema from [`supabase/`](supabase/README.md)

### Set up

1. Install dependencies:

   ```bash
   flutter pub get
   ```

2. Create a `.dev.env` file in the project root (it is gitignored) with your
   Supabase project's values:

   ```
   SUPABASE_URL=https://<your-project-ref>.supabase.co
   SUPABASE_ANON_KEY=<your project's publishable key>
   SUPABASE_PROJECT_ID=<your-project-ref>
   ```

   Only the publishable (anon) key belongs in the app. Never put a
   service-role key in the client. `SUPABASE_URL` and `SUPABASE_PROJECT_ID`
   must name the same project.

3. Generate the environment code:

   ```bash
   dart run build_runner build --delete-conflicting-outputs
   ```

4. Run the app:

   ```bash
   flutter devices
   flutter run -d <device-id>
   ```

Do not run `flutter create`; the platform folders already exist.

## Signed Android APK

The shared APK is the sample app, so it holds no Supabase address or key.
Release builds are signed with the key named in `android/key.properties`, which
is gitignored along with the key itself:

```
storeFile=/absolute/path/to/your-key.jks
storePassword=...
keyAlias=...
keyPassword=...
```

```bash
flutter build apk --release -t lib/main_sample.dart
```

Without that file the build falls back to the debug key, which is fine for
trying it on your own phone but not for sharing.

## Development

```bash
flutter analyze
flutter test
```

`flutter analyze` currently reports only `deprecated_member_use` notices about
`package:flutter/material.dart`; they come from the installed Flutter SDK.

Tests use fake repositories injected through Riverpod overrides, so they need
no network and no `.dev.env`.

GitHub Actions runs `flutter analyze --no-fatal-infos` and `flutter test` (146
tests) on every push to main or develop and on every pull request.

## Project layout

```
lib/
  main.dart          entry point, Supabase setup
  main_sample.dart   sample app: made-up family, no Supabase
  sample/            the made-up data behind it
  app/               router, theme, app shell (bottom navigation)
  core/              money, dates, colours, error mapping, shared helpers
  config/            environment values (generated from .dev.env)
  features/
    auth/  family/  expense/  income/  home/
    history/  budget/  reports/  settings/  summary/
supabase/            migrations (a record of the live database)
docs/                design guides, user guide, test script
test/                unit and widget tests
```

Each feature talks to Supabase only through its repository; screens read data
through Riverpod providers.

## Database

The live Supabase project owns the schema, row security and SQL functions. The
`supabase/` folder keeps a record of them as migrations. Money is stored as
`numeric(12,2)`, and monthly totals and report figures are computed in SQL, not
added up in Dart. See [supabase/README.md](supabase/README.md).

## License

MIT. See [LICENSE](LICENSE).
