"use client";

import { useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";

export interface TaxSettingsFormProps {
  organizationId: string;
  userId: string;
  canEdit: boolean;
  initial: {
    gstEnabled: boolean;
    gstin: string;
    legalName: string;
    sacCode: string;
    gstRateBps: number;
    taxInclusive: boolean;
    receiptPrefix: string;
    invoicePrefix: string;
    caVerifiedAt: string | null;
  };
}

export function TaxSettingsForm({
  organizationId,
  userId,
  canEdit,
  initial,
}: TaxSettingsFormProps) {
  const router = useRouter();
  const [gstEnabled, setGstEnabled] = useState(initial.gstEnabled);
  const [gstin, setGstin] = useState(initial.gstin);
  const [legalName, setLegalName] = useState(initial.legalName);
  const [sacCode, setSacCode] = useState(initial.sacCode);
  const [gstRatePercent, setGstRatePercent] = useState(
    (initial.gstRateBps / 100).toString(),
  );
  const [taxInclusive, setTaxInclusive] = useState(initial.taxInclusive);
  const [receiptPrefix, setReceiptPrefix] = useState(initial.receiptPrefix);
  const [invoicePrefix, setInvoicePrefix] = useState(initial.invoicePrefix);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!canEdit) return;
    setError(null);
    setSuccess(null);

    const bps = Math.round(Number.parseFloat(gstRatePercent || "0") * 100);
    if (!Number.isFinite(bps) || bps < 0 || bps > 2800) {
      setError("GST rate must be between 0% and 28%.");
      return;
    }

    setBusy(true);
    try {
      const supabase = createSupabaseBrowserClient();
      const { error: upsertError } = await supabase
        .from("organization_tax_settings")
        .upsert({
          organization_id: organizationId,
          gst_enabled: gstEnabled,
          gstin: gstin.trim() || null,
          legal_name: legalName.trim() || null,
          sac_code: sacCode.trim() || null,
          gst_rate_bps: bps,
          tax_inclusive: taxInclusive,
          receipt_prefix: receiptPrefix.trim() || "RCPT",
          invoice_prefix: invoicePrefix.trim() || "INV",
          updated_by: userId,
        });

      if (upsertError) {
        setError(upsertError.message);
        return;
      }

      setSuccess("Tax & invoice settings saved.");
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={handleSubmit} className="space-y-4">
      {!canEdit ? (
        <p className="rounded-lg bg-parivartan-orange-light px-3.5 py-2.5 text-xs font-medium text-parivartan-orange">
          Read-only view. Only the Organization Owner (AAL2) can update GST and
          invoicing configuration (OD-01, OD-06).
        </p>
      ) : null}

      <label className="inline-flex items-center gap-2 text-sm font-medium text-parivartan-charcoal">
        <input
          type="checkbox"
          disabled={!canEdit}
          checked={gstEnabled}
          onChange={(e) => setGstEnabled(e.target.checked)}
        />
        <span>Enable GST charging & tax invoices (requires CA verification)</span>
      </label>

      <div className="grid gap-3 sm:grid-cols-2">
        <div>
          <label className="block text-xs font-medium text-parivartan-muted">
            Legal Business Name
          </label>
          <input
            disabled={!canEdit}
            value={legalName}
            onChange={(e) => setLegalName(e.target.value)}
            className="mt-1 w-full rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm disabled:bg-parivartan-surface"
          />
        </div>
        <div>
          <label className="block text-xs font-medium text-parivartan-muted">
            GSTIN
          </label>
          <input
            disabled={!canEdit}
            value={gstin}
            onChange={(e) => setGstin(e.target.value.toUpperCase())}
            className="mt-1 w-full rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm uppercase disabled:bg-parivartan-surface"
          />
        </div>
        <div>
          <label className="block text-xs font-medium text-parivartan-muted">
            SAC Code
          </label>
          <input
            disabled={!canEdit}
            value={sacCode}
            onChange={(e) => setSacCode(e.target.value)}
            className="mt-1 w-full rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm disabled:bg-parivartan-surface"
          />
        </div>
        <div>
          <label className="block text-xs font-medium text-parivartan-muted">
            Configured GST Rate (%)
          </label>
          <input
            disabled={!canEdit}
            type="number"
            min="0"
            max="28"
            step="0.01"
            value={gstRatePercent}
            onChange={(e) => setGstRatePercent(e.target.value)}
            className="mt-1 w-full rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm disabled:bg-parivartan-surface"
          />
        </div>
        <div>
          <label className="block text-xs font-medium text-parivartan-muted">
            Receipt Prefix
          </label>
          <input
            disabled={!canEdit}
            value={receiptPrefix}
            onChange={(e) => setReceiptPrefix(e.target.value)}
            className="mt-1 w-full rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm disabled:bg-parivartan-surface"
          />
        </div>
        <div>
          <label className="block text-xs font-medium text-parivartan-muted">
            Tax Invoice Prefix
          </label>
          <input
            disabled={!canEdit}
            value={invoicePrefix}
            onChange={(e) => setInvoicePrefix(e.target.value)}
            className="mt-1 w-full rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm disabled:bg-parivartan-surface"
          />
        </div>
      </div>

      <label className="inline-flex items-center gap-2 text-sm text-parivartan-muted">
        <input
          type="checkbox"
          disabled={!canEdit}
          checked={taxInclusive}
          onChange={(e) => setTaxInclusive(e.target.checked)}
        />
        <span>Plan prices are tax-inclusive</span>
      </label>

      <p className="text-xs text-parivartan-muted">
        CA verification status:{" "}
        <span className="font-medium text-parivartan-charcoal">
          {initial.caVerifiedAt
            ? `Verified on ${new Date(initial.caVerifiedAt).toLocaleDateString()}`
            : "Pending business owner & CA confirmation (GST will remain 0%)"}
        </span>
      </p>

      {error ? (
        <p role="alert" className="text-sm text-red-700">
          {error}
        </p>
      ) : null}
      {success ? (
        <p className="text-sm text-parivartan-forest">{success}</p>
      ) : null}

      {canEdit ? (
        <button
          type="submit"
          disabled={busy}
          className="rounded-lg bg-parivartan-forest px-5 py-2.5 text-sm font-medium text-white hover:bg-parivartan-charcoal disabled:opacity-60"
        >
          {busy ? "Saving…" : "Save Tax Settings"}
        </button>
      ) : null}
    </form>
  );
}
