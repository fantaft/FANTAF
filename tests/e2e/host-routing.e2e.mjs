// End-to-end checks against a running production build (started by scripts/e2e.mjs).
// Requests set the Host header directly, so each address can be tested without DNS.
import { request } from "node:http";
import { describe, it } from "node:test";
import assert from "node:assert/strict";

const BASE = new URL(process.env.E2E_BASE_URL ?? "http://127.0.0.1:3100");

function get(path, host) {
  return new Promise((resolve, reject) => {
    const req = request(
      { host: BASE.hostname, port: BASE.port, path, method: "GET", headers: host ? { host } : {} },
      (res) => {
        let body = "";
        res.setEncoding("utf8");
        res.on("data", (chunk) => (body += chunk));
        res.on("end", () => resolve({ status: res.statusCode, headers: res.headers, body }));
      },
    );
    req.on("error", reject);
    req.end();
  });
}

const HOSTS = {
  customer: "www.fantaf.test",
  seller: "sellers.fantaf.test",
  driver: "driver.fantaf.test",
  staff: "ops.fantaf.test",
  admin: "admin.fantaf.test",
};

describe("addresses", () => {
  it("serves the customer front page on its address", async () => {
    const res = await get("/", HOSTS.customer);
    assert.equal(res.status, 200);
    assert.match(res.body, /Customer portal/);
  });

  it("asks a visitor to sign in on a guarded address (nobody is signed in yet)", async () => {
    const res = await get("/", HOSTS.seller);
    assert.equal(res.status, 200);
    assert.match(res.body, /Please sign in to continue\./);
    assert.doesNotMatch(res.body, /Seller portal/);
  });

  it("refuses the staff and admin screens to visitors who are not signed in", async () => {
    for (const host of [HOSTS.staff, HOSTS.admin]) {
      const res = await get("/", host);
      assert.equal(res.status, 200);
      assert.match(res.body, /Please sign in to continue\./);
    }
  });

  it("ignores letter case in the address", async () => {
    const res = await get("/", "WWW.FANTAF.TEST");
    assert.equal(res.status, 200);
    assert.match(res.body, /Customer portal/);
  });

  it("answers 404 for an address that is not one of ours", async () => {
    const res = await get("/", "evil.example.net");
    assert.equal(res.status, 404);
    assert.equal(res.body, "Not found");
  });

  it("answers 404 when a visitor types another app's folder", async () => {
    assert.equal((await get("/super-admin", HOSTS.customer)).status, 404);
    assert.equal((await get("/seller", HOSTS.customer)).status, 404);
    assert.equal((await get("/customer", HOSTS.seller)).status, 404);
  });

  it("gives each address its own home-screen manifest", async () => {
    const res = await get("/manifest.webmanifest", HOSTS.seller);
    assert.equal(res.status, 200);
    assert.equal(JSON.parse(res.body).name, "FANTAF Sellers");
  });

  it("answers the health check on any address", async () => {
    const res = await get("/api/health", "unknown.example.net");
    assert.equal(res.status, 200);
    assert.deepEqual(JSON.parse(res.body), { ok: true, problems: [], service: "fantaf" });
  });

  it("sends the security headers", async () => {
    const res = await get("/", HOSTS.customer);
    assert.equal(res.headers["x-frame-options"], "DENY");
    assert.equal(res.headers["x-content-type-options"], "nosniff");
    assert.equal(res.headers["x-powered-by"], undefined);
  });

  it("uses the Fantaf not-found page for unknown pages on a valid address", async () => {
    const res = await get("/no-such-page", HOSTS.customer);
    assert.equal(res.status, 404);
    assert.match(res.body, /This page was not found\./);
  });
});

describe("sign-in and seller screens", () => {
  it("shows the emailed-link sign-in form on the seller and staff addresses", async () => {
    for (const host of [HOSTS.seller, HOSTS.staff]) {
      const res = await get("/sign-in", host);
      assert.equal(res.status, 200);
      assert.match(res.body, /Send sign-in link/);
      assert.match(res.body, /name="email"/);
    }
  });

  it("shows the Super Admin password sign-in (the database is unreachable in tests)", async () => {
    const res = await get("/sign-in", HOSTS.admin);
    assert.equal(res.status, 200);
    assert.match(res.body, /name="password"/);
    assert.match(res.body, /name="email"/);
    assert.doesNotMatch(res.body, /Send sign-in link/);
  });

  it("sends a bad sign-in callback back to sign-in with a link error", async () => {
    const res = await get("/auth/callback", HOSTS.seller);
    assert.ok([302, 307].includes(res.status), `status ${res.status}`);
    assert.match(res.headers.location, /\/sign-in\?error=link$/);
  });

  it("shows the sign-in link message on the sign-in page after a bad link", async () => {
    const res = await get("/sign-in?error=link", HOSTS.seller);
    assert.match(res.body, /invalid or has expired/);
  });

  it("shows the public market to visitors (empty when the database is unreachable)", async () => {
    const res = await get("/", HOSTS.customer);
    assert.equal(res.status, 200);
    assert.match(res.body, /Materials from verified sellers/);
  });

  it("answers the health check as ok once every setting is present", async () => {
    const res = await get("/api/health", HOSTS.customer);
    assert.equal(res.status, 200);
    assert.equal(JSON.parse(res.body).ok, true);
  });
});

describe("customer company, cart and orders", () => {
  it("asks visitors to sign in before they can use the cart, orders or company page", async () => {
    for (const path of ["/cart", "/orders", "/company"]) {
      const res = await get(path, HOSTS.customer);
      assert.equal(res.status, 200, path);
      assert.match(res.body, /Please sign in to continue\./, path);
    }
  });

  it("shows the market with a sign-in prompt in place of the add-to-cart buttons", async () => {
    const res = await get("/", HOSTS.customer);
    assert.doesNotMatch(res.body, /Add to cart/);
  });

  it("asks visitors to sign in on the Super Admin payments and companies pages", async () => {
    for (const path of ["/payments", "/companies"]) {
      const res = await get(path, HOSTS.admin);
      assert.equal(res.status, 200, path);
      assert.match(res.body, /Please sign in to continue\./, path);
    }
  });
});
