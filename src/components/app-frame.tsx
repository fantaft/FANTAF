import Link from "next/link";
import type { ReactNode } from "react";
import { APPS, type AppKey } from "@/lib/apps";
import { getCurrentUser } from "@/lib/auth-guard";
import { signOut } from "@/lib/actions/session";
import { t, type MessageKey } from "@/lib/i18n";

// Links shown under the header for each address.
const NAV: Partial<Record<AppKey, { href: string; label: MessageKey }[]>> = {
  customer: [
    { href: "/", label: "nav.market" },
    { href: "/company", label: "nav.company" },
    { href: "/cart", label: "nav.cart" },
    { href: "/orders", label: "nav.orders" },
  ],
  "super-admin": [
    { href: "/sellers", label: "nav.sellers" },
    { href: "/companies", label: "nav.companies" },
    { href: "/payments", label: "nav.payments" },
  ],
};

// Header and frame shared by the pages of one address. Shows sign in or sign out.
export async function AppFrame({ app, children }: { app: AppKey; children: ReactNode }) {
  const user = await getCurrentUser();
  return (
    <div className="flex min-h-screen flex-col">
      <header className="bg-charcoal text-white">
        <div className="flex flex-wrap items-center justify-between gap-4 px-4 py-3 sm:px-6">
          <div className="flex items-center gap-3">
            <span aria-hidden="true" className="h-6 w-1.5 rounded bg-primary" />
            <span className="text-lg font-bold tracking-wide">{t("app.name")}</span>
          </div>
          <div className="flex items-center gap-4 text-sm">
            <span className="text-white/80">{APPS[app].label}</span>
            {user ? (
              <form action={signOut}>
                <button type="submit" className="underline underline-offset-4">{t("auth.signOut")}</button>
              </form>
            ) : (
              <Link href="/sign-in" className="underline underline-offset-4">{t("nav.signIn")}</Link>
            )}
          </div>
        </div>
        {NAV[app] && (
          <nav aria-label={APPS[app].label} className="flex flex-wrap gap-4 px-4 pb-3 text-sm sm:px-6">
            {NAV[app]?.map((link) => (
              <Link key={link.href} href={link.href} className="text-white/90 underline-offset-4 hover:underline">
                {t(link.label)}
              </Link>
            ))}
          </nav>
        )}
        <div className="h-1 bg-primary" />
      </header>
      <main className="flex-1 px-4 py-8 sm:px-6">{children}</main>
    </div>
  );
}
