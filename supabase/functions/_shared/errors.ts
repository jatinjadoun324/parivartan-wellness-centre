// Standard error envelope & correlation request_id helpers.
// Matches docs/API_DOCUMENTATION.md Section 1.3.

export type ApiErrorCode =
  | "UNAUTHENTICATED"
  | "MFA_REQUIRED"
  | "FORBIDDEN"
  | "NOT_FOUND"
  | "CONFLICT"
  | "VALIDATION_ERROR"
  | "RATE_LIMITED"
  | "PAYMENT_VERIFICATION_FAILED"
  | "INTERNAL_ERROR";

export function getRequestId(req: Request): string {
  const provided = req.headers.get("x-request-id")?.trim();
  return provided && provided.length <= 128 ? provided : crypto.randomUUID();
}

export function jsonResponse(
  body: unknown,
  status: number,
  corsHeaders: Headers,
  requestId: string,
): Response {
  const headers = new Headers(corsHeaders);
  headers.set("Content-Type", "application/json; charset=utf-8");
  headers.set("X-Request-Id", requestId);
  headers.set("X-Content-Type-Options", "nosniff");
  return new Response(JSON.stringify(body), { status, headers });
}

export function errorResponse(
  code: ApiErrorCode,
  message: string,
  status: number,
  corsHeaders: Headers,
  requestId: string,
  details?: Record<string, unknown>,
): Response {
  return jsonResponse(
    {
      error: {
        code,
        message,
        details: details ?? {},
        request_id: requestId,
      },
    },
    status,
    corsHeaders,
    requestId,
  );
}
