import Link from "next/link";
import { ShieldCheck } from "lucide-react";

export default function HomePage() {
  return (
    <main className="flex min-h-screen items-center justify-center bg-parivartan-surface px-6 py-12">
      <div className="w-full max-w-md rounded-2xl border border-parivartan-border bg-white p-8 shadow-sm">
        <div className="mb-6 flex items-center gap-3">
          <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-parivartan-forest text-white">
            <ShieldCheck className="h-5 w-5" aria-hidden="true" />
          </div>
          <div>
            <p className="text-xs font-semibold uppercase tracking-widest text-parivartan-orange">
              PARIVARTAN
            </p>
            <h1 className="text-xl font-semibold text-parivartan-charcoal">
              Admin Console
            </h1>
          </div>
        </div>
        <p className="text-sm leading-relaxed text-parivartan-muted">
          Multi-location wellness management portal for Organization Owners,
          Organization Admins, and Branch Admins. MFA verification is required
          for privileged access.
        </p>
        <div className="mt-6 flex flex-col gap-3">
          <Link
            href="/login"
            className="inline-flex h-11 items-center justify-center rounded-lg bg-parivartan-forest px-4 text-sm font-medium text-white transition-colors hover:bg-parivartan-charcoal focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-parivartan-orange"
          >
            Sign in to Dashboard
          </Link>
        </div>
      </div>
    </main>
  );
}
