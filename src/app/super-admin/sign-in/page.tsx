import { redirect } from "next/navigation";
import { AdminSignIn, type AdminSignInStep } from "@/components/auth/admin-sign-in";
import { createSupabaseServerClient } from "@/lib/supabase/server";
import { supabaseEnv } from "@/lib/supabase/env";

// Never prerender: the step depends on the visitor's session.
export const dynamic = "force-dynamic";

// Decides which step the Super Admin sees: password, then the authenticator code, or the first-time set-up.
export default async function Page() {
  if (supabaseEnv() === null) return <AdminSignIn step="unavailable" />;

  let step: AdminSignInStep = { step: "password" };
  let signedIn = false;
  let alreadyVerified = false;

  try {
    const supabase = await createSupabaseServerClient();
    if (supabase) {
      const { data: userData } = await supabase.auth.getUser();
      signedIn = Boolean(userData.user);
      if (signedIn) {
        const { data: level } = await supabase.auth.mfa.getAuthenticatorAssuranceLevel();
        alreadyVerified = level?.currentLevel === "aal2";
        if (!alreadyVerified) {
          const { data: factors } = await supabase.auth.mfa.listFactors();
          if (factors?.totp.some((item) => item.status === "verified")) {
            step = { step: "code" };
          } else {
            // Clear half-finished set-ups, then start a fresh one with a new secret and QR code.
            for (const item of factors?.all ?? []) {
              if (item.factor_type === "totp" && item.status === "unverified") {
                await supabase.auth.mfa.unenroll({ factorId: item.id });
              }
            }
            const { data: enrolled, error } = await supabase.auth.mfa.enroll({
              factorType: "totp",
              friendlyName: "FANTAF Super Admin",
            });
            step = error || !enrolled
              ? { step: "setup-failed" }
              : { step: "setup", factorId: enrolled.id, qrCode: enrolled.totp.qr_code, secret: enrolled.totp.secret };
          }
        }
      }
    }
  } catch {
    // The database or auth service did not answer: show the password step; sign-in will report the failure.
    step = { step: "password" };
  }

  if (alreadyVerified) redirect("/");
  if (!signedIn) step = { step: "password" };
  return <AdminSignIn {...step} />;
}
