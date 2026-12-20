-- =============================================================================
-- Test Suite: 0003_m1_rbac_isolation.test.sql
-- Purpose:    Exhaustive backend RLS & invariant tests for Milestone M1.
--             Validates OD-04 (assigned-only coach + 1 active coach/customer),
--             OD-06 (branch admin isolation + operational-only audit logs),
--             OD-07 (no direct client invite/role mutation), MFA (aal2),
--             append-only audit_logs, and last org_owner protection.
-- Run:        supabase test db
-- =============================================================================

BEGIN;

SELECT plan(26);

-- Helper: impersonate a JWT session
-- Synthetic UUIDs match supabase/seed/seed.sql

-- -----------------------------------------------------------------------------
-- 1. Anon denied on M1 tables (table privileges revoked)
-- -----------------------------------------------------------------------------
SET LOCAL ROLE anon;
SELECT set_config('request.jwt.claims', '', true);
SELECT throws_ok(
  'SELECT id FROM public.profiles',
  '42501',
  NULL,
  'anon cannot SELECT profiles'
);
SELECT throws_ok(
  'SELECT id FROM public.audit_logs',
  '42501',
  NULL,
  'anon cannot SELECT audit_logs'
);
RESET ROLE;

-- -----------------------------------------------------------------------------
-- 2. Database-level invariants (superuser / service checks inside rollback)
-- -----------------------------------------------------------------------------
-- 2a. Enforce 1 active coach per customer (unique violation 23505)
SELECT throws_ok(
  $$INSERT INTO public.coach_customer_assignments (
      organization_id, branch_id, coach_id, customer_id, is_active, assigned_by
    ) VALUES (
      '00000000-0000-4000-8000-000000000001',
      '00000000-0000-4000-8000-000000000101',
      '00000000-0000-4000-8000-000000001006',
      '00000000-0000-4000-8000-000000001007',
      true,
      '00000000-0000-4000-8000-000000001003'
    )$$,
  '23505',
  NULL,
  'DB rejects second active coach assignment for same customer'
);

-- 2b. Last org_owner protection trigger
SELECT throws_ok(
  $$UPDATE public.user_role_assignments
    SET is_active = false, revoked_at = now()
    WHERE id = '00000000-0000-4000-8000-000000002001'$$,
  '23514',
  NULL,
  'DB blocks revoking the last active org_owner'
);

-- 2c. Append-only audit_logs blocks UPDATE and DELETE
SELECT throws_ok(
  $$UPDATE public.audit_logs SET action = 'tampered'
    WHERE id = '00000000-0000-4000-8000-000000005001'$$,
  '42501',
  NULL,
  'audit_logs blocks UPDATE'
);
SELECT throws_ok(
  $$DELETE FROM public.audit_logs
    WHERE id = '00000000-0000-4000-8000-000000005001'$$,
  '42501',
  NULL,
  'audit_logs blocks DELETE'
);

-- -----------------------------------------------------------------------------
-- 3. AAL1 (no MFA) admin CANNOT read privileged rows
-- -----------------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-000000001003","role":"authenticated","aal":"aal1"}',
  true
);
SELECT is(
  (SELECT count(*)::int FROM public.branches),
  0,
  'aal1 branch_admin cannot read branches'
);
SELECT is(
  (SELECT count(*)::int FROM public.audit_logs),
  0,
  'aal1 branch_admin cannot read audit_logs'
);
SELECT is(
  (SELECT count(*)::int FROM public.profiles),
  1,
  'aal1 branch_admin can only see own profile'
);

-- -----------------------------------------------------------------------------
-- 4. Branch Admin A (AAL2) — OD-06 strict branch + audit log isolation
-- -----------------------------------------------------------------------------
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-000000001003","role":"authenticated","aal":"aal2"}',
  true
);
SELECT is(
  (SELECT count(*)::int FROM public.branches),
  1,
  'branch_admin A sees only Branch A (not Branch B)'
);
SELECT is(
  (SELECT count(*)::int FROM public.profiles WHERE id = '00000000-0000-4000-8000-000000001009'),
  0,
  'branch_admin A cannot read Branch B customer'
);
SELECT is(
  (SELECT count(*)::int FROM public.profiles WHERE id IN (
    '00000000-0000-4000-8000-000000001001',
    '00000000-0000-4000-8000-000000001002'
  )),
  0,
  'branch_admin A cannot read org_owner or org_admin profiles'
);
SELECT is(
  (SELECT count(*)::int FROM public.user_invitations),
  1,
  'branch_admin A sees only Branch A customer/coach invitations'
);
SELECT is(
  (SELECT count(*)::int FROM public.coach_customer_assignments),
  2,
  'branch_admin A sees active AND historical coach assignments in Branch A'
);
SELECT is(
  (SELECT count(*)::int FROM public.audit_logs),
  1,
  'branch_admin A sees ONLY Branch A operational non-org-privileged audit log'
);
SELECT is(
  (SELECT action FROM public.audit_logs LIMIT 1),
  'coach.reassign',
  'branch_admin A audit log excludes auth, security, ownership, system, org_owner, and Branch B'
);
SELECT throws_ok(
  $$INSERT INTO public.user_role_assignments (organization_id, user_id, role, branch_id)
    VALUES ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001007', 'org_owner', NULL)$$,
  '42501',
  NULL,
  'branch_admin cannot directly insert user_role_assignments'
);

-- -----------------------------------------------------------------------------
-- 5. Coach A1 — OD-04 strictly assigned customers only
-- -----------------------------------------------------------------------------
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-000000001005","role":"authenticated","aal":"aal1"}',
  true
);
SELECT is(
  (SELECT count(*)::int FROM public.profiles),
  2,
  'coach A1 sees only self and assigned Customer A1'
);
SELECT is(
  (SELECT count(*)::int FROM public.profiles WHERE id = '00000000-0000-4000-8000-000000001008'),
  0,
  'coach A1 cannot browse unassigned Branch A Customer A2'
);
SELECT is(
  (SELECT count(*)::int FROM public.profiles WHERE id = '00000000-0000-4000-8000-000000001006'),
  0,
  'coach A1 cannot browse other coaches'
);
SELECT is(
  (SELECT count(*)::int FROM public.v_coach_assigned_customers),
  1,
  'v_coach_assigned_customers returns only assigned Customer A1'
);

-- -----------------------------------------------------------------------------
-- 6. Customer A1 — self safe columns + assigned coach only
-- -----------------------------------------------------------------------------
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-000000001007","role":"authenticated","aal":"aal1"}',
  true
);
SELECT is(
  (SELECT count(*)::int FROM public.profiles),
  2,
  'customer A1 sees only self and actively assigned Coach A1'
);
SELECT throws_ok(
  $$UPDATE public.profiles SET home_branch_id = '00000000-0000-4000-8000-000000000102'
    WHERE id = '00000000-0000-4000-8000-000000001007'$$,
  '42501',
  NULL,
  'customer cannot modify home_branch_id (column-level grant lock)'
);

-- -----------------------------------------------------------------------------
-- 7. Org Admin vs Org Owner (AAL2) audit log visibility
-- -----------------------------------------------------------------------------
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-000000001002","role":"authenticated","aal":"aal2"}',
  true
);
SELECT is(
  (SELECT count(*)::int FROM public.branches),
  2,
  'org_admin (aal2) sees all branches'
);
SELECT is(
  (SELECT count(*)::int FROM public.audit_logs),
  6,
  'org_admin (aal2) sees org audit logs excluding ownership category'
);

SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-000000001001","role":"authenticated","aal":"aal2"}',
  true
);
SELECT is(
  (SELECT count(*)::int FROM public.audit_logs),
  7,
  'org_owner (aal2) sees ALL 7 org audit logs including ownership'
);

RESET ROLE;

SELECT * FROM finish();

ROLLBACK;
