// Builds the app with five test addresses, starts it, runs tests/e2e, then stops the server.
// The address rewrites are written into the build, so the build needs the same variables as the server.
import { spawn } from "node:child_process";
import { setTimeout as sleep } from "node:timers/promises";

const PORT = process.env.E2E_PORT ?? "3100";
const BASE = `http://127.0.0.1:${PORT}`;
const TEST_ENV = {
  ...process.env,
  NODE_ENV: "production",
  CUSTOMER_HOST: "www.fantaf.test",
  SELLER_HOST: "sellers.fantaf.test",
  DRIVER_HOST: "driver.fantaf.test",
  STAFF_HOST: "ops.fantaf.test",
  SUPER_ADMIN_HOST: "admin.fantaf.test",
  // Closed local port: Supabase calls fail fast, so the pages show their empty or signed-out state.
  NEXT_PUBLIC_SUPABASE_URL: "http://127.0.0.1:9",
  NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY: "e2e-publishable-key",
};

function run(command, args, options) {
  return new Promise((resolve) => {
    const child = spawn(command, args, { stdio: "inherit", ...options });
    child.on("exit", (code) => resolve(code ?? 1));
  });
}

const buildCode = await run("node_modules/.bin/next", ["build"], { env: TEST_ENV });
if (buildCode !== 0) process.exit(buildCode);

const server = spawn("node_modules/.bin/next", ["start", "-p", PORT, "-H", "127.0.0.1"], {
  env: TEST_ENV,
  stdio: ["ignore", "inherit", "inherit"],
});

let exitCode = 1;
try {
  let up = false;
  for (let attempt = 0; attempt < 60 && !up; attempt++) {
    try {
      up = (await fetch(`${BASE}/api/health`)).ok;
    } catch {
      // not up yet
    }
    if (!up) await sleep(500);
  }
  if (!up) throw new Error("server did not start");

  exitCode = await run(process.execPath, ["--test", "--test-reporter=spec", "tests/e2e/host-routing.e2e.mjs"], {
    env: { ...process.env, E2E_BASE_URL: BASE },
  });
} finally {
  server.kill("SIGTERM");
}
process.exit(exitCode);
