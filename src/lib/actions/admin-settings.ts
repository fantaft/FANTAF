"use server";
import { guarded } from "@/lib/actions/guard";
import type { FormState } from "@/lib/form-state";
import { callDatabaseFunction } from "@/lib/supabase/call";
import { parseText } from "@/lib/validation/input";

// Super Admin: add an email domain that accounts may use. The database checks the permission and the format again.
export async function addEmailDomain(_previous: FormState, formData: FormData): Promise<FormState> {
  return guarded("email_domains.manage", async () => {
    const domain = parseText(formData.get("domain"), 4, 254);
    if (!domain) return { ok: false, code: "VALIDATION_FAILED" };
    const result = await callDatabaseFunction("email_domain_add", { p_domain: domain });
    return result.ok ? { ok: true } : { ok: false, code: result.code };
  });
}

// Super Admin: remove an email domain.
export async function removeEmailDomain(_previous: FormState, formData: FormData): Promise<FormState> {
  return guarded("email_domains.manage", async () => {
    const domain = parseText(formData.get("domain"), 4, 254);
    if (!domain) return { ok: false, code: "VALIDATION_FAILED" };
    const result = await callDatabaseFunction("email_domain_remove", { p_domain: domain });
    return result.ok ? { ok: true } : { ok: false, code: result.code };
  });
}
