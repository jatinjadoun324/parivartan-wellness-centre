// POST /membership-auto-renew
// Explicit optional customer authorization for auto-renewal (OD-02).

import { writeAuditLog } from "../_shared/audit.ts";
import { requireAuthenticatedCaller } from "../_shared/auth.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import { createPaymentGatewayAdapter } from "../_shared/payment-gateway/factory.ts";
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

  const membershipId = isUuid(body.membership_id) ? body.membership_id : null;
  const enabled = typeof body.enabled === "boolean" ? body.enabled : null;
  const consentRef = normalizeOptionalString(body.consent_ref, 120);

  if (!membershipId || enabled === null || (enabled && !consentRef)) {
    return errorResponse(
      "VALIDATION_ERROR",
      "Valid membership_id, boolean enabled, and consent_ref (when enabling) are required.",
      422,
      corsHeaders,
      requestId,
    );
  }

  const { data: membership } = await serviceClient
    .from("memberships")
    .select("id, organization_id, branch_id, customer_id, provider_subscription_id")
    .eq("id", membershipId)
    .eq("customer_id", caller.userId)
    .eq("organization_id", caller.organizationId)
    .maybeSingle();

  if (!membership) {
    return errorResponse("NOT_FOUND", "Membership not found.", 404, corsHeaders, requestId);
  }

  if (!enabled && membership.provider_subscription_id) {
    const adapter = createPaymentGatewayAdapter();
    await adapter.cancelRecurringMandate(membership.provider_subscription_id);
  }

  const { error } = await serviceClient
    .from("memberships")
    .update({
      auto_renew_enabled: enabled,
      auto_renew_authorized_at: enabled ? new Date().toISOString() : null,
      auto_renew_consent_ref: enabled ? consentRef : null,
    })
    .eq("id", membership.id);

  if (error) {
    return errorResponse("INTERNAL_ERROR", "Failed to update auto-renewal preference.", 500, corsHeaders, requestId);
  }

  await writeAuditLog(serviceClient, {
    organizationId: membership.organization_id,
    branchId: membership.branch_id,
    actorId: caller.userId,
    actorRole: "customer",
    logCategory: "operational",
    action: enabled ? "membership.auto_renew_enabled" : "membership.auto_renew_disabled",
    entityType: "memberships",
    entityId: membership.id,
    requestId,
    metadata: consentRef ? { consent_ref: consentRef } : {},
  });

  return jsonResponse({ membership_id: membership.id, auto_renew_enabled: enabled, request_id: requestId }, 200, corsHeaders, requestId);
});
