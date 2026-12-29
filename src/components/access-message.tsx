import type { ErrorCode } from "@/lib/errors";
import { DEFAULT_LOCALE, translate } from "@/lib/i18n";

export function AccessMessage({ code }: { code: ErrorCode }) {
  return (
    <section role="alert" className="mx-auto max-w-xl rounded-lg border-l-4 border-warning bg-white p-6 shadow-sm">
      <p className="text-lg font-semibold text-charcoal">{translate(DEFAULT_LOCALE, `errors.${code}` as const)}</p>
    </section>
  );
}
