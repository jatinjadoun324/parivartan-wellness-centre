-- =============================================================================
-- Test Suite: 0004_m1_coach_reassign_rpc.test.sql
-- Purpose:    Verify service_role-only atomic coach reassignment RPC
--             preserves history, enforces 1 active coach, and blocks clients.
-- Run:        supabase test db
-- =============================================================================

BEGIN;

SELECT plan(5);

-- 1. Clients must NOT be able to execute fn_assign_or_reassign_coach directly
SELECT ok(
  NOT has_function_privilege(
    'authenticated',
    'public.fn_assign_or_reassign_coach(uuid,uuid,uuid,uuid,uuid,public.app_role,text,text)',
    'EXECUTE'
  ),
  'authenticated role cannot call fn_assign_or_reassign_coach directly'
);

SELECT ok(
  NOT has_function_privilege(
    'anon',
    'public.fn_assign_or_reassign_coach(uuid,uuid,uuid,uuid,uuid,public.app_role,text,text)',
    'EXECUTE'
  ),
  'anon role cannot call fn_assign_or_reassign_coach directly'
);

-- 2. Reassign Customer A1 from Coach A1 -> Coach A2 atomically
SELECT is(
  (public.fn_assign_or_reassign_coach(
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001007',
    '00000000-0000-4000-8000-000000001006',
    '00000000-0000-4000-8000-000000001003',
    'branch_admin',
    'Schedule change',
    'req-test-reassign'
  ) ->> 'status'),
  'coach.reassign',
  'RPC reassigns Customer A1 atomically'
);

-- 3. Exactly ONE active assignment remains, and total history increased from 2 -> 3
SELECT is(
  (SELECT count(*)::int FROM public.coach_customer_assignments
   WHERE customer_id = '00000000-0000-4000-8000-000000001007' AND is_active = true),
  1,
  'Exactly one active coach remains after reassignment'
);

SELECT is(
  (SELECT count(*)::int FROM public.coach_customer_assignments
   WHERE customer_id = '00000000-0000-4000-8000-000000001007'),
  3,
  'Full reassignment history is preserved (3 rows total)'
);

SELECT * FROM finish();

ROLLBACK;
