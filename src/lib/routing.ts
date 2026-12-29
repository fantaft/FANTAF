import { APPS, INTERNAL_FOLDERS } from "./apps";
import { resolveHost, type HostMap } from "./host-config";

// Addresses served without any app folder (the health check).
const PASS_THROUGH = ["/api/health"];

export type RewriteRule = {
  source: string;
  has: { type: "host"; value: string }[];
  destination: string;
};

// One Next.js rewrite per address: sellers.fantaf.com/products is served by the folder /seller/products.
// The visitor's address does not change. Rewrites are built at build time from the environment variables.
export function buildRewrites(hosts: HostMap): RewriteRule[] {
  return [...hosts].map(([host, app]) => ({
    source: "/:path*",
    has: [{ type: "host", value: host }],
    destination: `/${APPS[app].folder}/:path*`,
  }));
}

export type AccessDecision = "allow" | "not-found";

// Refuses unknown addresses, and any visitor who types an app folder (for example /super-admin on the customer
// address). Everything else continues to the rewrite for that address.
export function decideAccess(hosts: HostMap, hostHeader: string | null, pathname: string): AccessDecision {
  if (PASS_THROUGH.includes(pathname)) return "allow";
  if (!resolveHost(hosts, hostHeader)) return "not-found";
  const firstSegment = pathname.split("/")[1] ?? "";
  if (INTERNAL_FOLDERS.includes(firstSegment)) return "not-found";
  return "allow";
}
