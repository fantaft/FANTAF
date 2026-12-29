import { AccessMessage } from "@/components/access-message";
import { OrdersSection } from "@/components/customer/customer-sections";
import { getCurrentUser } from "@/lib/auth-guard";
import { loadBankDetails, loadOwnOrders, loadOwnPayments } from "@/lib/data/customer";
import { t } from "@/lib/i18n";

// Never prerender: the answer depends on who is signed in.
export const dynamic = "force-dynamic";

export default async function Page() {
  const user = await getCurrentUser();
  if (!user) return <AccessMessage code="AUTH_REQUIRED" />;

  const [orders, payments, bank] = await Promise.all([loadOwnOrders(), loadOwnPayments(), loadBankDetails()]);
  return (
    <section className="mx-auto max-w-4xl space-y-6">
      <h1 className="text-2xl font-bold text-charcoal">{t("orders.title")}</h1>
      <OrdersSection orders={orders} payments={payments} bank={bank} />
    </section>
  );
}
