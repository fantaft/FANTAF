"use server";
import { redirect } from "next/navigation";
import type { FormState } from "@/lib/form-state";
import { createSupabaseServerClient } from "@/lib/supabase/server";
import { parseEmail, parseText, parseUuid } from "@/lib/validation/input";

type Supabase = NonNullable<Awaited<ReturnType<typeof createSupabaseServerClient>>>;

// Step 1 of the Super Admin sign-in: email and password. Success sends the visitor back to the sign-in page,
// which then shows the authenticator code step (or the first-time setup).
export async function signInWithPassword(_previous: FormState, formData: FormData): Promise<FormState> {
  const email = parseEmail(formData.get("email"));
  const password = parseText(formData.get("password"), 8, 200);
  if (!email || !password) return { ok: false, code: "VALIDATION_FAILED" };
  const supabase = await createSupabaseServerClient();
  if (!supabase) return { ok: false, code: "INTERNAL" };

  const { error } = await supabase.auth.signInWithPassword({ email, password });
  if (error) return { ok: false, code: "SIGN_IN_FAILED" };
  redirect("/sign-in");
}

// Step 2: the 6-digit code from the authenticator app that is already set up.
export async function verifyAuthenticatorCode(_previous: FormState, formData: FormData): Promise<FormState> {
  const code = parseCode(formData.get("code"));
  if (!code) return { ok: false, code: "VALIDATION_FAILED" };
  const supabase = await createSupabaseServerClient();
  if (!supabase) return { ok: false, code: "INTERNAL" };

  const { data, error } = await supabase.auth.mfa.listFactors();
  if (error) return { ok: false, code: "SIGN_IN_FAILED" };
  const factor = data.totp.find((item) => item.status === "verified");
  if (!factor) redirect("/sign-in");
  return checkCode(supabase, factor.id, code);
}

// First-time step: the visitor types the first code from the new authenticator entry, which turns the set-up on.
export async function confirmAuthenticatorSetup(_previous: FormState, formData: FormData): Promise<FormState> {
  const factorId = parseUuid(formData.get("factorId"));
  const code = parseCode(formData.get("code"));
  if (!factorId || !code) return { ok: false, code: "VALIDATION_FAILED" };
  const supabase = await createSupabaseServerClient();
  if (!supabase) return { ok: false, code: "INTERNAL" };
  return checkCode(supabase, factorId, code);
}

async function checkCode(supabase: Supabase, factorId: string, code: string): Promise<FormState> {
  const { error } = await supabase.auth.mfa.challengeAndVerify({ factorId, code });
  if (error) return { ok: false, code: "MFA_CODE_INVALID" };
  redirect("/");
}

function parseCode(value: FormDataEntryValue | null): string | null {
  const code = parseText(value, 6, 6);
  return code && /^[0-9]{6}$/.test(code) ? code : null;
}
