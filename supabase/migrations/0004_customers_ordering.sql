-- FANTAF migration 0004: customer companies, delivery sites, cart, orders and bank-transfer payments.
-- Additive and re-runnable. Writes go only through the SQL functions below (PLAN section 12).
-- Prices are taken from the products table at the moment the order is placed, never from the browser.

-- ---------------------------------------------------------------- bank details for bank transfer (set by Super Admin)
alter table public.platform_settings
  add column if not exists bank_name text,
  add column if not exists bank_account_number text,
  add column if not exists bank_account_name text;

-- ---------------------------------------------------------------- tables
create table if not exists public.companies (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null unique references public.profiles (id) on delete cascade,
  name text not null check (char_length(name) between 2 and 120),
  tin text not null unique check (tin ~ '^[0-9]{10}$'),
  phone text not null check (phone ~ '^\+?[0-9][0-9 ]{7,17}$'),
  address text not null check (char_length(address) between 3 and 200),
  status text not null default 'pending' check (status in ('pending', 'verified', 'rejected', 'suspended')),
  created_at timestamptz not null default now(),
  verified_at timestamptz,
  verified_by uuid references public.profiles (id) on delete set null
);

create table if not exists public.delivery_sites (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  name text not null check (char_length(name) between 2 and 120),
  address text not null check (char_length(address) between 3 and 200),
  lat numeric(9,6) not null check (lat between -90 and 90),
  lng numeric(9,6) not null check (lng between -180 and 180),
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.cart_items (
  company_id uuid not null references public.companies (id) on delete cascade,
  product_id uuid not null references public.products (id) on delete cascade,
  quantity integer not null check (quantity > 0),
  updated_at timestamptz not null default now(),
  primary key (company_id, product_id)
);

create sequence if not exists public.order_reference_seq;

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  reference text not null unique,
  company_id uuid not null references public.companies (id),
  seller_id uuid not null references public.sellers (id),
  seller_name text not null,
  delivery_site_id uuid not null references public.delivery_sites (id),
  delivery_site_name text not null,
  delivery_date date not null,
  status text not null default 'awaiting_payment' check (status in ('awaiting_payment', 'paid', 'cancelled')),
  subtotal_santim bigint not null check (subtotal_santim > 0),
  created_at timestamptz not null default now(),
  paid_at timestamptz,
  cancelled_at timestamptz
);

create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders (id) on delete cascade,
  product_id uuid references public.products (id) on delete set null,
  product_name text not null,
  unit text not null,
  unit_price_santim bigint not null check (unit_price_santim > 0),
  quantity integer not null check (quantity > 0),
  line_total_santim bigint not null check (line_total_santim > 0)
);

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null unique references public.orders (id) on delete cascade,
  method text not null default 'bank_transfer' check (method in ('bank_transfer')),
  amount_santim bigint not null check (amount_santim > 0),
  customer_reference text check (customer_reference is null or char_length(customer_reference) between 3 and 60),
  status text not null default 'awaiting' check (status in ('awaiting', 'reported', 'confirmed', 'cancelled')),
  reported_at timestamptz,
  confirmed_at timestamptz,
  confirmed_by uuid references public.profiles (id) on delete set null
);

-- ---------------------------------------------------------------- security: table rights
alter table public.companies enable row level security;
alter table public.delivery_sites enable row level security;
alter table public.cart_items enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.payments enable row level security;

revoke all on public.companies, public.delivery_sites, public.cart_items, public.orders,
  public.order_items, public.payments from anon, authenticated;

grant select on public.companies, public.delivery_sites, public.cart_items, public.orders,
  public.order_items, public.payments to authenticated;

drop policy if exists companies_select_own on public.companies;
create policy companies_select_own on public.companies for select to authenticated using (profile_id = auth.uid());

drop policy if exists delivery_sites_select_own on public.delivery_sites;
create policy delivery_sites_select_own on public.delivery_sites for select to authenticated
  using (exists (select 1 from public.companies c where c.id = delivery_sites.company_id and c.profile_id = auth.uid()));

drop policy if exists cart_items_select_own on public.cart_items;
create policy cart_items_select_own on public.cart_items for select to authenticated
  using (exists (select 1 from public.companies c where c.id = cart_items.company_id and c.profile_id = auth.uid()));

drop policy if exists orders_select_own on public.orders;
create policy orders_select_own on public.orders for select to authenticated
  using (exists (select 1 from public.companies c where c.id = orders.company_id and c.profile_id = auth.uid()));

drop policy if exists order_items_select_own on public.order_items;
create policy order_items_select_own on public.order_items for select to authenticated
  using (exists (select 1 from public.orders o join public.companies c on c.id = o.company_id
                 where o.id = order_items.order_id and c.profile_id = auth.uid()));

drop policy if exists payments_select_own on public.payments;
create policy payments_select_own on public.payments for select to authenticated
  using (exists (select 1 from public.orders o join public.companies c on c.id = o.company_id
                 where o.id = payments.order_id and c.profile_id = auth.uid()));

grant select, insert, update, delete on public.companies, public.delivery_sites, public.cart_items, public.orders,
  public.order_items, public.payments to service_role;

-- ---------------------------------------------------------------- helper: the signed-in company, only when verified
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

-- ---------------------------------------------------------------- company functions
create or replace function public.company_register(
  p_name text,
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
  if p_name is null or char_length(trim(p_name)) not between 2 and 120
     or p_tin is null or p_tin !~ '^[0-9]{10}$'
     or p_phone is null or p_phone !~ '^\+?[0-9][0-9 ]{7,17}$'
     or p_address is null or char_length(trim(p_address)) not between 3 and 200 then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;
  if exists (select 1 from public.companies c where c.profile_id = v_uid) then
    raise exception 'COMPANY_EXISTS' using errcode = '23505';
  end if;
  if exists (select 1 from public.companies c where c.tin = p_tin) then
    raise exception 'TIN_TAKEN' using errcode = '23505';
  end if;

  insert into public.companies (profile_id, name, tin, phone, address)
  values (v_uid, trim(p_name), p_tin, trim(p_phone), trim(p_address))
  returning id into v_id;

  insert into public.user_roles (user_id, role_code, granted_by)
  values (v_uid, 'customer', v_uid)
  on conflict (user_id, role_code) do nothing;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_uid, 'company.register', 'company', v_id::text, '{}'::jsonb);

  return v_id;
end;
$$;

create or replace function public.company_add_site(
  p_name text,
  p_address text,
  p_lat numeric,
  p_lng numeric
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company uuid := public.verified_company_id();
  v_id uuid;
begin
  if p_name is null or char_length(trim(p_name)) not between 2 and 120
     or p_address is null or char_length(trim(p_address)) not between 3 and 200 then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;
  if p_lat is null or p_lng is null or p_lat not between 3.4 and 15.0 or p_lng not between 33.0 and 48.0 then
    raise exception 'COORDINATES_OUTSIDE_ETHIOPIA' using errcode = '22023';
  end if;

  insert into public.delivery_sites (company_id, name, address, lat, lng)
  values (v_company, trim(p_name), trim(p_address), p_lat, p_lng)
  returning id into v_id;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (auth.uid(), 'delivery_site.add', 'delivery_site', v_id::text, '{}'::jsonb);

  return v_id;
end;
$$;

-- ---------------------------------------------------------------- cart
-- Sets the quantity of one product in the cart (0 removes it). One seller per order.
create or replace function public.cart_set_item(p_product uuid, p_quantity integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company uuid := public.verified_company_id();
  v_seller uuid;
  v_min integer;
  v_stock integer;
  v_active boolean;
  v_seller_status text;
begin
  if p_quantity is null or p_quantity < 0 then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;

  -- Removing a line always works, even when the product has left the market.
  if p_quantity = 0 then
    delete from public.cart_items ci where ci.company_id = v_company and ci.product_id = p_product;
    return;
  end if;

  select p.seller_id, p.minimum_order, p.stock, p.active, s.status
    into v_seller, v_min, v_stock, v_active, v_seller_status
    from public.products p join public.sellers s on s.id = p.seller_id
   where p.id = p_product;
  if v_seller is null or not v_active or v_seller_status <> 'verified' or v_stock <= 0 then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;

  if p_quantity < v_min or p_quantity > v_stock then
    raise exception 'QUANTITY_OUT_OF_RANGE' using errcode = '22023';
  end if;

  if exists (select 1 from public.cart_items ci join public.products cp on cp.id = ci.product_id
              where ci.company_id = v_company and cp.seller_id <> v_seller) then
    raise exception 'ONE_SELLER_PER_ORDER' using errcode = '22023';
  end if;

  insert into public.cart_items (company_id, product_id, quantity)
  values (v_company, p_product, p_quantity)
  on conflict (company_id, product_id) do update
    set quantity = excluded.quantity, updated_at = now();
end;
$$;

create or replace function public.cart_clear()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company uuid := public.verified_company_id();
begin
  delete from public.cart_items ci where ci.company_id = v_company;
end;
$$;

-- ---------------------------------------------------------------- ordering
-- Places an order from the cart: re-checks stock and price under a row lock, reserves stock,
-- stores price snapshots and opens a bank-transfer payment. Returns the order id.
create or replace function public.order_place(p_site uuid, p_delivery_date date)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company uuid := public.verified_company_id();
  v_today date := (now() at time zone 'Africa/Addis_Ababa')::date;
  v_site_name text;
  v_site_active boolean;
  v_count integer;
  v_sellers integer;
  v_seller uuid;
  v_seller_name text;
  v_total bigint := 0;
  v_order uuid;
  v_ref text;
  r record;
begin
  select ds.name, ds.active into v_site_name, v_site_active
    from public.delivery_sites ds where ds.id = p_site and ds.company_id = v_company;
  if v_site_name is null or not v_site_active then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;
  if p_delivery_date is null or p_delivery_date <= v_today or p_delivery_date > v_today + 60 then
    raise exception 'DELIVERY_DATE_INVALID' using errcode = '22023';
  end if;

  select count(*), count(distinct p.seller_id) into v_count, v_sellers
    from public.cart_items ci join public.products p on p.id = ci.product_id
   where ci.company_id = v_company;
  if v_count = 0 then
    raise exception 'CART_EMPTY' using errcode = '22023';
  end if;
  if v_sellers > 1 then
    raise exception 'ONE_SELLER_PER_ORDER' using errcode = '22023';
  end if;

  -- Re-check every line now, locking the product rows so two orders cannot take the same stock.
  for r in
    select ci.quantity, p.id as product_id, p.name, p.unit, p.price_per_unit_santim, p.minimum_order,
           p.stock, p.active, p.seller_id, s.status as seller_status
      from public.cart_items ci
      join public.products p on p.id = ci.product_id
      join public.sellers s on s.id = p.seller_id
     where ci.company_id = v_company
     order by p.name
     for update of p
  loop
    if not r.active or r.seller_status <> 'verified' or r.stock < r.quantity then
      raise exception 'OUT_OF_STOCK' using errcode = '22023';
    end if;
    if r.quantity < r.minimum_order then
      raise exception 'QUANTITY_OUT_OF_RANGE' using errcode = '22023';
    end if;
    v_total := v_total + r.quantity * r.price_per_unit_santim;
    v_seller := r.seller_id;
  end loop;

  select s.business_name into v_seller_name from public.sellers s where s.id = v_seller;
  v_ref := 'FTF-' || to_char(now() at time zone 'Africa/Addis_Ababa', 'YYMM') || '-'
           || lpad(nextval('public.order_reference_seq')::text, 5, '0');

  insert into public.orders (reference, company_id, seller_id, seller_name, delivery_site_id, delivery_site_name,
    delivery_date, subtotal_santim)
  values (v_ref, v_company, v_seller, v_seller_name, p_site, v_site_name, p_delivery_date, v_total)
  returning id into v_order;

  insert into public.order_items (order_id, product_id, product_name, unit, unit_price_santim, quantity, line_total_santim)
  select v_order, p.id, p.name, p.unit, p.price_per_unit_santim, ci.quantity, p.price_per_unit_santim * ci.quantity
    from public.cart_items ci join public.products p on p.id = ci.product_id
   where ci.company_id = v_company;

  update public.products p
     set stock = p.stock - ci.quantity, updated_at = now()
    from public.cart_items ci
   where ci.company_id = v_company and ci.product_id = p.id;

  insert into public.payments (order_id, amount_santim) values (v_order, v_total);

  delete from public.cart_items ci where ci.company_id = v_company;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (auth.uid(), 'order.place', 'order', v_order::text, jsonb_build_object('subtotal_santim', v_total));

  return v_order;
end;
$$;

-- The customer cancels an order that is still awaiting payment; the reserved stock goes back.
create or replace function public.order_cancel(p_order uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company uuid := public.verified_company_id();
  v_status text;
begin
  select o.status into v_status from public.orders o where o.id = p_order and o.company_id = v_company;
  if v_status is null then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_status <> 'awaiting_payment' then
    raise exception 'ORDER_NOT_CANCELLABLE' using errcode = '22023';
  end if;

  update public.products p
     set stock = p.stock + oi.quantity, updated_at = now()
    from public.order_items oi
   where oi.order_id = p_order and oi.product_id = p.id;

  update public.orders o set status = 'cancelled', cancelled_at = now() where o.id = p_order;
  update public.payments pay set status = 'cancelled' where pay.order_id = p_order;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (auth.uid(), 'order.cancel', 'order', p_order::text, '{}'::jsonb);
end;
$$;

-- The customer says which bank transfer reference they paid with.
create or replace function public.order_report_payment(p_order uuid, p_reference text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company uuid := public.verified_company_id();
  v_status text;
begin
  select o.status into v_status from public.orders o where o.id = p_order and o.company_id = v_company;
  if v_status is null then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_status <> 'awaiting_payment' then
    raise exception 'ORDER_NOT_PAYABLE' using errcode = '22023';
  end if;
  if p_reference is null or char_length(trim(p_reference)) not between 3 and 60 then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;

  update public.payments pay
     set customer_reference = trim(p_reference), status = 'reported', reported_at = now()
   where pay.order_id = p_order and pay.status in ('awaiting', 'reported');

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (auth.uid(), 'payment.report', 'order', p_order::text, '{}'::jsonb);
end;
$$;

-- Bank details shown to a signed-in customer for bank transfer.
create or replace function public.payment_instructions()
returns table (bank_name text, bank_account_number text, bank_account_name text)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;
  return query select ps.bank_name, ps.bank_account_number, ps.bank_account_name
                 from public.platform_settings ps where ps.id = 1;
end;
$$;

-- ---------------------------------------------------------------- staff functions (Super Admin screens)
create or replace function public.staff_list_companies()
returns setof public.companies
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.current_user_has_permission('customers.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  return query select c.* from public.companies c order by c.created_at;
end;
$$;

create or replace function public.staff_set_company_status(p_company uuid, p_status text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_id uuid;
begin
  if v_actor is null or not public.current_user_has_permission('customers.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  if p_status not in ('pending', 'verified', 'rejected', 'suspended') then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;

  update public.companies c
     set status = p_status,
         verified_at = case when p_status = 'verified' then now() else c.verified_at end,
         verified_by = case when p_status = 'verified' then v_actor else c.verified_by end
   where c.id = p_company
  returning c.id into v_id;
  if v_id is null then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_actor, 'company.status', 'company', p_company::text, jsonb_build_object('status', p_status));
end;
$$;

-- Orders waiting for a bank transfer to be confirmed.
create or replace function public.staff_list_open_orders()
returns table (order_id uuid, reference text, company_name text, seller_name text, delivery_date date,
  amount_santim bigint, payment_status text, customer_reference text)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.current_user_has_permission('payments.verify') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  return query
    select o.id, o.reference, c.name, o.seller_name, o.delivery_date, pay.amount_santim, pay.status,
           pay.customer_reference
      from public.orders o
      join public.companies c on c.id = o.company_id
      join public.payments pay on pay.order_id = o.id
     where o.status = 'awaiting_payment'
     order by o.created_at;
end;
$$;

-- Confirms that the bank transfer arrived: the order becomes paid.
create or replace function public.staff_confirm_payment(p_order uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_status text;
begin
  if v_actor is null or not public.current_user_has_permission('payments.verify') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  select o.status into v_status from public.orders o where o.id = p_order;
  if v_status is null then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_status <> 'awaiting_payment' then
    raise exception 'ORDER_NOT_CONFIRMABLE' using errcode = '22023';
  end if;

  update public.orders o set status = 'paid', paid_at = now() where o.id = p_order;
  update public.payments pay
     set status = 'confirmed', confirmed_at = now(), confirmed_by = v_actor
   where pay.order_id = p_order;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_actor, 'payment.confirm', 'order', p_order::text, '{}'::jsonb);
end;
$$;

-- Bank details for bank transfer (Super Admin).
create or replace function public.staff_set_bank_details(p_name text, p_account_number text, p_account_name text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
begin
  if v_actor is null or not public.current_user_has_permission('settings.manage') then
    raise exception 'PERMISSION_DENIED' using errcode = '42501';
  end if;
  if p_name is null or char_length(trim(p_name)) not between 2 and 120
     or p_account_number is null or p_account_number !~ '^[0-9]{5,30}$'
     or p_account_name is null or char_length(trim(p_account_name)) not between 2 and 120 then
    raise exception 'VALIDATION_FAILED' using errcode = '22023';
  end if;

  update public.platform_settings ps
     set bank_name = trim(p_name),
         bank_account_number = p_account_number,
         bank_account_name = trim(p_account_name),
         updated_at = now()
   where ps.id = 1;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_actor, 'settings.bank', 'platform_settings', '1', '{}'::jsonb);
end;
$$;

-- ---------------------------------------------------------------- function rights
revoke execute on function public.verified_company_id() from public, anon, authenticated;
revoke execute on function public.company_register(text, text, text, text) from public, anon;
revoke execute on function public.company_add_site(text, text, numeric, numeric) from public, anon;
revoke execute on function public.cart_set_item(uuid, integer) from public, anon;
revoke execute on function public.cart_clear() from public, anon;
revoke execute on function public.order_place(uuid, date) from public, anon;
revoke execute on function public.order_cancel(uuid) from public, anon;
revoke execute on function public.order_report_payment(uuid, text) from public, anon;
revoke execute on function public.payment_instructions() from public, anon;
revoke execute on function public.staff_list_companies() from public, anon;
revoke execute on function public.staff_set_company_status(uuid, text) from public, anon;
revoke execute on function public.staff_list_open_orders() from public, anon;
revoke execute on function public.staff_confirm_payment(uuid) from public, anon;
revoke execute on function public.staff_set_bank_details(text, text, text) from public, anon;

grant execute on function public.company_register(text, text, text, text) to authenticated;
grant execute on function public.company_add_site(text, text, numeric, numeric) to authenticated;
grant execute on function public.cart_set_item(uuid, integer) to authenticated;
grant execute on function public.cart_clear() to authenticated;
grant execute on function public.order_place(uuid, date) to authenticated;
grant execute on function public.order_cancel(uuid) to authenticated;
grant execute on function public.order_report_payment(uuid, text) to authenticated;
grant execute on function public.payment_instructions() to authenticated;
grant execute on function public.staff_list_companies() to authenticated;
grant execute on function public.staff_set_company_status(uuid, text) to authenticated;
grant execute on function public.staff_list_open_orders() to authenticated;
grant execute on function public.staff_confirm_payment(uuid) to authenticated;
grant execute on function public.staff_set_bank_details(text, text, text) to authenticated;

-- -- CHECK: paste this query alone in the SQL Editor; it should return true
-- select
--   (select bool_and(c.relrowsecurity) from pg_class c join pg_namespace n on n.oid = c.relnamespace
--    where n.nspname = 'public' and c.relname in ('companies', 'delivery_sites', 'cart_items', 'orders', 'order_items', 'payments'))
--   and (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
--        where n.nspname = 'public' and p.proname in ('order_place', 'cart_set_item', 'staff_confirm_payment')) = 3
--   as ok;
