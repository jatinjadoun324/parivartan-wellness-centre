// Unit tests for pure RBAC hierarchy rules (OD-04, OD-06, OD-07) & validators.
// Run: deno test supabase/functions/

import {
  evaluateAdminTargetPermission,
  evaluateCoachAssignmentPermission,
  type CallerIdentity,
} from "./rbac.ts";
import { isUuid, isValidEmail } from "./validation.ts";

function assertEquals<T>(actual: T, expected: T, msg?: string): void {
  if (actual !== expected) {
    throw new Error(`${msg ?? "Assertion failed"}: expected ${expected}, got ${actual}`);
  }
}

const ORG = "00000000-0000-4000-8000-000000000001";
const BRANCH_A = "00000000-0000-4000-8000-000000000101";
const BRANCH_B = "00000000-0000-4000-8000-000000000102";

const branchAdminA: CallerIdentity = {
  userId: "u-ba",
  organizationId: ORG,
  aal: "aal2",
  roles: [{ role: "branch_admin", organization_id: ORG, branch_id: BRANCH_A, is_active: true }],
};

const orgAdmin: CallerIdentity = {
  userId: "u-oa",
  organizationId: ORG,
  aal: "aal2",
  roles: [{ role: "org_admin", organization_id: ORG, branch_id: null, is_active: true }],
};

const orgOwner: CallerIdentity = {
  userId: "u-oo",
  organizationId: ORG,
  aal: "aal2",
  roles: [{ role: "org_owner", organization_id: ORG, branch_id: null, is_active: true }],
};

Deno.test("rejects aal1 (unverified MFA) for all admin operations", () => {
  const unverifiedOwner: CallerIdentity = { ...orgOwner, aal: "aal1" };
  assertEquals(evaluateAdminTargetPermission(unverifiedOwner, "customer", BRANCH_A).allowed, false);
  assertEquals(evaluateCoachAssignmentPermission(unverifiedOwner, BRANCH_A).allowed, false);
});

Deno.test("branch_admin A can manage customer/coach only in Branch A (OD-06)", () => {
  assertEquals(evaluateAdminTargetPermission(branchAdminA, "customer", BRANCH_A).allowed, true);
  assertEquals(evaluateAdminTargetPermission(branchAdminA, "coach", BRANCH_A).allowed, true);
  assertEquals(evaluateAdminTargetPermission(branchAdminA, "customer", BRANCH_B).allowed, false);
  assertEquals(evaluateAdminTargetPermission(branchAdminA, "branch_admin", BRANCH_A).allowed, false);
  assertEquals(evaluateAdminTargetPermission(branchAdminA, "org_admin", null).allowed, false);
  assertEquals(evaluateAdminTargetPermission(branchAdminA, "org_owner", null).allowed, false);
});

Deno.test("org_admin can manage customer/coach/branch_admin but NOT org_owner or org_admin", () => {
  assertEquals(evaluateAdminTargetPermission(orgAdmin, "customer", BRANCH_B).allowed, true);
  assertEquals(evaluateAdminTargetPermission(orgAdmin, "branch_admin", BRANCH_B).allowed, true);
  assertEquals(evaluateAdminTargetPermission(orgAdmin, "org_admin", null).allowed, false);
  assertEquals(evaluateAdminTargetPermission(orgAdmin, "org_owner", null).allowed, false);
});

Deno.test("org_owner can manage all valid role scopes", () => {
  assertEquals(evaluateAdminTargetPermission(orgOwner, "org_owner", null).allowed, true);
  assertEquals(evaluateAdminTargetPermission(orgOwner, "org_admin", null).allowed, true);
  assertEquals(evaluateAdminTargetPermission(orgOwner, "branch_admin", BRANCH_A).allowed, true);
  assertEquals(evaluateAdminTargetPermission(orgOwner, "customer", null).allowed, false);
  assertEquals(evaluateAdminTargetPermission(orgOwner, "org_owner", BRANCH_A).allowed, false);
});

Deno.test("coach assignment permission enforces branch scope (OD-04, OD-06)", () => {
  assertEquals(evaluateCoachAssignmentPermission(branchAdminA, BRANCH_A).allowed, true);
  assertEquals(evaluateCoachAssignmentPermission(branchAdminA, BRANCH_B).allowed, false);
  assertEquals(evaluateCoachAssignmentPermission(orgAdmin, BRANCH_B).allowed, true);
  assertEquals(evaluateCoachAssignmentPermission(orgOwner, BRANCH_B).allowed, true);
});

Deno.test("customer and coach cannot perform admin operations", () => {
  const coach: CallerIdentity = {
    userId: "u-c",
    organizationId: ORG,
    aal: "aal2",
    roles: [{ role: "coach", organization_id: ORG, branch_id: BRANCH_A, is_active: true }],
  };
  assertEquals(evaluateAdminTargetPermission(coach, "customer", BRANCH_A).allowed, false);
  assertEquals(evaluateCoachAssignmentPermission(coach, BRANCH_A).allowed, false);
});

Deno.test("validation helpers reject malformed UUIDs and emails", () => {
  assertEquals(isUuid(ORG), true);
  assertEquals(isUuid("not-a-uuid"), false);
  assertEquals(isValidEmail("member@parivartan.test"), true);
  assertEquals(isValidEmail("bad-email"), false);
});
