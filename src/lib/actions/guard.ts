import { getCurrentUser, requirePermission } from "@/lib/auth-guard";
import { AppError } from "@/lib/errors";
import type { FormState } from "@/lib/form-state";
import type { Permission } from "@/lib/permissions";

// Runs a form action only for a signed-in user (or one holding the permission). Errors become codes, never stack traces.
export async function guarded(permission: Permission | null, work: () => Promise<FormState>): Promise<FormState> {
  try {
    if (permission) await requirePermission(permission);
    else if (!(await getCurrentUser())) return { ok: false, code: "AUTH_REQUIRED" };
    return await work();
  } catch (error) {
    if (error instanceof AppError) return { ok: false, code: error.code };
    return { ok: false, code: "INTERNAL" };
  }
}
