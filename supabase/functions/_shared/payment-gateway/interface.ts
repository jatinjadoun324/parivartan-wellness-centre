// Provider-agnostic payment gateway contract (OD-01).
// Intentionally exposes NO refund method (OD-03: NO Refund Policy).

export interface GatewayOrderRequest {
  amountMinor: number;
  currency: "INR";
  receipt: string;
  notes: Record<string, string>;
}

export interface GatewayOrderResponse {
  provider: string;
  providerOrderId: string;
  amountMinor: number;
  currency: "INR";
  publicCheckoutKey: string;
}

export interface GatewayPaymentStatus {
  providerPaymentId: string;
  providerOrderId: string;
  amountMinor: number;
  currency: string;
  status: "captured" | "failed" | "pending";
}

export interface PaymentGatewayAdapter {
  readonly providerName: string;
  createOrder(req: GatewayOrderRequest): Promise<GatewayOrderResponse>;
  verifyWebhookSignature(rawBody: string, signatureHeader: string | null): Promise<boolean>;
  fetchPaymentStatus(providerOrderId: string): Promise<GatewayPaymentStatus | null>;
  cancelRecurringMandate(providerSubscriptionId: string): Promise<void>;
}

/** Constant-time string comparison to prevent timing side-channel attacks. */
export function timingSafeEqualHex(a: string, b: string): boolean {
  const enc = new TextEncoder();
  const ab = enc.encode(a.toLowerCase());
  const bb = enc.encode(b.toLowerCase());
  if (ab.length !== bb.length) return false;
  let diff = 0;
  for (let i = 0; i < ab.length; i++) {
    diff |= ab[i] ^ bb[i];
  }
  return diff === 0;
}

export async function hmacSha256Hex(secret: string, message: string): Promise<string> {
  const enc = new TextEncoder();
  const key = await crypto.subtle.importKey(
    "raw",
    enc.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign("HMAC", key, enc.encode(message));
  return Array.from(new Uint8Array(sig))
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}
