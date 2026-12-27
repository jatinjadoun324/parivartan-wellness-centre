// Shared M6 DPDP Compliance, Retention & Analytics Export Helpers
// Decisions: OD-14 (7d review / 30d purge / configurable retention),
//            OD-18 Option A1 (NO refunds), Option B1 (challenges deferred).

export type ExportFormat = "csv" | "pdf" | "json";
export type CallerRole = "customer" | "coach" | "branch_admin" | "org_admin" | "org_owner";

export const EXPORT_SIGNED_URL_TTL_SECONDS = 900; // 15 minutes
export const EXPORT_FILE_EXPIRY_MS = 60 * 60 * 1000; // 1 hour
export const DELETION_REVIEW_SLA_DAYS = 7;
export const DELETION_FULFILLMENT_SLA_DAYS = 30;
export const REFUND_POLICY_LABEL = "N/A — Strict NO-Refund Policy";
export const CHALLENGE_ENROLMENTS_LABEL = "N/A — Module Deferred";

export function computeDeletionSlaDeadlines(requestedAt: Date): {
  reviewDueAt: string;
  fulfillmentDueAt: string;
} {
  const review = new Date(requestedAt.getTime() + DELETION_REVIEW_SLA_DAYS * 86_400_000);
  const fulfill = new Date(requestedAt.getTime() + DELETION_FULFILLMENT_SLA_DAYS * 86_400_000);
  return {
    reviewDueAt: review.toISOString(),
    fulfillmentDueAt: fulfill.toISOString(),
  };
}

/**
 * Neutralizes spreadsheet formula injection (CWE-1236) and safely quotes CSV values.
 */
export function sanitizeCsvCell(value: unknown): string {
  const raw = value === null || value === undefined ? "" : String(value);
  const neutralized = /^[=+\-@\t\r]/.test(raw) ? `'${raw}` : raw;
  const escaped = neutralized.replace(/"/g, '""');
  return `"${escaped}"`;
}

export function rowsToCsv(headers: readonly string[], rows: readonly Record<string, unknown>[]): string {
  const headerLine = headers.map((h) => sanitizeCsvCell(h)).join(",");
  const dataLines = rows.map((row) => headers.map((h) => sanitizeCsvCell(row[h])).join(","));
  return [headerLine, ...dataLines].join("\n") + "\n";
}

/**
 * Enforces OD-18 export RBAC matrix server-side.
 */
export function evaluateExportPermission(params: {
  role: CallerRole;
  format: ExportFormat;
  reportType: string;
  aal: string | null;
  requestedBranchId: string | null;
  assignedBranchIds: readonly string[];
}): { allowed: boolean; status: number; reason?: string; effectiveBranchId: string | null } {
  const { role, format, reportType, aal, requestedBranchId, assignedBranchIds } = params;

  if (role === "coach") {
    return {
      allowed: false,
      status: 403,
      reason: "Coaches have assigned-customer operational views only; bulk export is forbidden.",
      effectiveBranchId: null,
    };
  }

  if (role === "customer") {
    if (reportType !== "self_history") {
      return {
        allowed: false,
        status: 403,
        reason: "Customers may export personal activity history only.",
        effectiveBranchId: null,
      };
    }
    if (format === "pdf") {
      return {
        allowed: false,
        status: 403,
        reason: "Customer self-export supports JSON or CSV only.",
        effectiveBranchId: null,
      };
    }
    return { allowed: true, status: 200, effectiveBranchId: null };
  }

  if (aal !== "aal2") {
    return {
      allowed: false,
      status: 403,
      reason: "MFA verification (aal2) is required for administrative exports.",
      effectiveBranchId: null,
    };
  }

  if (role === "branch_admin") {
    if (format !== "csv") {
      return {
        allowed: false,
        status: 403,
        reason: "Branch Admins may export CSV reports for their assigned branch only (PDF requires Org Admin/Owner).",
        effectiveBranchId: null,
      };
    }
    const targetBranch = requestedBranchId ?? assignedBranchIds[0] ?? null;
    if (!targetBranch || !assignedBranchIds.includes(targetBranch)) {
      return {
        allowed: false,
        status: 403,
        reason: "Branch Admins cannot export data outside their assigned branch.",
        effectiveBranchId: null,
      };
    }
    return { allowed: true, status: 200, effectiveBranchId: targetBranch };
  }

  // org_admin / org_owner
  return { allowed: true, status: 200, effectiveBranchId: requestedBranchId };
}

/**
 * Generates a compact, valid single-page PDF 1.4 summary report for management cash collections.
 * Avoids external PDF dependencies in Edge Runtime while escaping PDF string literals.
 */
export function buildManagementPdfBytes(title: string, lines: readonly string[]): Uint8Array {
  const escapePdf = (text: string) =>
    text
      .replace(/[^\x20-\x7E]/g, " ")
      .replace(/\\/g, "\\\\")
      .replace(/\(/g, "\\(")
      .replace(/\)/g, "\\)");

  const streamLines = [
    "BT",
    "/F1 14 Tf",
    "50 760 Td",
    `(${escapePdf(title)}) Tj`,
    "/F1 10 Tf",
    "0 -22 Td",
    ...lines.flatMap((line) => [`(${escapePdf(line)}) Tj`, "0 -15 Td"]),
    "ET",
  ].join("\n");

  const objects = [
    "1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj",
    "2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >> endobj",
    "3 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >> endobj",
    `4 0 obj << /Length ${streamLines.length} >> stream\n${streamLines}\nendstream endobj`,
    "5 0 obj << /Type /Font /Subtype /Type1 /BaseFont /Helvetica >> endobj",
  ];

  let body = "%PDF-1.4\n";
  const offsets: number[] = [0];
  for (const obj of objects) {
    offsets.push(body.length);
    body += `${obj}\n`;
  }
  const xrefOffset = body.length;
  body += `xref\n0 ${objects.length + 1}\n`;
  body += "0000000000 65535 f \n";
  for (let i = 1; i < offsets.length; i++) {
    body += `${String(offsets[i]).padStart(10, "0")} 00000 n \n`;
  }
  body += `trailer << /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n${xrefOffset}\n%%EOF\n`;
  return new TextEncoder().encode(body);
}

/**
 * Computes whether a retention category cutoff date has elapsed for a record timestamp.
 */
export function isPastRetention(
  recordTimestampIso: string,
  retentionDays: number | null,
  now: Date = new Date(),
): boolean {
  if (retentionDays === null || retentionDays <= 0) return false;
  const ageMs = now.getTime() - Date.parse(recordTimestampIso);
  return ageMs >= retentionDays * 86_400_000;
}
