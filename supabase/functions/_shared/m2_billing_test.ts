// Unit tests for M2 billing, proration, configurable GST, backdating,
// and Razorpay HMAC-SHA256 webhook verification (OD-01, OD-02, OD-03).

import {
  calculateConfigurableTax,
  calculateUpgradeProration,
  evaluateBackdatePermission,
} from "./billing.ts";
import {
  hmacSha256Hex,
  timingSafeEqualHex,
} from "./payment-gateway/interface.ts";
import { RazorpayAdapter } from "./payment-gateway/razorpay.ts";

function assertEquals<T>(actual: T, expected: T, msg?: string): void {
  if (actual !== expected) {
    throw new Error(`${msg ?? "Assertion failed"}: expected ${expected}, got ${actual}`);
  }
}

function assertThrows(fn: () => void, msg: string): void {
  try {
    fn();
  } catch {
    return;
  }
  throw new Error(`Expected throw: ${msg}`);
}

Deno.test("GST returns 0 and payment_receipt when disabled or not CA-verified", () => {
  const disabled = calculateConfigurableTax(199900, {
    gstEnabled: false,
    gstRateBps: 1800,
    taxInclusive: false,
    caVerifiedAt: "2026-12-01T00:00:00Z",
  });
  assertEquals(disabled.taxMinor, 0);
  assertEquals(disabled.totalMinor, 199900);
  assertEquals(disabled.documentType, "payment_receipt");

  const unverified = calculateConfigurableTax(199900, {
    gstEnabled: true,
    gstRateBps: 1800,
    taxInclusive: false,
    caVerifiedAt: null,
  });
  assertEquals(unverified.taxMinor, 0);
  assertEquals(unverified.documentType, "payment_receipt");
});

Deno.test("GST calculates exclusive and inclusive integer paise when CA-verified", () => {
  const excl = calculateConfigurableTax(100000, {
    gstEnabled: true,
    gstRateBps: 1800,
    taxInclusive: false,
    caVerifiedAt: "2026-12-01T00:00:00Z",
  });
  assertEquals(excl.subtotalMinor, 100000);
  assertEquals(excl.taxMinor, 18000);
  assertEquals(excl.totalMinor, 118000);
  assertEquals(excl.documentType, "tax_invoice");

  const incl = calculateConfigurableTax(118000, {
    gstEnabled: true,
    gstRateBps: 1800,
    taxInclusive: true,
    caVerifiedAt: "2026-12-01T00:00:00Z",
  });
  assertEquals(incl.subtotalMinor, 100000);
  assertEquals(incl.taxMinor, 18000);
  assertEquals(incl.totalMinor, 118000);
  assertEquals(incl.documentType, "tax_invoice");
});

Deno.test("proration computes deterministic integer difference and rejects downgrades", () => {
  const result = calculateUpgradeProration({
    currentPriceMinor: 199900,
    currentDurationDays: 30,
    currentTierRank: 1,
    targetPriceMinor: 399900,
    targetDurationDays: 30,
    targetTierRank: 2,
    remainingDays: 15,
  });
  assertEquals(result.creditMinor, 99945);
  assertEquals(result.newCostMinor, 199950);
  assertEquals(result.proratedSubtotalMinor, 100005);

  assertThrows(
    () =>
      calculateUpgradeProration({
        currentPriceMinor: 399900,
        currentDurationDays: 30,
        currentTierRank: 2,
        targetPriceMinor: 199900,
        targetDurationDays: 30,
        targetTierRank: 1,
        remainingDays: 15,
      }),
    "rejects non-upgrade tier_rank",
  );
});

Deno.test("backdating enforces 7-day branch_admin limit and mandatory reason", () => {
  assertEquals(evaluateBackdatePermission(0, "branch_admin", null).allowed, true);
  assertEquals(evaluateBackdatePermission(5, "branch_admin", null).allowed, false);
  assertEquals(evaluateBackdatePermission(7, "branch_admin", "Cash confirmed").allowed, true);
  assertEquals(evaluateBackdatePermission(8, "branch_admin", "Late entry").allowed, false);
  assertEquals(evaluateBackdatePermission(8, "org_admin", "Late entry").allowed, false);
  assertEquals(evaluateBackdatePermission(12, "org_owner", "Owner approved").allowed, true);
});

Deno.test("Razorpay HMAC-SHA256 verifies valid raw body and rejects tampered/missing", async () => {
  const secret = "test-webhook-secret";
  const adapter = new RazorpayAdapter("rzp_test_id", "rzp_test_sec", secret);
  const rawBody = JSON.stringify({ event: "payment.captured", amount: 199900 });
  const validSig = await hmacSha256Hex(secret, rawBody);

  assertEquals(await adapter.verifyWebhookSignature(rawBody, validSig), true);
  assertEquals(await adapter.verifyWebhookSignature(`${rawBody} `, validSig), false);
  assertEquals(await adapter.verifyWebhookSignature(rawBody, "deadbeef"), false);
  assertEquals(await adapter.verifyWebhookSignature(rawBody, null), false);
  assertEquals(timingSafeEqualHex(validSig, validSig.toUpperCase()), true);
});

Deno.test("PaymentGatewayAdapter exposes NO refund method (OD-03)", () => {
  const adapter = new RazorpayAdapter("id", "sec", "wh");
  assertEquals("issueRefund" in adapter, false);
  assertEquals("refund" in adapter, false);
});
