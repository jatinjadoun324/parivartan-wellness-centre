// Authentication & MFA guard scaffold for Edge Functions.
// Service-role clients must ONLY be used after verifying caller identity
// and permissions (or verified cryptographic webhook HMAC for webhooks).

export interface AuthContext {
  userId: string;
  aal: string | null;
  accessToken: string;
}

export function extractBearerToken(req: Request): string | null {
  const authHeader = req.headers.get("authorization");
  if (!authHeader) return null;
  const match = authHeader.match(/^Bearer\s+(.+)$/i);
  return match ? match[1].trim() : null;
}

export function isMfaVerified(aal: string | null): boolean {
  return aal === "aal2";
}
