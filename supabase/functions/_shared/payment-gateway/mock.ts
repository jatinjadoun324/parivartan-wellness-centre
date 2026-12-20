// Deterministic mock gateway adapter for local/CI tests only.
// Zero external calls, zero live credentials.

import {
  hmacSha256Hex,
  timingSafeEqualHex,
  type GatewayOrderRequest,
  type GatewayOrderResponse,
  type GatewayPaymentStatus,
  type PaymentGatewayAdapter,
} from "./interface.ts";

export class MockGatewayAdapter implements PaymentGatewayAdapter {
  readonly providerName = "razorpay";

  constructor(private readonly webhookSecret = "mock-webhook-secret-local-only") {}

  createOrder(req: GatewayOrderRequest): Promise<GatewayOrderResponse> {
    return Promise.resolve({
      provider: this.providerName,
      providerOrderId: `order_mock_${req.receipt.slice(0, 12)}`,
      amountMinor: req.amountMinor,
      currency: "INR",
      publicCheckoutKey: "rzp_test_mock_key",
    });
  }

  async verifyWebhookSignature(
    rawBody: string,
    signatureHeader: string | null,
  ): Promise<boolean> {
    if (!signatureHeader) return false;
    const expected = await hmacSha256Hex(this.webhookSecret, rawBody);
    return timingSafeEqualHex(expected, signatureHeader.trim());
  }

  fetchPaymentStatus(
    _providerOrderId: string,
  ): Promise<GatewayPaymentStatus | null> {
    return Promise.resolve(null);
  }

  cancelRecurringMandate(_providerSubscriptionId: string): Promise<void> {
    return Promise.resolve();
  }
}
