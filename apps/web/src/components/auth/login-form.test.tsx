import { describe, expect, it, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import { LoginForm } from "@/components/auth/login-form";
import { InviteUserForm } from "@/components/features/invite-user-form";

vi.mock("next/navigation", () => ({
  useRouter: () => ({
    replace: vi.fn(),
    refresh: vi.fn(),
  }),
}));

describe("LoginForm (invite-only OD-07)", () => {
  it("renders email and password fields without any public signup link", () => {
    render(<LoginForm />);
    expect(screen.getByLabelText("Email address")).toBeInTheDocument();
    expect(screen.getByLabelText("Password")).toBeInTheDocument();
    expect(screen.getByText("Invite-only access")).toBeInTheDocument();
    expect(screen.queryByText(/sign up|create account|register/i)).not.toBeInTheDocument();
  });
});

describe("InviteUserForm", () => {
  it("shows only allowed role options passed for caller hierarchy", () => {
    render(
      <InviteUserForm
        allowedRoles={["customer", "coach"]}
        branches={[{ id: "b1", name: "Branch A", code: "BRANCH-A" }]}
        defaultBranchId="b1"
      />,
    );

    const roleSelect = screen.getByLabelText("Role");
    expect(roleSelect).toHaveTextContent("customer");
    expect(roleSelect).toHaveTextContent("coach");
    expect(roleSelect).not.toHaveTextContent("org owner");
    expect(roleSelect).not.toHaveTextContent("branch admin");
  });
});
