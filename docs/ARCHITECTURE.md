# FANTAF architecture

Stack: Next.js 16 (App Router) on Vercel, Supabase (Postgres, Auth, Storage), Resend (email). Node 22.

## Addresses and folders

| Address variable (Vercel) | Local default | App folder | Visitors |
| --- | --- | --- | --- |
| `CUSTOMER_HOST` | customer.localhost:3000 | `src/app/customer` | Visitors and customers: the main site `fantaf.xyz` |
| `SELLER_HOST` | sellers.localhost:3000 | `src/app/seller` | Factories and suppliers (seller permission) |
| `DRIVER_HOST` | driver.localhost:3000 | `src/app/driver` | Drivers and vehicle owners (driver permission) |
| `STAFF_HOST` | ops.localhost:3000 | `src/app/staff` | FANTAF staff (staff permission) |
| `SUPER_ADMIN_HOST` | admin.localhost:3000 | `src/app/super-admin` | Super Admin: manages the whole platform |

Other variables: `APP_URL` (the customer address with https://, for links in emails).

How it works:
- `next.config.ts` builds one rewrite per address from the variables above. A visitor on `sellers.` asking for
  `/orders` is served `/seller/orders`; the address in the browser does not change.
- `src/proxy.ts` refuses unknown addresses and anyone typing an app folder (`/seller` on the customer address).
- Every guarded page checks its permission before it builds any content (`checkPermission` in
  `src/lib/auth-guard.ts`). Layouts only draw the frame.
- `/api/health` is open on every address and shows what is missing.
- Variables are read when the app is built, so a change needs a redeploy.

## Who manages what

- `fantaf.xyz` is the public site for visitors and customers. Nothing on it is an admin screen.
- Everything is managed from the Super Admin address. Super Admin grants roles and single feature permissions to
  staff, sellers, drivers, owners and customer companies.
- Staff (`ops.`) only see the features the Super Admin has granted them.

## Roles and permissions

Every feature has its own permission code, named `area.action` (for example `prices.manage`, `seller_orders.accept`).
There are 40 codes in total, in four groups: portal entry (6), Super Admin and market (25), operations (4),
and seller, driver, fleet and customer features (5 + 3 + 3 + 4).

- A **role** is a bundle of codes (for example `seller`, `staff`, `dispatcher`). Roles are defined in
  `supabase/migrations/0001_foundation.sql` and `0002_feature_permissions.sql`.
- A **single feature permission** can be given to one user on its own, for example `prices.manage` to one staff
  member. Only the Super Admin can give or remove them (`grant_permission`, `revoke_permission`).
- The Super Admin holds all 40 codes.
- Every grant and removal is written to the audit log.

- Database: `roles`, `permissions`, `role_permissions`, `user_roles`, `user_permissions`, `profiles`, `audit_log`
  (`supabase/migrations/0001_foundation.sql`, `0002_feature_permissions.sql`).
- Code mirror: `src/lib/permissions.ts`. Keep both in step; `tests/unit/permissions.test.ts` checks the matrix.
- Browsers can read their own profile, roles and single permissions. Only `grant_role`, `revoke_role`,
  `grant_permission` and `revoke_permission` change them, and each needs `roles.manage`.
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

| Name | Value (domain fantaf.xyz, chosen by the owner) |
| --- | --- |
| `APP_URL` | `https://fantaf.xyz` |
| `CUSTOMER_HOST` | `fantaf.xyz` (the main site; `www.fantaf.xyz` should redirect to it) |
| `SELLER_HOST` | `sellers.fantaf.xyz` |
| `DRIVER_HOST` | `driver.fantaf.xyz` |
| `STAFF_HOST` | `ops.fantaf.xyz` |
| `SUPER_ADMIN_HOST` | `admin.fantaf.xyz` |

No secret keys are needed for Phase 1. Supabase keys (`NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`,
`SUPABASE_SECRET_KEY`) arrive in Phase 2, entered only in Vercel.

## Sign-in and Supabase (Phase 2)

- Sign-in: a one-time link sent by email (Supabase Auth, mail through Resend). No passwords are stored or typed.
- Each address has `/sign-in` (the form) and `/auth/callback` (exchanges the link for a session cookie).
  The callback addresses must be listed in Supabase → Authentication → URL Configuration.
- Browser-side keys: the publishable key only. The secret key is not used by the apps; the database functions do the
  checks (`SECURITY DEFINER`, `search_path = ''`). The proxy refreshes the session on each visit.
- `requirePermission()` and `checkPermission()` ask the database (`current_user_has_permission`).

### Vercel variables for Phase 2 (Production and Preview)

| Name | Value |
|---|---|
| `NEXT_PUBLIC_SUPABASE_URL` | Project URL from Supabase → Project Settings → API |
| `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` | Publishable key from Supabase → Project Settings → API Keys |

These are read at build time, so redeploy after adding them.
