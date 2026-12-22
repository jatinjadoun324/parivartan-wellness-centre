// Shared Private Food Gallery & Wellness Sync validation helpers (OD-09, OD-15).
// Pure functions with zero external deps for deterministic Deno unit testing.

import type { CallerIdentity } from "./rbac.ts";
import { isUuid } from "./validation.ts";

export const FOOD_GALLERY_BUCKET = "food-gallery-private";
export const MAX_FOOD_PHOTO_BYTES = 8_388_608; // 8 MB (OD-09)
export const FOOD_SIGNED_URL_TTL_SECONDS = 120; // 2 minutes (OD-09)
export const MAX_FOOD_PHOTOS_PER_DAY = 5;
export const MAX_SYNC_BATCH_SIZE = 50;

export const ALLOWED_MEDIA_MIME_TYPES = [
  "image/jpeg",
  "image/png",
  "image/webp",
] as const;

export type AllowedMediaMimeType = (typeof ALLOWED_MEDIA_MIME_TYPES)[number];

export const ALLOWED_MEAL_TYPES = [
  "breakfast",
  "lunch",
  "dinner",
  "snack",
  "beverage",
  "other",
] as const;

export type MealType = (typeof ALLOWED_MEAL_TYPES)[number];

export const ALLOWED_SYNC_ENTITIES = [
  "daily_log",
  "hydration",
  "activity",
  "habit",
  "habit_completion",
] as const;

export type SyncEntityType = (typeof ALLOWED_SYNC_ENTITIES)[number];

const MIME_SET = new Set<string>(ALLOWED_MEDIA_MIME_TYPES);
const MEAL_SET = new Set<string>(ALLOWED_MEAL_TYPES);
const SYNC_ENTITY_SET = new Set<string>(ALLOWED_SYNC_ENTITIES);

export function isAllowedMediaMime(value: unknown): value is AllowedMediaMimeType {
  return typeof value === "string" && MIME_SET.has(value);
}

export function isAllowedMealType(value: unknown): value is MealType {
  return typeof value === "string" && MEAL_SET.has(value);
}

/**
 * Inspects real binary magic bytes to prevent disguised SVG/HTML/executable uploads.
 * Returns null for anything that is not a genuine JPEG, PNG, or WebP header.
 */
export function detectImageMimeFromMagicBytes(
  bytes: Uint8Array,
): AllowedMediaMimeType | null {
  if (bytes.byteLength < 3) return null;

  // JPEG: FF D8 FF
  if (bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) {
    return "image/jpeg";
  }

  // PNG: 89 50 4E 47 0D 0A 1A 0A
  if (
    bytes.byteLength >= 8 &&
    bytes[0] === 0x89 &&
    bytes[1] === 0x50 &&
    bytes[2] === 0x4e &&
    bytes[3] === 0x47 &&
    bytes[4] === 0x0d &&
    bytes[5] === 0x0a &&
    bytes[6] === 0x1a &&
    bytes[7] === 0x0a
  ) {
    return "image/png";
  }

  // WebP: "RIFF" (0..3) + size (4..7) + "WEBP" (8..11)
  if (
    bytes.byteLength >= 12 &&
    bytes[0] === 0x52 &&
    bytes[1] === 0x49 &&
    bytes[2] === 0x46 &&
    bytes[3] === 0x46 &&
    bytes[8] === 0x57 &&
    bytes[9] === 0x45 &&
    bytes[10] === 0x42 &&
    bytes[11] === 0x50
  ) {
    return "image/webp";
  }

  return null;
}

export function isValidDeclaredMedia(
  declaredMime: unknown,
  declaredSizeBytes: unknown,
):
  | { ok: true; mime: AllowedMediaMimeType; sizeBytes: number }
  | { ok: false; message: string } {
  if (!isAllowedMediaMime(declaredMime)) {
    return {
      ok: false,
      message: "Only JPEG, PNG, and WebP images are permitted.",
    };
  }
  if (
    typeof declaredSizeBytes !== "number" ||
    !Number.isInteger(declaredSizeBytes) ||
    declaredSizeBytes <= 0 ||
    declaredSizeBytes > MAX_FOOD_PHOTO_BYTES
  ) {
    return {
      ok: false,
      message: "Image size must be between 1 byte and 8 MB.",
    };
  }
  return { ok: true, mime: declaredMime, sizeBytes: declaredSizeBytes };
}

export function validateUploadedImageBytes(
  bytes: Uint8Array,
  declaredMime: AllowedMediaMimeType,
):
  | { ok: true; verifiedMime: AllowedMediaMimeType; sizeBytes: number }
  | { ok: false; reason: string } {
  if (bytes.byteLength <= 0) {
    return { ok: false, reason: "Uploaded file is empty." };
  }
  if (bytes.byteLength > MAX_FOOD_PHOTO_BYTES) {
    return { ok: false, reason: "Uploaded file exceeds 8 MB limit." };
  }
  const detected = detectImageMimeFromMagicBytes(bytes);
  if (!detected) {
    return {
      ok: false,
      reason: "File signature does not match JPEG, PNG, or WebP.",
    };
  }
  if (detected !== declaredMime) {
    return {
      ok: false,
      reason: `Declared MIME (${declaredMime}) does not match actual signature (${detected}).`,
    };
  }
  return { ok: true, verifiedMime: detected, sizeBytes: bytes.byteLength };
}

export async function sha256Hex(bytes: Uint8Array): Promise<string> {
  const copy = new Uint8Array(bytes.byteLength);
  copy.set(bytes);
  const digest = await crypto.subtle.digest("SHA-256", copy);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

/**
 * OD-09 authorization guard for viewing private Food Gallery signed URLs.
 * Explicitly returns false for branch_admin, org_admin, and org_owner (even if aal2).
 */
export function evaluateFoodGalleryViewAccess(
  caller: CallerIdentity,
  entry: { organization_id: string; branch_id: string; customer_id: string },
  isActivelyAssignedCoach: boolean,
): "owner" | "assigned_coach" | "denied" {
  if (caller.organizationId !== entry.organization_id) {
    return "denied";
  }
  if (caller.userId === entry.customer_id) {
    return "owner";
  }
  const hasCoachRole = caller.roles.some(
    (r) =>
      r.role === "coach" &&
      r.organization_id === entry.organization_id &&
      r.branch_id === entry.branch_id &&
      r.is_active,
  );
  if (hasCoachRole && isActivelyAssignedCoach) {
    return "assigned_coach";
  }
  return "denied";
}

export interface ValidatedSyncItem {
  local_id: string;
  entity_type: SyncEntityType;
  operation: "upsert" | "soft_delete";
  client_created_at: string;
  client_updated_at: string;
  payload: Record<string, unknown>;
}

export function validateSyncBatchPayload(
  body: unknown,
): { ok: true; items: ValidatedSyncItem[] } | { ok: false; message: string } {
  if (!body || typeof body !== "object") {
    return { ok: false, message: "Request body must be a JSON object." };
  }
  const items = (body as { items?: unknown }).items;
  if (!Array.isArray(items) || items.length === 0) {
    return { ok: false, message: "items must be a non-empty array." };
  }
  if (items.length > MAX_SYNC_BATCH_SIZE) {
    return {
      ok: false,
      message: `Maximum ${MAX_SYNC_BATCH_SIZE} items per sync batch.`,
    };
  }

  const normalized: ValidatedSyncItem[] = [];
  for (let i = 0; i < items.length; i++) {
    const raw = items[i];
    if (!raw || typeof raw !== "object") {
      return { ok: false, message: `Item ${i} must be an object.` };
    }
    const obj = raw as Record<string, unknown>;
    if (!isUuid(obj.local_id)) {
      return { ok: false, message: `Item ${i} local_id must be a valid UUID.` };
    }
    if (
      typeof obj.entity_type !== "string" ||
      !SYNC_ENTITY_SET.has(obj.entity_type)
    ) {
      return { ok: false, message: `Item ${i} has unsupported entity_type.` };
    }
    const operation = obj.operation === undefined ? "upsert" : obj.operation;
    if (operation !== "upsert" && operation !== "soft_delete") {
      return { ok: false, message: `Item ${i} has unsupported operation.` };
    }
    if (!obj.payload || typeof obj.payload !== "object" || Array.isArray(obj.payload)) {
      return { ok: false, message: `Item ${i} payload must be an object.` };
    }
    const nowIso = new Date().toISOString();
    const clientCreated =
      typeof obj.client_created_at === "string" &&
        !Number.isNaN(Date.parse(obj.client_created_at))
        ? obj.client_created_at
        : nowIso;
    const clientUpdated =
      typeof obj.client_updated_at === "string" &&
        !Number.isNaN(Date.parse(obj.client_updated_at))
        ? obj.client_updated_at
        : clientCreated;

    normalized.push({
      local_id: obj.local_id,
      entity_type: obj.entity_type as SyncEntityType,
      operation,
      client_created_at: clientCreated,
      client_updated_at: clientUpdated,
      payload: obj.payload as Record<string, unknown>,
    });
  }

  return { ok: true, items: normalized };
}
