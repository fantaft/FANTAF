import { ActionForm } from "@/components/form/action-form";
import { Field, inputClass } from "@/components/form/field";
import {
  addDeliverySite,
  cancelOrder,
  placeOrder,
  registerCompany,
  reportPayment,
  setCartItem,
} from "@/lib/actions/customer";
import type { BankDetails, CartLine, CompanyRow, OrderRow, PaymentRow, SiteRow } from "@/lib/data/customer";
import { formatEtbFromSantim } from "@/lib/format";
import { formatDateOnly } from "@/lib/dates";
import { t, type MessageKey } from "@/lib/i18n";

const card = "rounded-lg bg-white p-6 shadow-sm ring-1 ring-black/5";

export function RegisterCompanySection() {
  return (
    <section className={`mx-auto max-w-2xl space-y-4 ${card}`}>
      <h1 className="text-2xl font-bold text-charcoal">{t("company.register.title")}</h1>
      <p className="text-charcoal/80">{t("company.register.intro")}</p>
      <ActionForm action={registerCompany} submitLabel={t("company.register.submit")}>
        <Field label={t("seller.register.businessName")}>
          <input name="name" required minLength={2} maxLength={120} className={inputClass} />
        </Field>
        <Field label={t("seller.register.tin")}>
          <input name="tin" required pattern="[0-9]{10}" inputMode="numeric" className={inputClass} />
        </Field>
        <Field label={t("seller.register.phone")}>
          <input name="phone" required inputMode="tel" maxLength={20} className={inputClass} />
        </Field>
        <Field label={t("seller.register.address")}>
          <input name="address" required minLength={3} maxLength={200} className={inputClass} />
        </Field>
      </ActionForm>
    </section>
  );
}

export function CompanyStatusSection({ company }: { company: CompanyRow }) {
  return (
    <section className={`mx-auto max-w-2xl space-y-3 ${card}`}>
      <h1 className="text-2xl font-bold text-charcoal">{company.name}</h1>
      <p className="text-charcoal/80" role="status">{t(`company.status.${company.status}` as MessageKey)}</p>
      <p className="text-sm text-charcoal/60">{t("seller.register.tin")}: {company.tin}</p>
    </section>
  );
}

export function SitesSection({ sites }: { sites: SiteRow[] }) {
  return (
    <section className={`mx-auto max-w-2xl space-y-4 ${card}`}>
      <h2 className="text-xl font-bold text-charcoal">{t("company.sites.title")}</h2>
      {sites.length === 0 && <p className="text-charcoal/70">{t("company.sites.empty")}</p>}
      <ul className="divide-y divide-charcoal/10">
        {sites.map((site) => (
          <li key={site.id} className="py-2">
            <p className="font-semibold text-charcoal">{site.name}</p>
            <p className="text-sm text-charcoal/70">{site.address}</p>
          </li>
        ))}
      </ul>
      <details className="rounded-md border border-dashed border-charcoal/30 p-4">
        <summary className="cursor-pointer font-semibold text-primary">{t("company.sites.new")}</summary>
        <div className="mt-4">
          <ActionForm action={addDeliverySite} submitLabel={t("company.sites.save")} successMessage="company.sites.add">
            <Field label={t("seller.form.name")}>
              <input name="name" required minLength={2} maxLength={120} className={inputClass} />
            </Field>
            <Field label={t("seller.form.address")}>
              <input name="address" required minLength={3} maxLength={200} className={inputClass} />
            </Field>
            <div className="grid gap-3 sm:grid-cols-2">
              <Field label={t("seller.form.lat")}>
                <input name="lat" required inputMode="decimal" className={inputClass} />
              </Field>
              <Field label={t("seller.form.lng")}>
                <input name="lng" required inputMode="decimal" className={inputClass} />
              </Field>
            </div>
          </ActionForm>
        </div>
      </details>
    </section>
  );
}

export function CartSection({ lines, sites, minDate }: { lines: CartLine[]; sites: SiteRow[]; minDate: string }) {
  const available = lines.filter((line) => line.available);
  const total = available.reduce((sum, line) => sum + line.priceSantim * line.quantity, 0);
  const activeSites = sites.filter((site) => site.active);

  if (lines.length === 0) {
    return <p className="rounded-lg bg-white p-6 text-charcoal/70 shadow-sm ring-1 ring-black/5">{t("cart.empty")}</p>;
  }

  return (
    <div className="space-y-6">
      <section className={`space-y-4 ${card}`}>
        {lines.map((line) => (
          <div key={line.productId} className="flex flex-wrap items-center justify-between gap-3 border-b border-charcoal/10 pb-4 last:border-0">
            <div>
              <p className="font-semibold text-charcoal">{line.available ? line.name : t("cart.unavailable")}</p>
              {line.available && (
                <p className="text-sm text-charcoal/70">
                  {t("cart.seller")}: {line.sellerName} · {formatEtbFromSantim(line.priceSantim)} / {t(`unit.${line.unit}` as MessageKey)}
                </p>
              )}
            </div>
            {line.available && (
              <ActionForm action={setCartItem} submitLabel={t("cart.update")} className="flex flex-wrap items-end gap-2">
                <input type="hidden" name="productId" value={line.productId} />
                <Field label={t("cart.quantity")}>
                  <input name="quantity" required inputMode="numeric" defaultValue={line.quantity} className={inputClass} />
                </Field>
              </ActionForm>
            )}
            <ActionForm action={setCartItem} submitLabel={t("cart.remove")}>
              <input type="hidden" name="productId" value={line.productId} />
              <input type="hidden" name="quantity" value="0" />
            </ActionForm>
          </div>
        ))}
        <p className="text-lg font-bold text-charcoal">{t("cart.total")}: {formatEtbFromSantim(total)}</p>
      </section>

      <section className={`space-y-4 ${card}`}>
        <h2 className="text-xl font-bold text-charcoal">{t("cart.checkout.title")}</h2>
        {activeSites.length === 0 ? (
          <p className="text-charcoal/70">{t("cart.checkout.noSites")}</p>
        ) : (
          <ActionForm action={placeOrder} submitLabel={t("cart.checkout.submit")}>
            <Field label={t("cart.checkout.site")}>
              <select name="siteId" required className={inputClass}>
                {activeSites.map((site) => (
                  <option key={site.id} value={site.id}>{site.name}</option>
                ))}
              </select>
            </Field>
            <Field label={t("cart.checkout.date")}>
              <input name="deliveryDate" type="date" required min={minDate} className={inputClass} />
            </Field>
            <p className="text-sm text-charcoal/70">{t("cart.checkout.payNote")}</p>
          </ActionForm>
        )}
      </section>
    </div>
  );
}

export function OrdersSection({
  orders,
  payments,
  bank,
}: {
  orders: OrderRow[];
  payments: PaymentRow[];
  bank: BankDetails | null;
}) {
  if (orders.length === 0) return <p className="text-charcoal/70">{t("orders.empty")}</p>;
  return (
    <div className="space-y-4">
      {orders.map((order) => {
        const payment = payments.find((row) => row.order_id === order.id);
        const awaiting = order.status === "awaiting_payment";
        return (
          <article key={order.id} className={`space-y-3 ${card}`}>
            <div className="flex flex-wrap items-baseline justify-between gap-2">
              <h2 className="text-lg font-bold text-charcoal">{order.reference}</h2>
              <p className="font-semibold text-charcoal">{t(`orders.status.${order.status}` as MessageKey)}</p>
            </div>
            <p className="text-sm text-charcoal/70">
              {order.seller_name} · {t("orders.site")}: {order.delivery_site_name} · {t("orders.delivery")}: {formatDateOnly(order.delivery_date)}
            </p>
            <p className="font-semibold text-charcoal">{t("orders.total")}: {formatEtbFromSantim(order.subtotal_santim)}</p>
            {payment && <p className="text-sm text-charcoal/70">{t(`payment.status.${payment.status}` as MessageKey)}</p>}

            {awaiting && (
              <div className="space-y-4 rounded-md bg-stone-100 p-4">
                <div>
                  <p className="font-semibold text-charcoal">{t("orders.bank.title")}</p>
                  {bank && bank.bank_account_number ? (
                    <ul className="mt-1 text-sm text-charcoal">
                      <li>{t("orders.bank.name")}: {bank.bank_name}</li>
                      <li>{t("orders.bank.account")}: {bank.bank_account_number}</li>
                      <li>{t("orders.bank.holder")}: {bank.bank_account_name}</li>
                    </ul>
                  ) : (
                    <p className="text-sm text-charcoal/70">{t("orders.bank.notSet")}</p>
                  )}
                </div>
                <ActionForm action={reportPayment} submitLabel={t("orders.report.submit")} successMessage="orders.report.sent">
                  <input type="hidden" name="orderId" value={order.id} />
                  <Field label={t("orders.report.reference")}>
                    <input name="reference" required minLength={3} maxLength={60} className={inputClass} />
                  </Field>
                </ActionForm>
                <ActionForm action={cancelOrder} submitLabel={t("orders.cancel")}>
                  <input type="hidden" name="orderId" value={order.id} />
                </ActionForm>
              </div>
            )}
          </article>
        );
      })}
    </div>
  );
}

export function MarketAddForm({ productId, minimumOrder }: { productId: string; minimumOrder: number }) {
  return (
    <ActionForm action={setCartItem} submitLabel={t("market.addToCart")} className="flex flex-wrap items-end gap-2">
      <input type="hidden" name="productId" value={productId} />
      <Field label={t("market.quantity")}>
        <input name="quantity" required inputMode="numeric" defaultValue={minimumOrder} className={`${inputClass} w-28`} />
      </Field>
    </ActionForm>
  );
}
