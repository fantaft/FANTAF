import { appManifest } from "@/lib/manifest";

export function GET() {
  return Response.json(appManifest("driver"), {
    headers: { "content-type": "application/manifest+json" },
  });
}
