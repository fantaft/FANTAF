import type { MetadataRoute } from "next";
import { APPS, type AppKey } from "@/lib/apps";
import { theme } from "@/lib/theme";

// Home-screen web app settings for one address (PLAN.md section 3). Icons come from the owner's logo later.
export function appManifest(app: AppKey): MetadataRoute.Manifest {
  return {
    name: APPS[app].label,
    short_name: "FANTAF",
    start_url: "/",
    scope: "/",
    display: "standalone",
    lang: "en",
    background_color: theme.background,
    theme_color: theme.charcoal,
  };
}
