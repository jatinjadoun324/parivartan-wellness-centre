// POST /event-create-order (Customer only — OD-01, OD-03 Option A, OD-11)
// Reuses M2 Razorpay adapter & configurable GST settings.
// NEVER accepts price, tax, currency, branch_id, bib_number, or status from client.
// Registration confirmation & bib assignment happen EXCLUSIVELY in server-side
// payment-webhook / payment-reconcile after HMAC/gateway verification.

import { requireAuthenticatedCaller } from "../_shared/auth.ts";
import type { TaxConfig } from "../_shared/billing.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import {
  computeEventOrderTotals,
  isBranchEligibleForEvent,
  isRegistrationWindowOpen,
  parseEventCheckoutInput,
} from "../_shared/events.ts";
import { createPaymentGatewayAdapter } from "../_shared/payment-gateway/factory.ts";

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

  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return errorResponse("VALIDATION_ERROR", "Invalid JSON payload.", 422, corsHeaders, requestId);
  }

  const parsed = parseEventCheckoutInput(body);
  if (!parsed.ok) {
    return errorResponse("VALIDATION_ERROR", parsed.message, 422, corsHeaders, requestId);
  }
  const { eventId, categoryId, idempotencyKey } = parsed.value;

  // Idempotent replay check
  const { data: existingOrder } = await serviceClient
    .from("payment_orders")
    .select("id, event_registration_id, provider, provider_order_id, amount_minor, currency, status, expires_at")
    .eq("idempotency_key", idempotencyKey)
    .eq("customer_id", caller.userId)
    .maybeSingle();

  if (existingOrder) {
    return jsonResponse(
      {
        payment_order: existingOrder,
        idempotent_replay: true,
        refund_policy: "non_refundable_od03_option_a",
        request_id: requestId,
      },
      200,
      corsHeaders,
      requestId,
    );
  }

  const customerRole = caller.roles.find(
    (r) => r.is_active && r.role === "customer" && r.branch_id !== null,
  );
  if (!customerRole?.branch_id) {
    return errorResponse("FORBIDDEN", "Active customer role required to register for events.", 403, corsHeaders, requestId);
  }
  const branchId = customerRole.branch_id;

  const { data: event } = await serviceClient
    .from("events")
    .select("id, branch_id, title, starts_at, registration_opens_at, registration_closes_at, cancellation_cutoff_hours, cancellation_terms_text, capacity, is_paid, status")
    .eq("id", eventId)
    .eq("organization_id", caller.organizationId)
    .maybeSingle();

  if (!event || event.status !== "published") {
    return errorResponse("NOT_FOUND", "Published event not found.", 404, corsHeaders, requestId);
  }

  if (!isBranchEligibleForEvent(event.branch_id, branchId)) {
    return errorResponse("FORBIDDEN", "This event is restricted to another branch.", 403, corsHeaders, requestId);
  }

  if (
    !isRegistrationWindowOpen({
      nowMs: Date.now(),
      startsAtIso: event.starts_at,
      opensAtIso: event.registration_opens_at,
      closesAtIso: event.registration_closes_at,
    })
  ) {
    return errorResponse("CONFLICT", "Event registration window is closed.", 409, corsHeaders, requestId);
  }

  // Prevent duplicate active registration
  const { data: existingReg } = await serviceClient
    .from("event_registrations")
    .select("id, status")
    .eq("event_id", eventId)
    .eq("customer_id", caller.userId)
    .neq("status", "cancelled")
    .maybeSingle();

  if (existingReg) {
    return errorResponse("CONFLICT", "You already have an active or pending registration for this event.", 409, corsHeaders, requestId);
  }

  let feeMinor = 0;
  let categoryCapacity: number | null = null;
  if (categoryId) {
    const { data: cat } = await serviceClient
      .from("event_categories")
      .select("id, fee_minor, capacity, is_active")
      .eq("id", categoryId)
      .eq("event_id", eventId)
      .eq("is_active", true)
      .maybeSingle();

    if (!cat) {
      return errorResponse("NOT_FOUND", "Event category not found.", 404, corsHeaders, requestId);
    }
    feeMinor = cat.fee_minor;
    categoryCapacity = cat.capacity;
  } else if (event.is_paid) {
    return errorResponse("VALIDATION_ERROR", "category_id is required for paid events.", 422, corsHeaders, requestId);
  }

  if (!event.is_paid || feeMinor <= 0) {
    return errorResponse("CONFLICT", "Free events must register via rpc_register_event.", 409, corsHeaders, requestId);
  }

  if (event.capacity !== null) {
    const { count } = await serviceClient
      .from("event_registrations")
      .select("id", { count: "exact", head: true })
      .eq("event_id", eventId)
      .neq("status", "cancelled");
    if ((count ?? 0) >= event.capacity) {
      return errorResponse("CONFLICT", "Event capacity reached.", 409, corsHeaders, requestId);
    }
  }

  if (categoryId && categoryCapacity !== null) {
    const { count } = await serviceClient
      .from("event_registrations")
      .select("id", { count: "exact", head: true })
      .eq("event_id", eventId)
      .eq("category_id", categoryId)
      .neq("status", "cancelled");
    if ((count ?? 0) >= categoryCapacity) {
      return errorResponse("CONFLICT", "Category capacity reached.", 409, corsHeaders, requestId);
    }
  }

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

  const tax = computeEventOrderTotals(feeMinor, taxConfig);

  // Create pending_payment registration (NO bib assigned until verified webhook!)
  const { data: reg, error: regErr } = await serviceClient
    .from("event_registrations")
    .insert({
      organization_id: caller.organizationId,
      event_id: eventId,
      category_id: categoryId,
      branch_id: branchId,
      customer_id: caller.userId,
      status: "pending_payment",
      fee_minor_snapshot: feeMinor,
      currency_snapshot: "INR",
      bib_number: null,
    })
    .select("id")
    .single();

  if (regErr || !reg) {
    return errorResponse("CONFLICT", "Could not reserve event registration.", 409, corsHeaders, requestId);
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
        event_id: eventId,
        event_registration_id: reg.id,
        purpose: "event_registration",
      },
    });
  } catch (err) {
    await serviceClient
      .from("event_registrations")
      .update({ status: "cancelled", cancelled_at: new Date().toISOString() })
      .eq("id", reg.id);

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
      membership_id: null,
      event_registration_id: reg.id,
      purpose: "event_registration",
      idempotency_key: idempotencyKey,
      provider: gatewayOrder.provider,
      provider_order_id: gatewayOrder.providerOrderId,
      subtotal_minor: tax.subtotalMinor,
      tax_minor: tax.taxMinor,
      tax_rate_bps_snapshot: tax.taxRateBps,
      amount_minor: tax.totalMinor,
      currency: "INR",
      status: "pending",
      expires_at: expiresAt,
    })
    .select("id, event_registration_id, provider, provider_order_id, subtotal_minor, tax_minor, amount_minor, currency, status, expires_at")
    .single();

  if (orderErr || !orderRow) {
    await serviceClient
      .from("event_registrations")
      .update({ status: "cancelled", cancelled_at: new Date().toISOString() })
      .eq("id", reg.id);
    return errorResponse("INTERNAL_ERROR", "Failed to save payment order.", 500, corsHeaders, requestId);
  }

  return jsonResponse(
    {
      payment_order: orderRow,
      public_checkout_key: gatewayOrder.publicCheckoutKey,
      document_type: tax.documentType,
      cancellation_cutoff_hours: event.cancellation_cutoff_hours,
      cancellation_terms_text: event.cancellation_terms_text,
      refund_policy: "non_refundable_od03_option_a",
      request_id: requestId,
    },
    201,
    corsHeaders,
    requestId,
  );
});
