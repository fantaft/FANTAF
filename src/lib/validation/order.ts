import { parseInteger, parseText } from "@/lib/validation/input";

// A calendar date typed as yyyy-mm-dd. Returns it only when it is a real date.
export function parseDateOnly(value: FormDataEntryValue | null): string | null {
  const text = parseText(value, 10, 10);
  if (!text || !/^\d{4}-\d{2}-\d{2}$/.test(text)) return null;
  const parsed = new Date(`${text}T00:00:00Z`);
  return Number.isNaN(parsed.getTime()) || parsed.toISOString().slice(0, 10) !== text ? null : text;
}

export function parseQuantity(value: FormDataEntryValue | null): number | null {
  return parseInteger(value, 0, 1000000);
}

// The bank transfer reference the customer typed in.
export function parseTransferReference(value: FormDataEntryValue | null): string | null {
  return parseText(value, 3, 60);
}

// Bank details for transfers: the account number is digits only, 5 to 30 of them.
export function parseBankDetails(formData: FormData) {
  const name = parseText(formData.get("bankName"), 2, 120);
  const accountNumber = parseText(formData.get("accountNumber"), 5, 30);
  const accountName = parseText(formData.get("accountName"), 2, 120);
  if (!name || !accountNumber || !/^[0-9]{5,30}$/.test(accountNumber) || !accountName) return null;
  return { name, accountNumber, accountName };
}
