// POST /payment-create-order
// Server-authoritative Razorpay checkout order creation (INR domestic only).
// NEVER accepts price, tax, currency, branch_id, or status from client (OD-01, OD-02).

import {
  calculateConfigurableTax,
  calculateUpgradeProration,
  type TaxConfig,
} from "../_shared/billing.ts";
import { requireAuthenticatedCaller } from "../_shared/auth.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import { createPaymentGatewayAdapter } from "../_shared/payment-gateway/factory.ts";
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

  const planId = isUuid(body.plan_id) ? body.plan_id : null;
  const idempotencyKey = normalizeNonEmptyString(body.idempotency_key, 128);
  const purpose = body.purpose ?? "new_membership";
  const sourceMembershipId =
    body.source_membership_id === undefined || body.source_membership_id === null
      ? null
      : isUuid(body.source_membership_id)
        ? body.source_membership_id
        : "INVALID";

  if (
    !planId ||
    !idempotencyKey ||
    sourceMembershipId === "INVALID" ||
    (purpose !== "new_membership" && purpose !== "renewal" && purpose !== "upgrade_proration")
  ) {
    return errorResponse(
      "VALIDATION_ERROR",
      "Valid plan_id, idempotency_key, purpose, and optional source_membership_id are required.",
      422,
      corsHeaders,
      requestId,
    );
  }

  // Idempotency check
  const { data: existingOrder } = await serviceClient
    .from("payment_orders")
    .select("id, membership_id, provider, provider_order_id, amount_minor, currency, status, expires_at")
    .eq("idempotency_key", idempotencyKey)
    .eq("customer_id", caller.userId)
    .maybeSingle();

  if (existingOrder) {
    return jsonResponse({ payment_order: existingOrder, idempotent_replay: true, request_id: requestId }, 200, corsHeaders, requestId);
  }

  // Resolve customer's home branch & verify active customer role
  const customerRole = caller.roles.find(
    (r) => r.is_active && r.role === "customer" && r.branch_id !== null,
  );
  if (!customerRole || !customerRole.branch_id) {
    return errorResponse("FORBIDDEN", "Active customer role required to purchase memberships.", 403, corsHeaders, requestId);
  }
  const branchId = customerRole.branch_id;

  // Lookup authoritative plan price from DB (never trust client amount)
  const { data: plan } = await serviceClient
    .from("membership_plans")
    .select("id, name, duration_days, price_minor, currency, tier_rank, branch_id, is_active, is_online_purchasable")
    .eq("id", planId)
    .eq("organization_id", caller.organizationId)
    .maybeSingle();

  if (
    !plan ||
    !plan.is_active ||
    !plan.is_online_purchasable ||
    (plan.branch_id !== null && plan.branch_id !== branchId)
  ) {
    return errorResponse("NOT_FOUND", "Online-purchasable INR plan not found for your branch.", 404, corsHeaders, requestId);
  }

  // Lookup configurable GST settings (NEVER hardcode a GST rate)
  const { data: taxRow } = await serviceClient
    .from("organization_tax_settings")
    .select("gst_enabled, gst_rate_bps, tax_inclusive, ca_verified_at")
    .eq("organization_id", caller.organizationId)
    .maybeSingle();

  const taxConfig: TaxConfig | null = taxRow
    ? {
        gstEnabled: taxRow.gst_enabled,
        gstRateBps: taxRow.gst_rate_bps,
        taxInclusive: taxRow.tax_inclusive,
        caVerifiedAt: taxRow.ca_verified_at,
      }
    : null;

  let baseSubtotal = plan.price_minor;
  let prorationCredit = 0;
  let membershipId: string;

  if (purpose === "upgrade_proration") {
    if (!sourceMembershipId) {
      return errorResponse("VALIDATION_ERROR", "source_membership_id is required for upgrades.", 422, corsHeaders, requestId);
    }

    const { data: current } = await serviceClient
      .from("memberships")
      .select("id, status, ends_at, price_minor_snapshot, duration_days_snapshot, plan_id")
      .eq("id", sourceMembershipId)
      .eq("customer_id", caller.userId)
      .eq("organization_id", caller.organizationId)
      .maybeSingle();

    if (!current || current.status !== "active") {
      return errorResponse("CONFLICT", "Only active memberships can be upgraded.", 409, corsHeaders, requestId);
    }

    const { data: currentPlan } = await serviceClient
      .from("membership_plans")
      .select("tier_rank")
      .eq("id", current.plan_id)
      .single();

    if (!currentPlan || plan.tier_rank <= currentPlan.tier_rank) {
      return errorResponse("VALIDATION_ERROR", "Target plan must be a higher tier for immediate upgrade.", 422, corsHeaders, requestId);
    }

    const remainingDays = Math.ceil(
      (new Date(current.ends_at).getTime() - Date.now()) / 86400000,
    );
    const proration = calculateUpgradeProration({
      currentPriceMinor: current.price_minor_snapshot,
      currentDurationDays: current.duration_days_snapshot,
      currentTierRank: currentPlan.tier_rank,
      targetPriceMinor: plan.price_minor,
      targetDurationDays: plan.duration_days,
      targetTierRank: plan.tier_rank,
      remainingDays,
    });

    baseSubtotal = proration.proratedSubtotalMinor;
    prorationCredit = proration.creditMinor;
    membershipId = current.id;
  } else {
    const startsAt = new Date();
    const endsAt = new Date(startsAt.getTime() + plan.duration_days * 86400000);
    const { data: newMembership, error: mErr } = await serviceClient
      .from("memberships")
      .insert({
        organization_id: caller.organizationId,
        branch_id: branchId,
        customer_id: caller.userId,
        plan_id: plan.id,
        plan_name_snapshot: plan.name,
        price_minor_snapshot: plan.price_minor,
        duration_days_snapshot: plan.duration_days,
        currency_snapshot: "INR",
        source: purpose === "renewal" ? "renewal" : "online_purchase",
        status: "pending_payment",
        starts_at: startsAt.toISOString(),
        ends_at: endsAt.toISOString(),
        renewed_from_membership_id: purpose === "renewal" ? sourceMembershipId : null,
        created_by: caller.userId,
      })
      .select("id")
      .single();

    if (mErr || !newMembership) {
      return errorResponse("INTERNAL_ERROR", "Failed to initialize pending membership.", 500, corsHeaders, requestId);
    }
    membershipId = newMembership.id;
  }

  const tax = calculateConfigurableTax(baseSubtotal, taxConfig);
  if (tax.totalMinor <= 0) {
    return errorResponse("CONFLICT", "Zero-amount order cannot be sent to payment gateway.", 409, corsHeaders, requestId);
  }

  let gatewayOrder;
  try {
    const adapter = createPaymentGatewayAdapter();
    gatewayOrder = await adapter.createOrder({
      amountMinor: tax.totalMinor,
      currency: "INR",
      receipt: idempotencyKey,
      notes: {
        organization_id: caller.organizationId,
        branch_id: branchId,
        membership_id: membershipId,
        purpose,
      },
    });
  } catch (err) {
    return errorResponse(
      "INTERNAL_ERROR",
      err instanceof Error ? err.message : "Payment gateway unavailable.",
      502,
      corsHeaders,
      requestId,
    );
  }

  const expiresAt = new Date(Date.now() + 30 * 60 * 1000).toISOString();
  const { data: orderRow, error: orderErr } = await serviceClient
    .from("payment_orders")
    .insert({
      organization_id: caller.organizationId,
      branch_id: branchId,
      customer_id: caller.userId,
      membership_id: membershipId,
      target_plan_id: purpose === "upgrade_proration" ? plan.id : null,
      purpose,
      idempotency_key: idempotencyKey,
      provider: gatewayOrder.provider,
      provider_order_id: gatewayOrder.providerOrderId,
      subtotal_minor: tax.subtotalMinor,
      proration_credit_minor: prorationCredit,
      tax_minor: tax.taxMinor,
      tax_rate_bps_snapshot: tax.taxRateBps,
      amount_minor: tax.totalMinor,
      currency: "INR",
      status: "pending",
      expires_at: expiresAt,
    })
    .select("id, membership_id, provider, provider_order_id, subtotal_minor, tax_minor, amount_minor, currency, status, expires_at")
    .single();

  if (orderErr || !orderRow) {
    return errorResponse("INTERNAL_ERROR", "Failed to save payment order.", 500, corsHeaders, requestId);
  }

  return jsonResponse(
    {
      payment_order: orderRow,
      public_checkout_key: gatewayOrder.publicCheckoutKey,
      document_type: tax.documentType,
      request_id: requestId,
    },
    201,
    corsHeaders,
    requestId,
  );
});
