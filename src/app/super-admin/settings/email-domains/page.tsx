import { AccessMessage } from "@/components/access-message";
import { ActionForm } from "@/components/form/action-form";
import { Field, inputClass } from "@/components/form/field";
import { addEmailDomain, removeEmailDomain } from "@/lib/actions/admin-settings";
import { checkPermission } from "@/lib/auth-guard";
import { formatDate } from "@/lib/format";
import { t } from "@/lib/i18n";
import { callDatabaseFunction } from "@/lib/supabase/call";

// Never prerender: the answer depends on who is signed in.
export const dynamic = "force-dynamic";

type EmailDomain = { domain: string; added_at: string };

// Super Admin decides which email domains accounts may use (for example gmail.com).
export default async function Page() {
  const access = await checkPermission("email_domains.manage");
  if (!access.ok) return <AccessMessage code={access.code} />;

  const result = await callDatabaseFunction<EmailDomain[]>("email_domain_list", {});
  if (!result.ok) return <AccessMessage code={result.code} />;
  const domains = result.data ?? [];

  return (
    <div className="mx-auto max-w-3xl space-y-6">
      <section className="space-y-4 rounded-lg bg-white p-6 shadow-sm ring-1 ring-black/5">
        <h1 className="text-2xl font-bold text-charcoal">{t("domains.title")}</h1>
        <p className="text-charcoal/80">{t("domains.intro")}</p>
        <ActionForm action={addEmailDomain} submitLabel={t("domains.add")} successMessage="domains.added">
          <Field label={t("domains.domain")}>
            <input name="domain" required maxLength={254} placeholder="example.com" className={inputClass} />
          </Field>
        </ActionForm>
      </section>

      <section className="overflow-hidden rounded-lg bg-white shadow-sm ring-1 ring-black/5">
        {domains.length === 0 && <p className="p-6 text-charcoal/70">{t("domains.empty")}</p>}
        <ul className="divide-y divide-black/10">
          {domains.map((item) => (
            <li key={item.domain} className="flex flex-wrap items-center justify-between gap-4 px-6 py-4">
              <div>
                <p className="font-semibold text-charcoal">{item.domain}</p>
                <p className="text-sm text-charcoal/70">
                  {t("domains.addedOn")}: {formatDate(new Date(item.added_at))}
                </p>
              </div>
              <ActionForm action={removeEmailDomain} submitLabel={t("domains.remove")} successMessage="domains.removed">
                <input type="hidden" name="domain" value={item.domain} />
              </ActionForm>
            </li>
          ))}
        </ul>
      </section>
    </div>
  );
}
