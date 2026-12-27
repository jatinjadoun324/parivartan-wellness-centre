import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  buildManagementPdfBytes,
  CHALLENGE_ENROLMENTS_LABEL,
  computeDeletionSlaDeadlines,
  evaluateExportPermission,
  isPastRetention,
  REFUND_POLICY_LABEL,
  rowsToCsv,
  sanitizeCsvCell,
} from "./m6.ts";

Deno.test("sanitizeCsvCell neutralizes formula injection prefixes", () => {
  assertEquals(sanitizeCsvCell("=SUM(A1:A2)"), `"'=SUM(A1:A2)"`);
  assertEquals(sanitizeCsvCell("+cmd|' /C calc'!A0"), `"'${"+cmd|' /C calc'!A0"}"`);
  assertEquals(sanitizeCsvCell("@mention"), `"'@mention"`);
  assertEquals(sanitizeCsvCell('Safe "quoted" text'), `"Safe ""quoted"" text"`);
  const csv = rowsToCsv(["metric", "value"], [{ metric: "refund_policy", value: REFUND_POLICY_LABEL }]);
  assert(csv.includes(REFUND_POLICY_LABEL));
});

Deno.test("evaluateExportPermission enforces OD-18 matrix", () => {
  // Coach denied bulk export
  assertEquals(
    evaluateExportPermission({
      role: "coach",
      format: "csv",
      reportType: "analytics_summary",
      aal: "aal1",
      requestedBranchId: "b-1",
      assignedBranchIds: ["b-1"],
    }).allowed,
    false,
  );

  // Branch admin denied PDF & cross-branch CSV
  assertEquals(
    evaluateExportPermission({
      role: "branch_admin",
      format: "pdf",
      reportType: "analytics_summary",
      aal: "aal2",
      requestedBranchId: "b-1",
      assignedBranchIds: ["b-1"],
    }).allowed,
    false,
  );
  assertEquals(
    evaluateExportPermission({
      role: "branch_admin",
      format: "csv",
      reportType: "analytics_summary",
      aal: "aal2",
      requestedBranchId: "b-2",
      assignedBranchIds: ["b-1"],
    }).allowed,
    false,
  );

  // Branch admin allowed own-branch CSV at aal2
  assertEquals(
    evaluateExportPermission({
      role: "branch_admin",
      format: "csv",
      reportType: "analytics_summary",
      aal: "aal2",
      requestedBranchId: "b-1",
      assignedBranchIds: ["b-1"],
    }).allowed,
    true,
  );

  // Org admin allowed org-wide PDF at aal2
  const orgPdf = evaluateExportPermission({
    role: "org_admin",
    format: "pdf",
    reportType: "analytics_summary",
    aal: "aal2",
    requestedBranchId: null,
    assignedBranchIds: [],
  });
  assertEquals(orgPdf.allowed, true);
  assertEquals(orgPdf.effectiveBranchId, null);

  // Customer allowed self_history JSON, denied analytics CSV
  assertEquals(
    evaluateExportPermission({
      role: "customer",
      format: "json",
      reportType: "self_history",
      aal: "aal1",
      requestedBranchId: null,
      assignedBranchIds: [],
    }).allowed,
    true,
  );
  assertEquals(
    evaluateExportPermission({
      role: "customer",
      format: "csv",
      reportType: "analytics_summary",
      aal: "aal1",
      requestedBranchId: null,
      assignedBranchIds: [],
    }).allowed,
    false,
  );
});

Deno.test("computeDeletionSlaDeadlines sets +7d review and +30d fulfillment SLAs", () => {
  const requested = new Date("2026-12-01T00:00:00.000Z");
  const deadlines = computeDeletionSlaDeadlines(requested);
  assertEquals(deadlines.reviewDueAt, "2026-12-08T00:00:00.000Z");
  assertEquals(deadlines.fulfillmentDueAt, "2026-12-31T00:00:00.000Z");
});

Deno.test("isPastRetention respects null/purpose-bound and day thresholds", () => {
  const now = new Date("2026-12-25T00:00:00.000Z");
  assertEquals(isPastRetention("2025-01-01T00:00:00.000Z", null, now), false);
  assertEquals(isPastRetention("2026-09-20T00:00:00.000Z", 90, now), true);
  assertEquals(isPastRetention("2026-12-01T00:00:00.000Z", 90, now), false);
});

Deno.test("buildManagementPdfBytes produces valid PDF 1.4 header with Option A1/B1 labels", () => {
  const bytes = buildManagementPdfBytes("PARIVARTAN Report", [
    `refunds: ${REFUND_POLICY_LABEL}`,
    `challenges: ${CHALLENGE_ENROLMENTS_LABEL}`,
  ]);
  const text = new TextDecoder().decode(bytes);
  assert(text.startsWith("%PDF-1.4\n"));
  assert(text.includes("%%EOF"));
  assert(text.includes("Strict NO-Refund Policy"));
  assert(text.includes("Module Deferred"));
});
