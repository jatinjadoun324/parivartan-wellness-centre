import { CreateSessionForm } from "@/components/features/m4-admin-forms";
import { requireAdminSession } from "@/lib/auth/server-guard";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export default async function SessionsPage() {
  const session = await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  const [sessionsRes, branchesRes] = await Promise.all([
    supabase
      .from("club_sessions")
      .select("id, branch_id, title, starts_at, capacity, cancellation_cutoff_hours, status")
      .order("starts_at", { ascending: true }),
    supabase.from("branches").select("id, name, code").eq("status", "active"),
  ]);

  const branches = branchesRes.data ?? [];
  const branchMap = new Map(branches.map((b) => [b.id, `${b.name} (${b.code})`]));
  const sessions = sessionsRes.data ?? [];

  return (
    <div className="mx-auto max-w-5xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Club Sessions
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          Branch-scoped sessions with atomic capacity protection, max 3 upcoming confirmed bookings, 6-hour cancellation cutoff, and FIFO waitlist (2-hour offer window).
        </p>
      </div>

      <section className="rounded-2xl border border-parivartan-border bg-white p-5 shadow-sm">
        <h2 className="mb-3 text-sm font-semibold text-parivartan-charcoal">
          Create &amp; Publish Session
        </h2>
        <CreateSessionForm
          organizationId={session.organizationId}
          userId={session.userId}
          branches={branches}
          defaultBranchId={session.assignedBranchIds[0] ?? null}
        />
      </section>

      <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
        {sessions.length === 0 ? (
          <p className="p-6 text-sm text-parivartan-muted">No sessions scheduled.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-parivartan-border bg-parivartan-surface text-xs uppercase tracking-wider text-parivartan-muted">
                <tr>
                  <th className="px-5 py-3">Session</th>
                  <th className="px-5 py-3">Branch</th>
                  <th className="px-5 py-3">Starts</th>
                  <th className="px-5 py-3">Capacity</th>
                  <th className="px-5 py-3">Status</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-parivartan-border">
                {sessions.map((s) => (
                  <tr key={s.id}>
                    <td className="px-5 py-3.5 font-medium text-parivartan-charcoal">
                      {s.title}
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {branchMap.get(s.branch_id) ?? "Branch"}
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {new Date(s.starts_at).toLocaleString("en-IN")}
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {s.capacity} seats ({s.cancellation_cutoff_hours}h cutoff)
                    </td>
                    <td className="px-5 py-3.5">
                      <span className="rounded-full bg-parivartan-forest-light px-2.5 py-0.5 text-xs font-medium text-parivartan-forest">
                        {s.status}
                      </span>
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
