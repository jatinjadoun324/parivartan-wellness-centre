"use client";

import { useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";

export interface CreateBranchFormProps {
  organizationId: string;
}

export function CreateBranchForm({ organizationId }: CreateBranchFormProps) {
  const router = useRouter();
  const [name, setName] = useState("");
  const [code, setCode] = useState("");
  const [city, setCity] = useState("");
  const [state, setState] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError(null);
    setSuccess(null);
    setBusy(true);

    try {
      const supabase = createSupabaseBrowserClient();
      const { error: insertError } = await supabase.from("branches").insert({
        organization_id: organizationId,
        name: name.trim(),
        code: code.trim().toUpperCase(),
        city: city.trim(),
        state: state.trim() || null,
      });

      if (insertError) {
        setError(insertError.message);
        return;
      }

      setName("");
      setCode("");
      setCity("");
      setState("");
      setSuccess("Branch created.");
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={handleSubmit} className="grid gap-3 sm:grid-cols-2 lg:grid-cols-5">
      <input
        required
        placeholder="Branch name"
        value={name}
        onChange={(e) => setName(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <input
        required
        placeholder="Code (e.g. BRANCH-C)"
        value={code}
        onChange={(e) => setCode(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm uppercase"
      />
      <input
        required
        placeholder="City"
        value={city}
        onChange={(e) => setCity(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <input
        placeholder="State (optional)"
        value={state}
        onChange={(e) => setState(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <button
        type="submit"
        disabled={busy}
        className="rounded-lg bg-parivartan-forest px-4 py-2 text-sm font-medium text-white hover:bg-parivartan-charcoal disabled:opacity-60"
      >
        {busy ? "Creating…" : "Add Branch"}
      </button>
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
