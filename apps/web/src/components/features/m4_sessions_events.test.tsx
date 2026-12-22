import { render, screen } from "@testing-library/react";
import { describe, expect, it, vi } from "vitest";
import {
  CreateEventForm,
  CreateSessionForm,
} from "@/components/features/m4-admin-forms";

vi.mock("next/navigation", () => ({
  useRouter: () => ({ refresh: vi.fn() }),
}));

describe("M4 Web Admin Forms", () => {
  it("renders CreateSessionForm with OD-12 policy disclosures", () => {
    render(
      <CreateSessionForm
        organizationId="org-1"
        userId="admin-1"
        branches={[{ id: "b-1", name: "Branch A", code: "BR-A" }]}
        defaultBranchId="b-1"
      />,
    );

    expect(screen.getByText(/max 3 upcoming confirmed bookings/i)).toBeInTheDocument();
    expect(screen.getByText(/6-hour cancellation cutoff/i)).toBeInTheDocument();
    expect(screen.getByText(/2-hour offer expiry/i)).toBeInTheDocument();
  });

  it("renders CreateEventForm with 48h cutoff and OD-03 Option A non-refundable notice", () => {
    render(
      <CreateEventForm
        organizationId="org-1"
        userId="admin-1"
        allowOrgWide={true}
        branches={[{ id: "b-1", name: "Branch A", code: "BR-A" }]}
        defaultBranchId={null}
      />,
    );

    expect(screen.getByText(/48h cancellation cutoff/i)).toBeInTheDocument();
    expect(screen.getByText(/Non-refundable \(OD-03 Option A\)/i)).toBeInTheDocument();
    expect(screen.getByText(/Organization-wide/i)).toBeInTheDocument();
  });

  it("hides Organization-wide option from branch admins", () => {
    render(
      <CreateEventForm
        organizationId="org-1"
        userId="ba-1"
        allowOrgWide={false}
        branches={[{ id: "b-1", name: "Branch A", code: "BR-A" }]}
        defaultBranchId="b-1"
      />,
    );

    expect(screen.queryByText(/Organization-wide/i)).not.toBeInTheDocument();
  });
});
