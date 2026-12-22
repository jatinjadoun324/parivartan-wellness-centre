// POST /media-finalize-upload (Owning customer only — OD-09)
// Verifies actual uploaded byte size (<= 8 MB) and magic bytes (JPEG/PNG/WebP),
// computes SHA-256 checksum, marks `validated` (+90d retention), or deletes
// rejected/spoofed binaries immediately.

import { requireAuthenticatedCaller } from "../_shared/auth.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import {
  type AllowedMediaMimeType,
  FOOD_GALLERY_BUCKET,
  sha256Hex,
  validateUploadedImageBytes,
} from "../_shared/media.ts";
import { isUuid } from "../_shared/validation.ts";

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

  let body: { entry_id?: unknown };
  try {
    body = await req.json();
  } catch {
    return errorResponse("VALIDATION_ERROR", "Invalid JSON body.", 400, corsHeaders, requestId);
  }

  if (!isUuid(body.entry_id)) {
    return errorResponse("VALIDATION_ERROR", "entry_id must be a valid UUID.", 422, corsHeaders, requestId);
  }

  const { data: entry, error: lookupError } = await auth.serviceClient
    .from("food_gallery_entries")
    .select("id, customer_id, storage_path, declared_mime_type, upload_status, expires_at")
    .eq("id", body.entry_id)
    .maybeSingle();

  if (lookupError || !entry) {
    return errorResponse("NOT_FOUND", "Food gallery entry not found.", 404, corsHeaders, requestId);
  }

  if (entry.customer_id !== auth.caller.userId) {
    return errorResponse("FORBIDDEN", "Not authorized to finalize this upload.", 403, corsHeaders, requestId);
  }

  if (entry.upload_status === "validated") {
    return jsonResponse(
      {
        entry_id: entry.id,
        upload_status: "validated",
        expires_at: entry.expires_at,
        request_id: requestId,
      },
      200,
      corsHeaders,
      requestId,
    );
  }

  if (
    (entry.upload_status !== "pending_upload" && entry.upload_status !== "uploaded") ||
    !entry.storage_path
  ) {
    return errorResponse("CONFLICT", "Upload entry is not awaiting finalization.", 409, corsHeaders, requestId);
  }

  const { data: blob, error: downloadError } = await auth.serviceClient.storage
    .from(FOOD_GALLERY_BUCKET)
    .download(entry.storage_path);

  if (downloadError || !blob) {
    return errorResponse(
      "VALIDATION_ERROR",
      "Uploaded file was not found in private storage.",
      422,
      corsHeaders,
      requestId,
    );
  }

  const bytes = new Uint8Array(await blob.arrayBuffer());
  const validation = validateUploadedImageBytes(
    bytes,
    entry.declared_mime_type as AllowedMediaMimeType,
  );

  if (!validation.ok) {
    // Immediately purge invalid/spoofed object from private storage
    await auth.serviceClient.storage
      .from(FOOD_GALLERY_BUCKET)
      .remove([entry.storage_path]);

    await auth.serviceClient
      .from("food_gallery_entries")
      .update({
        upload_status: "rejected",
        rejection_reason: validation.reason,
        storage_path: null,
        deleted_at: new Date().toISOString(),
        deletion_reason: "validation_rejected",
      })
      .eq("id", entry.id);

    return errorResponse("VALIDATION_ERROR", validation.reason, 422, corsHeaders, requestId);
  }

  const checksum = await sha256Hex(bytes);
  const expiresAt = new Date(Date.now() + 90 * 24 * 60 * 60 * 1000).toISOString();

  const { error: updateError } = await auth.serviceClient
    .from("food_gallery_entries")
    .update({
      upload_status: "validated",
      verified_mime_type: validation.verifiedMime,
      file_size_bytes: validation.sizeBytes,
      sha256_checksum: checksum,
      expires_at: expiresAt,
    })
    .eq("id", entry.id);

  if (updateError) {
    return errorResponse("INTERNAL_ERROR", "Failed to finalize upload record.", 500, corsHeaders, requestId);
  }

  return jsonResponse(
    {
      entry_id: entry.id,
      upload_status: "validated",
      verified_mime_type: validation.verifiedMime,
      file_size_bytes: validation.sizeBytes,
      expires_at: expiresAt,
      request_id: requestId,
    },
    200,
    corsHeaders,
    requestId,
  );
});
