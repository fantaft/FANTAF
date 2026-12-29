import { AccessMessage } from "@/components/access-message";
import { CartSection } from "@/components/customer/customer-sections";
import { getCurrentUser } from "@/lib/auth-guard";
import { loadCart, loadOwnCompany, loadOwnSites } from "@/lib/data/customer";
import { addisDateOffset } from "@/lib/dates";
import { t } from "@/lib/i18n";

// Never prerender: the answer depends on who is signed in.
export const dynamic = "force-dynamic";

export default async function Page() {
  const user = await getCurrentUser();
  if (!user) return <AccessMessage code="AUTH_REQUIRED" />;

  const company = await loadOwnCompany();
  if (!company) return <p className="text-charcoal/80">{t("company.register.intro")}</p>;
  if (company.status !== "verified") return <p className="text-charcoal/80">{t(`company.status.${company.status}`)}</p>;

  const [lines, sites] = await Promise.all([loadCart(), loadOwnSites()]);
  return (
    <section className="mx-auto max-w-4xl space-y-6">
      <h1 className="text-2xl font-bold text-charcoal">{t("cart.title")}</h1>
      <CartSection lines={lines} sites={sites} minDate={addisDateOffset(1)} />
    </section>
  );
}
