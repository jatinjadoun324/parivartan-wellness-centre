// POST /membership-freeze-manage
// Admin-approved freeze (<=30 days cumulative/term; extends ends_at; OD-02).

import { requireAuthenticatedCaller } from "../_shared/auth.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import { evaluateCoachAssignmentPermission } from "../_shared/rbac.ts";
import { isUuid, normalizeNonEmptyString } from "../_shared/validation.ts";

Deno.serve(async (req: Request): Promise<Response> => {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;

  const corsHeaders = buildCorsHeaders(req);
  const requestId = getRequestId(req);

  if (req.method !== "POST") {
    return errorResponse("VALIDATION_ERROR", "Method not allowed.", 405, corsHeaders, requestId);
  }

  const authResult = await requireAuthenticatedCaller(req, corsHeaders, requestId);
  if (authResult instanceof Response) return authResult;
  const { caller, serviceClient } = authResult;

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return errorResponse("VALIDATION_ERROR", "Invalid JSON payload.", 422, corsHeaders, requestId);
  }

  const branchId = isUuid(body.branch_id) ? body.branch_id : null;
  const membershipId = isUuid(body.membership_id) ? body.membership_id : null;
  const days = typeof body.days === "number" && Number.isInteger(body.days) ? body.days : null;
  const reason = normalizeNonEmptyString(body.reason, 400);

  if (!branchId || !membershipId || !days || !reason) {
    return errorResponse(
      "VALIDATION_ERROR",
      "Valid branch_id, membership_id, integer days (1..30), and reason are required.",
      422,
      corsHeaders,
      requestId,
    );
  }

  const decision = evaluateCoachAssignmentPermission(caller, branchId);
  if (!decision.allowed || !decision.exercisedRole) {
    const code = caller.aal !== "aal2" ? "MFA_REQUIRED" : "FORBIDDEN";
    return errorResponse(code, decision.reason ?? "Forbidden.", 403, corsHeaders, requestId);
  }

  const { data, error } = await serviceClient.rpc("fn_approve_membership_freeze", {
    p_organization_id: caller.organizationId,
    p_branch_id: branchId,
    p_membership_id: membershipId,
    p_days: days,
    p_reason: reason,
    p_actor_id: caller.userId,
    p_actor_role: decision.exercisedRole,
    p_request_id: requestId,
  });

  if (error) {
    return errorResponse("CONFLICT", error.message, 409, corsHeaders, requestId);
  }

  return jsonResponse({ result: data, request_id: requestId }, 200, corsHeaders, requestId);
});
