// POST /payment-webhook (Server-to-Server ONLY — no user JWT)
// Verifies raw-body HMAC-SHA256 signature with constant-time compare,
// enforces idempotency via payment_webhook_events, checks amount/INR match,
// and settles ONLY via atomic fn_settle_verified_payment RPC.
// Failed renewal payments enter the 3-day grace period (OD-02).
// NO refund webhook workflow (OD-03).

import { writeAuditLog } from "../_shared/audit.ts";
import { createServiceRoleClient } from "../_shared/clients.ts";
import { getRequestId, jsonResponse, errorResponse } from "../_shared/errors.ts";
import { resolveSettlementRpc } from "../_shared/events.ts";
import { createPaymentGatewayAdapter } from "../_shared/payment-gateway/factory.ts";

Deno.serve(async (req: Request): Promise<Response> => {
  const headers = new Headers();
  const requestId = getRequestId(req);

  if (req.method !== "POST") {
    return errorResponse("VALIDATION_ERROR", "Method not allowed.", 405, headers, requestId);
  }

  const rawBody = await req.text();
  const signature = req.headers.get("x-razorpay-signature");
  const eventId = req.headers.get("x-razorpay-event-id")?.trim() || `evt_${crypto.randomUUID()}`;

  const adapter = createPaymentGatewayAdapter();
  const serviceClient = createServiceRoleClient();
  const signatureValid = await adapter.verifyWebhookSignature(rawBody, signature);

  let payload: Record<string, unknown> = {};
  try {
    payload = JSON.parse(rawBody) as Record<string, unknown>;
  } catch {
    payload = {};
  }
  const eventType = typeof payload.event === "string" ? payload.event : "unknown";

  if (!signatureValid) {
    await serviceClient.from("payment_webhook_events").insert({
      provider: adapter.providerName,
      provider_event_id: eventId,
      event_type: eventType,
      signature_valid: false,
      processing_status: "invalid_signature",
      payload_jsonb: { event: eventType },
      error_message: "Invalid or missing HMAC signature.",
    });
    return errorResponse("PAYMENT_VERIFICATION_FAILED", "Invalid webhook signature.", 400, headers, requestId);
  }

  // Idempotent event insert (duplicate replays hit UNIQUE constraint 23505)
  const { error: inboxError } = await serviceClient
    .from("payment_webhook_events")
    .insert({
      provider: adapter.providerName,
      provider_event_id: eventId,
      event_type: eventType,
      signature_valid: true,
      processing_status: "received",
      payload_jsonb: payload,
    });

  if (inboxError) {
    if (inboxError.code === "23505") {
      return jsonResponse({ status: "ignored_duplicate", request_id: requestId }, 200, headers, requestId);
    }
    return errorResponse("INTERNAL_ERROR", "Failed to record webhook event.", 500, headers, requestId);
  }

  try {
    const paymentEntity = ((payload.payload as Record<string, unknown> | undefined)
      ?.payment as Record<string, unknown> | undefined)
      ?.entity as Record<string, unknown> | undefined;

    if (eventType === "payment.captured" || eventType === "order.paid") {
      const providerOrderId = typeof paymentEntity?.order_id === "string" ? paymentEntity.order_id : null;
      const providerPaymentId = typeof paymentEntity?.id === "string" ? paymentEntity.id : null;
      const amount = typeof paymentEntity?.amount === "number" ? paymentEntity.amount : null;
      const currency = typeof paymentEntity?.currency === "string" ? paymentEntity.currency : null;

      if (!providerOrderId || !providerPaymentId || amount === null || !currency) {
        throw new Error("Incomplete capture payload fields.");
      }

      // Route M2 membership vs M4 paid event orders cleanly through one verified webhook
      const { data: orderMeta } = await serviceClient
        .from("payment_orders")
        .select("purpose")
        .eq("provider", adapter.providerName)
        .eq("provider_order_id", providerOrderId)
        .maybeSingle();

      const rpcName = resolveSettlementRpc(orderMeta?.purpose);
      const { data: settleResult, error: settleError } =
        rpcName === "fn_settle_verified_event_payment"
          ? await serviceClient.rpc("fn_settle_verified_event_payment", {
              p_provider: adapter.providerName,
              p_provider_order_id: providerOrderId,
              p_provider_payment_id: providerPaymentId,
              p_amount_minor: amount,
              p_currency: currency,
              p_payload_jsonb: payload,
            })
          : await serviceClient.rpc("fn_settle_verified_payment", {
              p_provider: adapter.providerName,
              p_provider_order_id: providerOrderId,
              p_provider_payment_id: providerPaymentId,
              p_paid_amount_minor: amount,
              p_paid_currency: currency,
              p_tax_breakdown: {},
              p_request_id: requestId,
            });

      if (settleError) {
        throw new Error(settleError.message);
      }

      await serviceClient
        .from("payment_webhook_events")
        .update({ processing_status: "processed", processed_at: new Date().toISOString() })
        .eq("provider", adapter.providerName)
        .eq("provider_event_id", eventId);

      return jsonResponse({ status: "processed", result: settleResult, request_id: requestId }, 200, headers, requestId);
    }

    if (eventType === "payment.failed" || eventType === "subscription.halted") {
      const providerOrderId = typeof paymentEntity?.order_id === "string" ? paymentEntity.order_id : null;
      const errorDesc = typeof paymentEntity?.error_description === "string"
        ? paymentEntity.error_description.slice(0, 300)
        : "Payment failed.";

      if (providerOrderId) {
        const { data: order } = await serviceClient
          .from("payment_orders")
          .update({ status: "failed", failure_reason: errorDesc })
          .eq("provider", adapter.providerName)
          .eq("provider_order_id", providerOrderId)
          .select("id, organization_id, branch_id, membership_id, event_registration_id, purpose")
          .maybeSingle();

        // OD-11: Failed event payment releases reserved pending_payment slot (no bib consumed)
        if (order && order.purpose === "event_registration" && order.event_registration_id) {
          await serviceClient
            .from("event_registrations")
            .update({ status: "cancelled", cancelled_at: new Date().toISOString() })
            .eq("id", order.event_registration_id)
            .eq("status", "pending_payment");
        }

        // OD-02: Failed renewal payments enter the 3-day grace-period workflow
        if (order && (order.purpose === "renewal" || order.purpose === "auto_renewal")) {
          const { data: mem } = await serviceClient
            .from("memberships")
            .select("id, status, ends_at")
            .eq("id", order.membership_id)
            .maybeSingle();

          if (mem && mem.status === "active") {
            const graceEnds = new Date(new Date(mem.ends_at).getTime() + 3 * 86400000).toISOString();
            await serviceClient
              .from("memberships")
              .update({ status: "grace", grace_ends_at: graceEnds })
              .eq("id", mem.id);

            await serviceClient.from("membership_status_history").insert({
              organization_id: order.organization_id,
              branch_id: order.branch_id,
              membership_id: mem.id,
              from_status: "active",
              to_status: "grace",
              change_source: "renewal_payment_failed",
              reason: "Renewal payment failed; entered 3-day grace period",
            });

            await writeAuditLog(serviceClient, {
              organizationId: order.organization_id,
              branchId: order.branch_id,
              actorId: null,
              actorRole: null,
              logCategory: "operational",
              action: "membership.renewal_failed_grace",
              entityType: "memberships",
              entityId: mem.id,
              requestId,
            });
          }
        }
      }

      await serviceClient
        .from("payment_webhook_events")
        .update({ processing_status: "processed", processed_at: new Date().toISOString() })
        .eq("provider", adapter.providerName)
        .eq("provider_event_id", eventId);

      return jsonResponse({ status: "processed_failure", request_id: requestId }, 200, headers, requestId);
    }

    await serviceClient
      .from("payment_webhook_events")
      .update({ processing_status: "processed", processed_at: new Date().toISOString() })
      .eq("provider", adapter.providerName)
      .eq("provider_event_id", eventId);

    return jsonResponse({ status: "ignored_event_type", event_type: eventType, request_id: requestId }, 200, headers, requestId);
  } catch (err) {
    const message = err instanceof Error ? err.message : "Webhook processing error.";
    await serviceClient
      .from("payment_webhook_events")
      .update({
        processing_status: "failed",
        error_message: message.slice(0, 500),
        processed_at: new Date().toISOString(),
      })
      .eq("provider", adapter.providerName)
      .eq("provider_event_id", eventId);

    return jsonResponse({ status: "failed", error: message, request_id: requestId }, 200, headers, requestId);
  }
});
