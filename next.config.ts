import type { NextConfig } from "next";
import { buildHostConfig } from "./src/lib/host-config";
import { buildRewrites } from "./src/lib/routing";

const nextConfig: NextConfig = {
  poweredByHeader: false,
  async rewrites() {
    const { hosts } = buildHostConfig(process.env, process.env.NODE_ENV);
    return { beforeFiles: [], afterFiles: buildRewrites(hosts), fallback: [] };
  },
  async headers() {
    return [
      {
        source: "/:path*",
        headers: [
          { key: "X-Content-Type-Options", value: "nosniff" },
          { key: "Referrer-Policy", value: "strict-origin-when-cross-origin" },
          { key: "X-Frame-Options", value: "DENY" },
          { key: "Permissions-Policy", value: "geolocation=(self), camera=(self)" },
        ],
      },
    ];
  },
};

export default nextConfig;
