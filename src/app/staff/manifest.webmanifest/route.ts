import { appManifest } from "@/lib/manifest";

export function GET() {
  return Response.json(appManifest("staff"), {
    headers: { "content-type": "application/manifest+json" },
  });
}
