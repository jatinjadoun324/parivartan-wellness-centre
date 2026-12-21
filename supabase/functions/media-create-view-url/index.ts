// POST /media-create-view-url (Owning customer OR actively assigned coach ONLY)
// Strictly denies branch_admin, org_admin, and org_owner with HTTP 403 (OD-09).
// Writes a `security` audit log for every cross-user coach view (zero URL stored).

import { writeAuditLog } from "../_shared/audit.ts";
import { requireAuthenticatedCaller } from "../_shared/auth.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import {
  evaluateFoodGalleryViewAccess,
  FOOD_GALLERY_BUCKET,
  FOOD_SIGNED_URL_TTL_SECONDS,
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
    .select("id, organization_id, branch_id, customer_id, storage_path, upload_status, expires_at")
    .eq("id", body.entry_id)
    .maybeSingle();

  if (lookupError || !entry) {
    return errorResponse("NOT_FOUND", "Food gallery entry not found.", 404, corsHeaders, requestId);
  }

  if (
    entry.upload_status !== "validated" ||
    !entry.storage_path ||
    new Date(entry.expires_at).getTime() <= Date.now()
  ) {
    return errorResponse("NOT_FOUND", "Food photo is no longer available.", 404, corsHeaders, requestId);
  }

  // Check active coach assignment ONLY if caller is not the owning customer
  let isAssignedCoach = false;
  if (auth.caller.userId !== entry.customer_id) {
    const { data: assignment } = await auth.serviceClient
      .from("coach_customer_assignments")
      .select("id")
      .eq("organization_id", entry.organization_id)
      .eq("branch_id", entry.branch_id)
      .eq("coach_id", auth.caller.userId)
      .eq("customer_id", entry.customer_id)
      .eq("is_active", true)
      .maybeSingle();

    isAssignedCoach = Boolean(assignment);
  }

  const decision = evaluateFoodGalleryViewAccess(auth.caller, entry, isAssignedCoach);
  if (decision === "denied") {
    return errorResponse(
      "FORBIDDEN",
      "You do not have permission to view this private food photo.",
      403,
      corsHeaders,
      requestId,
    );
  }

  const { data: signed, error: signError } = await auth.serviceClient.storage
    .from(FOOD_GALLERY_BUCKET)
    .createSignedUrl(entry.storage_path, FOOD_SIGNED_URL_TTL_SECONDS);

  if (signError || !signed?.signedUrl) {
    return errorResponse("INTERNAL_ERROR", "Could not create signed view URL.", 500, corsHeaders, requestId);
  }

  if (decision === "assigned_coach") {
    await writeAuditLog(auth.serviceClient, {
      organizationId: entry.organization_id,
      branchId: entry.branch_id,
      actorId: auth.caller.userId,
      actorRole: "coach",
      logCategory: "security",
      action: "food_gallery.signed_url_issued",
      entityType: "food_gallery_entries",
      entityId: entry.id,
      requestId,
      metadata: {
        customer_id: entry.customer_id,
        ttl_seconds: FOOD_SIGNED_URL_TTL_SECONDS,
      },
    });
  }

  return jsonResponse(
    {
      entry_id: entry.id,
      signed_url: signed.signedUrl,
      ttl_seconds: FOOD_SIGNED_URL_TTL_SECONDS,
      expires_in_seconds: FOOD_SIGNED_URL_TTL_SECONDS,
      request_id: requestId,
    },
    200,
    corsHeaders,
    requestId,
  );
});
