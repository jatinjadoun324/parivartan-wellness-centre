"use client";

import { useEffect, useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";

type MfaStage = "loading" | "enroll" | "verify";

export function MfaForm() {
  const router = useRouter();
  const [stage, setStage] = useState<MfaStage>("loading");
  const [factorId, setFactorId] = useState<string | null>(null);
  const [qrCodeSvg, setQrCodeSvg] = useState<string | null>(null);
  const [secret, setSecret] = useState<string | null>(null);
  const [code, setCode] = useState("");
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    let active = true;

    async function loadFactorState() {
      const supabase = createSupabaseBrowserClient();
      const {
        data: { user },
      } = await supabase.auth.getUser();

      if (!user) {
        router.replace("/login");
        return;
      }

      const { data: aal } =
        await supabase.auth.mfa.getAuthenticatorAssuranceLevel();
      if (aal?.currentLevel === "aal2") {
        router.replace("/overview");
        return;
      }

      const { data: factors } = await supabase.auth.mfa.listFactors();
      const verifiedTotp = factors?.totp?.find((f) => f.status === "verified");

      if (!active) return;

      if (verifiedTotp) {
        setFactorId(verifiedTotp.id);
        setStage("verify");
        return;
      }

      // Enroll a new TOTP factor for first-time privileged admin login
      const { data: enrolled, error: enrollError } =
        await supabase.auth.mfa.enroll({
          factorType: "totp",
          friendlyName: "PARIVARTAN Admin Authenticator",
        });

      if (!active) return;

      if (enrollError || !enrolled) {
        setError("Unable to initialize MFA enrollment. Please try signing in again.");
        setStage("verify");
        return;
      }

      setFactorId(enrolled.id);
      setQrCodeSvg(enrolled.totp.qr_code);
      setSecret(enrolled.totp.secret);
      setStage("enroll");
    }

    void loadFactorState();
    return () => {
      active = false;
    };
  }, [router]);

  async function handleVerify(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!factorId) return;

    setError(null);
    setSubmitting(true);

    try {
      const supabase = createSupabaseBrowserClient();
      const { data: challenge, error: challengeError } =
        await supabase.auth.mfa.challenge({ factorId });

      if (challengeError || !challenge) {
        setError("Unable to create MFA challenge. Please retry.");
        return;
      }

      const { error: verifyError } = await supabase.auth.mfa.verify({
        factorId,
        challengeId: challenge.id,
        code: code.trim(),
      });

      if (verifyError) {
        setError("Invalid authenticator code. Please try again.");
        return;
      }

      router.replace("/overview");
      router.refresh();
    } catch {
      setError("Verification failed. Please try again.");
    } finally {
      setSubmitting(false);
    }
  }

  if (stage === "loading") {
    return (
      <p className="text-sm text-parivartan-muted">
        Checking multi-factor authentication status…
      </p>
    );
  }

  return (
    <form onSubmit={handleVerify} className="space-y-4">
      {stage === "enroll" && qrCodeSvg ? (
        <div className="space-y-3 rounded-xl border border-parivartan-border bg-parivartan-surface p-4 text-center">
          <p className="text-xs font-medium text-parivartan-charcoal">
            Scan this QR code in your authenticator app (Google Authenticator,
            1Password, Authy), then enter the 6-digit code below.
          </p>
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img
            src={qrCodeSvg}
            alt="TOTP MFA enrollment QR code"
            className="mx-auto h-44 w-44 rounded-lg bg-white p-2"
          />
          {secret ? (
            <p className="break-all font-mono text-[11px] text-parivartan-muted">
              Manual key: {secret}
            </p>
          ) : null}
        </div>
      ) : null}

      <div>
        <label
          htmlFor="totp-code"
          className="block text-sm font-medium text-parivartan-charcoal"
        >
          6-digit verification code
        </label>
        <input
          id="totp-code"
          type="text"
          inputMode="numeric"
          autoComplete="one-time-code"
          pattern="[0-9]{6}"
          maxLength={6}
          required
          value={code}
          onChange={(e) => setCode(e.target.value.replace(/\D/g, "").slice(0, 6))}
          className="mt-1.5 block w-full rounded-lg border border-parivartan-border bg-white px-3.5 py-2.5 text-center font-mono text-lg tracking-[0.35em] text-parivartan-charcoal focus:border-parivartan-forest focus:outline-none focus:ring-2 focus:ring-parivartan-forest/20"
          placeholder="000000"
        />
      </div>

      {error ? (
        <p role="alert" className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">
          {error}
        </p>
      ) : null}

      <button
        type="submit"
        disabled={submitting || code.length !== 6}
        className="inline-flex h-11 w-full items-center justify-center rounded-lg bg-parivartan-forest px-4 text-sm font-medium text-white transition-colors hover:bg-parivartan-charcoal disabled:cursor-not-allowed disabled:opacity-60"
      >
        {submitting ? "Verifying…" : "Verify & Continue"}
      </button>
    </form>
  );
}
