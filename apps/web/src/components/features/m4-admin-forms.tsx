"use client";

import { useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";

export interface BranchOption {
  id: string;
  name: string;
  code: string;
}

export function CreateSessionForm({
  organizationId,
  userId,
  branches,
  defaultBranchId,
}: {
  organizationId: string;
  userId: string;
  branches: readonly BranchOption[];
  defaultBranchId: string | null;
}) {
  const router = useRouter();
  const [title, setTitle] = useState("");
  const [branchId, setBranchId] = useState(
    defaultBranchId ?? branches[0]?.id ?? "",
  );
  const [startsAt, setStartsAt] = useState("");
  const [durationMins, setDurationMins] = useState("60");
  const [capacity, setCapacity] = useState("15");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError(null);
    setSuccess(null);
    const startMs = Date.parse(startsAt);
    const mins = Number.parseInt(durationMins, 10);
    const cap = Number.parseInt(capacity, 10);

    if (Number.isNaN(startMs) || mins <= 0 || cap <= 0) {
      setError("Provide a valid start time, duration, and positive capacity.");
      return;
    }

    setBusy(true);
    try {
      const supabase = createSupabaseBrowserClient();
      const { error: insertError } = await supabase.from("club_sessions").insert({
        organization_id: organizationId,
        branch_id: branchId,
        title: title.trim(),
        starts_at: new Date(startMs).toISOString(),
        ends_at: new Date(startMs + mins * 60000).toISOString(),
        capacity: cap,
        cancellation_cutoff_hours: 6,
        status: "published",
        created_by: userId,
      });
      if (insertError) {
        setError(insertError.message);
        return;
      }
      setTitle("");
      setSuccess("Session published (6h cancel cutoff, FIFO waitlist w/ 2h offer).");
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={handleSubmit} className="grid gap-3 sm:grid-cols-2 lg:grid-cols-5">
      <input
        required
        placeholder="Session title"
        value={title}
        onChange={(e) => setTitle(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <select
        aria-label="Session branch"
        value={branchId}
        onChange={(e) => setBranchId(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      >
        {branches.map((b) => (
          <option key={b.id} value={b.id}>
            {b.name} ({b.code})
          </option>
        ))}
      </select>
      <input
        required
        type="datetime-local"
        aria-label="Start time"
        value={startsAt}
        onChange={(e) => setStartsAt(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <div className="flex gap-2">
        <input
          required
          type="number"
          min="1"
          aria-label="Duration minutes"
          placeholder="Mins"
          value={durationMins}
          onChange={(e) => setDurationMins(e.target.value)}
          className="w-1/2 rounded-lg border border-parivartan-border bg-white px-2 py-2 text-sm"
        />
        <input
          required
          type="number"
          min="1"
          aria-label="Capacity"
          placeholder="Cap"
          value={capacity}
          onChange={(e) => setCapacity(e.target.value)}
          className="w-1/2 rounded-lg border border-parivartan-border bg-white px-2 py-2 text-sm"
        />
      </div>
      <button
        type="submit"
        disabled={busy}
        className="rounded-lg bg-parivartan-forest px-4 py-2 text-sm font-medium text-white hover:bg-parivartan-charcoal disabled:opacity-60"
      >
        {busy ? "Publishing…" : "Publish Session"}
      </button>
      <p className="text-xs text-parivartan-muted sm:col-span-2 lg:col-span-5">
        OD-12 enforced: active membership required (grace blocked), max 3 upcoming confirmed bookings, 6-hour cancellation cutoff, FIFO waitlist with 2-hour offer expiry.
      </p>
      {error ? (
        <p role="alert" className="text-sm text-red-700 sm:col-span-2 lg:col-span-5">
          {error}
        </p>
      ) : null}
      {success ? (
        <p className="text-sm text-parivartan-forest sm:col-span-2 lg:col-span-5">
          {success}
        </p>
      ) : null}
    </form>
  );
}

export function CreateEventForm({
  organizationId,
  userId,
  allowOrgWide,
  branches,
  defaultBranchId,
}: {
  organizationId: string;
  userId: string;
  allowOrgWide: boolean;
  branches: readonly BranchOption[];
  defaultBranchId: string | null;
}) {
  const router = useRouter();
  const [title, setTitle] = useState("");
  const [scope, setScope] = useState<string>(
    allowOrgWide ? "ORG" : (defaultBranchId ?? branches[0]?.id ?? ""),
  );
  const [startsAt, setStartsAt] = useState("");
  const [capacity, setCapacity] = useState("100");
  const [isPaid, setIsPaid] = useState(false);
  const [bibsEnabled, setBibsEnabled] = useState(false);
  const [bibPrefix, setBibPrefix] = useState("PAR-");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError(null);
    setSuccess(null);
    const startMs = Date.parse(startsAt);
    if (Number.isNaN(startMs)) {
      setError("Please select a valid event start date/time.");
      return;
    }

    setBusy(true);
    try {
      const supabase = createSupabaseBrowserClient();
      const { error: insertError } = await supabase.from("events").insert({
        organization_id: organizationId,
        branch_id: scope === "ORG" ? null : scope,
        event_type: "marathon",
        title: title.trim(),
        starts_at: new Date(startMs).toISOString(),
        ends_at: new Date(startMs + 3 * 3600000).toISOString(),
        cancellation_cutoff_hours: 48,
        capacity: Number.parseInt(capacity, 10) || null,
        is_paid: isPaid,
        currency: "INR",
        bib_numbers_enabled: bibsEnabled,
        bib_prefix: bibsEnabled ? bibPrefix.trim() : null,
        status: "published",
        created_by: userId,
      });
      if (insertError) {
        setError(insertError.message);
        return;
      }
      setTitle("");
      setSuccess("Event published.");
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={handleSubmit} className="grid gap-3 sm:grid-cols-2 lg:grid-cols-5">
      <input
        required
        placeholder="Event or marathon title"
        value={title}
        onChange={(e) => setTitle(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <select
        aria-label="Event scope"
        value={scope}
        onChange={(e) => setScope(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      >
        {allowOrgWide ? <option value="ORG">Organization-wide</option> : null}
        {branches.map((b) => (
          <option key={b.id} value={b.id}>
            {b.name} ({b.code})
          </option>
        ))}
      </select>
      <input
        required
        type="datetime-local"
        aria-label="Event start"
        value={startsAt}
        onChange={(e) => setStartsAt(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <input
        type="number"
        min="1"
        placeholder="Capacity"
        value={capacity}
        onChange={(e) => setCapacity(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <button
        type="submit"
        disabled={busy}
        className="rounded-lg bg-parivartan-forest px-4 py-2 text-sm font-medium text-white hover:bg-parivartan-charcoal disabled:opacity-60"
      >
        {busy ? "Publishing…" : "Publish Event"}
      </button>
      <div className="flex flex-wrap items-center gap-4 text-xs text-parivartan-muted sm:col-span-2 lg:col-span-5">
        <label className="inline-flex items-center gap-2">
          <input type="checkbox" checked={isPaid} onChange={(e) => setIsPaid(e.target.checked)} />
          <span>Paid INR event (Razorpay)</span>
        </label>
        <label className="inline-flex items-center gap-2">
          <input
            type="checkbox"
            checked={bibsEnabled}
            onChange={(e) => setBibsEnabled(e.target.checked)}
          />
          <span>Assign unique bib numbers</span>
        </label>
        {bibsEnabled ? (
          <input
            value={bibPrefix}
            onChange={(e) => setBibPrefix(e.target.value)}
            placeholder="Prefix (e.g. 10K-)"
            className="w-28 rounded border border-parivartan-border px-2 py-1 text-xs"
          />
        ) : null}
        <span className="font-medium text-parivartan-orange">
          48h cancellation cutoff • Non-refundable (OD-03 Option A)
        </span>
      </div>
      {error ? (
        <p role="alert" className="text-sm text-red-700 sm:col-span-2 lg:col-span-5">
          {error}
        </p>
      ) : null}
      {success ? (
        <p className="text-sm text-parivartan-forest sm:col-span-2 lg:col-span-5">
          {success}
        </p>
      ) : null}
    </form>
  );
}

export function CancelEventButton({ eventId }: { eventId: string }) {
  const router = useRouter();
  const [busy, setBusy] = useState(false);

  async function handleCancel() {
    const reason = window.prompt(
      "Reason for cancelling this event (all registered participants will be notified; no refunds per OD-03 Option A):",
    );
    if (!reason || !reason.trim()) return;
    setBusy(true);
    try {
      const supabase = createSupabaseBrowserClient();
      await supabase.rpc("rpc_cancel_event_by_organizer", {
        p_event_id: eventId,
        p_reason: reason.trim(),
      });
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <button
      type="button"
      disabled={busy}
      onClick={handleCancel}
      className="rounded-lg border border-red-200 px-2.5 py-1 text-xs font-medium text-red-700 hover:bg-red-50 disabled:opacity-50"
    >
      {busy ? "Cancelling…" : "Cancel Event"}
    </button>
  );
}

export function DecideCancellationButtons({ requestId }: { requestId: string }) {
  const router = useRouter();
  const [busy, setBusy] = useState(false);

  async function decide(approve: boolean) {
    setBusy(true);
    try {
      const supabase = createSupabaseBrowserClient();
      await supabase.rpc("rpc_decide_event_cancellation", {
        p_request_id: requestId,
        p_approve: approve,
        p_notes: approve ? "Approved by organizer (OD-03 no refund)" : "Declined by organizer",
      });
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="flex gap-2">
      <button
        type="button"
        disabled={busy}
        onClick={() => decide(true)}
        className="rounded bg-parivartan-forest px-2.5 py-1 text-xs font-medium text-white disabled:opacity-50"
      >
        Approve
      </button>
      <button
        type="button"
        disabled={busy}
        onClick={() => decide(false)}
        className="rounded border border-parivartan-border px-2.5 py-1 text-xs font-medium text-parivartan-charcoal disabled:opacity-50"
      >
        Decline
      </button>
    </div>
  );
}

export function CreateContentItemForm({
  organizationId,
  userId,
}: {
  organizationId: string;
  userId: string;
}) {
  const router = useRouter();
  const [kind, setKind] = useState<"exercise" | "recipe">("exercise");
  const [title, setTitle] = useState("");
  const [summary, setSummary] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError(null);
    const trimmed = title.trim();
    const slug = trimmed
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, "-")
      .replace(/(^-|-$)/g, "");
    if (!slug) {
      setError("Title is required.");
      return;
    }

    setBusy(true);
    try {
      const supabase = createSupabaseBrowserClient();
      const { error: insertError } =
        kind === "exercise"
          ? await supabase.from("exercise_library_items").insert({
              organization_id: organizationId,
              branch_id: null,
              category: "yoga",
              title: trimmed,
              slug,
              summary: summary.trim() || null,
              instructions: summary.trim() || trimmed,
              status: "published",
              created_by: userId,
              published_at: new Date().toISOString(),
            })
          : await supabase.from("healthy_recipes").insert({
              organization_id: organizationId,
              branch_id: null,
              title: trimmed,
              slug,
              summary: summary.trim() || null,
              status: "published",
              created_by: userId,
              published_at: new Date().toISOString(),
            });

      if (insertError) {
        setError(insertError.message);
        return;
      }
      setTitle("");
      setSummary("");
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={handleSubmit} className="grid gap-3 sm:grid-cols-4">
      <select
        aria-label="Content type"
        value={kind}
        onChange={(e) => setKind(e.target.value as "exercise" | "recipe")}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      >
        <option value="exercise">Exercise / Yoga</option>
        <option value="recipe">Healthy Recipe</option>
      </select>
      <input
        required
        placeholder="Title"
        value={title}
        onChange={(e) => setTitle(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <input
        placeholder="Short summary / instructions"
        value={summary}
        onChange={(e) => setSummary(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <button
        type="submit"
        disabled={busy}
        className="rounded-lg bg-parivartan-forest px-4 py-2 text-sm font-medium text-white hover:bg-parivartan-charcoal disabled:opacity-60"
      >
        {busy ? "Publishing…" : "Publish"}
      </button>
      {error ? (
        <p role="alert" className="text-sm text-red-700 sm:col-span-4">
          {error}
        </p>
      ) : null}
    </form>
  );
}
