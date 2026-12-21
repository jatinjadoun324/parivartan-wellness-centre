// POST /food-gallery-retention-job (Scheduled / Cron-only — OD-09)
// Purges private Food Gallery photos past their 90-day retention window and
// abandoned pending uploads older than 24 hours.

import { writeAuditLog } from "../_shared/audit.ts";
import { createServiceRoleClient } from "../_shared/clients.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import { FOOD_GALLERY_BUCKET } from "../_shared/media.ts";
import { timingSafeEqualHex } from "../_shared/payment-gateway/interface.ts";

const BATCH_LIMIT = 100;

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
  const abandonedCutoffIso = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();

  let purgedRetentionCount = 0;
  let purgedAbandonedCount = 0;
  let failedCount = 0;
  const touchedOrgs = new Set<string>();

  async function purgeRow(
    row: { id: string; organization_id: string; storage_path: string | null },
    reason: "retention_90d" | "abandoned_upload",
  ): Promise<boolean> {
    if (row.storage_path) {
      const { error: rmError } = await serviceClient.storage
        .from(FOOD_GALLERY_BUCKET)
        .remove([row.storage_path]);

      if (rmError && !rmError.message.toLowerCase().includes("not found")) {
        return false;
      }
    }

    const { error: upError } = await serviceClient
      .from("food_gallery_entries")
      .update({
        upload_status: "deleted",
        storage_path: null,
        deleted_at: new Date().toISOString(),
        deletion_reason: reason,
      })
      .eq("id", row.id);

    if (upError) return false;
    touchedOrgs.add(row.organization_id);
    return true;
  }

  // 1. 90-day retention expiry sweep
  const { data: expiredRows, error: expiredErr } = await serviceClient
    .from("food_gallery_entries")
    .select("id, organization_id, storage_path")
    .eq("upload_status", "validated")
    .lte("expires_at", nowIso)
    .not("storage_path", "is", null)
    .limit(BATCH_LIMIT);

  if (expiredErr) {
    return errorResponse("INTERNAL_ERROR", expiredErr.message, 500, headers, requestId);
  }

  for (const row of expiredRows ?? []) {
    const ok = await purgeRow(row, "retention_90d");
    if (ok) purgedRetentionCount++;
    else failedCount++;
  }

  // 2. Abandoned upload (>24h) cleanup sweep
  const { data: abandonedRows, error: abandonedErr } = await serviceClient
    .from("food_gallery_entries")
    .select("id, organization_id, storage_path")
    .in("upload_status", ["pending_upload", "uploaded"])
    .lte("created_at", abandonedCutoffIso)
    .limit(BATCH_LIMIT);

  if (abandonedErr) {
    return errorResponse("INTERNAL_ERROR", abandonedErr.message, 500, headers, requestId);
  }

  for (const row of abandonedRows ?? []) {
    const ok = await purgeRow(row, "abandoned_upload");
    if (ok) purgedAbandonedCount++;
    else failedCount++;
  }

  // Write aggregate system audit summary (zero PII or captions)
  for (const orgId of touchedOrgs) {
    await writeAuditLog(serviceClient, {
      organizationId: orgId,
      branchId: null,
      actorId: null,
      actorRole: null,
      logCategory: "system",
      action: "food_gallery.retention_purge",
      entityType: "food_gallery_entries",
      requestId,
      metadata: {
        purged_retention_count: purgedRetentionCount,
        purged_abandoned_count: purgedAbandonedCount,
        failed_count: failedCount,
      },
    });
  }

  return jsonResponse(
    {
      purged_retention_count: purgedRetentionCount,
      purged_abandoned_count: purgedAbandonedCount,
      failed_count: failedCount,
      request_id: requestId,
    },
    200,
    headers,
    requestId,
  );
});
