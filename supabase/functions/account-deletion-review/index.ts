// POST /account-deletion-review (OD-14)
// Authorized exclusively for org_admin / org_owner (aal2).
// Verifies request or places a statutory legal hold within the 7-day SLA.

import { requireAuthenticatedCaller } from "../_shared/auth.ts";
import { extractBearerToken } from "../_shared/auth.ts";
import { createUserClient } from "../_shared/clients.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import { isUuid } from "../_shared/validation.ts";

Deno.serve(async (req: Request): Promise<Response> => {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;

  const corsHeaders = buildCorsHeaders(req);
  const requestId = getRequestId(req);

  if (req.method !== "POST") {
    return errorResponse("VALIDATION_ERROR", "Method not allowed.", 405, corsHeaders, requestId);
  }

  const auth = await requireAuthenticatedCaller(req, corsHeaders, requestId);
  if (auth instanceof Response) return auth;

  const isOrgAdmin =
    auth.caller.aal === "aal2" &&
    auth.caller.roles.some(
      (r) => r.is_active && (r.role === "org_owner" || r.role === "org_admin"),
    );
  if (!isOrgAdmin) {
    return errorResponse(
      "FORBIDDEN",
      "Only org_admin or org_owner (aal2) may review deletion requests.",
      403,
      corsHeaders,
      requestId,
    );
  }

  const token = extractBearerToken(req);
  if (!token) {
    return errorResponse("UNAUTHENTICATED", "Missing bearer token.", 401, corsHeaders, requestId);
  }

  let body: {
    request_id?: unknown;
    decision?: unknown;
    notes?: unknown;
    hold_scope?: unknown;
  };
  try {
    body = await req.json();
  } catch {
    return errorResponse("VALIDATION_ERROR", "Invalid JSON body.", 400, corsHeaders, requestId);
  }

  if (!isUuid(body.request_id)) {
    return errorResponse("VALIDATION_ERROR", "Valid request_id required.", 422, corsHeaders, requestId);
  }
  if (body.decision !== "verify_purge" && body.decision !== "legal_hold") {
    return errorResponse(
      "VALIDATION_ERROR",
      "decision must be 'verify_purge' or 'legal_hold'.",
      422,
      corsHeaders,
      requestId,
    );
  }

  const userClient = createUserClient(token);
  const { data, error } = await userClient.rpc("rpc_review_account_deletion", {
    p_request_id: body.request_id,
    p_decision: body.decision,
    p_notes: typeof body.notes === "string" ? body.notes.slice(0, 500) : null,
    p_hold_scope: typeof body.hold_scope === "string" ? body.hold_scope : null,
  });

  if (error) {
    return errorResponse("VALIDATION_ERROR", error.message, 422, corsHeaders, requestId);
  }

  return jsonResponse({ request: data, request_id: requestId }, 200, corsHeaders, requestId);
});
