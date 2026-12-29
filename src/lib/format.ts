export const APP_TIME_ZONE = "Africa/Addis_Ababa";

// Money is stored as whole santim (1 ETB = 100 santim) so no rounding happens in the database or the browser.
export function formatEtbFromSantim(santim: number): string {
  if (!Number.isSafeInteger(santim)) throw new RangeError("Amount must be a whole number of santim");
  const sign = santim < 0 ? "-" : "";
  const absolute = Math.abs(santim);
  const birr = Math.floor(absolute / 100);
  const cents = String(absolute % 100).padStart(2, "0");
  const grouped = new Intl.NumberFormat("en-US").format(birr);
  return `${sign}ETB ${grouped}.${cents}`;
}

// Dates are shown as dd.mm.yyyy in Addis Ababa time, whatever the server's time zone.
export function formatDate(date: Date): string {
  const parts = new Intl.DateTimeFormat("en-GB", {
    timeZone: APP_TIME_ZONE,
    day: "2-digit",
    month: "2-digit",
    year: "numeric",
  }).formatToParts(date);
  const pick = (type: Intl.DateTimeFormatPartTypes) => parts.find((p) => p.type === type)?.value ?? "";
  return `${pick("day")}.${pick("month")}.${pick("year")}`;
}
