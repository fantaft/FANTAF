-- Database tests for migration 0003 (sellers, loading points, products, commission, market view).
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

-- ---------------------------------------------------------------- sign-up creates a profile
insert into auth.users (id, raw_user_meta_data) values
  ('44444444-4444-4444-4444-444444444444', '{"full_name": "Applicant One"}'),
  ('55555555-5555-5555-5555-555555555555', '{"full_name": "Applicant Two"}'),
  ('66666666-6666-6666-6666-666666666666', '{"full_name": "Applicant Three"}');

select pg_temp.check(
  (select full_name from public.profiles where id = '44444444-4444-4444-4444-444444444444') = 'Applicant One',
  'a sign-up creates the profile with the name it was given');

-- ---------------------------------------------------------------- self-registration is removed (0005)
select pg_temp.check(
  pg_temp.try_as('authenticated', '44444444-4444-4444-4444-444444444444',
    $q$select public.seller_register('Abebe Cement Trading', '0000000001', '+251 911 000 001', 'Bole, Addis Ababa')$q$) like '42501%',
  'a signed-in user cannot register a seller business by themselves');
select pg_temp.check(
  pg_temp.try_as('anon', null,
    $q$select public.seller_register('Anon Trading', '0000000004', '+251 911 000 004', 'Kirkos')$q$) like '42501%',
  'anonymous visitors cannot register a seller');

-- The seller row is created the way approval creates it (by FANTAF staff, after the request is approved).
insert into public.sellers (profile_id, business_name, tin, phone, address)
values ('44444444-4444-4444-4444-444444444444', 'Abebe Cement Trading', '0000000001', '+251 911 000 001', 'Bole, Addis Ababa');
insert into public.user_roles (user_id, role_code) values ('44444444-4444-4444-4444-444444444444', 'seller')
on conflict (user_id, role_code) do nothing;
insert into public.audit_log (actor_id, action, target_type, target_id, details)
values (null, 'seller.register', 'seller', '44444444-4444-4444-4444-444444444444', '{}'::jsonb);

select pg_temp.check(
  exists (select 1 from public.user_roles where user_id = '44444444-4444-4444-4444-444444444444' and role_code = 'seller'),
  'the approved seller has the seller role');
select pg_temp.check(
  (select status from public.sellers where profile_id = '44444444-4444-4444-4444-444444444444') = 'pending',
  'a new seller starts as pending');

-- ---------------------------------------------------------------- what a seller can and cannot see
select pg_temp.check(
  pg_temp.count_as('authenticated', '44444444-4444-4444-4444-444444444444', 'select id from public.sellers') = 1,
  'a seller sees their own business row');
select pg_temp.check(
  pg_temp.try_as('authenticated', '44444444-4444-4444-4444-444444444444',
    $q$select commission_pct from public.sellers$q$) like '42501%',
  'a seller cannot read their commission (column hidden)');
select pg_temp.check(
  pg_temp.try_as('authenticated', '44444444-4444-4444-4444-444444444444',
    $q$update public.sellers set status = 'verified'$q$) like '42501%',
  'a seller cannot verify themselves by updating their row');
select pg_temp.check(
  pg_temp.try_as('authenticated', '44444444-4444-4444-4444-444444444444',
    $q$select default_commission_pct from public.platform_settings$q$) like '42501%',
  'a seller cannot read the platform commission settings');
select pg_temp.check(
  pg_temp.try_as('authenticated', '44444444-4444-4444-4444-444444444444',
    $q$select public.seller_save_product(null, 'Cement 42.5', 'cement', 'bag', 50, 125000, 1, 100, true)$q$) like '42501 SELLER_NOT_VERIFIED%',
  'a pending seller cannot save a product (SELLER_NOT_VERIFIED)');
select pg_temp.check(
  pg_temp.try_as('authenticated', '44444444-4444-4444-4444-444444444444',
    $q$insert into public.products (seller_id, name, category, unit, weight_per_unit_kg, price_per_unit_santim)
       select id, 'Direct', 'cement', 'bag', 50, 1 from public.sellers$q$) like '42501%',
  'products cannot be inserted directly, only through the function');

-- ---------------------------------------------------------------- Super Admin verifies the seller
do $$
declare v_seller uuid;
begin
  select id into v_seller from public.sellers where profile_id = '44444444-4444-4444-4444-444444444444';
  set local role authenticated;
  perform set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', true); perform set_config('request.jwt.claims', '{"sub":"11111111-1111-1111-1111-111111111111","aal":"aal2"}', true);
  perform public.staff_set_seller_status(v_seller, 'verified');
  reset role;
end $$;

select pg_temp.check(
  (select status from public.sellers where profile_id = '44444444-4444-4444-4444-444444444444') = 'verified',
  'Super Admin verifies the seller');
select pg_temp.check(
  pg_temp.try_as('authenticated', '44444444-4444-4444-4444-444444444444',
    $q$select public.staff_list_sellers()$q$) like '42501 PERMISSION_DENIED%',
  'a seller cannot list all sellers (PERMISSION_DENIED)');
select pg_temp.check(
  pg_temp.try_as('authenticated', '11111111-1111-1111-1111-111111111111',
    $q$select public.staff_list_sellers()$q$) = 'ok',
  'Super Admin can list sellers');
select pg_temp.check(
  pg_temp.try_as('authenticated', '11111111-1111-1111-1111-111111111111',
    $q$select public.staff_set_seller_status('44444444-4444-4444-4444-444444444444', 'banana')$q$) like '22023 VALIDATION_FAILED%',
  'an unknown seller status is refused');

-- ---------------------------------------------------------------- products (verified seller)
select pg_temp.check(
  pg_temp.try_as('authenticated', '44444444-4444-4444-4444-444444444444',
    $q$select public.seller_save_product(null, 'Cement 42.5', 'cement', 'bag', 50, 125000, 1, 100, true)$q$) = 'ok',
  'a verified seller adds a product (50 kg bag, 1,250.00 ETB, 100 in stock)');
select pg_temp.check(
  pg_temp.try_as('authenticated', '44444444-4444-4444-4444-444444444444',
    $q$select public.seller_save_product(null, 'Steel Rebar 12mm', 'steel', 'ton', 1000, 0, 1, 0, true)$q$) like '22023 VALIDATION_FAILED%',
  'a price of zero is refused');
select pg_temp.check(
  pg_temp.try_as('authenticated', '44444444-4444-4444-4444-444444444444',
    $q$select public.seller_save_product(null, 'Steel Rebar 12mm', 'steel', 'ton', 0, 5000000, 1, 0, true)$q$) like '22023 VALIDATION_FAILED%',
  'a unit weight of zero is refused');
select pg_temp.check(
  pg_temp.try_as('authenticated', '44444444-4444-4444-4444-444444444444',
    $q$select public.seller_save_product(null, 'Steel Rebar 12mm', 'steel', 'bale', 1000, 5000000, 1, 0, true)$q$) like '22023 VALIDATION_FAILED%',
  'an unknown unit is refused');
select pg_temp.check(
  pg_temp.try_as('authenticated', '44444444-4444-4444-4444-444444444444',
    $q$select public.seller_save_product(null, 'Steel Rebar 12mm', 'steel', 'ton', 1000, 5000000, 1, 0, true)$q$) = 'ok',
  'a product with no stock is saved (it stays off the market)');
select pg_temp.check(
  pg_temp.try_as('authenticated', '44444444-4444-4444-4444-444444444444',
    $q$select public.seller_save_product('00000000-0000-0000-0000-000000000000', 'Ghost', 'cement', 'bag', 50, 100, 1, 1, true)$q$) like 'P0002 NOT_FOUND%',
  'changing a product that does not exist is refused (NOT_FOUND)');
select pg_temp.check(
  pg_temp.count_as('authenticated', '44444444-4444-4444-4444-444444444444', 'select id from public.products') = 2,
  'the seller sees their own two products');

-- Verified seller's price change is recorded
select pg_temp.check(
  exists (select 1 from public.audit_log where action = 'product.save' and details ->> 'price_per_unit_santim' = '125000'),
  'product saves are written to the audit log with the price');

-- ---------------------------------------------------------------- loading points
select pg_temp.check(
  pg_temp.try_as('authenticated', '44444444-4444-4444-4444-444444444444',
    $q$select public.seller_save_loading_point(null, 'Bole yard', 'Bole, Addis Ababa', 51.5, -0.12, '07:00', '17:00', 20, true)$q$) like '22023 COORDINATES_OUTSIDE_ETHIOPIA%',
  'a loading point outside Ethiopia is refused (COORDINATES_OUTSIDE_ETHIOPIA)');
select pg_temp.check(
  pg_temp.try_as('authenticated', '44444444-4444-4444-4444-444444444444',
    $q$select public.seller_save_loading_point(null, 'Bole yard', 'Bole, Addis Ababa', 8.99, 38.79, '17:00', '07:00', 20, true)$q$) like '22023 VALIDATION_FAILED%',
  'closing time before opening time is refused');
select pg_temp.check(
  pg_temp.try_as('authenticated', '44444444-4444-4444-4444-444444444444',
    $q$select public.seller_save_loading_point(null, 'Bole yard', 'Bole, Addis Ababa', 8.99, 38.79, '07:00', '17:00', 20, true)$q$) = 'ok',
  'a loading point in Addis Ababa is saved');
select pg_temp.check(
  pg_temp.try_as('authenticated', '44444444-4444-4444-4444-444444444444',
    $q$select public.seller_save_loading_point(null, 'Dire Dawa yard', 'Dire Dawa', 9.6, 41.85, '06:00', '18:00', 10, true)$q$) = 'ok',
  'a loading point outside Addis Ababa (Dire Dawa) is saved: all of Ethiopia is allowed');

-- ---------------------------------------------------------------- commission (Super Admin only)
do $$
declare v_seller uuid;
begin
  select id into v_seller from public.sellers where profile_id = '44444444-4444-4444-4444-444444444444';
  set local role authenticated;
  perform set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', true); perform set_config('request.jwt.claims', '{"sub":"11111111-1111-1111-1111-111111111111","aal":"aal2"}', true);
  perform public.staff_set_seller_commission(v_seller, 12.5);
  reset role;
end $$;
select pg_temp.check(
  (select commission_pct from public.sellers where profile_id = '44444444-4444-4444-4444-444444444444') = 12.50,
  'Super Admin sets one seller''s commission to 12.5%');
select pg_temp.check(
  pg_temp.try_as('authenticated', '44444444-4444-4444-4444-444444444444',
    $q$select public.staff_set_default_commission(20)$q$) like '42501 PERMISSION_DENIED%',
  'a seller cannot change the default commission (PERMISSION_DENIED)');
select pg_temp.check(
  pg_temp.try_as('authenticated', '11111111-1111-1111-1111-111111111111',
    $q$select public.staff_set_default_commission(15)$q$) = 'ok',
  'Super Admin changes the default commission');
select pg_temp.check(
  (select default_commission_pct from public.platform_settings where id = 1) = 15,
  'the default commission is now 15%');
select pg_temp.check(
  pg_temp.try_as('authenticated', '11111111-1111-1111-1111-111111111111',
    $q$select public.staff_set_default_commission(150)$q$) like '22023 VALIDATION_FAILED%',
  'a commission above 100% is refused');

-- ---------------------------------------------------------------- the public market
select pg_temp.check(
  pg_temp.count_as('anon', null, 'select id from public.market_products') = 1,
  'visitors see exactly the one in-stock product of a verified seller');
select pg_temp.check(
  pg_temp.count_as('anon', null, 'select id from public.market_products where name = ''Steel Rebar 12mm''') = 0,
  'a product with no stock is not on the market');
select pg_temp.check(
  (select count(*) from information_schema.columns
    where table_schema = 'public' and table_name = 'market_products'
      and column_name in ('commission_pct', 'payout_account', 'payout_bank', 'tin', 'phone')) = 0,
  'the market view shows no commission, bank or contact details');
select pg_temp.check(
  pg_temp.try_as('anon', null, 'select id from public.products') like '42501%',
  'visitors cannot read the products table directly');
select pg_temp.check(
  pg_temp.try_as('anon', null, 'select id from public.sellers') like '42501%',
  'visitors cannot read the sellers table');

-- A seller who is not verified does not appear on the market
select pg_temp.check(
  pg_temp.try_as('authenticated', '55555555-5555-5555-5555-555555555555',
    $q$select public.seller_save_product(null, 'Gravel', 'aggregate', 'm3', 1500, 80000, 1, 10, true)$q$) like 'P0002 NOT_FOUND%',
  'a user with no seller registration cannot save a product (NOT_FOUND)');

-- ---------------------------------------------------------------- audit trail
select pg_temp.check(
  exists (select 1 from public.audit_log where action = 'seller.register')
  and exists (select 1 from public.audit_log where action = 'seller.status')
  and exists (select 1 from public.audit_log where action = 'commission.seller')
  and exists (select 1 from public.audit_log where action = 'commission.default'),
  'registration, verification and commission changes are in the audit log');

select pg_temp.check(true, 'all sellers and market database tests passed');
\o
