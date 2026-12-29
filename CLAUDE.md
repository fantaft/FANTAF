```markdown
# Project instructions — FANTAF Trading and Logistics

Construction-material marketplace with transport: customers order from sellers (cement factories, steel sellers,
aggregate suppliers); FANTAF arranges trucks; drivers carry the loads; vehicle owners see their fleet.
The full plan is in docs/PLAN.md — read it first.

- Start every session by reading `PROGRESS.md` (status, decisions, next steps), `docs/PLAN.md` and
  `docs/ARCHITECTURE.md` (create the last two files' missing parts as you go).
- Stack: Next.js (App Router, latest) + Supabase (Postgres, Auth, Storage) + Vercel + Resend. Next.js has breaking
  changes versus older training data: read the guides in `node_modules/next/dist/docs/` before writing code and heed
  deprecation notices.
- The owner works ONLY in web dashboards (GitHub, Vercel, Supabase, Resend, monitoring). They have no terminal.
  Never ask them to run commands. Never ask for or accept keys or passwords in chat: keys go into Vercel
  environment variables only.
- Security rules are non-negotiable:
  - never trust prices or totals from the browser; every price, commission, payout, stock and status change goes
    through SQL functions (SECURITY DEFINER, `search_path = ''`);
  - the secret-key Supabase client is used only after input validation and rate limiting;
  - every admin page and action calls `requirePermission()`; sellers, drivers and owners only ever see their own
    rows;
  - commission columns are hidden from sellers, drivers and owners at the database level (column grants), not only
    in the screens;
  - uploaded files are virus-scanned (Cloudmersive) and kept in private storage.
- New tables: enable RLS, revoke from anon/authenticated, add explicit grants + policies, and add tests in
  `supabase/db-tests/`.
- Migrations live in `supabase/migrations/` (numbered, re-runnable). After adding one: give the owner the full
  SQL to paste into the Supabase SQL Editor (as a file AND inline), ending with a commented `-- CHECK:` query that
  returns true; ask what the check returns; only mark it live in PROGRESS.md after they answer "Returned true".
  Never run seeds or resets against production.
- Every UPDATE/DELETE needs a WHERE (Supabase safeupdate).
- New error codes: add to `src/lib/errors.ts` and both `messages/en.json` and `messages/am.json`.
- Languages: English and Amharic. Time zone Africa/Addis_Ababa; money in ETB; dates shown dd.mm.yyyy.
- Before finishing a task: lint, typecheck, unit tests, build, database tests and the relevant end-to-end tests;
  then update PROGRESS.md (newest section on top) and commit + push.
- Write for a non-technical owner: plain words, short steps, exact dashboard locations.
```
