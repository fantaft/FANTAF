"use server";
import { redirect } from "next/navigation";
import { appOrigin } from "@/lib/auth/app-origin";
import type { FormState } from "@/lib/form-state";
import { createSupabaseServerClient } from "@/lib/supabase/server";
import { parseEmail } from "@/lib/validation/input";

// Emails a one-time sign-in link. Supabase limits how often one address may ask.
export async function sendSignInLink(_previous: FormState, formData: FormData): Promise<FormState> {
  const email = parseEmail(formData.get("email"));
  if (!email) return { ok: false, code: "VALIDATION_FAILED" };
  const supabase = await createSupabaseServerClient();
  if (!supabase) return { ok: false, code: "INTERNAL" };

  const origin = await appOrigin();
  const { error } = await supabase.auth.signInWithOtp({
    email,
    // Sign-up is removed: only accounts created by FANTAF staff from an approved request can sign in.
    options: { emailRedirectTo: `${origin}/auth/callback`, shouldCreateUser: false },
  });
  if (error) return { ok: false, code: "SIGN_IN_FAILED" };
  return { ok: true };
}

export async function signOut(): Promise<void> {
  const supabase = await createSupabaseServerClient();
  if (supabase) await supabase.auth.signOut();
  redirect("/sign-in");
}
