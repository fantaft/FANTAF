import { NextResponse, type NextRequest } from "next/server";
import { getHostConfig } from "@/lib/server-config";
import { decideAccess } from "@/lib/routing";

// Blocks unknown addresses and direct use of app folders. The per-address rewrites are in next.config.ts.
export function proxy(request: NextRequest) {
  const access = decideAccess(
    getHostConfig().hosts,
    request.headers.get("host"),
    request.nextUrl.pathname,
  );

  if (access === "not-found") {
    return new NextResponse("Not found", {
      status: 404,
      headers: { "content-type": "text/plain; charset=utf-8" },
    });
  }
  return NextResponse.next();
}

export const config = {
  matcher: ["/((?!_next/static|_next/image|favicon.ico).*)"],
};
