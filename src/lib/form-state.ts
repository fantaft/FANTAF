import type { ErrorCode } from "@/lib/errors";

// What a form action returns: success (optionally a message key), or the error code to show.
export type FormState = { ok: true } | { ok: false; code: ErrorCode } | null;
