import { appManifest } from "@/lib/manifest";

export function GET() {
  return Response.json(appManifest("customer"), {
    headers: { "content-type": "application/manifest+json" },
  });
}
