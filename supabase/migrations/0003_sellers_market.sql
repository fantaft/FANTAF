-- FANTAF migration 0003: sellers, loading points, products, commission, and the public market view.
-- Additive and re-runnable. Writes go only through the SQL functions below (PLAN section 12).

-- ---------------------------------------------------------------- auth: a profile for every new sign-up
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name)
  values (new.id, left(coalesce(new.raw_user_meta_data ->> 'full_name', ''), 120))
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------- platform settings (one row)
create table if not exists public.platform_settings (
  id smallint primary key default 1 check (id = 1),
  default_commission_pct numeric(5,2) not null default 10
    check (default_commission_pct >= 0 and default_commission_pct <= 100),
  updated_at timestamptz not null default now()
);
insert into public.platform_settings (id) values (1) on conflict (id) do nothing;

-- ---------------------------------------------------------------- sellers
create table if not exists public.sellers (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null unique references public.profiles (id) on delete cascade,
  business_name text not null check (char_length(business_name) between 2 and 120),
  tin text not null unique check (tin ~ '^[0-9]{10}$'),
  phone text not null check (phone ~ '^\+?[0-9][0-9 ]{7,17}$'),
  address text not null check (char_length(address) between 3 and 200),
  status text not null default 'pending' check (status in ('pending', 'verified', 'rejected', 'suspended')),
  commission_pct numeric(5,2) check (commission_pct is null or (commission_pct >= 0 and commission_pct <= 100)),
  payout_bank text,
  payout_account text,
  created_at timestamptz not null default now(),
  verified_at timestamptz,
  verified_by uuid references public.profiles (id) on delete set null
);

create table if not exists public.loading_points (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.sellers (id) on delete cascade,
  name text not null check (char_length(name) between 2 and 120),
  address text not null check (char_length(address) between 3 and 200),
  lat numeric(9,6) not null check (lat between -90 and 90),
  lng numeric(9,6) not null check (lng between -180 and 180),
  opens_at time not null,
  closes_at time not null check (closes_at > opens_at),
  daily_truck_limit integer not null check (daily_truck_limit > 0),
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.sellers (id) on delete cascade,
  name text not null check (char_length(name) between 2 and 120),
  category text not null check (category in ('cement', 'steel', 'aggregate', 'block', 'other')),
  unit text not null check (unit in ('bag', 'ton', 'm3', 'piece')),
  weight_per_unit_kg integer not null check (weight_per_unit_kg > 0),
  price_per_unit_santim bigint not null check (price_per_unit_santim > 0),
  minimum_order integer not null default 1 check (minimum_order >= 1),
  stock integer not null default 0 check (stock >= 0),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ---------------------------------------------------------------- security: table rights
alter table public.platform_settings enable row level security;
alter table public.sellers enable row level security;
alter table public.loading_points enable row level security;
alter table public.products enable row level security;

revoke all on public.platform_settings, public.sellers, public.loading_points, public.products from anon, authenticated;

-- Sellers: a seller sees their own row, but never the commission (column grant leaves it out).
grant select (id, profile_id, business_name, tin, phone, address, status, payout_bank, payout_account,
  created_at, verified_at) on public.sellers to authenticated;
drop policy if exists sellers_select_own on public.sellers;
create policy sellers_select_own on public.sellers for select to authenticated using (profile_id = auth.uid());

grant select on public.loading_points to authenticated;
drop policy if exists loading_points_select_own on public.loading_points;
create policy loading_points_select_own on public.loading_points for select to authenticated
  using (exists (select 1 from public.sellers s where s.id = loading_points.seller_id and s.profile_id = auth.uid()));

grant select on public.products to authenticated;
drop policy if exists products_select_own on public.products;
create policy products_select_own on public.products for select to authenticated
  using (exists (select 1 from public.sellers s where s.id = products.seller_id and s.profile_id = auth.uid()));

-- No direct insert, update or delete for browsers: every change goes through the functions below.
grant select, insert, update, delete on public.platform_settings, public.sellers, public.loading_points,
  public.products to service_role;

-- ---------------------------------------------------------------- public market view (no commission, no sellers' bank details)
create or replace view public.market_products as
select
  p.id,
  p.seller_id,
  s.business_name as seller_name,
  p.name,
  p.category,
  p.unit,
  p.weight_per_unit_kg,
  p.price_per_unit_santim,
  p.minimum_order,
  p.stock
from public.products p
join public.sellers s on s.id = p.seller_id
where p.active
  and s.status = 'verified'
  and p.stock > 0;

revoke all on public.market_products from public, anon, authenticated;
grant select on public.market_products to anon, authenticated;

-- ---------------------------------------------------------------- helpers
-- The signed-in seller's id, only when the seller is verified.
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

-- ---------------------------------------------------------------- seller functions
create or replace function public.seller_register(
  p_business_name text,
  p_tin text,
  p_phone text,
  p_address text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_id uuid;
begin
  if v_uid is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;
  if p_business_name is null or char_length(trim(p_business_name)) not between 2 and 120
     or p_tin is null or p_tin !~ '^[0-9]{10}$'
     or p_phone is null or p_phone !~ '^\+?[0-9][0-9 ]{7,17}$'
     or p_address is null or char_length(trim(p_address)) not between 3 and 200 then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;
  if exists (select 1 from public.sellers s where s.profile_id = v_uid) then
    raise exception 'SELLER_EXISTS' using errcode = '23505';
  end if;
  if exists (select 1 from public.sellers s where s.tin = p_tin) then
    raise exception 'TIN_TAKEN' using errcode = '23505';
  end if;

  insert into public.sellers (profile_id, business_name, tin, phone, address)
  values (v_uid, trim(p_business_name), p_tin, trim(p_phone), trim(p_address))
  returning id into v_id;

  insert into public.user_roles (user_id, role_code, granted_by)
  values (v_uid, 'seller', v_uid)
  on conflict (user_id, role_code) do nothing;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_uid, 'seller.register', 'seller', v_id::text, '{}'::jsonb);

  return v_id;
end;
$$;

create or replace function public.seller_save_product(
  p_id uuid,
  p_name text,
  p_category text,
  p_unit text,
  p_weight_per_unit_kg integer,
  p_price_per_unit_santim bigint,
  p_minimum_order integer,
  p_stock integer,
  p_active boolean
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_seller uuid := public.verified_seller_id();
  v_id uuid;
begin
  if p_name is null or char_length(trim(p_name)) not between 2 and 120
     or p_category not in ('cement', 'steel', 'aggregate', 'block', 'other')
     or p_unit not in ('bag', 'ton', 'm3', 'piece')
     or p_weight_per_unit_kg is null or p_weight_per_unit_kg <= 0
     or p_price_per_unit_santim is null or p_price_per_unit_santim <= 0
     or p_minimum_order is null or p_minimum_order < 1
     or p_stock is null or p_stock < 0
     or p_active is null then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;

  if p_id is null then
    insert into public.products (seller_id, name, category, unit, weight_per_unit_kg, price_per_unit_santim,
      minimum_order, stock, active)
    values (v_seller, trim(p_name), p_category, p_unit, p_weight_per_unit_kg, p_price_per_unit_santim,
      p_minimum_order, p_stock, p_active)
    returning id into v_id;
  else
    update public.products p
       set name = trim(p_name),
           category = p_category,
           unit = p_unit,
           weight_per_unit_kg = p_weight_per_unit_kg,
           price_per_unit_santim = p_price_per_unit_santim,
           minimum_order = p_minimum_order,
           stock = p_stock,
           active = p_active,
           updated_at = now()
     where p.id = p_id
       and p.seller_id = v_seller
    returning p.id into v_id;
    if v_id is null then
      raise exception 'NOT_FOUND' using errcode = 'P0002';
    end if;
  end if;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (auth.uid(), 'product.save', 'product', v_id::text,
    jsonb_build_object('price_per_unit_santim', p_price_per_unit_santim, 'stock', p_stock));

  return v_id;
end;
$$;

create or replace function public.seller_save_loading_point(
  p_id uuid,
  p_name text,
  p_address text,
  p_lat numeric,
  p_lng numeric,
  p_opens_at time,
  p_closes_at time,
  p_daily_truck_limit integer,
  p_active boolean
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_seller uuid := public.verified_seller_id();
  v_id uuid;
begin
  if p_name is null or char_length(trim(p_name)) not between 2 and 120
     or p_address is null or char_length(trim(p_address)) not between 3 and 200
     or p_opens_at is null or p_closes_at is null or p_closes_at <= p_opens_at
     or p_daily_truck_limit is null or p_daily_truck_limit <= 0
     or p_active is null then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;
  -- Every loading point is in Ethiopia (roughly 3.4-15.0 N, 33.0-48.0 E).
  if p_lat is null or p_lng is null
     or p_lat not between 3.4 and 15.0
     or p_lng not between 33.0 and 48.0 then
    raise exception 'COORDINATES_OUTSIDE_ETHIOPIA' using errcode = '22023';
  end if;

  if p_id is null then
    insert into public.loading_points (seller_id, name, address, lat, lng, opens_at, closes_at,
      daily_truck_limit, active)
    values (v_seller, trim(p_name), trim(p_address), p_lat, p_lng, p_opens_at, p_closes_at,
      p_daily_truck_limit, p_active)
    returning id into v_id;
  else
    update public.loading_points lp
       set name = trim(p_name),
           address = trim(p_address),
           lat = p_lat,
           lng = p_lng,
           opens_at = p_opens_at,
           closes_at = p_closes_at,
           daily_truck_limit = p_daily_truck_limit,
           active = p_active
     where lp.id = p_id
       and lp.seller_id = v_seller
    returning lp.id into v_id;
    if v_id is null then
      raise exception 'NOT_FOUND' using errcode = 'P0002';
    end if;
  end if;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (auth.uid(), 'loading_point.save', 'loading_point', v_id::text, '{}'::jsonb);

  return v_id;
end;
$$;

-- ---------------------------------------------------------------- staff functions (Super Admin screens)
create or replace function public.staff_list_sellers()
returns setof public.sellers
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.current_user_has_permission('sellers.verify') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  return query select s.* from public.sellers s order by s.created_at;
end;
$$;

create or replace function public.staff_set_seller_status(p_seller uuid, p_status text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_id uuid;
begin
  if v_actor is null or not public.current_user_has_permission('sellers.verify') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  if p_status not in ('verified', 'rejected', 'suspended') then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;

  update public.sellers s
     set status = p_status,
         verified_at = case when p_status = 'verified' then now() else s.verified_at end,
         verified_by = case when p_status = 'verified' then v_actor else s.verified_by end
   where s.id = p_seller
  returning s.id into v_id;
  if v_id is null then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_actor, 'seller.status', 'seller', p_seller::text, jsonb_build_object('status', p_status));
end;
$$;

create or replace function public.staff_set_seller_commission(p_seller uuid, p_commission_pct numeric)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_id uuid;
begin
  if v_actor is null or not public.current_user_has_permission('commissions.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  if p_commission_pct is not null and (p_commission_pct < 0 or p_commission_pct > 100) then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;

  update public.sellers s
     set commission_pct = p_commission_pct
   where s.id = p_seller
  returning s.id into v_id;
  if v_id is null then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_actor, 'commission.seller', 'seller', p_seller::text,
    jsonb_build_object('commission_pct', p_commission_pct));
end;
$$;

create or replace function public.staff_set_default_commission(p_commission_pct numeric)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
begin
  if v_actor is null or not public.current_user_has_permission('commissions.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  if p_commission_pct is null or p_commission_pct < 0 or p_commission_pct > 100 then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;

  update public.platform_settings ps
     set default_commission_pct = p_commission_pct,
         updated_at = now()
   where ps.id = 1;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_actor, 'commission.default', 'platform_settings', '1',
    jsonb_build_object('default_commission_pct', p_commission_pct));
end;
$$;

-- ---------------------------------------------------------------- function rights
revoke execute on function public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.verified_seller_id() from public, anon, authenticated;
revoke execute on function public.seller_register(text, text, text, text) from public, anon;
revoke execute on function public.seller_save_product(uuid, text, text, text, integer, bigint, integer, integer, boolean) from public, anon;
revoke execute on function public.seller_save_loading_point(uuid, text, text, numeric, numeric, time, time, integer, boolean) from public, anon;
revoke execute on function public.staff_list_sellers() from public, anon;
revoke execute on function public.staff_set_seller_status(uuid, text) from public, anon;
revoke execute on function public.staff_set_seller_commission(uuid, numeric) from public, anon;
revoke execute on function public.staff_set_default_commission(numeric) from public, anon;
grant execute on function public.seller_register(text, text, text, text) to authenticated;
grant execute on function public.seller_save_product(uuid, text, text, text, integer, bigint, integer, integer, boolean) to authenticated;
grant execute on function public.seller_save_loading_point(uuid, text, text, numeric, numeric, time, time, integer, boolean) to authenticated;
grant execute on function public.staff_list_sellers() to authenticated;
grant execute on function public.staff_set_seller_status(uuid, text) to authenticated;
grant execute on function public.staff_set_seller_commission(uuid, numeric) to authenticated;
grant execute on function public.staff_set_default_commission(numeric) to authenticated;

-- -- CHECK: paste this query alone in the SQL Editor; it should return true
-- select
--   (select count(*) from pg_trigger where tgname = 'on_auth_user_created') = 1
--   and (select bool_and(c.relrowsecurity) from pg_class c join pg_namespace n on n.oid = c.relnamespace
--        where n.nspname = 'public' and c.relname in ('sellers', 'loading_points', 'products', 'platform_settings'))
--   and (select default_commission_pct from public.platform_settings where id = 1) = 10
--   as ok;
