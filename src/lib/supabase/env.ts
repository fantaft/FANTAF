// Supabase connection from Vercel variables. Returns null until both are set (the site then refuses sign-in).
export type SupabaseEnv = { url: string; key: string };

export function supabaseEnv(env: Readonly<Record<string, string | undefined>> = process.env): SupabaseEnv | null {
  const url = env.NEXT_PUBLIC_SUPABASE_URL?.trim();
  const key = env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY?.trim();
  if (!url || !key) return null;
  return { url, key };
}

// Names of missing variables only (never values), for /api/health.
export function supabaseProblems(env: Readonly<Record<string, string | undefined>> = process.env): string[] {
  const problems: string[] = [];
  if (!env.NEXT_PUBLIC_SUPABASE_URL?.trim()) problems.push("NEXT_PUBLIC_SUPABASE_URL is not set");
  if (!env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY?.trim()) problems.push("NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY is not set");
  return problems;
}
