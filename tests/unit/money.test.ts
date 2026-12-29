import { describe, expect, it } from "vitest";
import { parseBirrToSantim } from "@/lib/money";

describe("parseBirrToSantim", () => {
  it("converts birr to whole santim", () => {
    expect(parseBirrToSantim("12")).toBe(1200);
    expect(parseBirrToSantim("12.5")).toBe(1250);
    expect(parseBirrToSantim("12.05")).toBe(1205);
    expect(parseBirrToSantim("1,250.75")).toBe(125075);
    expect(parseBirrToSantim(" 0.01 ")).toBe(1);
  });

  it("refuses zero, negative, too many decimals and words", () => {
    expect(parseBirrToSantim("0")).toBeNull();
    expect(parseBirrToSantim("0.00")).toBeNull();
    expect(parseBirrToSantim("-5")).toBeNull();
    expect(parseBirrToSantim("12.345")).toBeNull();
    expect(parseBirrToSantim("ten")).toBeNull();
    expect(parseBirrToSantim("")).toBeNull();
  });

  it("refuses amounts too large to store safely", () => {
    expect(parseBirrToSantim("1000000000")).toBeNull();
  });
});
