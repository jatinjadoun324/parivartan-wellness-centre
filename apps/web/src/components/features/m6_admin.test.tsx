import { render, screen } from "@testing-library/react";
import { describe, expect, it, vi } from "vitest";
import {
  CreateExportForm,
  RetentionPolicyEditor,
  ReviewDeletionButtons,
} from "@/components/features/m6-admin-forms";

vi.mock("next/navigation", () => ({
  useRouter: () => ({ refresh: vi.fn() }),
}));

describe("M6 Web Admin Forms", () => {
  it("hides PDF option and Organization-wide scope from branch admins", () => {
    render(
      <CreateExportForm
        isOrgLevel={false}
        branches={[{ id: "b-1", name: "Branch A", code: "BR-A" }]}
        defaultBranchId="b-1"
      />,
    );

    expect(screen.queryByText(/PDF Report/i)).not.toBeInTheDocument();
    expect(screen.queryByText(/Organization-wide/i)).not.toBeInTheDocument();
    expect(
      screen.getByText(/Food Gallery photos and private wellness notes are excluded/i),
    ).toBeInTheDocument();
  });

  it("exposes PDF option and Organization-wide scope to org admins", () => {
    render(
      <CreateExportForm
        isOrgLevel={true}
        branches={[{ id: "b-1", name: "Branch A", code: "BR-A" }]}
        defaultBranchId={null}
      />,
    );

    expect(screen.getByText(/PDF Report/i)).toBeInTheDocument();
    expect(screen.getByText(/Organization-wide/i)).toBeInTheDocument();
  });

  it("shows Execute Purge button only to org_owner when verified_pending_purge", () => {
    const { rerender } = render(
      <ReviewDeletionButtons
        requestId="req-1"
        status="verified_pending_purge"
        isOrgOwner={false}
      />,
    );
    expect(screen.queryByRole("button", { name: /Execute Purge/i })).not.toBeInTheDocument();

    rerender(
      <ReviewDeletionButtons
        requestId="req-1"
        status="verified_pending_purge"
        isOrgOwner={true}
      />,
    );
    expect(screen.getByRole("button", { name: /Execute Purge/i })).toBeInTheDocument();
  });

  it("renders read-only retention value for non-owner admins", () => {
    render(<RetentionPolicyEditor policyId="p-1" currentDays={90} isOrgOwner={false} />);
    expect(screen.getByText("90 days")).toBeInTheDocument();
    expect(screen.queryByRole("button", { name: /Save/i })).not.toBeInTheDocument();
  });
});
