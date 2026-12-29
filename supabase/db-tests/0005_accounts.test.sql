-- Database tests for migration 0005 (account requests, email domains, vehicle owners, drivers, authenticator rule).
-- Run with scripts/db-test.sh (local database only). Each test prints "ok: ..." or stops with "FAILED: ...".
\o /dev/null

create or replace function pg_temp.check(p_ok boolean, p_label text)
returns void language plpgsql as $$
begin
  if not coalesce(p_ok, false) then raise exception 'FAILED: %', p_label; end if;
  raise notice 'ok: %', p_label;
end;
$$;

-- Runs p_sql as the given role and user with the given authenticator level (aal1 = password only, aal2 = password + code).
create or replace function pg_temp.try_with(p_role text, p_uid text, p_aal text, p_sql text)
returns text language plpgsql as $$
declare v_result text;
begin
  begin
    execute format('set local role %I', p_role);
    perform set_config('request.jwt.claim.sub', coalesce(p_uid, ''), true);
    perform set_config('request.jwt.claims', case when p_uid is null then '' else json_build_object('sub', p_uid, 'aal', p_aal)::text end, true);
    execute p_sql;
    v_result := 'ok';
  exception when others then
    v_result := sqlstate || ' ' || sqlerrm;
  end;
  execute 'reset role';
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claims', '', true);
  return v_result;
end;
$$;

create or replace function pg_temp.count_with(p_role text, p_uid text, p_aal text, p_sql text)
returns bigint language plpgsql as $$
declare v_count bigint;
begin
  execute format('set local role %I', p_role);
  perform set_config('request.jwt.claim.sub', coalesce(p_uid, ''), true);
  perform set_config('request.jwt.claims', case when p_uid is null then '' else json_build_object('sub', p_uid, 'aal', p_aal)::text end, true);
  execute 'select count(*) from (' || p_sql || ') as q' into v_count;
  execute 'reset role';
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claims', '', true);
  return v_count;
end;
$$;

-- Owner-rights lookup for an account request, used when the test needs its id.
create or replace function pg_temp.request_id(p_email text)
returns uuid language sql as $$
  select r.id from public.account_requests r where r.email = p_email order by r.created_at desc limit 1;
$$;

-- ---------------------------------------------------------------- set-up
insert into auth.users (id, raw_user_meta_data) values
  ('aa000000-0000-0000-0000-000000000001', '{"full_name": "Super Admin"}'),
  ('aa000000-0000-0000-0000-000000000002', '{"full_name": "Customer Signed In"}'),
  ('aa000000-0000-0000-0000-000000000003', '{"full_name": "Driver Applicant"}'),
  ('aa000000-0000-0000-0000-000000000004', '{"full_name": "Owner Applicant"}'),
  ('aa000000-0000-0000-0000-000000000005', '{"full_name": "Verified Seller"}'),
  ('aa000000-0000-0000-0000-000000000006', '{"full_name": "Almaz Tesfaye"}');

insert into public.user_roles (user_id, role_code, granted_by) values
  ('aa000000-0000-0000-0000-000000000001', 'super_admin', 'aa000000-0000-0000-0000-000000000001'),
  ('aa000000-0000-0000-0000-000000000002', 'customer', 'aa000000-0000-0000-0000-000000000001'),
  ('aa000000-0000-0000-0000-000000000005', 'seller', 'aa000000-0000-0000-0000-000000000001');

insert into public.sellers (profile_id, business_name, tin, phone, address, status, verified_at)
values ('aa000000-0000-0000-0000-000000000005', 'Verified Cement', '0000000501', '+251 911 000 501', 'Addis Ababa', 'verified', now());

-- ---------------------------------------------------------------- permissions
select pg_temp.check(
  (select count(*) from public.role_permissions
    where role_code = 'super_admin' and permission_code in ('accounts.manage', 'email_domains.manage')) = 2,
  'Super Admin holds accounts.manage and email_domains.manage');

-- ---------------------------------------------------------------- email domains
select pg_temp.check(
  (select count(*) from public.allowed_email_domains where domain in ('gmail.com', 'hotmail.com', 'outlook.com', 'yahoo.com', 'live.com')) = 5,
  'the five starting domains are allowed');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'aa000000-0000-0000-0000-000000000001', 'aal2',
    $q$select public.email_domain_add('ethionet.et')$q$) = 'ok',
  'Super Admin adds a domain');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'aa000000-0000-0000-0000-000000000002', 'aal2',
    $q$select public.email_domain_add('customer-added.com')$q$) like '42501 PERMISSION_DENIED%',
  'a customer cannot add a domain (PERMISSION_DENIED)');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'aa000000-0000-0000-0000-000000000001', 'aal2',
    $q$select public.email_domain_add('not a domain')$q$) like '22023 VALIDATION_FAILED%',
  'a malformed domain is refused (VALIDATION_FAILED)');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'aa000000-0000-0000-0000-000000000001', 'aal2',
    $q$select public.email_domain_remove('ethionet.et')$q$) = 'ok',
  'Super Admin removes a domain');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'aa000000-0000-0000-0000-000000000001', 'aal2',
    $q$select public.email_domain_remove('ethionet.et')$q$) like 'P0002 NOT_FOUND%',
  'removing a domain twice is refused (NOT_FOUND)');
select pg_temp.check(
  pg_temp.try_with('anon', null, 'aal2', $q$select 1 from public.allowed_email_domains$q$) like '42501%',
  'anonymous visitors cannot read the domain list');

-- ---------------------------------------------------------------- submitting requests (public, no sign-in)
select pg_temp.check(
  pg_temp.try_with('anon', null, 'aal2',
    $q$select public.account_request_submit('customer', '{"full_name":"Almaz Tesfaye","email":"almaz@gmail.com","phone":"+251 911 500 001","customer_type":"individual","address":"Bole, Addis Ababa"}'::jsonb)$q$) = 'ok',
  'a visitor submits an individual customer request');
select pg_temp.check(
  pg_temp.try_with('anon', null, 'aal2',
    $q$select public.account_request_submit('customer', '{"full_name":"Nobody Here","email":"someone@example.com","phone":"+251 911 500 002","customer_type":"individual","address":"Bole"}'::jsonb)$q$) like '22023 DOMAIN_NOT_ALLOWED%',
  'an email on a domain that is not allowed is refused (DOMAIN_NOT_ALLOWED)');
select pg_temp.check(
  pg_temp.try_with('anon', null, 'aal2',
    $q$select public.account_request_submit('seller', '{"full_name":"Seller Applicant","email":"seller@gmail.com","phone":"+251 911 500 003","business_name":"Trial Cement","tin":"12345","address":"Kirkos, Addis Ababa"}'::jsonb)$q$) like '22023 VALIDATION_FAILED%',
  'a seller request with a TIN that is not 10 digits is refused');
select pg_temp.check(
  pg_temp.try_with('anon', null, 'aal2',
    $q$select public.account_request_submit('seller', '{"full_name":"Seller Applicant","email":"seller2@gmail.com","phone":"+251 911 500 004","business_name":"Good Cement","tin":"0000000777","address":"Kirkos, Addis Ababa","contact_name":"x"}'::jsonb)$q$) = 'ok',
  'a complete seller request is accepted');
select pg_temp.check(
  pg_temp.try_with('anon', null, 'aal2',
    $q$select public.account_request_submit('customer', '{"full_name":"Company Contact","email":"company@gmail.com","phone":"+251 911 500 005","customer_type":"company","address":"Piassa, Addis Ababa"}'::jsonb)$q$) like '22023 VALIDATION_FAILED%',
  'a company customer without a business name and TIN is refused');
select pg_temp.check(
  pg_temp.try_with('anon', null, 'aal2',
    $q$select public.account_request_submit('driver', '{"full_name":"Driver Applicant","email":"driver@gmail.com","phone":"+251 911 500 006","driver_document_type":"driving_licence","driver_document_number":"DL-0045512","owner_full_name":"Owner Applicant","owner_phone":"+251 911 500 007","owner_email":"owner@gmail.com","plate_number":"AA-12345","vehicle_type":"truck_10t","vehicle_make_model":"Isuzu FSR","vehicle_year":1700,"payload_tons":10}'::jsonb)$q$) like '22023 VALIDATION_FAILED%',
  'a driver request with an impossible vehicle year is refused');
select pg_temp.check(
  pg_temp.try_with('anon', null, 'aal2',
    $q$select public.account_request_submit('driver', '{"full_name":"Driver Applicant","email":"driver@gmail.com","phone":"+251 911 500 006","driver_document_type":"driving_licence","driver_document_number":"DL-0045512","owner_full_name":"Owner Applicant","owner_phone":"+251 911 500 007","owner_email":"owner@gmail.com","plate_number":"AA-12345","vehicle_type":"truck_10t","vehicle_make_model":"Isuzu FSR","vehicle_year":2018,"payload_tons":10}'::jsonb)$q$) = 'ok',
  'a complete driver request with the truck owner and vehicle is accepted');
select pg_temp.check(
  pg_temp.try_with('anon', null, 'aal2',
    $q$select public.account_request_submit('customer', '{"full_name":"Repeat Asker","email":"rate@gmail.com","phone":"+251 911 500 008","customer_type":"individual","address":"Megenagna"}'::jsonb)$q$) = 'ok'
  and pg_temp.try_with('anon', null, 'aal2',
    $q$select public.account_request_submit('customer', '{"full_name":"Repeat Asker","email":"rate@gmail.com","phone":"+251 911 500 008","customer_type":"individual","address":"Megenagna"}'::jsonb)$q$) = 'ok'
  and pg_temp.try_with('anon', null, 'aal2',
    $q$select public.account_request_submit('customer', '{"full_name":"Repeat Asker","email":"rate@gmail.com","phone":"+251 911 500 008","customer_type":"individual","address":"Megenagna"}'::jsonb)$q$) = 'ok'
  and pg_temp.try_with('anon', null, 'aal2',
    $q$select public.account_request_submit('customer', '{"full_name":"Repeat Asker","email":"rate@gmail.com","phone":"+251 911 500 008","customer_type":"individual","address":"Megenagna"}'::jsonb)$q$) like '53400 RATE_LIMITED%',
  'the same email can send at most three requests a day (RATE_LIMITED)');

-- ---------------------------------------------------------------- who can read requests
select pg_temp.check(
  pg_temp.count_with('authenticated', 'aa000000-0000-0000-0000-000000000001', 'aal2', 'select id from public.account_request_list(null)') >= 4,
  'Super Admin (with the authenticator code) sees the requests');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'aa000000-0000-0000-0000-000000000001', 'aal1',
    $q$select * from public.account_request_list(null)$q$) like '42501%',
  'Super Admin without the authenticator code cannot read requests');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'aa000000-0000-0000-0000-000000000002', 'aal2',
    $q$select * from public.account_request_list(null)$q$) like '42501 PERMISSION_DENIED%',
  'a signed-in customer cannot read requests (PERMISSION_DENIED)');
select pg_temp.check(
  pg_temp.try_with('anon', null, 'aal2', $q$select 1 from public.account_requests$q$) like '42501%',
  'anonymous visitors cannot read the request table');

-- ---------------------------------------------------------------- authenticator code rule
select pg_temp.check(
  pg_temp.count_with('authenticated', 'aa000000-0000-0000-0000-000000000002', 'aal1', 'select 1 where public.mfa_ok()') = 0,
  'a customer signed in with only a password is not allowed through');
select pg_temp.check(
  pg_temp.count_with('authenticated', 'aa000000-0000-0000-0000-000000000002', 'aal2', 'select 1 where public.mfa_ok()') = 1,
  'a customer who passed the authenticator code is allowed through');
select pg_temp.check(
  pg_temp.count_with('authenticated', 'aa000000-0000-0000-0000-000000000005', 'aal1',
    $q$select 1 where public.current_user_has_permission('seller_products.manage')$q$) = 0,
  'a verified seller without the authenticator code gets no seller permissions');
select pg_temp.check(
  pg_temp.count_with('authenticated', 'aa000000-0000-0000-0000-000000000005', 'aal2',
    $q$select 1 where public.current_user_has_permission('seller_products.manage')$q$) = 1,
  'a verified seller with the authenticator code gets their seller permissions');

-- ---------------------------------------------------------------- deciding requests
select pg_temp.check(
  pg_temp.try_with('authenticated', 'aa000000-0000-0000-0000-000000000002', 'aal2',
    format('select public.account_request_approve(%L)', pg_temp.request_id('almaz@gmail.com'))) like '42501 PERMISSION_DENIED%',
  'a customer cannot approve a request (PERMISSION_DENIED)');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'aa000000-0000-0000-0000-000000000001', 'aal2',
    format('select public.account_request_reject(%L, %L)', pg_temp.request_id('rate@gmail.com'), 'no')) like '22023 VALIDATION_FAILED%',
  'a rejection needs a reason of at least five characters (VALIDATION_FAILED)');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'aa000000-0000-0000-0000-000000000001', 'aal2',
    format('select public.account_request_reject(%L, %L)', pg_temp.request_id('rate@gmail.com'), 'Duplicate of an earlier request')) = 'ok',
  'Super Admin rejects a request with a reason');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'aa000000-0000-0000-0000-000000000001', 'aal2',
    format('select public.account_request_approve(%L)', pg_temp.request_id('rate@gmail.com'))) like '22023 REQUEST_NOT_PENDING%',
  'a rejected request cannot be approved (REQUEST_NOT_PENDING)');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'aa000000-0000-0000-0000-000000000001', 'aal2',
    format('select public.account_request_approve(%L)', pg_temp.request_id('almaz@gmail.com'))) = 'ok',
  'Super Admin approves the customer request');

-- ---------------------------------------------------------------- creating accounts (server, service role)
select pg_temp.check(
  pg_temp.try_with('authenticated', 'aa000000-0000-0000-0000-000000000001', 'aal2',
    format('select public.account_request_link(%L, %L, null)', pg_temp.request_id('almaz@gmail.com'), 'aa000000-0000-0000-0000-000000000006')) like '42501%',
  'a signed-in user cannot link accounts; only the server can');
select pg_temp.check(
  pg_temp.try_with('service_role', null, 'aal2',
    format('select public.account_request_link(%L, %L, null)', pg_temp.request_id('almaz@gmail.com'), 'aa000000-0000-0000-0000-000000000006')) = 'ok',
  'the server links the approved customer account');
select pg_temp.check(
  exists (select 1 from public.companies c where c.profile_id = 'aa000000-0000-0000-0000-000000000006'
           and c.name = 'Almaz Tesfaye' and c.customer_type = 'individual' and c.status = 'pending')
  and exists (select 1 from public.user_roles where user_id = 'aa000000-0000-0000-0000-000000000006' and role_code = 'customer'),
  'an individual customer gets a pending company row and the customer role');
select pg_temp.check(
  pg_temp.try_with('service_role', null, 'aal2',
    format('select public.account_request_link(%L, %L, null)', pg_temp.request_id('almaz@gmail.com'), 'aa000000-0000-0000-0000-000000000006')) like '22023 REQUEST_NOT_APPROVED%',
  'a request is linked only once (REQUEST_NOT_APPROVED)');

-- Driver with truck owner and vehicle
select pg_temp.check(
  pg_temp.try_with('authenticated', 'aa000000-0000-0000-0000-000000000001', 'aal2',
    format('select public.account_request_approve(%L)', pg_temp.request_id('driver@gmail.com'))) = 'ok',
  'Super Admin approves the driver request');
select pg_temp.check(
  pg_temp.try_with('service_role', null, 'aal2',
    format('select public.account_request_link(%L, %L, %L)', pg_temp.request_id('driver@gmail.com'),
      'aa000000-0000-0000-0000-000000000003', 'aa000000-0000-0000-0000-000000000004')) = 'ok',
  'the server links the driver, the truck owner and the vehicle');
select pg_temp.check(
  exists (select 1 from public.drivers d
           join public.vehicles v on v.id = d.vehicle_id
           join public.vehicle_owners o on o.id = v.owner_id
           where d.profile_id = 'aa000000-0000-0000-0000-000000000003'
             and o.profile_id = 'aa000000-0000-0000-0000-000000000004'
             and v.plate_number = 'AA-12345'),
  'the driver is tied to the vehicle and the vehicle to its owner');
select pg_temp.check(
  pg_temp.count_with('authenticated', 'aa000000-0000-0000-0000-000000000003', 'aal1', 'select id from public.drivers') = 1,
  'a driver sees their own driver record');
select pg_temp.check(
  pg_temp.count_with('authenticated', 'aa000000-0000-0000-0000-000000000004', 'aal2', 'select id from public.vehicles') = 1,
  'a truck owner sees their own vehicle');
select pg_temp.check(
  pg_temp.count_with('authenticated', 'aa000000-0000-0000-0000-000000000003', 'aal1', 'select 1 where public.mfa_ok()') = 1,
  'a driver-only account signs in with password only (no authenticator code needed)');

-- ---------------------------------------------------------------- privacy: a driver never sees another driver
select pg_temp.check(
  pg_temp.count_with('authenticated', 'aa000000-0000-0000-0000-000000000002', 'aal2', 'select id from public.drivers') = 0,
  'a customer cannot see any driver record');
