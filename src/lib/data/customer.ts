import { createSupabaseServerClient } from "@/lib/supabase/server";

// Rows a signed-in customer may see: row-level security limits every read to their own company.
export type CompanyRow = {
  id: string;
  name: string;
  tin: string;
  phone: string;
  address: string;
  status: "pending" | "verified" | "rejected" | "suspended";
};

export type SiteRow = { id: string; name: string; address: string; active: boolean };

export type CartLine = {
  productId: string;
  quantity: number;
  name: string;
  sellerName: string;
  unit: string;
  priceSantim: number;
  minimumOrder: number;
  stock: number;
  available: boolean;
};

export type OrderRow = {
  id: string;
  reference: string;
  seller_name: string;
  delivery_site_name: string;
  delivery_date: string;
  status: "awaiting_payment" | "paid" | "cancelled";
  subtotal_santim: number;
};

export type PaymentRow = { order_id: string; status: string; customer_reference: string | null };

export type BankDetails = { bank_name: string | null; bank_account_number: string | null; bank_account_name: string | null };

export async function loadOwnCompany(): Promise<CompanyRow | null> {
  const supabase = await createSupabaseServerClient();
  if (!supabase) return null;
  const { data, error } = await supabase.from("companies").select("id, name, tin, phone, address, status").maybeSingle();
  if (error || !data) return null;
  return data as CompanyRow;
}

export async function loadOwnSites(): Promise<SiteRow[]> {
  const supabase = await createSupabaseServerClient();
  if (!supabase) return [];
  const { data, error } = await supabase.from("delivery_sites").select("id, name, address, active").order("name");
  return error ? [] : ((data ?? []) as SiteRow[]);
}

// The cart, joined in code with the public market view so names and prices are current.
export async function loadCart(): Promise<CartLine[]> {
  const supabase = await createSupabaseServerClient();
  if (!supabase) return [];
  const { data: items, error } = await supabase.from("cart_items").select("product_id, quantity").order("updated_at");
  if (error || !items || items.length === 0) return [];

  const ids = items.map((item) => item.product_id as string);
  const { data: products } = await supabase
    .from("market_products")
    .select("id, seller_name, name, unit, price_per_unit_santim, minimum_order, stock")
    .in("id", ids);
  const byId = new Map((products ?? []).map((product) => [product.id as string, product]));

  return items.map((item) => {
    const product = byId.get(item.product_id as string);
    return {
      productId: item.product_id as string,
      quantity: item.quantity as number,
      name: product ? (product.name as string) : "",
      sellerName: product ? (product.seller_name as string) : "",
      unit: product ? (product.unit as string) : "",
      priceSantim: product ? (product.price_per_unit_santim as number) : 0,
      minimumOrder: product ? (product.minimum_order as number) : 1,
      stock: product ? (product.stock as number) : 0,
      available: Boolean(product),
    };
  });
}

export async function loadOwnOrders(): Promise<OrderRow[]> {
  const supabase = await createSupabaseServerClient();
  if (!supabase) return [];
  const { data, error } = await supabase
    .from("orders")
    .select("id, reference, seller_name, delivery_site_name, delivery_date, status, subtotal_santim")
    .order("created_at", { ascending: false });
  return error ? [] : ((data ?? []) as OrderRow[]);
}

export async function loadOwnPayments(): Promise<PaymentRow[]> {
  const supabase = await createSupabaseServerClient();
  if (!supabase) return [];
  const { data, error } = await supabase.from("payments").select("order_id, status, customer_reference");
  return error ? [] : ((data ?? []) as PaymentRow[]);
}

export async function loadBankDetails(): Promise<BankDetails | null> {
  const supabase = await createSupabaseServerClient();
  if (!supabase) return null;
  const { data, error } = await supabase.rpc("payment_instructions");
  if (error || !data || !Array.isArray(data) || data.length === 0) return null;
  return data[0] as BankDetails;
}
