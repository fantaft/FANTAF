import { SignInPage } from "@/components/auth/sign-in-page";

// Never prerender: the screen depends on the visitor's session.
export const dynamic = "force-dynamic";

export default async function Page({ searchParams }: { searchParams: Promise<{ error?: string }> }) {
  const { error } = await searchParams;
  return <SignInPage linkError={error === "link"} />;
}
