"use client";

import { useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { invokeEdgeFunction } from "@/lib/api/edge-functions";

export interface ManualCustomerOption {
  id: string;
  fullName: string;
  branchId: string;
}

export interface ManualPlanOption {
  id: string;
  name: string;
  branchId: string | null;
}

export interface ManualMembershipFormProps {
  customers: readonly ManualCustomerOption[];
  plans: readonly ManualPlanOption[];
  isOrgOwner: boolean;
}

function getTodayIsoDate(): string {
  return new Date().toISOString().slice(0, 10);
}

export function ManualMembershipForm({
  customers,
  plans,
  isOrgOwner,
}: ManualMembershipFormProps) {
  const router = useRouter();
  const today = getTodayIsoDate();
  const [customerId, setCustomerId] = useState(customers[0]?.id ?? "");
  const selectedCustomer = customers.find((c) => c.id === customerId);
  const eligiblePlans = selectedCustomer
    ? plans.filter(
        (p) => p.branchId === null || p.branchId === selectedCustomer.branchId,
      )
    : plans;

  const [planId, setPlanId] = useState(eligiblePlans[0]?.id ?? "");
  const [startDate, setStartDate] = useState(today);
  const [paymentMethod, setPaymentMethod] = useState("cash");
  const [externalRef, setExternalRef] = useState("");
  const [backdateReason, setBackdateReason] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  const isBackdated = startDate < today;

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!selectedCustomer || !planId) return;

    if (isBackdated && backdateReason.trim().length === 0) {
      setError("A mandatory reason is required when backdating a membership.");
      return;
    }

    setError(null);
    setSuccess(null);
    setBusy(true);

    try {
      const { error: fnError } = await invokeEdgeFunction(
        "membership-create-manual",
        {
          branch_id: selectedCustomer.branchId,
          customer_id: selectedCustomer.id,
          plan_id: planId,
          starts_at: `${startDate}T00:00:00.000Z`,
          payment_method: paymentMethod,
          external_reference: externalRef.trim() || null,
          backdate_reason: isBackdated ? backdateReason.trim() : null,
        },
      );

      if (fnError) {
        setError(fnError);
        return;
      }

      setExternalRef("");
      setBackdateReason("");
      setStartDate(today);
      setSuccess("Manual membership recorded with verified payment receipt.");
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  if (customers.length === 0 || plans.length === 0) {
    return (
      <p className="text-sm text-parivartan-muted">
        Add an active customer and membership plan first.
      </p>
    );
  }

  return (
    <form onSubmit={handleSubmit} className="space-y-3">
      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-5">
        <select
          aria-label="Customer"
          required
          value={customerId}
          onChange={(e) => {
            setCustomerId(e.target.value);
            const nextCust = customers.find((c) => c.id === e.target.value);
            const nextPlans = nextCust
              ? plans.filter(
                  (p) => p.branchId === null || p.branchId === nextCust.branchId,
                )
              : plans;
            setPlanId(nextPlans[0]?.id ?? "");
          }}
          className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
        >
          {customers.map((c) => (
            <option key={c.id} value={c.id}>
              {c.fullName}
            </option>
          ))}
        </select>

        <select
          aria-label="Membership plan"
          required
          value={planId}
          onChange={(e) => setPlanId(e.target.value)}
          className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
        >
          {eligiblePlans.map((p) => (
            <option key={p.id} value={p.id}>
              {p.name}
            </option>
          ))}
        </select>

        <input
          aria-label="Start date"
          type="date"
          required
          value={startDate}
          onChange={(e) => setStartDate(e.target.value)}
          className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
        />

        <select
          aria-label="Payment method"
          value={paymentMethod}
          onChange={(e) => setPaymentMethod(e.target.value)}
          className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
        >
          <option value="cash">Cash</option>
          <option value="upi_manual">UPI (Manual)</option>
          <option value="bank_transfer">Bank Transfer</option>
          <option value="card_pos">Card POS</option>
          <option value="other_manual">Other Offline</option>
        </select>

        <button
          type="submit"
          disabled={busy}
          className="rounded-lg bg-parivartan-forest px-4 py-2 text-sm font-medium text-white hover:bg-parivartan-charcoal disabled:opacity-60"
        >
          {busy ? "Recording…" : "Create Membership"}
        </button>
      </div>

      <div className="grid gap-3 sm:grid-cols-2">
        <input
          placeholder="Offline payment reference (optional)"
          value={externalRef}
          onChange={(e) => setExternalRef(e.target.value)}
          className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
        />
        {isBackdated ? (
          <input
            aria-label="Backdate reason"
            required
            placeholder="Mandatory backdate reason (OD-02)"
            value={backdateReason}
            onChange={(e) => setBackdateReason(e.target.value)}
            className="rounded-lg border border-parivartan-orange bg-white px-3 py-2 text-sm"
          />
        ) : null}
      </div>

      <p className="text-xs text-parivartan-muted">
        {isOrgOwner
          ? "Org Owner may backdate beyond 7 days with a mandatory reason (ownership audit logged)."
          : "Branch Admin may backdate up to 7 calendar days with a mandatory reason. Longer backdating requires Org Owner approval."}
      </p>

      {error ? (
        <p role="alert" className="text-sm text-red-700">
          {error}
        </p>
      ) : null}
      {success ? (
        <p className="text-sm text-parivartan-forest">{success}</p>
      ) : null}
    </form>
  );
}
