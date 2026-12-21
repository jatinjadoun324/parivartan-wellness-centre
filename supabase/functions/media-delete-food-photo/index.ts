// POST /media-delete-food-photo (Owning customer ONLY — OD-09)
// Immediately deletes binary object from `food-gallery-private`, clears
// storage_path, and records deletion_reason = 'customer_deleted'.

import { requireAuthenticatedCaller } from "../_shared/auth.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import { FOOD_GALLERY_BUCKET } from "../_shared/media.ts";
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
    .select("id, customer_id, storage_path, upload_status")
    .eq("id", body.entry_id)
    .maybeSingle();

  if (lookupError || !entry) {
    return errorResponse("NOT_FOUND", "Food gallery entry not found.", 404, corsHeaders, requestId);
  }

  if (entry.customer_id !== auth.caller.userId) {
    return errorResponse("FORBIDDEN", "Only the photo owner can delete this entry.", 403, corsHeaders, requestId);
  }

  if (entry.upload_status === "deleted") {
    return jsonResponse(
      { entry_id: entry.id, upload_status: "deleted", request_id: requestId },
      200,
      corsHeaders,
      requestId,
    );
  }

  if (entry.storage_path) {
    const { error: removeError } = await auth.serviceClient.storage
      .from(FOOD_GALLERY_BUCKET)
      .remove([entry.storage_path]);

    if (removeError && !removeError.message.toLowerCase().includes("not found")) {
      return errorResponse(
        "INTERNAL_ERROR",
        "Failed to remove private image object. Please retry.",
        500,
        corsHeaders,
        requestId,
      );
    }
  }

  const deletedAt = new Date().toISOString();
  const { error: updateError } = await auth.serviceClient
    .from("food_gallery_entries")
    .update({
      upload_status: "deleted",
      storage_path: null,
      deleted_at: deletedAt,
      deletion_reason: "customer_deleted",
    })
    .eq("id", entry.id);

  if (updateError) {
    return errorResponse("INTERNAL_ERROR", "Failed to mark photo deleted.", 500, corsHeaders, requestId);
  }

  return jsonResponse(
    {
      entry_id: entry.id,
      upload_status: "deleted",
      deleted_at: deletedAt,
      request_id: requestId,
    },
    200,
    corsHeaders,
    requestId,
  );
});
