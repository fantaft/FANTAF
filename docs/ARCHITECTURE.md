# FANTAF architecture

Stack: Next.js 16 (App Router) on Vercel, Supabase (Postgres, Auth, Storage), Resend (email). Node 22.

## Addresses and folders

| Address variable (Vercel) | Local default | App folder | Visitors |
| --- | --- | --- | --- |
| `CUSTOMER_HOST` | customer.localhost:3000 | `src/app/customer` | Construction companies, builders |
| `SELLER_HOST` | sellers.localhost:3000 | `src/app/seller` | Factories and suppliers (seller permission) |
| `DRIVER_HOST` | driver.localhost:3000 | `src/app/driver` | Drivers and vehicle owners (driver permission) |
| `STAFF_HOST` | ops.localhost:3000 | `src/app/staff` | FANTAF staff (staff permission) |
| `SUPER_ADMIN_HOST` | admin.localhost:3000 | `src/app/super-admin` | Super Admin (super admin permission) |

Other variables: `APP_URL` (the customer address with https://, for links in emails).

How it works:
- `next.config.ts` builds one rewrite per address from the variables above. A visitor on `sellers.` asking for
  `/orders` is served `/seller/orders`; the address in the browser does not change.
- `src/proxy.ts` refuses unknown addresses and anyone typing an app folder (`/seller` on the customer address).
- Every guarded page checks its permission before it builds any content (`checkPermission` in
  `src/lib/auth-guard.ts`). Layouts only draw the frame.
- `/api/health` is open on every address and shows what is missing.
- Variables are read when the app is built, so a change needs a redeploy.

## Roles and permissions

- Database: `roles`, `permissions`, `role_permissions`, `user_roles`, `profiles`, `audit_log`
  (`supabase/migrations/0001_foundation.sql`).
- Code mirror: `src/lib/permissions.ts`. Keep both in step; `tests/unit/permissions.test.ts` checks the matrix.
- Browsers can read their own profile and roles. Only `grant_role` and `revoke_role` change roles, and both need
  the `roles.manage` permission and write to the audit log.
- The audit log has no browser access; the server reads it with the secret key after `requirePermission`.

## Money, dates, languages

- Money: whole santim (1 ETB = 100 santim) in the database; `formatEtbFromSantim` shows `ETB 1,234.50`.
- Dates: shown as dd.mm.yyyy in Africa/Addis_Ababa (`formatDate`).
- Languages: `messages/en.json` and `messages/am.json` (same keys, enforced by a test). Error codes are listed in
  `src/lib/errors.ts`; add a code there and to both files.

## Database rules (from CLAUDE.md)

- New tables: row level security on; revoke from `anon` and `authenticated`; explicit grants and policies;
  tests in `supabase/db-tests/`.
- Migrations are numbered and re-runnable; each one ends with a commented `-- CHECK:` query.
- `scripts/db-test.sh` runs migrations and tests on a local database only; it refuses any other host.

## Test commands

- `npm run lint`, `npm run typecheck`, `npm test` (unit), `npm run build`
- `npm run test:db` (needs a local Postgres on 127.0.0.1:55432, or set `DB_TEST_BASE_URL`)
- `npm run test:e2e` (builds with five test addresses, starts the server, runs `tests/e2e`)
- `npm run check` runs all of the above.

## Vercel variables for Phase 1

Set for **Production and Preview** (Settings → Environment Variables), then redeploy:

| Name | Value (placeholder domain, change if the domain changes) |
| --- | --- |
| `APP_URL` | `https://www.fantaf.com` |
| `CUSTOMER_HOST` | `www.fantaf.com` |
| `SELLER_HOST` | `sellers.fantaf.com` |
| `DRIVER_HOST` | `driver.fantaf.com` |
| `STAFF_HOST` | `ops.fantaf.com` |
| `SUPER_ADMIN_HOST` | `admin.fantaf.com` |

No secret keys are needed for Phase 1. Supabase keys (`NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`,
`SUPABASE_SECRET_KEY`) arrive in Phase 2, entered only in Vercel.
