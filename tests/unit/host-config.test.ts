import { describe, expect, it } from "vitest";
import { buildHostConfig, resolveHost } from "@/lib/host-config";

const production = {
  CUSTOMER_HOST: "www.fantaf.com",
  SELLER_HOST: "sellers.fantaf.com",
  DRIVER_HOST: "driver.fantaf.com",
  STAFF_HOST: "ops.fantaf.com",
  SUPER_ADMIN_HOST: "admin.fantaf.com",
};

describe("buildHostConfig", () => {
  it("maps each configured address to its app in production", () => {
    const { hosts, problems } = buildHostConfig(production, "production");
    expect(problems).toEqual([]);
    expect(hosts.get("www.fantaf.com")).toBe("customer");
    expect(hosts.get("sellers.fantaf.com")).toBe("seller");
    expect(hosts.get("driver.fantaf.com")).toBe("driver");
    expect(hosts.get("ops.fantaf.com")).toBe("staff");
    expect(hosts.get("admin.fantaf.com")).toBe("super-admin");
    expect(hosts.size).toBe(5);
  });

  it("reports missing variables by name and maps nothing for them in production", () => {
    const { hosts, problems } = buildHostConfig({ CUSTOMER_HOST: "www.fantaf.com" }, "production");
    expect(hosts.size).toBe(1);
    expect(problems).toContain("SELLER_HOST is not set");
    expect(problems).toContain("SUPER_ADMIN_HOST is not set");
  });

  it("uses localhost defaults outside production", () => {
    const { hosts, problems } = buildHostConfig({}, "development");
    expect(problems).toEqual([]);
    expect(hosts.get("sellers.localhost:3000")).toBe("seller");
  });

  it("rejects values that are not plain host names", () => {
    const { hosts, problems } = buildHostConfig(
      { ...production, SELLER_HOST: "https://sellers.fantaf.com/" },
      "production",
    );
    expect(hosts.has("sellers.fantaf.com")).toBe(false);
    expect(problems.some((p) => p.startsWith("SELLER_HOST is not a plain host name"))).toBe(true);
  });

  it("drops an address that two apps share (fails closed)", () => {
    const { hosts, problems } = buildHostConfig(
      { ...production, STAFF_HOST: "sellers.fantaf.com" },
      "production",
    );
    expect(hosts.has("sellers.fantaf.com")).toBe(false);
    expect(problems).toContain("the same address is used by two apps: sellers.fantaf.com");
  });
});

describe("resolveHost", () => {
  const { hosts } = buildHostConfig(production, "production");

  it("ignores case and surrounding spaces", () => {
    expect(resolveHost(hosts, " Sellers.FANTAF.com ")).toBe("seller");
  });

  it("returns null for unknown or missing addresses", () => {
    expect(resolveHost(hosts, "evil.example.com")).toBeNull();
    expect(resolveHost(hosts, null)).toBeNull();
  });
});
