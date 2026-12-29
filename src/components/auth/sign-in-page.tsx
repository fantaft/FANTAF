import { sendSignInLink } from "@/lib/actions/session";
import { ActionForm } from "@/components/form/action-form";
import { Field, inputClass } from "@/components/form/field";
import { t } from "@/lib/i18n";
import { supabaseEnv } from "@/lib/supabase/env";

// Shared sign-in screen: the visitor types an email and gets a one-time link. No password is used.
export function SignInPage({ linkError }: { linkError: boolean }) {
  return (
    <section className="mx-auto max-w-md space-y-4 rounded-lg bg-white p-6 shadow-sm ring-1 ring-black/5">
      <h1 className="text-2xl font-bold text-charcoal">{t("auth.title")}</h1>
      {supabaseEnv() === null ? (
        <p className="text-charcoal/80">{t("auth.notConfigured")}</p>
      ) : (
        <>
          <p className="text-charcoal/80">{t("auth.intro")}</p>
          {linkError && <p role="alert" className="text-sm text-red-700">{t("errors.SIGN_IN_LINK_INVALID")}</p>}
          <ActionForm action={sendSignInLink} submitLabel={t("auth.sendLink")} successMessage="auth.linkSent">
            <Field label={t("auth.email")}>
              <input name="email" type="email" required autoComplete="email" className={inputClass} />
            </Field>
          </ActionForm>
        </>
      )}
    </section>
  );
}
