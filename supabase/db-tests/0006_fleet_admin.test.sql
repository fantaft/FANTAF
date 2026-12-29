-- Database tests for migration 0006 (fleet section: vehicles, truck owners, driver assignment).
-- Run with scripts/db-test.sh (local database only). Each test prints "ok: ..." or stops with "FAILED: ...".
\o /dev/null

create or replace function pg_temp.check(p_ok boolean, p_label text)
returns void language plpgsql as $$
begin
  if not coalesce(p_ok, false) then raise exception 'FAILED: %', p_label; end if;
  raise notice 'ok: %', p_label;
end;
$$;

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

-- Owner-rights lookup of a vehicle id by plate, used by the tests.
create or replace function pg_temp.vehicle_id(p_plate text)
returns uuid language sql as $$
  select v.id from public.vehicles v where v.plate_number = p_plate;
$$;

-- ---------------------------------------------------------------- set-up
insert into auth.users (id, raw_user_meta_data) values
  ('bb000000-0000-0000-0000-000000000001', '{"full_name": "Fleet Admin"}'),
  ('bb000000-0000-0000-0000-000000000002', '{"full_name": "Customer Signed In"}'),
  ('bb000000-0000-0000-0000-000000000003', '{"full_name": "Truck Owner"}'),
  ('bb000000-0000-0000-0000-000000000004', '{"full_name": "Driver One"}'),
  ('bb000000-0000-0000-0000-000000000005', '{"full_name": "Driver Two"}');

insert into public.user_roles (user_id, role_code, granted_by) values
  ('bb000000-0000-0000-0000-000000000001', 'super_admin', 'bb000000-0000-0000-0000-000000000001'),
  ('bb000000-0000-0000-0000-000000000002', 'customer', 'bb000000-0000-0000-0000-000000000001');

insert into public.vehicle_owners (id, profile_id, full_name, phone, email)
values ('bb000000-0000-0000-0000-0000000000a1', 'bb000000-0000-0000-0000-000000000003', 'Truck Owner', '+251 911 700 001', 'owner@gmail.com');

insert into public.drivers (id, profile_id, full_name, phone, email, document_type, document_number)
values
  ('bb000000-0000-0000-0000-0000000000d1', 'bb000000-0000-0000-0000-000000000004', 'Driver One', '+251 911 700 002', 'driver1@gmail.com', 'driving_licence', 'DL-7001'),
  ('bb000000-0000-0000-0000-0000000000d2', 'bb000000-0000-0000-0000-000000000005', 'Driver Two', '+251 911 700 003', 'driver2@gmail.com', 'driving_licence', 'DL-7002');

-- ---------------------------------------------------------------- permission
select pg_temp.check(
  (select count(*) from public.role_permissions where role_code = 'super_admin' and permission_code = 'fleet.manage') = 1,
  'Super Admin holds fleet.manage');

-- ---------------------------------------------------------------- who can use the fleet functions
select pg_temp.check(
  pg_temp.try_with('anon', null, 'aal2', $q$select * from public.fleet_vehicle_list()$q$) like '42501%',
  'anonymous visitors cannot list vehicles');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'bb000000-0000-0000-0000-000000000002', 'aal2', $q$select * from public.fleet_vehicle_list()$q$) like '42501 PERMISSION_DENIED%',
  'a customer cannot list vehicles (PERMISSION_DENIED)');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal1', $q$select * from public.fleet_vehicle_list()$q$) like '42501%',
  'the Super Admin without the authenticator code cannot list vehicles');

-- ---------------------------------------------------------------- adding vehicles
select pg_temp.check(
  pg_temp.try_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2',
    $q$select public.fleet_vehicle_add('bb000000-0000-0000-0000-0000000000a1', 'bb-10001', 'truck_10t', 'Isuzu FSR', 2019, 10)$q$) = 'ok',
  'the Super Admin adds a vehicle for a truck owner (plate saved in capitals)');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2',
    $q$select public.fleet_vehicle_add('bb000000-0000-0000-0000-0000000000a1', 'BB-10001', 'truck_10t', 'Isuzu FSR', 2019, 10)$q$) like '23505 VEHICLE_EXISTS%',
  'the same plate cannot be registered twice (VEHICLE_EXISTS)');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2',
    $q$select public.fleet_vehicle_add('bb000000-0000-0000-0000-0000000000a1', 'BB-10002', 'submarine', 'Isuzu FSR', 2019, 10)$q$) like '22023 VALIDATION_FAILED%',
  'an unknown vehicle type is refused (VALIDATION_FAILED)');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2',
    $q$select public.fleet_vehicle_add('bb000000-0000-0000-0000-0000000000a1', 'BB-10002', 'truck_10t', 'Isuzu FSR', 1700, 10)$q$) like '22023 VALIDATION_FAILED%',
  'an impossible vehicle year is refused (VALIDATION_FAILED)');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2',
    $q$select public.fleet_vehicle_add('bb000000-0000-0000-0000-0000000000a1', 'BB-10002', 'truck_10t', 'Isuzu FSR', 2019, 250)$q$) like '22023 VALIDATION_FAILED%',
  'a payload above 100 tons is refused (VALIDATION_FAILED)');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2',
    $q$select public.fleet_vehicle_add('00000000-0000-0000-0000-00000000dead', 'BB-10003', 'truck_10t', 'Isuzu FSR', 2019, 10)$q$) like 'P0002 NOT_FOUND%',
  'a vehicle cannot be added for a truck owner that does not exist (NOT_FOUND)');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2',
    $q$select public.fleet_vehicle_add('bb000000-0000-0000-0000-0000000000a1', 'BB-10004', 'flatbed', 'Hino 500', 2020, 12)$q$) = 'ok',
  'a second vehicle for the same owner is added');

select pg_temp.check(
  pg_temp.count_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2', 'select * from public.fleet_vehicle_list() where plate_number like ''BB-%''') = 2,
  'the vehicle list shows both vehicles added by this test');
select pg_temp.check(
  pg_temp.count_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2', 'select * from public.fleet_owner_list() where id = ''bb000000-0000-0000-0000-0000000000a1''') = 1,
  'the truck owner list shows the owner');
select pg_temp.check(
  exists (select 1 from public.audit_log where action = 'vehicle.add' and details ->> 'plate' = 'BB-10001'),
  'adding a vehicle is written to the audit log');

select pg_temp.check(
  pg_temp.count_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2',
    'select * from public.fleet_driver_list() where id in (''bb000000-0000-0000-0000-0000000000d1'', ''bb000000-0000-0000-0000-0000000000d2'')') = 2,
  'the driver list shows the drivers for assignment');

-- ---------------------------------------------------------------- editing vehicle details
select pg_temp.check(
  pg_temp.try_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2',
    format('select public.fleet_vehicle_update(%L, %L, %L, %s, %s, %L)', pg_temp.vehicle_id('BB-10001'), 'truck_15t', 'Isuzu FSR 2020', 2020, 15, true)) = 'ok',
  'the Super Admin updates a vehicle''s details');
select pg_temp.check(
  (select payload_tons from public.vehicles where plate_number = 'BB-10001') = 15,
  'the updated payload is stored');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2',
    format('select public.fleet_vehicle_update(%L, %L, %L, %s, %s, %L)', pg_temp.vehicle_id('BB-10001'), 'submarine', 'Isuzu', 2020, 15, true)) like '22023 VALIDATION_FAILED%',
  'an update with an unknown type is refused (VALIDATION_FAILED)');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2',
    format('select public.fleet_vehicle_update(%L, %L, %L, %s, %s, %L)', '00000000-0000-0000-0000-00000000dead', 'truck_10t', 'Isuzu', 2020, 15, true)) like 'P0002 NOT_FOUND%',
  'updating a vehicle that does not exist is refused (NOT_FOUND)');

-- ---------------------------------------------------------------- assigning drivers
select pg_temp.check(
  pg_temp.try_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2',
    format('select public.fleet_assign_driver(%L, %L)', 'bb000000-0000-0000-0000-0000000000d1', pg_temp.vehicle_id('BB-10001'))) = 'ok',
  'the Super Admin assigns Driver One to the vehicle');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2',
    format('select public.fleet_assign_driver(%L, %L)', 'bb000000-0000-0000-0000-0000000000d2', pg_temp.vehicle_id('BB-10001'))) like '23505 VEHICLE_ASSIGNED%',
  'a vehicle with a driver cannot take a second driver (VEHICLE_ASSIGNED)');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2',
    format('select public.fleet_assign_driver(%L, null)', 'bb000000-0000-0000-0000-0000000000d1')) = 'ok',
  'the Super Admin removes the driver from the vehicle');
select pg_temp.check(
  pg_temp.count_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2',
    format('select * from public.fleet_vehicle_list() where driver_name is not null and plate_number like ''BB-%%''')) = 0,
  'after removal no vehicle shows a driver');

select pg_temp.check(
  pg_temp.try_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2',
    format('select public.fleet_vehicle_update(%L, %L, %L, %s, %s, %L)', pg_temp.vehicle_id('BB-10004'), 'flatbed', 'Hino 500', 2020, 12, false)) = 'ok',
  'a vehicle can be switched off');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'bb000000-0000-0000-0000-000000000001', 'aal2',
    format('select public.fleet_assign_driver(%L, %L)', 'bb000000-0000-0000-0000-0000000000d2', pg_temp.vehicle_id('BB-10004'))) like 'P0002 NOT_FOUND%',
  'a switched-off vehicle cannot be given a driver (NOT_FOUND)');
select pg_temp.check(
  pg_temp.try_with('authenticated', 'bb000000-0000-0000-0000-000000000002', 'aal2',
    format('select public.fleet_assign_driver(%L, %L)', 'bb000000-0000-0000-0000-0000000000d2', pg_temp.vehicle_id('BB-10001'))) like '42501 PERMISSION_DENIED%',
  'a customer cannot assign drivers (PERMISSION_DENIED)');
