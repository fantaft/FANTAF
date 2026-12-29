import { AccessMessage } from "@/components/access-message";
import { ActionForm } from "@/components/form/action-form";
import { setCompanyStatus } from "@/lib/actions/staff";
import { checkPermission } from "@/lib/auth-guard";
import { t, type MessageKey } from "@/lib/i18n";
import { callDatabaseFunction } from "@/lib/supabase/call";

// Never prerender: the answer depends on who is signed in.
export const dynamic = "force-dynamic";

type AdminCompany = {
  id: string;
  name: string;
  tin: string;
  phone: string;
  address: string;
  status: "pending" | "verified" | "rejected" | "suspended";
};

const ACTIONS = [
  { status: "verified", label: "admin.sellers.verify" },
  { status: "rejected", label: "admin.sellers.reject" },
  { status: "suspended", label: "admin.sellers.suspend" },
] as const;

export default async function Page() {
  const access = await checkPermission("customers.manage");
  if (!access.ok) return <AccessMessage code={access.code} />;

  const result = await callDatabaseFunction<AdminCompany[]>("staff_list_companies", {});
  if (!result.ok) return <AccessMessage code={result.code} />;
  const companies = result.data ?? [];

  return (
    <div className="mx-auto max-w-5xl space-y-6">
      <h1 className="text-2xl font-bold text-charcoal">{t("admin.companies.title")}</h1>
      {companies.length === 0 && <p className="text-charcoal/70">{t("admin.companies.empty")}</p>}
      {companies.map((company) => (
        <article key={company.id} className="space-y-4 rounded-lg bg-white p-6 shadow-sm ring-1 ring-black/5">
          <div>
            <h2 className="text-lg font-bold text-charcoal">{company.name}</h2>
            <p className="text-sm text-charcoal/70">
              {t("admin.sellers.tin")}: {company.tin} · {t("admin.sellers.phone")}: {company.phone} · {company.address}
            </p>
            <p className="text-sm font-semibold text-charcoal">
              {t("admin.sellers.status")}: {t(`status.${company.status}` as MessageKey)}
            </p>
          </div>
          <div className="flex flex-wrap gap-3">
            {ACTIONS.filter((action) => action.status !== company.status).map((action) => (
              <ActionForm key={action.status} action={setCompanyStatus} submitLabel={t(action.label as MessageKey)}>
                <input type="hidden" name="companyId" value={company.id} />
                <input type="hidden" name="status" value={action.status} />
              </ActionForm>
            ))}
          </div>
        </article>
      ))}
    </div>
  );
}
