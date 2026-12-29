// Permission codes, one per feature. Format: "<area>.<action>", lower case, underscores allowed.
// The database seeds in supabase/migrations/0001_foundation.sql and 0002_feature_permissions.sql must match this file;
// supabase/db-tests check the database side.

export const PERMISSIONS = [
  // Entry to each address (a visitor must hold one of these to open the address)
  "portal.customer",
  "portal.seller",
  "portal.driver",
  "portal.fleet",
  "portal.staff",
  "portal.super_admin",

  // Super Admin: platform and access control
  "roles.manage", // grant and remove roles and single feature permissions
  "audit.read",
  "settings.manage",
  "staff.manage",

  // Super Admin: market, prices, money and verification
  "prices.manage", // transport prices and vehicle classes
  "commissions.manage",
  "sellers.verify",
  "sellers.manage",
  "customers.manage",
  "payments.verify",
  "settlements.manage",
  "disputes.manage",
  "fleet.verify",
  "drivers.manage",
  "content.manage", // help articles

  // Operations (staff and super admin)
  "orders.read",
  "orders.manage",
  "trips.read",
  "trips.dispatch",

  // Seller portal
  "seller_products.manage",
  "seller_orders.accept",
  "seller_loading.manage",
  "seller_staff.manage",
  "seller_statements.read",

  // Driver app
  "driver_jobs.accept",
  "driver_trips.update",
  "driver_pay.read",

  // Vehicle owner fleet view
  "fleet_vehicles.manage",
  "fleet_drivers.manage",
  "fleet_earnings.read",

  // Customer portal
  "customer_orders.place",
  "customer_orders.read",
  "customer_company.manage",
  "customer_invoices.read",

  // Accounts and admin settings (Super Admin)
  "accounts.manage",
  "email_domains.manage",
  "fleet.manage",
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

const SELLER: Permission[] = [
  "portal.seller",
  "seller_products.manage",
  "seller_orders.accept",
  "seller_loading.manage",
  "seller_staff.manage",
  "seller_statements.read",
];

export const ROLE_PERMISSIONS: Record<RoleCode, readonly Permission[]> = {
  // The Super Admin holds every permission; roles and feature permissions are managed here.
  super_admin: PERMISSIONS,
  staff: ["portal.staff", "orders.read", "trips.read", "audit.read"],
  dispatcher: ["portal.staff", "orders.read", "trips.read", "trips.dispatch"],
  seller: SELLER,
  driver: ["portal.driver", "driver_jobs.accept", "driver_trips.update", "driver_pay.read"],
  vehicle_owner: [
    "portal.driver",
    "portal.fleet",
    "fleet_vehicles.manage",
    "fleet_drivers.manage",
    "fleet_earnings.read",
  ],
  customer: [
    "portal.customer",
    "customer_orders.place",
    "customer_orders.read",
    "customer_company.manage",
    "customer_invoices.read",
  ],
};

// Everything a set of roles and single feature permissions allows.
export function permissionsFor(
  roles: readonly RoleCode[],
  direct: readonly Permission[] = [],
): Set<Permission> {
  const granted = new Set<Permission>(direct);
  for (const role of roles) {
    for (const permission of ROLE_PERMISSIONS[role]) granted.add(permission);
  }
  return granted;
}

export function permissionsForRoles(roles: readonly RoleCode[]): Set<Permission> {
  return permissionsFor(roles);
}
