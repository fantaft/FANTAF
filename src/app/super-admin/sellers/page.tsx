import { AccessMessage } from "@/components/access-message";
import { ActionForm } from "@/components/form/action-form";
import { Field, inputClass } from "@/components/form/field";
import { setDefaultCommission, setSellerCommission, setSellerStatus } from "@/lib/actions/staff";
import { checkPermission } from "@/lib/auth-guard";
import { t, type MessageKey } from "@/lib/i18n";
import { callDatabaseFunction } from "@/lib/supabase/call";

// Never prerender: the answer depends on who is signed in.
export const dynamic = "force-dynamic";

type AdminSeller = {
  id: string;
  business_name: string;
  tin: string;
  phone: string;
  status: "pending" | "verified" | "rejected" | "suspended";
  commission_pct: number | null;
};

const ACTIONS = [
  { status: "verified", label: "admin.sellers.verify" },
  { status: "rejected", label: "admin.sellers.reject" },
  { status: "suspended", label: "admin.sellers.suspend" },
] as const;

export default async function Page() {
  const access = await checkPermission("sellers.verify");
  if (!access.ok) return <AccessMessage code={access.code} />;

  const result = await callDatabaseFunction<AdminSeller[]>("staff_list_sellers", {});
  if (!result.ok) return <AccessMessage code={result.code} />;
  const sellers = result.data ?? [];

  return (
    <div className="mx-auto max-w-5xl space-y-8">
      <section className="rounded-lg bg-white p-6 shadow-sm ring-1 ring-black/5">
        <h1 className="text-2xl font-bold text-charcoal">{t("admin.sellers.title")}</h1>
        <div className="mt-4">
          <ActionForm action={setDefaultCommission} submitLabel={t("admin.sellers.setDefault")}>
            <Field label={t("admin.sellers.defaultCommission")}>
              <input name="defaultPct" required inputMode="decimal" className={inputClass} />
            </Field>
          </ActionForm>
        </div>
      </section>

      <section className="space-y-4">
        {sellers.length === 0 && <p className="text-charcoal/70">{t("admin.sellers.empty")}</p>}
        {sellers.map((seller) => (
          <article key={seller.id} className="space-y-4 rounded-lg bg-white p-6 shadow-sm ring-1 ring-black/5">
            <div>
              <h2 className="text-lg font-bold text-charcoal">{seller.business_name}</h2>
              <p className="text-sm text-charcoal/70">
                {t("admin.sellers.tin")}: {seller.tin} · {t("admin.sellers.phone")}: {seller.phone}
              </p>
              <p className="text-sm font-semibold text-charcoal">
                {t("admin.sellers.status")}: {t(`status.${seller.status}` as MessageKey)} ·{" "}
                {t("admin.sellers.commission")}: {seller.commission_pct === null ? t("admin.sellers.usingDefault") : `${seller.commission_pct}%`}
              </p>
            </div>
            <div className="flex flex-wrap gap-3">
              {ACTIONS.filter((action) => action.status !== seller.status).map((action) => (
                <ActionForm key={action.status} action={setSellerStatus} submitLabel={t(action.label as MessageKey)}>
                  <input type="hidden" name="sellerId" value={seller.id} />
                  <input type="hidden" name="status" value={action.status} />
                </ActionForm>
              ))}
            </div>
            <ActionForm action={setSellerCommission} submitLabel={t("admin.sellers.setCommission")}>
              <input type="hidden" name="sellerId" value={seller.id} />
              <Field label={t("admin.sellers.commissionPct")}>
                <input name="commissionPct" required inputMode="decimal" className={inputClass} />
              </Field>
            </ActionForm>
          </article>
        ))}
      </section>
    </div>
  );
}
