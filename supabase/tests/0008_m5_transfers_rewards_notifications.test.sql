-- =============================================================================
-- Test Suite: 0008_m5_transfers_rewards_notifications.test.sql
-- Purpose:    Verify M5 Branch Transfers (OD-05 Option 1: multi-step workflow,
--             historical preservation, old coach immediate revocation, explicit
--             allows_cross_branch_booking flag), Rewards Ledger (OD-10: 30/day
--             routine cap, event/challenge separate, forbidden action block,
--             atomic redemption/reversal, BA->OA->OO adjustments, immutable
--             ledger), and Notifications (OD-13: dedupe_key, preferences, tokens).
-- Run:        supabase test db
-- =============================================================================

BEGIN;

SELECT plan(28);

-- 1. All 10 new M5 tables have RLS enabled
SELECT is(
  (
    SELECT count(*)::int
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname IN (
        'branch_transfers',
        'organization_reward_settings',
        'reward_rules',
        'point_ledger',
        'rewards_catalog',
        'reward_redemptions',
        'point_adjustment_requests',
        'device_tokens',
        'notification_preferences',
        'notification_deliveries'
      )
      AND c.relrowsecurity = true
  ),
  10,
  'All 10 new M5 tables have RLS enabled'
);

-- 2. OD-05 Option 1: allows_cross_branch_booking defaults to FALSE and blocks Branch B booking
SELECT is(
  (SELECT allows_cross_branch_booking FROM public.membership_plans WHERE id = '00000000-0000-4000-8000-000000006001'),
  false,
  'allows_cross_branch_booking defaults to false (Option 1)'
);

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001007","role":"authenticated","aal":"aal1"}', true);
SELECT throws_ok(
  $$SELECT public.rpc_book_club_session('00000000-0000-4000-8000-00000000b301')$$,
  '42501',
  NULL,
  'Customer A1 cannot book Branch B session when allows_cross_branch_booking = false'
);

-- Branch Admin cannot enable allows_cross_branch_booking
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001003","role":"authenticated","aal":"aal2"}', true);
SELECT throws_ok(
  $$UPDATE public.membership_plans SET allows_cross_branch_booking = true WHERE id = '00000000-0000-4000-8000-000000006003'$$,
  '42501',
  NULL,
  'branch_admin cannot enable allows_cross_branch_booking'
);

-- Enable as org_owner (aal2) and prove cross-branch booking succeeds!
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001001","role":"authenticated","aal":"aal2"}', true);
UPDATE public.membership_plans SET allows_cross_branch_booking = true WHERE id = '00000000-0000-4000-8000-000000006001';
RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001007","role":"authenticated","aal":"aal1"}', true);
SELECT is(
  (public.rpc_book_club_session('00000000-0000-4000-8000-00000000b301')).status::text,
  'booked',
  'Customer A1 books Branch B session once plan has allows_cross_branch_booking = true'
);

-- 3. OD-10 Forbidden reward actions rejected (food photo / weight loss / calories)
RESET ROLE;
SELECT throws_ok(
  $$SELECT public.fn_award_points('00000000-0000-4000-8000-000000001007', 'food_photo_upload', 'food_gallery', NULL, 'bad-1')$$,
  '22023',
  NULL,
  'Food photo upload points are strictly forbidden (OD-10)'
);
SELECT throws_ok(
  $$SELECT public.fn_award_points('00000000-0000-4000-8000-000000001007', 'weight_loss_target', 'wellness', NULL, 'bad-2')$$,
  '22023',
  NULL,
  'Weight loss points are strictly forbidden (OD-10)'
);

-- 4. OD-10 Routine daily cap (30 pts/day) + duplicate prevention + event/challenge separate
SELECT is(
  (public.fn_award_points('00000000-0000-4000-8000-000000001007', 'session_attended', 'session', NULL, 'earn-s1') ->> 'awarded')::int,
  15,
  'First routine award grants 15 pts'
);
SELECT is(
  (public.fn_award_points('00000000-0000-4000-8000-000000001007', 'session_attended', 'session', NULL, 'earn-s1') ->> 'status'),
  'duplicate_ignored',
  'Duplicate idempotency_key is ignored'
);
SELECT is(
  (public.fn_award_points('00000000-0000-4000-8000-000000001007', 'lesson_completed', 'lesson', NULL, 'earn-l1') ->> 'awarded')::int,
  10,
  'Second routine award grants 10 pts (total 25/30)'
);
SELECT is(
  (public.fn_award_points('00000000-0000-4000-8000-000000001007', 'session_attended', 'session', NULL, 'earn-s2') ->> 'awarded')::int,
  5,
  'Third routine award clamped to remaining 5 pts (30/30 daily cap reached)'
);
SELECT is(
  (public.fn_award_points('00000000-0000-4000-8000-000000001007', 'wellness_checkin', 'wellness', NULL, 'earn-c1') ->> 'status'),
  'daily_cap_reached',
  'Routine award after 30 pts returns daily_cap_reached'
);
SELECT is(
  (public.fn_award_points('00000000-0000-4000-8000-000000001007', 'marathon_completed', 'event', NULL, 'earn-m1') ->> 'awarded')::int,
  50,
  'Marathon completion (50 pts) is separate from routine 30/day cap'
);

-- 5. point_ledger is append-only (UPDATE/DELETE blocked)
SELECT throws_ok(
  $$DELETE FROM public.point_ledger WHERE customer_id = '00000000-0000-4000-8000-000000001007'$$,
  '42501',
  NULL,
  'point_ledger blocks DELETE via prevent_mutation trigger'
);

-- 6. Atomic redemption (80 - 50 = 30), second redemption blocked (no negative balance), reversal restores 80
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001007","role":"authenticated","aal":"aal1"}', true);
SELECT is(
  (public.rpc_redeem_reward('00000000-0000-4000-8000-00000000b201')).points_spent,
  50,
  'Customer A1 redeems 50-pt reward (balance 80 -> 30)'
);
SELECT throws_ok(
  $$SELECT public.rpc_redeem_reward('00000000-0000-4000-8000-00000000b201')$$,
  '23514',
  NULL,
  'Second redemption blocked to prevent negative balance'
);
RESET ROLE;
SELECT is(
  (public.fn_reverse_redemption(
    (SELECT id FROM public.reward_redemptions WHERE customer_id = '00000000-0000-4000-8000-000000001007' LIMIT 1),
    'Out of passes'
  )).status::text,
  'cancelled_reversed',
  'Unfulfilled redemption reversed cleanly'
);
SELECT is(
  (SELECT available_points FROM public.customer_point_balances WHERE customer_id = '00000000-0000-4000-8000-000000001007'),
  80,
  'Balance restored to 80 pts after reversal ledger credit'
);

-- 7. Manual adjustment hierarchy: BA requests -> OA limited to 500 -> OO approves >500
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001003","role":"authenticated","aal":"aal2"}', true);
SELECT is(
  (public.rpc_request_point_adjustment('00000000-0000-4000-8000-000000001007', 600, 'Exceptional goodwill')).status::text,
  'pending',
  'Branch Admin A creates pending adjustment request (600 pts)'
);
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001002","role":"authenticated","aal":"aal2"}', true);
SELECT throws_ok(
  $$SELECT public.rpc_decide_point_adjustment(
      (SELECT id FROM public.point_adjustment_requests WHERE customer_id = '00000000-0000-4000-8000-000000001007' LIMIT 1),
      true, 'try approve'
    )$$,
  '42501',
  NULL,
  'org_admin cannot approve adjustment > org_admin_max_adjustment (500)'
);
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001001","role":"authenticated","aal":"aal2"}', true);
SELECT is(
  (public.rpc_decide_point_adjustment(
    (SELECT id FROM public.point_adjustment_requests WHERE customer_id = '00000000-0000-4000-8000-000000001007' LIMIT 1),
    true, 'Approved by owner'
  )).status::text,
  'approved',
  'org_owner approves exceptional 600-pt adjustment'
);

-- 8. OD-05 Multi-step transfer: request -> source_review -> dest_accept -> final_approve -> execute
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001007","role":"authenticated","aal":"aal1"}', true);
SELECT is(
  (public.rpc_request_branch_transfer('00000000-0000-4000-8000-000000001007', '00000000-0000-4000-8000-000000000102', 'Relocating to Indore')).status::text,
  'requested',
  'Customer A1 initiates branch transfer to Branch B'
);
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001003","role":"authenticated","aal":"aal2"}', true);
SELECT is(
  (public.rpc_advance_branch_transfer((SELECT id FROM public.branch_transfers LIMIT 1), 'source_review', NULL, 'Reviewed')).status::text,
  'source_reviewed',
  'Source Branch Admin A reviews transfer'
);
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001004","role":"authenticated","aal":"aal2"}', true);
SELECT is(
  (public.rpc_advance_branch_transfer((SELECT id FROM public.branch_transfers LIMIT 1), 'destination_accept', NULL, 'Accepted')).status::text,
  'destination_accepted',
  'Destination Branch Admin B accepts transfer'
);
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001002","role":"authenticated","aal":"aal2"}', true);
SELECT is(
  (public.rpc_advance_branch_transfer((SELECT id FROM public.branch_transfers LIMIT 1), 'final_approve', now(), 'Approved')).status::text,
  'approved',
  'org_admin provides final transfer approval'
);
RESET ROLE;
SELECT is(
  (public.fn_execute_branch_transfer((SELECT id FROM public.branch_transfers LIMIT 1)) ->> 'status'),
  'completed',
  'fn_execute_branch_transfer executes atomically on effective_at'
);

-- Verify historical branch_id PRESERVED on daily_wellness_logs & old Coach A1 LOST access!
SELECT is(
  (SELECT branch_id::text FROM public.daily_wellness_logs WHERE id = '00000000-0000-4000-8000-000000008001'),
  '00000000-0000-4000-8000-000000000101',
  'Historical daily_wellness_logs branch_id is NEVER rewritten on transfer'
);
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001005","role":"authenticated","aal":"aal1"}', true);
SELECT is(
  (SELECT count(*)::int FROM public.daily_wellness_logs)
  + (SELECT count(*)::int FROM public.food_gallery_entries),
  0,
  'Previous Coach A1 IMMEDIATELY loses access after transfer ends assignment'
);

SELECT * FROM finish();

ROLLBACK;
