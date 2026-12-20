import { SetPasswordForm } from "@/components/auth/set-password-form";
import { StatusCard } from "@/components/ui/status-card";

export default function SetPasswordPage() {
  return (
    <main className="flex min-h-screen items-center justify-center bg-parivartan-surface px-6 py-12">
      <div className="w-full max-w-md">
        <StatusCard
          eyebrow="Account Setup"
          title="Set Your Password"
          description="Choose a strong password (minimum 10 characters) to complete onboarding."
          tone="forest"
        >
          <SetPasswordForm />
        </StatusCard>
      </div>
    </main>
  );
}
