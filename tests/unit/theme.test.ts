import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { describe, expect, it } from "vitest";
import { theme } from "@/lib/theme";

describe("theme", () => {
  it("uses the same colours in CSS as in src/lib/theme.ts", () => {
    const css = readFileSync(fileURLToPath(new URL("../../src/app/globals.css", import.meta.url)), "utf8");
    const fromCss = Object.fromEntries(
      [...css.matchAll(/--color-([a-z]+):\s*(#[0-9A-Fa-f]{6});/g)].map((m) => [m[1], m[2].toUpperCase()]),
    );
    for (const [name, hex] of Object.entries(theme)) {
      expect(fromCss[name], name).toBe(hex);
    }
  });
});
