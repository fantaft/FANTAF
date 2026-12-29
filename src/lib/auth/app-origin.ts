import { headers } from "next/headers";

// The address the visitor used (for example https://sellers.fantaf.xyz), taken from the Host header.
export async function appOrigin(): Promise<string> {
  const requestHeaders = await headers();
  const host = requestHeaders.get("host") ?? "localhost";
  const protocol = requestHeaders.get("x-forwarded-proto") ?? (/^(localhost|127\.0\.0\.1)/.test(host) ? "http" : "https");
  return `${protocol}://${host}`;
}
