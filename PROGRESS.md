# FANTAF progress

Newest section on top. Status words: **Built** (code done, checks pass), **Live** (SQL returned true and the owner
confirmed it), **Waiting** (waiting for the owner's answer).

## Fleet section of the Super Admin console (vehicles)

Status: **Built, Waiting** — migration `0006_fleet_admin.sql` is written and tested locally (database checks pass). It is not yet run in Supabase, so the Vehicles page shows an error until it is.

- Vehicles page at admin.fantaf.xyz/fleet/vehicles: add a truck for a truck owner, edit its type, make, year, payload, and switch it off, assign one driver per truck.
- Truck owners and Drivers pages are placeholders for the next step.
- Vehicle documents (registration, insurance, road-worthiness): **not built yet**. Uploads need the Cloudmersive virus-scan key in Vercel and a private storage bucket. Owner to confirm the key is set first.
- Permission `fleet.manage` (Super Admin holds it).

Owner steps: run `supabase/migrations/0006_fleet_admin.sql` in the Supabase SQL Editor and send me the check result.

## Phase A — Accounts, request forms and two-factor sign-in

Status: **Migration live, app screens Built in part** — migration 0005 CHECK returned true (owner, 29 Dec 2026). The request forms, Super Admin queue, domain page and sign-in screens are not built yet.

### What is in place (database)

- **Sign-up removed:** the email sign-in link can no longer create accounts (`shouldCreateUser: false`). Self-registration for sellers and companies is taken away from signed-in users. Accounts come only from an approved request.
- **Account requests:** a visitor fills a form for customer (company or individual), seller or driver. The database checks every field, the email domain, and allows at most three requests per email per day.
- **Driver requests** include the truck owner's details (name, phone, email, TIN) and the vehicle (plate, type, make and model, year, payload).
- **Email domains:** the Super Admin decides which domains are allowed (starts with gmail.com, hotmail.com, outlook.com, yahoo.com, live.com). New permission `email_domains.manage`.
- **Approval:** `accounts.manage` lists, approves or rejects requests (a rejection needs a reason). The server then creates the login accounts and calls `account_request_link` to create the company, seller, or driver and vehicle rows and give the roles.
- **Two-factor rule:** every role except driver needs the authenticator code (aal2). The seller, company and permission checks refuse a password-only session. A driver-only account signs in with a password.
- **Tests:** `supabase/db-tests/0005_accounts.test.sql` (new). The earlier database tests now set the sign-in claims and build sellers and companies the way approval does, because self-registration is removed.

### Still to build (next steps)

- Request forms on the public sites, Super Admin queue, and domain page (app code).
- Server action that creates the login accounts with the secret key (after validation and rate limiting).
- Password plus authenticator enrolment and sign-in for customers, sellers and staff; password-only sign-in for drivers.
- Phase B (general page managed by Super Admin) and Phase C (editable Amharic/English texts) are not started.

### Owner steps

- Done: `supabase/migrations/0005_accounts.sql` run in the Supabase SQL Editor; CHECK returned true.
- Supabase Dashboard → Authentication → Sign In / Providers: confirm "Allow new users to sign up" is **off**.
- Supabase Dashboard → Authentication → Multi-Factor: TOTP enabled.
- Vercel → Project → Settings → Environment Variables: `SUPABASE_SECRET_KEY` for Production and Preview (set in Vercel only).

## Phase 3 — Customers and ordering

Status: **Live** — migration 0004 CHECK returned true (owner, 29 Dec 2026). Merged to `main` on the owner's instruction.

### What is in place

- **Company accounts:** a signed-in customer registers a company (name, TIN, phone, address). FANTAF verifies it by hand on the Super Admin companies page (`/companies`). Until then the company cannot order.
- **Delivery sites:** a verified company adds sites with a map point inside Ethiopia.
- **Cart:** add products from the market, change quantities, remove lines. One seller per order (a second seller is refused). Quantities respect the seller's minimum order and stock. A product that leaves the market can still be removed from the cart.
- **Ordering:** the site and a delivery date from tomorrow (Addis Ababa time) up to 60 days ahead. The database re-checks stock and prices under a row lock, reserves the stock, and stores the prices at the time of the order. The order reference looks like `FTF-2612-00001`.
- **Bank transfer:** the order shows FANTAF's bank details (set by Super Admin on `/payments`). The customer sends the transfer reference, and staff confirm the money arrived. Only then the order is "Paid". The customer can cancel while the order is awaiting payment; the stock goes back.
- **Permissions:** staff verify companies with `customers.manage` and confirm payments with `payments.verify`. Bank details need `settings.manage`. The Super Admin has all of them. To let a staff member confirm payments, the Super Admin grants `payments.verify` in the Phase 1 permission screens (`grant_permission`).
- **Migration** `supabase/migrations/0004_customers_ordering.sql`: companies, delivery sites, cart, orders, order items, payments, the checked functions and the bank details columns.

Not in Phase 3 (on purpose): sellers do not see or accept orders yet (Phase 5), transport and truck prices (Phase 4), payment gateway (later, as agreed), invoices and VAT (Phase 7).

### Checks run (all passed)

- `npm run lint`, `npm run typecheck`, `npm test` (54 unit tests), `npm run build`
- `npm run test:db` (148 database checks, including 0004)
- `npm run test:e2e` (18 checks, including the customer cart, orders and company pages and the Super Admin payments page)
- The migration CHECK query returns true on a freshly migrated database.

### Not tested live (on purpose, and why)

- Real company verification, real bank transfers and real orders need the live site and a real account. The owner's live test after the steps below is the real check.
- Screens show English for now; the Amharic text for the new screens is in the message file and should be reviewed by a native speaker.

### Owner steps

1. Supabase → SQL Editor → New query: paste `supabase/migrations/0004_customers_ordering.sql` (full text in the chat), run it. Then run its `-- CHECK:` query and report what it returns.
2. Super Admin → Payments page (`https://admin.fantaf.xyz/payments`): enter FANTAF's bank name, account number and account name, then "Save bank details". Customers see these on their orders page.
3. Merge `phase-3-customers-ordering` into `main` only after your go-ahead, then promote the deployment in Vercel as before.
4. Test: register a company on `https://fantaf.xyz/company`, verify it on `https://admin.fantaf.xyz/companies`, add a site, add products to the cart from `https://fantaf.xyz`, place an order, and report the transfer reference. Confirm it on `https://admin.fantaf.xyz/payments`.

---

## Phase 2 — Sellers and market

Status: **Live** — migration 0003 CHECK returned true and the owner confirmed the live site (sign-in page, health check ok, 29 Dec 2026). Promoted to production from branch `phase-2-sellers-market`; not yet merged to `main`.

### What is in place

- Sign-in with a one-time emailed link (no passwords). Each address has `/sign-in` and `/auth/callback`. Sign-out in the header.
- Sessions are kept fresh by the proxy (`src/lib/supabase/session-proxy.ts`). Every page reads the signed-in user from Supabase, not from the browser.
- Permission checks now go to the database (`current_user_has_permission`). The Phase 1 stub is gone.
- Seller area (`sellers` address): register (TIN, phone, address), then wait for FANTAF verification. Verified sellers manage products (price typed in birr, stored in santim) and loading points (inside Ethiopia only).
- Super Admin sellers page (`/sellers` on the admin address): verify, reject or suspend a seller, set a seller commission and the default commission. Commission is never shown to sellers.
- Customer address: public market list (verified sellers, active products with stock), read from the `market_products` view.
- New migration `supabase/migrations/0003_sellers_market.sql`: sellers, loading points, products, platform settings, the new-user profile trigger, the market view, and the checked functions.
- Error codes added (`SELLER_NOT_VERIFIED`, `SELLER_EXISTS`, `TIN_TAKEN`, `COORDINATES_OUTSIDE_ETHIOPIA`, `PERMISSION_UNKNOWN`, `SIGN_IN_FAILED`, `SIGN_IN_LINK_INVALID`) in English and Amharic.
- Health check now also lists missing Supabase settings by name.

### Checks run (all passed)

- `npm run lint`, `npm run typecheck`, `npm test` (48 unit tests), `npm run build`
- `npm run test:db` (local Postgres 16; 0003 adds 89 checks, all passed)
- `npm run test:e2e` (15 checks, including the sign-in pages, callback, market and health)
- The migration CHECK query returns true on a freshly migrated database.

### Not tested live (on purpose, and why)

- The sandbox has no Supabase project key, so the emailed sign-in, the callback and real data are NOT tested here. The owner's live test after the steps below is the real check.
- Amharic text was written by Claude. The owner should have a native speaker review it.
- Screens show English only for now. The Amharic messages are in place; a language switch comes in a later step.

### Owner steps

1. Supabase → SQL Editor → New query: paste `supabase/migrations/0003_sellers_market.sql` (full text in the chat), run it. Then run its `-- CHECK:` query. Report what it returns.
2. Supabase → Authentication → URL Configuration: Site URL `https://fantaf.xyz`. Under Redirect URLs add these six, one per line: `https://fantaf.xyz/auth/callback`, `https://www.fantaf.xyz/auth/callback`, `https://sellers.fantaf.xyz/auth/callback`, `https://driver.fantaf.xyz/auth/callback`, `https://ops.fantaf.xyz/auth/callback`, `https://admin.fantaf.xyz/auth/callback`. Save.
3. Supabase → Authentication → Email Templates → Magic Link: the link must contain `{{ .ConfirmationURL }}` (the default). Save.
4. Vercel → project → Settings → Environment Variables, for Production AND Preview:
   - `NEXT_PUBLIC_SUPABASE_URL` = Project URL (Supabase → Project Settings → API)
   - `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` = the publishable key (Supabase → Project Settings → API Keys). Do NOT use the secret key.
   Then Deployments → the latest one → Redeploy. These values are read at build time, so a redeploy is required.
5. Open `https://fantaf.xyz/api/health`. It should show `"ok": true`.
6. Test: on `https://sellers.fantaf.xyz/sign-in` enter your email, open the link in the email, then register as a seller. Tell me what you see.

---

## Phase 1 amendment — feature permissions and main domain

Status: **Live** — migration 0002's CHECK query returned true (owner, 29 Dec 2026). Branch `permissions-per-feature`, not yet merged to `main`.

- Main domain is `fantaf.xyz` (visitors and customers). Everything is managed from the Super Admin address.
- One permission per feature: 40 codes in total (see `docs/ARCHITECTURE.md`). Each role is a bundle of them.
- Single feature permissions can be given to one user by the Super Admin (`grant_permission`, `revoke_permission`).
- New migration `supabase/migrations/0002_feature_permissions.sql` (additive; 0001 unchanged). Its CHECK should return true.
- Tests: 35 unit tests and 45 database checks pass locally.
- Not tested live from the sandbox (it cannot reach fantaf.xyz); the owner checks the live site.

### Owner steps
1. Supabase SQL Editor: run `0002_feature_permissions.sql`, then its `-- CHECK:` query. Report the result.
2. Vercel: set `CUSTOMER_HOST` to `fantaf.xyz` (Production and Preview), then redeploy.

---

## Phase 1 — Foundation

Status: **Live** — the owner's Supabase CHECK query returned true (29 Dec 2026). Code is on branch `phase-1-foundation`, not yet merged to `main`.

### What is in place

- Next.js 16 (App Router, TypeScript, Tailwind v4) at the repository root.
- Five addresses, each served by its own folder under `src/app/` through host-conditional rewrites
  (`next.config.ts`) and blocked from direct folder access (`src/proxy.ts`):
  customer (`www`), seller (`sellers`), driver (`driver`), staff (`ops`), Super Admin (`admin`).
- Guarded addresses (seller, driver, staff, Super Admin) check `requirePermission()` on every page before anything
  of the page is built. Nobody can sign in yet, so visitors see "Please sign in to continue."
- Health check at `/api/health`: shows `ok: true` when every address variable is set; otherwise it lists the
  missing variable names (never values).
- Per-address home-screen manifest at `/<folder>/manifest.webmanifest` (no icons yet; they come from the logo).
- Roles, permissions, profiles, audit log in the database (`supabase/migrations/0001_foundation.sql`), with row
  level security, explicit grants, and two functions (`grant_role`, `revoke_role`) that write to the audit log.
- English and Amharic message files with a test that both have the same keys; error codes in `src/lib/errors.ts`.
- Money as whole santim; dates as dd.mm.yyyy in Africa/Addis_Ababa.
- Colours from PLAN section 9 in `src/lib/theme.ts` and `src/app/globals.css` (a test keeps them equal).

### Checks run (all passed)

- `npm run lint`, `npm run typecheck`
- `npm test` (unit tests: 31 passed)
- `npm run build`
- `npm run test:db` (local Postgres 16; migration applied twice, then 35 database checks passed)
- `npm run test:e2e` (production build; 10 address and security checks passed)

### Not in Phase 1 (on purpose)

- Sign-in, sessions, codes and staff MFA: Phase 2. The Abiye repository could not be read (see decisions), so
  these are built fresh in Phase 2.
- Service worker for the home-screen apps (Phase 8), app icons (waiting for the owner's logo).

### Owner steps for Phase 1

1. Vercel: add the variables listed in `docs/ARCHITECTURE.md` (Production and Preview), then redeploy.
2. Supabase: run `supabase/migrations/0001_foundation.sql` in the SQL Editor, then run its `-- CHECK:` query.
   Tell Claude what it returned.
3. Open `https://<your-www-address>/api/health` in a browser: it should show `"ok": true`.

### Decisions made in Phase 1

- The Abiye repository (`fantaft/abiye`) is not visible to this session, so Phase 1 is built fresh. Section 2 of
  PLAN.md says to build the same foundations fresh in that case.
- The app lives at the repository root (not in a subfolder), so Vercel's Root Directory stays empty.
- Host-conditional rewrites are built at build time, so changing an address variable needs a redeploy.
- Visitors who type an app folder (for example `/super-admin` on the customer address) get a plain "Not found".
- Owner answers to PLAN section 13 are recorded at the end of docs/PLAN.md. Main points: domain fantaf.xyz; FANTAF admin sets transport prices; no customer-owned trucks; customers pay FANTAF, FANTAF pays sellers and owners; monthly invoices with VAT and TIN; FANTAF staff choose the truck; Telegram bot + driver app dispatch to all drivers in the loading city (not first-come); nationwide coverage; English and Amharic only.
- Amharic text was written by Claude and should be checked by a native speaker before launch.

### Next steps

- Merge `phase-1-foundation` to `main` (waiting for the owner's go-ahead, because `main` drives the Vercel production deploy).
- Phase 2: sellers and market (sign-in, seller sign-up and verification, products, loading points, commission).
