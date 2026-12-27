-- =============================================================================
-- Test Suite: 0009_m6_privacy_analytics_exports.test.sql
-- Purpose:    Verify M6 DPDP foundations (18+ gate, consents, retention policies,
--             legal holds, 7d/30d account deletion, tombstone registry,
--             pending_deletion write blocks) and OD-18 Option A1 / B1 analytics.
-- Run:        supabase test db
-- =============================================================================

BEGIN;

SELECT plan(27);

-- 1. All 8 new M6 tables exist with RLS enabled (NO refunds, NO challenges!)
SELECT is(
  (
    SELECT count(*)::int
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname IN (
        'privacy_notice_versions',
        'age_eligibility_attestations',
        'user_consents',
        'data_retention_policies',
        'legal_holds',
        'account_deletion_requests',
        'deletion_tombstone_registry',
        'data_export_jobs'
      )
      AND c.relrowsecurity = true
  ),
  8,
  'All 8 new M6 tables have RLS enabled'
);

-- 2. Option A1: NO refunds table exists
SELECT is(
  to_regclass('public.refunds')::text,
  NULL,
  'Option A1: zero refunds table exists (OD-03 NO-Refund preserved)'
);

-- 3. Option B1: NO challenges / challenge_enrolments tables exist
SELECT is(
  to_regclass('public.challenges')::text,
  NULL,
  'Option B1: zero challenges table exists (module deferred)'
);

SELECT is(
  to_regclass('public.challenge_enrolments')::text,
  NULL,
  'Option B1: zero challenge_enrolments table exists (module deferred)'
);

-- 4. Private exports-private bucket exists and is NOT public
SELECT is(
  (SELECT public FROM storage.buckets WHERE id = 'exports-private'),
  false,
  'exports-private bucket is strictly private'
);

-- 5. Retention policies seeded (7 distinct categories, never one global window)
SELECT is(
  (SELECT count(*)::int FROM public.data_retention_policies WHERE organization_id = '00000000-0000-4000-8000-000000000001'),
  7,
  'Seven distinct data retention category policies seeded'
);

-- 6. Food gallery & backup retention cannot exceed 90 days
SELECT throws_ok(
  $$UPDATE public.data_retention_policies SET retention_days = 120 WHERE data_category = 'food_gallery_photos'$$,
  '23514',
  NULL,
  'food_gallery_photos retention cannot exceed 90 days'
);

SELECT throws_ok(
  $$UPDATE public.data_retention_policies SET retention_days = 120 WHERE data_category = 'backups_post_deletion'$$,
  '23514',
  NULL,
  'backups_post_deletion retention cannot exceed 90 days'
);

-- 7. Security logs cannot be set below 365 days
SELECT throws_ok(
  $$UPDATE public.data_retention_policies SET retention_days = 90 WHERE data_category = 'security_access_logs'$$,
  '23514',
  NULL,
  'security_access_logs retention must be >= 365 days'
);

-- 8. 18+ age attestation rejects false without collecting ID documents
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8000-000000001007', 'role', 'authenticated', 'aal', 'aal1')::text, true);

SELECT throws_ok(
  $$SELECT public.rpc_record_18plus_attestation(false, NULL)$$,
  '23514',
  NULL,
  'Under-18 attestation rejected cleanly'
);

SELECT lives_ok(
  $$SELECT public.rpc_record_18plus_attestation(true, '00000000-0000-4000-8000-00000000c101')$$,
  '18+ attestation succeeds for customer'
);

-- 9. Branch admin A cannot write retention policies (org_owner only)
SELECT set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8000-000000001003', 'role', 'authenticated', 'aal', 'aal2')::text, true);

SELECT lives_ok(
  $$UPDATE public.data_retention_policies SET retention_days = 60 WHERE data_category = 'food_gallery_photos'$$,
  'branch_admin retention policy update affects zero rows under RLS (verified unchanged below)'
);
-- Actually verify zero rows modified via org_owner read below!

-- 10. Branch admin A can call analytics for Branch A, denied for Branch B or org-wide NULL
SELECT lives_ok(
  $$SELECT public.rpc_get_analytics_summary('00000000-0000-4000-8000-000000000101')$$,
  'branch_admin A can read Branch A analytics summary'
);

SELECT throws_ok(
  $$SELECT public.rpc_get_analytics_summary(NULL)$$,
  '42501',
  NULL,
  'branch_admin A blocked from org-wide analytics (NULL branch)'
);

SELECT throws_ok(
  $$SELECT public.rpc_get_analytics_summary('00000000-0000-4000-8000-000000000102')$$,
  '42501',
  NULL,
  'branch_admin A blocked from Branch B analytics'
);

-- 11. Coach denied analytics RPC
SELECT set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8000-000000001005', 'role', 'authenticated', 'aal', 'aal1')::text, true);

SELECT throws_ok(
  $$SELECT public.rpc_get_analytics_summary('00000000-0000-4000-8000-000000000101')$$,
  '42501',
  NULL,
  'coach denied business analytics summary'
);

-- 12. Org owner verifies Option A1 & Option B1 exact response labels + retention unchanged
SELECT set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8000-000000001001', 'role', 'authenticated', 'aal', 'aal2')::text, true);

SELECT is(
  (SELECT retention_days FROM public.data_retention_policies WHERE data_category = 'food_gallery_photos'),
  90,
  'branch_admin update did not alter retention policy (still 90 days)'
);

SELECT is(
  (public.rpc_get_analytics_summary(NULL)->'collections'->>'refund_policy_label'),
  'N/A — Strict NO-Refund Policy',
  'Option A1: analytics returns strict NO-Refund label'
);

SELECT is(
  (public.rpc_get_analytics_summary(NULL)->'collections'->>'completed_refunds_minor')::bigint,
  0::bigint,
  'Option A1: completed_refunds_minor is 0'
);

SELECT is(
  (public.rpc_get_analytics_summary(NULL)->'collections'->>'net_collections_minor')::bigint,
  (public.rpc_get_analytics_summary(NULL)->'collections'->>'gross_collections_minor')::bigint,
  'Option A1: net_collections_minor equals gross_collections_minor'
);

SELECT is(
  (public.rpc_get_analytics_summary(NULL)->'engagement'->>'challenge_enrolments_label'),
  'N/A — Module Deferred',
  'Option B1: challenge enrolments labeled Module Deferred'
);

-- 13. Account deletion workflow: request -> immediate deactivation -> write block -> legal hold blocks purge -> lift hold -> complete purge scrubs PII & writes tombstone
SELECT set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8000-000000001009', 'role', 'authenticated', 'aal', 'aal1')::text, true);

SELECT lives_ok(
  $$SELECT public.rpc_submit_account_deletion('leaving_club')$$,
  'Customer B1 submits account deletion request'
);

SELECT throws_ok(
  $$INSERT INTO public.daily_wellness_logs (organization_id, branch_id, customer_id, log_date) VALUES ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000102', '00000000-0000-4000-8000-000000001009', CURRENT_DATE)$$,
  '42501',
  NULL,
  'pending_deletion immediately blocks new wellness log writes'
);

-- Org admin reviews & places full_profile legal hold
SELECT set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8000-000000001002', 'role', 'authenticated', 'aal', 'aal2')::text, true);

SELECT lives_ok(
  $$SELECT public.rpc_review_account_deletion((SELECT id FROM public.account_deletion_requests WHERE user_id = '00000000-0000-4000-8000-000000001009' LIMIT 1), 'legal_hold', 'Open dispute', 'full_profile')$$,
  'org_admin places full_profile legal hold'
);

-- Switch to service_role (RESET ROLE) to test legal hold block + lift + purge completion
RESET ROLE;

SELECT throws_ok(
  $$SELECT public.fn_complete_account_deletion((SELECT id FROM public.account_deletion_requests WHERE user_id = '00000000-0000-4000-8000-000000001009' LIMIT 1))$$,
  '23514',
  NULL,
  'Purge blocked while status is legal_hold'
);

-- Lift hold and mark verified_pending_purge, then execute deletion
UPDATE public.legal_holds SET is_active = false, lifted_at = now() WHERE customer_id = '00000000-0000-4000-8000-000000001009';
UPDATE public.account_deletion_requests SET status = 'verified_pending_purge' WHERE user_id = '00000000-0000-4000-8000-000000001009';

SELECT is(
  (public.fn_complete_account_deletion((SELECT id FROM public.account_deletion_requests WHERE user_id = '00000000-0000-4000-8000-000000001009' LIMIT 1))->>'status'),
  'completed',
  'Purge completes cleanly once legal hold is lifted'
);

SELECT is(
  (SELECT full_name || '|' || status::text || '|' || COALESCE(email, 'NULL') FROM public.profiles WHERE id = '00000000-0000-4000-8000-000000001009'),
  'Deleted Member|deleted|NULL',
  'Profile PII scrubbed to tombstone with email NULL'
);

SELECT finish();
ROLLBACK;
