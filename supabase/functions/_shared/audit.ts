// Audit log writer helper for Edge Functions (uses service_role client).
// Keeps `log_category` strictly typed so branch_admin RLS remains deterministic.

import type { SupabaseClient } from "npm:@supabase/supabase-js@2";
import type { AppRole } from "./rbac.ts";

export type AuditLogCategory =
  | "operational"
  | "security"
  | "auth"
  | "ownership"
  | "system";

export interface AuditLogInput {
  organizationId: string;
  branchId: string | null;
  actorId: string | null;
  actorRole: AppRole | null;
  logCategory: AuditLogCategory;
  action: string;
  entityType: string;
  entityId?: string | null;
  requestId?: string | null;
  beforeState?: Record<string, unknown> | null;
  afterState?: Record<string, unknown> | null;
  metadata?: Record<string, unknown>;
}

export async function writeAuditLog(
  serviceClient: SupabaseClient,
  entry: AuditLogInput,
): Promise<void> {
  const { error } = await serviceClient.from("audit_logs").insert({
    organization_id: entry.organizationId,
    branch_id: entry.branchId,
    actor_id: entry.actorId,
    actor_role: entry.actorRole,
    log_category: entry.logCategory,
    action: entry.action,
    entity_type: entry.entityType,
    entity_id: entry.entityId ?? null,
    request_id: entry.requestId ?? null,
    before_state_jsonb: entry.beforeState ?? null,
    after_state_jsonb: entry.afterState ?? null,
    metadata_jsonb: entry.metadata ?? {},
  });

  if (error) {
    console.error("Failed to write audit log:", error.message, entry.action);
  }
}
