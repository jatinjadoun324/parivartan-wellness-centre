import { requireAdminSession } from "@/lib/auth/server-guard";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export default async function AuditLogsPage() {
  const session = await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  const { data: logs, error } = await supabase
    .from("audit_logs")
    .select("id, log_category, action, entity_type, actor_role, created_at")
    .order("created_at", { ascending: false })
    .limit(100);

  return (
    <div className="mx-auto max-w-5xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Audit Logs
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          {session.isOrgOwner
            ? "Full organization-wide append-only audit trail."
            : session.isOrgLevel
              ? "Organization audit trail (ownership events restricted to Org Owner)."
              : "Non-security operational audit events within your assigned branch only (OD-06)."}
        </p>
      </div>

      <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
        {error ? (
          <p className="p-6 text-sm text-red-700">Failed to load audit logs.</p>
        ) : !logs || logs.length === 0 ? (
          <p className="p-6 text-sm text-parivartan-muted">No audit events visible.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-parivartan-border bg-parivartan-surface text-xs uppercase tracking-wider text-parivartan-muted">
                <tr>
                  <th className="px-5 py-3">Action</th>
                  <th className="px-5 py-3">Category</th>
                  <th className="px-5 py-3">Entity</th>
                  <th className="px-5 py-3">Actor Role</th>
                  <th className="px-5 py-3">Timestamp</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-parivartan-border">
                {logs.map((entry) => (
                  <tr key={entry.id}>
                    <td className="px-5 py-3.5 font-mono text-xs text-parivartan-charcoal">
                      {entry.action}
                    </td>
                    <td className="px-5 py-3.5">
                      <span className="rounded-full bg-parivartan-surface px-2.5 py-0.5 text-xs font-medium text-parivartan-muted">
                        {entry.log_category}
                      </span>
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {entry.entity_type}
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {entry.actor_role ?? "system"}
                    </td>
                    <td className="px-5 py-3.5 text-xs text-parivartan-muted">
                      {new Date(entry.created_at).toLocaleString()}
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
