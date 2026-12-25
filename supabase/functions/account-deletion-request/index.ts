// POST /account-deletion-request (OD-14)
// Immediately deactivates the caller's profile, blocks normal activity via DB
// triggers/RLS, revokes active Auth sessions, and creates a 7d/30d SLA request.

import { extractBearerToken, requireAuthenticatedCaller } from "../_shared/auth.ts";
import { createUserClient } from "../_shared/clients.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";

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

  const token = extractBearerToken(req);
  if (!token) {
    return errorResponse("UNAUTHENTICATED", "Missing bearer token.", 401, corsHeaders, requestId);
  }

  let body: { reason_category?: unknown } = {};
  try {
    body = await req.json();
  } catch {
    body = {};
  }

  const reasonCategory =
    typeof body.reason_category === "string" && body.reason_category.trim().length > 0
      ? body.reason_category.trim().slice(0, 80)
      : "user_request";

  const userClient = createUserClient(token);
  const { data, error } = await userClient.rpc("rpc_submit_account_deletion", {
    p_reason_category: reasonCategory,
  });

  if (error) {
    return errorResponse("VALIDATION_ERROR", error.message, 422, corsHeaders, requestId);
  }

  // Immediately revoke all active sessions / refresh tokens globally
  await auth.serviceClient.auth.admin.signOut(token, "global").catch(() => undefined);

  return jsonResponse(
    {
      request: data,
      message:
        "Account deactivated and active sessions revoked. Review due within 7 days; deletion/anonymization within 30 days.",
      request_id: requestId,
    },
    201,
    corsHeaders,
    requestId,
  );
});
