import { getHostConfig } from "@/lib/server-config";
import { supabaseProblems } from "@/lib/supabase/env";

// Open /api/health in a browser after each Vercel change: "ok": true means every setting is in place.
// It lists the names of missing settings only, never their values.
export const dynamic = "force-dynamic";

export function GET() {
  const problems = [...getHostConfig().problems, ...supabaseProblems()];
  return Response.json(
    { ok: problems.length === 0, problems, service: "fantaf" },
    { status: problems.length === 0 ? 200 : 503 },
  );
}
