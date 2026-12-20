import { MfaForm } from "@/components/auth/mfa-form";
import { SignOutButton } from "@/components/auth/sign-out-button";
import { StatusCard } from "@/components/ui/status-card";

export default function MfaPage() {
  return (
    <main className="flex min-h-screen items-center justify-center bg-parivartan-surface px-6 py-12">
      <div className="w-full max-w-md space-y-4">
        <StatusCard
          eyebrow="Security Requirement"
          title="MFA Verification Required"
          description="Organization Owners, Organization Admins, and Branch Admins must complete TOTP multi-factor verification (AAL2) before accessing dashboard resources."
          tone="orange"
        >
          <MfaForm />
        </StatusCard>
        <div className="flex justify-center">
          <SignOutButton />
        </div>
      </div>
    </main>
  );
}
