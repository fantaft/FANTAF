import { describe, expect, it } from "vitest";
import { addisDateOffset, formatDateOnly } from "@/lib/dates";
import { parseBankDetails, parseDateOnly, parseQuantity, parseTransferReference } from "@/lib/validation/order";

function form(fields: Record<string, string>): FormData {
  const data = new FormData();
  for (const [key, value] of Object.entries(fields)) data.set(key, value);
  return data;
}

describe("Addis Ababa dates", () => {
  it("counts days in Addis Ababa time, even late at night UTC", () => {
    // 23:30 UTC on 29 Dec is already 02:30 on 30 Dec in Addis Ababa (UTC+3).
    const lateUtc = new Date("2026-12-29T23:30:00Z");
    expect(addisDateOffset(0, lateUtc)).toBe("2026-12-30");
    expect(addisDateOffset(1, lateUtc)).toBe("2026-12-31");
    expect(addisDateOffset(-1, lateUtc)).toBe("2026-12-29");
  });

  it("shows a date as dd.mm.yyyy", () => {
    expect(formatDateOnly("2027-01-05")).toBe("05.01.2027");
  });
});

describe("order form checks", () => {
  it("accepts a real calendar date only", () => {
    expect(parseDateOnly("2027-02-28")).toBe("2027-02-28");
    expect(parseDateOnly("2027-02-30")).toBeNull();
    expect(parseDateOnly("28/02/2027")).toBeNull();
    expect(parseDateOnly(null)).toBeNull();
  });

  it("accepts a quantity of zero (remove) and whole numbers", () => {
    expect(parseQuantity("0")).toBe(0);
    expect(parseQuantity("12")).toBe(12);
    expect(parseQuantity("1.5")).toBeNull();
    expect(parseQuantity("-3")).toBeNull();
  });

  it("requires a transfer reference of 3 to 60 characters", () => {
    expect(parseTransferReference("TRF-0001")).toBe("TRF-0001");
    expect(parseTransferReference("ab")).toBeNull();
  });

  it("checks bank details: digits-only account number", () => {
    expect(
      parseBankDetails(form({ bankName: "Commercial Bank of Ethiopia", accountNumber: "1000123456789", accountName: "FANTAF PLC" })),
    ).toEqual({ name: "Commercial Bank of Ethiopia", accountNumber: "1000123456789", accountName: "FANTAF PLC" });
    expect(parseBankDetails(form({ bankName: "CBE", accountNumber: "10-00", accountName: "FANTAF" }))).toBeNull();
    expect(parseBankDetails(form({ bankName: "CBE", accountNumber: "1234", accountName: "FANTAF" }))).toBeNull();
  });
});
