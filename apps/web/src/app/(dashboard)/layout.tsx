import type { ReactNode } from "react";
import { DashboardShell } from "@/components/layout/dashboard-shell";
import { requireAdminSession } from "@/lib/auth/server-guard";

export default async function DashboardLayout({
  children,
}: {
  children: ReactNode;
}) {
  // Server-side authentication, AAL2 MFA, and role guard.
  // Redirects unauthenticated or unauthorized users before rendering UI.
  await requireAdminSession();

  return <DashboardShell>{children}</DashboardShell>;
}
