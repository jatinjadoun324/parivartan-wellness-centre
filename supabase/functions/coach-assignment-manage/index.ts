// POST /coach-assignment-manage
// Assigns or reassigns a customer's single active coach inside ONE atomic DB
// transaction (fn_assign_or_reassign_coach), preserving full history (OD-04, OD-06).

import { writeAuditLog } from "../_shared/audit.ts";
import { requireAuthenticatedCaller } from "../_shared/auth.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import { evaluateCoachAssignmentPermission } from "../_shared/rbac.ts";
import { isUuid, normalizeOptionalString } from "../_shared/validation.ts";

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
  const customerId = isUuid(body.customer_id) ? body.customer_id : null;
  const coachId = isUuid(body.coach_id) ? body.coach_id : null;
  const reason = normalizeOptionalString(body.reason, 400);

  if (!branchId || !customerId || !coachId) {
    return errorResponse(
      "VALIDATION_ERROR",
      "Valid branch_id, customer_id, and coach_id UUIDs are required.",
      422,
      corsHeaders,
      requestId,
    );
  }

  const decision = evaluateCoachAssignmentPermission(caller, branchId);
  if (!decision.allowed || !decision.exercisedRole) {
    await writeAuditLog(serviceClient, {
      organizationId: caller.organizationId,
      branchId,
      actorId: caller.userId,
      actorRole: caller.roles[0]?.role ?? null,
      logCategory: "security",
      action: "coach.assign_denied",
      entityType: "coach_customer_assignments",
      requestId,
      metadata: { customer_id: customerId, coach_id: coachId, reason: decision.reason ?? "denied" },
    });
    const code = caller.aal !== "aal2" ? "MFA_REQUIRED" : "FORBIDDEN";
    return errorResponse(code, decision.reason ?? "Forbidden.", 403, corsHeaders, requestId);
  }

  const { data, error } = await serviceClient.rpc("fn_assign_or_reassign_coach", {
    p_organization_id: caller.organizationId,
    p_branch_id: branchId,
    p_customer_id: customerId,
    p_coach_id: coachId,
    p_actor_id: caller.userId,
    p_actor_role: decision.exercisedRole,
    p_reason: reason,
    p_request_id: requestId,
  });

  if (error) {
    return errorResponse("CONFLICT", error.message, 409, corsHeaders, requestId);
  }

  return jsonResponse({ result: data, request_id: requestId }, 200, corsHeaders, requestId);
});
