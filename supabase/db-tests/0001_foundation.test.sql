-- Database tests for migration 0001. Run with scripts/db-test.sh (local database only).
-- Each test prints "ok: ..." or stops with "FAILED: ...".

\o /dev/null
-- ---------------------------------------------------------------- helpers
create or replace function pg_temp.check(p_ok boolean, p_label text)
returns void
language plpgsql
as $$
begin
  if not coalesce(p_ok, false) then
    raise exception 'FAILED: %', p_label;
  end if;
  raise notice 'ok: %', p_label;
end;
$$;

-- Runs p_sql as a Supabase-like role and user; returns 'ok' or 'SQLSTATE message'.
create or replace function pg_temp.try_as(p_role text, p_uid text, p_sql text)
returns text
language plpgsql
as $$
declare
  v_result text;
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

-- Counts the rows p_sql returns when run as a Supabase-like role and user.
create or replace function pg_temp.count_as(p_role text, p_uid text, p_sql text)
returns bigint
language plpgsql
as $$
declare
  v_count bigint;
begin
  execute format('set local role %I', p_role);
  perform set_config('request.jwt.claim.sub', coalesce(p_uid, ''), true); perform set_config('request.jwt.claims', case when p_uid is null then '' else json_build_object('sub', p_uid, 'aal', 'aal2')::text end, true);
  execute 'select count(*) from (' || p_sql || ') as q' into v_count;
  execute 'reset role';
  perform set_config('request.jwt.claim.sub', '', true); perform set_config('request.jwt.claims', '', true);
  return v_count;
end;
$$;

-- ---------------------------------------------------------------- fixtures (as the owner)
insert into auth.users (id) values
  ('11111111-1111-1111-1111-111111111111'),  -- Super Admin
  ('22222222-2222-2222-2222-222222222222'),  -- seller
  ('33333333-3333-3333-3333-333333333333')   -- customer
on conflict (id) do nothing;

-- Profiles are normally created by the sign-up trigger (migration 0003); make sure they exist.
insert into public.profiles (id) values
  ('11111111-1111-1111-1111-111111111111'),
  ('22222222-2222-2222-2222-222222222222'),
  ('33333333-3333-3333-3333-333333333333')
on conflict (id) do nothing;

insert into public.user_roles (user_id, role_code) values
  ('11111111-1111-1111-1111-111111111111', 'super_admin'),
  ('22222222-2222-2222-2222-222222222222', 'seller'),
  ('33333333-3333-3333-3333-333333333333', 'customer');

-- ---------------------------------------------------------------- reference data
select pg_temp.check((select count(*) from public.roles) = 7, 'seven roles seeded');

-- ---------------------------------------------------------------- row level security and grants
select pg_temp.check(
  (select count(*) = 6
     from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relrowsecurity
      and c.relname in ('roles', 'permissions', 'role_permissions', 'profiles', 'user_roles', 'audit_log')),
  'row level security is on for all six tables');

select pg_temp.check(pg_temp.try_as('anon', null, 'select 1 from public.profiles') like '42501%',
  'anonymous visitors cannot read profiles');
select pg_temp.check(pg_temp.try_as('anon', null, 'select 1 from public.roles') like '42501%',
  'anonymous visitors cannot read roles');
select pg_temp.check(pg_temp.try_as('authenticated', null, 'select 1 from public.audit_log') like '42501%',
  'browsers cannot read the audit log, even when signed in');
select pg_temp.check(
  pg_temp.try_as('anon', null, $q$select public.grant_role('33333333-3333-3333-3333-333333333333', 'driver')$q$) like '42501%',
  'anonymous visitors cannot call grant_role');

select pg_temp.check(
  (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname in ('current_user_has_permission', 'grant_role', 'revoke_role')
      and p.prosecdef and array_to_string(p.proconfig, ',') like '%search_path=%') = 3,
  'the three role functions are SECURITY DEFINER with a fixed search_path');

-- ---------------------------------------------------------------- own rows only
select pg_temp.check(
  pg_temp.count_as('authenticated', '22222222-2222-2222-2222-222222222222', 'select id from public.profiles') = 1,
  'seller sees only their own profile');
select pg_temp.check(
  pg_temp.count_as('authenticated', '22222222-2222-2222-2222-222222222222', 'select user_id from public.user_roles') = 1,
  'seller sees only their own roles');
select pg_temp.check(
  pg_temp.count_as('authenticated', '22222222-2222-2222-2222-222222222222', 'select code from public.roles') = 7,
  'signed-in users see the list of roles');

select pg_temp.check(
  pg_temp.try_as('authenticated', '22222222-2222-2222-2222-222222222222',
    $q$update public.profiles set full_name = 'Hacked' where id = '11111111-1111-1111-1111-111111111111'$q$) = 'ok',
  'updating another profile runs but changes nothing (row filter)');
select pg_temp.check(
  (select full_name from public.profiles where id = '11111111-1111-1111-1111-111111111111') = '',
  'the Super Admin name was not changed by the seller');

select pg_temp.check(
  pg_temp.try_as('authenticated', '22222222-2222-2222-2222-222222222222',
    $q$update public.profiles set full_name = 'Seller One' where id = '22222222-2222-2222-2222-222222222222'$q$) = 'ok',
  'a user can run an update of their own name');
select pg_temp.check(
  (select full_name from public.profiles where id = '22222222-2222-2222-2222-222222222222') = 'Seller One',
  'a user can change their own name');

select pg_temp.check(
  pg_temp.try_as('authenticated', '22222222-2222-2222-2222-222222222222',
    $q$update public.profiles set created_at = now() where id = '22222222-2222-2222-2222-222222222222'$q$) like '42501%',
  'a user cannot change protected profile columns');

select pg_temp.check(
  pg_temp.try_as('authenticated', '22222222-2222-2222-2222-222222222222',
    $q$insert into public.user_roles (user_id, role_code) values ('22222222-2222-2222-2222-222222222222', 'super_admin')$q$) like '42501%',
  'a seller cannot give themselves a role by inserting');

select pg_temp.check(
  pg_temp.try_as('authenticated', '22222222-2222-2222-2222-222222222222',
    $q$delete from public.user_roles where user_id = '22222222-2222-2222-2222-222222222222'$q$) like '42501%',
  'a seller cannot remove their own role by deleting');

-- ---------------------------------------------------------------- permission checks
select pg_temp.check(
  pg_temp.count_as('authenticated', '11111111-1111-1111-1111-111111111111',
    $q$select 1 where public.current_user_has_permission('portal.super_admin')$q$) = 1,
  'Super Admin passes the portal.super_admin check');
select pg_temp.check(
  pg_temp.count_as('authenticated', '22222222-2222-2222-2222-222222222222',
    $q$select 1 where public.current_user_has_permission('portal.staff')$q$) = 0,
  'seller fails the portal.staff check');

select pg_temp.check(
  pg_temp.try_as('authenticated', '22222222-2222-2222-2222-222222222222',
    $q$select public.grant_role('33333333-3333-3333-3333-333333333333', 'driver')$q$) like '42501 PERMISSION_DENIED%',
  'a seller cannot grant roles (PERMISSION_DENIED)');
select pg_temp.check(
  pg_temp.try_as('authenticated', null,
    $q$select public.grant_role('33333333-3333-3333-3333-333333333333', 'driver')$q$) like '42501 PERMISSION_DENIED%',
  'nobody signed in cannot grant roles (PERMISSION_DENIED)');
select pg_temp.check(
  pg_temp.try_as('authenticated', '22222222-2222-2222-2222-222222222222',
    $q$select public.revoke_role('11111111-1111-1111-1111-111111111111', 'super_admin')$q$) like '42501 PERMISSION_DENIED%',
  'a seller cannot remove the Super Admin role');

-- ---------------------------------------------------------------- Super Admin changes roles
select pg_temp.check(
  pg_temp.try_as('authenticated', '11111111-1111-1111-1111-111111111111',
    $q$select public.grant_role('33333333-3333-3333-3333-333333333333', 'pilot')$q$) like '22023 ROLE_UNKNOWN%',
  'an unknown role is refused (ROLE_UNKNOWN)');

select pg_temp.check(
  pg_temp.try_as('authenticated', '11111111-1111-1111-1111-111111111111',
    $q$select public.grant_role('33333333-3333-3333-3333-333333333333', 'driver')$q$) = 'ok',
  'Super Admin grants the driver role');
select pg_temp.check(
  exists (select 1 from public.user_roles
           where user_id = '33333333-3333-3333-3333-333333333333' and role_code = 'driver'),
  'the granted role is stored');
select pg_temp.check(
  exists (select 1 from public.audit_log
           where action = 'role.grant'
             and actor_id = '11111111-1111-1111-1111-111111111111'
             and target_id = '33333333-3333-3333-3333-333333333333'
             and details ->> 'role' = 'driver'),
  'the grant is written to the audit log with the actor');

select pg_temp.check(
  pg_temp.try_as('authenticated', '11111111-1111-1111-1111-111111111111',
    $q$select public.revoke_role('33333333-3333-3333-3333-333333333333', 'driver')$q$) = 'ok',
  'Super Admin removes the driver role');
select pg_temp.check(
  not exists (select 1 from public.user_roles
               where user_id = '33333333-3333-3333-3333-333333333333' and role_code = 'driver'),
  'the removed role is gone');
select pg_temp.check(
  exists (select 1 from public.audit_log where action = 'role.revoke' and details ->> 'role' = 'driver'),
  'the removal is written to the audit log');

-- ---------------------------------------------------------------- server (service_role)
select pg_temp.check(
  pg_temp.count_as('service_role', null, 'select id from public.audit_log') >= 2,
  'the server (service_role) can read the audit log after its checks');

-- ---------------------------------------------------------------- feature permissions (0002)
select pg_temp.check((select count(*) from public.permissions) >= 40, 'at least forty feature permissions after 0002 (0005 adds more)');
select pg_temp.check(
  (select count(*) from public.role_permissions where role_code = 'super_admin') = (select count(*) from public.permissions),
  'Super Admin holds every permission');
select pg_temp.check(
  (select count(*) from public.role_permissions where role_code = 'vehicle_owner'
     and permission_code in ('fleet_earnings.read', 'fleet_drivers.manage', 'fleet_vehicles.manage', 'portal.driver', 'portal.fleet')) = 5
  and (select count(*) from public.role_permissions where role_code = 'vehicle_owner') = 5,
  'vehicle owner holds exactly its five fleet and portal permissions');
select pg_temp.check(
  pg_temp.count_as('authenticated', '22222222-2222-2222-2222-222222222222',
    $q$select 1 where public.current_user_has_permission('seller_orders.accept')$q$) = 1,
  'seller passes the seller_orders.accept feature check');
select pg_temp.check(
  pg_temp.count_as('authenticated', '22222222-2222-2222-2222-222222222222',
    $q$select 1 where public.current_user_has_permission('prices.manage')$q$) = 0,
  'seller fails the prices.manage feature check');
select pg_temp.check(
  pg_temp.count_as('authenticated', '11111111-1111-1111-1111-111111111111',
    $q$select 1 where public.current_user_has_permission('prices.manage')$q$) = 1,
  'Super Admin passes the prices.manage feature check');

-- Single feature permissions for one user
select pg_temp.check(
  pg_temp.try_as('authenticated', '22222222-2222-2222-2222-222222222222',
    $q$select public.grant_permission('33333333-3333-3333-3333-333333333333', 'prices.manage')$q$) like '42501 PERMISSION_DENIED%',
  'a seller cannot give a feature permission (PERMISSION_DENIED)');
select pg_temp.check(
  pg_temp.try_as('authenticated', '11111111-1111-1111-1111-111111111111',
    $q$select public.grant_permission('33333333-3333-3333-3333-333333333333', 'pricing.everything')$q$) like '22023 PERMISSION_UNKNOWN%',
  'an unknown feature permission is refused (PERMISSION_UNKNOWN)');
select pg_temp.check(
  pg_temp.try_as('authenticated', '11111111-1111-1111-1111-111111111111',
    $q$select public.grant_permission('33333333-3333-3333-3333-333333333333', 'prices.manage')$q$) = 'ok',
  'Super Admin gives a single feature permission to a user');
select pg_temp.check(
  pg_temp.count_as('authenticated', '33333333-3333-3333-3333-333333333333',
    $q$select 1 where public.current_user_has_permission('prices.manage')$q$) = 1,
  'the user with the direct grant passes that feature check');
select pg_temp.check(
  pg_temp.count_as('authenticated', '33333333-3333-3333-3333-333333333333',
    $q$select 1 where public.current_user_has_permission('settlements.manage')$q$) = 0,
  'the same user does not get other features');
select pg_temp.check(
  pg_temp.count_as('authenticated', '33333333-3333-3333-3333-333333333333',
    $q$select permission_code from public.user_permissions$q$) = 1,
  'a user sees only their own single permissions');
select pg_temp.check(
  pg_temp.try_as('authenticated', '11111111-1111-1111-1111-111111111111',
    $q$select public.revoke_permission('33333333-3333-3333-3333-333333333333', 'prices.manage')$q$) = 'ok',
  'Super Admin removes the single feature permission');
select pg_temp.check(
  not exists (select 1 from public.user_permissions where permission_code = 'prices.manage'),
  'the removed feature permission is gone');
select pg_temp.check(
  exists (select 1 from public.audit_log where action = 'permission.grant' and details ->> 'permission' = 'prices.manage')
  and exists (select 1 from public.audit_log where action = 'permission.revoke' and details ->> 'permission' = 'prices.manage'),
  'single permission grants and removals are written to the audit log');

-- ---------------------------------------------------------------- done
select pg_temp.check(true, 'all foundation database tests passed');
\o
