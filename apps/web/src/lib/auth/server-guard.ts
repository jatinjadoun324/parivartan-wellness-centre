import { redirect } from "next/navigation";
import { createSupabaseServerClient } from "@/lib/supabase/server";
import {
  hasActiveWebAdminRole,
  type RoleAssignment,
} from "@/lib/auth/roles";

export interface AuthorizedAdminSession {
  userId: string;
  email: string | null;
  aal: string | null;
  roles: RoleAssignment[];
}

/**
 * Server-side authorization guard for privileged Web Admin routes.
 * Enforces:
 * 1. Authenticated Supabase session (getUser() validates token server-side)
 * 2. Mandatory MFA (AAL2) for Org Owner, Org Admin, and Branch Admin
 * 3. Active role assignment check (loaded from relational table in M1+)
 *
 * NOTE: PostgreSQL RLS remains the authoritative enforcement layer.
 */
export async function requireAdminSession(): Promise<AuthorizedAdminSession> {
  const supabase = await createSupabaseServerClient();
  const {
    data: { user },
    error,
  } = await supabase.auth.getUser();

  if (error || !user) {
    redirect("/login");
  }

  const { data: aalData } = await supabase.auth.mfa.getAuthenticatorAssuranceLevel();
  const currentLevel = aalData?.currentLevel ?? null;

  if (currentLevel !== "aal2") {
    redirect("/mfa");
  }

  // M1 TODO: Query `user_role_assignments` via RLS once M1 migrations are applied.
  // Until then, default-deny any unverified role access.
  const roles: RoleAssignment[] = [];
  if (!hasActiveWebAdminRole(roles)) {
    redirect("/unauthorized");
  }

  return {
    userId: user.id,
    email: user.email ?? null,
    aal: currentLevel,
    roles,
  };
}
