import { AccessMessage } from "@/components/access-message";
import { ActionForm } from "@/components/form/action-form";
import { Field, inputClass } from "@/components/form/field";
import { assignDriver, addVehicle, updateVehicle } from "@/lib/actions/fleet";
import { checkPermission } from "@/lib/auth-guard";
import { VEHICLE_TYPES } from "@/lib/fleet";
import { t, type MessageKey } from "@/lib/i18n";
import { callDatabaseFunction } from "@/lib/supabase/call";

// Never prerender: the answer depends on who is signed in.
export const dynamic = "force-dynamic";

type Vehicle = {
  id: string;
  plate_number: string;
  vehicle_type: string;
  make_model: string;
  vehicle_year: number;
  payload_tons: number | string;
  active: boolean;
  owner_id: string;
  owner_name: string;
  driver_name: string | null;
};
type Owner = { id: string; full_name: string; phone: string; email: string };
type Driver = { id: string; full_name: string; phone: string; document_number: string; vehicle_id: string | null };

const TYPE_OPTIONS = VEHICLE_TYPES.map((value) => ({ value, label: t(`fleet.type.${value}` as MessageKey) }));

export default async function Page() {
  const access = await checkPermission("fleet.manage");
  if (!access.ok) return <AccessMessage code={access.code} />;

  const [vehicles, owners, drivers] = await Promise.all([
    callDatabaseFunction<Vehicle[]>("fleet_vehicle_list", {}),
    callDatabaseFunction<Owner[]>("fleet_owner_list", {}),
    callDatabaseFunction<Driver[]>("fleet_driver_list", {}),
  ]);
  if (!vehicles.ok) return <AccessMessage code={vehicles.code} />;
  if (!owners.ok) return <AccessMessage code={owners.code} />;
  if (!drivers.ok) return <AccessMessage code={drivers.code} />;

  const vehicleList = vehicles.data ?? [];
  const ownerList = owners.data ?? [];
  const driverList = drivers.data ?? [];

  return (
    <div className="mx-auto max-w-5xl space-y-6">
      <section className="space-y-4 rounded-lg bg-white p-6 shadow-sm ring-1 ring-black/5">
        <h1 className="text-2xl font-bold text-charcoal">{t("fleet.vehicles.title")}</h1>
        <p className="text-charcoal/80">{t("fleet.vehicles.intro")}</p>
        <ActionForm action={addVehicle} submitLabel={t("fleet.add")} successMessage="fleet.added">
          <div className="grid gap-4 sm:grid-cols-2">
            <Field label={t("fleet.owner")}>
              <select name="owner" required className={inputClass} defaultValue="">
                <option value="" disabled>—</option>
                {ownerList.map((owner) => (
                  <option key={owner.id} value={owner.id}>{owner.full_name}</option>
                ))}
              </select>
            </Field>
            <Field label={t("fleet.type")}>
              <select name="vehicle_type" required className={inputClass} defaultValue="truck_10t">
                {TYPE_OPTIONS.map((option) => (
                  <option key={option.value} value={option.value}>{option.label}</option>
                ))}
              </select>
            </Field>
            <Field label={t("fleet.plate")}>
              <input name="plate" required maxLength={20} placeholder="AA-12345" className={inputClass} />
            </Field>
            <Field label={t("fleet.makeModel")}>
              <input name="make_model" required maxLength={80} className={inputClass} />
            </Field>
            <Field label={t("fleet.year")}>
              <input name="vehicle_year" required inputMode="numeric" placeholder="2019" className={inputClass} />
            </Field>
            <Field label={t("fleet.payload")}>
              <input name="payload_tons" required inputMode="decimal" placeholder="10" className={inputClass} />
            </Field>
          </div>
        </ActionForm>
        {ownerList.length === 0 && <p className="text-sm text-charcoal/70">{t("fleet.empty")}</p>}
      </section>

      <section className="space-y-4">
        <h2 className="text-xl font-bold text-charcoal">{t("fleet.list")}</h2>
        {vehicleList.length === 0 && <p className="text-charcoal/70">{t("fleet.empty")}</p>}
        {vehicleList.map((vehicle) => (
          <article key={vehicle.id} className="space-y-4 rounded-lg bg-white p-6 shadow-sm ring-1 ring-black/5">
            <div className="flex flex-wrap items-start justify-between gap-3">
              <div>
                <h3 className="text-lg font-bold text-charcoal">{vehicle.plate_number}</h3>
                <p className="text-sm text-charcoal/80">
                  {t(`fleet.type.${vehicle.vehicle_type}` as MessageKey)} · {vehicle.make_model} · {vehicle.vehicle_year} · {Number(vehicle.payload_tons)} t
                </p>
                <p className="text-sm text-charcoal/80">
                  {t("fleet.ownedBy")}: {vehicle.owner_name} · {t("fleet.driver")}: {vehicle.driver_name ?? t("fleet.noDriver")}
                </p>
              </div>
              <span className={`rounded-full px-3 py-1 text-xs font-semibold ${vehicle.active ? "bg-green-100 text-green-800" : "bg-gray-200 text-charcoal"}`}>
                {vehicle.active ? t("fleet.active") : t("fleet.inactive")}
              </span>
            </div>

            <details className="rounded-md bg-[#f4f6f8] p-4">
              <summary className="cursor-pointer font-semibold text-primary">{t("fleet.edit")}</summary>
              <div className="mt-4">
                <ActionForm action={updateVehicle} submitLabel={t("fleet.saveDetails")} successMessage="fleet.updated">
                  <input type="hidden" name="vehicle" value={vehicle.id} />
                  <div className="grid gap-4 sm:grid-cols-2">
                    <Field label={t("fleet.type")}>
                      <select name="vehicle_type" defaultValue={vehicle.vehicle_type} className={inputClass}>
                        {TYPE_OPTIONS.map((option) => (
                          <option key={option.value} value={option.value}>{option.label}</option>
                        ))}
                      </select>
                    </Field>
                    <Field label={t("fleet.makeModel")}>
                      <input name="make_model" defaultValue={vehicle.make_model} required maxLength={80} className={inputClass} />
                    </Field>
                    <Field label={t("fleet.year")}>
                      <input name="vehicle_year" defaultValue={vehicle.vehicle_year} required inputMode="numeric" className={inputClass} />
                    </Field>
                    <Field label={t("fleet.payload")}>
                      <input name="payload_tons" defaultValue={Number(vehicle.payload_tons)} required inputMode="decimal" className={inputClass} />
                    </Field>
                  </div>
                  <label className="flex items-center gap-2 text-sm text-charcoal">
                    <input type="checkbox" name="active" defaultChecked={vehicle.active} className="h-4 w-4" />
                    {t("fleet.activeLabel")}
                  </label>
                </ActionForm>
              </div>
            </details>

            <details className="rounded-md bg-[#f4f6f8] p-4">
              <summary className="cursor-pointer font-semibold text-primary">{t("fleet.assign")}</summary>
              <div className="mt-4">
                <ActionForm action={assignDriver} submitLabel={t("fleet.assignSave")} successMessage="fleet.assigned">
                  <input type="hidden" name="vehicle" value={vehicle.id} />
                  <Field label={t("fleet.driver")}>
                    <select name="driver" required className={inputClass} defaultValue="">
                      <option value="" disabled>—</option>
                      {driverList.map((driver) => (
                        <option key={driver.id} value={driver.id}>
                          {driver.full_name} ({driver.document_number})
                        </option>
                      ))}
                    </select>
                  </Field>
                </ActionForm>
              </div>
            </details>
          </article>
        ))}
      </section>

      <section className="space-y-2 rounded-lg bg-white p-6 shadow-sm ring-1 ring-black/5">
        <h2 className="text-lg font-bold text-charcoal">{t("fleet.docsTitle")}</h2>
        <p className="text-charcoal/80">{t("fleet.docsText")}</p>
      </section>
    </div>
  );
}
