import {
  MarkNotificationReadButton,
  NotificationPreferencesForm,
} from "@/components/features/m5-admin-forms";
import { requireAdminSession } from "@/lib/auth/server-guard";
import { createSupabaseServerClient } from "@/lib/supabase/server";

const SCHEDULE_POLICY = [
  { event: "Club sessions", timing: "24 hours & 2 hours before start", priority: "Standard" },
  { event: "Events & marathons", timing: "24 hours before start", priority: "Standard" },
  { event: "Membership expiry", timing: "7 days, 3 days & on expiry day", priority: "Standard" },
  { event: "Challenge deadline", timing: "24 hours before deadline", priority: "Standard" },
  { event: "Waitlist promotion (2h offer)", timing: "Immediate (bypasses quiet hours)", priority: "Time-sensitive" },
  { event: "Coach feedback & rewards", timing: "Immediate (respects quiet hours)", priority: "Standard" },
  { event: "Account & transfer security", timing: "Immediate (bypasses quiet hours)", priority: "Critical Security" },
] as const;

export default async function NotificationsPage() {
  const session = await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  const [notifsRes, prefsRes] = await Promise.all([
    supabase
      .from("notifications")
      .select("id, title, body, priority, status, notification_type, created_at, read_at")
      .order("created_at", { ascending: false })
      .limit(50),
    supabase
      .from("notification_preferences")
      .select(
        "promotional_enabled, session_event_reminders_enabled, wellness_reminders_enabled, challenge_reward_enabled, quiet_hours_enabled, quiet_hours_start, quiet_hours_end",
      )
      .eq("user_id", session.userId)
      .maybeSingle(),
  ]);

  const notifications = notifsRes.data ?? [];
  const preferences = prefsRes.data ?? {
    promotional_enabled: false,
    session_event_reminders_enabled: true,
    wellness_reminders_enabled: true,
    challenge_reward_enabled: true,
    quiet_hours_enabled: true,
    quiet_hours_start: "21:00",
    quiet_hours_end: "08:00",
  };

  return (
    <div className="mx-auto max-w-5xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Notifications &amp; Dispatch Policy
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          OD-13: Firebase Cloud Messaging push + persistent in-app notification centre. SMS, WhatsApp Business, and email remain out of M5 scope behind future adapter interfaces.
        </p>
      </div>

      <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
        <h2 className="border-b border-parivartan-border px-5 py-3 text-sm font-semibold text-parivartan-charcoal">
          Schedule &amp; Quiet-Hour Catalogue
        </h2>
        <div className="overflow-x-auto">
          <table className="w-full text-left text-sm">
            <thead className="border-b border-parivartan-border bg-parivartan-surface text-xs uppercase tracking-wider text-parivartan-muted">
              <tr>
                <th className="px-5 py-3">Notification Event</th>
                <th className="px-5 py-3">Schedule</th>
                <th className="px-5 py-3">Priority</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-parivartan-border">
              {SCHEDULE_POLICY.map((row) => (
                <tr key={row.event}>
                  <td className="px-5 py-3 font-medium text-parivartan-charcoal">{row.event}</td>
                  <td className="px-5 py-3 text-parivartan-muted">{row.timing}</td>
                  <td className="px-5 py-3 text-xs font-medium text-parivartan-forest">
                    {row.priority}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>

      <section className="rounded-2xl border border-parivartan-border bg-white p-5 shadow-sm">
        <h2 className="mb-3 text-sm font-semibold text-parivartan-charcoal">
          My Notification Preferences
        </h2>
        <NotificationPreferencesForm userId={session.userId} initial={preferences} />
      </section>

      <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
        <h2 className="border-b border-parivartan-border px-5 py-3 text-sm font-semibold text-parivartan-charcoal">
          My In-App Inbox
        </h2>
        {notifications.length === 0 ? (
          <p className="p-5 text-sm text-parivartan-muted">No notifications yet.</p>
        ) : (
          <ul className="divide-y divide-parivartan-border">
            {notifications.map((n) => (
              <li key={n.id} className="flex flex-wrap items-start justify-between gap-3 px-5 py-4">
                <div className="min-w-0 flex-1">
                  <div className="flex items-center gap-2">
                    <p className="font-medium text-parivartan-charcoal">{n.title}</p>
                    {n.priority === "critical_security" ? (
                      <span className="rounded-full bg-red-50 px-2 py-0.5 text-xs font-medium text-red-700">
                        Security
                      </span>
                    ) : null}
                  </div>
                  <p className="mt-0.5 text-sm text-parivartan-muted">{n.body}</p>
                  <p className="mt-1 text-xs text-parivartan-muted">
                    {new Date(n.created_at).toLocaleString("en-IN")}
                  </p>
                </div>
                {n.status !== "read" ? (
                  <MarkNotificationReadButton notificationId={n.id} />
                ) : (
                  <span className="text-xs text-parivartan-muted">Read</span>
                )}
              </li>
            ))}
          </ul>
        )}
      </section>
    </div>
  );
}
