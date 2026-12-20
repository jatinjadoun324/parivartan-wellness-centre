import { AssignCoachForm } from "@/components/features/assign-coach-form";
import { requireAdminSession } from "@/lib/auth/server-guard";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export default async function AssignmentsPage() {
  await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  const [assignmentsRes, rolesRes, profilesRes] = await Promise.all([
    supabase
      .from("coach_customer_assignments")
      .select(
        "id, branch_id, coach_id, customer_id, is_active, assigned_at, unassigned_at, assigned_by, unassigned_by, reason",
      )
      .order("assigned_at", { ascending: false }),
    supabase
      .from("user_role_assignments")
      .select("user_id, role, branch_id")
      .eq("is_active", true)
      .in("role", ["coach", "customer"]),
    supabase.from("profiles").select("id, full_name, status"),
  ]);

  const profileMap = new Map((profilesRes.data ?? []).map((p) => [p.id, p]));

  const customers = (rolesRes.data ?? [])
    .filter((r) => r.role === "customer" && r.branch_id)
    .map((r) => ({
      id: r.user_id,
      fullName: profileMap.get(r.user_id)?.full_name ?? "Customer",
      branchId: r.branch_id as string,
    }));

  const coaches = (rolesRes.data ?? [])
    .filter((r) => r.role === "coach" && r.branch_id)
    .map((r) => ({
      id: r.user_id,
      fullName: profileMap.get(r.user_id)?.full_name ?? "Coach",
      branchId: r.branch_id as string,
    }));

  const assignments = assignmentsRes.data ?? [];

  return (
    <div className="mx-auto max-w-5xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Coach Assignments
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          One active coach per customer (DB-enforced). Reassignments preserve full history (`OD-04`).
        </p>
      </div>

      <section className="rounded-2xl border border-parivartan-border bg-white p-5 shadow-sm">
        <h2 className="mb-3 text-sm font-semibold text-parivartan-charcoal">
          Assign or Reassign Customer
        </h2>
        <AssignCoachForm customers={customers} coaches={coaches} />
      </section>

      <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
        {assignmentsRes.error ? (
          <p className="p-6 text-sm text-red-700">Failed to load assignments.</p>
        ) : assignments.length === 0 ? (
          <p className="p-6 text-sm text-parivartan-muted">No assignments yet.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-parivartan-border bg-parivartan-surface text-xs uppercase tracking-wider text-parivartan-muted">
                <tr>
                  <th className="px-5 py-3">Customer</th>
                  <th className="px-5 py-3">Coach</th>
                  <th className="px-5 py-3">Status</th>
                  <th className="px-5 py-3">Assigned</th>
                  <th className="px-5 py-3">Reason</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-parivartan-border">
                {assignments.map((row) => (
                  <tr key={row.id}>
                    <td className="px-5 py-3.5 font-medium text-parivartan-charcoal">
                      {profileMap.get(row.customer_id)?.full_name ?? row.customer_id}
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-charcoal">
                      {profileMap.get(row.coach_id)?.full_name ?? row.coach_id}
                    </td>
                    <td className="px-5 py-3.5">
                      <span
                        className={`rounded-full px-2.5 py-0.5 text-xs font-medium ${
                          row.is_active
                            ? "bg-parivartan-forest-light text-parivartan-forest"
                            : "bg-parivartan-surface text-parivartan-muted"
                        }`}
                      >
                        {row.is_active ? "active" : "historical"}
                      </span>
                    </td>
                    <td className="px-5 py-3.5 text-xs text-parivartan-muted">
                      {new Date(row.assigned_at).toLocaleDateString()}
                    </td>
                    <td className="px-5 py-3.5 text-xs text-parivartan-muted">
                      {row.reason ?? "—"}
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
