import { describe, expect, it } from "vitest";
import { PERMISSIONS, ROLE_PERMISSIONS, ROLES, permissionsForRoles } from "@/lib/permissions";

describe("permission matrix", () => {
  it("gives the Super Admin every permission", () => {
    expect([...ROLE_PERMISSIONS.super_admin].sort()).toEqual([...PERMISSIONS].sort());
  });

  it("keeps sellers, drivers and customers to their own portal", () => {
    expect(ROLE_PERMISSIONS.seller).toEqual(["portal.seller"]);
    expect(ROLE_PERMISSIONS.driver).toEqual(["portal.driver"]);
    expect(ROLE_PERMISSIONS.customer).toEqual(["portal.customer"]);
  });

  it("lets vehicle owners drive and see the fleet, but not staff screens", () => {
    expect([...ROLE_PERMISSIONS.vehicle_owner].sort()).toEqual(["portal.driver", "portal.fleet"]);
  });

  it("only gives roles.manage to the Super Admin", () => {
    for (const role of ROLES) {
      const has = ROLE_PERMISSIONS[role].includes("roles.manage");
      expect(has).toBe(role === "super_admin");
    }
  });

  it("combines roles without duplicates", () => {
    const granted = permissionsForRoles(["driver", "vehicle_owner"]);
    expect([...granted].sort()).toEqual(["portal.driver", "portal.fleet"]);
  });

  it("gives nothing for no roles", () => {
    expect(permissionsForRoles([]).size).toBe(0);
  });
});
