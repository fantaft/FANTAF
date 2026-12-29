import { createServerClient } from "@supabase/ssr";
import { NextResponse, type NextRequest } from "next/server";
import { supabaseEnv } from "./env";

// Keeps the sign-in alive: refreshes the session cookie on each visit. Returns the response to send on.
export async function refreshSession(request: NextRequest, response: NextResponse): Promise<NextResponse> {
  const env = supabaseEnv();
  if (!env) return response;

  let current = response;
  const supabase = createServerClient(env.url, env.key, {
    cookies: {
      getAll() {
        return request.cookies.getAll();
      },
      setAll(cookiesToSet) {
        for (const { name, value } of cookiesToSet) request.cookies.set(name, value);
        current = NextResponse.next({ request });
        for (const { name, value, options } of cookiesToSet) current.cookies.set(name, value, options);
      },
    },
  });

  try {
    await supabase.auth.getUser();
  } catch {
    // If Supabase cannot be reached, the visitor simply stays signed out.
  }
  return current;
}
