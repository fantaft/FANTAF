-- Database tests for migration 0004 (companies, sites, cart, orders, bank-transfer payments).
-- Run with scripts/db-test.sh (local database only). Each test prints "ok: ..." or stops with "FAILED: ...".
\o /dev/null

create or replace function pg_temp.check(p_ok boolean, p_label text)
returns void language plpgsql as $$
begin
  if not coalesce(p_ok, false) then raise exception 'FAILED: %', p_label; end if;
  raise notice 'ok: %', p_label;
end;
$$;

create or replace function pg_temp.try_as(p_role text, p_uid text, p_sql text)
returns text language plpgsql as $$
declare v_result text;
begin
  begin
    execute format('set local role %I', p_role);
    perform set_config('request.jwt.claim.sub', coalesce(p_uid, ''), true); perform set_config('request.jwt.claims', case when p_uid is null then '' else json_build_object('sub', p_uid, 'aal', 'aal2')::text end, true);
    execute p_sql;
    v_result := 'ok';
  exception when others then
    v_result := sqlstate || ' ' || sqlerrm;
  end;
  execute 'reset role';
  perform set_config('request.jwt.claim.sub', '', true); perform set_config('request.jwt.claims', '', true);
  return v_result;
end;
$$;

create or replace function pg_temp.count_as(p_role text, p_uid text, p_sql text)
returns bigint language plpgsql as $$
declare v_count bigint;
begin
  execute format('set local role %I', p_role);
  perform set_config('request.jwt.claim.sub', coalesce(p_uid, ''), true); perform set_config('request.jwt.claims', case when p_uid is null then '' else json_build_object('sub', p_uid, 'aal', 'aal2')::text end, true);
  execute 'select count(*) from (' || p_sql || ') as q' into v_count;
  execute 'reset role';
  perform set_config('request.jwt.claim.sub', '', true); perform set_config('request.jwt.claims', '', true);
  return v_count;
end;
$$;

-- Owner-rights lookups, used when the caller (staff) cannot see the rows through row-level security.
create or replace function pg_temp.company_id(p_tin text)
returns uuid language sql security definer set search_path = '' as $$ select c.id from public.companies c where c.tin = p_tin $$;
create or replace function pg_temp.first_order()
returns uuid language sql security definer set search_path = '' as $$ select o.id from public.orders o order by o.created_at limit 1 $$;

-- ---------------------------------------------------------------- fixtures (set up as the database owner)
insert into auth.users (id, raw_user_meta_data) values
  ('77777777-7777-7777-7777-777777777771', '{"full_name": "Seller One"}'),
  ('77777777-7777-7777-7777-777777777772', '{"full_name": "Seller Two"}'),
  ('77777777-7777-7777-7777-777777777773', '{"full_name": "Company Bee"}'),
  ('77777777-7777-7777-7777-777777777774', '{"full_name": "Company Cee"}'),
  ('77777777-7777-7777-7777-777777777775', '{"full_name": "Staff Member"}');

insert into public.sellers (profile_id, business_name, tin, phone, address, status, verified_at) values
  ('77777777-7777-7777-7777-777777777771', 'Seller One Cement', '0000000201', '+251 911 000 201', 'Addis Ababa', 'verified', now()),
  ('77777777-7777-7777-7777-777777777772', 'Seller Two Steel', '0000000202', '+251 911 000 202', 'Addis Ababa', 'verified', now());

insert into public.products (id, seller_id, name, category, unit, weight_per_unit_kg, price_per_unit_santim, minimum_order, stock, active) values
  ('88888888-8888-8888-8888-888888888881', (select id from public.sellers where tin = '0000000201'),
   'Test Cement 50kg', 'cement', 'bag', 50, 100000, 5, 100, true),
  ('88888888-8888-8888-8888-888888888883', (select id from public.sellers where tin = '0000000202'),
   'Test Steel Rod', 'steel', 'piece', 12, 50000, 1, 50, true);

insert into public.user_roles (user_id, role_code, granted_by) values
  ('77777777-7777-7777-7777-777777777775', 'super_admin', '77777777-7777-7777-7777-777777777775');

-- ---------------------------------------------------------------- company registration and verification
-- Self-registration is removed (0005): signed-in users are refused, and FANTAF staff create the company on approval.
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.company_register('Bee Construction PLC', '0000000301', '+251 911 000 301', 'Bole, Addis Ababa')$q$) like '42501%',
  'a signed-in user cannot register a company by themselves');

insert into public.companies (profile_id, name, tin, phone, address) values
  ('77777777-7777-7777-7777-777777777773', 'Bee Construction PLC', '0000000301', '+251 911 000 301', 'Bole, Addis Ababa'),
  ('77777777-7777-7777-7777-777777777774', 'Cee Builders', '0000000302', '+251 911 000 302', 'Megenagna');
insert into public.user_roles (user_id, role_code) values
  ('77777777-7777-7777-7777-777777777773', 'customer'),
  ('77777777-7777-7777-7777-777777777774', 'customer')
on conflict (user_id, role_code) do nothing;

select pg_temp.check(
  (select status from public.companies where profile_id = '77777777-7777-7777-7777-777777777773') = 'pending'
  and exists (select 1 from public.user_roles where user_id = '77777777-7777-7777-7777-777777777773' and role_code = 'customer'),
  'a new company starts pending and gets the customer role');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.cart_set_item('88888888-8888-8888-8888-888888888881', 10)$q$) like '42501 COMPANY_NOT_VERIFIED%',
  'a pending company cannot use the cart (COMPANY_NOT_VERIFIED)');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.staff_set_company_status(pg_temp.company_id('0000000301'), 'verified')$q$) like '42501 PERMISSION_DENIED%',
  'a customer cannot verify its own company (PERMISSION_DENIED)');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777775',
    $q$select public.staff_set_company_status(pg_temp.company_id('0000000301'), 'verified')$q$) = 'ok',
  'staff verify the company');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777775',
    $q$select public.staff_set_company_status(pg_temp.company_id('0000000302'), 'verified')$q$) = 'ok',
  'staff verify the second company');
select pg_temp.check(
  (select verified_by from public.companies where tin = '0000000301') = '77777777-7777-7777-7777-777777777775',
  'verification records who verified the company');

-- ---------------------------------------------------------------- delivery sites
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.company_add_site('Bole site', 'Bole Road 12', 9.0, 38.8)$q$) = 'ok',
  'a verified company adds a delivery site');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.company_add_site('Abroad site', 'London', 51.5, -0.1)$q$) like '22023 COORDINATES_OUTSIDE_ETHIOPIA%',
  'a delivery site outside Ethiopia is refused');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777774',
    $q$select public.company_add_site('Cee site', 'Megenagna yard', 9.02, 38.8)$q$) = 'ok',
  'the second company adds its own site');
select pg_temp.check(
  pg_temp.count_as('authenticated', '77777777-7777-7777-7777-777777777774', 'select id from public.delivery_sites') = 1,
  'a company sees only its own delivery sites');

-- ---------------------------------------------------------------- cart rules
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.cart_set_item('88888888-8888-8888-8888-888888888881', 2)$q$) like '22023 QUANTITY_OUT_OF_RANGE%',
  'a quantity below the minimum order is refused');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.cart_set_item('88888888-8888-8888-8888-888888888881', 101)$q$) like '22023 QUANTITY_OUT_OF_RANGE%',
  'a quantity above the stock is refused');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.cart_set_item('88888888-8888-8888-8888-888888888881', 12)$q$) = 'ok',
  'a valid quantity goes into the cart');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.cart_set_item('88888888-8888-8888-8888-888888888883', 1)$q$) like '22023 ONE_SELLER_PER_ORDER%',
  'a second seller cannot join the cart (ONE_SELLER_PER_ORDER)');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.cart_set_item('88888888-8888-8888-8888-888888888881', -1)$q$) like '22023 VALIDATION_FAILED%',
  'a negative quantity is refused');
select pg_temp.check(
  pg_temp.count_as('authenticated', '77777777-7777-7777-7777-777777777774', 'select product_id from public.cart_items') = 0,
  'another company cannot see this cart');

-- ---------------------------------------------------------------- placing orders
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.order_place((select id from public.delivery_sites where name = 'Bole site'), (now() at time zone 'Africa/Addis_Ababa')::date)$q$)
    like '22023 DELIVERY_DATE_INVALID%',
  'a delivery date that is not after today is refused');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.order_place((select id from public.delivery_sites where name = 'Cee site'), (now() at time zone 'Africa/Addis_Ababa')::date + 2)$q$)
    like 'P0002 NOT_FOUND%',
  'a site that belongs to another company is refused (NOT_FOUND)');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.order_place((select id from public.delivery_sites where name = 'Bole site'), (now() at time zone 'Africa/Addis_Ababa')::date + 2)$q$) = 'ok',
  'a company places an order from its cart');
select pg_temp.check(
  (select stock from public.products where id = '88888888-8888-8888-8888-888888888881') = 88,
  'placing the order reserves the stock (100 - 12 = 88)');
select pg_temp.check(
  (select subtotal_santim from public.orders where company_id = pg_temp.company_id('0000000301')) = 1200000,
  'the order total is computed on the server (12 x 1000 birr = 1,200,000 santim)');
select pg_temp.check(
  pg_temp.count_as('authenticated', '77777777-7777-7777-7777-777777777773', 'select product_id from public.cart_items') = 0,
  'the cart is emptied when the order is placed');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.order_place((select id from public.delivery_sites where name = 'Bole site'), (now() at time zone 'Africa/Addis_Ababa')::date + 2)$q$) like '22023 CART_EMPTY%',
  'an empty cart cannot be ordered (CART_EMPTY)');
select pg_temp.check(
  (select count(*) from public.order_items oi join public.orders o on o.id = oi.order_id
    where o.company_id = pg_temp.company_id('0000000301')
      and oi.unit_price_santim = 100000 and oi.quantity = 12) = 1,
  'the order keeps the price it was placed at');
select pg_temp.check(
  (select amount_santim = 1200000 and p.status = 'awaiting' from public.payments p
     join public.orders o on o.id = p.order_id
    where o.company_id = pg_temp.company_id('0000000301')) ,
  'a bank-transfer payment is opened for the order amount');

-- The price changes after the order: the order keeps its own price.
update public.products set price_per_unit_santim = 200000 where id = '88888888-8888-8888-8888-888888888881';
select pg_temp.check(
  (select unit_price_santim from public.order_items oi join public.orders o on o.id = oi.order_id
    where o.company_id = pg_temp.company_id('0000000301')) = 100000,
  'a later price change does not change an existing order');
update public.products set price_per_unit_santim = 100000 where id = '88888888-8888-8888-8888-888888888881';

select pg_temp.check(
  pg_temp.count_as('authenticated', '77777777-7777-7777-7777-777777777773', 'select id from public.orders') = 1
  and pg_temp.count_as('authenticated', '77777777-7777-7777-7777-777777777774', 'select id from public.orders') = 0,
  'a company sees its own orders only');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$insert into public.orders (reference, company_id, seller_id, seller_name, delivery_site_id, delivery_site_name, delivery_date, subtotal_santim)
       values ('FAKE', (select id from public.companies limit 1), (select id from public.sellers limit 1), 'x', (select id from public.delivery_sites limit 1), 'x', current_date, 1)$q$) like '42501 %',
  'orders cannot be written directly');

-- ---------------------------------------------------------------- payment: report, confirm
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.order_report_payment((select id from public.orders limit 1), 'TRF-2026-0001')$q$) = 'ok',
  'the customer reports the bank transfer reference');
select pg_temp.check(
  (select status from public.payments where customer_reference = 'TRF-2026-0001') = 'reported',
  'a reported transfer waits for staff');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.staff_confirm_payment(pg_temp.first_order())$q$) like '42501 PERMISSION_DENIED%',
  'a customer cannot confirm its own payment');
select pg_temp.check(
  pg_temp.count_as('authenticated', '77777777-7777-7777-7777-777777777775', 'select order_id from public.staff_list_open_orders()') = 1,
  'staff see the order waiting for payment');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777775',
    $q$select public.staff_confirm_payment(pg_temp.first_order())$q$) = 'ok',
  'staff confirm the bank transfer');
select pg_temp.check(
  (select status from public.orders limit 1) = 'paid'
  and (select status from public.payments limit 1) = 'confirmed',
  'a confirmed transfer marks the order paid');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777775',
    $q$select public.staff_confirm_payment(pg_temp.first_order())$q$) like '22023 ORDER_NOT_CONFIRMABLE%',
  'a paid order cannot be confirmed twice (ORDER_NOT_CONFIRMABLE)');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.order_cancel((select id from public.orders limit 1))$q$) like '22023 ORDER_NOT_CANCELLABLE%',
  'a paid order cannot be cancelled (ORDER_NOT_CANCELLABLE)');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.order_report_payment((select id from public.orders limit 1), 'TRF-LATE-0002')$q$) like '22023 ORDER_NOT_PAYABLE%',
  'a paid order cannot take a new payment report (ORDER_NOT_PAYABLE)');

-- ---------------------------------------------------------------- cancel: stock goes back
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.cart_set_item('88888888-8888-8888-8888-888888888883', 3)$q$) = 'ok',
  'a cart can be filled again for a new order');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.order_place((select id from public.delivery_sites where name = 'Bole site'), (now() at time zone 'Africa/Addis_Ababa')::date + 3)$q$) = 'ok',
  'a second order is placed with the second seller');
select pg_temp.check(
  (select stock from public.products where id = '88888888-8888-8888-8888-888888888883') = 47,
  'the second order reserves its stock (50 - 3 = 47)');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.order_cancel((select id from public.orders where reference like 'FTF-%' and status = 'awaiting_payment' limit 1))$q$) = 'ok',
  'the customer cancels an order awaiting payment');
select pg_temp.check(
  (select stock from public.products where id = '88888888-8888-8888-8888-888888888883') = 50,
  'cancelling gives the reserved stock back');
select pg_temp.check(
  (select p.status from public.payments p join public.orders o on o.id = p.order_id
    where o.status = 'cancelled') = 'cancelled',
  'a cancelled order cancels its payment');

-- ---------------------------------------------------------------- bank details
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777775',
    $q$select public.staff_set_bank_details('Commercial Bank of Ethiopia', '12', 'FANTAF PLC')$q$) like '22023 VALIDATION_FAILED%',
  'bank details with a bad account number are refused');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.staff_set_bank_details('Commercial Bank of Ethiopia', '1000123456789', 'FANTAF PLC')$q$) like '42501 PERMISSION_DENIED%',
  'a customer cannot change the bank details');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777775',
    $q$select public.staff_set_bank_details('Commercial Bank of Ethiopia', '1000123456789', 'FANTAF PLC')$q$) = 'ok',
  'staff set the bank details');
select pg_temp.check(
  pg_temp.count_as('authenticated', '77777777-7777-7777-7777-777777777773',
    'select bank_name from public.payment_instructions() where bank_account_number = ''1000123456789''') = 1,
  'a signed-in customer can read the bank details for transfers');
select pg_temp.check(
  pg_temp.try_as('anon', null, 'select * from public.payment_instructions()') like '42501 %',
  'visitors cannot read the bank details through the function');

-- ---------------------------------------------------------------- staff lists
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773', 'select * from public.staff_list_companies()') like '42501 PERMISSION_DENIED%',
  'a customer cannot list all companies');
select pg_temp.check(
  pg_temp.count_as('authenticated', '77777777-7777-7777-7777-777777777775', 'select id from public.staff_list_companies()') = 2,
  'staff list the companies waiting for review');
select pg_temp.check(
  pg_temp.count_as('authenticated', '77777777-7777-7777-7777-777777777773', 'select id from public.delivery_sites') = 1,
  'the first company keeps its one site');
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773', 'select * from public.staff_list_open_orders()') like '42501 PERMISSION_DENIED%',
  'a customer cannot list the staff payment queue');

-- A product that has left the market can still be removed from the cart.
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.cart_set_item('88888888-8888-8888-8888-888888888883', 2)$q$) = 'ok',
  'the steel rod goes into the cart again');
update public.products set active = false where id = '88888888-8888-8888-8888-888888888883';
select pg_temp.check(
  pg_temp.try_as('authenticated', '77777777-7777-7777-7777-777777777773',
    $q$select public.cart_set_item('88888888-8888-8888-8888-888888888883', 0)$q$) = 'ok',
  'an item whose product left the market can be removed from the cart');
select pg_temp.check(
  pg_temp.count_as('authenticated', '77777777-7777-7777-7777-777777777773', 'select product_id from public.cart_items') = 0,
  'the delisted item is gone from the cart');
update public.products set active = true where id = '88888888-8888-8888-8888-888888888883';

select 'all customers and ordering database tests passed' as result;
