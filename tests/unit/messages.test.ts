import { describe, expect, it } from "vitest";
import { ERROR_CODES } from "@/lib/errors";
import { messageKeys, translate } from "@/lib/i18n";
import { APP_KEYS, APPS } from "@/lib/apps";

describe("messages", () => {
  it("has the same keys in English and Amharic", () => {
    expect(messageKeys("am").sort()).toEqual(messageKeys("en").sort());
  });

  it("has a message in both languages for every error code", () => {
    for (const code of Object.keys(ERROR_CODES)) {
      for (const locale of ["en", "am"] as const) {
        const text = translate(locale, `errors.${code}` as "errors.INTERNAL");
        expect(text, `${locale} errors.${code}`).not.toBe(`errors.${code}`);
      }
    }
  });

  it("has a title for every address", () => {
    for (const app of APP_KEYS) {
      expect(translate("en", `app.${app}.title` as "app.staff.title")).not.toMatch(/^app\./);
      expect(APPS[app].label.length).toBeGreaterThan(0);
    }
  });
});
