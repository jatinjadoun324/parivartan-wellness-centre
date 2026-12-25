// POST /data-export-create (OD-14 & OD-18 Option A1 / B1)
// Server-side CSV/PDF/JSON export generation to private `exports-private` bucket.
// Strictly enforces role/branch/format permissions; excludes Food Gallery & private wellness notes.

import { extractBearerToken, requireAuthenticatedCaller } from "../_shared/auth.ts";
import { createUserClient } from "../_shared/clients.ts";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import {
  buildManagementPdfBytes,
  CHALLENGE_ENROLMENTS_LABEL,
  evaluateExportPermission,
  EXPORT_FILE_EXPIRY_MS,
  EXPORT_SIGNED_URL_TTL_SECONDS,
  REFUND_POLICY_LABEL,
  rowsToCsv,
  type CallerRole,
  type ExportFormat,
} from "../_shared/m6.ts";
import { isUuid } from "../_shared/validation.ts";

function resolveHighestRole(roles: readonly { role: string; is_active: boolean }[]): CallerRole {
  const active = new Set(roles.filter((r) => r.is_active).map((r) => r.role));
  if (active.has("org_owner")) return "org_owner";
  if (active.has("org_admin")) return "org_admin";
  if (active.has("branch_admin")) return "branch_admin";
  if (active.has("coach")) return "coach";
  return "customer";
}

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

  const token = extractBearerToken(req);
  if (!token) {
    return errorResponse("UNAUTHENTICATED", "Missing bearer token.", 401, corsHeaders, requestId);
  }

  let body: {
    report_type?: unknown;
    format?: unknown;
    branch_id?: unknown;
    date_from?: unknown;
    date_to?: unknown;
  };
  try {
    body = await req.json();
  } catch {
    return errorResponse("VALIDATION_ERROR", "Invalid JSON body.", 400, corsHeaders, requestId);
  }

  const reportType =
    typeof body.report_type === "string" && body.report_type.trim().length > 0
      ? body.report_type.trim()
      : "analytics_summary";
  const format = body.format;
  if (format !== "csv" && format !== "pdf" && format !== "json") {
    return errorResponse("VALIDATION_ERROR", "format must be csv, pdf, or json.", 422, corsHeaders, requestId);
  }

  const requestedBranchId =
    body.branch_id === null || body.branch_id === undefined
      ? null
      : isUuid(body.branch_id)
        ? body.branch_id
        : "INVALID";
  if (requestedBranchId === "INVALID") {
    return errorResponse("VALIDATION_ERROR", "Invalid branch_id UUID.", 422, corsHeaders, requestId);
  }

  const role = resolveHighestRole(auth.caller.roles);
  const assignedBranchIds = auth.caller.roles
    .filter((r) => r.is_active && r.role === "branch_admin" && r.branch_id)
    .map((r) => r.branch_id as string);

  const perm = evaluateExportPermission({
    role,
    format: format as ExportFormat,
    reportType,
    aal: auth.caller.aal,
    requestedBranchId,
    assignedBranchIds,
  });
  if (!perm.allowed) {
    return errorResponse("FORBIDDEN", perm.reason ?? "Export forbidden.", perm.status, corsHeaders, requestId);
  }

  const dateFrom =
    typeof body.date_from === "string" && !Number.isNaN(Date.parse(body.date_from))
      ? new Date(body.date_from).toISOString()
      : new Date(Date.now() - 30 * 86_400_000).toISOString();
  const dateTo =
    typeof body.date_to === "string" && !Number.isNaN(Date.parse(body.date_to))
      ? new Date(body.date_to).toISOString()
      : new Date().toISOString();

  const userClient = createUserClient(token);
  let bytes: Uint8Array;
  let contentType = "text/csv";
  let rowCount = 0;

  if (reportType === "self_history" && role === "customer") {
    const [membershipsRes, paymentsRes, ledgerRes] = await Promise.all([
      userClient
        .from("memberships")
        .select("id, plan_name_snapshot, status, starts_at, ends_at")
        .eq("customer_id", auth.caller.userId),
      userClient
        .from("payments")
        .select("id, receipt_number, amount_minor, tax_minor, currency, method, status, verified_at")
        .eq("customer_id", auth.caller.userId),
      userClient
        .from("point_ledger")
        .select("id, entry_type, points_delta, reason, created_at")
        .eq("customer_id", auth.caller.userId),
    ]);
    const payload = {
      exported_at: new Date().toISOString(),
      notice: "Excludes private Food Gallery images and wellness reflection notes by default.",
      memberships: membershipsRes.data ?? [],
      payments: paymentsRes.data ?? [],
      point_ledger: ledgerRes.data ?? [],
    };
    rowCount = payload.memberships.length + payload.payments.length + payload.point_ledger.length;
    if (format === "json") {
      bytes = new TextEncoder().encode(JSON.stringify(payload, null, 2));
      contentType = "application/json";
    } else {
      const csv = rowsToCsv(
        ["category", "id", "status_or_type", "amount_or_points", "timestamp"],
        [
          ...payload.memberships.map((m) => ({
            category: "membership",
            id: m.id,
            status_or_type: m.status,
            amount_or_points: m.plan_name_snapshot,
            timestamp: m.starts_at,
          })),
          ...payload.payments.map((p) => ({
            category: "payment",
            id: p.id,
            status_or_type: p.status,
            amount_or_points: p.amount_minor,
            timestamp: p.verified_at,
          })),
          ...payload.point_ledger.map((l) => ({
            category: "points",
            id: l.id,
            status_or_type: l.entry_type,
            amount_or_points: l.points_delta,
            timestamp: l.created_at,
          })),
        ],
      );
      bytes = new TextEncoder().encode(csv);
      contentType = "text/csv";
    }
  } else {
    const { data: summary, error: rpcError } = await userClient.rpc("rpc_get_analytics_summary", {
      p_branch_id: perm.effectiveBranchId,
      p_date_from: dateFrom,
      p_date_to: dateTo,
    });
    if (rpcError || !summary) {
      return errorResponse("FORBIDDEN", rpcError?.message ?? "Unable to compute analytics.", 403, corsHeaders, requestId);
    }

    const flatRows = [
      { metric: "active_memberships", value: summary.memberships?.active ?? 0 },
      { metric: "grace_memberships", value: summary.memberships?.grace ?? 0 },
      { metric: "frozen_memberships_separate", value: summary.memberships?.frozen ?? 0 },
      { metric: "expired_memberships", value: summary.memberships?.expired ?? 0 },
      { metric: "gross_collections_inr_minor", value: summary.collections?.gross_collections_minor ?? 0 },
      { metric: "tax_gst_inr_minor_separate", value: summary.collections?.tax_minor ?? 0 },
      { metric: "completed_refunds_inr_minor", value: 0 },
      { metric: "refund_policy", value: REFUND_POLICY_LABEL },
      { metric: "net_collections_inr_minor", value: summary.collections?.net_collections_minor ?? 0 },
      { metric: "pending_orders_inr_minor_separate", value: summary.collections?.pending_orders_minor ?? 0 },
      { metric: "failed_payments_inr_minor_separate", value: summary.collections?.failed_payments_minor ?? 0 },
      { metric: "confirmed_session_bookings", value: summary.engagement?.sessions?.confirmed_bookings ?? 0 },
      { metric: "verified_session_attendance", value: summary.engagement?.sessions?.verified_attendance ?? 0 },
      { metric: "confirmed_event_registrations", value: summary.engagement?.events?.confirmed_registrations ?? 0 },
      { metric: "verified_challenge_completions", value: summary.engagement?.verified_challenge_completions ?? 0 },
      { metric: "challenge_enrolments", value: CHALLENGE_ENROLMENTS_LABEL },
    ];
    rowCount = flatRows.length;

    if (format === "pdf") {
      bytes = buildManagementPdfBytes("PARIVARTAN Management Analytics Report", [
        `Scope: ${perm.effectiveBranchId ?? "Organization-wide"} | Period: ${dateFrom.slice(0, 10)} to ${dateTo.slice(0, 10)}`,
        "Disclaimer: Management cash-collection metrics (not statutory accounting revenue).",
        "Excludes Food Gallery photos and private wellness notes.",
        ...flatRows.map((r) => `${r.metric}: ${r.value}`),
      ]);
      contentType = "application/pdf";
    } else {
      bytes = new TextEncoder().encode(rowsToCsv(["metric", "value"], flatRows));
      contentType = "text/csv";
    }
  }

  const jobId = crypto.randomUUID();
  const storagePath = `exports/${auth.caller.organizationId}/${jobId}.${format}`;
  const expiresAt = new Date(Date.now() + EXPORT_FILE_EXPIRY_MS).toISOString();

  const { error: uploadError } = await auth.serviceClient.storage
    .from("exports-private")
    .upload(storagePath, bytes, { contentType, upsert: false });
  if (uploadError) {
    return errorResponse("INTERNAL_ERROR", "Failed to store generated export.", 500, corsHeaders, requestId);
  }

  await auth.serviceClient.from("data_export_jobs").insert({
    id: jobId,
    organization_id: auth.caller.organizationId,
    branch_id: perm.effectiveBranchId,
    requested_by: auth.caller.userId,
    requested_role: role,
    report_type: reportType,
    format,
    status: "ready",
    filters_jsonb: { date_from: dateFrom, date_to: dateTo, branch_id: perm.effectiveBranchId },
    storage_path: storagePath,
    row_count: rowCount,
    expires_at: expiresAt,
    completed_at: new Date().toISOString(),
  });

  await auth.serviceClient.from("audit_logs").insert({
    organization_id: auth.caller.organizationId,
    branch_id: perm.effectiveBranchId,
    actor_id: auth.caller.userId,
    actor_role: role,
    log_category: perm.effectiveBranchId === null && role !== "customer" ? "security" : "operational",
    action: "export.generated",
    entity_type: "data_export_jobs",
    entity_id: jobId,
    metadata_jsonb: { report_type: reportType, format, row_count: rowCount },
  });

  const { data: signed } = await auth.serviceClient.storage
    .from("exports-private")
    .createSignedUrl(storagePath, EXPORT_SIGNED_URL_TTL_SECONDS);

  return jsonResponse(
    {
      export_job_id: jobId,
      format,
      row_count: rowCount,
      signed_url: signed?.signedUrl ?? null,
      signed_url_expires_in_seconds: EXPORT_SIGNED_URL_TTL_SECONDS,
      expires_at: expiresAt,
      request_id: requestId,
    },
    201,
    corsHeaders,
    requestId,
  );
});
