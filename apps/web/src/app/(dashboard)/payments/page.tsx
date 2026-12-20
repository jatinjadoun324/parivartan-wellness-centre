import { requireAdminSession } from "@/lib/auth/server-guard";
import { formatInrFromMinor } from "@/lib/format/inr";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export default async function PaymentsPage() {
  await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  const { data: payments, error } = await supabase
    .from("payments")
    .select(
      "id, receipt_number, invoice_number, document_type, method, subtotal_minor, tax_minor, amount_minor, status, verified_at",
    )
    .order("created_at", { ascending: false })
    .limit(100);

  return (
    <div className="mx-auto max-w-6xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Payments & Receipts
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          Immutable ledger of server-verified INR payments. Strictly{" "}
          <span className="font-medium text-parivartan-charcoal">
            NO Refund Policy (`OD-03`)
          </span>
          .
        </p>
      </div>

      <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
        {error ? (
          <p className="p-6 text-sm text-red-700">Failed to load payments.</p>
        ) : !payments || payments.length === 0 ? (
          <p className="p-6 text-sm text-parivartan-muted">
            No verified payments recorded yet.
          </p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-parivartan-border bg-parivartan-surface text-xs uppercase tracking-wider text-parivartan-muted">
                <tr>
                  <th className="px-5 py-3">Receipt / Invoice</th>
                  <th className="px-5 py-3">Method</th>
                  <th className="px-5 py-3">Subtotal</th>
                  <th className="px-5 py-3">Tax</th>
                  <th className="px-5 py-3">Total</th>
                  <th className="px-5 py-3">Verified</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-parivartan-border">
                {payments.map((payment) => (
                  <tr key={payment.id}>
                    <td className="px-5 py-3.5">
                      <p className="font-mono text-xs font-medium text-parivartan-charcoal">
                        {payment.receipt_number}
                      </p>
                      {payment.invoice_number ? (
                        <p className="font-mono text-[11px] text-parivartan-muted">
                          {payment.invoice_number}
                        </p>
                      ) : null}
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {payment.method.replace("_", " ")}
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {formatInrFromMinor(payment.subtotal_minor)}
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {formatInrFromMinor(payment.tax_minor)}
                    </td>
                    <td className="px-5 py-3.5 font-medium text-parivartan-charcoal">
                      {formatInrFromMinor(payment.amount_minor)}
                    </td>
                    <td className="px-5 py-3.5 text-xs text-parivartan-muted">
                      {new Date(payment.verified_at).toLocaleString()}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </div>
  );
}
