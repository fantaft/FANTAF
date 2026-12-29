import { describe, expect, it } from "vitest";
import { AppError } from "@/lib/errors";
import { requirePermission, userHasPermission, type CurrentUser } from "@/lib/auth-guard";

describe("requirePermission (Phase 1: nobody is signed in)", () => {
  it("refuses every request with AUTH_REQUIRED", async () => {
    await expect(requirePermission("portal.staff")).rejects.toMatchObject({ code: "AUTH_REQUIRED" });
    await expect(requirePermission("portal.super_admin")).rejects.toBeInstanceOf(AppError);
  });
});

describe("userHasPermission", () => {
  const seller: CurrentUser = { id: "00000000-0000-0000-0000-000000000001", roles: ["seller"], permissions: [] };

  it("allows a permission the user's roles grant", () => {
    expect(userHasPermission(seller, "portal.seller")).toBe(true);
  });

  it("allows a single feature permission granted directly", () => {
    expect(userHasPermission({ ...seller, permissions: ["sellers.verify"] }, "sellers.verify")).toBe(true);
  });

  it("refuses a permission the roles do not grant", () => {
    expect(userHasPermission(seller, "portal.staff")).toBe(false);
  });
});
