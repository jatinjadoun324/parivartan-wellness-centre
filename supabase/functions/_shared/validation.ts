// Lightweight strict input validators (zero external deps).

import type { AppRole } from "./rbac.ts";

const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const VALID_ROLES = new Set<AppRole>([
  "customer",
  "coach",
  "branch_admin",
  "org_admin",
  "org_owner",
]);

export function isUuid(value: unknown): value is string {
  return typeof value === "string" && UUID_REGEX.test(value);
}

export function isValidEmail(value: unknown): value is string {
  if (typeof value !== "string") return false;
  const trimmed = value.trim().toLowerCase();
  return (
    trimmed.length >= 5 &&
    trimmed.length <= 254 &&
    /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(trimmed)
  );
}

export function isAppRole(value: unknown): value is AppRole {
  return typeof value === "string" && VALID_ROLES.has(value as AppRole);
}

export function normalizeNonEmptyString(
  value: unknown,
  maxLength = 200,
): string | null {
  if (typeof value !== "string") return null;
  const trimmed = value.trim();
  if (trimmed.length === 0 || trimmed.length > maxLength) return null;
  return trimmed;
}

export function normalizeOptionalString(
  value: unknown,
  maxLength = 500,
): string | null {
  if (value === undefined || value === null) return null;
  if (typeof value !== "string") return null;
  const trimmed = value.trim();
  if (trimmed.length === 0) return null;
  return trimmed.slice(0, maxLength);
}
