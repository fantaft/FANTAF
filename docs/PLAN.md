```markdown
# FANTAF Trading and Logistics — build plan

## 1. Summary and main decisions

FANTAF is a marketplace for construction materials with transport arranged by FANTAF. Build it as a copy of the
Abiye code (same owner, same stack) when that repository is readable; about 60% carries over (sign-in, security,
identity checks, payment verification, notifications, admin frame). Otherwise build the same foundations fresh.

- Four apps on their own addresses: customer portal, seller portal, driver app (with a Fleet view for vehicle
  owners), admin portal (Super Admin + staff).
- One seller per order (a truck loads at one place); a basket from two sellers becomes two orders.
- Orders are measured in weight: every product has a weight per unit, so the system knows how many trucks of which
  size an order needs.
- Trips are booked ahead: the driver sees the pick-up date and time slot and accepts days before.
- FANTAF sets every transport price. Customers see the transport price; drivers and owners see only their payout;
  sellers see only their share after commission.
- Vehicles belong to owners; owners see each vehicle's trips, earnings and driver activity; an owner can also drive.
- Look: charcoal and safety orange (see section 9).

## 2. What carries over from Abiye (if the Abiye repository is readable)

| Area | Action |
| --- | --- |
| Sign-in, sessions, password reset, 6-digit email/SMS codes, staff MFA (password + email code + authenticator) | Keep, rebrand |
| Separate addresses per app (proxy + allowed paths per host) | Keep; new hosts |
| Roles, permissions, `requirePermission()`, audit log, rate limits | Keep; new roles: seller, driver, vehicle owner, dispatcher |
| Identity check (live selfie + document with required expiry date) | Keep; also driving licence and vehicle papers |
| Seller portal (Abiye "Business" app): products, orders, staff, statements with "Your share" | Reshape: units, weights, minimum order, loading points, loading slots |
| Customer shop, cart, checkout, order page | Reshape: company accounts, delivery sites, delivery date, truck quote |
| Payment receipt upload + staff verification | Keep; invoices and credit later |
| Courier app, location tracking, PIN hand-over | Reshape into the driver app: job board with pick-up dates, trip steps, proof of delivery |
| Distance pricing + road router + address search | Reshape: price per vehicle class, per km, per ton-km |
| Push notifications, SMS (AfroMessage/GeezSMS/Twilio), Telegram alerts, branded emails | Keep, rebrand |
| File scanning (Cloudmersive), monitoring (New Relic/Grafana), admin help articles | Keep; rewrite help for FANTAF |
| Cosmetics catalogue, partner pick-up shops, wallet top-ups | Remove |
| HR portal, service portal, team chat | Leave out at first |

Remove every Abiye name, logo, colour, domain, text and email from the copy.

## 3. Apps and addresses (domain is a placeholder)

| App | Address | Users | Main screens |
| --- | --- | --- | --- |
| Customer portal | www.fantaf.xyz | Construction companies, builders | Market, product page, cart, quote with transport, orders, live truck tracking, delivery sites, company users, invoices |
| Seller portal | sellers.fantaf.xyz | Factories and suppliers | Orders to accept, loading slots, products and prices, loading points, staff, statements |
| Driver app | driver.fantaf.xyz | Drivers and vehicle owners | Job board with pick-up dates, my trips, trip steps, my pay; owners: Fleet (vehicles, drivers, trips, earnings) |
| Admin (staff) | ops.fantaf.xyz | FANTAF staff, dispatchers | Orders, trips, dispatch board, sellers, customers, fleet, verifications, payments, disputes |
| Admin (Super Admin) | admin.fantaf.xyz | Owner | All of the above + prices, commissions, roles, settings |

All addresses are installable home-screen web apps (manifest + service worker per address). Store apps can come
later (PWABuilder for Google Play).

## 4. Main flow

1. Customer places an order: one seller, delivery site, requested date, vehicle class; sees product + transport
   price.
2. FANTAF staff verify the payment receipt (or credit approval for company accounts, if chosen).
3. Seller accepts and books a loading slot (date + time window) at a loading point.
4. FANTAF offers the trip(s) to verified drivers whose vehicle fits and who are free that day.
5. Driver accepts and sees the pick-up date, slot, route, load and their payout.
6. Seller loads the truck and confirms the loaded quantity.
7. Driver delivers; the site contact gives the PIN; the driver photographs the signed delivery note.
8. FANTAF pays the seller's share and the vehicle owner's payout (statements).

An order needing several trucks repeats steps 4–7 once per truck. The customer follows each step on the order
page, including the truck's position while on the way.

## 5. Pricing, commission and payouts

All calculated in the database from settings the Super Admin controls.

- Product price: set by the seller per unit. FANTAF takes a commission per seller (default + optional per-category
  rates). Customers see the price; sellers see only "Your share".
- Transport price per vehicle class from the road distance between loading point and delivery site:
  trip price = max(minimum, base + per_km × km + per_ton_km × tons × km) + extras.
  Extras (each switchable): loading/unloading help, waiting per hour after a free allowance, night or rough-road
  surcharge. Several trucks = one trip price each.
- Driver/owner payout = trip price − FANTAF transport commission (default, overridable per vehicle class or owner).

| Who | Sees | Never sees |
| --- | --- | --- |
| Customer | Product price, transport price, total | Seller commission, driver payout |
| Seller | Order lines, "Your share" | Commission %, transport price |
| Driver | Pick-up date, route, load, their payout | Customer's transport price, commission |
| Vehicle owner | Each vehicle's trips and payouts, driver activity | Customer prices, commission |
| Super Admin | Everything | – |

Settlements: weekly or monthly statement per seller and per vehicle owner, paid by bank transfer and marked paid by
staff (Telebirr/Chapa later).

## 6. Dispatch, pick-up dates and trip steps

- The order's total weight decides the trucks (e.g. 30 t = one 30 t trailer or three 10 t trucks); the customer
  picks the vehicle class or FANTAF suggests the cheapest mix.
- Each truck load = one trip with its own pick-up date, slot, loading point, delivery site and payout.
- The trip appears on the job board of verified drivers whose vehicle fits (class, capacity, body type) and who are
  free that day, nearest to the loading point first; push + SMS.
- First driver to accept gets it; an owner can accept for the fleet and choose the driver.
- No one accepts by a set time before pick-up → the dispatch board marks it red and staff assign by hand.

Trip steps in the driver app:
1. Accepted (reminder the day before).
2. Heading to pick-up (location sharing starts).
3. Arrived at loading point (checked against its location).
4. Loaded: seller confirms quantity; driver uploads weighbridge ticket / dispatch note (scanned).
5. On the way: customer sees the truck on a map with an arrival estimate.
6. Arrived at site.
7. Delivered: PIN from site contact, photo of signed delivery note, shortage/damage recorded.
8. Completed: payout added to the owner's statement; a reported problem opens a dispute first.

Cancellations after acceptance, no-shows and late arrivals are logged on the driver's record (visible to owner and
staff).

## 7. Vehicle owners and the fleet view

- Vehicles: plate, class, capacity (t), body type, photos, papers with expiry dates (registration/libre, insurance,
  annual inspection). Expired paper → no jobs; reminder 30 days before.
- Drivers: invited by the owner by phone; identity check + driving licence (class, expiry); linked to vehicles.
  An owner who drives adds themself as a driver.
- Trips per vehicle and per driver by day/week/month: trips, tons, km, payouts, cancellations, late arrivals.
- Driver activity: work start/end, accepted trips, each step with time, route on a map.
- Earnings: statements per vehicle and in total, paid vs due.
- Control: pause a driver or vehicle; choose whether drivers may accept jobs themselves or only the owner assigns.
- FANTAF staff verify every owner, vehicle and driver before the first job.

## 8. Data model (main new tables)

| Table | Key fields |
| --- | --- |
| sellers | name, TIN, commission %, verified, payout bank details |
| loading_points | seller, name, lat/lng, loading hours, daily truck limit |
| products | seller, category, unit (bag/ton/m³/piece), weight per unit kg, price per unit, minimum order, stock |
| customer_companies | name, TIN, credit limit, payment terms |
| delivery_sites | company, name, lat/lng, site contact name + phone, access notes |
| orders | customer, seller, site, requested date, totals, payment status, status |
| order_lines | product, quantity, unit price copied at order time |
| vehicle_classes | name, capacity t, body type, base, per km, per ton-km, minimum, commission % |
| vehicle_owners | person or company, verified, payout bank details |
| vehicles | owner, class, plate, capacity, papers + expiry dates, active |
| drivers | profile, owner, licence class + expiry, verified |
| vehicle_drivers | vehicle, driver |
| trips | order, vehicle, driver, pick-up date + slot, loaded/delivered quantity, price, payout, status |
| trip_events | trip, step, time, location, photo/document |
| trip_offers | trip, driver, sent, answered |
| settlements | party, period, amount, paid date |
| disputes | trip, raised by, description, outcome |

Plus (from Abiye): profiles, roles/permissions, audit log, rate limits, sign-in codes, identity checks, payment
receipts, notifications outbox, push subscriptions, settings.

## 9. Look and feel

| Use | Colour | Hex |
| --- | --- | --- |
| Primary | Safety orange | #EA580C |
| Dark surfaces (admin sidebar, app header) | Charcoal | #1F2937 |
| Accent | Steel blue | #2563EB |
| Background | Concrete grey | #F4F4F5 |
| Success / warning / danger | Green / amber / red | #16A34A / #D97706 / #DC2626 |

- Admin: dark charcoal sidebar, orange highlights, dense tables, dispatch board.
- Driver app: large buttons (usable with gloves), high contrast for sunlight, one big action per trip step.
- Customer and seller portals: light background, orange calls to action, weight and unit prominent.
- Logo from the owner; app icons generated from it. Colours in one theme file.

## 10. Owner checklist (accounts — browser only, keys only into Vercel)

Before Phase 1:
- Domain + DNS access.
- GitHub repository `fantaf` (done).
- Supabase project "fantaf" (region Frankfurt); URL, publishable key, secret key → Vercel.
- Vercel project from the repository; five addresses under Domains + DNS records.
- Resend: domain + DNS records + API key; Supabase Auth SMTP → Resend with no-reply@domain.

Before the first test users:
- SMS provider account (AfroMessage, GeezSMS or Twilio) with sender name FANTAF.
- Cloudmersive API key (file scanning).
- New Relic licence key and Grafana stack.
- Telegram bots/chats for alerts (optional).
- Bank details customers pay into.

Vercel environment variables (exact list given with each phase): NEXT_PUBLIC_SUPABASE_URL,
NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY, SUPABASE_SECRET_KEY, APP_URL, CRON_SECRET, CUSTOMER_HOST, SELLER_HOST,
DRIVER_HOST, STAFF_HOST, SUPER_ADMIN_HOST, RESEND_API_KEY, EMAIL_FROM, VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY,
VAPID_SUBJECT, CLOUDMERSIVE_API_KEY, NEW_RELIC_LICENSE_KEY, GEOCODER_URL, ROUTER_URL, Telegram tokens/chat ids.
Free public map services are fine for testing; plan a paid geocoding/routing service (e.g. LocationIQ,
OpenRouteService) around launch.

## 11. Build phases (each ends with tests passing and its SQL live in Supabase)

1. Foundation — copy/base, FANTAF name and colours, five addresses, roles. Owner: accounts, Vercel settings,
   first SQL.
2. Sellers and market — seller sign-up + verification, products with unit and weight, loading points, commission.
   Owner: first sellers' details and product lists.
3. Customers and ordering — company accounts, delivery sites, cart (one seller per order), delivery date, payment.
   Owner: bank details.
4. Transport pricing — vehicle classes, road distance, trip price, multi-truck split. Owner: classes, prices,
   transport commission.
5. Fleet and dispatch — owners, vehicles, drivers, papers + expiry, job board with pick-up dates, dispatch board.
   Owner: verify the first fleet.
6. Trips and delivery — trip steps, loaded quantity, weighbridge ticket, live map, PIN + signed note, disputes.
   Owner: field test with one real truck.
7. Money — statements and payouts for sellers and owners, invoices, VAT and credit terms if chosen. Owner:
   approve layouts.
8. Launch — help articles, monitoring and alerts, security review, home-screen apps. Owner: go live.

## 12. Security rules

- Prices, totals, commissions, payouts, stock and statuses only via database functions.
- RLS on every table, explicit grants, database tests.
- requirePermission() on every admin page/action; own-rows-only for sellers, drivers, owners.
- Commission hidden by column grants.
- Secret key only after validation + rate limits.
- Uploads scanned and private.
- Staff: password + email code + authenticator; others: phone/email + password.
- Audit log for money, verification and dispatch actions.

## 13. Questions to decide (assume the first option until answered)

- Domain name? (Phase 1)
- Transport prices managed by FANTAF's admin? (Phase 4)
- May customers collect with their own truck, without FANTAF transport? (Phase 3)
- Transport-only trips for goods bought elsewhere? (Phase 5)
- Customer pays FANTAF for everything and FANTAF pays sellers/owners — or customer pays the seller directly? (Phase 6)
- Company credit with monthly invoices, or pay before loading? (Phase 6)
- VAT and TIN on invoices? (Phase 6)
- First driver to accept wins, or staff/owners always assign? (Phase 5)
- Starting truck types (e.g. 5 t, 10 t, 15 t, 40 t trailer, tipper, flatbed)? (Phase 4)
- Addis Ababa only at launch, or several regions? (Phase 4)
- Languages: English + Amharic, or also Afaan Oromo? (Phase 1)
- HR / service portals and team chat: now or later? (after Phase 8)
```

### Owner answers (recorded 29 Dec 2026)

Answers supersede the questions above. Where an answer changes a phase, the phase note says so.

1. Domain: **fantaf.xyz**.
2. Transport prices are set by FANTAF's admin. (Phase 4)
3. Customers may **not** use their own truck; all transport goes through FANTAF. (Phase 3)
4. **Transport-only trips** are allowed for goods bought elsewhere. (Phase 5)
5. Customer pays **FANTAF**; FANTAF pays the seller (and the vehicle owner/driver payout). (Phase 6)
6. Company customers pay by **monthly invoice**. (Phase 6)
7. **VAT and TIN** appear on invoices. (Phase 6)
8. Dispatch: **no first-come race**. When a trip is ready, a Telegram bot messages all available drivers in the
   city of the loading point, and the driver app shows the same job. The bot also messages the truck owner and the
   driver once a job is assigned. (Phase 5)
9. **FANTAF staff choose the truck** for each request, based on the order. Customers do not pick a truck type.
   (Phase 4/5)
10. Coverage: **all cities in Ethiopia**, not only Addis Ababa. (Phase 4: routing, prices and geocoding must work
    nationwide.)
11. Languages: **English and Amharic** only. (Phase 1, already in place)
12. HR, service portals and team chat: the owner says they can be built whenever suits; not scheduled yet.
