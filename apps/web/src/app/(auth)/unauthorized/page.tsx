import { SignOutButton } from "@/components/auth/sign-out-button";
import { StatusCard } from "@/components/ui/status-card";

export default function UnauthorizedPage() {
  return (
    <main className="flex min-h-screen items-center justify-center bg-parivartan-surface px-6 py-12">
      <div className="w-full max-w-md">
        <StatusCard
          eyebrow="Access Denied"
          title="Insufficient Permissions"
          description="Your account does not hold an active administrative role for this workspace. Contact your Organization Owner if you believe this is an error."
          tone="neutral"
        >
          <SignOutButton />
        </StatusCard>
      </div>
    </main>
  );
}
