// Every error code the apps can show. Add a code here AND to messages/en.json and messages/am.json.
export const ERROR_CODES = {
  AUTH_REQUIRED: 401,
  PERMISSION_DENIED: 403,
  PERMISSION_UNKNOWN: 400,
  NOT_FOUND: 404,
  VALIDATION_FAILED: 422,
  ROLE_UNKNOWN: 400,
  SELLER_NOT_VERIFIED: 403,
  SELLER_EXISTS: 409,
  TIN_TAKEN: 409,
  COORDINATES_OUTSIDE_ETHIOPIA: 422,
  SIGN_IN_FAILED: 400,
  SIGN_IN_LINK_INVALID: 400,
  COMPANY_EXISTS: 409,
  COMPANY_NOT_VERIFIED: 403,
  ONE_SELLER_PER_ORDER: 422,
  QUANTITY_OUT_OF_RANGE: 422,
  OUT_OF_STOCK: 409,
  DELIVERY_DATE_INVALID: 422,
  CART_EMPTY: 422,
  ORDER_NOT_CANCELLABLE: 409,
  ORDER_NOT_PAYABLE: 409,
  ORDER_NOT_CONFIRMABLE: 409,
  DOMAIN_NOT_ALLOWED: 422,
  REQUEST_NOT_PENDING: 409,
  REQUEST_NOT_APPROVED: 409,
  VEHICLE_EXISTS: 409,
  VEHICLE_ASSIGNED: 409,
  MFA_REQUIRED: 403,
  MFA_CODE_INVALID: 422,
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
