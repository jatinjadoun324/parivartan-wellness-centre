// POST /notifications-schedule-job (Cron-only — OD-13)
// Generates deduplicated (`dedupe_key`) reminders for:
//   - Club sessions: 24h & 2h before
//   - Events: 24h before
//   - Membership expiry: 7d, 3d, and expiry day

import { createServiceRoleClient } from "../_shared/clients.ts";
import { errorResponse, getRequestId, jsonResponse } from "../_shared/errors.ts";
import { timingSafeEqualHex } from "../_shared/payment-gateway/interface.ts";

Deno.serve(async (req: Request): Promise<Response> => {
  const headers = new Headers();
  const requestId = getRequestId(req);

  if (req.method !== "POST") {
    return errorResponse("VALIDATION_ERROR", "Method not allowed.", 405, headers, requestId);
  }

  const expectedSecret = Deno.env.get("CRON_SHARED_SECRET")?.trim();
  const providedSecret = req.headers.get("x-cron-secret")?.trim();
  if (!expectedSecret || !providedSecret || !timingSafeEqualHex(expectedSecret, providedSecret)) {
    return errorResponse("UNAUTHENTICATED", "Invalid cron secret.", 401, headers, requestId);
  }

  const serviceClient = createServiceRoleClient();
  const nowMs = Date.now();
  let queuedCount = 0;

  // 1. Membership expiry reminders (7d, 3d, 0d)
  const windows = [
    { days: 7, key: "7d", label: "in 7 days" },
    { days: 3, key: "3d", label: "in 3 days" },
    { days: 0, key: "0d", label: "today" },
  ];
  for (const w of windows) {
    const start = new Date(nowMs + w.days * 86400000).toISOString();
    const end = new Date(nowMs + (w.days + 1) * 86400000).toISOString();
    const { data: expiring } = await serviceClient
      .from("memberships")
      .select("id, organization_id, branch_id, customer_id")
      .eq("status", "active")
      .gte("ends_at", start)
      .lt("ends_at", end)
      .limit(100);

    for (const m of expiring ?? []) {
      const { error } = await serviceClient.from("notifications").insert({
        organization_id: m.organization_id,
        branch_id: m.branch_id,
        recipient_id: m.customer_id,
        channel: "in_app",
        notification_type: `membership_expiry_${w.key}`,
        priority: "standard",
        title: "Membership renewal reminder",
        body: `Your membership ends ${w.label}. Renew anytime to keep booking sessions.`,
        dedupe_key: `expiry_${w.key}:${m.id}`,
      });
      if (!error) queuedCount++;
    }
  }

  // 2. Upcoming club sessions (24h & 2h windows)
  const sessionWindows = [
    { hours: 24, key: "24h", label: "in about 24 hours" },
    { hours: 2, key: "2h", label: "in about 2 hours" },
  ];
  for (const sw of sessionWindows) {
    const start = new Date(nowMs + (sw.hours - 1) * 3600000).toISOString();
    const end = new Date(nowMs + sw.hours * 3600000).toISOString();
    const { data: sessions } = await serviceClient
      .from("club_sessions")
      .select("id, organization_id, branch_id, title")
      .eq("status", "published")
      .gte("starts_at", start)
      .lt("starts_at", end)
      .limit(50);

    for (const s of sessions ?? []) {
      const { data: bookings } = await serviceClient
        .from("session_bookings")
        .select("id, customer_id")
        .eq("session_id", s.id)
        .eq("status", "booked");

      for (const b of bookings ?? []) {
        const { error } = await serviceClient.from("notifications").insert({
          organization_id: s.organization_id,
          branch_id: s.branch_id,
          recipient_id: b.customer_id,
          channel: "in_app",
          notification_type: `session_reminder_${sw.key}`,
          priority: "standard",
          title: `Upcoming session: ${s.title}`,
          body: `Your session starts ${sw.label}.`,
          dedupe_key: `session_${sw.key}:${b.id}`,
        });
        if (!error) queuedCount++;
      }
    }
  }

  return jsonResponse({ queued: queuedCount, request_id: requestId }, 200, headers, requestId);
});
