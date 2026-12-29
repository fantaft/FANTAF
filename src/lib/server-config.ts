import { buildHostConfig, type HostConfig } from "@/lib/host-config";

let cached: HostConfig | undefined;

// The address map for this server instance, built once from the environment (Vercel variables in production).
export function getHostConfig(): HostConfig {
  cached ??= buildHostConfig(process.env, process.env.NODE_ENV);
  return cached;
}
