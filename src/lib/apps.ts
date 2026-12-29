import type { Permission } from "./permissions";

// The five addresses (PLAN.md section 3). `folder` is the folder under src/app that serves the address.
export const APPS = {
  customer: {
    folder: "customer",
    label: "FANTAF Customers",
    hostEnv: "CUSTOMER_HOST",
    devHost: "customer.localhost:3000",
    entryPermission: null,
  },
  seller: {
    folder: "seller",
    label: "FANTAF Sellers",
    hostEnv: "SELLER_HOST",
    devHost: "sellers.localhost:3000",
    entryPermission: "portal.seller",
  },
  driver: {
    folder: "driver",
    label: "FANTAF Drivers",
    hostEnv: "DRIVER_HOST",
    devHost: "driver.localhost:3000",
    entryPermission: "portal.driver",
  },
  staff: {
    folder: "staff",
    label: "FANTAF Ops",
    hostEnv: "STAFF_HOST",
    devHost: "ops.localhost:3000",
    entryPermission: "portal.staff",
  },
  "super-admin": {
    folder: "super-admin",
    label: "FANTAF Admin",
    hostEnv: "SUPER_ADMIN_HOST",
    devHost: "admin.localhost:3000",
    entryPermission: "portal.super_admin",
  },
} as const satisfies Record<string, AppDefinition>;

export type AppDefinition = {
  folder: string;
  label: string;
  hostEnv: string;
  devHost: string;
  entryPermission: Permission | null;
};

export type AppKey = keyof typeof APPS;

export const APP_KEYS = Object.keys(APPS) as AppKey[];

// First path segments that are internal folders. Visitors may not type them on any address.
export const INTERNAL_FOLDERS: readonly string[] = APP_KEYS.map((key) => APPS[key].folder);
