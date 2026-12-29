import { parseBirrToSantim } from "@/lib/money";
import {
  parseChoice,
  parseCoordinate,
  parseFlag,
  parseInteger,
  parseText,
  parseTime,
  parseUuid,
} from "@/lib/validation/input";

export const PRODUCT_CATEGORIES = ["cement", "steel", "aggregate", "block", "other"] as const;
export const PRODUCT_UNITS = ["bag", "ton", "m3", "piece"] as const;
export const SELLER_STATUSES = ["pending", "verified", "rejected", "suspended"] as const;

// Phone: optional leading +, then 8 to 18 digits and spaces (matches the database check).
const PHONE = /^\+?[0-9][0-9 ]{7,17}$/;

export function parseSellerRegistration(formData: FormData) {
  const businessName = parseText(formData.get("businessName"), 2, 120);
  const tin = parseText(formData.get("tin"), 10, 10);
  const phone = parseText(formData.get("phone"), 8, 20);
  const address = parseText(formData.get("address"), 3, 200);
  if (!businessName || !tin || !/^\d{10}$/.test(tin) || !phone || !PHONE.test(phone) || !address) return null;
  return { businessName, tin, phone, address };
}

export function parseProduct(formData: FormData) {
  const rawId = formData.get("id");
  const id = rawId === null || rawId === "" ? null : parseUuid(rawId);
  if (rawId !== null && rawId !== "" && !id) return null;
  const name = parseText(formData.get("name"), 2, 120);
  const category = parseChoice(formData.get("category"), PRODUCT_CATEGORIES);
  const unit = parseChoice(formData.get("unit"), PRODUCT_UNITS);
  const weight = parseInteger(formData.get("weightKg"), 1, 100000);
  const priceText = formData.get("priceBirr");
  const priceSantim = typeof priceText === "string" ? parseBirrToSantim(priceText) : null;
  const minimumOrder = parseInteger(formData.get("minimumOrder"), 1, 100000);
  const stock = parseInteger(formData.get("stock"), 0, 1000000000);
  if (!name || !category || !unit || !weight || !priceSantim || !minimumOrder || stock === null) return null;
  return {
    id,
    name,
    category,
    unit,
    weightPerUnitKg: weight,
    priceSantim,
    minimumOrder,
    stock,
    active: parseFlag(formData.get("active")),
  };
}

export function parseLoadingPoint(formData: FormData) {
  const rawId = formData.get("id");
  const id = rawId === null || rawId === "" ? null : parseUuid(rawId);
  if (rawId !== null && rawId !== "" && !id) return null;
  const name = parseText(formData.get("name"), 2, 120);
  const address = parseText(formData.get("address"), 3, 200);
  const lat = parseCoordinate(formData.get("lat"), 90);
  const lng = parseCoordinate(formData.get("lng"), 180);
  const opensAt = parseTime(formData.get("opensAt"));
  const closesAt = parseTime(formData.get("closesAt"));
  const dailyLimit = parseInteger(formData.get("dailyTruckLimit"), 1, 10000);
  if (!name || !address || lat === null || lng === null || !opensAt || !closesAt || !dailyLimit) return null;
  if (closesAt <= opensAt) return null;
  return { id, name, address, lat, lng, opensAt, closesAt, dailyTruckLimit: dailyLimit, active: parseFlag(formData.get("active")) };
}
