import { createSupabaseServerClient } from "@/lib/supabase/server";

// Rows the signed-in seller may see (row-level security limits them to their own).
// Commission columns are not granted to sellers, so they are not selected here.
export type SellerRow = {
  id: string;
  business_name: string;
  tin: string;
  phone: string;
  address: string;
  status: "pending" | "verified" | "rejected" | "suspended";
};

export type ProductRow = {
  id: string;
  name: string;
  category: string;
  unit: string;
  weight_per_unit_kg: number;
  price_per_unit_santim: number;
  minimum_order: number;
  stock: number;
  active: boolean;
};

export type LoadingPointRow = {
  id: string;
  name: string;
  address: string;
  lat: number;
  lng: number;
  opens_at: string;
  closes_at: string;
  daily_truck_limit: number;
  active: boolean;
};

export async function loadOwnSeller(): Promise<SellerRow | null> {
  const supabase = await createSupabaseServerClient();
  if (!supabase) return null;
  const { data, error } = await supabase.from("sellers").select("id, business_name, tin, phone, address, status").maybeSingle();
  if (error || !data) return null;
  return data as SellerRow;
}

export async function loadOwnProducts(): Promise<ProductRow[]> {
  const supabase = await createSupabaseServerClient();
  if (!supabase) return [];
  const { data, error } = await supabase
    .from("products")
    .select("id, name, category, unit, weight_per_unit_kg, price_per_unit_santim, minimum_order, stock, active")
    .order("name");
  return error ? [] : ((data ?? []) as ProductRow[]);
}

export async function loadOwnLoadingPoints(): Promise<LoadingPointRow[]> {
  const supabase = await createSupabaseServerClient();
  if (!supabase) return [];
  const { data, error } = await supabase
    .from("loading_points")
    .select("id, name, address, lat, lng, opens_at, closes_at, daily_truck_limit, active")
    .order("name");
  return error ? [] : ((data ?? []) as LoadingPointRow[]);
}
