import { t, type MessageKey } from "@/lib/i18n";

// Placeholder for a console section that is planned but not built yet.
export function ComingSoon({ title }: { title: MessageKey }) {
  return (
    <section className="space-y-2 rounded-lg bg-white p-6 shadow-sm ring-1 ring-black/5">
      <h1 className="text-2xl font-bold text-charcoal">{t(title)}</h1>
      <p className="font-semibold text-charcoal">{t("console.comingSoon")}</p>
      <p className="text-charcoal/80">{t("console.comingSoonText")}</p>
    </section>
  );
}
