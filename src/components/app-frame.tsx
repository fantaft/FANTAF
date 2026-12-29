import type { ReactNode } from "react";
import { APPS, type AppKey } from "@/lib/apps";
import { DEFAULT_LOCALE, translate } from "@/lib/i18n";

// Header and frame shared by the pages of one address.
export function AppFrame({ app, children }: { app: AppKey; children: ReactNode }) {
  return (
    <div className="flex min-h-screen flex-col">
      <header className="bg-charcoal text-white">
        <div className="flex items-center justify-between gap-4 px-4 py-3 sm:px-6">
          <div className="flex items-center gap-3">
            <span aria-hidden="true" className="h-6 w-1.5 rounded bg-primary" />
            <span className="text-lg font-bold tracking-wide">{translate(DEFAULT_LOCALE, "app.name")}</span>
          </div>
          <span className="text-sm text-white/80">{APPS[app].label}</span>
        </div>
        <div className="h-1 bg-primary" />
      </header>
      <main className="flex-1 px-4 py-8 sm:px-6">{children}</main>
    </div>
  );
}
