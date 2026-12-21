// Unit tests for M3 Private Food Gallery validation, magic-byte inspection,
// SHA-256 digest, zero-admin-access authorization, and wellness sync validation
// (OD-04, OD-09, OD-15).

import {
  detectImageMimeFromMagicBytes,
  evaluateFoodGalleryViewAccess,
  isValidDeclaredMedia,
  MAX_FOOD_PHOTO_BYTES,
  sha256Hex,
  validateSyncBatchPayload,
  validateUploadedImageBytes,
} from "./media.ts";
import type { CallerIdentity } from "./rbac.ts";

function assertEquals<T>(actual: T, expected: T, msg?: string): void {
  if (actual !== expected) {
    throw new Error(`${msg ?? "Assertion failed"}: expected ${expected}, got ${actual}`);
  }
}

const ORG_ID = "00000000-0000-4000-8000-000000000001";
const BRANCH_A = "00000000-0000-4000-8000-000000000101";
const CUSTOMER_A1 = "00000000-0000-4000-8000-000000001007";

const JPEG_BYTES = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]);
const PNG_BYTES = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00]);
const WEBP_BYTES = new Uint8Array([
  0x52, 0x49, 0x46, 0x46, // RIFF
  0x24, 0x00, 0x00, 0x00, // size
  0x57, 0x45, 0x42, 0x50, // WEBP
]);
const SVG_BYTES = new TextEncoder().encode('<svg xmlns="http://www.w3.org/2000/svg"><script>alert(1)</script></svg>');
const HTML_BYTES = new TextEncoder().encode("<!doctype html><script>alert(1)</script>");
const PDF_BYTES = new TextEncoder().encode("%PDF-1.7 test");
const EXE_BYTES = new Uint8Array([0x4d, 0x5a, 0x90, 0x00, 0x03]); // MZ header

Deno.test("magic-byte detection accepts genuine JPEG, PNG, and WebP only", () => {
  assertEquals(detectImageMimeFromMagicBytes(JPEG_BYTES), "image/jpeg");
  assertEquals(detectImageMimeFromMagicBytes(PNG_BYTES), "image/png");
  assertEquals(detectImageMimeFromMagicBytes(WEBP_BYTES), "image/webp");
});

Deno.test("magic-byte detection rejects SVG, HTML, PDF, executables, and empty files", () => {
  assertEquals(detectImageMimeFromMagicBytes(SVG_BYTES), null);
  assertEquals(detectImageMimeFromMagicBytes(HTML_BYTES), null);
  assertEquals(detectImageMimeFromMagicBytes(PDF_BYTES), null);
  assertEquals(detectImageMimeFromMagicBytes(EXE_BYTES), null);
  assertEquals(detectImageMimeFromMagicBytes(new Uint8Array([])), null);
});

Deno.test("validateUploadedImageBytes rejects disguised SVG and MIME mismatches", () => {
  const disguisedSvg = validateUploadedImageBytes(SVG_BYTES, "image/jpeg");
  assertEquals(disguisedSvg.ok, false, "SVG disguised as JPEG must be rejected");

  const mismatch = validateUploadedImageBytes(PNG_BYTES, "image/jpeg");
  assertEquals(mismatch.ok, false, "PNG bytes declared as JPEG must be rejected");

  const valid = validateUploadedImageBytes(WEBP_BYTES, "image/webp");
  assertEquals(valid.ok, true);
  if (valid.ok) assertEquals(valid.verifiedMime, "image/webp");
});

Deno.test("isValidDeclaredMedia enforces 8 MB cap and strict MIME allowlist", () => {
  assertEquals(isValidDeclaredMedia("image/jpeg", MAX_FOOD_PHOTO_BYTES).ok, true);
  assertEquals(isValidDeclaredMedia("image/jpeg", MAX_FOOD_PHOTO_BYTES + 1).ok, false);
  assertEquals(isValidDeclaredMedia("image/png", 0).ok, false);
  assertEquals(isValidDeclaredMedia("image/png", 102.5).ok, false);
  assertEquals(isValidDeclaredMedia("image/svg+xml", 1024).ok, false);
  assertEquals(isValidDeclaredMedia("application/pdf", 1024).ok, false);
});

Deno.test("sha256Hex returns deterministic 64-char hex digest", async () => {
  const digest = await sha256Hex(JPEG_BYTES);
  assertEquals(digest.length, 64);
  assertEquals(digest, await sha256Hex(JPEG_BYTES));
});

Deno.test("evaluateFoodGalleryViewAccess strictly denies branch_admin, org_admin, and org_owner (OD-09)", () => {
  const entry = {
    organization_id: ORG_ID,
    branch_id: BRANCH_A,
    customer_id: CUSTOMER_A1,
  };

  const owner: CallerIdentity = {
    userId: CUSTOMER_A1,
    organizationId: ORG_ID,
    aal: "aal1",
    roles: [{ role: "customer", organization_id: ORG_ID, branch_id: BRANCH_A, is_active: true }],
  };
  assertEquals(evaluateFoodGalleryViewAccess(owner, entry, false), "owner");

  const assignedCoach: CallerIdentity = {
    userId: "00000000-0000-4000-8000-000000001005",
    organizationId: ORG_ID,
    aal: "aal1",
    roles: [{ role: "coach", organization_id: ORG_ID, branch_id: BRANCH_A, is_active: true }],
  };
  assertEquals(evaluateFoodGalleryViewAccess(assignedCoach, entry, true), "assigned_coach");
  assertEquals(evaluateFoodGalleryViewAccess(assignedCoach, entry, false), "denied");

  const branchAdmin: CallerIdentity = {
    userId: "00000000-0000-4000-8000-000000001003",
    organizationId: ORG_ID,
    aal: "aal2",
    roles: [{ role: "branch_admin", organization_id: ORG_ID, branch_id: BRANCH_A, is_active: true }],
  };
  assertEquals(evaluateFoodGalleryViewAccess(branchAdmin, entry, false), "denied");

  const orgAdmin: CallerIdentity = {
    userId: "00000000-0000-4000-8000-000000001002",
    organizationId: ORG_ID,
    aal: "aal2",
    roles: [{ role: "org_admin", organization_id: ORG_ID, branch_id: null, is_active: true }],
  };
  assertEquals(evaluateFoodGalleryViewAccess(orgAdmin, entry, false), "denied");

  const orgOwner: CallerIdentity = {
    userId: "00000000-0000-4000-8000-000000001001",
    organizationId: ORG_ID,
    aal: "aal2",
    roles: [{ role: "org_owner", organization_id: ORG_ID, branch_id: null, is_active: true }],
  };
  assertEquals(evaluateFoodGalleryViewAccess(orgOwner, entry, false), "denied");

  const crossOrgCoach: CallerIdentity = {
    ...assignedCoach,
    organizationId: "00000000-0000-4000-8000-000000000099",
  };
  assertEquals(evaluateFoodGalleryViewAccess(crossOrgCoach, entry, true), "denied");
});

Deno.test("validateSyncBatchPayload enforces batch bounds, UUIDs, and entity allowlist", () => {
  const valid = validateSyncBatchPayload({
    items: [
      {
        local_id: "00000000-0000-4000-8000-000000009901",
        entity_type: "hydration",
        payload: { log_date: "2026-12-21", amount_ml: 250 },
      },
    ],
  });
  assertEquals(valid.ok, true);
  if (valid.ok) {
    assertEquals(valid.items[0].operation, "upsert");
  }

  assertEquals(validateSyncBatchPayload({ items: [] }).ok, false);
  assertEquals(
    validateSyncBatchPayload({
      items: Array.from({ length: 51 }, (_, i) => ({
        local_id: `00000000-0000-4000-8000-${String(i).padStart(12, "0")}`,
        entity_type: "hydration",
        payload: {},
      })),
    }).ok,
    false,
  );
  assertEquals(
    validateSyncBatchPayload({
      items: [{ local_id: "not-a-uuid", entity_type: "hydration", payload: {} }],
    }).ok,
    false,
  );
  assertEquals(
    validateSyncBatchPayload({
      items: [{ local_id: "00000000-0000-4000-8000-000000009902", entity_type: "food_photo", payload: {} }],
    }).ok,
    false,
  );
});
