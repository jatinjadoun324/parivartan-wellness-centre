// Shared pure helpers for M4 Paid Events checkout & settlement routing
// (OD-01, OD-03 Option A, OD-11, OD-12). Zero external deps.

import { calculateConfigurableTax, type TaxConfig } from "./billing.ts";
import { isUuid, normalizeNonEmptyString } from "./validation.ts";

export interface EventCheckoutInput {
  eventId: string;
  categoryId: string | null;
  idempotencyKey: string;
}

export function parseEventCheckoutInput(
  body: unknown,
): { ok: true; value: EventCheckoutInput } | { ok: false; message: string } {
  if (!body || typeof body !== "object" || Array.isArray(body)) {
    return { ok: false, message: "Request body must be a JSON object." };
  }
  const obj = body as Record<string, unknown>;
  const eventId = isUuid(obj.event_id) ? obj.event_id : null;
  const idempotencyKey = normalizeNonEmptyString(obj.idempotency_key, 128);
  const categoryId =
    obj.category_id === undefined || obj.category_id === null
      ? null
      : isUuid(obj.category_id)
        ? obj.category_id
        : "INVALID";

  if (!eventId || !idempotencyKey || categoryId === "INVALID") {
    return {
      ok: false,
      message: "Valid event_id, idempotency_key, and optional category_id are required.",
    };
  }
  return { ok: true, value: { eventId, categoryId, idempotencyKey } };
}

export function isBranchEligibleForEvent(
  eventBranchId: string | null,
  customerHomeBranchId: string | null,
): boolean {
  if (!customerHomeBranchId) return false;
  return eventBranchId === null || eventBranchId === customerHomeBranchId;
}

export function isRegistrationWindowOpen(params: {
  nowMs: number;
  startsAtIso: string;
  opensAtIso: string | null;
  closesAtIso: string | null;
}): boolean {
  const startsMs = Date.parse(params.startsAtIso);
  if (Number.isNaN(startsMs) || params.nowMs >= startsMs) return false;
  if (params.opensAtIso && params.nowMs < Date.parse(params.opensAtIso)) return false;
  if (params.closesAtIso && params.nowMs > Date.parse(params.closesAtIso)) return false;
  return true;
}

export function computeEventOrderTotals(
  feeMinor: number,
  taxConfig: TaxConfig | null,
) {
  if (!Number.isInteger(feeMinor) || feeMinor <= 0) {
    throw new Error("Paid event fee must be a positive integer in paise.");
  }
  return calculateConfigurableTax(feeMinor, taxConfig);
}

/**
 * Deterministic settlement target router so M2 memberships and M4 paid events
 * share the exact same HMAC webhook verifier and reconciliation pipeline.
 */
export function resolveSettlementRpc(
  purpose: string | null | undefined,
): "fn_settle_verified_event_payment" | "fn_settle_verified_payment" {
  return purpose === "event_registration"
    ? "fn_settle_verified_event_payment"
    : "fn_settle_verified_payment";
}
