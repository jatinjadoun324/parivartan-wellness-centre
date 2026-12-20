// POST /admin-manage-role
// Grants or revokes relational role assignments enforcing OD-06 hierarchy,
// AAL2 MFA, and DB-level last org_owner protection.

import { writeAuditLog } from "../_shared/audit.ts";
import { requireAuthenticatedCaller } from "../_shared/auth.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import { evaluateAdminTargetPermission } from "../_shared/rbac.ts";
import {
  isAppRole,
  isUuid,
  normalizeOptionalString,
} from "../_shared/validation.ts";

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

  const operation = body.operation;
  const targetUserId = isUuid(body.user_id) ? body.user_id : null;
  const targetRole = isAppRole(body.role) ? body.role : null;
  const rawBranchId = body.branch_id === undefined ? null : body.branch_id;
  const branchId = rawBranchId === null ? null : isUuid(rawBranchId) ? rawBranchId : "INVALID";
  const reason = normalizeOptionalString(body.reason, 400);

  if (
    (operation !== "grant" && operation !== "revoke") ||
    !targetUserId ||
    !targetRole ||
    branchId === "INVALID"
  ) {
    return errorResponse(
      "VALIDATION_ERROR",
      "Valid operation ('grant'|'revoke'), user_id, role, and optional branch_id UUID are required.",
      422,
      corsHeaders,
      requestId,
    );
  }

  const decision = evaluateAdminTargetPermission(caller, targetRole, branchId);
  if (!decision.allowed || !decision.exercisedRole) {
    await writeAuditLog(serviceClient, {
      organizationId: caller.organizationId,
      branchId,
      actorId: caller.userId,
      actorRole: caller.roles[0]?.role ?? null,
      logCategory: "security",
      action: `role.${operation}_denied`,
      entityType: "user_role_assignments",
      requestId,
      metadata: { target_user_id: targetUserId, target_role: targetRole, reason: decision.reason ?? "denied" },
    });
    const code = caller.aal !== "aal2" ? "MFA_REQUIRED" : "FORBIDDEN";
    return errorResponse(code, decision.reason ?? "Forbidden.", 403, corsHeaders, requestId);
  }

  // Ensure target profile belongs to caller's organization
  const { data: targetProfile } = await serviceClient
    .from("profiles")
    .select("id, organization_id")
    .eq("id", targetUserId)
    .eq("organization_id", caller.organizationId)
    .maybeSingle();

  if (!targetProfile) {
    return errorResponse("NOT_FOUND", "Target user not found in organization.", 404, corsHeaders, requestId);
  }

  const category =
    targetRole === "org_owner" || targetRole === "org_admin"
      ? "ownership"
      : "auth";

  if (operation === "grant") {
    const { data: granted, error: grantError } = await serviceClient
      .from("user_role_assignments")
      .insert({
        organization_id: caller.organizationId,
        user_id: targetUserId,
        role: targetRole,
        branch_id: branchId,
        is_active: true,
        granted_by: caller.userId,
        reason,
      })
      .select("id, user_id, role, branch_id, is_active")
      .single();

    if (grantError || !granted) {
      return errorResponse("CONFLICT", "Role assignment already active or invalid.", 409, corsHeaders, requestId);
    }

    await writeAuditLog(serviceClient, {
      organizationId: caller.organizationId,
      branchId,
      actorId: caller.userId,
      actorRole: decision.exercisedRole,
      logCategory: category,
      action: "role.grant",
      entityType: "user_role_assignments",
      entityId: granted.id,
      requestId,
      afterState: { user_id: targetUserId, role: targetRole, branch_id: branchId },
      metadata: reason ? { reason } : {},
    });

    return jsonResponse({ role_assignment: granted, request_id: requestId }, 201, corsHeaders, requestId);
  }

  // Revoke path (DB trigger protects last active org_owner)
  let query = serviceClient
    .from("user_role_assignments")
    .update({
      is_active: false,
      revoked_at: new Date().toISOString(),
      revoked_by: caller.userId,
      reason,
    })
    .eq("organization_id", caller.organizationId)
    .eq("user_id", targetUserId)
    .eq("role", targetRole)
    .eq("is_active", true);

  query = branchId === null ? query.is("branch_id", null) : query.eq("branch_id", branchId);

  const { data: revokedRows, error: revokeError } = await query.select("id");
  if (revokeError) {
    return errorResponse("CONFLICT", revokeError.message, 409, corsHeaders, requestId);
  }
  if (!revokedRows || revokedRows.length === 0) {
    return errorResponse("NOT_FOUND", "Active role assignment not found.", 404, corsHeaders, requestId);
  }

  await writeAuditLog(serviceClient, {
    organizationId: caller.organizationId,
    branchId,
    actorId: caller.userId,
    actorRole: decision.exercisedRole,
    logCategory: category,
    action: "role.revoke",
    entityType: "user_role_assignments",
    entityId: revokedRows[0].id,
    requestId,
    beforeState: { user_id: targetUserId, role: targetRole, branch_id: branchId, is_active: true },
    afterState: { is_active: false },
    metadata: reason ? { reason } : {},
  });

  return jsonResponse({ status: "revoked", role_assignment_id: revokedRows[0].id, request_id: requestId }, 200, corsHeaders, requestId);
});
