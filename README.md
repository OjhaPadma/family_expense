<img src="docs/icon.png" width="88" alt="Family Expense app icon">

# Family Expense

A shared household tracker for expenses, income and a monthly budget. Everyone in the family sees the same numbers, updated live. Built with Flutter, Riverpod and Supabase.

## See it running

**[Watch the 21-second demo](docs/family-expense-demo.mp4)**: a parent adds a school bus pass, the family's budget warning appears, then they search the history and look at the reports. Android is on the left, iPhone on the right.

| | Home | Add expense | History | Reports | Family |
|---|---|---|---|---|---|
| **Android** | <img src="docs/screenshots/android/1-home.png" width="150" alt="Android: month totals, budget warning and recent expenses"> | <img src="docs/screenshots/android/2-add.png" width="150" alt="Android: adding an expense"> | <img src="docs/screenshots/android/3-history.png" width="150" alt="Android: history searched for groceries"> | <img src="docs/screenshots/android/4-reports.png" width="150" alt="Android: spending by category"> | <img src="docs/screenshots/android/5-family.png" width="150" alt="Android: family members and settings"> |
| **iPhone** | <img src="docs/screenshots/ios/1-home.png" width="150" alt="iPhone: month totals, budget warning and recent expenses"> | <img src="docs/screenshots/ios/2-add.png" width="150" alt="iPhone: adding an expense"> | <img src="docs/screenshots/ios/3-history.png" width="150" alt="iPhone: history searched for groceries"> | <img src="docs/screenshots/ios/4-reports.png" width="150" alt="iPhone: spending by category"> | <img src="docs/screenshots/ios/5-family.png" width="150" alt="iPhone: family members and settings"> |

The family, names and amounts shown are made up, and the recording runs on sample data instead of the live backend.

## What it does

- **Shared family:** create a family or join one with an invite code. Everyone sees every entry; only the person who added it can change or delete it.
- **Expenses and income:** add, edit, and delete with a 5-second undo. New expenses appear on the other phones through Supabase Realtime.
- **Monthly budget:** one budget for the family, with warnings at 90% and 100%.
- **History:** search notes and categories, filter by category and date, and sort.
- **Reports:** by category, by person, month by month and day by day. Tap a chart to open the matching history.
- **Settings:** display name, currency, and a light or dark theme.

## Architecture

```mermaid
flowchart LR
  UI[Screens] --> P[Riverpod providers] --> R[Repositories] --> S[Supabase]
  S --> A[Auth]
  S --> D[(Postgres with row-level security)]
  S --> F[SQL functions for totals and reports]
  D -- Realtime --> R
```

- Row-level security in Postgres decides who can read and change what. The app's own checks are only there to be helpful.
- Totals, shares and budget status come from SQL functions, so money is never added up in Dart.
- The database schema is in [supabase/migrations](supabase/migrations).

## Run locally

1. Create a Supabase project and apply the files in [supabase/migrations](supabase/migrations) in order.
2. Create `.dev.env` in the project root (git ignores it):

   ```
   SUPABASE_URL=https://your-project.supabase.co
   SUPABASE_ANON_KEY=your-publishable-key
   SUPABASE_PROJECT_ID=your-project
   ```

3. Run:

   ```bash
   flutter pub get
   dart run build_runner build --delete-conflicting-outputs
   flutter run
   ```

Never put the service-role key in the app.

## Testing

```bash
flutter analyze
flutter test
```

137 tests cover money formatting, sign-in redirects, budgets, history filters, reports and the main screens, including large text on a small phone.

## Signed Android APK

Create `android/key.properties` (git ignores it) with `storeFile`, `storePassword`, `keyAlias` and `keyPassword`, then run:

```bash
flutter build apk --release
```

Without that file the build falls back to debug keys, so don't publish that APK.
