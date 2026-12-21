"use client";

import { useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";

export interface PlanBranchOption {
  id: string;
  name: string;
  code: string;
}

export interface CreatePlanFormProps {
  organizationId: string;
  userId: string;
  allowOrgWide: boolean;
  branches: readonly PlanBranchOption[];
  defaultBranchId: string | null;
}

export function CreatePlanForm({
  organizationId,
  userId,
  allowOrgWide,
  branches,
  defaultBranchId,
}: CreatePlanFormProps) {
  const router = useRouter();
  const [name, setName] = useState("");
  const [code, setCode] = useState("");
  const [durationDays, setDurationDays] = useState("30");
  const [priceInr, setPriceInr] = useState("");
  const [tierRank, setTierRank] = useState("1");
  const [scope, setScope] = useState<string>(
    allowOrgWide ? "ORG" : (defaultBranchId ?? branches[0]?.id ?? ""),
  );
  const [onlinePurchasable, setOnlinePurchasable] = useState(true);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError(null);
    setSuccess(null);

    const parsedDays = Number.parseInt(durationDays, 10);
    const parsedPrice = Number.parseFloat(priceInr);
    const parsedTier = Number.parseInt(tierRank, 10);

    if (!Number.isFinite(parsedDays) || parsedDays <= 0) {
      setError("Duration must be a positive number of days.");
      return;
    }
    if (!Number.isFinite(parsedPrice) || parsedPrice < 0) {
      setError("Price must be a valid non-negative INR amount.");
      return;
    }

    const priceMinor = Math.round(parsedPrice * 100);
    const branchId = scope === "ORG" ? null : scope;

    setBusy(true);
    try {
      const supabase = createSupabaseBrowserClient();
      const { error: insertError } = await supabase
        .from("membership_plans")
        .insert({
          organization_id: organizationId,
          branch_id: branchId,
          name: name.trim(),
          code: code.trim().toUpperCase(),
          duration_days: parsedDays,
          price_minor: priceMinor,
          currency: "INR",
          tier_rank: Number.isFinite(parsedTier) && parsedTier >= 1 ? parsedTier : 1,
          is_online_purchasable: onlinePurchasable,
          is_active: true,
          created_by: userId,
        });

      if (insertError) {
        setError(insertError.message);
        return;
      }

      setName("");
      setCode("");
      setPriceInr("");
      setSuccess("Membership plan created.");
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={handleSubmit} className="grid gap-3 sm:grid-cols-2 lg:grid-cols-6">
      <input
        required
        placeholder="Plan name"
        value={name}
        onChange={(e) => setName(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <input
        required
        placeholder="Code (e.g. PRO-90)"
        value={code}
        onChange={(e) => setCode(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm uppercase"
      />
      <input
        required
        type="number"
        min="1"
        placeholder="Days"
        value={durationDays}
        onChange={(e) => setDurationDays(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <input
        required
        type="number"
        min="0"
        step="0.01"
        placeholder="Price (INR ₹)"
        value={priceInr}
        onChange={(e) => setPriceInr(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <select
        aria-label="Plan scope"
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
      <button
        type="submit"
        disabled={busy}
        className="rounded-lg bg-parivartan-forest px-4 py-2 text-sm font-medium text-white hover:bg-parivartan-charcoal disabled:opacity-60"
      >
        {busy ? "Saving…" : "Create Plan"}
      </button>
      <div className="flex flex-wrap items-center gap-4 text-xs text-parivartan-muted sm:col-span-2 lg:col-span-6">
        <label className="inline-flex items-center gap-2">
          <input
            type="checkbox"
            checked={onlinePurchasable}
            onChange={(e) => setOnlinePurchasable(e.target.checked)}
          />
          <span>Available for online Razorpay checkout (INR)</span>
        </label>
        <label className="inline-flex items-center gap-2">
          <span>Tier rank:</span>
          <input
            type="number"
            min="1"
            value={tierRank}
            onChange={(e) => setTierRank(e.target.value)}
            className="w-16 rounded border border-parivartan-border px-2 py-1 text-xs"
          />
        </label>
      </div>
      {error ? (
        <p role="alert" className="text-sm text-red-700 sm:col-span-2 lg:col-span-6">
          {error}
        </p>
      ) : null}
      {success ? (
        <p className="text-sm text-parivartan-forest sm:col-span-2 lg:col-span-6">
          {success}
        </p>
      ) : null}
    </form>
  );
}
