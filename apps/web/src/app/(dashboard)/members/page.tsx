import { requireAdminSession } from "@/lib/auth/server-guard";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export default async function MembersPage() {
  const session = await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  const [profilesRes, rolesRes, branchesRes] = await Promise.all([
    supabase
      .from("profiles")
      .select("id, full_name, email, home_branch_id, status, created_at")
      .order("full_name", { ascending: true }),
    supabase
      .from("user_role_assignments")
      .select("user_id, role, branch_id, is_active")
      .eq("is_active", true),
    supabase.from("branches").select("id, name, code"),
  ]);

  const profiles = profilesRes.data ?? [];
  const rolesByUser = new Map<string, string[]>();
  for (const row of rolesRes.data ?? []) {
    const existing = rolesByUser.get(row.user_id) ?? [];
    existing.push(row.role.replace("_", " "));
    rolesByUser.set(row.user_id, existing);
  }
  const branchMap = new Map(
    (branchesRes.data ?? []).map((b) => [b.id, `${b.name} (${b.code})`]),
  );

  return (
    <div className="mx-auto max-w-5xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Members & Coaches
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          {session.isOrgLevel
            ? "All users within your organization."
            : "Branch members and coaches only (org leadership and other branches hidden by RLS)."}
        </p>
      </div>

      <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
        {profilesRes.error ? (
          <p className="p-6 text-sm text-red-700">Failed to load members.</p>
        ) : profiles.length === 0 ? (
          <p className="p-6 text-sm text-parivartan-muted">No users found.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-parivartan-border bg-parivartan-surface text-xs uppercase tracking-wider text-parivartan-muted">
                <tr>
                  <th className="px-5 py-3">Name</th>
                  <th className="px-5 py-3">Roles</th>
                  <th className="px-5 py-3">Branch</th>
                  <th className="px-5 py-3">Status</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-parivartan-border">
                {profiles.map((person) => (
                  <tr key={person.id}>
                    <td className="px-5 py-3.5">
                      <p className="font-medium text-parivartan-charcoal">
                        {person.full_name}
                      </p>
                      <p className="text-xs text-parivartan-muted">
                        {person.email ?? "—"}
                      </p>
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-charcoal">
                      {(rolesByUser.get(person.id) ?? []).join(", ") || "—"}
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {person.home_branch_id
                        ? (branchMap.get(person.home_branch_id) ?? "Assigned")
                        : "Organization-wide"}
                    </td>
                    <td className="px-5 py-3.5">
                      <span className="rounded-full bg-parivartan-forest-light px-2.5 py-0.5 text-xs font-medium text-parivartan-forest">
                        {person.status}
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
