// POST /admin-invite-user
// Invite-only onboarding (OD-07) enforcing OD-06 branch/role hierarchy + AAL2 MFA.
// Public self-registration is disabled at the Supabase Auth API layer.

import { writeAuditLog } from "../_shared/audit.ts";
import { requireAuthenticatedCaller } from "../_shared/auth.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import { evaluateAdminTargetPermission } from "../_shared/rbac.ts";
import {
  isAppRole,
  isUuid,
  isValidEmail,
  normalizeNonEmptyString,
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

  const email = isValidEmail(body.email) ? body.email.trim().toLowerCase() : null;
  const fullName = normalizeNonEmptyString(body.full_name, 160);
  const intendedRole = isAppRole(body.intended_role) ? body.intended_role : null;
  const rawBranchId = body.branch_id === undefined ? null : body.branch_id;
  const branchId = rawBranchId === null ? null : isUuid(rawBranchId) ? rawBranchId : "INVALID";

  if (!email || !fullName || !intendedRole || branchId === "INVALID") {
    return errorResponse(
      "VALIDATION_ERROR",
      "Valid email, full_name, intended_role, and optional branch_id UUID are required.",
      422,
      corsHeaders,
      requestId,
    );
  }

  const decision = evaluateAdminTargetPermission(caller, intendedRole, branchId);
  if (!decision.allowed || !decision.exercisedRole) {
    await writeAuditLog(serviceClient, {
      organizationId: caller.organizationId,
      branchId,
      actorId: caller.userId,
      actorRole: caller.roles[0]?.role ?? null,
      logCategory: "security",
      action: "invite.denied",
      entityType: "user_invitations",
      requestId,
      metadata: { intended_role: intendedRole, reason: decision.reason ?? "denied" },
    });
    const code = caller.aal !== "aal2" ? "MFA_REQUIRED" : "FORBIDDEN";
    return errorResponse(code, decision.reason ?? "Forbidden.", 403, corsHeaders, requestId);
  }

  // Ensure target branch belongs to caller's organization and is active
  if (branchId !== null) {
    const { data: branch } = await serviceClient
      .from("branches")
      .select("id, status")
      .eq("id", branchId)
      .eq("organization_id", caller.organizationId)
      .maybeSingle();

    if (!branch || branch.status !== "active") {
      return errorResponse(
        "NOT_FOUND",
        "Active branch not found in organization.",
        404,
        corsHeaders,
        requestId,
      );
    }
  }

  // Reject duplicate pending invite or active profile email
  const { data: existingInvite } = await serviceClient
    .from("user_invitations")
    .select("id")
    .eq("organization_id", caller.organizationId)
    .ilike("email", email)
    .eq("status", "pending")
    .maybeSingle();

  if (existingInvite) {
    return errorResponse(
      "CONFLICT",
      "A pending invitation already exists for this email.",
      409,
      corsHeaders,
      requestId,
    );
  }

  // Issue Supabase Auth invite email (works with enable_signup = false)
  const { data: invited, error: inviteError } =
    await serviceClient.auth.admin.inviteUserByEmail(email, {
      data: { full_name: fullName }, // display hint only — NEVER trusted for roles
    });

  if (inviteError || !invited?.user) {
    return errorResponse(
      "CONFLICT",
      "Unable to send invitation email for this address.",
      409,
      corsHeaders,
      requestId,
    );
  }

  const authUserId = invited.user.id;

  const { error: profileError } = await serviceClient.from("profiles").insert({
    id: authUserId,
    organization_id: caller.organizationId,
    home_branch_id: branchId,
    full_name: fullName,
    email,
    status: "invited",
  });

  if (profileError) {
    await serviceClient.auth.admin.deleteUser(authUserId);
    return errorResponse("INTERNAL_ERROR", "Failed to create invited profile.", 500, corsHeaders, requestId);
  }

  const { error: roleError } = await serviceClient
    .from("user_role_assignments")
    .insert({
      organization_id: caller.organizationId,
      user_id: authUserId,
      role: intendedRole,
      branch_id: branchId,
      is_active: true,
      granted_by: caller.userId,
      reason: "Invited via admin-invite-user",
    });

  if (roleError) {
    await serviceClient.from("profiles").delete().eq("id", authUserId);
    await serviceClient.auth.admin.deleteUser(authUserId);
    return errorResponse("INTERNAL_ERROR", "Failed to assign invited role.", 500, corsHeaders, requestId);
  }

  const { data: inviteRow, error: inviteRowError } = await serviceClient
    .from("user_invitations")
    .insert({
      organization_id: caller.organizationId,
      branch_id: branchId,
      email,
      full_name: fullName,
      intended_role: intendedRole,
      invited_by: caller.userId,
      auth_user_id: authUserId,
      status: "pending",
    })
    .select("id, email, full_name, intended_role, branch_id, status, expires_at")
    .single();

  if (inviteRowError || !inviteRow) {
    return errorResponse("INTERNAL_ERROR", "Failed to record invitation.", 500, corsHeaders, requestId);
  }

  await writeAuditLog(serviceClient, {
    organizationId: caller.organizationId,
    branchId,
    actorId: caller.userId,
    actorRole: decision.exercisedRole,
    logCategory: intendedRole === "org_owner" ? "ownership" : "auth",
    action: "invite.create",
    entityType: "user_invitations",
    entityId: inviteRow.id,
    requestId,
    afterState: {
      intended_role: intendedRole,
      branch_id: branchId,
      status: "pending",
    },
  });

  return jsonResponse({ invitation: inviteRow, request_id: requestId }, 201, corsHeaders, requestId);
});
