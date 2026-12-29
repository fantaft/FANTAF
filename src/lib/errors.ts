// Every error code the apps can show. Add a code here AND to messages/en.json and messages/am.json.
export const ERROR_CODES = {
  AUTH_REQUIRED: 401,
  PERMISSION_DENIED: 403,
  NOT_FOUND: 404,
  VALIDATION_FAILED: 422,
  ROLE_UNKNOWN: 400,
  RATE_LIMITED: 429,
  INTERNAL: 500,
} as const;

export type ErrorCode = keyof typeof ERROR_CODES;

export function isErrorCode(value: string): value is ErrorCode {
  return Object.prototype.hasOwnProperty.call(ERROR_CODES, value);
}

export class AppError extends Error {
  readonly code: ErrorCode;

  constructor(code: ErrorCode) {
    super(code);
    this.name = "AppError";
    this.code = code;
  }
}

// Database functions raise an exception whose message is the error code (e.g. PERMISSION_DENIED).
export function errorCodeFromDatabaseMessage(message: string): ErrorCode {
  const trimmed = message.trim();
  return isErrorCode(trimmed) ? trimmed : "INTERNAL";
}
