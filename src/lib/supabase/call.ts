import { errorCodeFromDatabaseMessage, type ErrorCode } from "@/lib/errors";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export type CallResult<T> = { ok: true; data: T } | { ok: false; code: ErrorCode };

// Calls a SQL function as the signed-in user. The function does its own checks and returns the error code on refusal.
export async function callDatabaseFunction<T>(name: string, args: Record<string, unknown>): Promise<CallResult<T>> {
  const supabase = await createSupabaseServerClient();
  if (!supabase) return { ok: false, code: "INTERNAL" };
  const { data, error } = await supabase.rpc(name, args);
  if (error) return { ok: false, code: errorCodeFromDatabaseMessage(error.message) };
  return { ok: true, data: data as T };
}
