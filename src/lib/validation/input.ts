// Checks for text typed into forms. Each returns the cleaned value, or null when it is not acceptable.
export function parseText(value: FormDataEntryValue | null, min: number, max: number): string | null {
  if (typeof value !== "string") return null;
  const text = value.trim();
  return text.length >= min && text.length <= max ? text : null;
}

export function parseEmail(value: FormDataEntryValue | null): string | null {
  const email = parseText(value, 3, 254)?.toLowerCase();
  return email && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) ? email : null;
}

export function parseInteger(value: FormDataEntryValue | null, min: number, max: number): number | null {
  const text = parseText(value, 1, 12);
  if (!text || !/^-?\d+$/.test(text)) return null;
  const number = Number(text);
  return number >= min && number <= max ? number : null;
}

// Percentage or decimal with at most two places, e.g. "10" or "7.5".
export function parseDecimal(value: FormDataEntryValue | null, min: number, max: number): number | null {
  const text = parseText(value, 1, 12);
  if (!text || !/^\d{1,3}(\.\d{1,2})?$/.test(text)) return null;
  const number = Number(text);
  return number >= min && number <= max ? number : null;
}

// Latitude or longitude with up to six decimal places.
export function parseCoordinate(value: FormDataEntryValue | null, limit: number): number | null {
  const text = parseText(value, 1, 16);
  if (!text || !/^-?\d{1,3}(\.\d{1,6})?$/.test(text)) return null;
  const number = Number(text);
  return Math.abs(number) <= limit ? number : null;
}

// Time of day as HH:MM (24 hour).
export function parseTime(value: FormDataEntryValue | null): string | null {
  const text = parseText(value, 5, 5);
  return text && /^([01]\d|2[0-3]):[0-5]\d$/.test(text) ? text : null;
}

export function parseChoice<T extends string>(value: FormDataEntryValue | null, choices: readonly T[]): T | null {
  const text = parseText(value, 1, 40);
  return text && (choices as readonly string[]).includes(text) ? (text as T) : null;
}

export function parseUuid(value: FormDataEntryValue | null): string | null {
  const text = parseText(value, 36, 36);
  return text && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(text) ? text : null;
}

// Checkboxes send "on" when ticked and nothing when not.
export function parseFlag(value: FormDataEntryValue | null): boolean {
  return value === "on";
}
