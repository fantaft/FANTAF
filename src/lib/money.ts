// Money is stored as whole santim (1 birr = 100 santim). Forms take birr; this converts it safely.
// Returns null for anything that is not a positive amount with at most two decimals.
export function parseBirrToSantim(input: string): number | null {
  const text = input.trim().replace(/,/g, "");
  if (!/^\d{1,9}(\.\d{1,2})?$/.test(text)) return null;
  const [whole, fraction = ""] = text.split(".");
  const santim = Number(whole) * 100 + Number(fraction.padEnd(2, "0"));
  return Number.isSafeInteger(santim) && santim > 0 ? santim : null;
}
