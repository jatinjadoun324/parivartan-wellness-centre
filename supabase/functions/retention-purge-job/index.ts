// POST /retention-purge-job (OD-14)
// Cron-only job enforcing configurable `data_retention_policies` per category.
// Never purges records covered by an active legal hold. Logs counts only (zero PII).

import { createServiceRoleClient } from "../_shared/clients.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import { timingSafeEqualHex } from "../_shared/payment-gateway/interface.ts";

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
  if (!expectedCron || !providedCron || !timingSafeEqualHex(expectedCron, providedCron)) {
    return errorResponse("FORBIDDEN", "Invalid cron secret.", 403, corsHeaders, requestId);
  }

  const serviceClient = createServiceRoleClient();
  const nowIso = new Date().toISOString();

  // 1. Purge expired exports-private files
  const { data: expiredExports } = await serviceClient
    .from("data_export_jobs")
    .select("id, storage_path")
    .in("status", ["ready", "queued"])
    .lte("expires_at", nowIso)
    .limit(100);

  let exportsPurged = 0;
  for (const job of expiredExports ?? []) {
    if (job.storage_path) {
      await serviceClient.storage.from("exports-private").remove([job.storage_path]);
    }
    const { error } = await serviceClient
      .from("data_export_jobs")
      .update({ status: "expired", storage_path: null })
      .eq("id", job.id);
    if (!error) exportsPurged++;
  }

  // 2. Purge abandoned pending uploads older than configured `pending_uploads` retention
  const { data: pendingPolicy } = await serviceClient
    .from("data_retention_policies")
    .select("organization_id, retention_days")
    .eq("data_category", "pending_uploads");

  let pendingUploadsPurged = 0;
  for (const pol of pendingPolicy ?? []) {
    const days = pol.retention_days ?? 1;
    const cutoff = new Date(Date.now() - days * 86_400_000).toISOString();
    const { data: stale } = await serviceClient
      .from("food_gallery_entries")
      .select("id, storage_path, customer_id")
      .eq("organization_id", pol.organization_id)
      .eq("upload_status", "pending_upload")
      .lte("created_at", cutoff)
      .limit(100);

    for (const row of stale ?? []) {
      const { data: hold } = await serviceClient
        .from("legal_holds")
        .select("id")
        .eq("customer_id", row.customer_id)
        .eq("is_active", true)
        .limit(1)
        .maybeSingle();
      if (hold) continue;

      if (row.storage_path) {
        await serviceClient.storage.from("food-gallery-private").remove([row.storage_path]);
      }
      const { error } = await serviceClient
        .from("food_gallery_entries")
        .update({ upload_status: "deleted" })
        .eq("id", row.id);
      if (!error) pendingUploadsPurged++;
    }
  }

  return jsonResponse(
    {
      exports_purged: exportsPurged,
      pending_uploads_purged: pendingUploadsPurged,
      note: "Zero PII logged; active legal holds skipped.",
      request_id: requestId,
    },
    200,
    corsHeaders,
    requestId,
  );
});
