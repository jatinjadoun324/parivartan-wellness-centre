import {
  DecideAdjustmentButtons,
  PointAdjustmentForm,
} from "@/components/features/m5-admin-forms";
import { requireAdminSession } from "@/lib/auth/server-guard";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export default async function RewardsPage() {
  const session = await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  const [settingsRes, rulesRes, catalogRes, adjustmentsRes, profilesRes] = await Promise.all([
    supabase
      .from("organization_reward_settings")
      .select("routine_daily_point_cap, org_admin_max_adjustment, default_expiry_months")
      .eq("organization_id", session.organizationId)
      .maybeSingle(),
    supabase
      .from("reward_rules")
      .select("id, action_code, title, points_delta, counts_toward_daily_cap, expiry_months, is_active")
      .order("action_code", { ascending: true }),
    supabase
      .from("rewards_catalog")
      .select("id, reward_type, title, points_cost, stock_quantity, is_active")
      .order("points_cost", { ascending: true }),
    supabase
      .from("point_adjustment_requests")
      .select("id, customer_id, points_delta, reason, status, created_at")
      .order("created_at", { ascending: false }),
    supabase
      .from("profiles")
      .select("id, full_name, home_branch_id")
      .eq("organization_id", session.organizationId)
      .eq("status", "active")
      .order("full_name", { ascending: true }),
  ]);

  const settings = settingsRes.data ?? {
    routine_daily_point_cap: 30,
    org_admin_max_adjustment: 500,
    default_expiry_months: 12,
  };
  const rules = rulesRes.data ?? [];
  const catalog = catalogRes.data ?? [];
  const adjustments = adjustmentsRes.data ?? [];
  const profiles = profilesRes.data ?? [];
  const profileMap = new Map(profiles.map((p) => [p.id, p.full_name]));

  const eligibleCustomers = session.isOrgLevel
    ? profiles
    : profiles.filter(
        (p) => p.home_branch_id && session.assignedBranchIds.includes(p.home_branch_id),
      );

  return (
    <div className="mx-auto max-w-6xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Rewards &amp; Participation Points
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          Append-only ledger (OD-10): {settings.routine_daily_point_cap} pts/day routine cap, {settings.default_expiry_months}-month expiry, non-transferable, non-cash. Zero points for food photos, weight loss, calorie restriction, body measurements, or extreme exercise.
        </p>
      </div>

      <div className="grid gap-4 sm:grid-cols-3">
        <div className="rounded-2xl border border-parivartan-border bg-white p-4 shadow-sm">
          <p className="text-xs uppercase tracking-wider text-parivartan-muted">Daily Routine Cap</p>
          <p className="mt-1 text-2xl font-semibold text-parivartan-forest">
            {settings.routine_daily_point_cap} pts
          </p>
        </div>
        <div className="rounded-2xl border border-parivartan-border bg-white p-4 shadow-sm">
          <p className="text-xs uppercase tracking-wider text-parivartan-muted">Org Admin Limit</p>
          <p className="mt-1 text-2xl font-semibold text-parivartan-charcoal">
            ±{settings.org_admin_max_adjustment} pts
          </p>
        </div>
        <div className="rounded-2xl border border-parivartan-border bg-white p-4 shadow-sm">
          <p className="text-xs uppercase tracking-wider text-parivartan-muted">Point Expiry</p>
          <p className="mt-1 text-2xl font-semibold text-parivartan-orange">
            {settings.default_expiry_months} months
          </p>
        </div>
      </div>

      <section className="rounded-2xl border border-parivartan-border bg-white p-5 shadow-sm">
        <h2 className="mb-3 text-sm font-semibold text-parivartan-charcoal">
          Request Manual Point Adjustment
        </h2>
        <PointAdjustmentForm
          customers={eligibleCustomers.map((c) => ({ id: c.id, label: c.full_name }))}
          orgAdminMaxAdjustment={settings.org_admin_max_adjustment}
        />
      </section>

      <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
        <h2 className="border-b border-parivartan-border px-5 py-3 text-sm font-semibold text-parivartan-charcoal">
          Manual Adjustment Requests
        </h2>
        {adjustments.length === 0 ? (
          <p className="p-5 text-sm text-parivartan-muted">No adjustment requests.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-parivartan-border bg-parivartan-surface text-xs uppercase tracking-wider text-parivartan-muted">
                <tr>
                  <th className="px-5 py-3">Customer</th>
                  <th className="px-5 py-3">Delta</th>
                  <th className="px-5 py-3">Reason</th>
                  <th className="px-5 py-3">Status</th>
                  <th className="px-5 py-3">Decision</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-parivartan-border">
                {adjustments.map((adj) => (
                  <tr key={adj.id}>
                    <td className="px-5 py-3.5 font-medium text-parivartan-charcoal">
                      {profileMap.get(adj.customer_id) ?? adj.customer_id}
                    </td>
                    <td className="px-5 py-3.5 font-medium">
                      {adj.points_delta > 0 ? `+${adj.points_delta}` : adj.points_delta} pts
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">{adj.reason}</td>
                    <td className="px-5 py-3.5">
                      <span className="rounded-full bg-parivartan-forest-light px-2.5 py-0.5 text-xs font-medium text-parivartan-forest">
                        {adj.status}
                      </span>
                    </td>
                    <td className="px-5 py-3.5">
                      {adj.status === "pending" && session.isOrgLevel ? (
                        <DecideAdjustmentButtons
                          requestId={adj.id}
                          pointsDelta={adj.points_delta}
                          orgAdminMaxAdjustment={settings.org_admin_max_adjustment}
                          isOrgOwner={session.isOrgOwner}
                        />
                      ) : (
                        <span className="text-xs text-parivartan-muted">
                          {adj.status === "pending" ? "Awaiting Org Admin" : "Decided"}
                        </span>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>

      <div className="grid gap-6 lg:grid-cols-2">
        <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
          <h2 className="border-b border-parivartan-border px-5 py-3 text-sm font-semibold text-parivartan-charcoal">
            Active Earning Rules
          </h2>
          <table className="w-full text-left text-sm">
            <tbody className="divide-y divide-parivartan-border">
              {rules.map((r) => (
                <tr key={r.id}>
                  <td className="px-5 py-3">
                    <p className="font-medium text-parivartan-charcoal">{r.title}</p>
                    <p className="text-xs text-parivartan-muted">
                      {r.counts_toward_daily_cap ? "Routine (daily cap)" : "Separate from daily cap"}
                    </p>
                  </td>
                  <td className="px-5 py-3 text-right font-semibold text-parivartan-forest">
                    +{r.points_delta} pts
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </section>

        <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
          <h2 className="border-b border-parivartan-border px-5 py-3 text-sm font-semibold text-parivartan-charcoal">
            Rewards Catalog
          </h2>
          {catalog.length === 0 ? (
            <p className="p-5 text-sm text-parivartan-muted">No catalog rewards configured.</p>
          ) : (
            <table className="w-full text-left text-sm">
              <tbody className="divide-y divide-parivartan-border">
                {catalog.map((item) => (
                  <tr key={item.id}>
                    <td className="px-5 py-3">
                      <p className="font-medium text-parivartan-charcoal">{item.title}</p>
                      <p className="text-xs text-parivartan-muted">
                        {item.reward_type.replace(/_/g, " ")} •{" "}
                        {item.stock_quantity === null ? "Unlimited stock" : `${item.stock_quantity} left`}
                      </p>
                    </td>
                    <td className="px-5 py-3 text-right font-semibold text-parivartan-orange">
                      {item.points_cost} pts
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </section>
      </div>
    </div>
  );
}
