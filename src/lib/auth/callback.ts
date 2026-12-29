import { NextResponse, type NextRequest } from "next/server";
import { appOrigin } from "@/lib/auth/app-origin";
import { createSupabaseServerClient } from "@/lib/supabase/server";

// Finishes the emailed sign-in link: exchanges the one-time code for a session cookie.
export async function completeSignIn(request: NextRequest): Promise<NextResponse> {
  const origin = await appOrigin();
  const code = request.nextUrl.searchParams.get("code");
  const supabase = await createSupabaseServerClient();
  if (!code || !supabase) return NextResponse.redirect(new URL("/sign-in?error=link", origin));

  const { error } = await supabase.auth.exchangeCodeForSession(code);
  if (error) return NextResponse.redirect(new URL("/sign-in?error=link", origin));
  return NextResponse.redirect(new URL("/", origin));
}
