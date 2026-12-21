// Razorpay adapter (domestic INR only; OD-01, OD-03 NO Refund Policy).
// Secrets stay strictly in Supabase Edge Functions vault.

import {
  hmacSha256Hex,
  timingSafeEqualHex,
  type GatewayOrderRequest,
  type GatewayOrderResponse,
  type GatewayPaymentStatus,
  type PaymentGatewayAdapter,
} from "./interface.ts";

export class RazorpayAdapter implements PaymentGatewayAdapter {
  readonly providerName = "razorpay";

  constructor(
    private readonly keyId: string,
    private readonly keySecret: string,
    private readonly webhookSecret: string,
  ) {}

  private authHeader(): string {
    return `Basic ${btoa(`${this.keyId}:${this.keySecret}`)}`;
  }

  async createOrder(req: GatewayOrderRequest): Promise<GatewayOrderResponse> {
    if (req.currency !== "INR") {
      throw new Error("Only domestic INR payments are enabled.");
    }

    const res = await fetch("https://api.razorpay.com/v1/orders", {
      method: "POST",
      headers: {
        Authorization: this.authHeader(),
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        amount: req.amountMinor,
        currency: "INR",
        receipt: req.receipt.slice(0, 40),
        notes: req.notes,
      }),
    });

    if (!res.ok) {
      throw new Error(`Razorpay order creation failed (HTTP ${res.status}).`);
    }

    const payload = (await res.json()) as {
      id: string;
      amount: number;
      currency: string;
    };

    return {
      provider: this.providerName,
      providerOrderId: payload.id,
      amountMinor: payload.amount,
      currency: "INR",
      publicCheckoutKey: this.keyId,
    };
  }

  async verifyWebhookSignature(
    rawBody: string,
    signatureHeader: string | null,
  ): Promise<boolean> {
    if (!signatureHeader || signatureHeader.trim().length === 0) return false;
    const expected = await hmacSha256Hex(this.webhookSecret, rawBody);
    return timingSafeEqualHex(expected, signatureHeader.trim());
  }

  async fetchPaymentStatus(
    providerOrderId: string,
  ): Promise<GatewayPaymentStatus | null> {
    const res = await fetch(
      `https://api.razorpay.com/v1/orders/${encodeURIComponent(providerOrderId)}/payments`,
      {
        headers: { Authorization: this.authHeader() },
      },
    );
    if (!res.ok) return null;

    const data = (await res.json()) as {
      items?: Array<{
        id: string;
        order_id: string;
        amount: number;
        currency: string;
        status: string;
      }>;
    };

    const captured = data.items?.find((item) => item.status === "captured");
    if (captured) {
      return {
        providerPaymentId: captured.id,
        providerOrderId: captured.order_id,
        amountMinor: captured.amount,
        currency: captured.currency,
        status: "captured",
      };
    }

    const failed = data.items?.[0];
    if (!failed) return null;
    return {
      providerPaymentId: failed.id,
      providerOrderId: failed.order_id,
      amountMinor: failed.amount,
      currency: failed.currency,
      status: failed.status === "failed" ? "failed" : "pending",
    };
  }

  async cancelRecurringMandate(providerSubscriptionId: string): Promise<void> {
    const res = await fetch(
      `https://api.razorpay.com/v1/subscriptions/${encodeURIComponent(providerSubscriptionId)}/cancel`,
      {
        method: "POST",
        headers: {
          Authorization: this.authHeader(),
          "Content-Type": "application/json",
        },
        body: JSON.stringify({ cancel_at_cycle_end: 0 }),
      },
    );
    if (!res.ok) {
      throw new Error(`Razorpay mandate cancel failed (HTTP ${res.status}).`);
    }
  }
}
