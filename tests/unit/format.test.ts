import { describe, expect, it } from "vitest";
import { formatDate, formatEtbFromSantim } from "@/lib/format";

describe("formatEtbFromSantim", () => {
  it("shows birr with two santim digits and thousands separators", () => {
    expect(formatEtbFromSantim(0)).toBe("ETB 0.00");
    expect(formatEtbFromSantim(5)).toBe("ETB 0.05");
    expect(formatEtbFromSantim(123450)).toBe("ETB 1,234.50");
    expect(formatEtbFromSantim(123456789)).toBe("ETB 1,234,567.89");
  });

  it("shows negative amounts with a leading minus", () => {
    expect(formatEtbFromSantim(-250)).toBe("-ETB 2.50");
  });

  it("refuses fractional santim instead of rounding them", () => {
    expect(() => formatEtbFromSantim(10.5)).toThrow(RangeError);
  });
});

describe("formatDate", () => {
  it("shows dd.mm.yyyy", () => {
    expect(formatDate(new Date("2026-03-05T09:00:00Z"))).toBe("05.03.2026");
  });

  it("uses Addis Ababa time, so late evening UTC is already the next day", () => {
    // 23:30 UTC on 28 December is 02:30 on 29 December in Addis Ababa (UTC+3).
    expect(formatDate(new Date("2026-12-28T23:30:00Z"))).toBe("29.12.2026");
  });
});
