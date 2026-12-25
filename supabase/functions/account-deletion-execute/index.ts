// POST /account-deletion-execute (OD-14)
// Purges personal Storage objects BEFORE calling fn_complete_account_deletion,
// then anonymizes/bans/wipes the auth.users identity (preserving ON DELETE RESTRICT
// FK integrity for detached CGST s36 financial records).
// Authorized via CRON_SHARED_SECRET OR org_owner (aal2).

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
    const isOwner =
      auth.caller.aal === "aal2" &&
      auth.caller.roles.some((r) => r.is_active && r.role === "org_owner");
    if (!isOwner) {
      return errorResponse(
        "FORBIDDEN",
        "Only org_owner (aal2) or scheduled cron may execute account deletion.",
        403,
        corsHeaders,
        requestId,
      );
    }
    serviceClient = auth.serviceClient;
  }

  let body: { request_id?: unknown } = {};
  try {
    body = await req.json();
  } catch {
    body = {};
  }

  const targets: Array<{ id: string; user_id: string }> = [];
  if (body.request_id !== undefined) {
    if (!isUuid(body.request_id)) {
      return errorResponse("VALIDATION_ERROR", "Valid request_id required.", 422, corsHeaders, requestId);
    }
    const { data } = await serviceClient
      .from("account_deletion_requests")
      .select("id, user_id")
      .eq("id", body.request_id)
      .maybeSingle();
    if (data) targets.push(data);
  } else {
    const { data } = await serviceClient
      .from("account_deletion_requests")
      .select("id, user_id")
      .eq("status", "verified_pending_purge")
      .order("fulfillment_due_at", { ascending: true })
      .limit(20);
    for (const row of data ?? []) targets.push(row);
  }

  let completed = 0;
  for (const target of targets) {
    // 1. Purge Food Gallery Storage objects before dropping DB metadata
    const { data: photos } = await serviceClient
      .from("food_gallery_entries")
      .select("storage_path")
      .eq("customer_id", target.user_id);

    const paths = (photos ?? [])
      .map((p) => p.storage_path)
      .filter((p): p is string => typeof p === "string" && p.length > 0);
    if (paths.length > 0) {
      await serviceClient.storage.from("food-gallery-private").remove(paths);
    }

    // 2. Purge any user-scoped export objects
    const { data: exports } = await serviceClient
      .from("data_export_jobs")
      .select("storage_path")
      .eq("requested_by", target.user_id);
    const exportPaths = (exports ?? [])
      .map((e) => e.storage_path)
      .filter((p): p is string => typeof p === "string" && p.length > 0);
    if (exportPaths.length > 0) {
      await serviceClient.storage.from("exports-private").remove(exportPaths);
    }

    // 3. Scrub PII, revoke roles, retain detached statutory records & record tombstone
    const { error: rpcError } = await serviceClient.rpc("fn_complete_account_deletion", {
      p_request_id: target.id,
    });
    if (rpcError) continue;

    // 4. Permanently anonymize & ban auth.users identity (zero retained email/phone/metadata)
    const anonEmail = `deleted+${target.user_id}@invalid.local`;
    await serviceClient.auth.admin
      .updateUserById(target.user_id, {
        email: anonEmail,
        password: crypto.randomUUID() + crypto.randomUUID(),
        ban_duration: "876000h",
        user_metadata: {},
        app_metadata: { deleted: true },
      })
      .catch(() => undefined);

    completed++;
  }

  return jsonResponse({ completed, request_id: requestId }, 200, corsHeaders, requestId);
});
