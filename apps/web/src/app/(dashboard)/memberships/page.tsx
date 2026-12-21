import { FreezeMembershipForm } from "@/components/features/freeze-membership-form";
import { ManualMembershipForm } from "@/components/features/manual-membership-form";
import { requireAdminSession } from "@/lib/auth/server-guard";
import { formatInrFromMinor } from "@/lib/format/inr";
import { createSupabaseServerClient } from "@/lib/supabase/server";

const STATUS_BADGE: Record<string, string> = {
  active: "bg-parivartan-forest-light text-parivartan-forest",
  grace: "bg-parivartan-orange-light text-parivartan-orange",
  frozen: "bg-blue-50 text-blue-700",
  pending_payment: "bg-parivartan-surface text-parivartan-muted",
  expired: "bg-red-50 text-red-700",
  cancelled: "bg-red-50 text-red-700",
};

export default async function MembershipsPage() {
  const session = await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  const [membershipsRes, plansRes, customerRolesRes, profilesRes] =
    await Promise.all([
      supabase
        .from("memberships")
        .select(
          "id, branch_id, customer_id, plan_name_snapshot, price_minor_snapshot, source, status, starts_at, ends_at, grace_ends_at, frozen_days_used, backdated_days, auto_renew_enabled",
        )
        .order("created_at", { ascending: false }),
      supabase
        .from("membership_plans")
        .select("id, name, branch_id")
        .eq("is_active", true),
      supabase
        .from("user_role_assignments")
        .select("user_id, branch_id")
        .eq("role", "customer")
        .eq("is_active", true),
      supabase.from("profiles").select("id, full_name"),
    ]);

  const profileMap = new Map(
    (profilesRes.data ?? []).map((p) => [p.id, p.full_name]),
  );

  const customers = (customerRolesRes.data ?? [])
    .filter((r) => r.branch_id)
    .map((r) => ({
      id: r.user_id,
      fullName: profileMap.get(r.user_id) ?? "Customer",
      branchId: r.branch_id as string,
    }));

  const plans = (plansRes.data ?? []).map((p) => ({
    id: p.id,
    name: p.name,
    branchId: p.branch_id,
  }));

  const memberships = membershipsRes.data ?? [];

  const freezeEligible = memberships
    .filter((m) => m.status === "active" && m.frozen_days_used < 30)
    .map((m) => ({
      id: m.id,
      branchId: m.branch_id,
      label: `${profileMap.get(m.customer_id) ?? "Customer"} — ${m.plan_name_snapshot}`,
      remainingDays: 30 - m.frozen_days_used,
    }));

  return (
    <div className="mx-auto max-w-6xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Memberships
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          Manual offline enrollment, 3-day grace tracking, and admin-approved freezes
          (max 30 days/term). NO refund policy applies (`OD-03`).
        </p>
      </div>

      <section className="rounded-2xl border border-parivartan-border bg-white p-5 shadow-sm">
        <h2 className="mb-3 text-sm font-semibold text-parivartan-charcoal">
          Record Manual Membership
        </h2>
        <ManualMembershipForm
          customers={customers}
          plans={plans}
          isOrgOwner={session.isOrgOwner}
        />
      </section>

      <section className="rounded-2xl border border-parivartan-border bg-white p-5 shadow-sm">
        <h2 className="mb-3 text-sm font-semibold text-parivartan-charcoal">
          Approve Membership Freeze (Max 30 Days / Term)
        </h2>
        <FreezeMembershipForm memberships={freezeEligible} />
      </section>

      <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
        {membershipsRes.error ? (
          <p className="p-6 text-sm text-red-700">Failed to load memberships.</p>
        ) : memberships.length === 0 ? (
          <p className="p-6 text-sm text-parivartan-muted">No memberships yet.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-parivartan-border bg-parivartan-surface text-xs uppercase tracking-wider text-parivartan-muted">
                <tr>
                  <th className="px-5 py-3">Member</th>
                  <th className="px-5 py-3">Plan</th>
                  <th className="px-5 py-3">Status</th>
                  <th className="px-5 py-3">Expiry</th>
                  <th className="px-5 py-3">Freeze Used</th>
                  <th className="px-5 py-3">Auto-Renew</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-parivartan-border">
                {memberships.map((m) => (
                  <tr key={m.id}>
                    <td className="px-5 py-3.5 font-medium text-parivartan-charcoal">
                      {profileMap.get(m.customer_id) ?? m.customer_id}
                    </td>
                    <td className="px-5 py-3.5">
                      <p className="text-parivartan-charcoal">{m.plan_name_snapshot}</p>
                      <p className="text-xs text-parivartan-muted">
                        {formatInrFromMinor(m.price_minor_snapshot)} · {m.source}
                      </p>
                    </td>
                    <td className="px-5 py-3.5">
                      <span
                        className={`rounded-full px-2.5 py-0.5 text-xs font-medium ${
                          STATUS_BADGE[m.status] ??
                          "bg-parivartan-surface text-parivartan-muted"
                        }`}
                      >
                        {m.status}
                      </span>
                    </td>
                    <td className="px-5 py-3.5 text-xs text-parivartan-muted">
                      <p>{new Date(m.ends_at).toLocaleDateString()}</p>
                      {m.grace_ends_at ? (
                        <p className="text-parivartan-orange">
                          Grace until {new Date(m.grace_ends_at).toLocaleDateString()}
                        </p>
                      ) : null}
                    </td>
                    <td className="px-5 py-3.5 text-xs text-parivartan-muted">
                      {m.frozen_days_used} / 30 days
                    </td>
                    <td className="px-5 py-3.5 text-xs text-parivartan-muted">
                      {m.auto_renew_enabled ? "Authorized" : "Off"}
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
