-- FANTAF migration 0002: one permission per feature, role bundles, and single permissions for individual users.
-- Additive and re-runnable. Mirrors src/lib/permissions.ts. Migration 0001 is not changed.

-- ---------------------------------------------------------------- feature permissions
insert into public.permissions (code, description) values
  ('roles.manage', 'Grant and remove roles and single feature permissions'),
  ('settings.manage', 'Change platform settings'),
  ('staff.manage', 'Add and remove FANTAF staff accounts'),
  ('prices.manage', 'Set transport prices and vehicle classes'),
  ('commissions.manage', 'Set commission rates per seller and per vehicle class'),
  ('sellers.verify', 'Verify seller accounts'),
  ('sellers.manage', 'Edit seller profiles'),
  ('customers.manage', 'Manage customer companies, sites and credit limits'),
  ('payments.verify', 'Verify payment receipts'),
  ('settlements.manage', 'Prepare and mark statements as paid'),
  ('disputes.manage', 'Open and close disputes'),
  ('fleet.verify', 'Verify vehicle owners, vehicles, drivers and papers'),
  ('drivers.manage', 'Pause and restore drivers'),
  ('content.manage', 'Edit help articles'),
  ('orders.read', 'See orders'),
  ('orders.manage', 'Change order status and cancel orders'),
  ('trips.read', 'See trips'),
  ('trips.dispatch', 'Offer and assign trips to drivers'),
  ('seller_products.manage', 'Manage seller products and prices'),
  ('seller_orders.accept', 'Accept and reject seller orders'),
  ('seller_loading.manage', 'Manage loading points and loading slots'),
  ('seller_staff.manage', 'Manage seller staff accounts'),
  ('seller_statements.read', 'See seller statements'),
  ('driver_jobs.accept', 'Accept trips from the job board'),
  ('driver_trips.update', 'Update trip steps and proof of delivery'),
  ('driver_pay.read', 'See own payouts'),
  ('fleet_vehicles.manage', 'Manage own vehicles and their papers'),
  ('fleet_drivers.manage', 'Invite and manage own drivers'),
  ('fleet_earnings.read', 'See fleet trips and earnings'),
  ('customer_orders.place', 'Place orders'),
  ('customer_orders.read', 'See own orders and live truck position'),
  ('customer_company.manage', 'Manage company users, delivery sites and billing details'),
  ('customer_invoices.read', 'See and download own invoices')
on conflict (code) do update set description = excluded.description;

-- ---------------------------------------------------------------- role bundles
insert into public.role_permissions (role_code, permission_code) values
  ('staff', 'orders.read'),
  ('staff', 'trips.read'),
  ('staff', 'audit.read'),
  ('dispatcher', 'orders.read'),
  ('dispatcher', 'trips.read'),
  ('dispatcher', 'trips.dispatch'),
  ('seller', 'seller_products.manage'),
  ('seller', 'seller_orders.accept'),
  ('seller', 'seller_loading.manage'),
  ('seller', 'seller_staff.manage'),
  ('seller', 'seller_statements.read'),
  ('driver', 'driver_jobs.accept'),
  ('driver', 'driver_trips.update'),
  ('driver', 'driver_pay.read'),
  ('vehicle_owner', 'fleet_vehicles.manage'),
  ('vehicle_owner', 'fleet_drivers.manage'),
  ('vehicle_owner', 'fleet_earnings.read'),
  ('customer', 'customer_orders.place'),
  ('customer', 'customer_orders.read'),
  ('customer', 'customer_company.manage'),
  ('customer', 'customer_invoices.read')
on conflict (role_code, permission_code) do nothing;

-- The Super Admin holds every permission, including any added now.
insert into public.role_permissions (role_code, permission_code)
select 'super_admin', p.code from public.permissions p
on conflict (role_code, permission_code) do nothing;

-- ---------------------------------------------------------------- single permissions for individual users
create table if not exists public.user_permissions (
  user_id uuid not null references public.profiles (id) on delete cascade,
  permission_code text not null references public.permissions (code) on delete cascade,
  granted_by uuid references public.profiles (id) on delete set null,
  granted_at timestamptz not null default now(),
  primary key (user_id, permission_code)
);

alter table public.user_permissions enable row level security;
revoke all on public.user_permissions from anon, authenticated;
grant select on public.user_permissions to authenticated;
drop policy if exists user_permissions_select_own on public.user_permissions;
create policy user_permissions_select_own on public.user_permissions
  for select to authenticated using (user_id = auth.uid());
grant select, insert, update, delete on public.user_permissions to service_role;

-- ---------------------------------------------------------------- functions
-- Replaces the 0001 version: a permission counts if a role gives it OR it was granted to the user directly.
create or replace function public.current_user_has_permission(p_permission text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.user_roles ur
    join public.role_permissions rp on rp.role_code = ur.role_code
    where ur.user_id = auth.uid()
      and rp.permission_code = p_permission
  )
  or exists (
    select 1
    from public.user_permissions up
    where up.user_id = auth.uid()
      and up.permission_code = p_permission
  );
$$;

create or replace function public.grant_permission(p_target uuid, p_permission text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
begin
  if v_actor is null or not public.current_user_has_permission('roles.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  if not exists (select 1 from public.permissions p where p.code = p_permission) then
    raise exception 'PERMISSION_UNKNOWN' using errcode = '22023';
  end if;

  insert into public.user_permissions (user_id, permission_code, granted_by)
  values (p_target, p_permission, v_actor)
  on conflict (user_id, permission_code) do nothing;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_actor, 'permission.grant', 'profile', p_target::text, jsonb_build_object('permission', p_permission));
end;
$$;

create or replace function public.revoke_permission(p_target uuid, p_permission text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
begin
  if v_actor is null or not public.current_user_has_permission('roles.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;

  delete from public.user_permissions up
  where up.user_id = p_target
    and up.permission_code = p_permission;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_actor, 'permission.revoke', 'profile', p_target::text, jsonb_build_object('permission', p_permission));
end;
$$;

revoke execute on function public.grant_permission(uuid, text) from public, anon;
revoke execute on function public.revoke_permission(uuid, text) from public, anon;
grant execute on function public.grant_permission(uuid, text) to authenticated;
grant execute on function public.revoke_permission(uuid, text) to authenticated;

-- -- CHECK: paste this query alone in the SQL Editor; it should return true
-- select
--   (select count(*) from public.permissions) = 40
--   and (select count(*) from public.role_permissions where role_code = 'super_admin') = 40
--   and (select relrowsecurity from pg_class where relname = 'user_permissions' and relnamespace = 'public'::regnamespace)
--   as ok;
