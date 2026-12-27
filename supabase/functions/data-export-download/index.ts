// POST /data-export-download (OD-18)
// Re-verifies caller ownership/branch scope & unexpired TTL before issuing a
// fresh 15-minute signed URL from `exports-private`.

import { requireAuthenticatedCaller } from "../_shared/auth.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import { EXPORT_SIGNED_URL_TTL_SECONDS } from "../_shared/m6.ts";
import { isUuid } from "../_shared/validation.ts";

Deno.serve(async (req: Request): Promise<Response> => {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;

  const corsHeaders = buildCorsHeaders(req);
  const requestId = getRequestId(req);

  if (req.method !== "POST" && req.method !== "GET") {
    return errorResponse("VALIDATION_ERROR", "Method not allowed.", 405, corsHeaders, requestId);
  }

  const auth = await requireAuthenticatedCaller(req, corsHeaders, requestId);
  if (auth instanceof Response) return auth;

  let jobId: unknown;
  if (req.method === "GET") {
    jobId = new URL(req.url).searchParams.get("export_job_id");
  } else {
    try {
      const body = await req.json();
      jobId = body?.export_job_id;
    } catch {
      return errorResponse("VALIDATION_ERROR", "Invalid JSON body.", 400, corsHeaders, requestId);
    }
  }

  if (!isUuid(jobId)) {
    return errorResponse("VALIDATION_ERROR", "Valid export_job_id required.", 422, corsHeaders, requestId);
  }

  const { data: job } = await auth.serviceClient
    .from("data_export_jobs")
    .select("id, organization_id, branch_id, requested_by, status, storage_path, expires_at")
    .eq("id", jobId)
    .maybeSingle();

  if (!job || job.organization_id !== auth.caller.organizationId) {
    return errorResponse("NOT_FOUND", "Export job not found.", 404, corsHeaders, requestId);
  }

  const isOrgAdmin =
    auth.caller.aal === "aal2" &&
    auth.caller.roles.some((r) => r.is_active && (r.role === "org_owner" || r.role === "org_admin"));
  if (job.requested_by !== auth.caller.userId && !isOrgAdmin) {
    return errorResponse("FORBIDDEN", "Not authorized to download this export.", 403, corsHeaders, requestId);
  }

  if (job.status !== "ready" || !job.storage_path || Date.parse(job.expires_at) <= Date.now()) {
    return errorResponse("VALIDATION_ERROR", "Export link has expired.", 410, corsHeaders, requestId);
  }

  const { data: signed, error: signError } = await auth.serviceClient.storage
    .from("exports-private")
    .createSignedUrl(job.storage_path, EXPORT_SIGNED_URL_TTL_SECONDS);
  if (signError || !signed?.signedUrl) {
    return errorResponse("INTERNAL_ERROR", "Unable to sign export download URL.", 500, corsHeaders, requestId);
  }

  return jsonResponse(
    {
      export_job_id: job.id,
      signed_url: signed.signedUrl,
      signed_url_expires_in_seconds: EXPORT_SIGNED_URL_TTL_SECONDS,
      request_id: requestId,
    },
    200,
    corsHeaders,
    requestId,
  );
});
