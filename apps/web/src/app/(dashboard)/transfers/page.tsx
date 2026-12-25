import {
  BranchTransferActions,
  RequestTransferForm,
} from "@/components/features/m5-admin-forms";
import { requireAdminSession } from "@/lib/auth/server-guard";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export default async function TransfersPage() {
  const session = await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  const [transfersRes, branchesRes, profilesRes] = await Promise.all([
    supabase
      .from("branch_transfers")
      .select(
        "id, customer_id, from_branch_id, to_branch_id, status, reason, effective_at, is_owner_override, override_reason, created_at",
      )
      .order("created_at", { ascending: false }),
    supabase
      .from("branches")
      .select("id, name, code")
      .eq("organization_id", session.organizationId)
      .eq("status", "active")
      .order("name", { ascending: true }),
    supabase
      .from("profiles")
      .select("id, full_name, home_branch_id")
      .eq("organization_id", session.organizationId)
      .eq("status", "active")
      .order("full_name", { ascending: true }),
  ]);

  const branches = branchesRes.data ?? [];
  const branchMap = new Map(branches.map((b) => [b.id, `${b.name} (${b.code})`]));
  const profiles = profilesRes.data ?? [];
  const profileMap = new Map(profiles.map((p) => [p.id, p.full_name]));
  const transfers = transfersRes.data ?? [];

  const eligibleCustomers = session.isOrgLevel
    ? profiles
    : profiles.filter(
        (p) => p.home_branch_id && session.assignedBranchIds.includes(p.home_branch_id),
      );

  return (
    <div className="mx-auto max-w-6xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Branch Transfers
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          Multi-step transfer workflow (OD-05 Option 1): source review → destination acceptance → org admin approval (owner override audited). Historical branch attribution and payments are never rewritten; cross-branch session booking requires explicit plan opt-in.
        </p>
      </div>

      <section className="rounded-2xl border border-parivartan-border bg-white p-5 shadow-sm">
        <h2 className="mb-3 text-sm font-semibold text-parivartan-charcoal">
          Initiate Branch Transfer
        </h2>
        <RequestTransferForm
          customers={eligibleCustomers.map((c) => ({
            id: c.id,
            label: c.full_name,
          }))}
          branches={branches.map((b) => ({
            id: b.id,
            label: `${b.name} (${b.code})`,
          }))}
        />
      </section>

      <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
        {transfers.length === 0 ? (
          <p className="p-6 text-sm text-parivartan-muted">No branch transfer requests yet.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-parivartan-border bg-parivartan-surface text-xs uppercase tracking-wider text-parivartan-muted">
                <tr>
                  <th className="px-5 py-3">Customer</th>
                  <th className="px-5 py-3">Route</th>
                  <th className="px-5 py-3">Reason</th>
                  <th className="px-5 py-3">Status</th>
                  <th className="px-5 py-3">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-parivartan-border">
                {transfers.map((t) => (
                  <tr key={t.id}>
                    <td className="px-5 py-3.5 font-medium text-parivartan-charcoal">
                      {profileMap.get(t.customer_id) ?? t.customer_id}
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {branchMap.get(t.from_branch_id) ?? "Source"} →{" "}
                      {branchMap.get(t.to_branch_id) ?? "Destination"}
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      <p>{t.reason}</p>
                      {t.is_owner_override && t.override_reason ? (
                        <p className="mt-0.5 text-xs text-parivartan-orange">
                          Owner override: {t.override_reason}
                        </p>
                      ) : null}
                    </td>
                    <td className="px-5 py-3.5">
                      <span className="rounded-full bg-parivartan-forest-light px-2.5 py-0.5 text-xs font-medium text-parivartan-forest">
                        {t.status}
                      </span>
                    </td>
                    <td className="px-5 py-3.5">
                      <BranchTransferActions
                        transferId={t.id}
                        status={t.status}
                        fromBranchId={t.from_branch_id}
                        toBranchId={t.to_branch_id}
                        isOrgLevel={session.isOrgLevel}
                        isOrgOwner={session.isOrgOwner}
                        assignedBranchIds={session.assignedBranchIds}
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
