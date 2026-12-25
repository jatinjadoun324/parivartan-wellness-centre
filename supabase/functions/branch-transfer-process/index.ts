// POST /branch-transfer-process (OD-05)
// Executes approved branch transfers atomically once `now() >= effective_at`.
// Authorized via org_admin/org_owner (aal2) OR cron secret.

import { requireAuthenticatedCaller } from "../_shared/auth.ts";
import { createServiceRoleClient } from "../_shared/clients.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import { timingSafeEqualHex } from "../_shared/payment-gateway/interface.ts";
import { isUuid } from "../_shared/validation.ts";

Deno.serve(async (req: Request): Promise<Response> => {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;

  const corsHeaders = buildCorsHeaders(req);
  const requestId = getRequestId(req);

  if (req.method !== "POST") {
    return errorResponse("VALIDATION_ERROR", "Method not allowed.", 405, corsHeaders, requestId);
  }

  const expectedCron = Deno.env.get("CRON_SHARED_SECRET")?.trim();
  const providedCron = req.headers.get("x-cron-secret")?.trim();
  const isCron = Boolean(
    expectedCron && providedCron && timingSafeEqualHex(expectedCron, providedCron),
  );

  let serviceClient;
  if (isCron) {
    serviceClient = createServiceRoleClient();
  } else {
    const auth = await requireAuthenticatedCaller(req, corsHeaders, requestId);
    if (auth instanceof Response) return auth;
    const isOrgAdmin =
      auth.caller.aal === "aal2" &&
      auth.caller.roles.some(
        (r) => r.is_active && (r.role === "org_owner" || r.role === "org_admin"),
      );
    if (!isOrgAdmin) {
      return errorResponse(
        "FORBIDDEN",
        "Only org_admin or org_owner (aal2) may execute branch transfers.",
        403,
        corsHeaders,
        requestId,
      );
    }
    serviceClient = auth.serviceClient;
  }

  let body: { transfer_id?: unknown };
  try {
    body = await req.json();
  } catch {
    body = {};
  }

  if (body.transfer_id !== undefined) {
    if (!isUuid(body.transfer_id)) {
      return errorResponse("VALIDATION_ERROR", "Valid transfer_id required.", 422, corsHeaders, requestId);
    }
    const { data, error } = await serviceClient.rpc("fn_execute_branch_transfer", {
      p_transfer_id: body.transfer_id,
    });
    if (error) {
      return errorResponse("VALIDATION_ERROR", error.message, 422, corsHeaders, requestId);
    }
    return jsonResponse({ result: data, request_id: requestId }, 200, corsHeaders, requestId);
  }

  // Cron batch: process all approved transfers whose effective_at has arrived
  const { data: due } = await serviceClient
    .from("branch_transfers")
    .select("id")
    .eq("status", "approved")
    .lte("effective_at", new Date().toISOString())
    .limit(50);

  let completed = 0;
  for (const row of due ?? []) {
    const { error } = await serviceClient.rpc("fn_execute_branch_transfer", {
      p_transfer_id: row.id,
    });
    if (!error) completed++;
  }

  return jsonResponse({ completed, request_id: requestId }, 200, headersWithRequestId(corsHeaders), requestId);
});

function headersWithRequestId(headers: Headers): Headers {
  return headers;
}
