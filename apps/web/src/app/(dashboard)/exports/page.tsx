import {
  CreateExportForm,
  DownloadExportButton,
} from "@/components/features/m6-admin-forms";
import { requireAdminSession } from "@/lib/auth/server-guard";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export default async function ExportsPage() {
  const session = await requireAdminSession();
  const supabase = await createSupabaseServerClient();

  const [branchesRes, jobsRes] = await Promise.all([
    supabase
      .from("branches")
      .select("id, name, code")
      .eq("organization_id", session.organizationId)
      .eq("status", "active")
      .order("name", { ascending: true }),
    supabase
      .from("data_export_jobs")
      .select("id, report_type, format, status, row_count, expires_at, created_at")
      .order("created_at", { ascending: false })
      .limit(30),
  ]);

  const branches = session.isOrgLevel
    ? (branchesRes.data ?? [])
    : (branchesRes.data ?? []).filter((b) => session.assignedBranchIds.includes(b.id));
  const jobs = jobsRes.data ?? [];

  return (
    <div className="mx-auto max-w-5xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold text-parivartan-charcoal">
          Audited Data Exports
        </h1>
        <p className="mt-1 text-sm text-parivartan-muted">
          OD-18: Server-side export generation with 15-minute signed URLs and automatic 1-hour expiry purge. Food Gallery photos and private wellness notes are excluded.
        </p>
      </div>

      <section className="rounded-2xl border border-parivartan-border bg-white p-5 shadow-sm">
        <h2 className="mb-3 text-sm font-semibold text-parivartan-charcoal">
          Generate Management Report
        </h2>
        <CreateExportForm
          isOrgLevel={session.isOrgLevel}
          branches={branches}
          defaultBranchId={session.assignedBranchIds[0] ?? null}
        />
      </section>

      <section className="overflow-hidden rounded-2xl border border-parivartan-border bg-white shadow-sm">
        <h2 className="border-b border-parivartan-border px-5 py-3 text-sm font-semibold text-parivartan-charcoal">
          Recent Export Jobs
        </h2>
        {jobs.length === 0 ? (
          <p className="p-5 text-sm text-parivartan-muted">No exports generated yet.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-parivartan-border bg-parivartan-surface text-xs uppercase tracking-wider text-parivartan-muted">
                <tr>
                  <th className="px-5 py-3">Report</th>
                  <th className="px-5 py-3">Format</th>
                  <th className="px-5 py-3">Rows</th>
                  <th className="px-5 py-3">Status</th>
                  <th className="px-5 py-3">Download</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-parivartan-border">
                {jobs.map((job) => (
                  <tr key={job.id}>
                    <td className="px-5 py-3.5 font-medium text-parivartan-charcoal">
                      {job.report_type}
                    </td>
                    <td className="px-5 py-3.5 uppercase text-parivartan-muted">{job.format}</td>
                    <td className="px-5 py-3.5 text-parivartan-muted">{job.row_count ?? "—"}</td>
                    <td className="px-5 py-3.5">
                      <span className="rounded-full bg-parivartan-forest-light px-2.5 py-0.5 text-xs font-medium text-parivartan-forest">
                        {job.status}
                      </span>
                    </td>
                    <td className="px-5 py-3.5">
                      {job.status === "ready" ? (
                        <DownloadExportButton exportJobId={job.id} />
                      ) : (
                        <span className="text-xs text-parivartan-muted">Expired</span>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </div>
  );
}
