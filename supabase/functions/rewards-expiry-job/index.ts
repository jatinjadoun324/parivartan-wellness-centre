// POST /rewards-expiry-job (Cron-only — OD-10)
// Expires unused positive point_ledger earn lots older than 12 months via
// idempotent negative 'expire' entries (never mutates/deletes ledger history).

import { createServiceRoleClient } from "../_shared/clients.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import { timingSafeEqualHex } from "../_shared/payment-gateway/interface.ts";

Deno.serve(async (req: Request): Promise<Response> => {
  const headers = new Headers();
  const requestId = getRequestId(req);

  if (req.method !== "POST") {
    return errorResponse("VALIDATION_ERROR", "Method not allowed.", 405, headers, requestId);
  }

  const expectedSecret = Deno.env.get("CRON_SHARED_SECRET")?.trim();
  const providedSecret = req.headers.get("x-cron-secret")?.trim();
  if (!expectedSecret || !providedSecret || !timingSafeEqualHex(expectedSecret, providedSecret)) {
    return errorResponse("UNAUTHENTICATED", "Invalid cron secret.", 401, headers, requestId);
  }

  const serviceClient = createServiceRoleClient();
  const nowIso = new Date().toISOString();

  const { data: expiredLots, error } = await serviceClient
    .from("point_ledger")
    .select("id, organization_id, branch_id, customer_id, points_delta")
    .eq("entry_type", "earn")
    .lte("expires_at", nowIso)
    .limit(100);

  if (error) {
    return errorResponse("INTERNAL_ERROR", error.message, 500, headers, requestId);
  }

  let expiredCount = 0;
  for (const lot of expiredLots ?? []) {
    const { error: insertErr } = await serviceClient.from("point_ledger").insert({
      organization_id: lot.organization_id,
      branch_id: lot.branch_id,
      customer_id: lot.customer_id,
      entry_type: "expire",
      source_type: "expiry_job",
      source_id: lot.id,
      points_delta: -Math.abs(lot.points_delta),
      reason: "12-month points expiry (OD-10)",
      idempotency_key: `expire:${lot.id}`,
    });
    if (!insertErr) expiredCount++;
  }

  return jsonResponse({ expired_lots: expiredCount, request_id: requestId }, 200, headers, requestId);
});
