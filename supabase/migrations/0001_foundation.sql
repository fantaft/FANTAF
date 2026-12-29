-- FANTAF migration 0001: foundation (roles, permissions, profiles, audit log).
-- Re-runnable: every statement can run twice. Mirrors src/lib/permissions.ts.

-- ---------------------------------------------------------------- tables
create table if not exists public.roles (
  code text primary key check (code ~ '^[a-z_]+$'),
  label text not null,
  is_staff boolean not null default false
);

create table if not exists public.permissions (
  code text primary key check (code ~ '^[a-z_]+\.[a-z_]+$'),
  description text not null
);

create table if not exists public.role_permissions (
  role_code text not null references public.roles (code) on delete cascade,
  permission_code text not null references public.permissions (code) on delete cascade,
  primary key (role_code, permission_code)
);

create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text not null default '' check (char_length(full_name) <= 120),
  phone text,
  preferred_language text not null default 'en' check (preferred_language in ('en', 'am')),
  created_at timestamptz not null default now()
);

create table if not exists public.user_roles (
  user_id uuid not null references public.profiles (id) on delete cascade,
  role_code text not null references public.roles (code) on delete cascade,
  granted_by uuid references public.profiles (id) on delete set null,
  granted_at timestamptz not null default now(),
  primary key (user_id, role_code)
);

create table if not exists public.audit_log (
  id bigint generated always as identity primary key,
  actor_id uuid references public.profiles (id) on delete set null,
  action text not null,
  target_type text not null,
  target_id text not null,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------- reference data
insert into public.roles (code, label, is_staff) values
  ('super_admin', 'Super Admin', true),
  ('staff', 'FANTAF staff', true),
  ('dispatcher', 'Dispatcher', true),
  ('seller', 'Seller', false),
  ('driver', 'Driver', false),
  ('vehicle_owner', 'Vehicle owner', false),
  ('customer', 'Customer', false)
on conflict (code) do update set label = excluded.label, is_staff = excluded.is_staff;

insert into public.permissions (code, description) values
  ('portal.customer', 'Open the customer portal'),
  ('portal.seller', 'Open the seller portal'),
  ('portal.driver', 'Open the driver app'),
  ('portal.fleet', 'See the vehicle owner fleet view'),
  ('portal.staff', 'Open the staff operations portal'),
  ('portal.super_admin', 'Open the Super Admin portal'),
  ('roles.manage', 'Grant and remove roles'),
  ('audit.read', 'Read the audit log')
on conflict (code) do update set description = excluded.description;

insert into public.role_permissions (role_code, permission_code) values
  ('staff', 'portal.staff'),
  ('staff', 'audit.read'),
  ('dispatcher', 'portal.staff'),
  ('seller', 'portal.seller'),
  ('driver', 'portal.driver'),
  ('vehicle_owner', 'portal.driver'),
  ('vehicle_owner', 'portal.fleet'),
  ('customer', 'portal.customer')
on conflict (role_code, permission_code) do nothing;

-- The Super Admin holds every permission (also picks up any permission added later by a migration).
insert into public.role_permissions (role_code, permission_code)
select 'super_admin', p.code from public.permissions p
on conflict (role_code, permission_code) do nothing;

-- ---------------------------------------------------------------- functions
-- Is the signed-in user holding this permission? Used by the apps and by row policies.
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
  );
$$;

create or replace function public.grant_role(p_target uuid, p_role text)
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
  if not exists (select 1 from public.roles r where r.code = p_role) then
    raise exception 'ROLE_UNKNOWN' using errcode = '22023';
  end if;

  insert into public.user_roles (user_id, role_code, granted_by)
  values (p_target, p_role, v_actor)
  on conflict (user_id, role_code) do nothing;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_actor, 'role.grant', 'profile', p_target::text, jsonb_build_object('role', p_role));
end;
$$;

create or replace function public.revoke_role(p_target uuid, p_role text)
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

  delete from public.user_roles ur
  where ur.user_id = p_target
    and ur.role_code = p_role;

  insert into public.audit_log (actor_id, action, target_type, target_id, details)
  values (v_actor, 'role.revoke', 'profile', p_target::text, jsonb_build_object('role', p_role));
end;
$$;

-- ---------------------------------------------------------------- security
-- Supabase gives anon and authenticated full rights on new public tables by default: take them back, then add
-- only what is needed.
revoke all on public.roles, public.permissions, public.role_permissions, public.profiles,
  public.user_roles, public.audit_log from anon, authenticated;

alter table public.roles enable row level security;
alter table public.permissions enable row level security;
alter table public.role_permissions enable row level security;
alter table public.profiles enable row level security;
alter table public.user_roles enable row level security;
alter table public.audit_log enable row level security;

-- Reference lists: readable by signed-in users, not changeable from the browser.
grant select on public.roles, public.permissions, public.role_permissions to authenticated;
drop policy if exists roles_read on public.roles;
create policy roles_read on public.roles for select to authenticated using (true);
drop policy if exists permissions_read on public.permissions;
create policy permissions_read on public.permissions for select to authenticated using (true);
drop policy if exists role_permissions_read on public.role_permissions;
create policy role_permissions_read on public.role_permissions for select to authenticated using (true);

-- Profiles: a user sees and edits only their own row, and only the name, phone and language columns.
grant select on public.profiles to authenticated;
grant update (full_name, phone, preferred_language) on public.profiles to authenticated;
drop policy if exists profiles_select_own on public.profiles;
create policy profiles_select_own on public.profiles for select to authenticated using (id = auth.uid());
drop policy if exists profiles_update_own on public.profiles;
create policy profiles_update_own on public.profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

-- Roles held: a user may read their own roles. Only grant_role and revoke_role change them.
grant select on public.user_roles to authenticated;
drop policy if exists user_roles_select_own on public.user_roles;
create policy user_roles_select_own on public.user_roles for select to authenticated using (user_id = auth.uid());

-- Audit log: no policy and no grant for browsers. The staff apps read it with the secret key after checks.
-- (No policies on audit_log means nobody but the server can read it.)

-- Functions: only signed-in users may call them; anonymous visitors may not.
revoke execute on function public.current_user_has_permission(text) from public, anon;
revoke execute on function public.grant_role(uuid, text) from public, anon;
revoke execute on function public.revoke_role(uuid, text) from public, anon;
grant execute on function public.current_user_has_permission(text) to authenticated;
grant execute on function public.grant_role(uuid, text) to authenticated;
grant execute on function public.revoke_role(uuid, text) to authenticated;

-- The server's secret key (service_role) may read and write these tables after its own checks.
grant select, insert, update, delete on public.roles, public.permissions, public.role_permissions,
  public.profiles, public.user_roles, public.audit_log to service_role;
grant usage, select on sequence public.audit_log_id_seq to service_role;

-- -- CHECK: paste this query alone in the SQL Editor; it should return true
-- select
--   (select count(*) from public.roles) = 7
--   and (select count(*) from public.permissions) = 8
--   and (select count(*) from public.role_permissions where role_code = 'super_admin') = 8
--   and (select bool_and(c.relrowsecurity) from pg_class c join pg_namespace n on n.oid = c.relnamespace
--        where n.nspname = 'public'
--          and c.relname in ('roles', 'permissions', 'role_permissions', 'profiles', 'user_roles', 'audit_log'))
--   as ok;
