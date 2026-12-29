import { appManifest } from "@/lib/manifest";

export function GET() {
  return Response.json(appManifest("seller"), {
    headers: { "content-type": "application/manifest+json" },
  });
}
