"use client";

import { useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { invokeEdgeFunction } from "@/lib/api/edge-functions";

export interface FreezeOption {
  id: string;
  branchId: string;
  label: string;
  remainingDays: number;
}

export interface FreezeMembershipFormProps {
  memberships: readonly FreezeOption[];
}

export function FreezeMembershipForm({ memberships }: FreezeMembershipFormProps) {
  const router = useRouter();
  const [membershipId, setMembershipId] = useState(memberships[0]?.id ?? "");
  const selected = memberships.find((m) => m.id === membershipId);
  const [days, setDays] = useState("7");
  const [reason, setReason] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  if (memberships.length === 0) {
    return (
      <p className="text-sm text-parivartan-muted">
        No active memberships eligible for freeze.
      </p>
    );
  }

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!selected) return;

    const parsedDays = Number.parseInt(days, 10);
    if (!Number.isFinite(parsedDays) || parsedDays <= 0 || parsedDays > selected.remainingDays) {
      setError(`Enter between 1 and ${selected.remainingDays} days.`);
      return;
    }

    setError(null);
    setSuccess(null);
    setBusy(true);

    try {
      const { error: fnError } = await invokeEdgeFunction(
        "membership-freeze-manage",
        {
          branch_id: selected.branchId,
          membership_id: selected.id,
          days: parsedDays,
          reason: reason.trim(),
        },
      );

      if (fnError) {
        setError(fnError);
        return;
      }

      setReason("");
      setSuccess(`Membership frozen for ${parsedDays} days and expiry extended.`);
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={handleSubmit} className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
      <select
        aria-label="Membership to freeze"
        value={membershipId}
        onChange={(e) => setMembershipId(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      >
        {memberships.map((m) => (
          <option key={m.id} value={m.id}>
            {m.label} ({m.remainingDays}d left)
          </option>
        ))}
      </select>
      <input
        aria-label="Freeze days"
        type="number"
        min="1"
        max={selected?.remainingDays ?? 30}
        required
        value={days}
        onChange={(e) => setDays(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <input
        aria-label="Freeze reason"
        required
        placeholder="Approval reason"
        value={reason}
        onChange={(e) => setReason(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <button
        type="submit"
        disabled={busy || (selected?.remainingDays ?? 0) <= 0}
        className="rounded-lg bg-parivartan-orange px-4 py-2 text-sm font-medium text-white hover:bg-parivartan-charcoal disabled:opacity-60"
      >
        {busy ? "Freezing…" : "Approve Freeze"}
      </button>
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
