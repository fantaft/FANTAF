import type { NextRequest } from "next/server";
import { completeSignIn } from "@/lib/auth/callback";

// Opened from the emailed sign-in link.
export const dynamic = "force-dynamic";

export function GET(request: NextRequest) {
  return completeSignIn(request);
}
