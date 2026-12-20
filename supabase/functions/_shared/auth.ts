// Authentication & MFA guard for privileged Edge Functions.
// Verifies JWT server-side via Supabase Auth and loads active roles from
// relational `user_role_assignments` (never from JWT user_metadata).

import { createServiceRoleClient, createUserClient } from "./clients.ts";
import { errorResponse } from "./errors.ts";
import type { ActiveRoleRecord, CallerIdentity } from "./rbac.ts";

export interface AuthenticatedAdminResult {
  caller: CallerIdentity;
  serviceClient: ReturnType<typeof createServiceRoleClient>;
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

function decodeJwtAal(token: string): string | null {
  try {
    const parts = token.split(".");
    if (parts.length !== 3) return null;
    const base64 = parts[1].replace(/-/g, "+").replace(/_/g, "/");
    const padded = base64.padEnd(Math.ceil(base64.length / 4) * 4, "=");
    const payload = JSON.parse(atob(padded)) as { aal?: unknown };
    return typeof payload.aal === "string" ? payload.aal : null;
  } catch {
    return null;
  }
}

export async function requireAuthenticatedCaller(
  req: Request,
  corsHeaders: Headers,
  requestId: string,
): Promise<AuthenticatedAdminResult | Response> {
  const token = extractBearerToken(req);
  if (!token) {
    return errorResponse(
      "UNAUTHENTICATED",
      "Missing bearer token.",
      401,
      corsHeaders,
      requestId,
    );
  }

  const userClient = createUserClient(token);
  const { data: userData, error: userError } = await userClient.auth.getUser(token);
  if (userError || !userData?.user) {
    return errorResponse(
      "UNAUTHENTICATED",
      "Invalid or expired session token.",
      401,
      corsHeaders,
      requestId,
    );
  }

  // Note: `userData.user` is cryptographically verified by Supabase Auth above;
  // decoding `aal` from that exact verified token is safe and avoids trusting unverified input.
  const aal = decodeJwtAal(token);

  const serviceClient = createServiceRoleClient();
  const { data: profile, error: profileError } = await serviceClient
    .from("profiles")
    .select("organization_id, status")
    .eq("id", userData.user.id)
    .maybeSingle();

  if (profileError || !profile || profile.status !== "active") {
    return errorResponse(
      "FORBIDDEN",
      "Active user profile required.",
      403,
      corsHeaders,
      requestId,
    );
  }

  const { data: roles, error: rolesError } = await serviceClient
    .from("user_role_assignments")
    .select("role, organization_id, branch_id, is_active")
    .eq("user_id", userData.user.id)
    .eq("organization_id", profile.organization_id)
    .eq("is_active", true);

  if (rolesError) {
    return errorResponse(
      "INTERNAL_ERROR",
      "Failed to resolve caller permissions.",
      500,
      corsHeaders,
      requestId,
    );
  }

  return {
    caller: {
      userId: userData.user.id,
      organizationId: profile.organization_id,
      aal,
      roles: (roles ?? []) as ActiveRoleRecord[],
    },
    serviceClient,
  };
}
