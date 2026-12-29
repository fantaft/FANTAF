import Link from "next/link";
import type { ReactNode } from "react";
import { ADMIN_NAV } from "@/lib/admin-nav";
import { signOut } from "@/lib/actions/session";
import { getCurrentUser } from "@/lib/auth-guard";
import { t } from "@/lib/i18n";

// The Super Admin console: a top bar, a sidebar with sections (like an account admin center), and the page.
export async function AdminConsole({ children }: { children: ReactNode }) {
  const user = await getCurrentUser();
  return (
    <div className="flex min-h-screen flex-col bg-[#f4f6f8] text-charcoal">
      <header className="flex items-center justify-between gap-4 border-b border-black/10 bg-white px-4 py-3 sm:px-6">
        <div className="flex items-center gap-3">
          <span aria-hidden="true" className="h-6 w-1.5 rounded bg-primary" />
          <span className="text-lg font-bold tracking-wide">{t("app.name")}</span>
          <span className="hidden border-l border-black/15 pl-3 text-base text-charcoal/80 sm:inline">{t("console.brand")}</span>
        </div>
        <div className="flex items-center gap-4 text-sm">
          {user ? (
            <>
              <span aria-hidden="true" className="flex h-8 w-8 items-center justify-center rounded-full bg-primary text-xs font-bold text-white">
                SA
              </span>
              <form action={signOut}>
                <button type="submit" className="font-semibold text-primary underline underline-offset-4">
                  {t("auth.signOut")}
                </button>
              </form>
            </>
          ) : (
            <Link href="/sign-in" className="font-semibold text-primary underline underline-offset-4">
              {t("nav.signIn")}
            </Link>
          )}
        </div>
      </header>

      <div className="flex flex-1 flex-col md:flex-row">
        <nav aria-label={t("console.brand")} className="border-b border-black/10 bg-white md:w-64 md:shrink-0 md:border-b-0 md:border-r">
          <div className="flex gap-6 overflow-x-auto px-4 py-3 md:flex-col md:gap-6 md:px-3 md:py-5">
            {ADMIN_NAV.map((section) => (
              <div key={section.group} className="shrink-0 space-y-1">
                <p className="px-2 text-xs font-semibold uppercase tracking-wide text-charcoal/60">{t(section.group)}</p>
                {section.links.map((link) => (
                  <Link
                    key={link.href}
                    href={link.href}
                    className="block whitespace-nowrap rounded-md px-2 py-1.5 text-sm font-medium text-charcoal hover:bg-primary/10 hover:text-primary"
                  >
                    {t(link.label)}
                  </Link>
                ))}
              </div>
            ))}
          </div>
        </nav>
        <main className="min-w-0 flex-1 px-4 py-6 sm:px-8 sm:py-8">{children}</main>
      </div>
    </div>
  );
}
