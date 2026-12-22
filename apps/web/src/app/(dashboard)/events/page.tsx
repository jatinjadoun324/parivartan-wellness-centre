import {
  CancelEventButton,
  CreateEventForm,
  DecideCancellationButtons,
} from "@/components/features/m4-admin-forms";
import { requireAdminSession } from "@/lib/auth/server-guard";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export default async function EventsPage() {
  const session = await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  const [eventsRes, branchesRes, cancelReqsRes] = await Promise.all([
    supabase
      .from("events")
      .select("id, branch_id, title, event_type, starts_at, capacity, is_paid, bib_numbers_enabled, bib_prefix, status")
      .order("starts_at", { ascending: true }),
    supabase.from("branches").select("id, name, code").eq("status", "active"),
    supabase
      .from("event_cancellation_requests")
      .select("id, event_id, reason, status, created_at")
      .eq("status", "pending")
      .order("created_at", { ascending: true }),
  ]);

  const branches = branchesRes.data ?? [];
  const branchMap = new Map(branches.map((b) => [b.id, `${b.name} (${b.code})`]));
  const events = eventsRes.data ?? [];
  const cancelReqs = cancelReqsRes.data ?? [];

  return (
    <div className="mx-auto max-w-5xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Events &amp; Marathons
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          Free and paid INR events (Razorpay), optional unique bib numbers, 48-hour self-cancellation cutoff, and strict NO-Refund Policy (OD-03 Option A).
        </p>
      </div>

      <section className="rounded-2xl border border-parivartan-border bg-white p-5 shadow-sm">
        <h2 className="mb-3 text-sm font-semibold text-parivartan-charcoal">
          Publish Event / Marathon
        </h2>
        <CreateEventForm
          organizationId={session.organizationId}
          userId={session.userId}
          allowOrgWide={session.isOrgLevel}
          branches={branches}
          defaultBranchId={session.assignedBranchIds[0] ?? null}
        />
      </section>

      {cancelReqs.length > 0 ? (
        <section className="rounded-2xl border border-parivartan-orange/30 bg-parivartan-orange-light/40 p-5">
          <h2 className="mb-3 text-sm font-semibold text-parivartan-charcoal">
            Pending Late Cancellation Requests (&lt; 48h)
          </h2>
          <div className="space-y-2">
            {cancelReqs.map((req) => (
              <div
                key={req.id}
                className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-parivartan-border bg-white p-3 text-sm"
              >
                <span className="text-parivartan-charcoal">{req.reason}</span>
                <DecideCancellationButtons requestId={req.id} />
              </div>
            ))}
          </div>
        </section>
      ) : null}

      <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
        {events.length === 0 ? (
          <p className="p-6 text-sm text-parivartan-muted">No events created yet.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-parivartan-border bg-parivartan-surface text-xs uppercase tracking-wider text-parivartan-muted">
                <tr>
                  <th className="px-5 py-3">Event</th>
                  <th className="px-5 py-3">Scope</th>
                  <th className="px-5 py-3">Type</th>
                  <th className="px-5 py-3">Status</th>
                  <th className="px-5 py-3">Action</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-parivartan-border">
                {events.map((ev) => (
                  <tr key={ev.id}>
                    <td className="px-5 py-3.5">
                      <p className="font-medium text-parivartan-charcoal">{ev.title}</p>
                      <p className="text-xs text-parivartan-muted">
                        {new Date(ev.starts_at).toLocaleString("en-IN")}
                        {ev.bib_numbers_enabled ? ` • Bibs (${ev.bib_prefix ?? "#"})` : ""}
                      </p>
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {ev.branch_id
                        ? (branchMap.get(ev.branch_id) ?? "Branch")
                        : "Organization-wide"}
                    </td>
                    <td className="px-5 py-3.5 text-parivartan-muted">
                      {ev.is_paid ? "Paid (INR)" : "Free"}
                    </td>
                    <td className="px-5 py-3.5">
                      <span className="rounded-full bg-parivartan-forest-light px-2.5 py-0.5 text-xs font-medium text-parivartan-forest">
                        {ev.status}
                      </span>
                    </td>
                    <td className="px-5 py-3.5">
                      {ev.status === "published" && (session.isOrgLevel || ev.branch_id !== null) ? (
                        <CancelEventButton eventId={ev.id} />
                      ) : null}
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
