"use server";
import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
import { guarded } from "@/lib/actions/guard";
import type { FormState } from "@/lib/form-state";
import { callDatabaseFunction } from "@/lib/supabase/call";
import { parseDateOnly, parseQuantity, parseTransferReference } from "@/lib/validation/order";
import { parseCoordinate, parseText, parseUuid } from "@/lib/validation/input";

// Any signed-in visitor may register a company; the database records it as pending until FANTAF verifies it.
export async function registerCompany(_previous: FormState, formData: FormData): Promise<FormState> {
  return guarded(null, async () => {
    const name = parseText(formData.get("name"), 2, 120);
    const tin = parseText(formData.get("tin"), 10, 10);
    const phone = parseText(formData.get("phone"), 8, 20);
    const address = parseText(formData.get("address"), 3, 200);
    if (!name || !tin || !/^\d{10}$/.test(tin) || !phone || !/^\+?[0-9][0-9 ]{7,17}$/.test(phone) || !address) {
      return { ok: false, code: "VALIDATION_FAILED" };
    }
    const result = await callDatabaseFunction<string>("company_register", {
      p_name: name,
      p_tin: tin,
      p_phone: phone,
      p_address: address,
    });
    if (!result.ok) return { ok: false, code: result.code };
    revalidatePath("/");
    return { ok: true };
  });
}

export async function addDeliverySite(_previous: FormState, formData: FormData): Promise<FormState> {
  return guarded("customer_company.manage", async () => {
    const name = parseText(formData.get("name"), 2, 120);
    const address = parseText(formData.get("address"), 3, 200);
    const lat = parseCoordinate(formData.get("lat"), 90);
    const lng = parseCoordinate(formData.get("lng"), 180);
    if (!name || !address || lat === null || lng === null) return { ok: false, code: "VALIDATION_FAILED" };
    const result = await callDatabaseFunction<string>("company_add_site", {
      p_name: name,
      p_address: address,
      p_lat: lat,
      p_lng: lng,
    });
    if (!result.ok) return { ok: false, code: result.code };
    revalidatePath("/");
    return { ok: true };
  });
}

// Quantity 0 removes the product from the cart.
export async function setCartItem(_previous: FormState, formData: FormData): Promise<FormState> {
  return guarded("customer_orders.place", async () => {
    const productId = parseUuid(formData.get("productId"));
    const quantity = parseQuantity(formData.get("quantity"));
    if (!productId || quantity === null) return { ok: false, code: "VALIDATION_FAILED" };
    const result = await callDatabaseFunction<null>("cart_set_item", { p_product: productId, p_quantity: quantity });
    if (!result.ok) return { ok: false, code: result.code };
    revalidatePath("/");
    return { ok: true };
  });
}

export async function placeOrder(_previous: FormState, formData: FormData): Promise<FormState> {
  const result = await guarded("customer_orders.place", async () => {
    const siteId = parseUuid(formData.get("siteId"));
    const deliveryDate = parseDateOnly(formData.get("deliveryDate"));
    if (!siteId || !deliveryDate) return { ok: false, code: "VALIDATION_FAILED" };
    const placed = await callDatabaseFunction<string>("order_place", { p_site: siteId, p_delivery_date: deliveryDate });
    if (!placed.ok) return { ok: false, code: placed.code };
    return { ok: true };
  });
  // Redirect after the work is done, so the redirect is not mistaken for an error.
  if (result && result.ok) redirect("/orders");
  return result;
}

export async function cancelOrder(_previous: FormState, formData: FormData): Promise<FormState> {
  return guarded("customer_orders.place", async () => {
    const orderId = parseUuid(formData.get("orderId"));
    if (!orderId) return { ok: false, code: "VALIDATION_FAILED" };
    const result = await callDatabaseFunction<null>("order_cancel", { p_order: orderId });
    if (!result.ok) return { ok: false, code: result.code };
    revalidatePath("/orders");
    return { ok: true };
  });
}

export async function reportPayment(_previous: FormState, formData: FormData): Promise<FormState> {
  return guarded("customer_orders.place", async () => {
    const orderId = parseUuid(formData.get("orderId"));
    const reference = parseTransferReference(formData.get("reference"));
    if (!orderId || !reference) return { ok: false, code: "VALIDATION_FAILED" };
    const result = await callDatabaseFunction<null>("order_report_payment", { p_order: orderId, p_reference: reference });
    if (!result.ok) return { ok: false, code: result.code };
    revalidatePath("/orders");
    return { ok: true };
  });
}
