import { APPS, type AppKey } from "@/lib/apps";
import { DEFAULT_LOCALE, translate, type MessageKey } from "@/lib/i18n";

// Placeholder front page for an address; real screens arrive in later phases.
export function AppHome({ app }: { app: AppKey }) {
  const titleKey = `app.${app}.title` as MessageKey;
  return (
    <section className="mx-auto max-w-2xl rounded-lg bg-white p-6 shadow-sm ring-1 ring-black/5">
      <h1 className="text-2xl font-bold text-charcoal">{translate(DEFAULT_LOCALE, titleKey)}</h1>
      <p className="mt-2 text-charcoal/80">{translate(DEFAULT_LOCALE, "app.comingSoon")}</p>
      <p className="mt-4 text-sm text-charcoal/60">{APPS[app].label}</p>
    </section>
  );
}
