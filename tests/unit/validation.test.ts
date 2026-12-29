import { describe, expect, it } from "vitest";
import { parseChoice, parseCoordinate, parseEmail, parseInteger, parseTime, parseUuid } from "@/lib/validation/input";
import { parseLoadingPoint, parseProduct, parseSellerRegistration } from "@/lib/validation/seller";

function form(fields: Record<string, string>): FormData {
  const data = new FormData();
  for (const [key, value] of Object.entries(fields)) data.set(key, value);
  return data;
}

describe("input checks", () => {
  it("accepts a plain email and lowercases it", () => {
    expect(parseEmail("Owner@Example.com ")).toBe("owner@example.com");
    expect(parseEmail("not-an-email")).toBeNull();
    expect(parseEmail(null)).toBeNull();
  });

  it("checks whole numbers within limits", () => {
    expect(parseInteger("5", 1, 10)).toBe(5);
    expect(parseInteger("0", 1, 10)).toBeNull();
    expect(parseInteger("5.5", 1, 10)).toBeNull();
    expect(parseInteger("11", 1, 10)).toBeNull();
  });

  it("checks coordinates and times", () => {
    expect(parseCoordinate("9.0105", 90)).toBe(9.0105);
    expect(parseCoordinate("95", 90)).toBeNull();
    expect(parseTime("07:30")).toBe("07:30");
    expect(parseTime("24:00")).toBeNull();
  });

  it("checks choices and ids", () => {
    expect(parseChoice("cement", ["cement", "steel"] as const)).toBe("cement");
    expect(parseChoice("wood", ["cement", "steel"] as const)).toBeNull();
    expect(parseUuid("00000000-0000-0000-0000-000000000001")).toBe("00000000-0000-0000-0000-000000000001");
    expect(parseUuid("nope")).toBeNull();
  });
});

describe("seller registration", () => {
  const valid = { businessName: "Abebe Cement", tin: "0012345678", phone: "+251 911 000 000", address: "Bole, Addis Ababa" };

  it("accepts a complete form", () => {
    expect(parseSellerRegistration(form(valid))).toEqual({
      businessName: "Abebe Cement",
      tin: "0012345678",
      phone: "+251 911 000 000",
      address: "Bole, Addis Ababa",
    });
  });

  it("refuses a TIN that is not ten digits and a bad phone number", () => {
    expect(parseSellerRegistration(form({ ...valid, tin: "123" }))).toBeNull();
    expect(parseSellerRegistration(form({ ...valid, tin: "12345678ab" }))).toBeNull();
    expect(parseSellerRegistration(form({ ...valid, phone: "call me" }))).toBeNull();
  });
});

describe("product form", () => {
  const valid = {
    name: "Dangote Cement 50kg",
    category: "cement",
    unit: "bag",
    weightKg: "50",
    priceBirr: "825.50",
    minimumOrder: "10",
    stock: "200",
    active: "on",
  };

  it("converts the birr price to santim and reads the tick box", () => {
    expect(parseProduct(form(valid))).toMatchObject({ priceSantim: 82550, weightPerUnitKg: 50, active: true, id: null });
  });

  it("treats an unticked box as not listed and accepts zero stock", () => {
    expect(parseProduct(form({ ...valid, active: "", stock: "0" }))).toMatchObject({ active: false, stock: 0 });
  });

  it("refuses an unknown category, a zero price and a bad id", () => {
    expect(parseProduct(form({ ...valid, category: "wood" }))).toBeNull();
    expect(parseProduct(form({ ...valid, priceBirr: "0" }))).toBeNull();
    expect(parseProduct(form({ ...valid, id: "abc" }))).toBeNull();
  });
});

describe("loading point form", () => {
  const valid = {
    name: "Mugher gate",
    address: "Mugher, Addis Ababa",
    lat: "9.0105",
    lng: "38.7613",
    opensAt: "07:00",
    closesAt: "18:00",
    dailyTruckLimit: "12",
    active: "on",
  };

  it("accepts a valid point", () => {
    expect(parseLoadingPoint(form(valid))).toMatchObject({ lat: 9.0105, lng: 38.7613, dailyTruckLimit: 12 });
  });

  it("refuses a closing time before the opening time", () => {
    expect(parseLoadingPoint(form({ ...valid, closesAt: "06:00" }))).toBeNull();
  });
});
