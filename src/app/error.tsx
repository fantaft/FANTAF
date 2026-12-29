"use client";

import { useEffect } from "react";
import { DEFAULT_LOCALE, translate } from "@/lib/i18n";

export default function ErrorPage({ error, reset }: { error: Error & { digest?: string }; reset: () => void }) {
  useEffect(() => {
    console.error(error);
  }, [error]);

  return (
    <main className="flex min-h-screen flex-col items-center justify-center gap-4 p-6">
      <p className="text-lg font-semibold text-charcoal">{translate(DEFAULT_LOCALE, "errors.INTERNAL")}</p>
      <button
        type="button"
        onClick={() => reset()}
        className="rounded bg-primary px-4 py-2 font-semibold text-white"
      >
        {translate(DEFAULT_LOCALE, "common.tryAgain")}
      </button>
    </main>
  );
}
