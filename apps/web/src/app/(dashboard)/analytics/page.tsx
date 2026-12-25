import Link from "next/link";
import { requireAdminSession } from "@/lib/auth/server-guard";
import { createSupabaseServerClient } from "@/lib/supabase/server";

interface AnalyticsPayload {
  memberships: {
    active: number;
    grace: number;
    frozen: number;
    expired: number;
    new_in_period: number;
    renewals_in_period: number;
    renewal_rate_pct: number | null;
  };
  collections: {
    metric_disclaimer: string;
    currency: string;
    gross_collections_minor: number;
    subtotal_minor: number;
    tax_minor: number;
    completed_refunds_minor: number;
    refund_policy_label: string;
    net_collections_minor: number;
    membership_collections_minor: number;
    event_collections_minor: number;
    offline_collections_minor: number;
    online_collections_minor: number;
    pending_orders_minor: number;
    failed_payments_count: number;
    failed_payments_minor: number;
  };
  engagement: {
    sessions: {
      confirmed_bookings: number;
      verified_attendance: number;
      attendance_rate_pct: number | null;
    };
    events: {
      confirmed_registrations: number;
      verified_participation: number;
    };
    successful_reward_redemptions: number;
    points_issued: number;
    points_redeemed: number;
    verified_challenge_completions: number;
    challenge_enrolments_label: string;
  };
}

function formatInr(minor: number): string {
  return new Intl.NumberFormat("en-IN", {
    style: "currency",
    currency: "INR",
    maximumFractionDigits: 2,
  }).format((minor || 0) / 100);
}

export default async function AnalyticsPage() {
  const session = await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  const targetBranchId = session.isOrgLevel ? undefined : session.assignedBranchIds[0];
  const { data, error } = await supabase.rpc("rpc_get_analytics_summary", {
    p_branch_id: targetBranchId,
  });

  const payload = data as AnalyticsPayload | null;

  return (
    <div className="mx-auto max-w-6xl space-y-6">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <h1 className="text-2xl font-semibold text-parivartan-charcoal">
            Business Analytics
          </h1>
          <p className="mt-1 text-sm text-parivartan-muted">
            OD-18 management cash-collection &amp; operational KPIs (not statutory accounting revenue). Food Gallery photos and private wellness notes are excluded.
          </p>
        </div>
        <Link
          href="/exports"
          className="rounded-lg bg-parivartan-forest px-4 py-2 text-sm font-medium text-white hover:bg-parivartan-charcoal"
        >
          Export Report
        </Link>
      </div>

      {error || !payload ? (
        <p role="alert" className="rounded-xl border border-red-200 bg-red-50 p-4 text-sm text-red-700">
          {error?.message ?? "Unable to load analytics summary."}
        </p>
      ) : (
        <>
          <section className="space-y-3">
            <h2 className="text-sm font-semibold text-parivartan-charcoal">
              Memberships (Frozen reported separately from Active)
            </h2>
            <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
              <div className="rounded-2xl border border-parivartan-border bg-white p-4 shadow-sm">
                <p className="text-xs uppercase tracking-wider text-parivartan-muted">Active</p>
                <p className="mt-1 text-2xl font-semibold text-parivartan-forest">
                  {payload.memberships.active}
                </p>
              </div>
              <div className="rounded-2xl border border-parivartan-border bg-white p-4 shadow-sm">
                <p className="text-xs uppercase tracking-wider text-parivartan-muted">Grace (3d)</p>
                <p className="mt-1 text-2xl font-semibold text-parivartan-orange">
                  {payload.memberships.grace}
                </p>
              </div>
              <div className="rounded-2xl border border-parivartan-border bg-white p-4 shadow-sm">
                <p className="text-xs uppercase tracking-wider text-parivartan-muted">
                  Frozen (Separate)
                </p>
                <p className="mt-1 text-2xl font-semibold text-parivartan-charcoal">
                  {payload.memberships.frozen}
                </p>
              </div>
              <div className="rounded-2xl border border-parivartan-border bg-white p-4 shadow-sm">
                <p className="text-xs uppercase tracking-wider text-parivartan-muted">Renewal Rate</p>
                <p className="mt-1 text-2xl font-semibold text-parivartan-charcoal">
                  {payload.memberships.renewal_rate_pct === null
                    ? "N/A"
                    : `${payload.memberships.renewal_rate_pct}%`}
                </p>
              </div>
            </div>
          </section>

          <section className="space-y-3">
            <h2 className="text-sm font-semibold text-parivartan-charcoal">
              Management Cash Collections (Last 30 days • GST Separate • Not Statutory Revenue)
            </h2>
            <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
              <div className="rounded-2xl border border-parivartan-border bg-white p-4 shadow-sm">
                <p className="text-xs uppercase tracking-wider text-parivartan-muted">
                  Gross Collections
                </p>
                <p className="mt-1 text-2xl font-semibold text-parivartan-forest">
                  {formatInr(payload.collections.gross_collections_minor)}
                </p>
                <p className="mt-1 text-xs text-parivartan-muted">
                  Ex-GST: {formatInr(payload.collections.subtotal_minor)} • GST:{" "}
                  {formatInr(payload.collections.tax_minor)}
                </p>
              </div>
              <div className="rounded-2xl border border-parivartan-border bg-white p-4 shadow-sm">
                <p className="text-xs uppercase tracking-wider text-parivartan-muted">
                  Completed Refunds
                </p>
                <p className="mt-1 text-2xl font-semibold text-parivartan-charcoal">
                  {formatInr(payload.collections.completed_refunds_minor)}
                </p>
                <p className="mt-1 text-xs font-medium text-parivartan-orange">
                  {payload.collections.refund_policy_label}
                </p>
              </div>
              <div className="rounded-2xl border border-parivartan-border bg-white p-4 shadow-sm">
                <p className="text-xs uppercase tracking-wider text-parivartan-muted">
                  Net Collections
                </p>
                <p className="mt-1 text-2xl font-semibold text-parivartan-forest">
                  {formatInr(payload.collections.net_collections_minor)}
                </p>
                <p className="mt-1 text-xs text-parivartan-muted">
                  Online: {formatInr(payload.collections.online_collections_minor)} • Offline:{" "}
                  {formatInr(payload.collections.offline_collections_minor)}
                </p>
              </div>
              <div className="rounded-2xl border border-parivartan-border bg-white p-4 shadow-sm">
                <p className="text-xs uppercase tracking-wider text-parivartan-muted">
                  Pending / Failed (Separate)
                </p>
                <p className="mt-1 text-lg font-semibold text-parivartan-charcoal">
                  Pending: {formatInr(payload.collections.pending_orders_minor)}
                </p>
                <p className="mt-1 text-xs text-parivartan-muted">
                  Failed: {payload.collections.failed_payments_count} (
                  {formatInr(payload.collections.failed_payments_minor)})
                </p>
              </div>
            </div>
          </section>

          <section className="space-y-3">
            <h2 className="text-sm font-semibold text-parivartan-charcoal">
              Engagement &amp; Rewards
            </h2>
            <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
              <div className="rounded-2xl border border-parivartan-border bg-white p-4 shadow-sm">
                <p className="text-xs uppercase tracking-wider text-parivartan-muted">Sessions</p>
                <p className="mt-1 text-2xl font-semibold text-parivartan-forest">
                  {payload.engagement.sessions.verified_attendance} /{" "}
                  {payload.engagement.sessions.confirmed_bookings}
                </p>
                <p className="mt-1 text-xs text-parivartan-muted">
                  Attendance:{" "}
                  {payload.engagement.sessions.attendance_rate_pct === null
                    ? "N/A"
                    : `${payload.engagement.sessions.attendance_rate_pct}%`}
                </p>
              </div>
              <div className="rounded-2xl border border-parivartan-border bg-white p-4 shadow-sm">
                <p className="text-xs uppercase tracking-wider text-parivartan-muted">Events</p>
                <p className="mt-1 text-2xl font-semibold text-parivartan-charcoal">
                  {payload.engagement.events.verified_participation} /{" "}
                  {payload.engagement.events.confirmed_registrations}
                </p>
                <p className="mt-1 text-xs text-parivartan-muted">Verified / Confirmed</p>
              </div>
              <div className="rounded-2xl border border-parivartan-border bg-white p-4 shadow-sm">
                <p className="text-xs uppercase tracking-wider text-parivartan-muted">
                  Challenges (Option B1)
                </p>
                <p className="mt-1 text-2xl font-semibold text-parivartan-charcoal">
                  {payload.engagement.verified_challenge_completions}
                </p>
                <p className="mt-1 text-xs text-parivartan-muted">
                  Enrolments: {payload.engagement.challenge_enrolments_label}
                </p>
              </div>
              <div className="rounded-2xl border border-parivartan-border bg-white p-4 shadow-sm">
                <p className="text-xs uppercase tracking-wider text-parivartan-muted">Rewards</p>
                <p className="mt-1 text-2xl font-semibold text-parivartan-orange">
                  {payload.engagement.points_issued} pts
                </p>
                <p className="mt-1 text-xs text-parivartan-muted">
                  Redeemed: {payload.engagement.points_redeemed} pts (
                  {payload.engagement.successful_reward_redemptions} fulfilled)
                </p>
              </div>
            </div>
          </section>
        </>
      )}
    </div>
  );
}
