import { describe, expect, it } from "vitest";
import { render, screen } from "@testing-library/react";
import { StatusCard } from "@/components/ui/status-card";
import {
  canAccessBranch,
  hasActiveWebAdminRole,
  type RoleAssignment,
} from "@/lib/auth/roles";

describe("StatusCard", () => {
  it("renders eyebrow, title, and description", () => {
    render(
      <StatusCard
        eyebrow="Security"
        title="MFA Required"
        description="Complete AAL2 verification."
        tone="orange"
      />,
    );

    expect(screen.getByText("Security")).toBeInTheDocument();
    expect(
      screen.getByRole("heading", { name: "MFA Required" }),
    ).toBeInTheDocument();
    expect(
      screen.getByText("Complete AAL2 verification."),
    ).toBeInTheDocument();
  });
});

describe("Role and branch authorization helpers", () => {
  const orgId = "org-1";

  it("denies mobile-only roles from web admin access", () => {
    const assignments: RoleAssignment[] = [
      { role: "customer", organizationId: orgId, branchId: "b1", isActive: true },
      { role: "coach", organizationId: orgId, branchId: "b1", isActive: true },
    ];
    expect(hasActiveWebAdminRole(assignments)).toBe(false);
  });

  it("allows active branch_admin only for their assigned branch", () => {
    const assignments: RoleAssignment[] = [
      { role: "branch_admin", organizationId: orgId, branchId: "b1", isActive: true },
    ];
    expect(hasActiveWebAdminRole(assignments)).toBe(true);
    expect(canAccessBranch(assignments, "b1")).toBe(true);
    expect(canAccessBranch(assignments, "b2")).toBe(false);
  });

  it("allows active org_admin across all branches", () => {
    const assignments: RoleAssignment[] = [
      { role: "org_admin", organizationId: orgId, branchId: null, isActive: true },
    ];
    expect(canAccessBranch(assignments, "b1")).toBe(true);
    expect(canAccessBranch(assignments, "b2")).toBe(true);
  });

  it("denies revoked assignments", () => {
    const assignments: RoleAssignment[] = [
      { role: "org_owner", organizationId: orgId, branchId: null, isActive: false },
    ];
    expect(hasActiveWebAdminRole(assignments)).toBe(false);
    expect(canAccessBranch(assignments, "b1")).toBe(false);
  });
});
