import { AppError, errorCodeFromDatabaseMessage, type ErrorCode } from "@/lib/errors";
import type { Permission } from "@/lib/permissions";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export type CurrentUser = { id: string };

// The signed-in user, or null. The browser never tells us who it is: the session cookie is checked by Supabase.
export async function getCurrentUser(): Promise<CurrentUser | null> {
  const supabase = await createSupabaseServerClient();
  if (!supabase) return null;
  const { data, error } = await supabase.auth.getUser();
  if (error || !data.user) return null;
  return { id: data.user.id };
}

export type AccessResult = { ok: true; user: CurrentUser } | { ok: false; code: ErrorCode };

// The database decides (current_user_has_permission reads the roles and direct permissions).
// Fails closed: no session -> AUTH_REQUIRED; no permission -> PERMISSION_DENIED.
export async function checkPermission(permission: Permission): Promise<AccessResult> {
  const supabase = await createSupabaseServerClient();
  if (!supabase) return { ok: false, code: "AUTH_REQUIRED" };
  const { data: auth, error: authError } = await supabase.auth.getUser();
  if (authError || !auth.user) return { ok: false, code: "AUTH_REQUIRED" };

  const { data, error } = await supabase.rpc("current_user_has_permission", { p_permission: permission });
  if (error) return { ok: false, code: errorCodeFromDatabaseMessage(error.message) };
  if (data !== true) return { ok: false, code: "PERMISSION_DENIED" };
  return { ok: true, user: { id: auth.user.id } };
}

// For actions: throws an AppError the caller turns into a message.
export async function requirePermission(permission: Permission): Promise<CurrentUser> {
  const access = await checkPermission(permission);
  if (!access.ok) throw new AppError(access.code);
  return access.user;
}
