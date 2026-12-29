import { describe, expect, it } from "vitest";
import { supabaseEnv, supabaseProblems } from "@/lib/supabase/env";

describe("Supabase settings", () => {
  it("lists the names of missing settings, never values", () => {
    expect(supabaseProblems({})).toEqual([
      "NEXT_PUBLIC_SUPABASE_URL is not set",
      "NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY is not set",
    ]);
  });

  it("reads both settings when present", () => {
    const env = { NEXT_PUBLIC_SUPABASE_URL: "https://x.supabase.co", NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY: "k" };
    expect(supabaseProblems(env)).toEqual([]);
    expect(supabaseEnv(env)).toEqual({ url: "https://x.supabase.co", key: "k" });
    expect(supabaseEnv({})).toBeNull();
  });
});
