// POST /membership-schedule-downgrade
// Schedules a lower-tier plan for the next renewal date (OD-02). No refund/credit (OD-03).

import { writeAuditLog } from "../_shared/audit.ts";
import { requireAuthenticatedCaller } from "../_shared/auth.ts";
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

  const authResult = await requireAuthenticatedCaller(req, corsHeaders, requestId);
  if (authResult instanceof Response) return authResult;
  const { caller, serviceClient } = authResult;

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return errorResponse("VALIDATION_ERROR", "Invalid JSON payload.", 422, corsHeaders, requestId);
  }

  const membershipId = isUuid(body.membership_id) ? body.membership_id : null;
  const targetPlanId = isUuid(body.target_plan_id) ? body.target_plan_id : null;
  if (!membershipId || !targetPlanId) {
    return errorResponse("VALIDATION_ERROR", "Valid membership_id and target_plan_id required.", 422, corsHeaders, requestId);
  }

  const { data: membership } = await serviceClient
    .from("memberships")
    .select("id, organization_id, branch_id, customer_id, plan_id, status, ends_at")
    .eq("id", membershipId)
    .eq("organization_id", caller.organizationId)
    .maybeSingle();

  if (!membership || membership.status !== "active") {
    return errorResponse("NOT_FOUND", "Active membership not found.", 404, corsHeaders, requestId);
  }

  const isSelf = membership.customer_id === caller.userId;
  const isAdmin =
    caller.aal === "aal2" &&
    caller.roles.some(
      (r) =>
        r.is_active &&
        (r.role === "org_owner" ||
          r.role === "org_admin" ||
          (r.role === "branch_admin" && r.branch_id === membership.branch_id)),
    );

  if (!isSelf && !isAdmin) {
    return errorResponse("FORBIDDEN", "Not authorized to schedule downgrade.", 403, corsHeaders, requestId);
  }

  const [{ data: currentPlan }, { data: targetPlan }] = await Promise.all([
    serviceClient.from("membership_plans").select("tier_rank").eq("id", membership.plan_id).single(),
    serviceClient
      .from("membership_plans")
      .select("id, tier_rank, branch_id, is_active")
      .eq("id", targetPlanId)
      .eq("organization_id", caller.organizationId)
      .maybeSingle(),
  ]);

  if (
    !currentPlan ||
    !targetPlan ||
    !targetPlan.is_active ||
    (targetPlan.branch_id !== null && targetPlan.branch_id !== membership.branch_id) ||
    targetPlan.tier_rank >= currentPlan.tier_rank
  ) {
    return errorResponse("VALIDATION_ERROR", "Target plan must be an active lower-tier plan.", 422, corsHeaders, requestId);
  }

  const { error } = await serviceClient
    .from("memberships")
    .update({
      scheduled_plan_id: targetPlan.id,
      scheduled_change_at: membership.ends_at,
    })
    .eq("id", membership.id);

  if (error) {
    return errorResponse("INTERNAL_ERROR", "Failed to schedule downgrade.", 500, corsHeaders, requestId);
  }

  await serviceClient.from("membership_status_history").insert({
    organization_id: membership.organization_id,
    branch_id: membership.branch_id,
    membership_id: membership.id,
    from_status: "active",
    to_status: "active",
    change_source: "downgrade_scheduled",
    reason: "Lower-tier plan scheduled for next renewal date",
    changed_by: caller.userId,
    metadata_jsonb: { scheduled_plan_id: targetPlan.id, scheduled_change_at: membership.ends_at },
  });

  await writeAuditLog(serviceClient, {
    organizationId: membership.organization_id,
    branchId: membership.branch_id,
    actorId: caller.userId,
    actorRole: isAdmin ? caller.roles[0]?.role ?? null : "customer",
    logCategory: "operational",
    action: "membership.downgrade_scheduled",
    entityType: "memberships",
    entityId: membership.id,
    requestId,
    afterState: { scheduled_plan_id: targetPlan.id, scheduled_change_at: membership.ends_at },
  });

  return jsonResponse(
    {
      status: "scheduled",
      scheduled_plan_id: targetPlan.id,
      scheduled_change_at: membership.ends_at,
      request_id: requestId,
    },
    200,
    corsHeaders,
    requestId,
  );
});
