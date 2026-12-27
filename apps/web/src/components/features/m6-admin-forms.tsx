"use client";

import { useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import type { Database } from "@/types/database";

type DeletionStatus = Database["public"]["Enums"]["deletion_request_status"];

export interface BranchOption {
  id: string;
  name: string;
  code: string;
}

export function CreateExportForm({
  isOrgLevel,
  branches,
  defaultBranchId,
}: {
  isOrgLevel: boolean;
  branches: readonly BranchOption[];
  defaultBranchId: string | null;
}) {
  const router = useRouter();
  const [format, setFormat] = useState<"csv" | "pdf">("csv");
  const [branchId, setBranchId] = useState<string>(
    isOrgLevel ? "ORG" : (defaultBranchId ?? branches[0]?.id ?? ""),
  );
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [downloadUrl, setDownloadUrl] = useState<string | null>(null);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError(null);
    setDownloadUrl(null);
    setBusy(true);
    try {
      const supabase = createSupabaseBrowserClient();
      const { data, error: fnError } = await supabase.functions.invoke<{
        signed_url?: string | null;
      }>("data-export-create", {
        body: {
          report_type: "analytics_summary",
          format,
          branch_id: branchId === "ORG" ? null : branchId,
        },
      });
      if (fnError) {
        setError(fnError.message);
        return;
      }
      if (data?.signed_url) {
        setDownloadUrl(data.signed_url);
      }
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={handleSubmit} className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
      <select
        aria-label="Export branch scope"
        value={branchId}
        onChange={(e) => setBranchId(e.target.value)}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      >
        {isOrgLevel ? <option value="ORG">Organization-wide</option> : null}
        {branches.map((b) => (
          <option key={b.id} value={b.id}>
            {b.name} ({b.code})
          </option>
        ))}
      </select>
      <select
        aria-label="Export format"
        value={format}
        onChange={(e) => setFormat(e.target.value as "csv" | "pdf")}
        className="rounded-lg border border-parivartan-border bg-white px-3 py-2 text-sm"
      >
        <option value="csv">CSV Report</option>
        {isOrgLevel ? <option value="pdf">PDF Report (Org Admin/Owner)</option> : null}
      </select>
      <button
        type="submit"
        disabled={busy}
        className="rounded-lg bg-parivartan-forest px-4 py-2 text-sm font-medium text-white hover:bg-parivartan-charcoal disabled:opacity-60 lg:col-span-2"
      >
        {busy ? "Generating…" : "Generate Audited Export"}
      </button>
      <p className="text-xs text-parivartan-muted sm:col-span-2 lg:col-span-4">
        OD-18: Exports are generated server-side, audited, and served via 15-minute signed URLs. Branch Admins export own-branch CSV only; PDF exports require Org Admin/Owner. Food Gallery photos and private wellness notes are excluded.
      </p>
      {error ? (
        <p role="alert" className="text-sm text-red-700 sm:col-span-2 lg:col-span-4">
          {error}
        </p>
      ) : null}
      {downloadUrl ? (
        <p className="text-sm text-parivartan-forest sm:col-span-2 lg:col-span-4">
          Export ready (expires in 15 min):{" "}
          <a
            href={downloadUrl}
            target="_blank"
            rel="noopener noreferrer"
            className="font-semibold underline"
          >
            Download file
          </a>
        </p>
      ) : null}
    </form>
  );
}

export function DownloadExportButton({ exportJobId }: { exportJobId: string }) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function handleDownload() {
    setBusy(true);
    setError(null);
    try {
      const supabase = createSupabaseBrowserClient();
      const { data, error: fnError } = await supabase.functions.invoke<{
        signed_url?: string;
      }>("data-export-download", {
        body: { export_job_id: exportJobId },
      });
      if (fnError || !data?.signed_url) {
        setError(fnError?.message ?? "Link expired.");
        return;
      }
      window.open(data.signed_url, "_blank", "noopener,noreferrer");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="space-y-1">
      <button
        type="button"
        disabled={busy}
        onClick={handleDownload}
        className="rounded border border-parivartan-border px-2.5 py-1 text-xs font-medium text-parivartan-charcoal hover:bg-parivartan-surface disabled:opacity-50"
      >
        {busy ? "Signing…" : "Download"}
      </button>
      {error ? <p className="text-xs text-red-700">{error}</p> : null}
    </div>
  );
}

export function ReviewDeletionButtons({
  requestId,
  status,
  isOrgOwner,
}: {
  requestId: string;
  status: DeletionStatus;
  isOrgOwner: boolean;
}) {
  const router = useRouter();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function review(decision: "verify_purge" | "legal_hold") {
    const notes = window.prompt(
      decision === "legal_hold"
        ? "Mandatory reason / reference for placing a statutory legal hold:"
        : "Optional verification note (no blocking hold found):",
    );
    if (decision === "legal_hold" && (!notes || !notes.trim())) return;
    if (notes === null) return;

    setBusy(true);
    setError(null);
    try {
      const supabase = createSupabaseBrowserClient();
      const { error: fnError } = await supabase.functions.invoke("account-deletion-review", {
        body: {
          request_id: requestId,
          decision,
          notes: notes.trim() || undefined,
          hold_scope: decision === "legal_hold" ? "full_profile" : undefined,
        },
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

  async function executePurge() {
    if (
      !window.confirm(
        "Execute irreversible PII deletion/anonymization? Detached statutory financial records remain preserved.",
      )
    ) {
      return;
    }
    setBusy(true);
    setError(null);
    try {
      const supabase = createSupabaseBrowserClient();
      const { error: fnError } = await supabase.functions.invoke("account-deletion-execute", {
        body: { request_id: requestId },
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
        {status === "requested" || status === "in_review" ? (
          <>
            <button
              type="button"
              disabled={busy}
              onClick={() => review("verify_purge")}
              className="rounded bg-parivartan-forest px-2.5 py-1 text-xs font-medium text-white disabled:opacity-50"
            >
              Verify for Purge
            </button>
            <button
              type="button"
              disabled={busy}
              onClick={() => review("legal_hold")}
              className="rounded border border-parivartan-orange px-2.5 py-1 text-xs font-medium text-parivartan-orange disabled:opacity-50"
            >
              Place Legal Hold
            </button>
          </>
        ) : null}
        {status === "verified_pending_purge" && isOrgOwner ? (
          <button
            type="button"
            disabled={busy}
            onClick={executePurge}
            className="rounded bg-red-700 px-2.5 py-1 text-xs font-medium text-white disabled:opacity-50"
          >
            Execute Purge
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

export function RetentionPolicyEditor({
  policyId,
  currentDays,
  isOrgOwner,
}: {
  policyId: string;
  currentDays: number | null;
  isOrgOwner: boolean;
}) {
  const router = useRouter();
  const [days, setDays] = useState(currentDays === null ? "" : String(currentDays));
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  if (!isOrgOwner) {
    return (
      <span className="text-sm text-parivartan-muted">
        {currentDays === null ? "Purpose-bound" : `${currentDays} days`}
      </span>
    );
  }

  async function save() {
    setBusy(true);
    setError(null);
    const parsed = days.trim() === "" ? null : Number.parseInt(days, 10);
    if (parsed !== null && (Number.isNaN(parsed) || parsed <= 0)) {
      setError("Enter a positive day count or leave blank for purpose-bound.");
      setBusy(false);
      return;
    }
    try {
      const supabase = createSupabaseBrowserClient();
      const { error: updateError } = await supabase
        .from("data_retention_policies")
        .update({ retention_days: parsed })
        .eq("id", policyId);
      if (updateError) {
        setError(updateError.message);
        return;
      }
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="space-y-1">
      <div className="flex items-center gap-2">
        <input
          type="number"
          min="1"
          placeholder="Purpose-bound"
          value={days}
          onChange={(e) => setDays(e.target.value)}
          className="w-28 rounded border border-parivartan-border px-2 py-1 text-xs"
        />
        <button
          type="button"
          disabled={busy}
          onClick={save}
          className="rounded bg-parivartan-forest px-2.5 py-1 text-xs font-medium text-white disabled:opacity-50"
        >
          {busy ? "Saving…" : "Save"}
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
