import { ReviewDeletionButtons } from "@/components/features/m6-admin-forms";
import { requireAdminSession } from "@/lib/auth/server-guard";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export default async function PrivacyRequestsPage() {
  const session = await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  if (!session.isOrgLevel) {
    return (
      <div className="mx-auto max-w-4xl space-y-4">
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">Privacy Requests</h1>
        <p className="rounded-xl border border-parivartan-border bg-white p-5 text-sm text-parivartan-muted">
          Account deletion review and legal-hold operations are restricted to Organization Admins and Organization Owners (`aal2`).
        </p>
      </div>
    );
  }

  const { data: requests } = await supabase
    .from("account_deletion_requests")
    .select(
      "id, user_id, status, reason_category, requested_at, review_due_at, fulfillment_due_at, review_notes",
    )
    .order("requested_at", { ascending: false });

  const rows = requests ?? [];

  return (
    <div className="mx-auto max-w-6xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          DPDP Account Deletion Queue
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          OD-14: Accounts are deactivated immediately on request. Review &amp; legal-hold check due within 7 days; PII deletion/anonymization due within 30 days. Statutory financial records remain detached under tombstone IDs.
        </p>
      </div>

      <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
        {rows.length === 0 ? (
          <p className="p-6 text-sm text-parivartan-muted">No account deletion requests.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-parivartan-border bg-parivartan-surface text-xs uppercase tracking-wider text-parivartan-muted">
                <tr>
                  <th className="px-5 py-3">User UUID</th>
                  <th className="px-5 py-3">Status</th>
                  <th className="px-5 py-3">Review Due (7d)</th>
                  <th className="px-5 py-3">Purge Due (30d)</th>
                  <th className="px-5 py-3">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-parivartan-border">
                {rows.map((r) => (
                  <tr key={r.id}>
                    <td className="px-5 py-3.5 font-mono text-xs text-parivartan-charcoal">
                      {r.user_id}
                    </td>
                    <td className="px-5 py-3.5">
                      <span className="rounded-full bg-parivartan-orange-light px-2.5 py-0.5 text-xs font-medium text-parivartan-orange">
                        {r.status}
                      </span>
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {new Date(r.review_due_at).toLocaleDateString("en-IN")}
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {new Date(r.fulfillment_due_at).toLocaleDateString("en-IN")}
                    </td>
                    <td className="px-5 py-3.5">
                      <ReviewDeletionButtons
                        requestId={r.id}
                        status={r.status}
                        isOrgOwner={session.isOrgOwner}
                      />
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
