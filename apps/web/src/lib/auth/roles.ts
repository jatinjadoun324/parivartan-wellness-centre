// Canonical PARIVARTAN role constants matching docs/DATABASE_SCHEMA.md
// and docs/PERMISSIONS.md.

export const APP_ROLES = [
  "customer",
  "coach",
  "branch_admin",
  "org_admin",
  "org_owner",
] as const;

export type AppRole = (typeof APP_ROLES)[number];

export const WEB_ADMIN_ROLES: readonly AppRole[] = [
  "branch_admin",
  "org_admin",
  "org_owner",
] as const;

export type WebAdminRole = "branch_admin" | "org_admin" | "org_owner";

export interface RoleAssignment {
  role: AppRole;
  organizationId: string;
  branchId: string | null;
  isActive: boolean;
}

export function isWebAdminRole(role: AppRole): role is WebAdminRole {
  return (WEB_ADMIN_ROLES as readonly string[]).includes(role);
}

export function hasActiveWebAdminRole(assignments: readonly RoleAssignment[]): boolean {
  return assignments.some((a) => a.isActive && isWebAdminRole(a.role));
}

export function canAccessBranch(
  assignments: readonly RoleAssignment[],
  branchId: string,
): boolean {
  return assignments.some(
    (a) =>
      a.isActive &&
      (a.role === "org_owner" ||
        a.role === "org_admin" ||
        (a.role === "branch_admin" && a.branchId === branchId)),
  );
}
