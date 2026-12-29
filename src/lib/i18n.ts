import en from "../../messages/en.json";
import am from "../../messages/am.json";

export const LOCALES = ["en", "am"] as const;
export type Locale = (typeof LOCALES)[number];
export const DEFAULT_LOCALE: Locale = "en";

export type MessageKey = keyof typeof en;

const dictionaries: Record<Locale, Record<string, string>> = { en, am };

export function translate(locale: Locale, key: MessageKey): string {
  return dictionaries[locale][key] ?? dictionaries[DEFAULT_LOCALE][key] ?? key;
}

export function messageKeys(locale: Locale): string[] {
  return Object.keys(dictionaries[locale]);
}

// Text for server and client components on the default language. Keys are checked at compile time.
export function t(key: MessageKey): string {
  return translate(DEFAULT_LOCALE, key);
}
