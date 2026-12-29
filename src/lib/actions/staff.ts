"use server";
import { revalidatePath } from "next/cache";
import { guarded } from "@/lib/actions/guard";
import type { FormState } from "@/lib/form-state";
import { callDatabaseFunction } from "@/lib/supabase/call";
import { parseChoice, parseDecimal, parseUuid } from "@/lib/validation/input";
import { SELLER_STATUSES } from "@/lib/validation/seller";

export async function setSellerStatus(_previous: FormState, formData: FormData): Promise<FormState> {
  return guarded("sellers.verify", async () => {
    const sellerId = parseUuid(formData.get("sellerId"));
    const status = parseChoice(formData.get("status"), SELLER_STATUSES);
    if (!sellerId || !status) return { ok: false, code: "VALIDATION_FAILED" };
    const result = await callDatabaseFunction<null>("staff_set_seller_status", { p_seller: sellerId, p_status: status });
    if (!result.ok) return { ok: false, code: result.code };
    revalidatePath("/sellers");
    return { ok: true };
  });
}

export async function setSellerCommission(_previous: FormState, formData: FormData): Promise<FormState> {
  return guarded("commissions.manage", async () => {
    const sellerId = parseUuid(formData.get("sellerId"));
    const percent = parseDecimal(formData.get("commissionPct"), 0, 100);
    if (!sellerId || percent === null) return { ok: false, code: "VALIDATION_FAILED" };
    const result = await callDatabaseFunction<null>("staff_set_seller_commission", { p_seller: sellerId, p_commission_pct: percent });
    if (!result.ok) return { ok: false, code: result.code };
    revalidatePath("/sellers");
    return { ok: true };
  });
}

export async function setDefaultCommission(_previous: FormState, formData: FormData): Promise<FormState> {
  return guarded("commissions.manage", async () => {
    const percent = parseDecimal(formData.get("defaultPct"), 0, 100);
    if (percent === null) return { ok: false, code: "VALIDATION_FAILED" };
    const result = await callDatabaseFunction<null>("staff_set_default_commission", { p_commission_pct: percent });
    if (!result.ok) return { ok: false, code: result.code };
    revalidatePath("/sellers");
    return { ok: true };
  });
}
