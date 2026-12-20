import { StatusCard } from "@/components/ui/status-card";
import { requireAdminSession } from "@/lib/auth/server-guard";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export default async function OverviewPage() {
  const session = await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  // Every query is automatically scoped by PostgreSQL RLS to caller's role & branch.
  const [branchesRes, profilesRes, invitesRes, activeAssignmentsRes] =
    await Promise.all([
      supabase.from("branches").select("id", { count: "exact", head: true }),
      supabase.from("profiles").select("id", { count: "exact", head: true }),
      supabase
        .from("user_invitations")
        .select("id", { count: "exact", head: true })
        .eq("status", "pending"),
      supabase
        .from("coach_customer_assignments")
        .select("id", { count: "exact", head: true })
        .eq("is_active", true),
    ]);

  const metrics = [
    {
      eyebrow: "Locations",
      title: String(branchesRes.count ?? 0),
      description: session.isOrgLevel
        ? "Total branches visible across your organization."
        : "Your assigned branch.",
      tone: "forest" as const,
    },
    {
      eyebrow: "Users",
      title: String(profilesRes.count ?? 0),
      description: "Active & invited profiles within your authorized scope.",
      tone: "neutral" as const,
    },
    {
      eyebrow: "Pending Invitations",
      title: String(invitesRes.count ?? 0),
      description: "Invite-only email onboarding awaiting acceptance.",
      tone: "orange" as const,
    },
    {
      eyebrow: "Active Coach Assignments",
      title: String(activeAssignmentsRes.count ?? 0),
      description: "Customers currently assigned to an active coach.",
      tone: "forest" as const,
    },
  ];

  return (
    <div className="mx-auto max-w-5xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Overview
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          Scope: {session.branchLabel} · MFA Verified (AAL2)
        </p>
      </div>
      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        {metrics.map((metric) => (
          <StatusCard
            key={metric.eyebrow}
            eyebrow={metric.eyebrow}
            title={metric.title}
            description={metric.description}
            tone={metric.tone}
          />
        ))}
      </div>
    </div>
  );
}
