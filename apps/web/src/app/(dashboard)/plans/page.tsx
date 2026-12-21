import { CreatePlanForm } from "@/components/features/create-plan-form";
import { requireAdminSession } from "@/lib/auth/server-guard";
import { formatInrFromMinor } from "@/lib/format/inr";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export default async function PlansPage() {
  const session = await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  const [plansRes, branchesRes] = await Promise.all([
    supabase
      .from("membership_plans")
      .select(
        "id, branch_id, code, name, duration_days, price_minor, currency, tier_rank, is_online_purchasable, is_active",
      )
      .order("tier_rank", { ascending: true }),
    supabase.from("branches").select("id, name, code").eq("status", "active"),
  ]);

  const branches = branchesRes.data ?? [];
  const branchMap = new Map(branches.map((b) => [b.id, `${b.name} (${b.code})`]));
  const plans = plansRes.data ?? [];

  return (
    <div className="mx-auto max-w-5xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Membership Plans
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          {session.isOrgLevel
            ? "Create organization-wide or branch-specific INR plans. Taxes are configured separately under Tax & GST Settings."
            : "Manage branch-specific INR plans for your assigned branch. Org-wide plans are read-only."}
        </p>
      </div>

      <section className="rounded-2xl border border-parivartan-border bg-white p-5 shadow-sm">
        <h2 className="mb-3 text-sm font-semibold text-parivartan-charcoal">
          Create Plan
        </h2>
        <CreatePlanForm
          organizationId={session.organizationId}
          userId={session.userId}
          allowOrgWide={session.isOrgLevel}
          branches={branches}
          defaultBranchId={session.assignedBranchIds[0] ?? null}
        />
      </section>

      <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
        {plansRes.error ? (
          <p className="p-6 text-sm text-red-700">Failed to load plans.</p>
        ) : plans.length === 0 ? (
          <p className="p-6 text-sm text-parivartan-muted">No plans found.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-parivartan-border bg-parivartan-surface text-xs uppercase tracking-wider text-parivartan-muted">
                <tr>
                  <th className="px-5 py-3">Plan</th>
                  <th className="px-5 py-3">Scope</th>
                  <th className="px-5 py-3">Duration</th>
                  <th className="px-5 py-3">Price</th>
                  <th className="px-5 py-3">Tier</th>
                  <th className="px-5 py-3">Online</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-parivartan-border">
                {plans.map((plan) => (
                  <tr key={plan.id}>
                    <td className="px-5 py-3.5">
                      <p className="font-medium text-parivartan-charcoal">
                        {plan.name}
                      </p>
                      <p className="font-mono text-xs text-parivartan-muted">
                        {plan.code}
                      </p>
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {plan.branch_id
                        ? (branchMap.get(plan.branch_id) ?? "Branch")
                        : "Organization-wide"}
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {plan.duration_days} days
                    </td>
                    <td className="px-5 py-3.5 font-medium text-parivartan-charcoal">
                      {formatInrFromMinor(plan.price_minor)}
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      Tier {plan.tier_rank}
                    </td>
                    <td className="px-5 py-3.5">
                      <span
                        className={`rounded-full px-2.5 py-0.5 text-xs font-medium ${
                          plan.is_online_purchasable
                            ? "bg-parivartan-forest-light text-parivartan-forest"
                            : "bg-parivartan-surface text-parivartan-muted"
                        }`}
                      >
                        {plan.is_online_purchasable ? "Razorpay" : "Manual only"}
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
