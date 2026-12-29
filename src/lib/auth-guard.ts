import { AppError, type ErrorCode } from "@/lib/errors";
import { permissionsFor, type Permission, type RoleCode } from "@/lib/permissions";

export type CurrentUser = {
  id: string;
  roles: readonly RoleCode[];
  // Single feature permissions granted directly to this user (beyond their roles).
  permissions: readonly Permission[];
};

// Phase 1: sign-in does not exist yet, so nobody is signed in and every guarded page is refused.
// Phase 2 replaces this with the Supabase session and checks the database function
// public.current_user_has_permission (the source of truth), never a value sent by the browser.
export async function getCurrentUser(): Promise<CurrentUser | null> {
  return null;
}

export function userHasPermission(user: CurrentUser, permission: Permission): boolean {
  return permissionsFor(user.roles, user.permissions).has(permission);
}

// Fails closed: no user -> AUTH_REQUIRED; a user without the permission -> PERMISSION_DENIED.
export async function requirePermission(permission: Permission): Promise<CurrentUser> {
  const user = await getCurrentUser();
  if (!user) throw new AppError("AUTH_REQUIRED");
  if (!userHasPermission(user, permission)) throw new AppError("PERMISSION_DENIED");
  return user;
}

export type AccessResult = { ok: true; user: CurrentUser } | { ok: false; code: ErrorCode };

// For pages: returns the refusal instead of throwing, so the page can show the message and never build its content.
// Each guarded page must call this first and return early on refusal (Next sends a page's data even when a layout
// refuses to render it, so the check cannot live only in a layout).
export async function checkPermission(permission: Permission): Promise<AccessResult> {
  try {
    const user = await requirePermission(permission);
    return { ok: true, user };
  } catch (error) {
    if (error instanceof AppError) return { ok: false, code: error.code };
    throw error;
  }
}
