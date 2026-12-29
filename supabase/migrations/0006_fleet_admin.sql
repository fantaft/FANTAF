-- FANTAF migration 0006: fleet section of the Super Admin console (vehicles, truck owners, driver assignment).
-- Additive and re-runnable. Every change goes through the checked SQL functions below and is written to the audit log.

-- ---------------------------------------------------------------- new permission (Super Admin holds it)
insert into public.permissions (code, description) values
  ('fleet.manage', 'Add and edit vehicles, and assign drivers to vehicles')
on conflict (code) do nothing;

insert into public.role_permissions (role_code, permission_code)
select 'super_admin', p.code from public.permissions p
on conflict (role_code, permission_code) do nothing;

-- ---------------------------------------------------------------- vehicle list (fleet.manage)
create or replace function public.fleet_vehicle_list()
returns table (
  id uuid,
  plate_number text,
  vehicle_type text,
  make_model text,
  vehicle_year integer,
  payload_tons numeric,
  active boolean,
  owner_id uuid,
  owner_name text,
  driver_name text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.current_user_has_permission('fleet.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  return query
    select v.id, v.plate_number, v.vehicle_type, v.make_model, v.vehicle_year, v.payload_tons, v.active,
           o.id, o.full_name, d.full_name
      from public.vehicles v
      join public.vehicle_owners o on o.id = v.owner_id
      left join public.drivers d on d.vehicle_id = v.id
     order by v.plate_number;
end;
$$;

-- ---------------------------------------------------------------- truck owner list (fleet.manage)
create or replace function public.fleet_owner_list()
returns table (id uuid, full_name text, phone text, email text, tin text)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.current_user_has_permission('fleet.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  return query select o.id, o.full_name, o.phone, o.email, o.tin from public.vehicle_owners o order by o.full_name;
end;
$$;

-- ---------------------------------------------------------------- driver list for assignment (fleet.manage)
create or replace function public.fleet_driver_list()
returns table (id uuid, full_name text, phone text, document_number text, vehicle_id uuid)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.current_user_has_permission('fleet.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  return query select d.id, d.full_name, d.phone, d.document_number, d.vehicle_id from public.drivers d order by d.full_name;
end;
$$;

-- ---------------------------------------------------------------- add a vehicle for a truck owner
create or replace function public.fleet_vehicle_add(
  p_owner uuid,
  p_plate text,
  p_vehicle_type text,
  p_make_model text,
  p_vehicle_year integer,
  p_payload_tons numeric
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_plate text := upper(trim(coalesce(p_plate, '')));
  v_make text := trim(coalesce(p_make_model, ''));
  v_id uuid;
begin
  if v_actor is null or not public.current_user_has_permission('fleet.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  if not exists (select 1 from public.vehicle_owners o where o.id = p_owner) then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_plate !~ '^[A-Z0-9][A-Z0-9 -]{2,18}[A-Z0-9]$'
     or p_vehicle_type not in ('truck_5t', 'truck_10t', 'truck_15t', 'tipper', 'flatbed', 'trailer_40t', 'other')
     or char_length(v_make) not between 2 and 80
     or p_vehicle_year is null or p_vehicle_year not between 1980 and extract(year from now())::integer + 1
     or p_payload_tons is null or p_payload_tons not between 0.5 and 100 then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;
  if exists (select 1 from public.vehicles v where v.plate_number = v_plate) then
    raise exception 'VEHICLE_EXISTS' using errcode = '23505';
  end if;

  insert into public.vehicles (owner_id, plate_number, vehicle_type, make_model, vehicle_year, payload_tons)
  values (p_owner, v_plate, p_vehicle_type, v_make, p_vehicle_year, p_payload_tons)
  returning vehicles.id into v_id;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_actor, 'vehicle.add', 'vehicle', v_id::text, jsonb_build_object('plate', v_plate));
  return v_id;
end;
$$;

-- ---------------------------------------------------------------- edit a vehicle's details (not the owner or plate)
create or replace function public.fleet_vehicle_update(
  p_vehicle uuid,
  p_vehicle_type text,
  p_make_model text,
  p_vehicle_year integer,
  p_payload_tons numeric,
  p_active boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_make text := trim(coalesce(p_make_model, ''));
begin
  if v_actor is null or not public.current_user_has_permission('fleet.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  if not exists (select 1 from public.vehicles v where v.id = p_vehicle) then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;
  if p_vehicle_type not in ('truck_5t', 'truck_10t', 'truck_15t', 'tipper', 'flatbed', 'trailer_40t', 'other')
     or char_length(v_make) not between 2 and 80
     or p_vehicle_year is null or p_vehicle_year not between 1980 and extract(year from now())::integer + 1
     or p_payload_tons is null or p_payload_tons not between 0.5 and 100
     or p_active is null then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;

  update public.vehicles v
     set vehicle_type = p_vehicle_type, make_model = v_make, vehicle_year = p_vehicle_year,
         payload_tons = p_payload_tons, active = p_active
   where v.id = p_vehicle;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_actor, 'vehicle.update', 'vehicle', p_vehicle::text, jsonb_build_object('active', p_active));
end;
$$;

-- ---------------------------------------------------------------- assign a driver to a vehicle (or clear it)
create or replace function public.fleet_assign_driver(p_driver uuid, p_vehicle uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
begin
  if v_actor is null or not public.current_user_has_permission('fleet.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  if not exists (select 1 from public.drivers d where d.id = p_driver) then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;
  if p_vehicle is not null then
    if not exists (select 1 from public.vehicles v where v.id = p_vehicle and v.active) then
      raise exception 'NOT_FOUND' using errcode = 'P0002';
    end if;
    if exists (select 1 from public.drivers d where d.vehicle_id = p_vehicle and d.id <> p_driver) then
      raise exception 'VEHICLE_ASSIGNED' using errcode = '23505';
    end if;
  end if;

  update public.drivers d set vehicle_id = p_vehicle where d.id = p_driver;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_actor, 'driver.assign', 'driver', p_driver::text, jsonb_build_object('vehicle', p_vehicle));
end;
$$;

-- ---------------------------------------------------------------- function rights
revoke execute on function public.fleet_vehicle_list() from public, anon;
revoke execute on function public.fleet_owner_list() from public, anon;
revoke execute on function public.fleet_driver_list() from public, anon;
revoke execute on function public.fleet_vehicle_add(uuid, text, text, text, integer, numeric) from public, anon;
revoke execute on function public.fleet_vehicle_update(uuid, text, text, integer, numeric, boolean) from public, anon;
revoke execute on function public.fleet_assign_driver(uuid, uuid) from public, anon;

grant execute on function public.fleet_vehicle_list() to authenticated;
grant execute on function public.fleet_owner_list() to authenticated;
grant execute on function public.fleet_driver_list() to authenticated;
grant execute on function public.fleet_vehicle_add(uuid, text, text, text, integer, numeric) to authenticated;
grant execute on function public.fleet_vehicle_update(uuid, text, text, integer, numeric, boolean) to authenticated;
grant execute on function public.fleet_assign_driver(uuid, uuid) to authenticated;

-- -- CHECK: paste this query alone in the SQL Editor; it should return true
-- select
--   (select count(*) from public.role_permissions where role_code = 'super_admin' and permission_code = 'fleet.manage') = 1
--   and (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
--        where n.nspname = 'public' and p.proname like 'fleet\_%') = 6
--   as ok;
