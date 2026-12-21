import { describe, expect, it, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import { TaxSettingsForm } from "@/components/features/tax-settings-form";
import { formatBpsAsPercent, formatInrFromMinor } from "@/lib/format/inr";

vi.mock("next/navigation", () => ({
  useRouter: () => ({ refresh: vi.fn() }),
}));

describe("INR formatting helpers", () => {
  it("formats paise minor units as INR currency", () => {
    expect(formatInrFromMinor(199900)).toContain("1,999.00");
    expect(formatInrFromMinor(0)).toContain("0.00");
  });

  it("formats GST basis points as percentage", () => {
    expect(formatBpsAsPercent(0)).toBe("0.00%");
    expect(formatBpsAsPercent(1800)).toBe("18.00%");
  });
});

describe("TaxSettingsForm (OD-01)", () => {
  it("locks GST settings read-only for non-owner admins", () => {
    render(
      <TaxSettingsForm
        organizationId="org-1"
        userId="u-1"
        canEdit={false}
        initial={{
          gstEnabled: false,
          gstin: "",
          legalName: "",
          sacCode: "",
          gstRateBps: 0,
          taxInclusive: false,
          receiptPrefix: "RCPT",
          invoicePrefix: "INV",
          caVerifiedAt: null,
        }}
      />,
    );

    expect(screen.getByText(/Read-only view/i)).toBeInTheDocument();
    expect(
      screen.queryByRole("button", { name: /Save Tax Settings/i }),
    ).not.toBeInTheDocument();
    expect(screen.queryByText(/refund/i)).not.toBeInTheDocument();
  });
});
