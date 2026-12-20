# Version 1 System Design Guide

This guide explains how the Family Expense Tracker Version 1 fits together. It is the architecture companion to the Flutter and Supabase guides. It does not replace them and it does not implement the app.

## Sources

Both source documents were readable. Neither lives inside the `family_expense` repository.

| Source | Role | Location |
| --- | --- | --- |
| Generated project plan | Implementation roadmap | Cursor plan `flutter_expense_v1_4d757cbd.plan.md` |
| Claude reference | Supporting product, schema, and build context | `Family Expense Tracker System Design and Build Guide.md` on the Desktop project folder |

Where they agree, this guide follows them. Where they disagree or leave a choice open, the conflict is written down. This guide does not close those choices.

## Shared assumptions

These apply to all three guides:

- The client is a Flutter app. Supabase is the backend. There is no separate application server.
- The family is the tenant. Rows that belong to a household carry `family_id`. Row Level Security is the access boundary.
- Version 1 shows one active family. The database allows more than one membership. The UI does not switch families.
- Money is `numeric(12,2)` in Postgres. `spent_on` is a `date`, not a timestamp, so a late-night entry stays on the chosen calendar day.
- Monthly totals are calculated in SQL (`monthly_summary`), not by summing the phone’s feed.
- The feed is live through Supabase Realtime on `expenses`. The reference stream is capped at 200 rows. Reports do not use that cap.
- A budget is one standing amount per family and category. It is compared with the selected month’s spend. There is no per-month budget history.
- Default currency in `create_family` is `INR`. That is a default, not a decision to support Hindi, or any other language, in the voice beta.
- Voice can add an expense or ask for a summary only after the user sees the parsed result and confirms a write. Voice never writes on its own.
- The signed-in user’s JWT is the only credential used for reads and writes. The service-role key never ships in the app.
- Receipts, push notifications, offline sync, income, recurring expenses, CSV export, settle-up, and logging a payment for someone else are out of Version 1. Columns `receipt_path` and `role` may exist so later work does not require a new tenant model.
- The current repo already depends on `supabase_flutter`, `flutter_riverpod`, `go_router`, `fl_chart`, `intl`, `image_picker`, and `envied`. `lib/main.dart` is a placeholder. `lib/auth/auth_repository.dart` is unfinished. There is no `supabase/migrations` directory yet. `image_picker` must not be used for a Version 1 feature.

## Conflicts that need confirmation

Do not treat the recommendation as a decision until someone confirms it.

1. **Who paid.** The reference product scope says an expense records who paid. The insert policy only allows `user_id = auth.uid()`. The plan makes Version 1 follow that policy: the payer is always the signed-in member. Confirm before changing either the copy or the policy. Recording another member as payer is post-launch work and needs a new policy.
2. **Who may edit categories and budgets.** The reference SQL lets every family member insert, update, and delete categories and budgets. A later step in the same file says an admin sets the limit. The plan recommends admin-only writes because `family_members.role` already exists, and lists the choice as open. Ship the reference policies until the choice is confirmed. A client-only admin check is not sufficient, because the anon key plus a modified client would still pass the current policies.
3. **How the app loads the Supabase URL and anon key.** The reference uses `--dart-define`. The repo started `envied` with `.dev.env`, while `lib/shared/supabase_constants.dart` is empty and `main.dart` reads those empty constants. Pick one mechanism before implementation. Never commit secrets. Never put the service-role key in the app.
4. **Supabase.initialize parameter name.** The reference snippet passes `anonKey`. The existing `main.dart` passes `publishableKey`. Use the parameter the installed `supabase_flutter` accepts. Confirm against that package before copying the reference snippet.
5. **Money on the client.** The reference repository sketch types amount as `double`. The plan says not to use binary floats for totals. Reports must come from SQL. Client display formatting must not be the source of monthly totals.
6. **Voice and speech vendors.** The reference has no voice assistant. The plan adds a narrow one and names no speech, language-model, or text-to-speech provider. Do not pick one in code until the spike in the Flutter guide finishes.
7. **Spoken replies.** The plan allows an error or a summary to be spoken or shown. On-screen text is required either way. A text-to-speech provider is not specified. Do not add one unless the spike explicitly accepts the cost and the privacy impact.
8. **Beta platforms.** The reference describes Android and iOS. The plan says Android first if iOS signing is not ready, and asks whether the beta is Android-only. The Flutter guide includes both platform setups. Do not claim iOS is done until an iOS build is signed and tested on a device.
9. **Email confirmation.** The reference says confirmation may be off for fast testing and must be on before release. The plan asks whether the first family testers need it. Leave it off only on a non-production project.
10. **Invite code strength.** The reference generates an 8-character code from `md5`. The plan says that is acceptable for a household beta and asks whether codes should be longer before anyone outside the household installs the app. Do not describe the code as a strong secret.
11. **Execute grants.** `create_family` and `join_family` are `security definer`. The reference SQL does not revoke `anon` or `public`. The plan says to revoke those and grant `authenticated` only, and to keep `auth.uid()` checks inside both functions. Confirm the grant change before applying it. `monthly_summary` stays `security invoker` so RLS still applies.

## 1. Version 1 scope

**Purpose:** Freeze what “done” means so Flutter and Supabase work do not absorb Version 2.

**Dependencies:** None. This step is the product boundary for the other two guides.

**Tasks:**

1. Treat the following as required Version 1 behavior.
   - Email sign-up, sign-in, session restore, and sign-out.
   - Create a family or join one with an invite code.
   - Add, edit, and delete an expense with amount, category, date, and optional note. The payer is the signed-in member, subject to conflict 1.
   - A shared feed that updates live on another signed-in member’s phone.
   - A monthly summary by category and by member, with charts.
   - One standing monthly limit per category, drawn against that month’s category total. Progress is amber at 80 percent and red at or above 100 percent. A category with no budget shows no progress bar.
   - Voice commands limited to: add an expense; ask this month’s total; ask this month’s total for a category; ask this month’s total for a member. Amount is required to add. Category, note, and date are optional. The date defaults to today.
2. Treat the following as out of scope. Do not build them while implementing Version 1.
   - Receipt photo upload and the Storage bucket, even though `image_picker` is already a dependency and `expenses.receipt_path` exists.
   - Income, recurring expenses, CSV export, offline queues, push alerts, FCM, and `device_tokens`.
   - Roles beyond storing `admin` or `member`, including approval for large expenses. Admin-only budget edits stay blocked on conflict 2.
   - Logging an expense for another member, multi-family switching, settle-up, multi-currency conversion, and kid accounts.
   - Voice delete, voice edit, voice budget changes, financial advice, and always-on listening.
3. Use these screen names everywhere.
   - Login (`/login`)
   - Sign-up (`/signup`)
   - Family setup (`/family-setup`)
   - Home feed (`/home`)
   - Add expense (`/expenses/new`)
   - Edit expense (`/expenses/:id/edit`)
   - Reports (`/reports`)
   - Budgets (`/budgets`)
   - Account (`/account`)
   - Voice sheet: a modal on Home, not its own route
4. Use these user-visible states on every network screen: loading, empty, offline or request failed, and permission denied where a platform permission exists.

**Expected result:** A reviewer can point at a feature and say whether it is Version 1, blocked on a confirmation, or post-launch.

## 2. Architecture

**Purpose:** Show the runtime pieces and the rule that voice does not own persistence.

**Dependencies:** Step 1.

**Tasks:**

1. Keep this shape. Names match the other guides.

```mermaid
flowchart TD
  screens[FlutterScreens]
  voiceSheet[VoiceSheet]
  riverpod[Riverpod]
  repos[Repositories]
  screens --> riverpod
  voiceSheet --> riverpod
  riverpod --> repos
  repos --> supabaseAuth[SupabaseAuth]
  repos --> postgres[Postgres_RLS_RPC]
  repos --> realtime[Realtime_expenses]
  voiceSheet --> platformStt[PlatformSpeechToText]
  voiceSheet --> interpreter[CommandInterpreter]
  interpreter --> onDevice[OnDeviceParser]
  interpreter --> edgeFn[EdgeFunction_optional]
```

2. Hold these boundaries.
   - Screens collect input and render state. They do not embed SQL or policy checks as the real security boundary.
   - Riverpod holds auth session, the active family, expense stream, report data, and the voice sheet state.
   - Repositories are the only callers of `supabase.auth`, `from(...)`, `rpc(...)`, and `stream(...)`.
   - Postgres RLS and `security definer` functions are the security boundary.
   - The command interpreter returns data. It does not insert expenses. After confirmation, `ExpenseRepository` or the summary call runs with the user JWT.
   - An Edge Function exists only if the voice spike chooses a remote interpreter. It must not use the service role to write expenses.
3. Preserve the reference stack decisions: Riverpod, `go_router`, `fl_chart`, and `intl`.

**Expected result:** Someone can trace a tap or an utterance to exactly one repository method and one Supabase call.

## 3. Main user flows

**Purpose:** Define the paths the app must support before screen and SQL work diverge.

**Dependencies:** Steps 1 and 2. Router rules depend on the auth and family model in the Supabase guide.

**Tasks:**

1. **Sign-up.** Collect email, password, and display name. Call sign-up with `data: { display_name: name }`. The `handle_new_user` trigger inserts `profiles`. Route to Family setup when the session exists and the user has no membership. If confirmation is on, the session may not exist yet; show a “check your email” state instead of Family setup. That branch depends on conflict 9.
2. **Sign-in.** Email and password. On success, load the first family membership. No membership goes to `/family-setup`. A membership goes to `/home`. Restart restores the Supabase session and repeats this redirect. Sign-out from `/account` clears the session and lands on `/login`.
3. **Create or join.** Create calls `create_family`. Join calls `join_family`. Success goes to `/home` and shows the invite code with a share action. An invalid code, a network failure, or an already-joined member shows an error and creates no duplicate membership. `join_family` uses `on conflict do nothing`.
4. **Manual expense entry.** From Home, open Add expense. Submit a valid amount, category, date, and optional note. Insert into `expenses` for the active `family_id`. The payer is the signed-in user. Home updates from the realtime stream. Edit and delete are offered only for rows whose `user_id` is the current user. The server still enforces that rule.
5. **Expense review.** Home lists the family’s expenses grouped by `spent_on`, newest date first, with the payer’s `display_name`. This is the Version 1 “filter”: grouping by date, not a general search screen. The reference cap is 200 rows. Say so in the UI if the cap is reached. Pull to refresh resubscribes. Version 1 does not queue writes while offline.
6. **Summaries and budgets.** Reports calls `monthly_summary` for the first day of the selected month. Group rows into a category pie chart and a member bar chart. Budgets loads `budgets` for the family and draws progress for categories that have a limit. Changing a limit is an upsert on `(family_id, category_id)`. Who is allowed to do that is conflict 2.
7. **Voice-assisted entry.** The microphone on Home opens the voice sheet. The user speaks, sees the transcript, may edit it, and runs interpretation. `add_expense` shows a draft and does nothing until Confirm. Confirm calls the same add path as the form. `query_summary` reads `monthly_summary` and shows one sentence plus the figures already used by Reports. `unknown`, permission denial, empty audio, or low confidence writes nothing and leaves the manual form available. Cancel writes nothing.

**Expected result:** Each flow has a success path, a visible failure path, and no write that bypasses the repository.

## 4. Component responsibilities

**Purpose:** Keep names stable across the Flutter and Supabase guides.

**Dependencies:** Step 2.

**Tasks:**

1. Use these client modules and no extra backend service.

| Module | Responsibility | Must not |
| --- | --- | --- |
| `AuthRepository` | Sign-up, sign-in, sign-out, auth state stream | Read another family’s rows |
| `FamilyRepository` | `create_family`, `join_family`, load the first family and its invite code | Insert into `families` from the client |
| `ExpenseRepository` | Insert, update, delete, realtime watch | Insert with a `user_id` other than the session user |
| Summary repository | Call `monthly_summary`, group for charts | Recompute totals from the 200-row feed |
| Budget repository | List and upsert `budgets` | Treat a missing budget as zero |
| Voice sheet | Permissions, capture, transcript, confirmation | Call `from('expenses').insert` itself |
| Command interpreter | Return `add_expense`, `query_summary`, or `unknown` | See the ledger, invite code, or tokens |

2. Use these database objects.

| Object | Responsibility |
| --- | --- |
| `profiles` | One row per auth user, filled by `handle_new_user` |
| `families` | Household name, invite code, currency, creator |
| `family_members` | Membership and `role` |
| `categories` | Per-family category name, icon, and color |
| `expenses` | One spend event |
| `budgets` | Standing limit per family and category |
| `is_family_member(fid)` | `security definer` membership check used by RLS |
| `create_family` / `join_family` | Privileged writes |
| `monthly_summary` | Invoker aggregation, still under RLS |
| `touch_updated_at` | Sets `expenses.updated_at` before update |

3. Defer Storage, Edge Functions for push, and `device_tokens`. An Edge Function is in play only for the optional voice interpreter.

**Expected result:** A new table or screen can be checked against this list before it is added.

## 5. Data flow

**Purpose:** Specify manual and voice writes, including confirmation and errors.

**Dependencies:** Steps 3 and 4. Interpreter choice can stay open. The flow around it cannot.

**Tasks:**

1. Manual create.
   - Validate on the device: amount present, greater than zero, at most two decimal places; category chosen; date chosen; note optional.
   - Insert `family_id`, `category_id`, `amount`, `note`, and `spent_on` (`YYYY-MM-DD`). Omit `user_id` to use the column default `auth.uid()`, or send the session user id. Either way RLS rejects a different user id.
   - On success, close the form. The Home stream emits the new row.
   - On failure, keep the form values. Map auth, PostgREST, RPC, and network errors to a short message. Do not log the note if you can avoid it; never log tokens.

```mermaid
sequenceDiagram
  participant User
  participant AddExpense
  participant ExpenseRepository
  participant Postgres
  User->>AddExpense: Submit form
  AddExpense->>AddExpense: Validate amount category date
  alt Invalid
    AddExpense-->>User: Field errors no request
  else Valid
    AddExpense->>ExpenseRepository: add
    ExpenseRepository->>Postgres: insert as session user
    alt RLS or network error
      Postgres-->>User: Mapped error draft kept
    else Success
      Postgres-->>AddExpense: Row accepted
      Postgres-->>AddExpense: Realtime update on Home
    end
  end
```

2. Voice create.

```mermaid
sequenceDiagram
  participant User
  participant VoiceSheet
  participant Speech as PlatformSpeech
  participant Interpreter
  participant ExpenseRepository
  participant Postgres
  User->>VoiceSheet: Open microphone
  alt Permission denied
    VoiceSheet-->>User: Explanation and manual form
  else Listening
    VoiceSheet->>Speech: Capture
    Speech-->>VoiceSheet: Transcript or failure
    VoiceSheet->>Interpreter: Transcript and category names
    Interpreter-->>VoiceSheet: add_expense query_summary or unknown
    alt unknown or no amount
      VoiceSheet-->>User: Did not catch that no write
    else add_expense
      VoiceSheet-->>User: Draft with category chips
      alt User cancels or edits to invalid
        VoiceSheet-->>User: No insert
      else User confirms
        VoiceSheet->>ExpenseRepository: Same add as the form
        ExpenseRepository->>Postgres: insert under user JWT
      end
    else query_summary
      VoiceSheet->>Postgres: monthly_summary
      Postgres-->>User: One sentence and figures
    end
  end
```

3. Interpreter payload. Both the on-device parser and a remote interpreter must return this shape, and nothing else.

```json
{
  "intent": "add_expense",
  "amount": "250.00",
  "category_name": "Groceries",
  "note": null,
  "spent_on": null
}
```

```json
{
  "intent": "query_summary",
  "month_start": null,
  "category_name": "Groceries",
  "member_name": null
}
```

```json
{ "intent": "unknown" }
```

`amount` is a decimal string when present. `spent_on` and `month_start` are `YYYY-MM-DD` or null. Null `spent_on` means today. Null `month_start` means the current month. The app resolves `category_name` and `member_name` against rows the user can already read. An unknown category does not create a category. The user picks a chip. An unknown member does not widen the query.

4. What may be sent to a remote interpreter, if one is chosen: the transcript, the family’s category names, and display names when the command is a member query. What must not be sent: the expense ledger, invite code, access token, refresh token, or service-role key.
5. Query results that do not match Reports for the same month are a defect. The voice sheet and Reports both use `monthly_summary`.

**Expected result:** Cancelling the sheet, a garbled utterance, or a failed insert leaves the database unchanged. A confirmed utterance creates the same kind of row as the form.

## 6. Data model

**Purpose:** Fix table and column names so the other guides do not drift.

**Dependencies:** The reference schema. Grant and admin-policy edits are not part of this model until confirmed.

**Tasks:**

1. Use the following relationships.
   - `profiles.id` references `auth.users.id` and deletes with the user.
   - A user has many `family_members` rows. Version 1 reads the first family only.
   - A family has many members, categories, expenses, and budgets.
   - An expense belongs to one family, one payer (`user_id`), and one category. Deleting a category sets `expenses.category_id` to null. Deleting a family cascades members, categories, expenses, and budgets.
   - `budgets` is unique on `(family_id, category_id)`.
   - `categories` is unique on `(family_id, name)`.
2. Use these columns exactly. Types and checks are specified in the Supabase guide.
   - `profiles`: `id`, `display_name`, `avatar_url`, `created_at`
   - `families`: `id`, `name`, `invite_code`, `currency`, `created_by`, `created_at`
   - `family_members`: `family_id`, `user_id`, `role`, `joined_at`
   - `categories`: `id`, `family_id`, `name`, `icon`, `color`
   - `expenses`: `id`, `family_id`, `user_id`, `category_id`, `amount`, `note`, `spent_on`, `receipt_path`, `created_at`, `updated_at`
   - `budgets`: `id`, `family_id`, `category_id`, `amount`
3. Seed these categories inside `create_family`, with the reference icons and colors: Groceries, Rent, Utilities, Transport, Health, Education, Entertainment, Other.
4. Index `expenses (family_id, spent_on desc)`.
5. Do not add a storage bucket, receipt policies, or `device_tokens` in the Version 1 migration.

**Expected result:** Flutter models and SQL migrations use the same names as this list.

## 7. Authentication, authorization, privacy, and security

**Purpose:** State the rules that both implementation guides must enforce.

**Dependencies:** Conflicts 1, 2, 3, 9, 10, and 11.

**Tasks:**

1. Authentication is email and password through Supabase Auth. The session is stored by the Supabase Flutter SDK and restored on launch. The router redirects from `onAuthStateChange`: signed out to `/login`; signed in without a family to `/family-setup`; otherwise `/home`.
2. Authorization rules for Version 1, matching the reference policies unless a confirmed migration replaces them:
   - A user reads their own profile and profiles of people who share a family.
   - A user updates only their own profile. Avatar upload is not a Version 1 feature.
   - A user reads only families and memberships they belong to.
   - A member reads categories, budgets, and expenses for those families.
   - A member inserts an expense only as themselves.
   - A member updates or deletes only their own expenses.
   - Category and budget writes follow the reference “any member” policies until conflict 2 is confirmed.
   - Creating a family and joining by code happen only inside the definer functions. The caller must be `auth.uid()`.
3. Privacy rules:
   - Household members can see one another’s expenses, names, and the invite code of a family they belong to. Say that in the app before the first shared use.
   - The invite code is a convenience secret, not a password. See conflict 10.
   - Microphone copy must explain why speech is captured.
   - If the interpreter sends text or audio off the device, name that provider in the privacy note. The provider is unknown until the spike.
   - Do not record raw transcripts in analytics or client logs.
   - The reference suggests Mumbai or Singapore for users in India. DPDP duties, subprocessors, and log retention are an investigation before a public store listing, not a solved design.
4. Security rules:
   - Enable RLS on every new `public` table in the same migration that creates it.
   - The anon key may live in the client. The service-role key may not.
   - `monthly_summary` stays invoker so passing another family’s id does not reveal totals.
   - `is_family_member` stays `security definer` so membership policies do not recurse.
   - Dashboard SQL runs as a privileged role and does not prove RLS. Prove RLS with two real user sessions.
   - Free Supabase projects pause after inactivity. The reference says to move to Pro and enable daily backups before real use. Do that before a family depends on the project.

**Expected result:** A reviewer can answer “who can read this row?” from RLS, not from widget visibility.

## 8. Voice-assistant architecture

**Purpose:** Define Version 1 voice without choosing a vendor.

**Dependencies:** The spike in the Flutter guide. Schema and expense writes do not depend on the vendor. The privacy note does.

**Tasks:**

1. Capture speech with the platform recognizer. Android needs `RECORD_AUDIO` and a runtime prompt. iOS needs microphone and speech-recognition usage strings. Add those only when voice work starts.
2. Compare two interpreters behind the payload in Step 5. Do not implement both in production.
   - On-device parser for the supported phrases.
   - One Edge Function that calls a candidate language model. The provider key stays in function secrets. The function is called with the user JWT and returns the payload. It does not insert.
3. Score the spike on intent accuracy, wrong-amount rate, latency, and whether audio leaves the phone. Platform recognizers may still send audio to the OS vendor. Record that per platform. Do not claim “on device” without that evidence.
4. Keep the production behavior identical after the spike: transcript visible, user can edit, confirm before insert, unknown writes nothing, queries use `monthly_summary`.
5. If the model spike is unfinished at release, ship the on-device parser and the same sheet. Do not block expense tracking on a model vendor.
6. Leave text-to-speech unspecified. Show the sentence on screen. Add speech output only after a provider, a cost, and a privacy note exist.
7. Languages to try in the spike are an open choice. `INR` does not select Hindi or English.

**Expected result:** Replacing the interpreter does not change `ExpenseRepository` or the table layout.

## 9. External services still open

**Purpose:** List what must be decided, and what is blocked on that decision.

**Dependencies:** None beyond the spike.

**Tasks:**

1. Decide the speech-capture plugin only after a device proves the platform recognizer works for the phrase list. Blocked on that decision: the Dart dependency, Android and iOS permission strings, and store disclosure text.
2. Decide whether interpretation is on-device or an Edge Function plus a named model API. Blocked on that decision: function secrets, per-utterance cost, what leaves the device, and the privacy note. Not blocked: the voice sheet, confirmation, or expense insert.
3. Decide whether any text-to-speech provider is in Version 1. Until then, replies are on screen. Nothing in Supabase depends on this.
4. Decide the Supabase secret mechanism (conflict 3). Blocked: `main.dart` configuration and release scripts. Not blocked: SQL migrations.
5. Decide the Supabase region before creating the production project. The reference suggestion is Mumbai or Singapore for users in India. Local and staging projects should use the same migration files even if their region differs.
6. Decide email confirmation and SMTP before users outside the team sign up. The default Supabase mailer is rate-limited.
7. Cost items to write down before the beta, without inventing prices: Supabase plan and pause behavior, Edge Function invocations if used, model price per request if used, Apple Developer account if iOS ships, and Play Console. Platform speech is usually covered by the OS; verify that during the spike instead of assuming it.

**Expected result:** A short decision log with an owner for each item above. Implementation that does not depend on the item can continue.

## 10. Decisions, trade-offs, and risks

**Purpose:** Record why the design looks like this, and what can go wrong.

**Dependencies:** The source files.

**Tasks:**

1. Keep these decisions. They are not open.
   - Family tenant plus RLS, with no custom server.
   - Privileged create and join in `security definer` functions.
   - Aggregates in SQL.
   - Date-only spend dates.
   - One active family on screen.
   - Voice confirms before it writes, through the same repositories.
   - Version 1 has no offline queue and no receipt upload.
2. Accept these trade-offs.
   - Live feed versus a complete history on Home: the stream is capped. Reports use SQL.
   - Simple invite codes versus guessability.
   - Any-member budget edits until conflict 2 is closed, versus pretending the UI is an admin gate.
   - Platform speech versus a model: the first needs a spike for accuracy; the second needs cost and privacy work.
   - Shipping Android before iOS if signing is late, versus claiming both stores on day one.
3. Watch these risks.
   - A new table without RLS is readable by anyone with the anon key.
   - A `security definer` function granted to `anon` can run with the owner’s rights. Conflict 11 exists because the reference SQL does not set grants.
   - Recursive policies on `family_members` if someone stops using `is_family_member`.
   - Realtime silence if `expenses` is not in the `supabase_realtime` publication.
   - Float totals that disagree with `numeric` sums.
   - Copying the service-role key into the client or into a voice function that writes rows.
   - Logging transcripts of household spending.
   - Free-project pause deleting the team’s momentum, not the data, but stopping the beta.
   - `myFamily()` returning an arbitrary membership if a user joins a second family later.

**Expected result:** The beta review looks at this list before calling the design done.

## 11. Implement and validate the design

**Purpose:** Order the work so later guides have something stable to build on. Detailed commands live in those guides.

**Dependencies:** Conflicts that block a step are named on that step. Do not skip a blocking confirmation.

**Tasks:**

1. Write the decision log for conflicts 2, 3, 7, 8, 9, 10, and 11. Conflict 1 stays on the plan’s rule unless product reopens it.
2. Run the voice spike far enough to know whether audio leaves the device and which interpreter will be used. Schema work does not wait for this. The privacy note and the Edge Function do.
3. Add the Version 1 migration and RLS tests from the Supabase guide. Validate with two users and two families before building charts.
4. Wire the Flutter shell: secrets mechanism from the decision log, router, and empty screens for the routes in Step 1.
5. Implement auth and family setup. Validate session restore and a bad invite code.
6. Implement expense create, edit, delete, and the live feed on two devices. Validate that one user cannot delete the other’s row.
7. Implement Reports and Budgets against `monthly_summary`. Validate one fixture month by hand against SQL.
8. Implement the voice sheet against the chosen interpreter. Validate confirm, cancel, unknown, and permission denied.
9. Run the testing and release checks in the Flutter and Supabase guides. A family beta is the design’s exit. A public launch still needs the privacy investigation in Step 7.

**Expected result:** Two people can join one household, add an expense by form and by confirmed voice, and see the same monthly summary. Features in the out-of-scope list are absent.

## Completion checklist

- [ ] Required and out-of-scope lists match Step 1 in the Flutter and Supabase guides.
- [ ] Table, column, route, and repository names match the other two guides.
- [ ] Manual and voice flows both end in `ExpenseRepository` or `monthly_summary`.
- [ ] Voice cancel and `unknown` write nothing.
- [ ] RLS, not the widget tree, is described as the access boundary.
- [ ] No speech, model, or text-to-speech vendor is named as chosen.
- [ ] Conflicts 1 through 11 are either still open in the decision log or have a recorded confirmation.
- [ ] Storage, push, and offline sync are not required for the design to be valid.

## Unresolved questions

- Should category and budget writes be admin-only in Version 1?
- Which secret-loading mechanism replaces the empty constants?
- Is the first beta Android-only, and which languages must the speech spike cover?
- Which interpreter wins the spike, and is a paid model acceptable?
- Is text-to-speech in Version 1 at all?
- Is email confirmation required for the first testers?
- Should invite codes be longer before a build leaves the household?
- Are the definer-function grant changes approved to differ from the reference SQL?
- Does product accept “payer is always the signed-in member” despite the reference wording?

## Related guides

- [Flutter implementation guide](02-flutter-implementation-guide.md)
- [Supabase backend guide](03-supabase-backend-guide.md)
