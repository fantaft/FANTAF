import { createClient } from "@supabase/supabase-js";
import { supabaseEnv } from "./env";

// Client for public reads only (the market view). It holds no session and cannot write.
export function createPublicSupabaseClient() {
  const env = supabaseEnv();
  if (!env) return null;
  return createClient(env.url, env.key, { auth: { persistSession: false, autoRefreshToken: false } });
}
