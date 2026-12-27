import { RetentionPolicyEditor } from "@/components/features/m6-admin-forms";
import { requireAdminSession } from "@/lib/auth/server-guard";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export default async function RetentionSettingsPage() {
  const session = await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  if (!session.isOrgLevel) {
    return (
      <div className="mx-auto max-w-4xl space-y-4">
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">Retention Settings</h1>
        <p className="rounded-xl border border-parivartan-border bg-white p-5 text-sm text-parivartan-muted">
          Data retention policies are restricted to Organization Admins (read) and Organization Owners (write, `aal2`).
        </p>
      </div>
    );
  }

  const { data: policies } = await supabase
    .from("data_retention_policies")
    .select("id, data_category, retention_days, description, requires_legal_ca_review")
    .order("data_category", { ascending: true });

  const rows = policies ?? [];

  return (
    <div className="mx-auto max-w-5xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Data Retention Schedule
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          OD-14: Category-specific retention windows (never one flat window for every table). Items marked for legal/CA review require sign-off prior to production launch.
        </p>
      </div>

      <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
        <table className="w-full text-left text-sm">
          <thead className="border-b border-parivartan-border bg-parivartan-surface text-xs uppercase tracking-wider text-parivartan-muted">
            <tr>
              <th className="px-5 py-3">Category</th>
              <th className="px-5 py-3">Description</th>
              <th className="px-5 py-3">Review Status</th>
              <th className="px-5 py-3">Retention (Days)</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-parivartan-border">
            {rows.map((p) => (
              <tr key={p.id}>
                <td className="px-5 py-3.5 font-medium text-parivartan-charcoal">
                  {p.data_category.replace(/_/g, " ")}
                </td>
                <td className="px-5 py-3.5 text-parivartan-muted">{p.description}</td>
                <td className="px-5 py-3.5">
                  {p.requires_legal_ca_review ? (
                    <span className="rounded-full bg-parivartan-orange-light px-2.5 py-0.5 text-xs font-medium text-parivartan-orange">
                      Counsel/CA review
                    </span>
                  ) : (
                    <span className="rounded-full bg-parivartan-forest-light px-2.5 py-0.5 text-xs font-medium text-parivartan-forest">
                      Approved default
                    </span>
                  )}
                </td>
                <td className="px-5 py-3.5">
                  <RetentionPolicyEditor
                    policyId={p.id}
                    currentDays={p.retention_days}
                    isOrgOwner={session.isOrgOwner}
                  />
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </section>
    </div>
  );
}
