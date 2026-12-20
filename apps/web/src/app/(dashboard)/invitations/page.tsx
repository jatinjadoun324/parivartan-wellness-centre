import { InviteUserForm } from "@/components/features/invite-user-form";
import { RevokeInviteButton } from "@/components/features/revoke-invite-button";
import type { AppRole } from "@/lib/auth/roles";
import { requireAdminSession } from "@/lib/auth/server-guard";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export default async function InvitationsPage() {
  const session = await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  const allowedRoles: AppRole[] = session.isOrgOwner
    ? ["customer", "coach", "branch_admin", "org_admin", "org_owner"]
    : session.isOrgLevel
      ? ["customer", "coach", "branch_admin"]
      : ["customer", "coach"];

  const [branchesRes, invitesRes] = await Promise.all([
    supabase
      .from("branches")
      .select("id, name, code")
      .eq("status", "active")
      .order("name", { ascending: true }),
    supabase
      .from("user_invitations")
      .select("id, email, full_name, intended_role, branch_id, status, expires_at, created_at")
      .order("created_at", { ascending: false }),
  ]);

  const branches = branchesRes.data ?? [];
  const branchMap = new Map(branches.map((b) => [b.id, `${b.name} (${b.code})`]));
  const invitations = invitesRes.data ?? [];

  return (
    <div className="mx-auto max-w-5xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Invitations
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          Invite-only email onboarding (`OD-07`). Public self-registration is disabled.
        </p>
      </div>

      <section className="rounded-2xl border border-parivartan-border bg-white p-5 shadow-sm">
        <h2 className="mb-3 text-sm font-semibold text-parivartan-charcoal">
          Send New Invitation
        </h2>
        <InviteUserForm
          allowedRoles={allowedRoles}
          branches={branches}
          defaultBranchId={session.assignedBranchIds[0] ?? null}
        />
      </section>

      <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
        {invitesRes.error ? (
          <p className="p-6 text-sm text-red-700">Failed to load invitations.</p>
        ) : invitations.length === 0 ? (
          <p className="p-6 text-sm text-parivartan-muted">No invitations found.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-parivartan-border bg-parivartan-surface text-xs uppercase tracking-wider text-parivartan-muted">
                <tr>
                  <th className="px-5 py-3">User</th>
                  <th className="px-5 py-3">Role</th>
                  <th className="px-5 py-3">Branch</th>
                  <th className="px-5 py-3">Status</th>
                  <th className="px-5 py-3 text-right">Action</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-parivartan-border">
                {invitations.map((invite) => (
                  <tr key={invite.id}>
                    <td className="px-5 py-3.5">
                      <p className="font-medium text-parivartan-charcoal">
                        {invite.full_name}
                      </p>
                      <p className="text-xs text-parivartan-muted">{invite.email}</p>
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-charcoal">
                      {invite.intended_role.replace("_", " ")}
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {invite.branch_id
                        ? (branchMap.get(invite.branch_id) ?? "Assigned Branch")
                        : "Organization-wide"}
                    </td>
                    <td className="px-5 py-3.5">
                      <span className="rounded-full bg-parivartan-orange-light px-2.5 py-0.5 text-xs font-medium text-parivartan-orange">
                        {invite.status}
                      </span>
                    </td>
                    <td className="px-5 py-3.5 text-right">
                      {invite.status === "pending" ? (
                        <RevokeInviteButton invitationId={invite.id} />
                      ) : (
                        <span className="text-xs text-parivartan-muted">—</span>
                      )}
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
