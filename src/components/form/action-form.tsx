"use client";
import { useActionState, type ReactNode } from "react";
import { t, type MessageKey } from "@/lib/i18n";
import type { FormState } from "@/lib/form-state";

type Action = (previous: FormState, formData: FormData) => Promise<FormState>;

// A form that sends its fields to a server action and shows the result (a success message or an error code).
export function ActionForm({
  action,
  submitLabel,
  successMessage,
  children,
  className = "",
}: {
  action: Action;
  submitLabel: string;
  successMessage?: MessageKey;
  children: ReactNode;
  className?: string;
}) {
  const [state, formAction, pending] = useActionState(action, null);
  return (
    <form action={formAction} className={`space-y-3 ${className}`}>
      {children}
      <div className="flex flex-wrap items-center gap-3">
        <button
          type="submit"
          disabled={pending}
          className="rounded-md bg-primary px-4 py-2 font-semibold text-white disabled:opacity-60"
        >
          {submitLabel}
        </button>
        {state?.ok === true && successMessage && <p role="status" className="text-sm text-green-800">{t(successMessage)}</p>}
        {state?.ok === true && !successMessage && <p role="status" className="text-sm text-green-800">{t("common.saved")}</p>}
        {state?.ok === false && <p role="alert" className="text-sm text-red-700">{t(`errors.${state.code}` as MessageKey)}</p>}
      </div>
    </form>
  );
}
