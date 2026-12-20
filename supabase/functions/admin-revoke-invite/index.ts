// POST /admin-revoke-invite
// Revokes a pending invitation within the caller's permitted role/branch scope.

import { writeAuditLog } from "../_shared/audit.ts";
import { requireAuthenticatedCaller } from "../_shared/auth.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import { evaluateAdminTargetPermission } from "../_shared/rbac.ts";
import type { AppRole } from "../_shared/rbac.ts";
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

  if (!isUuid(body.invitation_id)) {
    return errorResponse("VALIDATION_ERROR", "Valid invitation_id UUID is required.", 422, corsHeaders, requestId);
  }

  const { data: invite, error: fetchError } = await serviceClient
    .from("user_invitations")
    .select("id, organization_id, branch_id, intended_role, status, auth_user_id")
    .eq("id", body.invitation_id)
    .eq("organization_id", caller.organizationId)
    .maybeSingle();

  if (fetchError || !invite) {
    return errorResponse("NOT_FOUND", "Invitation not found.", 404, corsHeaders, requestId);
  }

  const decision = evaluateAdminTargetPermission(
    caller,
    invite.intended_role as AppRole,
    invite.branch_id,
  );
  if (!decision.allowed || !decision.exercisedRole) {
    const code = caller.aal !== "aal2" ? "MFA_REQUIRED" : "FORBIDDEN";
    return errorResponse(code, decision.reason ?? "Forbidden.", 403, corsHeaders, requestId);
  }

  if (invite.status !== "pending") {
    return errorResponse("CONFLICT", "Only pending invitations can be revoked.", 409, corsHeaders, requestId);
  }

  const revokedAt = new Date().toISOString();
  const { error: updateError } = await serviceClient
    .from("user_invitations")
    .update({ status: "revoked", revoked_by: caller.userId, revoked_at: revokedAt })
    .eq("id", invite.id)
    .eq("status", "pending");

  if (updateError) {
    return errorResponse("INTERNAL_ERROR", "Failed to revoke invitation.", 500, corsHeaders, requestId);
  }

  // Suspend unaccepted profile and revoke role assignment
  if (invite.auth_user_id) {
    await serviceClient
      .from("user_role_assignments")
      .update({
        is_active: false,
        revoked_at: revokedAt,
        revoked_by: caller.userId,
        reason: "Invitation revoked",
      })
      .eq("user_id", invite.auth_user_id)
      .eq("is_active", true);

    await serviceClient
      .from("profiles")
      .update({ status: "suspended" })
      .eq("id", invite.auth_user_id)
      .eq("status", "invited");
  }

  await writeAuditLog(serviceClient, {
    organizationId: caller.organizationId,
    branchId: invite.branch_id,
    actorId: caller.userId,
    actorRole: decision.exercisedRole,
    logCategory: invite.intended_role === "org_owner" ? "ownership" : "auth",
    action: "invite.revoke",
    entityType: "user_invitations",
    entityId: invite.id,
    requestId,
    beforeState: { status: "pending", intended_role: invite.intended_role },
    afterState: { status: "revoked" },
  });

  return jsonResponse({ status: "revoked", invitation_id: invite.id, request_id: requestId }, 200, corsHeaders, requestId);
});
