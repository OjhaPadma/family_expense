# Version 1 Flutter Implementation Guide

This guide is the Android and iOS client plan for the Family Expense Tracker. It follows the generated project plan as the roadmap and the Claude reference as supporting context. Architecture, names, and voice rules are defined in the system design guide. Database objects are defined in the Supabase guide.

Do not treat a screen as done on both platforms unless the platform section and the device test for that platform are done.

## Sources and current repo

The roadmap plan and the Claude reference were both readable. They are not stored inside this repository. See the system design guide for their locations and for conflicts 1 through 11. This guide uses the same names and does not close open decisions.

The app project already exists. Do not run `flutter create`. Today:

- `pubspec.yaml` already declares `supabase_flutter`, `flutter_riverpod`, `go_router`, `fl_chart`, `intl`, `image_picker`, and `envied`. Leave those version constraints as they are unless a lockfile update is a separate, reviewed change. This guide does not invent new version numbers.
- `image_picker` is unused in Version 1. Do not add a receipt screen.
- `lib/main.dart` initializes Supabase from empty strings in `lib/shared/supabase_constants.dart` and shows a placeholder `MaterialApp`.
- `lib/config/dev_env.dart` is an `envied` class pointed at `.dev.env`. That path is not chosen until conflict 3 is confirmed.
- `lib/auth/auth_repository.dart` sketches sign-up, sign-in, sign-out, and `authStateProvider`, and it does not import the client or the auth types yet.
- There is no router, theme, or `lib/features/` tree yet.

## Shared rules

- Routes: `/login`, `/signup`, `/family-setup`, `/home`, `/expenses/new`, `/expenses/:id/edit`, `/reports`, `/budgets`, `/account`. The voice UI is a modal sheet on Home.
- Repositories: `AuthRepository`, `FamilyRepository`, `ExpenseRepository`, summary repository, budget repository. The voice sheet calls those repositories only after confirmation.
- Payer is the signed-in user until conflict 1 is reopened.
- Category and budget write buttons must match the RLS you actually deployed. Until conflict 2 is confirmed, do not label Budgets as admin-only.
- One active family. Load the first membership. Do not build a family switcher.
- Amounts displayed with `intl` and `families.currency` (default `INR`). Monthly totals come from `monthly_summary`, not from summing the feed.
- Errors the UI must map: invalid form, auth failure, duplicate email, invalid invite code, PostgREST or RLS denial, RPC failure, realtime disconnect, offline, microphone or speech permission denied, interpreter `unknown`.
- Do not log access tokens, refresh tokens, or raw speech transcripts.

## Stage A. Prerequisites

**Purpose:** Know the machine can build Android and, separately, iOS, before changing Dart.

**Dependencies:** None.

**Tasks:**

1. Install the Flutter stable channel and run:

```bash
flutter doctor
```

Fix every issue `flutter doctor` reports for the platforms you will actually build.

2. **Android.** Install Android Studio and an SDK. Create an emulator, or use a physical phone with USB debugging. Confirm `flutter doctor` shows an Android toolchain.
3. **iOS.** This requires a Mac with Xcode. Confirm `flutter doctor` shows Xcode. A simulator can run UI that does not need a paid account. A device install and any App Store build need an Apple Developer account. If that account does not exist, iOS is not a release target yet. Record that against conflict 8. Do not describe the beta as an iOS app until a device build runs.
4. Confirm Git is available. Do not commit `.dev.env`, keystores, or `android/key.properties`.

**Expected result:** `flutter doctor` is clean for Android. It is clean for iOS only if Xcode is installed. The decision log says whether iOS is in the first beta.

**Definition of done:** A debug build can be launched on an Android emulator. An iOS simulator launch is done only when Xcode is available.

## Stage B. Project layout and app shell

**Purpose:** Match the feature layout from the reference without throwing away the existing project.

**Dependencies:** Stage A. Conflict 3 must be decided before real keys are read. Empty keys are enough to compile the shell only if Supabase init is skipped in widget tests.

**Tasks:**

1. Keep `lib/main.dart` as the entry point. Add the folders below. Move the auth sketch into the auth feature and fix its imports. Delete the placeholder home once `/login` exists.

```text
lib/
  main.dart
  app/router.dart
  app/theme.dart
  core/supabase_client.dart
  core/formatters.dart
  core/app_failure.dart
  features/auth/
  features/family/
  features/expenses/
  features/reports/
  features/budgets/
  features/voice/
```

2. Define one client accessor, as in the reference:

```dart
final supabase = Supabase.instance.client;
```

Import that accessor from repositories. Do not construct extra clients.

3. Wrap the app in `ProviderScope`. Replace `MaterialApp` with the `go_router` configuration. Redirect with `authStateProvider`:
   - no session: only `/login` and `/signup`
   - session and no family: `/family-setup`
   - session and a family: `/home` and the other signed-in routes
4. Add a theme in `app/theme.dart`. Keep it simple. Currency and dates use `intl`, not hard-coded `₹` or `MM/DD`.
5. Add `core/app_failure.dart` with a single mapper used by every repository: auth errors, PostgREST errors, RPC exceptions, socket or timeout failures, and permission failures. Screens render `AppFailure.message`. They do not parse exception strings ad hoc.
6. **Android.** Open `android/app/src/main/AndroidManifest.xml` and confirm `android.permission.INTERNET` is present. Debug builds sometimes work without a visible entry; release builds need it. Do not add `RECORD_AUDIO` in this stage.
7. **iOS.** Do not add microphone usage strings in this stage. Confirm the iOS deployment target that the existing Flutter project already uses. Do not raise it unless a chosen plugin’s documentation requires it later.
8. Run:

```bash
flutter analyze
```

**Expected result:** The app launches to `/login` when signed out. Analyze reports no errors. Microphone permissions are still absent.

**Definition of done:** Router redirects are unit-tested with a fake auth state, or exercised once on Android. iOS redirect is claimed only after an iOS simulator run.

## Stage C. Secrets and Supabase init

**Purpose:** Load the project URL and the anon key without committing them, using whichever mechanism conflict 3 confirms.

**Dependencies:** A Supabase project from the backend guide, at least as far as the API settings. Stage B.

**Tasks:**

1. Stop reading the empty fields in `lib/shared/supabase_constants.dart`. Remove that class once nothing references it, so a later edit cannot ship blank or hard-coded keys.
2. If the decision is `--dart-define`, initialize with the values from the environment. The reference snippet uses `anonKey`. This repo’s `main.dart` already calls `publishableKey`. Open the installed `supabase_flutter` signature and use the parameter that exists. Do not copy a parameter name that does not compile.

```bash
flutter run --dart-define=SUPABASE_URL=<SUPABASE_URL> --dart-define=SUPABASE_ANON_KEY=<SUPABASE_ANON_KEY>
```

`String.fromEnvironment` only sees keys passed at compile time. Missing keys should fail fast with a clear message in debug, not a later network error.

3. If the decision is `envied`, keep secrets in `.dev.env`, gitignore that file, and commit only the generated obfuscated output if the team accepts that artifact. Document the generate command already implied by `envied_generator` and `build_runner` in `pubspec.yaml`:

```bash
dart run build_runner build --delete-conflicting-outputs
```

Do not put the service-role key in `.dev.env` or in `dart-define`.

4. Call `Supabase.initialize` once, after `WidgetsFlutterBinding.ensureInitialized`, before `runApp`.
5. Pass the same define or env file into every later `flutter build` command. A release binary built without them is not a valid beta.
6. Search the repo for the URL and the anon key before each commit. They must not appear in Dart source except through the chosen mechanism.

**Expected result:** A debug launch on Android reaches the network with a real URL. The key is not in Git history.

**Definition of done:** A teammate can build using a local untracked secret file or CI variables. `git grep` does not find a live key.

## Stage D. Authentication screens

**Purpose:** Email sign-up and sign-in, a restored session, and sign-out.

**Dependencies:** Stage C. The `handle_new_user` trigger from the Supabase guide must already be deployed, or sign-up will not create `profiles`.

**Tasks:**

1. Finish `AuthRepository` with the reference calls:
   - `signUp(email, password, name)` passes `data: {'display_name': name}`
   - `signIn(email, password)` uses `signInWithPassword`
   - `signOut()` uses `signOut`
   - `authStateProvider` listens to `supabase.auth.onAuthStateChange`
2. Build `/login` and `/signup`. Validate empty email, empty password, and a short password before calling the network. Show the mapped auth error for a wrong password or a duplicate email. Do not clear the email on failure.
3. After sign-up, branch on the session:
   - session present: go to family resolution
   - session absent because confirmation is enabled: stay on a “check your email” view. Do not send the user to `/family-setup`. This depends on conflict 9.
4. On launch, wait until the initial session is known before redirecting, so a restored session does not flash `/login`.
5. Build `/account` with the current email, `profiles.display_name`, and a sign-out button. Editing `display_name` is optional and only updates `profiles` where `id` is the current user. Do not upload `avatar_url`.
6. Loading: disable the submit button and show a progress indicator while the auth call runs.

**Expected result:** A new user gets a profile row. Kill and relaunch the Android app and the session is still there. Sign-out returns to `/login`. A failed sign-in does not throw past the screen.

**Definition of done:** The Android flow above is done on a device or emulator. Repeat on an iOS simulator before claiming iOS auth. Widget tests cover empty email and empty password.

## Stage E. Family setup

**Purpose:** One household per screen, created or joined by code.

**Dependencies:** Stage D. RPCs `create_family` and `join_family` deployed.

**Tasks:**

1. Add `FamilyRepository`:
   - `create(name)` calls `rpc('create_family', params: {'family_name': name})`
   - `join(code)` trims the code and calls `rpc('join_family', params: {'code': code})`
   - `myFamily()` selects from `families` with `limit(1)` and returns null when empty. RLS already hides other families. Do not filter by user id in the client as the security check.
2. Build `/family-setup` with two actions: create with a name, or join with a code. Currency stays the database default `INR` unless the create screen later gains a picker. The reference function already defaults currency. Do not add a currency converter.
3. Map the RPC error for an unknown code to “Invalid invite code”. Map unique violations from a second join to “You are already in this family”. Map everything else through `AppFailure`.
4. On success, refresh family state and go to `/home`.
5. On Home or Account, show `invite_code` and a share action using the platform share sheet. The reference suggests a parent can send the code through a messaging app. The code is not a strong secret. Use the share text the product confirms after conflict 10.
6. If `myFamily()` is null after a successful RPC, show an error rather than an empty home. That indicates RLS or a failed membership insert.

**Expected result:** User A creates a family and can share the code. User B joins and both land on a feed for that family. A bad code leaves B with no membership.

**Definition of done:** The two-user check is done on two Android sessions, or one emulator and one device. iOS is included only if both clients run on iOS or one of each.

## Stage F. Expense list, create, edit, delete

**Purpose:** The manual money path, including the only Version 1 list filtering the sources require.

**Dependencies:** Stage E. Categories exist because `create_family` seeds them. Realtime publication for `expenses` is on.

**Tasks:**

1. Add a typed expense model once the first list renders. Fields: `id`, `familyId`, `userId`, `categoryId`, `amount`, `note`, `spentOn`, `createdAt`, `updatedAt`. Ignore `receiptPath` in the UI.
2. Format money from a fixed two-decimal value. Do not use the reference sketch’s `double` arithmetic to add up a month. Send the amount as a numeric JSON value Postgres stores in `numeric(12,2)`. Keep report totals on the server.
3. `ExpenseRepository.add` inserts `family_id`, `amount`, `category_id`, `note`, and `spent_on`. Format `spent_on` as `YYYY-MM-DD`. Omit `user_id` or set it to the session user. Never send another member’s id.
4. `update` and `delete` target a single `id`. The UI calls them only when `userId` equals the session user. The server rejects the rest.
5. `watch(familyId)` uses the reference stream: primary key `id`, `eq('family_id', familyId)`, order `spent_on` descending, limit 200. Expose it as a family `StreamProvider`. On failure, show the error and a retry that resubscribes. Pull to refresh does the same. Do not queue offline inserts.
6. Build `/home`:
   - grouped by `spent_on`
   - payer `display_name` from one profiles fetch for the family, looked up by `user_id`
   - category name, amount, note
   - empty state when there are no rows
   - a note when the 200-row cap is hit, so older days are not silently missing
   - swipe to delete, or an equivalent destructive action, only on the current user’s rows
   - a way to open edit only for those rows
   - a button to `/expenses/new`
   - a button that opens the voice sheet, added in Stage H. It can be hidden until that stage.
7. The Version 1 list does not have a general search box. Grouping by date is the list organization the sources specify. Month and category filtering for totals live on Reports, not as a second query language on Home.
8. Build `/expenses/new` and `/expenses/:id/edit`:
   - numeric keyboard
   - category chips loaded from `categories` for this family
   - date picker defaulting to today
   - optional note
   - block submit when the amount is empty, zero, or negative, or has more than two decimal places
   - block submit when the category is missing
   - loading state on submit
   - keep values when the request fails
9. A null `category_id` can appear if a category was deleted. Show “Uncategorized” rather than crashing.

**Expected result:** Two sessions show an insert, edit, and delete without a manual reload. User B cannot delete user A’s row. An expense dated today stays on today’s date even if it is logged near midnight.

**Definition of done:** Widget tests fail empty and negative amounts without a network call. The two-session realtime check has been run on Android. Repeat that check with an iOS client before claiming iOS realtime. iOS and Android date pickers may look different; both must submit a `YYYY-MM-DD` date.

## Stage G. Reports and budgets

**Purpose:** Show the SQL summary and the standing category limits.

**Dependencies:** Stage F. `monthly_summary` deployed. Conflict 2 recorded. If the deployed policy is “any member”, the budget form is available to every member. If a confirmed migration makes writes admin-only, hide the form for `role != admin` and still expect RLS to reject a direct call.

**Tasks:**

1. Add a summary repository method that calls `rpc('monthly_summary', params: {'fid': familyId, 'month_start': start})` where `start` is the first day of the selected month as `YYYY-MM-DD`.
2. Build `/reports`:
   - previous and next month controls
   - pie chart by `category_name` using `fl_chart`
   - bar chart by `user_id`, labeled with `display_name`
   - empty month still renders the chrome and an empty message, not an exception
   - totals formatted with the family currency
3. Load `budgets` for the family. For each category total, if a budget row exists, show a progress bar: amber at 80 percent, red at or above 100 percent. If no budget row exists, show the total and no bar. Do not treat a missing budget as zero.
4. Build `/budgets` as an upsert per category:

```dart
await supabase.from('budgets').upsert(
  {
    'family_id': familyId,
    'category_id': categoryId,
    'amount': amount,
  },
  onConflict: 'family_id,category_id',
);
```

Validate budget amount the same way as an expense amount. This snippet matches the reference. The amount must still be a two-decimal numeric value, not a float total.

5. Uncategorized spend from a null `category_id` appears in the summary with a null category. Show it as “Uncategorized” and do not offer a budget upsert for a null id.

**Expected result:** The charts match a SQL check for one known month. A month with no expenses renders. Saving a budget updates the progress bar after the next summary load.

**Definition of done:** One Android device shows Reports. The same screen has been opened on iOS before iOS is marked done. A non-admin write test matches the deployed policy, not the intended policy.

## Stage H. Voice sheet

**Purpose:** Add the Version 1 assistant without choosing a vendor inside this guide.

**Dependencies:** Stages B and G. The spike below. Microphone permissions are added in this stage only.

**Tasks:**

1. Run the spike before writing production voice code.
   - On at least one Android device, capture 15 phrases through a platform recognizer: “spent 250 on groceries”, amounts spoken as words, a category that is not in the family, and a noisy room.
   - If iOS is in the beta, repeat the same list on an iOS device. Simulator speech behavior is not enough to claim iOS voice works.
   - Compare two interpreters that both return the JSON shapes in the system design guide: a small on-device parser, and one Edge Function that receives the transcript plus category names. The model provider is chosen only by the spike results. Store any provider key in Edge Function secrets, never in the app.
   - Record accuracy, wrong amounts, latency, cost, and whether audio left the phone. Platform recognizers may send audio to the OS vendor. Write down what happened on Android and, separately, on iOS.
   - If the model path is not clearly better, ship the on-device parser. The sheet stays the same.
2. Add a speech plugin only after step 1 names it. Use `flutter pub add <plugin>` so the lockfile records the resolved version. Do not type a version by hand in this guide. If the spike rejects speech plugins, do not add one.
3. **Android permissions.** Add `android.permission.RECORD_AUDIO` to `AndroidManifest.xml`. Request it at runtime when the user opens the microphone, not at app start. If the user denies it, show a short explanation and a control that opens app settings. Leave the manual add form available.
4. **iOS permissions.** Add both usage strings to `ios/Runner/Info.plist`. The system shows the string you write. Use plain language, for example a placeholder the team edits:
   - `NSMicrophoneUsageDescription`: why the app records speech to add an expense or ask for a total
   - `NSSpeechRecognitionUsageDescription`: why speech is converted to text
   Missing either string makes iOS voice fail even when Android works. Do not claim iOS voice without a device run that shows the system prompt.
5. Build the Home microphone button. It opens a modal sheet and does not navigate away.
6. Sheet states, in order: idle, requesting permission, listening, showing transcript, interpreting, confirming, saving, failed. The transcript is an editable text field so a user can fix a word without speaking again.
7. Accessibility, required for this flow:
   - The microphone control has a text label, not only an icon.
   - The transcript and the confirmation are visible text. Do not rely on audio output. Text-to-speech is not in Version 1 unless the system design’s open question is answered.
   - Confirm and Cancel are buttons with text. Cancel is the default safe action.
   - Errors are text, not color alone.
   - Speech is an extra path. Add, Reports, and Budgets work with the screen reader and with VoiceOver or TalkBack without opening the sheet. Verify TalkBack on Android. Verify VoiceOver on iOS before claiming iOS accessibility.
8. On Confirm for `add_expense`, resolve the category to a real id. If the name does not match, show the chips and do not insert. Then call `ExpenseRepository.add`. On Confirm for a query, call `monthly_summary` and show one sentence and the figures. `unknown`, empty audio, timeout, and low confidence show “I didn’t catch that” and do not write.
9. Log a failure code only. Do not log the transcript.
10. If a remote interpreter is used, call it with the user session. If the function URL or the call fails, stay on the transcript and offer the manual form.

**Expected result:** A spoken amount and category can become a confirmed expense that the other phone sees. A spoken month total matches Reports. Denying the permission or dismissing the sheet inserts nothing.

**Definition of done:** The Android phrase list, permission denial, and confirm path are done on a device. The iOS phrase list and both system prompts are done on a device before iOS voice is marked done. A widget test shows the sheet does not call insert before Confirm.

## Stage I. Platform differences to retest

**Purpose:** Avoid marking a shared Dart feature as done on a platform that was not built.

**Dependencies:** The stage that introduced the feature.

**Tasks:**

1. Treat these as Android-specific checks: `INTERNET`, `RECORD_AUDIO`, runtime permission result, TalkBack on the sheet, release `appbundle` signing, and Play Console upload.
2. Treat these as iOS-specific checks: Xcode signing, both `Info.plist` usage strings, the system speech prompt on a device, VoiceOver on the sheet, and `flutter build ipa` with an Apple Developer account.
3. Treat these as shared Dart behavior that still needs one run per platform you ship: router restore, date-only `spent_on`, realtime update, RLS error message, and currency formatting.
4. Do not add a receipt camera permission on either platform in Version 1.

**Expected result:** A checklist row exists per platform actually shipped. The other platform is listed as not in this beta rather than assumed.

**Definition of done:** The decision log matches the platforms that have a passing device note.

## Stage J. Tests

**Purpose:** Cover the failures the plan calls out.

**Dependencies:** Stages D through H as far as they exist. Widget tests should not need a live project.

**Tasks:**

1. Unit-test `core/formatters.dart` for two-decimal currency display and `YYYY-MM-DD` conversion.
2. Unit-test mapping of the three interpreter payloads, including an unknown category that must not produce an insert body.
3. Widget-test the add form for empty, zero, and negative amounts.
4. Widget-test that the voice sheet’s confirm button is the first call into a fake `ExpenseRepository`.
5. Widget-test the router with a signed-out user, a signed-in user without a family, and a signed-in user with a family.
6. Integration or manual device tests, written down as a script the team repeats:
   - two users, two families, no cross-family rows on Home
   - realtime insert, edit, and delete
   - invalid invite code
   - voice permission denied
   - confirmed voice add
   - spoken or typed query matches Reports
7. Run `flutter analyze` and `flutter test` before a beta build.

**Expected result:** `flutter test` passes locally. The manual script has one recorded Android pass. An iOS pass exists if iOS is in the beta.

**Definition of done:** A failing confirmation test or a failing amount test blocks the release build.

## Stage K. Release builds

**Purpose:** Produce an internal family beta, not the post-launch feature set.

**Dependencies:** Stages C through J. Email confirmation and SMTP follow conflict 9 and the Supabase guide. Signing keys exist outside Git.

**Tasks:**

1. Set the app label and launcher icon with the existing Flutter tooling the team prefers. The reference names `flutter_launcher_icons` as a package the team may add. If you add it, let `flutter pub add` resolve the version. Do not copy a version into this guide.
2. Set the application id. The reference example is `com.yourname.familyexpenses`. Replace that placeholder. Use the same id the stores will keep.
3. **Android release.** Create a keystore outside the repo. Configure release signing. Build with the same secret mechanism as debug:

```bash
flutter build appbundle --dart-define=SUPABASE_URL=<SUPABASE_URL> --dart-define=SUPABASE_ANON_KEY=<SUPABASE_ANON_KEY>
```

Omit `--dart-define` only when the confirmed mechanism is `envied` and the generated file is already produced. Upload the app bundle to Play Console for an internal track. Install that track on a physical Android phone and run the Stage J script.

4. **iOS release.** Skip this task if conflict 8 says the beta is Android-only. Otherwise, from a Mac with signing certificates:

```bash
flutter build ipa --dart-define=SUPABASE_URL=<SUPABASE_URL> --dart-define=SUPABASE_ANON_KEY=<SUPABASE_ANON_KEY>
```

Use the same rule as Android if secrets come from `envied`. Install on a device and run the Stage J script, including the two speech prompts.

5. Turn on email confirmation before anyone outside the team receives a build, unless the decision log explicitly keeps it off for this beta.
6. Ship the on-device parser if the model spike is unfinished. Do not delay the expense beta for a vendor.
7. Put the privacy sentences from the system design guide on `/account` or the first-run family screen: members see one another’s expenses; the microphone purpose; the interpreter’s off-device behavior if any.

**Expected result:** Two family members install the Android beta, join one household, add an expense from the form and from a confirmed voice command, and see the same Reports month. iOS meets that bar only when task 4 was run.

**Definition of done:** The installed build’s application id, Supabase project, and voice interpreter match the decision log. No service-role key is in the binary’s Dart sources.

## Completion checklist

- [ ] Feature folders, routes, and repositories use the names in this guide.
- [ ] Secrets use the confirmed mechanism and are not committed.
- [ ] Auth restore, family create or join, expense CRUD, realtime, reports, and budgets work on every platform marked in scope.
- [ ] Home groups by date and does not invent an extra filter product.
- [ ] Voice confirms before insert and writes through `ExpenseRepository`.
- [ ] Android microphone permission is runtime. iOS has both usage strings if iOS voice ships.
- [ ] TalkBack was checked on Android. VoiceOver was checked on iOS if iOS ships.
- [ ] `flutter test` passes. The two-device script has a recorded pass.
- [ ] `image_picker` is still unused.
- [ ] No speech or model vendor was added without a spike note.

## Unresolved questions

- Which secret mechanism is confirmed, `dart-define` or `envied`?
- Is the first beta Android-only?
- Which speech plugin, if any, did the spike select, and does audio leave Android, iOS, or both?
- Which interpreter ships, and is a paid model allowed?
- Is text-to-speech required, or is on-screen text enough?
- Are budget controls admin-only once RLS is confirmed?
- What is the final application id and display name?
- Is email confirmation on for the first testers?

## Related guides

- [System design guide](01-system-design-guide.md)
- [Supabase backend guide](03-supabase-backend-guide.md)
