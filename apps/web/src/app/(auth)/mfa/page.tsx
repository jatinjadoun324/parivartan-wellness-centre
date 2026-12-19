import { StatusCard } from "@/components/ui/status-card";

export default function MfaPage() {
  return (
    <main className="flex min-h-screen items-center justify-center bg-parivartan-surface px-6 py-12">
      <div className="w-full max-w-md">
        <StatusCard
          eyebrow="Security Requirement"
          title="MFA Verification Required"
          description="Organization Owners, Organization Admins, and Branch Admins must complete multi-factor authentication (AAL2) before accessing dashboard resources."
          tone="orange"
        />
      </div>
    </main>
  );
}
