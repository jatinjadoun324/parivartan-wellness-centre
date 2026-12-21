import { TaxSettingsForm } from "@/components/features/tax-settings-form";
import { requireAdminSession } from "@/lib/auth/server-guard";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export default async function TaxSettingsPage() {
  const session = await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  const { data: settings } = await supabase
    .from("organization_tax_settings")
    .select(
      "gst_enabled, gstin, legal_name, sac_code, gst_rate_bps, tax_inclusive, receipt_prefix, invoice_prefix, ca_verified_at",
    )
    .eq("organization_id", session.organizationId)
    .maybeSingle();

  return (
    <div className="mx-auto max-w-3xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Tax & GST Settings
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          Configurable Indian GST and invoice numbering (`OD-01`). No GST rate is
          ever hardcoded or charged until verified and enabled.
        </p>
      </div>

      <section className="rounded-2xl border border-parivartan-border bg-white p-6 shadow-sm">
        <TaxSettingsForm
          organizationId={session.organizationId}
          userId={session.userId}
          canEdit={session.isOrgOwner}
          initial={{
            gstEnabled: settings?.gst_enabled ?? false,
            gstin: settings?.gstin ?? "",
            legalName: settings?.legal_name ?? "",
            sacCode: settings?.sac_code ?? "",
            gstRateBps: settings?.gst_rate_bps ?? 0,
            taxInclusive: settings?.tax_inclusive ?? false,
            receiptPrefix: settings?.receipt_prefix ?? "RCPT",
            invoicePrefix: settings?.invoice_prefix ?? "INV",
            caVerifiedAt: settings?.ca_verified_at ?? null,
          }}
        />
      </section>
    </div>
  );
}
