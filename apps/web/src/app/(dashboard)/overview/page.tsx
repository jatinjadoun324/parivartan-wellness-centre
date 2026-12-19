import { StatusCard } from "@/components/ui/status-card";

export default function OverviewPage() {
  return (
    <div className="mx-auto max-w-4xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Dashboard Overview
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          Protected administrative shell ready for Milestone M1+ modules.
        </p>
      </div>
      <div className="grid gap-4 sm:grid-cols-2">
        <StatusCard
          eyebrow="Multi-Location"
          title="Branch Management"
          description="Scheduled for Milestone M1 alongside RLS isolation tests."
          tone="forest"
        />
        <StatusCard
          eyebrow="Payments"
          title="Memberships & Ledger"
          description="Scheduled for Milestone M2 pending payment gateway decision (OD-01)."
          tone="orange"
        />
      </div>
    </div>
  );
}
