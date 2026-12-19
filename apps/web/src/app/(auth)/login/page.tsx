import { StatusCard } from "@/components/ui/status-card";

export default function LoginPage() {
  return (
    <main className="flex min-h-screen items-center justify-center bg-parivartan-surface px-6 py-12">
      <div className="w-full max-w-md">
        <StatusCard
          eyebrow="Authentication"
          title="Admin Sign In"
          description="Authentication flows will be connected in Milestone M1 after finalizing auth methods (OD-07). Privileged accounts require TOTP MFA (AAL2)."
          tone="forest"
        />
      </div>
    </main>
  );
}
