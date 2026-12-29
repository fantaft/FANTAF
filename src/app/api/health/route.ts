import { getHostConfig } from "@/lib/server-config";

// Open /api/health in a browser after each Vercel change: "ok": true means every address is configured.
// It lists the names of missing settings only, never their values.
export const dynamic = "force-dynamic";

export function GET() {
  const { problems } = getHostConfig();
  return Response.json(
    { ok: problems.length === 0, problems, service: "fantaf" },
    { status: problems.length === 0 ? 200 : 503 },
  );
}
