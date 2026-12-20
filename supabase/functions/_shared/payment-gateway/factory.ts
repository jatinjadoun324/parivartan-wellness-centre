import type { PaymentGatewayAdapter } from "./interface.ts";
import { MockGatewayAdapter } from "./mock.ts";
import { RazorpayAdapter } from "./razorpay.ts";

export function createPaymentGatewayAdapter(): PaymentGatewayAdapter {
  const provider = (Deno.env.get("PAYMENT_GATEWAY_PROVIDER") ?? "unconfigured").trim();
  const appEnv = (Deno.env.get("APP_ENV") ?? "development").trim();

  if (provider === "razorpay") {
    const keyId = Deno.env.get("PAYMENT_GATEWAY_KEY_ID")?.trim();
    const keySecret = Deno.env.get("PAYMENT_GATEWAY_KEY_SECRET")?.trim();
    const webhookSecret = Deno.env.get("PAYMENT_GATEWAY_WEBHOOK_SECRET")?.trim();
    if (!keyId || !keySecret || !webhookSecret) {
      throw new Error("Missing Razorpay Edge Function secrets.");
    }
    return new RazorpayAdapter(keyId, keySecret, webhookSecret);
  }

  if (provider === "mock" && appEnv !== "production") {
    return new MockGatewayAdapter(
      Deno.env.get("PAYMENT_GATEWAY_WEBHOOK_SECRET")?.trim() || undefined,
    );
  }

  throw new Error(
    `Payment gateway provider '${provider}' is not configured for environment '${appEnv}'.`,
  );
}
