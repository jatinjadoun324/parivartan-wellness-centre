// Pure RBAC hierarchy rules for M1 privileged Edge Functions (zero I/O).
// Mirrors docs/PERMISSIONS.md, OD-04, OD-06, and OD-07.

export type AppRole =
  | "customer"
  | "coach"
  | "branch_admin"
  | "org_admin"
  | "org_owner";

export interface ActiveRoleRecord {
  role: AppRole;
  organization_id: string;
  branch_id: string | null;
  is_active: boolean;
}

export interface CallerIdentity {
  userId: string;
  organizationId: string;
  aal: string | null;
  roles: ActiveRoleRecord[];
}

export interface AuthzDecision {
  allowed: boolean;
  exercisedRole: AppRole | null;
  reason?: string;
}

export function isPrivilegedWebRole(role: AppRole): boolean {
  return role === "org_owner" || role === "org_admin" || role === "branch_admin";
}

export function isBranchScopedRole(role: AppRole): boolean {
  return role === "branch_admin" || role === "coach" || role === "customer";
}

export function validateRoleBranchScope(
  role: AppRole,
  branchId: string | null,
): string | null {
  if (isBranchScopedRole(role) && !branchId) {
    return `Role '${role}' requires a branch_id.`;
  }
  if (!isBranchScopedRole(role) && branchId !== null) {
    return `Role '${role}' must not be scoped to a single branch_id.`;
  }
  return null;
}

function getOrgOwnerRole(caller: CallerIdentity): ActiveRoleRecord | undefined {
  return caller.roles.find(
    (r) =>
      r.is_active &&
      r.organization_id === caller.organizationId &&
      r.role === "org_owner" &&
      r.branch_id === null,
  );
}

function getOrgAdminRole(caller: CallerIdentity): ActiveRoleRecord | undefined {
  return caller.roles.find(
    (r) =>
      r.is_active &&
      r.organization_id === caller.organizationId &&
      r.role === "org_admin" &&
      r.branch_id === null,
  );
}

function getBranchAdminRole(
  caller: CallerIdentity,
  branchId: string | null,
): ActiveRoleRecord | undefined {
  if (!branchId) return undefined;
  return caller.roles.find(
    (r) =>
      r.is_active &&
      r.organization_id === caller.organizationId &&
      r.role === "branch_admin" &&
      r.branch_id === branchId,
  );
}

/**
 * Checks whether caller may invite or grant/revoke `targetRole` for `targetBranchId`.
 * Requires MFA (aal2) for all privileged admin operations.
 */
export function evaluateAdminTargetPermission(
  caller: CallerIdentity,
  targetRole: AppRole,
  targetBranchId: string | null,
): AuthzDecision {
  if (caller.aal !== "aal2") {
    return {
      allowed: false,
      exercisedRole: null,
      reason: "MFA verification (aal2) is required.",
    };
  }

  const scopeError = validateRoleBranchScope(targetRole, targetBranchId);
  if (scopeError) {
    return { allowed: false, exercisedRole: null, reason: scopeError };
  }

  if (getOrgOwnerRole(caller)) {
    return { allowed: true, exercisedRole: "org_owner" };
  }

  if (getOrgAdminRole(caller)) {
    if (targetRole === "org_owner" || targetRole === "org_admin") {
      return {
        allowed: false,
        exercisedRole: null,
        reason: "Only org_owner may manage org_owner or org_admin roles.",
      };
    }
    return { allowed: true, exercisedRole: "org_admin" };
  }

  if (getBranchAdminRole(caller, targetBranchId)) {
    if (targetRole !== "customer" && targetRole !== "coach") {
      return {
        allowed: false,
        exercisedRole: null,
        reason: "branch_admin may only manage customer and coach accounts.",
      };
    }
    return { allowed: true, exercisedRole: "branch_admin" };
  }

  return {
    allowed: false,
    exercisedRole: null,
    reason: "Caller lacks authority for the requested role or branch.",
  };
}

/**
 * Checks whether caller may assign/reassign coaches within `branchId` (OD-04, OD-06).
 */
export function evaluateCoachAssignmentPermission(
  caller: CallerIdentity,
  branchId: string,
): AuthzDecision {
  if (caller.aal !== "aal2") {
    return {
      allowed: false,
      exercisedRole: null,
      reason: "MFA verification (aal2) is required.",
    };
  }
  if (getOrgOwnerRole(caller)) {
    return { allowed: true, exercisedRole: "org_owner" };
  }
  if (getOrgAdminRole(caller)) {
    return { allowed: true, exercisedRole: "org_admin" };
  }
  if (getBranchAdminRole(caller, branchId)) {
    return { allowed: true, exercisedRole: "branch_admin" };
  }
  return {
    allowed: false,
    exercisedRole: null,
    reason: "Caller lacks permission to manage coach assignments in this branch.",
  };
}
