// POST /membership-create-manual
// Offline/manual membership creation enforcing OD-02 backdating rules
// (branch_admin <=7d w/ mandatory reason; >7d org_owner only) + AAL2 MFA.

import { requireAuthenticatedCaller } from "../_shared/auth.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import { evaluateCoachAssignmentPermission } from "../_shared/rbac.ts";
import { isUuid, normalizeOptionalString } from "../_shared/validation.ts";

const MANUAL_METHODS = new Set([
  "cash",
  "bank_transfer",
  "upi_manual",
  "card_pos",
  "other_manual",
]);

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
  const planId = isUuid(body.plan_id) ? body.plan_id : null;
  const startsAt = typeof body.starts_at === "string" ? body.starts_at : new Date().toISOString();
  const paymentMethod = typeof body.payment_method === "string" ? body.payment_method : "";
  const externalRef = normalizeOptionalString(body.external_reference, 120);
  const backdateReason = normalizeOptionalString(body.backdate_reason, 400);
  const notes = normalizeOptionalString(body.notes, 500);

  if (!branchId || !customerId || !planId || !MANUAL_METHODS.has(paymentMethod)) {
    return errorResponse(
      "VALIDATION_ERROR",
      "Valid branch_id, customer_id, plan_id, and offline payment_method are required.",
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

  const { data, error } = await serviceClient.rpc("fn_create_manual_membership", {
    p_organization_id: caller.organizationId,
    p_branch_id: branchId,
    p_customer_id: customerId,
    p_plan_id: planId,
    p_starts_at: startsAt,
    p_payment_method: paymentMethod,
    p_external_reference: externalRef,
    p_actor_id: caller.userId,
    p_actor_role: decision.exercisedRole,
    p_backdate_reason: backdateReason,
    p_notes: notes,
    p_request_id: requestId,
  });

  if (error) {
    const status = error.code === "42501" ? 403 : 422;
    return errorResponse(status === 403 ? "FORBIDDEN" : "VALIDATION_ERROR", error.message, status, corsHeaders, requestId);
  }

  return jsonResponse({ result: data, request_id: requestId }, 201, corsHeaders, requestId);
});
