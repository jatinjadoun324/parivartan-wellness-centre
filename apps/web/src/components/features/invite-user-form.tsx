"use client";

import { useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { invokeEdgeFunction } from "@/lib/api/edge-functions";
import type { AppRole } from "@/lib/auth/roles";

export interface BranchOption {
  id: string;
  name: string;
  code: string;
}

export interface InviteUserFormProps {
  allowedRoles: readonly AppRole[];
  branches: readonly BranchOption[];
  defaultBranchId: string | null;
}

function isBranchScoped(role: AppRole): boolean {
  return role === "customer" || role === "coach" || role === "branch_admin";
}

export function InviteUserForm({
  allowedRoles,
  branches,
  defaultBranchId,
}: InviteUserFormProps) {
  const router = useRouter();
  const [fullName, setFullName] = useState("");
  const [email, setEmail] = useState("");
  const [intendedRole, setIntendedRole] = useState<AppRole>(
    allowedRoles[0] ?? "customer",
  );
  const [branchId, setBranchId] = useState<string>(
    defaultBranchId ?? branches[0]?.id ?? "",
  );
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  const needsBranch = isBranchScoped(intendedRole);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError(null);
    setSuccess(null);
    setBusy(true);

    try {
      const { error: fnError } = await invokeEdgeFunction("admin-invite-user", {
        full_name: fullName.trim(),
        email: email.trim().toLowerCase(),
        intended_role: intendedRole,
        branch_id: needsBranch ? branchId : null,
      });

      if (fnError) {
        setError(fnError);
        return;
      }

      setFullName("");
      setEmail("");
      setSuccess("Invitation sent.");
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={handleSubmit} className="grid gap-3 sm:grid-cols-2 lg:grid-cols-5">
      <input
        required
        placeholder="Full name"
        value={fullName}
        onChange={(e) => setFullName(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <input
        required
        type="email"
        placeholder="Email address"
        value={email}
        onChange={(e) => setEmail(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      />
      <select
        aria-label="Role"
        value={intendedRole}
        onChange={(e) => setIntendedRole(e.target.value as AppRole)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      >
        {allowedRoles.map((role) => (
          <option key={role} value={role}>
            {role.replace("_", " ")}
          </option>
        ))}
      </select>
      {needsBranch ? (
        <select
          aria-label="Branch"
          required
          value={branchId}
          onChange={(e) => setBranchId(e.target.value)}
          className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
        >
          {branches.map((branch) => (
            <option key={branch.id} value={branch.id}>
              {branch.name} ({branch.code})
            </option>
          ))}
        </select>
      ) : (
        <div className="flex items-center rounded-lg border border-dashed border-parivartan-border px-3 py-2 text-xs text-parivartan-muted">
          Organization-wide
        </div>
      )}
      <button
        type="submit"
        disabled={busy}
        className="rounded-lg bg-parivartan-forest px-4 py-2 text-sm font-medium text-white hover:bg-parivartan-charcoal disabled:opacity-60"
      >
        {busy ? "Sending…" : "Send Invite"}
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
