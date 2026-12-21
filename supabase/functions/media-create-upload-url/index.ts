// POST /media-create-upload-url (Customer only — OD-09)
// Reserves a serialized 5/day Food Gallery slot via fn_reserve_food_gallery_slot
// and issues a short-lived signed PUT URL to private bucket `food-gallery-private`.

import { requireAuthenticatedCaller } from "../_shared/auth.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import {
  FOOD_GALLERY_BUCKET,
  isAllowedMealType,
  isValidDeclaredMedia,
} from "../_shared/media.ts";
import { normalizeOptionalString } from "../_shared/validation.ts";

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
      "Only active customers can upload Food Gallery photos.",
      403,
      corsHeaders,
      requestId,
    );
  }

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return errorResponse("VALIDATION_ERROR", "Invalid JSON body.", 400, corsHeaders, requestId);
  }

  const declaredCheck = isValidDeclaredMedia(
    body.declared_mime_type,
    body.declared_size_bytes,
  );
  if (!declaredCheck.ok) {
    return errorResponse("VALIDATION_ERROR", declaredCheck.message, 422, corsHeaders, requestId);
  }

  const mealType = body.meal_type === undefined ? "other" : body.meal_type;
  if (!isAllowedMealType(mealType)) {
    return errorResponse("VALIDATION_ERROR", "Invalid meal_type.", 422, corsHeaders, requestId);
  }

  const caption = normalizeOptionalString(body.caption, 500);

  const { data: reserved, error: reserveError } = await auth.serviceClient.rpc(
    "fn_reserve_food_gallery_slot",
    {
      p_customer_id: auth.caller.userId,
      p_meal_type: mealType,
      p_caption: caption,
      p_declared_mime_type: declaredCheck.mime,
      p_declared_size_bytes: declaredCheck.sizeBytes,
    },
  );

  if (reserveError || !reserved) {
    const msg = reserveError?.message ?? "Failed to reserve upload slot.";
    if (msg.includes("FOOD_QUOTA_EXCEEDED")) {
      return errorResponse(
        "RATE_LIMITED",
        "Daily limit reached: maximum 5 food photos per day.",
        429,
        corsHeaders,
        requestId,
      );
    }
    return errorResponse("VALIDATION_ERROR", msg, 422, corsHeaders, requestId);
  }

  const slot = reserved as {
    entry_id: string;
    photo_date: string;
    storage_path: string;
    expires_at: string;
    remaining_today: number;
  };

  const { data: signed, error: signError } = await auth.serviceClient.storage
    .from(FOOD_GALLERY_BUCKET)
    .createSignedUploadUrl(slot.storage_path);

  if (signError || !signed?.signedUrl) {
    // Roll back pending slot cleanly if signed URL generation fails
    await auth.serviceClient
      .from("food_gallery_entries")
      .update({
        upload_status: "deleted",
        storage_path: null,
        deleted_at: new Date().toISOString(),
        deletion_reason: "abandoned_upload",
      })
      .eq("id", slot.entry_id);

    return errorResponse(
      "INTERNAL_ERROR",
      "Could not prepare private upload URL.",
      500,
      corsHeaders,
      requestId,
    );
  }

  return jsonResponse(
    {
      entry_id: slot.entry_id,
      photo_date: slot.photo_date,
      storage_path: slot.storage_path,
      upload_url: signed.signedUrl,
      token: signed.token,
      expires_at: slot.expires_at,
      remaining_today: slot.remaining_today,
      request_id: requestId,
    },
    201,
    corsHeaders,
    requestId,
  );
});
