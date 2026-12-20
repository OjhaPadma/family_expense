# Supabase schema in Git

The live project is `family_expense` (ref `yidvxtmpwusynjzdmkku`). These files record its schema so it is no longer only in the dashboard.

- `migrations/00000000000000_baseline_schema.sql` is a **reconstructed snapshot** of the tables, policies and functions that were created in the dashboard before any migration existed. It is a reference. Do **not** run it against the existing project (everything in it already exists). Use it to rebuild a fresh staging or local project, followed by the migrations below.
- The other files are the exact SQL of migrations applied through the Supabase connector. Their version numbers match the project's migration history (`list_migrations`).

Rules (also in `CLAUDE.md`): show the SQL and get approval before applying any migration to the live project, and add every new migration here with the version the project assigns.

Not captured here because they are dashboard settings: Auth email confirmation on, the Site URL and redirect URLs, SMTP, and backups.
