import type { ReactNode } from "react";
import { DashboardShell } from "@/components/layout/dashboard-shell";
import { requireAdminSession } from "@/lib/auth/server-guard";

const ROLE_LABELS = {
  org_owner: "Org Owner",
  org_admin: "Org Admin",
  branch_admin: "Branch Admin",
} as const;

export default async function DashboardLayout({
  children,
}: {
  children: ReactNode;
}) {
  const session = await requireAdminSession();

  return (
    <DashboardShell
      branchLabel={session.branchLabel}
      roleLabel={ROLE_LABELS[session.primaryRole]}
      userName={session.fullName}
    >
      {children}
    </DashboardShell>
  );
}
