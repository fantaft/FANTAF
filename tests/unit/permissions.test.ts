import { describe, expect, it } from "vitest";
import { PERMISSIONS, ROLE_PERMISSIONS, ROLES, permissionsFor, permissionsForRoles } from "@/lib/permissions";

describe("permission matrix", () => {
  it("gives the Super Admin every permission", () => {
    expect([...ROLE_PERMISSIONS.super_admin].sort()).toEqual([...PERMISSIONS].sort());
  });

  it("gives every feature exactly one permission code (no duplicates)", () => {
    expect(new Set(PERMISSIONS).size).toBe(PERMISSIONS.length);
    expect(PERMISSIONS.length).toBe(43);
  });

  it("keeps sellers, drivers and customers to their own portal and features", () => {
    expect(ROLE_PERMISSIONS.seller).toContain("portal.seller");
    expect(ROLE_PERMISSIONS.seller).not.toContain("portal.staff");
    expect(ROLE_PERMISSIONS.driver).toContain("portal.driver");
    expect(ROLE_PERMISSIONS.driver).not.toContain("trips.dispatch");
    expect(ROLE_PERMISSIONS.customer).toContain("customer_orders.place");
    expect(ROLE_PERMISSIONS.customer).not.toContain("seller_products.manage");
  });

  it("gives staff no money or price screens by default", () => {
    for (const forbidden of ["prices.manage", "commissions.manage", "settlements.manage", "settings.manage"] as const) {
      expect(ROLE_PERMISSIONS.staff).not.toContain(forbidden);
    }
  });

  it("lets vehicle owners drive and manage their fleet, but not staff screens", () => {
    expect(ROLE_PERMISSIONS.vehicle_owner).toContain("portal.fleet");
    expect(ROLE_PERMISSIONS.vehicle_owner).toContain("fleet_vehicles.manage");
    expect(ROLE_PERMISSIONS.vehicle_owner).not.toContain("portal.staff");
  });

  it("only gives roles.manage to the Super Admin", () => {
    for (const role of ROLES) {
      const has = ROLE_PERMISSIONS[role].includes("roles.manage");
      expect(has).toBe(role === "super_admin");
    }
  });

  it("combines roles without duplicates", () => {
    const granted = permissionsForRoles(["driver", "vehicle_owner"]);
    expect(granted.has("portal.driver")).toBe(true);
    expect(granted.has("portal.fleet")).toBe(true);
    expect(granted.size).toBe(new Set([...ROLE_PERMISSIONS.driver, ...ROLE_PERMISSIONS.vehicle_owner]).size);
  });

  it("adds single feature permissions granted directly to a user", () => {
    const granted = permissionsFor(["staff"], ["prices.manage"]);
    expect(granted.has("prices.manage")).toBe(true);
    expect(granted.has("settlements.manage")).toBe(false);
  });

  it("gives nothing for no roles", () => {
    expect(permissionsForRoles([]).size).toBe(0);
  });
});
