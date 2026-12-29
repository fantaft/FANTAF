import { appManifest } from "@/lib/manifest";

export function GET() {
  return Response.json(appManifest("super-admin"), {
    headers: { "content-type": "application/manifest+json" },
  });
}
