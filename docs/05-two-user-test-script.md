# Two-user test script

Run this on a device or emulator before each beta and after any change to RLS, RPCs or Realtime. It follows Stage J of `03-supabase-backend-guide.md`. Use the app, not the SQL editor, as the client. Record the date and result at the bottom.

**Setup:** two real accounts (user A and user B, different emails, both confirmed). Two devices, or one device and one emulator. Use the `family_expense` project. Do not run this against real family data.

## Part 1. Isolation (A and B in different families)

1. A signs up, signs in, creates family "A family". Note A's invite code (Home → person-add icon).
2. B signs up, signs in, creates family "B family".
3. A adds an expense (Groceries, 100.00, note "A1"). B adds one (Transport, 50.00, note "B1").
4. **Expect:** A's home shows only "A1". B's home shows only "B1".
5. **Expect:** each new expense shows a category (the form refuses to save without one).

## Part 2. Join and sharing

6. A user who already has a family never sees the join screen. For the join check, sign up a **third account C** (no family yet).
7. As C, in the join screen, enter a wrong code (for example `00000000`). **Expect:** "Invalid invite code. Check it and try again." and no membership is created.
8. As C, enter A's real invite code. **Expect:** C lands on A's home and sees "A1".
9. **Expect:** C cannot see "B1" (a different family).

## Part 3. Writes across users (A and C are now in A's family)

10. C adds an expense "J1" in A's family. **Expect:** A sees "J1" appear without restarting the app (Realtime).
11. Who paid is not shown on the list yet (planned for Phase 1); check the row exists.
12. Once edit and delete exist (Phase 1): C cannot edit or delete A's "A1", and A cannot edit or delete "J1". Deleting your own row shows up on the other device.

## Part 4. Database checks (read-only, via the Supabase connector)

Ask Claude to run these read-only checks, or run them in the SQL editor as a service role, and compare:

- `select count(*) from family_members where user_id = '<C user id>'` is 1 after step 8 and still 0 after step 7 (wrong code).
- `select family_id, count(*) from expenses group by 1` matches the number of expenses you added per family.
- `select * from monthly_summary('<A family id>', date_trunc('month', current_date)::date)` totals match the amounts entered (100.00 + C's amount).
- `select tablename, policyname from pg_policies where schemaname = 'public'` still lists the policies in `CLAUDE.md`.

## Result log

| Date | Tester | Device(s) | Result | Notes |
|---|---|---|---|---|
| | | | | |
