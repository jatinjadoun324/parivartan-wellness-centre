// POST /payment-reconcile
// Server-side reconciliation against Razorpay API for stale pending orders.
// Never trusts frontend payment callbacks.

import { requireAuthenticatedCaller } from "../_shared/auth.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import { resolveSettlementRpc } from "../_shared/events.ts";
import { createPaymentGatewayAdapter } from "../_shared/payment-gateway/factory.ts";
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

  const orderId = isUuid(body.payment_order_id) ? body.payment_order_id : null;
  if (!orderId) {
    return errorResponse("VALIDATION_ERROR", "Valid payment_order_id is required.", 422, corsHeaders, requestId);
  }

  const { data: order } = await serviceClient
    .from("payment_orders")
    .select("id, organization_id, branch_id, customer_id, purpose, provider, provider_order_id, status")
    .eq("id", orderId)
    .eq("organization_id", caller.organizationId)
    .maybeSingle();

  if (!order || !order.provider_order_id) {
    return errorResponse("NOT_FOUND", "Payment order not found.", 404, corsHeaders, requestId);
  }

  const isOwnerCustomer = order.customer_id === caller.userId;
  const isAuthorizedAdmin =
    caller.aal === "aal2" &&
    caller.roles.some(
      (r) =>
        r.is_active &&
        (r.role === "org_owner" ||
          r.role === "org_admin" ||
          (r.role === "branch_admin" && r.branch_id === order.branch_id)),
    );

  if (!isOwnerCustomer && !isAuthorizedAdmin) {
    return errorResponse("FORBIDDEN", "Not authorized to reconcile this order.", 403, corsHeaders, requestId);
  }

  if (order.status === "paid") {
    return jsonResponse({ status: "paid", request_id: requestId }, 200, corsHeaders, requestId);
  }

  const adapter = createPaymentGatewayAdapter();
  const gatewayStatus = await adapter.fetchPaymentStatus(order.provider_order_id);
  if (!gatewayStatus) {
    return jsonResponse({ status: order.status, request_id: requestId }, 200, corsHeaders, requestId);
  }

  if (gatewayStatus.status === "captured") {
    const rpcName = resolveSettlementRpc(order.purpose);
    const { data, error } =
      rpcName === "fn_settle_verified_event_payment"
        ? await serviceClient.rpc("fn_settle_verified_event_payment", {
            p_provider: order.provider,
            p_provider_order_id: order.provider_order_id,
            p_provider_payment_id: gatewayStatus.providerPaymentId,
            p_amount_minor: gatewayStatus.amountMinor,
            p_currency: gatewayStatus.currency,
            p_payload_jsonb: {},
          })
        : await serviceClient.rpc("fn_settle_verified_payment", {
            p_provider: order.provider,
            p_provider_order_id: order.provider_order_id,
            p_provider_payment_id: gatewayStatus.providerPaymentId,
            p_paid_amount_minor: gatewayStatus.amountMinor,
            p_paid_currency: gatewayStatus.currency,
            p_tax_breakdown: {},
            p_request_id: requestId,
          });
    if (error) {
      return errorResponse("PAYMENT_VERIFICATION_FAILED", error.message, 400, corsHeaders, requestId);
    }
    return jsonResponse({ status: "paid", result: data, request_id: requestId }, 200, corsHeaders, requestId);
  }

  return jsonResponse({ status: gatewayStatus.status, request_id: requestId }, 200, corsHeaders, requestId);
});
