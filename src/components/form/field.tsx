import type { ReactNode } from "react";

export const inputClass = "w-full rounded-md border border-charcoal/30 bg-white px-3 py-2 text-charcoal";

export function Field({ label, children }: { label: string; children: ReactNode }) {
  return (
    <label className="flex flex-col gap-1 text-sm font-medium text-charcoal">
      {label}
      {children}
    </label>
  );
}
