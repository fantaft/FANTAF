import { ActionForm } from "@/components/form/action-form";
import { Field, inputClass } from "@/components/form/field";
import { registerSeller, saveLoadingPoint, saveProduct } from "@/lib/actions/seller";
import { formatEtbFromSantim } from "@/lib/format";
import type { LoadingPointRow, ProductRow, SellerRow } from "@/lib/data/seller";
import { t, type MessageKey } from "@/lib/i18n";
import { PRODUCT_CATEGORIES, PRODUCT_UNITS } from "@/lib/validation/seller";

const card = "rounded-lg bg-white p-6 shadow-sm ring-1 ring-black/5";

export function RegisterSection() {
  return (
    <section className={`mx-auto max-w-2xl space-y-4 ${card}`}>
      <h1 className="text-2xl font-bold text-charcoal">{t("seller.register.title")}</h1>
      <p className="text-charcoal/80">{t("seller.register.intro")}</p>
      <ActionForm action={registerSeller} submitLabel={t("seller.register.submit")}>
        <Field label={t("seller.register.businessName")}>
          <input name="businessName" required minLength={2} maxLength={120} className={inputClass} />
        </Field>
        <Field label={t("seller.register.tin")}>
          <input name="tin" required pattern="[0-9]{10}" inputMode="numeric" title={t("seller.register.tinHelp")} className={inputClass} />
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

export function StatusSection({ seller }: { seller: SellerRow }) {
  const statusKey = `seller.status.${seller.status}` as MessageKey;
  return (
    <section className={`mx-auto max-w-2xl space-y-3 ${card}`}>
      <h1 className="text-2xl font-bold text-charcoal">{seller.business_name}</h1>
      <p className="text-charcoal/80" role="status">{t(statusKey)}</p>
      <p className="text-sm text-charcoal/60">{t("seller.register.tin")}: {seller.tin}</p>
    </section>
  );
}

function categoryOptions() {
  return PRODUCT_CATEGORIES.map((value) => (
    <option key={value} value={value}>{t(`category.${value}` as MessageKey)}</option>
  ));
}

function unitOptions() {
  return PRODUCT_UNITS.map((value) => (
    <option key={value} value={value}>{t(`unit.${value}` as MessageKey)}</option>
  ));
}

function ProductForm({ product }: { product?: ProductRow }) {
  return (
    <ActionForm action={saveProduct} submitLabel={product ? t("common.save") : t("seller.form.add")} className="rounded-md bg-stone-100 p-4">
      {product && <input type="hidden" name="id" value={product.id} />}
      <div className="grid gap-3 sm:grid-cols-2">
        <Field label={t("seller.form.name")}>
          <input name="name" required minLength={2} maxLength={120} defaultValue={product?.name} className={inputClass} />
        </Field>
        <Field label={t("seller.form.category")}>
          <select name="category" defaultValue={product?.category} className={inputClass}>{categoryOptions()}</select>
        </Field>
        <Field label={t("seller.form.unit")}>
          <select name="unit" defaultValue={product?.unit} className={inputClass}>{unitOptions()}</select>
        </Field>
        <Field label={t("seller.form.weightKg")}>
          <input name="weightKg" required inputMode="numeric" defaultValue={product?.weight_per_unit_kg} className={inputClass} />
        </Field>
        <Field label={t("seller.form.priceBirr")}>
          <input name="priceBirr" required inputMode="decimal" defaultValue={product ? (product.price_per_unit_santim / 100).toFixed(2) : ""} className={inputClass} />
        </Field>
        <Field label={t("seller.form.minimumOrder")}>
          <input name="minimumOrder" required inputMode="numeric" defaultValue={product?.minimum_order ?? 1} className={inputClass} />
        </Field>
        <Field label={t("seller.form.stock")}>
          <input name="stock" required inputMode="numeric" defaultValue={product?.stock ?? 0} className={inputClass} />
        </Field>
        <label className="flex items-center gap-2 text-sm font-medium text-charcoal">
          <input name="active" type="checkbox" defaultChecked={product ? product.active : true} />
          {t("seller.form.active")}
        </label>
      </div>
    </ActionForm>
  );
}

export function ProductsSection({ products }: { products: ProductRow[] }) {
  return (
    <section className={`mx-auto max-w-4xl space-y-4 ${card}`}>
      <h2 className="text-xl font-bold text-charcoal">{t("seller.products.title")}</h2>
      {products.length === 0 && <p className="text-charcoal/70">{t("seller.products.empty")}</p>}
      {products.map((product) => (
        <details key={product.id} className="rounded-md border border-charcoal/15 p-4">
          <summary className="cursor-pointer font-semibold text-charcoal">
            {product.name} · {formatEtbFromSantim(product.price_per_unit_santim)} / {t(`unit.${product.unit}` as MessageKey)}
            {!product.active && ` (${t("seller.form.inactive")})`}
          </summary>
          <div className="mt-4"><ProductForm product={product} /></div>
        </details>
      ))}
      <details className="rounded-md border border-dashed border-charcoal/30 p-4">
        <summary className="cursor-pointer font-semibold text-primary">{t("seller.products.new")}</summary>
        <div className="mt-4"><ProductForm /></div>
      </details>
    </section>
  );
}

function LoadingPointForm({ point }: { point?: LoadingPointRow }) {
  return (
    <ActionForm action={saveLoadingPoint} submitLabel={point ? t("common.save") : t("seller.form.add")} className="rounded-md bg-stone-100 p-4">
      {point && <input type="hidden" name="id" value={point.id} />}
      <div className="grid gap-3 sm:grid-cols-2">
        <Field label={t("seller.form.name")}>
          <input name="name" required minLength={2} maxLength={120} defaultValue={point?.name} className={inputClass} />
        </Field>
        <Field label={t("seller.form.address")}>
          <input name="address" required minLength={3} maxLength={200} defaultValue={point?.address} className={inputClass} />
        </Field>
        <Field label={t("seller.form.lat")}>
          <input name="lat" required inputMode="decimal" defaultValue={point?.lat} className={inputClass} />
        </Field>
        <Field label={t("seller.form.lng")}>
          <input name="lng" required inputMode="decimal" defaultValue={point?.lng} className={inputClass} />
        </Field>
        <Field label={t("seller.form.opensAt")}>
          <input name="opensAt" type="time" required defaultValue={point?.opens_at.slice(0, 5) ?? "07:00"} className={inputClass} />
        </Field>
        <Field label={t("seller.form.closesAt")}>
          <input name="closesAt" type="time" required defaultValue={point?.closes_at.slice(0, 5) ?? "18:00"} className={inputClass} />
        </Field>
        <Field label={t("seller.form.dailyTruckLimit")}>
          <input name="dailyTruckLimit" required inputMode="numeric" defaultValue={point?.daily_truck_limit ?? 10} className={inputClass} />
        </Field>
        <label className="flex items-center gap-2 text-sm font-medium text-charcoal">
          <input name="active" type="checkbox" defaultChecked={point ? point.active : true} />
          {t("seller.form.active")}
        </label>
      </div>
    </ActionForm>
  );
}

export function LoadingPointsSection({ points }: { points: LoadingPointRow[] }) {
  return (
    <section className={`mx-auto max-w-4xl space-y-4 ${card}`}>
      <h2 className="text-xl font-bold text-charcoal">{t("seller.loading.title")}</h2>
      {points.length === 0 && <p className="text-charcoal/70">{t("seller.loading.empty")}</p>}
      {points.map((point) => (
        <details key={point.id} className="rounded-md border border-charcoal/15 p-4">
          <summary className="cursor-pointer font-semibold text-charcoal">
            {point.name} · {point.address}
            {!point.active && ` (${t("seller.form.inactive")})`}
          </summary>
          <div className="mt-4"><LoadingPointForm point={point} /></div>
        </details>
      ))}
      <details className="rounded-md border border-dashed border-charcoal/30 p-4">
        <summary className="cursor-pointer font-semibold text-primary">{t("seller.loading.new")}</summary>
        <div className="mt-4"><LoadingPointForm /></div>
      </details>
    </section>
  );
}
