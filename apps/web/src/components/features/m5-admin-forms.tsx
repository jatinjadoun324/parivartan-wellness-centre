"use client";

import { useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import type { Database } from "@/types/database";

type TransferStatus = Database["public"]["Enums"]["transfer_status"];

export interface SimpleOption {
  id: string;
  label: string;
}

export function RequestTransferForm({
  customers,
  branches,
}: {
  customers: readonly SimpleOption[];
  branches: readonly SimpleOption[];
}) {
  const router = useRouter();
  const [customerId, setCustomerId] = useState(customers[0]?.id ?? "");
  const [toBranchId, setToBranchId] = useState(branches[0]?.id ?? "");
  const [reason, setReason] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError(null);
    setSuccess(null);
    if (!customerId || !toBranchId || !reason.trim()) {
      setError("Customer, destination branch, and reason are required.");
      return;
    }

    setBusy(true);
    try {
      const supabase = createSupabaseBrowserClient();
      const { error: rpcError } = await supabase.rpc("rpc_request_branch_transfer", {
        p_customer_id: customerId,
        p_to_branch_id: toBranchId,
        p_reason: reason.trim(),
      });
      if (rpcError) {
        setError(rpcError.message);
        return;
      }
      setReason("");
      setSuccess("Transfer request submitted (historical branch attribution stays intact).");
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={handleSubmit} className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
      <select
        aria-label="Customer"
        value={customerId}
        onChange={(e) => setCustomerId(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      >
        {customers.length === 0 ? <option value="">No customers</option> : null}
        {customers.map((c) => (
          <option key={c.id} value={c.id}>
            {c.label}
          </option>
        ))}
      </select>
      <select
        aria-label="Destination branch"
        value={toBranchId}
        onChange={(e) => setToBranchId(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      >
        {branches.map((b) => (
          <option key={b.id} value={b.id}>
            {b.label}
          </option>
        ))}
      </select>
      <input
        required
        placeholder="Mandatory transfer reason"
        value={reason}
        onChange={(e) => setReason(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <button
        type="submit"
        disabled={busy || customers.length === 0}
        className="rounded-lg bg-parivartan-forest px-4 py-2 text-sm font-medium text-white hover:bg-parivartan-charcoal disabled:opacity-60"
      >
        {busy ? "Submitting…" : "Initiate Transfer"}
      </button>
      <p className="text-xs text-parivartan-muted sm:col-span-2 lg:col-span-4">
        OD-05 Option 1: Source review → destination accept → org admin approval (owner override audited). Historical transactions never move between branches, old coach access ends on effective date, and transfers never grant cross-branch booking.
      </p>
      {error ? (
        <p role="alert" className="text-sm text-red-700 sm:col-span-2 lg:col-span-4">
          {error}
        </p>
      ) : null}
      {success ? (
        <p className="text-sm text-parivartan-forest sm:col-span-2 lg:col-span-4">
          {success}
        </p>
      ) : null}
    </form>
  );
}

export function BranchTransferActions({
  transferId,
  status,
  fromBranchId,
  toBranchId,
  isOrgLevel,
  isOrgOwner,
  assignedBranchIds,
}: {
  transferId: string;
  status: TransferStatus;
  fromBranchId: string;
  toBranchId: string;
  isOrgLevel: boolean;
  isOrgOwner: boolean;
  assignedBranchIds: readonly string[];
}) {
  const router = useRouter();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const canSourceReview =
    status === "requested" && (isOrgLevel || assignedBranchIds.includes(fromBranchId));
  const canDestAccept =
    status === "source_reviewed" && (isOrgLevel || assignedBranchIds.includes(toBranchId));
  const canFinalApprove = status === "destination_accepted" && isOrgLevel;
  const canExecute = status === "approved" && isOrgLevel;
  const isClosed =
    status === "completed" || status === "rejected" || status === "cancelled";
  const canOwnerOverride = isOrgOwner && !isClosed && status !== "approved";
  const canReject =
    !isClosed &&
    (isOrgLevel ||
      assignedBranchIds.includes(fromBranchId) ||
      assignedBranchIds.includes(toBranchId));

  async function advance(
    action: "source_review" | "destination_accept" | "final_approve" | "owner_override" | "reject",
  ) {
    let notes: string | undefined;
    if (action === "owner_override") {
      const promptValue = window.prompt(
        "Mandatory reason for Organization Owner override (logged to ownership audit trail):",
      );
      if (!promptValue || !promptValue.trim()) return;
      notes = promptValue.trim();
    } else if (action === "reject") {
      const promptValue = window.prompt("Optional note for rejecting this transfer:");
      if (promptValue === null) return;
      notes = promptValue.trim() || undefined;
    }

    setError(null);
    setBusy(true);
    try {
      const supabase = createSupabaseBrowserClient();
      const { error: rpcError } = await supabase.rpc("rpc_advance_branch_transfer", {
        p_transfer_id: transferId,
        p_action: action,
        p_effective_at:
          action === "final_approve" || action === "owner_override"
            ? new Date().toISOString()
            : undefined,
        p_notes: notes,
      });
      if (rpcError) {
        setError(rpcError.message);
        return;
      }
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  async function executeTransfer() {
    setError(null);
    setBusy(true);
    try {
      const supabase = createSupabaseBrowserClient();
      const { error: fnError } = await supabase.functions.invoke("branch-transfer-process", {
        body: { transfer_id: transferId },
      });
      if (fnError) {
        setError(fnError.message);
        return;
      }
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="space-y-1">
      <div className="flex flex-wrap gap-1.5">
        {canSourceReview ? (
          <button
            type="button"
            disabled={busy}
            onClick={() => advance("source_review")}
            className="rounded bg-parivartan-forest px-2.5 py-1 text-xs font-medium text-white disabled:opacity-50"
          >
            Source Review
          </button>
        ) : null}
        {canDestAccept ? (
          <button
            type="button"
            disabled={busy}
            onClick={() => advance("destination_accept")}
            className="rounded bg-parivartan-forest px-2.5 py-1 text-xs font-medium text-white disabled:opacity-50"
          >
            Accept Transfer
          </button>
        ) : null}
        {canFinalApprove ? (
          <button
            type="button"
            disabled={busy}
            onClick={() => advance("final_approve")}
            className="rounded bg-parivartan-forest px-2.5 py-1 text-xs font-medium text-white disabled:opacity-50"
          >
            Final Approve
          </button>
        ) : null}
        {canExecute ? (
          <button
            type="button"
            disabled={busy}
            onClick={executeTransfer}
            className="rounded bg-parivartan-orange px-2.5 py-1 text-xs font-medium text-white disabled:opacity-50"
          >
            Execute Now
          </button>
        ) : null}
        {canOwnerOverride ? (
          <button
            type="button"
            disabled={busy}
            onClick={() => advance("owner_override")}
            className="rounded border border-parivartan-orange px-2.5 py-1 text-xs font-medium text-parivartan-orange hover:bg-parivartan-orange-light disabled:opacity-50"
          >
            Owner Override
          </button>
        ) : null}
        {canReject ? (
          <button
            type="button"
            disabled={busy}
            onClick={() => advance("reject")}
            className="rounded border border-red-200 px-2.5 py-1 text-xs font-medium text-red-700 hover:bg-red-50 disabled:opacity-50"
          >
            Reject
          </button>
        ) : null}
      </div>
      {error ? (
        <p role="alert" className="text-xs text-red-700">
          {error}
        </p>
      ) : null}
    </div>
  );
}

export function PointAdjustmentForm({
  customers,
  orgAdminMaxAdjustment,
}: {
  customers: readonly SimpleOption[];
  orgAdminMaxAdjustment: number;
}) {
  const router = useRouter();
  const [customerId, setCustomerId] = useState(customers[0]?.id ?? "");
  const [delta, setDelta] = useState("25");
  const [reason, setReason] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError(null);
    setSuccess(null);
    const parsedDelta = Number.parseInt(delta, 10);
    if (!customerId || Number.isNaN(parsedDelta) || parsedDelta === 0 || !reason.trim()) {
      setError("Select a customer, provide a non-zero integer delta, and enter a mandatory reason.");
      return;
    }

    setBusy(true);
    try {
      const supabase = createSupabaseBrowserClient();
      const { error: rpcError } = await supabase.rpc("rpc_request_point_adjustment", {
        p_customer_id: customerId,
        p_points_delta: parsedDelta,
        p_reason: reason.trim(),
      });
      if (rpcError) {
        setError(rpcError.message);
        return;
      }
      setReason("");
      setSuccess("Adjustment request queued for append-only ledger approval.");
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={handleSubmit} className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
      <select
        aria-label="Customer for point adjustment"
        value={customerId}
        onChange={(e) => setCustomerId(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      >
        {customers.length === 0 ? <option value="">No customers</option> : null}
        {customers.map((c) => (
          <option key={c.id} value={c.id}>
            {c.label}
          </option>
        ))}
      </select>
      <input
        required
        type="number"
        step="1"
        aria-label="Points delta"
        placeholder="Delta (e.g. 25 or -25)"
        value={delta}
        onChange={(e) => setDelta(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <input
        required
        placeholder="Mandatory adjustment reason"
        value={reason}
        onChange={(e) => setReason(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <button
        type="submit"
        disabled={busy || customers.length === 0}
        className="rounded-lg bg-parivartan-forest px-4 py-2 text-sm font-medium text-white hover:bg-parivartan-charcoal disabled:opacity-60"
      >
        {busy ? "Submitting…" : "Request Adjustment"}
      </button>
      <p className="text-xs text-parivartan-muted sm:col-span-2 lg:col-span-4">
        OD-10: Balances are derived from the append-only ledger (never overwritten). Org Admins may approve up to ±{orgAdminMaxAdjustment} pts; larger adjustments require Organization Owner approval. Never award points for food photos, weight loss, calorie restriction, body measurements, or extreme exercise.
      </p>
      {error ? (
        <p role="alert" className="text-sm text-red-700 sm:col-span-2 lg:col-span-4">
          {error}
        </p>
      ) : null}
      {success ? (
        <p className="text-sm text-parivartan-forest sm:col-span-2 lg:col-span-4">
          {success}
        </p>
      ) : null}
    </form>
  );
}

export function DecideAdjustmentButtons({
  requestId,
  pointsDelta,
  orgAdminMaxAdjustment,
  isOrgOwner,
}: {
  requestId: string;
  pointsDelta: number;
  orgAdminMaxAdjustment: number;
  isOrgOwner: boolean;
}) {
  const router = useRouter();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const needsOwner = Math.abs(pointsDelta) > orgAdminMaxAdjustment && !isOrgOwner;

  async function decide(approve: boolean) {
    setError(null);
    setBusy(true);
    try {
      const supabase = createSupabaseBrowserClient();
      const { error: rpcError } = await supabase.rpc("rpc_decide_point_adjustment", {
        p_request_id: requestId,
        p_approve: approve,
        p_notes: approve ? "Approved via web dashboard" : "Rejected via web dashboard",
      });
      if (rpcError) {
        setError(rpcError.message);
        return;
      }
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="space-y-1">
      <div className="flex flex-wrap items-center gap-2">
        {needsOwner ? (
          <span className="text-xs font-medium text-parivartan-orange">
            Owner approval required (&gt;±{orgAdminMaxAdjustment})
          </span>
        ) : (
          <button
            type="button"
            disabled={busy}
            onClick={() => decide(true)}
            className="rounded bg-parivartan-forest px-2.5 py-1 text-xs font-medium text-white disabled:opacity-50"
          >
            Approve
          </button>
        )}
        <button
          type="button"
          disabled={busy}
          onClick={() => decide(false)}
          className="rounded border border-parivartan-border px-2.5 py-1 text-xs font-medium text-parivartan-charcoal disabled:opacity-50"
        >
          Reject
        </button>
      </div>
      {error ? (
        <p role="alert" className="text-xs text-red-700">
          {error}
        </p>
      ) : null}
    </div>
  );
}

export function MarkNotificationReadButton({ notificationId }: { notificationId: string }) {
  const router = useRouter();
  const [busy, setBusy] = useState(false);

  async function handleMarkRead() {
    setBusy(true);
    try {
      const supabase = createSupabaseBrowserClient();
      await supabase
        .from("notifications")
        .update({ status: "read", read_at: new Date().toISOString() })
        .eq("id", notificationId);
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <button
      type="button"
      disabled={busy}
      onClick={handleMarkRead}
      className="rounded border border-parivartan-border px-2.5 py-1 text-xs font-medium text-parivartan-charcoal hover:bg-parivartan-surface disabled:opacity-50"
    >
      {busy ? "Saving…" : "Mark Read"}
    </button>
  );
}

export function NotificationPreferencesForm({
  userId,
  initial,
}: {
  userId: string;
  initial: {
    promotional_enabled: boolean;
    session_event_reminders_enabled: boolean;
    wellness_reminders_enabled: boolean;
    challenge_reward_enabled: boolean;
    quiet_hours_enabled: boolean;
    quiet_hours_start: string;
    quiet_hours_end: string;
  };
}) {
  const router = useRouter();
  const [prefs, setPrefs] = useState(initial);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  async function handleSave(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setBusy(true);
    setMessage(null);
    setError(null);
    try {
      const supabase = createSupabaseBrowserClient();
      const { error: upsertError } = await supabase.from("notification_preferences").upsert({
        user_id: userId,
        ...prefs,
      });
      if (upsertError) {
        setError(upsertError.message);
        return;
      }
      setMessage("Notification preferences saved.");
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={handleSave} className="space-y-4">
      <div className="grid gap-3 sm:grid-cols-2">
        <label className="flex items-center gap-2 text-sm text-parivartan-charcoal">
          <input
            type="checkbox"
            checked={prefs.session_event_reminders_enabled}
            onChange={(e) =>
              setPrefs({ ...prefs, session_event_reminders_enabled: e.target.checked })
            }
          />
          <span>Session &amp; event reminders</span>
        </label>
        <label className="flex items-center gap-2 text-sm text-parivartan-charcoal">
          <input
            type="checkbox"
            checked={prefs.wellness_reminders_enabled}
            onChange={(e) => setPrefs({ ...prefs, wellness_reminders_enabled: e.target.checked })}
          />
          <span>Wellness reminders</span>
        </label>
        <label className="flex items-center gap-2 text-sm text-parivartan-charcoal">
          <input
            type="checkbox"
            checked={prefs.challenge_reward_enabled}
            onChange={(e) => setPrefs({ ...prefs, challenge_reward_enabled: e.target.checked })}
          />
          <span>Challenges &amp; rewards</span>
        </label>
        <label className="flex items-center gap-2 text-sm text-parivartan-charcoal">
          <input
            type="checkbox"
            checked={prefs.promotional_enabled}
            onChange={(e) => setPrefs({ ...prefs, promotional_enabled: e.target.checked })}
          />
          <span>Promotional announcements</span>
        </label>
      </div>

      <div className="flex flex-wrap items-center gap-4 border-t border-parivartan-border pt-3 text-sm">
        <label className="flex items-center gap-2">
          <input
            type="checkbox"
            checked={prefs.quiet_hours_enabled}
            onChange={(e) => setPrefs({ ...prefs, quiet_hours_enabled: e.target.checked })}
          />
          <span>Quiet hours</span>
        </label>
        <input
          type="time"
          aria-label="Quiet hours start"
          value={prefs.quiet_hours_start.slice(0, 5)}
          onChange={(e) => setPrefs({ ...prefs, quiet_hours_start: e.target.value })}
          className="rounded-lg border border-parivartan-border px-2.5 py-1.5 text-sm"
        />
        <span className="text-parivartan-muted">to</span>
        <input
          type="time"
          aria-label="Quiet hours end"
          value={prefs.quiet_hours_end.slice(0, 5)}
          onChange={(e) => setPrefs({ ...prefs, quiet_hours_end: e.target.value })}
          className="rounded-lg border border-parivartan-border px-2.5 py-1.5 text-sm"
        />
        <button
          type="submit"
          disabled={busy}
          className="ml-auto rounded-lg bg-parivartan-forest px-4 py-2 text-sm font-medium text-white hover:bg-parivartan-charcoal disabled:opacity-60"
        >
          {busy ? "Saving…" : "Save Preferences"}
        </button>
      </div>

      <p className="text-xs text-parivartan-muted">
        Default quiet hours: 21:00–08:00 local time. Critical account-security alerts and time-sensitive 2-hour waitlist offers bypass quiet hours.
      </p>
      {error ? (
        <p role="alert" className="text-sm text-red-700">
          {error}
        </p>
      ) : null}
      {message ? <p className="text-sm text-parivartan-forest">{message}</p> : null}
    </form>
  );
}
