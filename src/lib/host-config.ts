import { APP_KEYS, APPS, type AppKey } from "./apps";

export type HostMap = ReadonlyMap<string, AppKey>;

export type HostConfig = {
  hosts: HostMap;
  // Names of problems only (never values), shown on /api/health for the owner.
  problems: string[];
};

const HOST_PATTERN = /^[a-z0-9-]+(\.[a-z0-9-]+)*(:\d{1,5})?$/;

export function normaliseHost(raw: string): string {
  return raw.trim().toLowerCase();
}

// Builds the address -> app map from environment variables. In production every variable is required;
// locally the *.localhost defaults are used. Duplicate or malformed addresses are dropped (fail closed).
export function buildHostConfig(
  env: Readonly<Record<string, string | undefined>>,
  nodeEnv: string | undefined,
): HostConfig {
  const hosts = new Map<string, AppKey>();
  const problems: string[] = [];
  const seen = new Map<string, number>();

  for (const key of APP_KEYS) {
    const app = APPS[key];
    const configured = env[app.hostEnv];
    let host: string | undefined;

    if (configured !== undefined && configured.trim() !== "") {
      host = normaliseHost(configured);
    } else if (nodeEnv !== "production") {
      host = app.devHost;
    } else {
      problems.push(`${app.hostEnv} is not set`);
      continue;
    }

    if (!HOST_PATTERN.test(host)) {
      problems.push(`${app.hostEnv} is not a plain host name (remove https:// and any path)`);
      continue;
    }
    seen.set(host, (seen.get(host) ?? 0) + 1);
    hosts.set(host, key);
  }

  for (const [host, count] of seen) {
    if (count > 1) {
      hosts.delete(host);
      problems.push(`the same address is used by two apps: ${host}`);
    }
  }

  return { hosts, problems };
}

export function resolveHost(hosts: HostMap, hostHeader: string | null): AppKey | null {
  if (!hostHeader) return null;
  return hosts.get(normaliseHost(hostHeader)) ?? null;
}
