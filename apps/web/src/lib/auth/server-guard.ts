import { redirect } from "next/navigation";
import { createSupabaseServerClient } from "@/lib/supabase/server";
import {
  hasActiveWebAdminRole,
  type AppRole,
  type RoleAssignment,
  type WebAdminRole,
} from "@/lib/auth/roles";

export interface AuthorizedAdminSession {
  userId: string;
  email: string | null;
  fullName: string;
  organizationId: string;
  aal: "aal2";
  roles: RoleAssignment[];
  primaryRole: WebAdminRole;
  isOrgOwner: boolean;
  isOrgLevel: boolean;
  assignedBranchIds: string[];
  branchLabel: string;
}

function resolvePrimaryRole(roles: readonly RoleAssignment[]): WebAdminRole {
  if (roles.some((r) => r.isActive && r.role === "org_owner")) return "org_owner";
  if (roles.some((r) => r.isActive && r.role === "org_admin")) return "org_admin";
  return "branch_admin";
}

/**
 * Server-side authorization guard for privileged Web Admin routes.
 * Enforces:
 * 1. Authenticated Supabase session (validated server-side via getUser())
 * 2. Mandatory TOTP MFA (AAL2) for org_owner, org_admin, and branch_admin
 * 3. Active profile + relational `user_role_assignments` check (RLS-enforced)
 *
 * PostgreSQL RLS remains the authoritative enforcement layer on every query.
 */
export async function requireAdminSession(): Promise<AuthorizedAdminSession> {
  const supabase = await createSupabaseServerClient();
  const {
    data: { user },
    error: authError,
  } = await supabase.auth.getUser();

  if (authError || !user) {
    redirect("/login");
  }

  const { data: aalData } =
    await supabase.auth.mfa.getAuthenticatorAssuranceLevel();
  if (aalData?.currentLevel !== "aal2") {
    redirect("/mfa");
  }

  const { data: profile } = await supabase
    .from("profiles")
    .select("id, organization_id, full_name, status")
    .eq("id", user.id)
    .maybeSingle();

  if (!profile || profile.status !== "active") {
    redirect("/unauthorized");
  }

  const { data: roleRows } = await supabase
    .from("user_role_assignments")
    .select("role, organization_id, branch_id, is_active")
    .eq("user_id", user.id)
    .eq("organization_id", profile.organization_id)
    .eq("is_active", true);

  const roles: RoleAssignment[] = (roleRows ?? []).map((row) => ({
    role: row.role as AppRole,
    organizationId: row.organization_id,
    branchId: row.branch_id,
    isActive: row.is_active,
  }));

  if (!hasActiveWebAdminRole(roles)) {
    redirect("/unauthorized");
  }

  const primaryRole = resolvePrimaryRole(roles);
  const isOrgOwner = primaryRole === "org_owner";
  const isOrgLevel = primaryRole === "org_owner" || primaryRole === "org_admin";
  const assignedBranchIds = roles
    .filter((r) => r.isActive && r.role === "branch_admin" && r.branchId)
    .map((r) => r.branchId as string);

  let branchLabel = "All Branches";
  if (!isOrgLevel) {
    const { data: branchRows } = await supabase
      .from("branches")
      .select("name, code")
      .in("id", assignedBranchIds);
    branchLabel =
      branchRows && branchRows.length > 0
        ? branchRows.map((b) => `${b.name} (${b.code})`).join(", ")
        : "Assigned Branch";
  }

  return {
    userId: user.id,
    email: user.email ?? null,
    fullName: profile.full_name,
    organizationId: profile.organization_id,
    aal: "aal2",
    roles,
    primaryRole,
    isOrgOwner,
    isOrgLevel,
    assignedBranchIds,
    branchLabel,
  };
}
