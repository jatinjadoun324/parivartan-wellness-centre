// Minimal health-check Edge Function for M0 workspace verification.
// Exposes zero secrets, zero PII, and zero privileged database queries.

import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { getRequestId, jsonResponse } from "../_shared/errors.ts";

Deno.serve((req: Request): Response => {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;

  const corsHeaders = buildCorsHeaders(req);
  const requestId = getRequestId(req);

  if (req.method !== "GET") {
    return jsonResponse(
      {
        error: {
          code: "VALIDATION_ERROR",
          message: "Method not allowed.",
          details: {},
          request_id: requestId,
        },
      },
      405,
      corsHeaders,
      requestId,
    );
  }

  return jsonResponse(
    {
      status: "ok",
      service: "parivartan-edge-functions",
      timestamp: new Date().toISOString(),
      request_id: requestId,
    },
    200,
    corsHeaders,
    requestId,
  );
});
