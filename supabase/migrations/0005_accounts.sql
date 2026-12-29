-- FANTAF migration 0005: account requests, allowed email domains, vehicle owners, vehicles and drivers,
-- two-factor enforcement, and the end of public self-registration.
-- Additive and re-runnable. Writes go only through the SQL functions below (PLAN section 12).

-- ---------------------------------------------------------------- new permissions (Super Admin holds them all)
insert into public.permissions (code, description) values
  ('accounts.manage', 'Review account requests, reject them, and create accounts for approved requests'),
  ('email_domains.manage', 'Decide which email domains may be used for accounts')
on conflict (code) do nothing;

insert into public.role_permissions (role_code, permission_code)
select 'super_admin', p.code from public.permissions p
on conflict (role_code, permission_code) do nothing;

-- ---------------------------------------------------------------- company columns needed by approved requests
alter table public.companies alter column tin drop not null;
alter table public.companies add column if not exists customer_type text not null default 'company'
  check (customer_type in ('company', 'individual'));
alter table public.companies add column if not exists contact_name text
  check (contact_name is null or char_length(contact_name) between 2 and 120);
alter table public.sellers add column if not exists contact_name text
  check (contact_name is null or char_length(contact_name) between 2 and 120);

-- ---------------------------------------------------------------- allowed email domains
create table if not exists public.allowed_email_domains (
  domain text primary key check (domain ~ '^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$'),
  added_by uuid references public.profiles (id) on delete set null,
  added_at timestamptz not null default now()
);

insert into public.allowed_email_domains (domain) values
  ('gmail.com'), ('hotmail.com'), ('outlook.com'), ('yahoo.com'), ('live.com')
on conflict (domain) do nothing;

-- ---------------------------------------------------------------- account requests (filled in by the public)
create table if not exists public.account_requests (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('customer', 'seller', 'driver')),
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected', 'linked')),
  full_name text not null check (char_length(full_name) between 2 and 120),
  email text not null check (char_length(email) between 3 and 254),
  phone text not null check (phone ~ '^\+?[0-9][0-9 ]{7,17}$'),
  business_name text check (business_name is null or char_length(business_name) between 2 and 120),
  tin text check (tin is null or tin ~ '^[0-9]{10}$'),
  address text check (address is null or char_length(address) between 3 and 200),
  customer_type text check (customer_type is null or customer_type in ('company', 'individual')),
  driver_document_type text check (driver_document_type is null or driver_document_type in ('driving_licence', 'national_id', 'passport')),
  driver_document_number text check (driver_document_number is null or char_length(driver_document_number) between 4 and 30),
  owner_full_name text check (owner_full_name is null or char_length(owner_full_name) between 2 and 120),
  owner_phone text check (owner_phone is null or owner_phone ~ '^\+?[0-9][0-9 ]{7,17}$'),
  owner_email text check (owner_email is null or char_length(owner_email) between 3 and 254),
  owner_tin text check (owner_tin is null or owner_tin ~ '^[0-9]{10}$'),
  plate_number text check (plate_number is null or char_length(plate_number) between 4 and 20),
  vehicle_type text check (vehicle_type is null or vehicle_type in ('truck_5t', 'truck_10t', 'truck_15t', 'tipper', 'flatbed', 'trailer_40t', 'other')),
  vehicle_make_model text check (vehicle_make_model is null or char_length(vehicle_make_model) between 2 and 80),
  vehicle_year integer check (vehicle_year is null or vehicle_year between 1980 and 2100),
  payload_tons numeric(6,2) check (payload_tons is null or payload_tons between 0.5 and 100),
  reason text check (reason is null or char_length(reason) between 5 and 300),
  created_at timestamptz not null default now(),
  decided_by uuid references public.profiles (id) on delete set null,
  decided_at timestamptz,
  linked_profile_id uuid references public.profiles (id) on delete set null
);
create index if not exists account_requests_email_created_idx on public.account_requests (email, created_at);

-- ---------------------------------------------------------------- vehicle owners, vehicles and drivers
create table if not exists public.vehicle_owners (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid unique references public.profiles (id) on delete cascade,
  full_name text not null check (char_length(full_name) between 2 and 120),
  phone text not null,
  email text not null,
  tin text check (tin is null or tin ~ '^[0-9]{10}$'),
  created_at timestamptz not null default now()
);

create table if not exists public.vehicles (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.vehicle_owners (id) on delete cascade,
  plate_number text not null unique,
  vehicle_type text not null check (vehicle_type in ('truck_5t', 'truck_10t', 'truck_15t', 'tipper', 'flatbed', 'trailer_40t', 'other')),
  make_model text not null,
  vehicle_year integer not null check (vehicle_year between 1980 and 2100),
  payload_tons numeric(6,2) not null check (payload_tons between 0.5 and 100),
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.drivers (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid unique references public.profiles (id) on delete cascade,
  full_name text not null check (char_length(full_name) between 2 and 120),
  phone text not null,
  email text not null,
  document_type text not null check (document_type in ('driving_licence', 'national_id', 'passport')),
  document_number text not null check (char_length(document_number) between 4 and 30),
  vehicle_id uuid unique references public.vehicles (id) on delete set null,
  active boolean not null default true,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------- security: table rights
alter table public.allowed_email_domains enable row level security;
alter table public.account_requests enable row level security;
alter table public.vehicle_owners enable row level security;
alter table public.vehicles enable row level security;
alter table public.drivers enable row level security;

revoke all on public.allowed_email_domains, public.account_requests, public.vehicle_owners,
  public.vehicles, public.drivers from anon, authenticated;

-- A signed-in owner or driver sees their own rows only.
grant select on public.vehicle_owners, public.vehicles, public.drivers to authenticated;
drop policy if exists vehicle_owners_select_own on public.vehicle_owners;
create policy vehicle_owners_select_own on public.vehicle_owners for select to authenticated using (profile_id = auth.uid());
drop policy if exists vehicles_select_own on public.vehicles;
create policy vehicles_select_own on public.vehicles for select to authenticated
  using (exists (select 1 from public.vehicle_owners o where o.id = vehicles.owner_id and o.profile_id = auth.uid()));
drop policy if exists drivers_select_own on public.drivers;
create policy drivers_select_own on public.drivers for select to authenticated using (profile_id = auth.uid());

grant select, insert, update, delete on public.allowed_email_domains, public.account_requests, public.vehicle_owners,
  public.vehicles, public.drivers to service_role;

-- ---------------------------------------------------------------- two-factor rule
-- Every role except driver needs two-factor sign-in (aal2). A driver-only account does not.
create or replace function public.mfa_required_for_user(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.user_roles ur where ur.user_id = p_user and ur.role_code <> 'driver');
$$;

-- True when the caller's session passed the authenticator code, or the caller does not need one.
create or replace function public.mfa_ok()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select (auth.jwt() ->> 'aal') = 'aal2' or not public.mfa_required_for_user(auth.uid());
$$;

create or replace function public.current_user_has_permission(p_permission text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.mfa_ok() and (
    exists (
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
    )
  );
$$;

-- The seller and company helpers now refuse a session that has not passed the authenticator code.
create or replace function public.verified_seller_id()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_id uuid;
  v_status text;
begin
  if auth.uid() is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;
  if not public.mfa_ok() then
    raise exception 'MFA_REQUIRED' using errcode = '42501';
  end if;
  select s.id, s.status into v_id, v_status from public.sellers s where s.profile_id = auth.uid();
  if v_id is null then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_status <> 'verified' then
    raise exception 'SELLER_NOT_VERIFIED' using errcode = '42501';
  end if;
  return v_id;
end;
$$;

create or replace function public.verified_company_id()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_id uuid;
  v_status text;
begin
  if auth.uid() is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;
  if not public.mfa_ok() then
    raise exception 'MFA_REQUIRED' using errcode = '42501';
  end if;
  select c.id, c.status into v_id, v_status from public.companies c where c.profile_id = auth.uid();
  if v_id is null then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_status <> 'verified' then
    raise exception 'COMPANY_NOT_VERIFIED' using errcode = '42501';
  end if;
  return v_id;
end;
$$;

-- ---------------------------------------------------------------- public self-registration is removed
-- Accounts are now created by FANTAF staff from an approved request. Signed-in users can no longer register themselves.
revoke execute on function public.seller_register(text, text, text, text) from public, anon, authenticated;
revoke execute on function public.company_register(text, text, text, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- email domains (Super Admin decides)
create or replace function public.email_domain_list()
returns table (domain text, added_at timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.current_user_has_permission('email_domains.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  return query select d.domain, d.added_at from public.allowed_email_domains d order by d.domain;
end;
$$;

create or replace function public.email_domain_add(p_domain text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_domain text := lower(trim(coalesce(p_domain, '')));
begin
  if v_actor is null or not public.current_user_has_permission('email_domains.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  if v_domain !~ '^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$' then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;
  insert into public.allowed_email_domains (domain, added_by) values (v_domain, v_actor)
  on conflict (domain) do nothing;
  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_actor, 'email_domain.add', 'email_domain', v_domain, '{}'::jsonb);
end;
$$;

create or replace function public.email_domain_remove(p_domain text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_domain text := lower(trim(coalesce(p_domain, '')));
begin
  if v_actor is null or not public.current_user_has_permission('email_domains.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  delete from public.allowed_email_domains d where d.domain = v_domain;
  if not found then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;
  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_actor, 'email_domain.remove', 'email_domain', v_domain, '{}'::jsonb);
end;
$$;

-- ---------------------------------------------------------------- account requests
-- Submitted by a visitor (no sign-in). Validates every field and the email domain, and limits repeat requests.
create or replace function public.account_request_submit(p_kind text, p_payload jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_kind text := lower(trim(coalesce(p_kind, '')));
  v_email text := lower(trim(coalesce(p_payload ->> 'email', '')));
  v_domain text;
  v_full_name text := trim(coalesce(p_payload ->> 'full_name', ''));
  v_phone text := trim(coalesce(p_payload ->> 'phone', ''));
  v_id uuid;
  v_tin text := nullif(trim(coalesce(p_payload ->> 'tin', '')), '');
  v_business text := nullif(trim(coalesce(p_payload ->> 'business_name', '')), '');
  v_address text := nullif(trim(coalesce(p_payload ->> 'address', '')), '');
  v_customer_type text := nullif(trim(coalesce(p_payload ->> 'customer_type', '')), '');
  v_doc_type text := nullif(trim(coalesce(p_payload ->> 'driver_document_type', '')), '');
  v_doc_number text := nullif(trim(coalesce(p_payload ->> 'driver_document_number', '')), '');
  v_owner_name text := nullif(trim(coalesce(p_payload ->> 'owner_full_name', '')), '');
  v_owner_phone text := nullif(trim(coalesce(p_payload ->> 'owner_phone', '')), '');
  v_owner_email text := nullif(lower(trim(coalesce(p_payload ->> 'owner_email', ''))), '');
  v_owner_tin text := nullif(trim(coalesce(p_payload ->> 'owner_tin', '')), '');
  v_plate text := upper(nullif(trim(coalesce(p_payload ->> 'plate_number', '')), ''));
  v_vehicle_type text := nullif(trim(coalesce(p_payload ->> 'vehicle_type', '')), '');
  v_make text := nullif(trim(coalesce(p_payload ->> 'vehicle_make_model', '')), '');
  v_year integer;
  v_tons numeric;
  v_recent integer;
begin
  -- Email and domain
  if v_email !~ '^[^\s@]+@[^\s@]+\.[^\s@]+$' or char_length(v_email) > 254 then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;
  v_domain := split_part(v_email, '@', 2);
  if not exists (select 1 from public.allowed_email_domains d where d.domain = v_domain) then
    raise exception 'DOMAIN_NOT_ALLOWED' using errcode = '22023';
  end if;

  -- Repeat requests from one email: at most 3 in 24 hours
  select count(*) into v_recent from public.account_requests r
   where r.email = v_email and r.created_at > now() - interval '24 hours';
  if v_recent >= 3 then
    raise exception 'RATE_LIMITED' using errcode = '53400';
  end if;

  if char_length(v_full_name) not between 2 and 120 or v_phone !~ '^\+?[0-9][0-9 ]{7,17}$' then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;
  if v_kind not in ('customer', 'seller', 'driver') then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;

  if v_kind = 'seller' then
    if v_business is null or char_length(v_business) not between 2 and 120
       or v_tin is null or v_tin !~ '^[0-9]{10}$'
       or v_address is null or char_length(v_address) not between 3 and 200 then
      raise exception 'VALIDATION_FAILED' using errcode = '22023';
    end if;
  elsif v_kind = 'customer' then
    -- Customers are companies (business name and TIN required) or individuals building for themselves.
    if v_customer_type not in ('company', 'individual') or v_address is null or char_length(v_address) not between 3 and 200 then
      raise exception 'VALIDATION_FAILED' using errcode = '22023';
    end if;
    if v_customer_type = 'company' and (v_business is null or char_length(v_business) not between 2 and 120
       or v_tin is null or v_tin !~ '^[0-9]{10}$') then
      raise exception 'VALIDATION_FAILED' using errcode = '22023';
    end if;
  else
    -- Driver: driver's document, plus the truck owner's details and the vehicle's Ethiopian registration details.
    if v_doc_type not in ('driving_licence', 'national_id', 'passport') or v_doc_number is null
       or char_length(v_doc_number) not between 4 and 30 then
      raise exception 'VALIDATION_FAILED' using errcode = '22023';
    end if;
    if v_owner_name is null or char_length(v_owner_name) not between 2 and 120
       or v_owner_phone is null or v_owner_phone !~ '^\+?[0-9][0-9 ]{7,17}$'
       or v_owner_email is null or v_owner_email !~ '^[^\s@]+@[^\s@]+\.[^\s@]+$'
       or not exists (select 1 from public.allowed_email_domains d where d.domain = split_part(v_owner_email, '@', 2))
       or (v_owner_tin is not null and v_owner_tin !~ '^[0-9]{10}$') then
      raise exception 'VALIDATION_FAILED' using errcode = '22023';
    end if;
    -- Ethiopian plates are written like 3-A12345 or AA-12345; letters, digits, space and hyphen.
    if v_plate is null or v_plate !~ '^[A-Z0-9][A-Z0-9 -]{2,18}[A-Z0-9]$'
       or v_vehicle_type not in ('truck_5t', 'truck_10t', 'truck_15t', 'tipper', 'flatbed', 'trailer_40t', 'other')
       or v_make is null or char_length(v_make) not between 2 and 80 then
      raise exception 'VALIDATION_FAILED' using errcode = '22023';
    end if;
    begin
      v_year := (p_payload ->> 'vehicle_year')::integer;
      v_tons := (p_payload ->> 'payload_tons')::numeric;
    exception when others then
      raise exception 'VALIDATION_FAILED' using errcode = '22023';
    end;
    if v_year is null or v_year not between 1980 and extract(year from now())::integer + 1
       or v_tons is null or v_tons not between 0.5 and 100 then
      raise exception 'VALIDATION_FAILED' using errcode = '22023';
    end if;
  end if;

  insert into public.account_requests (kind, full_name, email, phone, business_name, tin, address, customer_type,
    driver_document_type, driver_document_number, owner_full_name, owner_phone, owner_email, owner_tin,
    plate_number, vehicle_type, vehicle_make_model, vehicle_year, payload_tons)
  values (v_kind, v_full_name, v_email, v_phone, v_business, v_tin, v_address,
    case when v_kind = 'customer' then v_customer_type end,
    v_doc_type, v_doc_number, v_owner_name, v_owner_phone, v_owner_email, v_owner_tin,
    v_plate, v_vehicle_type, v_make, v_year, v_tons)
  returning id into v_id;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (null, 'account_request.submit', 'account_request', v_id::text, jsonb_build_object('kind', v_kind));

  return v_id;
end;
$$;

create or replace function public.account_request_list(p_status text)
returns setof public.account_requests
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.current_user_has_permission('accounts.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  return query
    select r.* from public.account_requests r
     where p_status is null or r.status = p_status
     order by r.created_at desc;
end;
$$;

create or replace function public.account_request_approve(p_request uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_status text;
begin
  if v_actor is null or not public.current_user_has_permission('accounts.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  select r.status into v_status from public.account_requests r where r.id = p_request;
  if v_status is null then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_status <> 'pending' then
    raise exception 'REQUEST_NOT_PENDING' using errcode = '22023';
  end if;
  update public.account_requests r
     set status = 'approved', decided_by = v_actor, decided_at = now()
   where r.id = p_request;
  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_actor, 'account_request.approve', 'account_request', p_request::text, '{}'::jsonb);
end;
$$;

create or replace function public.account_request_reject(p_request uuid, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_status text;
begin
  if v_actor is null or not public.current_user_has_permission('accounts.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  if p_reason is null or char_length(trim(p_reason)) not between 5 and 300 then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;
  select r.status into v_status from public.account_requests r where r.id = p_request;
  if v_status is null then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_status <> 'pending' then
    raise exception 'REQUEST_NOT_PENDING' using errcode = '22023';
  end if;
  update public.account_requests r
     set status = 'rejected', reason = trim(p_reason), decided_by = v_actor, decided_at = now()
   where r.id = p_request;
  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_actor, 'account_request.reject', 'account_request', p_request::text, '{}'::jsonb);
end;
$$;

-- Called by the server after it has created the login accounts (service role only).
-- Creates the business or driver rows for the request, links them to the new accounts and gives the roles.
create or replace function public.account_request_link(p_request uuid, p_primary uuid, p_owner uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.account_requests;
  v_owner_id uuid;
  v_vehicle_id uuid;
begin
  select * into r from public.account_requests where id = p_request for update;
  if r.id is null then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;
  if r.status <> 'approved' then
    raise exception 'REQUEST_NOT_APPROVED' using errcode = '22023';
  end if;

  if r.kind = 'customer' then
    insert into public.companies (profile_id, name, tin, phone, address, customer_type, contact_name)
    values (p_primary, coalesce(r.business_name, r.full_name), r.tin, r.phone, r.address,
            coalesce(r.customer_type, 'individual'), r.full_name);
    insert into public.user_roles (user_id, role_code, granted_by) values (p_primary, 'customer', r.decided_by)
    on conflict (user_id, role_code) do nothing;
  elsif r.kind = 'seller' then
    insert into public.sellers (profile_id, business_name, tin, phone, address, contact_name)
    values (p_primary, r.business_name, r.tin, r.phone, r.address, r.full_name);
    insert into public.user_roles (user_id, role_code, granted_by) values (p_primary, 'seller', r.decided_by)
    on conflict (user_id, role_code) do nothing;
  else
    if exists (select 1 from public.vehicles v where v.plate_number = r.plate_number) then
      raise exception 'VEHICLE_EXISTS' using errcode = '23505';
    end if;
    insert into public.vehicle_owners (profile_id, full_name, phone, email, tin)
    values (p_owner, r.owner_full_name, r.owner_phone, r.owner_email, r.owner_tin)
    returning id into v_owner_id;
    insert into public.vehicles (owner_id, plate_number, vehicle_type, make_model, vehicle_year, payload_tons)
    values (v_owner_id, r.plate_number, r.vehicle_type, r.vehicle_make_model, r.vehicle_year, r.payload_tons)
    returning id into v_vehicle_id;
    insert into public.drivers (profile_id, full_name, phone, email, document_type, document_number, vehicle_id)
    values (p_primary, r.full_name, r.phone, r.email, r.driver_document_type, r.driver_document_number, v_vehicle_id);
    insert into public.user_roles (user_id, role_code, granted_by) values (p_primary, 'driver', r.decided_by)
    on conflict (user_id, role_code) do nothing;
    insert into public.user_roles (user_id, role_code, granted_by) values (p_owner, 'vehicle_owner', r.decided_by)
    on conflict (user_id, role_code) do nothing;
  end if;

  update public.account_requests set status = 'linked', linked_profile_id = p_primary where id = p_request;
  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (r.decided_by, 'account_request.link', 'account_request', p_request::text, jsonb_build_object('kind', r.kind));
end;
$$;

-- ---------------------------------------------------------------- function rights
revoke execute on function public.email_domain_list() from public, anon;
revoke execute on function public.email_domain_add(text) from public, anon;
revoke execute on function public.email_domain_remove(text) from public, anon;
revoke execute on function public.account_request_submit(text, jsonb) from public;
revoke execute on function public.account_request_list(text) from public, anon;
revoke execute on function public.account_request_approve(uuid) from public, anon;
revoke execute on function public.account_request_reject(uuid, text) from public, anon;
revoke execute on function public.account_request_link(uuid, uuid, uuid) from public, anon, authenticated;
revoke execute on function public.mfa_ok() from public, anon;
revoke execute on function public.mfa_required_for_user(uuid) from public, anon, authenticated;

grant execute on function public.account_request_submit(text, jsonb) to anon, authenticated;
grant execute on function public.email_domain_list() to authenticated;
grant execute on function public.email_domain_add(text) to authenticated;
grant execute on function public.email_domain_remove(text) to authenticated;
grant execute on function public.account_request_list(text) to authenticated;
grant execute on function public.account_request_approve(uuid) to authenticated;
grant execute on function public.account_request_reject(uuid, text) to authenticated;
grant execute on function public.account_request_link(uuid, uuid, uuid) to service_role;
grant execute on function public.mfa_ok() to authenticated;

-- -- CHECK: paste this query alone in the SQL Editor; it should return true
-- select
--   (select count(*) from public.allowed_email_domains) >= 5
--   and (select bool_and(c.relrowsecurity) from pg_class c join pg_namespace n on n.oid = c.relnamespace
--        where n.nspname = 'public' and c.relname in ('account_requests', 'allowed_email_domains', 'vehicles', 'drivers', 'vehicle_owners'))
--   and (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
--        where n.nspname = 'public' and p.proname in ('account_request_submit', 'account_request_link', 'email_domain_add')) = 3
--   as ok;
