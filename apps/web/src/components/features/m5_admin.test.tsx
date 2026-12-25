import { render, screen } from "@testing-library/react";
import { describe, expect, it, vi } from "vitest";
import {
  BranchTransferActions,
  DecideAdjustmentButtons,
  NotificationPreferencesForm,
  PointAdjustmentForm,
  RequestTransferForm,
} from "@/components/features/m5-admin-forms";

vi.mock("next/navigation", () => ({
  useRouter: () => ({ refresh: vi.fn() }),
}));

describe("M5 Web Admin Forms", () => {
  it("renders RequestTransferForm with OD-05 Option 1 disclosures", () => {
    render(
      <RequestTransferForm
        customers={[{ id: "c-1", label: "Customer One" }]}
        branches={[
          { id: "b-1", label: "Branch A (BR-A)" },
          { id: "b-2", label: "Branch B (BR-B)" },
        ]}
      />,
    );

    expect(screen.getByText(/OD-05 Option 1/i)).toBeInTheDocument();
    expect(screen.getByText(/never grant cross-branch booking/i)).toBeInTheDocument();
    expect(screen.getByRole("button", { name: /Initiate Transfer/i })).toBeInTheDocument();
  });

  it("shows Owner Override only to org owners and Execute Now for approved transfers", () => {
    const { rerender } = render(
      <BranchTransferActions
        transferId="t-1"
        status="requested"
        fromBranchId="b-1"
        toBranchId="b-2"
        isOrgLevel={false}
        isOrgOwner={false}
        assignedBranchIds={["b-1"]}
      />,
    );

    expect(screen.getByRole("button", { name: /Source Review/i })).toBeInTheDocument();
    expect(screen.queryByRole("button", { name: /Owner Override/i })).not.toBeInTheDocument();

    rerender(
      <BranchTransferActions
        transferId="t-1"
        status="approved"
        fromBranchId="b-1"
        toBranchId="b-2"
        isOrgLevel={true}
        isOrgOwner={true}
        assignedBranchIds={[]}
      />,
    );
    expect(screen.getByRole("button", { name: /Execute Now/i })).toBeInTheDocument();
  });

  it("enforces OD-10 copy and owner threshold on manual point adjustments", () => {
    render(
      <PointAdjustmentForm
        customers={[{ id: "c-1", label: "Customer One" }]}
        orgAdminMaxAdjustment={500}
      />,
    );
    expect(screen.getByText(/append-only ledger/i)).toBeInTheDocument();
    expect(screen.getByText(/food photos, weight loss/i)).toBeInTheDocument();

    render(
      <DecideAdjustmentButtons
        requestId="adj-1"
        pointsDelta={750}
        orgAdminMaxAdjustment={500}
        isOrgOwner={false}
      />,
    );
    expect(screen.getByText(/Owner approval required/i)).toBeInTheDocument();
  });

  it("renders NotificationPreferencesForm with default quiet-hour policy", () => {
    render(
      <NotificationPreferencesForm
        userId="u-1"
        initial={{
          promotional_enabled: false,
          session_event_reminders_enabled: true,
          wellness_reminders_enabled: true,
          challenge_reward_enabled: true,
          quiet_hours_enabled: true,
          quiet_hours_start: "21:00",
          quiet_hours_end: "08:00",
        }}
      />,
    );

    expect(screen.getByText(/21:00–08:00/i)).toBeInTheDocument();
    expect(screen.getByText(/bypass quiet hours/i)).toBeInTheDocument();
  });
});
