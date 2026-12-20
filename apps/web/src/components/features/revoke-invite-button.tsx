"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { invokeEdgeFunction } from "@/lib/api/edge-functions";

export interface RevokeInviteButtonProps {
  invitationId: string;
}

export function RevokeInviteButton({ invitationId }: RevokeInviteButtonProps) {
  const router = useRouter();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function handleRevoke() {
    setError(null);
    setBusy(true);
    try {
      const { error: fnError } = await invokeEdgeFunction("admin-revoke-invite", {
        invitation_id: invitationId,
      });
      if (fnError) {
        setError(fnError);
        return;
      }
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="inline-flex flex-col items-end">
      <button
        type="button"
        onClick={handleRevoke}
        disabled={busy}
        className="rounded-lg border border-red-200 px-2.5 py-1 text-xs font-medium text-red-700 hover:bg-red-50 disabled:opacity-60"
      >
        {busy ? "Revoking…" : "Revoke"}
      </button>
      {error ? <span className="mt-1 text-[11px] text-red-700">{error}</span> : null}
    </div>
  );
}
