// Permission and role codes. The database seed in supabase/migrations/0001_foundation.sql must match this file;
// supabase/db-tests check the database side.

export const PERMISSIONS = [
  "portal.customer",
  "portal.seller",
  "portal.driver",
  "portal.fleet",
  "portal.staff",
  "portal.super_admin",
  "roles.manage",
  "audit.read",
] as const;
export type Permission = (typeof PERMISSIONS)[number];

export const ROLES = [
  "super_admin",
  "staff",
  "dispatcher",
  "seller",
  "driver",
  "vehicle_owner",
  "customer",
] as const;
export type RoleCode = (typeof ROLES)[number];

export const ROLE_PERMISSIONS: Record<RoleCode, readonly Permission[]> = {
  super_admin: PERMISSIONS,
  staff: ["portal.staff", "audit.read"],
  dispatcher: ["portal.staff"],
  seller: ["portal.seller"],
  driver: ["portal.driver"],
  vehicle_owner: ["portal.driver", "portal.fleet"],
  customer: ["portal.customer"],
};

export function permissionsForRoles(roles: readonly RoleCode[]): Set<Permission> {
  const granted = new Set<Permission>();
  for (const role of roles) {
    for (const permission of ROLE_PERMISSIONS[role]) granted.add(permission);
  }
  return granted;
}
