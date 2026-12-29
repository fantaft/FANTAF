import { APP_TIME_ZONE } from "@/lib/format";

// The calendar date (yyyy-mm-dd) in Addis Ababa, the given number of days from today.
export function addisDateOffset(days: number, now: Date = new Date()): string {
  const shifted = new Date(now.getTime() + days * 86_400_000);
  const parts = new Intl.DateTimeFormat("en-CA", {
    timeZone: APP_TIME_ZONE,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).formatToParts(shifted);
  const get = (type: string) => parts.find((part) => part.type === type)?.value ?? "";
  return `${get("year")}-${get("month")}-${get("day")}`;
}

// Shows a yyyy-mm-dd date as dd.mm.yyyy.
export function formatDateOnly(date: string): string {
  const [year, month, day] = date.split("-");
  return `${day}.${month}.${year}`;
}
