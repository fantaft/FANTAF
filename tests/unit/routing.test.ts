import { describe, expect, it } from "vitest";
import { buildHostConfig } from "@/lib/host-config";
import { buildRewrites, decideAccess } from "@/lib/routing";

const production = {
  CUSTOMER_HOST: "www.fantaf.com",
  SELLER_HOST: "sellers.fantaf.com",
  DRIVER_HOST: "driver.fantaf.com",
  STAFF_HOST: "ops.fantaf.com",
  SUPER_ADMIN_HOST: "admin.fantaf.com",
};
const { hosts } = buildHostConfig(production, "production");

describe("buildRewrites", () => {
  it("creates one host-conditional rewrite per address into its folder", () => {
    const rewrites = buildRewrites(hosts);
    expect(rewrites).toHaveLength(5);
    expect(rewrites).toContainEqual({
      source: "/:path*",
      has: [{ type: "host", value: "sellers.fantaf.com" }],
      destination: "/seller/:path*",
    });
    expect(rewrites).toContainEqual({
      source: "/:path*",
      has: [{ type: "host", value: "admin.fantaf.com" }],
      destination: "/super-admin/:path*",
    });
  });
});

describe("decideAccess", () => {
  it("allows the front page and deeper pages on a known address", () => {
    expect(decideAccess(hosts, "sellers.fantaf.com", "/")).toBe("allow");
    expect(decideAccess(hosts, "driver.fantaf.com", "/trips/42")).toBe("allow");
  });

  it("refuses unknown addresses", () => {
    expect(decideAccess(hosts, "fantaf.example.net", "/")).toBe("not-found");
    expect(decideAccess(hosts, null, "/")).toBe("not-found");
  });

  it("refuses visitors who type another app's folder, on any address", () => {
    expect(decideAccess(hosts, "www.fantaf.com", "/super-admin")).toBe("not-found");
    expect(decideAccess(hosts, "www.fantaf.com", "/seller/orders")).toBe("not-found");
    expect(decideAccess(hosts, "ops.fantaf.com", "/customer")).toBe("not-found");
  });

  it("does not treat similar names as internal folders", () => {
    expect(decideAccess(hosts, "www.fantaf.com", "/sellers-guide")).toBe("allow");
  });

  it("lets the health check through on any address", () => {
    expect(decideAccess(hosts, "unknown.example.net", "/api/health")).toBe("allow");
  });
});
