import { NextResponse, type NextRequest } from "next/server";
import { getHostConfig } from "@/lib/server-config";
import { decideAccess } from "@/lib/routing";
import { refreshSession } from "@/lib/supabase/session-proxy";

// Blocks unknown addresses and direct use of app folders, and keeps sign-ins fresh.
// The per-address rewrites are in next.config.ts.
export async function proxy(request: NextRequest) {
  const access = decideAccess(getHostConfig().hosts, request.headers.get("host"), request.nextUrl.pathname);

  if (access === "not-found") {
    return new NextResponse("Not found", {
      status: 404,
      headers: { "content-type": "text/plain; charset=utf-8" },
    });
  }
  return refreshSession(request, NextResponse.next());
}

export const config = {
  matcher: ["/((?!_next/static|_next/image|favicon.ico).*)"],
};
