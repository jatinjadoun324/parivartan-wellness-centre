import { LoginForm } from "@/components/auth/login-form";
import { StatusCard } from "@/components/ui/status-card";

export default function LoginPage() {
  return (
    <main className="flex min-h-screen items-center justify-center bg-parivartan-surface px-6 py-12">
      <div className="w-full max-w-md">
        <StatusCard
          eyebrow="PARIVARTAN Admin"
          title="Sign in to Dashboard"
          description="Email and password sign-in for invited administrators. TOTP MFA is required after login."
          tone="forest"
        >
          <LoginForm />
        </StatusCard>
      </div>
    </main>
  );
}
