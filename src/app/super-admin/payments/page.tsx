import { AccessMessage } from "@/components/access-message";
import { ActionForm } from "@/components/form/action-form";
import { Field, inputClass } from "@/components/form/field";
import { confirmPayment, setBankDetails } from "@/lib/actions/staff";
import { checkPermission } from "@/lib/auth-guard";
import { loadBankDetails } from "@/lib/data/customer";
import { formatEtbFromSantim } from "@/lib/format";
import { formatDateOnly } from "@/lib/dates";
import { t, type MessageKey } from "@/lib/i18n";
import { callDatabaseFunction } from "@/lib/supabase/call";

// Never prerender: the answer depends on who is signed in.
export const dynamic = "force-dynamic";

type OpenOrder = {
  order_id: string;
  reference: string;
  company_name: string;
  seller_name: string;
  delivery_date: string;
  amount_santim: number;
  payment_status: string;
  customer_reference: string | null;
};

export default async function Page() {
  const access = await checkPermission("payments.verify");
  if (!access.ok) return <AccessMessage code={access.code} />;

  const [result, bank] = await Promise.all([
    callDatabaseFunction<OpenOrder[]>("staff_list_open_orders", {}),
    loadBankDetails(),
  ]);
  if (!result.ok) return <AccessMessage code={result.code} />;
  const orders = result.data ?? [];

  return (
    <div className="mx-auto max-w-5xl space-y-8">
      <section className="space-y-4 rounded-lg bg-white p-6 shadow-sm ring-1 ring-black/5">
        <h1 className="text-2xl font-bold text-charcoal">{t("admin.payments.title")}</h1>
        {orders.length === 0 && <p className="text-charcoal/70">{t("admin.payments.empty")}</p>}
        {orders.map((order) => (
          <div key={order.order_id} className="space-y-2 border-b border-charcoal/10 pb-4 last:border-0">
            <p className="font-semibold text-charcoal">
              {order.reference} · {t("admin.payments.company")}: {order.company_name} · {t("admin.payments.amount")}: {formatEtbFromSantim(order.amount_santim)}
            </p>
            <p className="text-sm text-charcoal/70">
              {order.seller_name} · {t("admin.payments.delivery")}: {formatDateOnly(order.delivery_date)} · {t(`payment.status.${order.payment_status}` as MessageKey)}
            </p>
            {order.customer_reference && (
              <p className="text-sm text-charcoal/70">{t("admin.payments.reference")}: {order.customer_reference}</p>
            )}
            <ActionForm action={confirmPayment} submitLabel={t("admin.payments.confirm")}>
              <input type="hidden" name="orderId" value={order.order_id} />
            </ActionForm>
          </div>
        ))}
      </section>

      <section className="rounded-lg bg-white p-6 shadow-sm ring-1 ring-black/5">
        <h2 className="text-xl font-bold text-charcoal">{t("admin.payments.bankTitle")}</h2>
        <div className="mt-4">
          <ActionForm action={setBankDetails} submitLabel={t("admin.payments.save")}>
            <Field label={t("admin.payments.bankName")}>
              <input name="bankName" required defaultValue={bank?.bank_name ?? ""} className={inputClass} />
            </Field>
            <Field label={t("admin.payments.accountNumber")}>
              <input name="accountNumber" required inputMode="numeric" defaultValue={bank?.bank_account_number ?? ""} className={inputClass} />
            </Field>
            <Field label={t("admin.payments.accountName")}>
              <input name="accountName" required defaultValue={bank?.bank_account_name ?? ""} className={inputClass} />
            </Field>
          </ActionForm>
        </div>
      </section>
    </div>
  );
}
