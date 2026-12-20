import { CreateBranchForm } from "@/components/features/create-branch-form";
import { requireAdminSession } from "@/lib/auth/server-guard";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export default async function BranchesPage() {
  const session = await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  const { data: branches, error } = await supabase
    .from("branches")
    .select("id, code, name, city, state, timezone, status, created_at")
    .order("name", { ascending: true });

  return (
    <div className="mx-auto max-w-5xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Branches
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          {session.isOrgLevel
            ? "Manage physical locations across your organization."
            : "Viewing your assigned branch (cross-branch access is blocked by RLS)."}
        </p>
      </div>

      {session.isOrgLevel ? (
        <section className="rounded-2xl border border-parivartan-border bg-white p-5 shadow-sm">
          <h2 className="mb-3 text-sm font-semibold text-parivartan-charcoal">
            Create New Branch
          </h2>
          <CreateBranchForm organizationId={session.organizationId} />
        </section>
      ) : null}

      <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
        {error ? (
          <p className="p-6 text-sm text-red-700">Failed to load branches.</p>
        ) : !branches || branches.length === 0 ? (
          <p className="p-6 text-sm text-parivartan-muted">No branches found.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-parivartan-border bg-parivartan-surface text-xs uppercase tracking-wider text-parivartan-muted">
                <tr>
                  <th className="px-5 py-3">Name</th>
                  <th className="px-5 py-3">Code</th>
                  <th className="px-5 py-3">Location</th>
                  <th className="px-5 py-3">Timezone</th>
                  <th className="px-5 py-3">Status</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-parivartan-border">
                {branches.map((branch) => (
                  <tr key={branch.id}>
                    <td className="px-5 py-3.5 font-medium text-parivartan-charcoal">
                      {branch.name}
                    </td>
                    <td className="px-5 py-3.5 font-mono text-xs text-parivartan-muted">
                      {branch.code}
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {[branch.city, branch.state].filter(Boolean).join(", ")}
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {branch.timezone}
                    </td>
                    <td className="px-5 py-3.5">
                      <span className="rounded-full bg-parivartan-forest-light px-2.5 py-0.5 text-xs font-medium text-parivartan-forest">
                        {branch.status}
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
