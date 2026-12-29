import { formatEtbFromSantim } from "@/lib/format";
import { t, type MessageKey } from "@/lib/i18n";
import { createPublicSupabaseClient } from "@/lib/supabase/public";

// Public market list: only the market view is read (verified sellers, active products, stock above zero).
export const dynamic = "force-dynamic";

type MarketRow = {
  id: string;
  seller_name: string;
  name: string;
  category: string;
  unit: string;
  price_per_unit_santim: number;
  minimum_order: number;
};

async function loadMarket(): Promise<MarketRow[]> {
  const supabase = createPublicSupabaseClient();
  if (!supabase) return [];
  try {
    const { data, error } = await supabase
      .from("market_products")
      .select("id, seller_name, name, category, unit, price_per_unit_santim, minimum_order")
      .order("name");
    return error ? [] : ((data ?? []) as MarketRow[]);
  } catch {
    return [];
  }
}

export default async function Page() {
  const products = await loadMarket();
  return (
    <section className="mx-auto max-w-4xl space-y-6">
      <h1 className="text-2xl font-bold text-charcoal">{t("app.customer.title")}</h1>
      <div className="rounded-lg bg-white p-6 shadow-sm ring-1 ring-black/5">
        <h2 className="text-xl font-bold text-charcoal">{t("market.title")}</h2>
        {products.length === 0 && <p className="mt-3 text-charcoal/70">{t("market.empty")}</p>}
        <ul className="mt-4 divide-y divide-charcoal/10">
          {products.map((product) => (
            <li key={product.id} className="flex flex-wrap items-center justify-between gap-2 py-3">
              <div>
                <p className="font-semibold text-charcoal">{product.name}</p>
                <p className="text-sm text-charcoal/70">
                  {t(`category.${product.category}` as MessageKey)} · {t("market.seller")}: {product.seller_name} · {t("market.minimumOrder")}: {product.minimum_order}
                </p>
              </div>
              <p className="font-semibold text-charcoal">
                {formatEtbFromSantim(product.price_per_unit_santim)} / {t(`unit.${product.unit}` as MessageKey)}
              </p>
            </li>
          ))}
        </ul>
      </div>
    </section>
  );
}
