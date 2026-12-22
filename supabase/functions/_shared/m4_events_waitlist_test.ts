// Unit tests for M4 paid event checkout helpers, branch eligibility,
// registration windows, configurable GST totals, and settlement RPC routing
// (OD-01, OD-03 Option A, OD-11, OD-12).

import {
  computeEventOrderTotals,
  isBranchEligibleForEvent,
  isRegistrationWindowOpen,
  parseEventCheckoutInput,
  resolveSettlementRpc,
} from "./events.ts";

function assertEquals<T>(actual: T, expected: T, msg?: string): void {
  if (actual !== expected) {
    throw new Error(`${msg ?? "Assertion failed"}: expected ${expected}, got ${actual}`);
  }
}

Deno.test("parseEventCheckoutInput validates UUIDs and idempotency key", () => {
  const valid = parseEventCheckoutInput({
    event_id: "00000000-0000-4000-8000-00000000a102",
    category_id: "00000000-0000-4000-8000-00000000a201",
    idempotency_key: "evt-key-1",
  });
  assertEquals(valid.ok, true);

  assertEquals(parseEventCheckoutInput({ event_id: "bad", idempotency_key: "k" }).ok, false);
  assertEquals(parseEventCheckoutInput({ event_id: "00000000-0000-4000-8000-00000000a102", idempotency_key: "" }).ok, false);
  assertEquals(
    parseEventCheckoutInput({
      event_id: "00000000-0000-4000-8000-00000000a102",
      category_id: "not-uuid",
      idempotency_key: "k",
    }).ok,
    false,
  );
});

Deno.test("isBranchEligibleForEvent permits org-wide and own branch only", () => {
  assertEquals(isBranchEligibleForEvent(null, "branch-a"), true);
  assertEquals(isBranchEligibleForEvent("branch-a", "branch-a"), true);
  assertEquals(isBranchEligibleForEvent("branch-b", "branch-a"), false);
  assertEquals(isBranchEligibleForEvent(null, null), false);
});

Deno.test("isRegistrationWindowOpen enforces open, close, and start timestamps", () => {
  const now = Date.parse("2026-12-22T12:00:00Z");
  assertEquals(
    isRegistrationWindowOpen({
      nowMs: now,
      startsAtIso: "2026-12-30T12:00:00Z",
      opensAtIso: "2026-12-20T12:00:00Z",
      closesAtIso: "2026-12-29T12:00:00Z",
    }),
    true,
  );
  assertEquals(
    isRegistrationWindowOpen({
      nowMs: now,
      startsAtIso: "2026-12-22T11:00:00Z",
      opensAtIso: null,
      closesAtIso: null,
    }),
    false,
  );
  assertEquals(
    isRegistrationWindowOpen({
      nowMs: now,
      startsAtIso: "2026-12-30T12:00:00Z",
      opensAtIso: null,
      closesAtIso: "2026-12-21T12:00:00Z",
    }),
    false,
  );
});

Deno.test("computeEventOrderTotals leaves GST at 0 until CA-verified", () => {
  const noTax = computeEventOrderTotals(49900, null);
  assertEquals(noTax.subtotalMinor, 49900);
  assertEquals(noTax.taxMinor, 0);
  assertEquals(noTax.totalMinor, 49900);
  assertEquals(noTax.documentType, "payment_receipt");
});

Deno.test("resolveSettlementRpc routes event_registration separately from memberships", () => {
  assertEquals(resolveSettlementRpc("event_registration"), "fn_settle_verified_event_payment");
  assertEquals(resolveSettlementRpc("new_membership"), "fn_settle_verified_payment");
  assertEquals(resolveSettlementRpc("renewal"), "fn_settle_verified_payment");
  assertEquals(resolveSettlementRpc(undefined), "fn_settle_verified_payment");
});
