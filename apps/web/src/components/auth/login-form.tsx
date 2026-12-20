"use client";

import { useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";

export function LoginForm() {
  const router = useRouter();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [mode, setMode] = useState<"signin" | "reset">("signin");
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [message, setMessage] = useState<string | null>(null);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError(null);
    setMessage(null);
    setSubmitting(true);

    try {
      const supabase = createSupabaseBrowserClient();

      if (mode === "reset") {
        const redirectTo = `${window.location.origin}/auth/callback?next=/auth/set-password`;
        const { error: resetError } = await supabase.auth.resetPasswordForEmail(
          email.trim().toLowerCase(),
          { redirectTo },
        );
        if (resetError) {
          setError("Unable to send reset link. Please verify the email address.");
        } else {
          setMessage(
            "If an account exists for that email, a password reset link has been sent.",
          );
        }
        return;
      }

      const { error: signInError } = await supabase.auth.signInWithPassword({
        email: email.trim().toLowerCase(),
        password,
      });

      if (signInError) {
        setError("Invalid email or password.");
        return;
      }

      const { data: aalData } =
        await supabase.auth.mfa.getAuthenticatorAssuranceLevel();
      if (aalData?.currentLevel === "aal2") {
        router.replace("/overview");
      } else {
        router.replace("/mfa");
      }
      router.refresh();
    } catch {
      setError("Authentication service unavailable. Please try again.");
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <form onSubmit={handleSubmit} className="space-y-4">
      <div>
        <label
          htmlFor="email"
          className="block text-sm font-medium text-parivartan-charcoal"
        >
          Email address
        </label>
        <input
          id="email"
          type="email"
          autoComplete="email"
          required
          value={email}
          onChange={(e) => setEmail(e.target.value)}
          className="mt-1.5 block w-full rounded-lg border border-parivartan-border bg-white px-3.5 py-2.5 text-sm text-parivartan-charcoal focus:border-parivartan-forest focus:outline-none focus:ring-2 focus:ring-parivartan-forest/20"
          placeholder="admin@parivartan.com"
        />
      </div>

      {mode === "signin" ? (
        <div>
          <label
            htmlFor="password"
            className="block text-sm font-medium text-parivartan-charcoal"
          >
            Password
          </label>
          <input
            id="password"
            type="password"
            autoComplete="current-password"
            required
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            className="mt-1.5 block w-full rounded-lg border border-parivartan-border bg-white px-3.5 py-2.5 text-sm text-parivartan-charcoal focus:border-parivartan-forest focus:outline-none focus:ring-2 focus:ring-parivartan-forest/20"
          />
        </div>
      ) : null}

      {error ? (
        <p role="alert" className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">
          {error}
        </p>
      ) : null}

      {message ? (
        <p className="rounded-lg bg-parivartan-forest-light px-3 py-2 text-sm text-parivartan-forest">
          {message}
        </p>
      ) : null}

      <button
        type="submit"
        disabled={submitting}
        className="inline-flex h-11 w-full items-center justify-center rounded-lg bg-parivartan-forest px-4 text-sm font-medium text-white transition-colors hover:bg-parivartan-charcoal disabled:cursor-not-allowed disabled:opacity-60"
      >
        {submitting
          ? "Please wait…"
          : mode === "signin"
            ? "Sign in"
            : "Send reset link"}
      </button>

      <div className="flex items-center justify-between pt-1 text-xs text-parivartan-muted">
        <button
          type="button"
          onClick={() => {
            setError(null);
            setMessage(null);
            setMode(mode === "signin" ? "reset" : "signin");
          }}
          className="font-medium text-parivartan-forest hover:underline"
        >
          {mode === "signin" ? "Forgot password?" : "Back to sign in"}
        </button>
        <span>Invite-only access</span>
      </div>
    </form>
  );
}
