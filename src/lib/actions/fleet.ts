"use server";
import { guarded } from "@/lib/actions/guard";
import { VEHICLE_TYPES } from "@/lib/fleet";
import type { FormState } from "@/lib/form-state";
import { callDatabaseFunction } from "@/lib/supabase/call";
import { parseChoice, parseDecimal, parseFlag, parseInteger, parseText, parseUuid } from "@/lib/validation/input";

// Super Admin: register a vehicle for a truck owner. The database checks the permission, the values and the plate.
export async function addVehicle(_previous: FormState, formData: FormData): Promise<FormState> {
  return guarded("fleet.manage", async () => {
    const owner = parseUuid(formData.get("owner"));
    const plate = parseText(formData.get("plate"), 4, 20);
    const type = parseChoice(formData.get("vehicle_type"), VEHICLE_TYPES);
    const makeModel = parseText(formData.get("make_model"), 2, 80);
    const year = parseInteger(formData.get("vehicle_year"), 1980, 2100);
    const tons = parseDecimal(formData.get("payload_tons"), 0.5, 100);
    if (!owner || !plate || !type || !makeModel || year === null || tons === null) {
      return { ok: false, code: "VALIDATION_FAILED" };
    }
    const result = await callDatabaseFunction("fleet_vehicle_add", {
      p_owner: owner,
      p_plate: plate,
      p_vehicle_type: type,
      p_make_model: makeModel,
      p_vehicle_year: year,
      p_payload_tons: tons,
    });
    return result.ok ? { ok: true } : { ok: false, code: result.code };
  });
}

// Super Admin: change a vehicle's type, make, year, payload and whether it is active.
export async function updateVehicle(_previous: FormState, formData: FormData): Promise<FormState> {
  return guarded("fleet.manage", async () => {
    const vehicle = parseUuid(formData.get("vehicle"));
    const type = parseChoice(formData.get("vehicle_type"), VEHICLE_TYPES);
    const makeModel = parseText(formData.get("make_model"), 2, 80);
    const year = parseInteger(formData.get("vehicle_year"), 1980, 2100);
    const tons = parseDecimal(formData.get("payload_tons"), 0.5, 100);
    if (!vehicle || !type || !makeModel || year === null || tons === null) {
      return { ok: false, code: "VALIDATION_FAILED" };
    }
    const result = await callDatabaseFunction("fleet_vehicle_update", {
      p_vehicle: vehicle,
      p_vehicle_type: type,
      p_make_model: makeModel,
      p_vehicle_year: year,
      p_payload_tons: tons,
      p_active: parseFlag(formData.get("active")),
    });
    return result.ok ? { ok: true } : { ok: false, code: result.code };
  });
}

// Super Admin: give a driver a truck, or take the truck away (an empty vehicle choice).
export async function assignDriver(_previous: FormState, formData: FormData): Promise<FormState> {
  return guarded("fleet.manage", async () => {
    const driver = parseUuid(formData.get("driver"));
    const raw = String(formData.get("vehicle") ?? "");
    const vehicle = raw === "" ? null : parseUuid(raw);
    if (!driver || (raw !== "" && !vehicle)) return { ok: false, code: "VALIDATION_FAILED" };
    const result = await callDatabaseFunction("fleet_assign_driver", { p_driver: driver, p_vehicle: vehicle });
    return result.ok ? { ok: true } : { ok: false, code: result.code };
  });
}
