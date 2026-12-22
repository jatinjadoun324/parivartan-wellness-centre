// POST /wellness-sync (Authenticated customer only — OD-08, OD-15)
// Accepts batched client-UUID-keyed wellness mutations (<= 50 items) and
// delegates atomically per item to `fn_sync_wellness_batch`.
// Always derives customer_id, organization_id, and branch_id from server records.

import { requireAuthenticatedCaller } from "../_shared/auth.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import { validateSyncBatchPayload } from "../_shared/media.ts";

Deno.serve(async (req: Request): Promise<Response> => {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;

  const corsHeaders = buildCorsHeaders(req);
  const requestId = getRequestId(req);

  if (req.method !== "POST") {
    return errorResponse("VALIDATION_ERROR", "Method not allowed.", 405, corsHeaders, requestId);
  }

  const auth = await requireAuthenticatedCaller(req, corsHeaders, requestId);
  if (auth instanceof Response) return auth;

  const isCustomer = auth.caller.roles.some((r) => r.role === "customer" && r.is_active);
  if (!isCustomer) {
    return errorResponse(
      "FORBIDDEN",
      "Only active customers can sync wellness entries.",
      403,
      corsHeaders,
      requestId,
    );
  }

  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return errorResponse("VALIDATION_ERROR", "Invalid JSON body.", 400, corsHeaders, requestId);
  }

  const parsed = validateSyncBatchPayload(body);
  if (!parsed.ok) {
    return errorResponse("VALIDATION_ERROR", parsed.message, 422, corsHeaders, requestId);
  }

  const { data, error } = await auth.serviceClient.rpc("fn_sync_wellness_batch", {
    p_customer_id: auth.caller.userId,
    p_items: parsed.items,
  });

  if (error) {
    return errorResponse("INTERNAL_ERROR", error.message, 500, corsHeaders, requestId);
  }

  return jsonResponse(
    {
      ...(data as Record<string, unknown>),
      request_id: requestId,
    },
    200,
    corsHeaders,
    requestId,
  );
});
