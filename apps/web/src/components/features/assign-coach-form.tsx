"use client";

import { useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { invokeEdgeFunction } from "@/lib/api/edge-functions";

export interface PersonOption {
  id: string;
  fullName: string;
  branchId: string;
}

export interface AssignCoachFormProps {
  customers: readonly PersonOption[];
  coaches: readonly PersonOption[];
}

export function AssignCoachForm({ customers, coaches }: AssignCoachFormProps) {
  const router = useRouter();
  const [customerId, setCustomerId] = useState(customers[0]?.id ?? "");
  const selectedCustomer = customers.find((c) => c.id === customerId);
  const matchingCoaches = selectedCustomer
    ? coaches.filter((coach) => coach.branchId === selectedCustomer.branchId)
    : [];

  const [coachId, setCoachId] = useState(matchingCoaches[0]?.id ?? "");
  const [reason, setReason] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  function handleCustomerChange(newCustomerId: string) {
    setCustomerId(newCustomerId);
    const cust = customers.find((c) => c.id === newCustomerId);
    const eligible = cust
      ? coaches.filter((c) => c.branchId === cust.branchId)
      : [];
    setCoachId(eligible[0]?.id ?? "");
  }

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!selectedCustomer || !coachId) return;

    setError(null);
    setSuccess(null);
    setBusy(true);

    try {
      const { error: fnError } = await invokeEdgeFunction(
        "coach-assignment-manage",
        {
          branch_id: selectedCustomer.branchId,
          customer_id: selectedCustomer.id,
          coach_id: coachId,
          reason: reason.trim() || null,
        },
      );
      if (fnError) {
        setError(fnError);
        return;
      }

      setReason("");
      setSuccess("Coach assignment updated (previous assignment kept in history).");
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  if (customers.length === 0 || coaches.length === 0) {
    return (
      <p className="text-sm text-parivartan-muted">
        Invite active customers and coaches in the same branch to assign them.
      </p>
    );
  }

  return (
    <form onSubmit={handleSubmit} className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
      <select
        aria-label="Customer"
        required
        value={customerId}
        onChange={(e) => handleCustomerChange(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      >
        {customers.map((c) => (
          <option key={c.id} value={c.id}>
            {c.fullName}
          </option>
        ))}
      </select>
      <select
        aria-label="Coach"
        required
        value={coachId}
        onChange={(e) => setCoachId(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      >
        {matchingCoaches.map((c) => (
          <option key={c.id} value={c.id}>
            {c.fullName}
          </option>
        ))}
      </select>
      <input
        placeholder="Reason (optional)"
        value={reason}
        onChange={(e) => setReason(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <button
        type="submit"
        disabled={busy || matchingCoaches.length === 0}
        className="rounded-lg bg-parivartan-forest px-4 py-2 text-sm font-medium text-white hover:bg-parivartan-charcoal disabled:opacity-60"
      >
        {busy ? "Updating…" : "Assign / Reassign"}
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
