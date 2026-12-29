import { describe, expect, it } from "vitest";
import { AppError } from "@/lib/errors";
import { requirePermission } from "@/lib/auth-guard";

// Unit tests run without Supabase settings, so nobody can be signed in here.
// The database-backed decisions are covered by supabase/db-tests and the live checks.
describe("requirePermission without Supabase settings", () => {
  it("refuses every request with AUTH_REQUIRED", async () => {
    await expect(requirePermission("portal.staff")).rejects.toMatchObject({ code: "AUTH_REQUIRED" });
    await expect(requirePermission("portal.super_admin")).rejects.toBeInstanceOf(AppError);
  });
});
