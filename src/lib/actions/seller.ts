"use server";
import { revalidatePath } from "next/cache";
import { guarded } from "@/lib/actions/guard";
import type { FormState } from "@/lib/form-state";
import { callDatabaseFunction } from "@/lib/supabase/call";
import { parseLoadingPoint, parseProduct, parseSellerRegistration } from "@/lib/validation/seller";

// Any signed-in visitor may register as a seller; the database grants the seller role and records it.
export async function registerSeller(_previous: FormState, formData: FormData): Promise<FormState> {
  return guarded(null, async () => {
    const input = parseSellerRegistration(formData);
    if (!input) return { ok: false, code: "VALIDATION_FAILED" };
    const result = await callDatabaseFunction<string>("seller_register", {
      p_business_name: input.businessName,
      p_tin: input.tin,
      p_phone: input.phone,
      p_address: input.address,
    });
    if (!result.ok) return { ok: false, code: result.code };
    revalidatePath("/");
    return { ok: true };
  });
}

export async function saveProduct(_previous: FormState, formData: FormData): Promise<FormState> {
  return guarded("seller_products.manage", async () => {
    const input = parseProduct(formData);
    if (!input) return { ok: false, code: "VALIDATION_FAILED" };
    const result = await callDatabaseFunction<string>("seller_save_product", {
      p_id: input.id,
      p_name: input.name,
      p_category: input.category,
      p_unit: input.unit,
      p_weight_per_unit_kg: input.weightPerUnitKg,
      p_price_per_unit_santim: input.priceSantim,
      p_minimum_order: input.minimumOrder,
      p_stock: input.stock,
      p_active: input.active,
    });
    if (!result.ok) return { ok: false, code: result.code };
    revalidatePath("/");
    return { ok: true };
  });
}

export async function saveLoadingPoint(_previous: FormState, formData: FormData): Promise<FormState> {
  return guarded("seller_loading.manage", async () => {
    const input = parseLoadingPoint(formData);
    if (!input) return { ok: false, code: "VALIDATION_FAILED" };
    const result = await callDatabaseFunction<string>("seller_save_loading_point", {
      p_id: input.id,
      p_name: input.name,
      p_address: input.address,
      p_lat: input.lat,
      p_lng: input.lng,
      p_opens_at: input.opensAt,
      p_closes_at: input.closesAt,
      p_daily_truck_limit: input.dailyTruckLimit,
      p_active: input.active,
    });
    if (!result.ok) return { ok: false, code: result.code };
    revalidatePath("/");
    return { ok: true };
  });
}
