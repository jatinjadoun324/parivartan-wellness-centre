// POST /session-waitlist-job (Scheduled / Cron-only — OD-12)
// Expires stale 2-hour session waitlist offers (`offer_expired`) and promotes
// the next eligible FIFO waitlisted member atomically.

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
  const { data, error } = await serviceClient.rpc("fn_run_waitlist_offer_sweep");

  if (error) {
    return errorResponse("INTERNAL_ERROR", error.message, 500, headers, requestId);
  }

  return jsonResponse({ result: data, request_id: requestId }, 200, headers, requestId);
});
