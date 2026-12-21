-- =============================================================================
-- Test Suite: 0005_m2_memberships_payments.test.sql
-- Purpose:    Verify M2 security, lifecycle, GST/receipt, freeze (<=30d),
--             grace (booking blocked), backdating (<=7d BA / >7d owner),
--             NO refunds table (OD-03), and coach zero-billing isolation.
-- Run:        supabase test db
-- =============================================================================

BEGIN;

SELECT plan(25);

-- 1. OD-03: refunds table must NOT exist
SELECT is(
  (SELECT to_regclass('public.refunds')),
  NULL,
  'refunds table must be omitted under OD-03 NO Refund Policy'
);

-- 2. receipts-private bucket exists and is PRIVATE
SELECT is(
  (SELECT public FROM storage.buckets WHERE id = 'receipts-private'),
  false,
  'receipts-private bucket must be private (public = false)'
);

-- 3. Default GST settings are disabled & rate is 0 (no hardcoded GST rate)
SELECT is(
  (SELECT gst_enabled FROM public.organization_tax_settings WHERE organization_id = '00000000-0000-4000-8000-000000000001'),
  false,
  'GST defaults to disabled until business owner + CA configure it'
);

-- 4. Clients cannot access payment_webhook_events or call settlement RPC
SELECT ok(
  NOT has_table_privilege('authenticated', 'public.payment_webhook_events', 'SELECT'),
  'authenticated role cannot SELECT payment_webhook_events'
);
SELECT ok(
  NOT has_function_privilege(
    'authenticated',
    'public.fn_settle_verified_payment(text,text,text,bigint,character,jsonb,text)',
    'EXECUTE'
  ),
  'authenticated role cannot call fn_settle_verified_payment directly'
);

-- 5. Sequential document numbering is monotonic and unique
SELECT is(
  public.fn_next_document_number('00000000-0000-4000-8000-000000000001', 'payment_receipt', 'RCPT')
  <> public.fn_next_document_number('00000000-0000-4000-8000-000000000001', 'payment_receipt', 'RCPT'),
  true,
  'fn_next_document_number generates unique sequential receipt numbers'
);

-- 6. Booking gate allows active membership
SELECT is(
  app_private.can_book_session('00000000-0000-4000-8000-000000001007'),
  true,
  'active membership permits session booking'
);

-- 7. Freeze <= 30 days extends ends_at and blocks booking; >30 days fails
SELECT is(
  (public.fn_approve_membership_freeze(
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000007001',
    20,
    'Medical travel',
    '00000000-0000-4000-8000-000000001003',
    'branch_admin',
    'req-freeze-1'
  ) ->> 'frozen_days_used')::int,
  20,
  'Freeze approval of 20 days succeeds and records frozen_days_used = 20'
);

SELECT is(
  app_private.can_book_session('00000000-0000-4000-8000-000000001007'),
  false,
  'frozen membership blocks new session bookings'
);

-- Temporarily reactivate to test cumulative 30-day cap
UPDATE public.memberships SET status = 'active' WHERE id = '00000000-0000-4000-8000-000000007001';

SELECT throws_ok(
  $$SELECT public.fn_approve_membership_freeze(
      '00000000-0000-4000-8000-000000000001',
      '00000000-0000-4000-8000-000000000101',
      '00000000-0000-4000-8000-000000007001',
      11,
      'Exceeds cap',
      '00000000-0000-4000-8000-000000001003',
      'branch_admin',
      'req-freeze-2'
    )$$,
  '23514',
  NULL,
  'Freeze exceeding 30 cumulative days per term is rejected by DB'
);

-- 8. Backdating rules: branch_admin <= 7d w/ reason OK; w/o reason FAIL; 8d FAIL; org_owner 10d OK
SELECT throws_ok(
  $$SELECT public.fn_create_manual_membership(
      '00000000-0000-4000-8000-000000000001',
      '00000000-0000-4000-8000-000000000101',
      '00000000-0000-4000-8000-000000001008',
      '00000000-0000-4000-8000-000000006003',
      now() - interval '3 days',
      'cash',
      NULL,
      '00000000-0000-4000-8000-000000001003',
      'branch_admin',
      NULL
    )$$,
  '23514',
  NULL,
  'Backdated manual membership without reason is rejected'
);

SELECT throws_ok(
  $$SELECT public.fn_create_manual_membership(
      '00000000-0000-4000-8000-000000000001',
      '00000000-0000-4000-8000-000000000101',
      '00000000-0000-4000-8000-000000001008',
      '00000000-0000-4000-8000-000000006003',
      now() - interval '8 days',
      'cash',
      NULL,
      '00000000-0000-4000-8000-000000001003',
      'branch_admin',
      'Late entry'
    )$$,
  '42501',
  NULL,
  'branch_admin cannot backdate manual membership beyond 7 days'
);

SELECT is(
  (public.fn_create_manual_membership(
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001008',
    '00000000-0000-4000-8000-000000006003',
    now() - interval '5 days',
    'upi_manual',
    'UTR123456',
    '00000000-0000-4000-8000-000000001003',
    'branch_admin',
    'Offline payment confirmed late'
  ) ->> 'backdated_days')::int,
  5,
  'branch_admin can backdate up to 7 days with mandatory reason'
);

SELECT is(
  (public.fn_create_manual_membership(
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001008',
    '00000000-0000-4000-8000-000000006003',
    now() - interval '12 days',
    'cash',
    NULL,
    '00000000-0000-4000-8000-000000001001',
    'org_owner',
    'Owner approved adjustment'
  ) ->> 'backdated_days')::int,
  12,
  'org_owner can backdate manual membership beyond 7 days with reason'
);

-- 9. Payments ledger is append-only
SELECT throws_ok(
  $$DELETE FROM public.payments$$,
  '42501',
  NULL,
  'payments ledger rejects DELETE'
);

-- 10. Online settlement: amount mismatch rejected; valid capture succeeds once (idempotent)
INSERT INTO public.memberships (
  id, organization_id, branch_id, customer_id, plan_id,
  plan_name_snapshot, price_minor_snapshot, duration_days_snapshot, currency_snapshot,
  source, status, starts_at, ends_at, created_by
) VALUES (
  '00000000-0000-4000-8000-000000007099',
  '00000000-0000-4000-8000-000000000001',
  '00000000-0000-4000-8000-000000000101',
  '00000000-0000-4000-8000-000000001007',
  '00000000-0000-4000-8000-000000006001',
  'Basic Monthly (Org)', 199900, 30, 'INR',
  'online_purchase', 'pending_payment', now(), now() + interval '30 days',
  '00000000-0000-4000-8000-000000001007'
);
INSERT INTO public.payment_orders (
  id, organization_id, branch_id, customer_id, membership_id,
  idempotency_key, provider, provider_order_id, subtotal_minor, tax_minor,
  amount_minor, currency, status, expires_at
) VALUES (
  '00000000-0000-4000-8000-000000008099',
  '00000000-0000-4000-8000-000000000001',
  '00000000-0000-4000-8000-000000000101',
  '00000000-0000-4000-8000-000000001007',
  '00000000-0000-4000-8000-000000007099',
  'idem-test-order-1', 'razorpay', 'order_test_001', 199900, 0,
  199900, 'INR', 'pending', now() + interval '30 minutes'
);

SELECT throws_ok(
  $$SELECT public.fn_settle_verified_payment('razorpay', 'order_test_001', 'pay_bad', 100, 'INR')$$,
  '22023',
  NULL,
  'Settlement rejects mismatched payment amount'
);

SELECT is(
  (public.fn_settle_verified_payment('razorpay', 'order_test_001', 'pay_ok_001', 199900, 'INR') ->> 'status'),
  'settled',
  'Valid Razorpay capture settles order and activates membership'
);

SELECT is(
  (public.fn_settle_verified_payment('razorpay', 'order_test_001', 'pay_ok_001', 199900, 'INR') ->> 'status'),
  'already_paid',
  'Duplicate settlement call is safely idempotent'
);

-- 11. Expiry sweep: active -> grace (3 days, booking blocked) -> expired
UPDATE public.memberships
SET starts_at = now() - interval '35 days', ends_at = now() - interval '1 hour', status = 'active'
WHERE id = '00000000-0000-4000-8000-000000007001';
UPDATE public.memberships SET status = 'cancelled' WHERE id = '00000000-0000-4000-8000-000000007099';

SELECT is(
  (public.fn_run_membership_expiry_sweep() ->> 'moved_to_grace')::int,
  1,
  'Expiry sweep moves ended active membership into grace'
);

SELECT is(
  app_private.can_book_session('00000000-0000-4000-8000-000000001007'),
  false,
  'grace membership blocks new session bookings'
);

UPDATE public.memberships
SET grace_ends_at = now() - interval '1 minute'
WHERE id = '00000000-0000-4000-8000-000000007001';

SELECT is(
  (public.fn_run_membership_expiry_sweep() ->> 'moved_to_expired')::int,
  1,
  'Expiry sweep moves elapsed grace membership into expired'
);

-- 12. RLS: coach sees status view only (ZERO raw memberships or payments)
SET LOCAL ROLE authenticated;
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-000000001005","role":"authenticated","aal":"aal1"}',
  true
);
SELECT is(
  (SELECT count(*)::int FROM public.memberships),
  0,
  'coach cannot read raw memberships billing table'
);
SELECT is(
  (SELECT count(*)::int FROM public.payments),
  0,
  'coach cannot read customer payments'
);
SELECT is(
  (SELECT count(*)::int FROM public.v_coach_customer_membership_status),
  2,
  'coach reads assigned Customer A1 status via zero-billing view'
);

-- 13. Branch admin A (aal2) sees ONLY Branch A memberships (not Branch B)
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-000000001003","role":"authenticated","aal":"aal2"}',
  true
);
SELECT is(
  (SELECT count(*)::int FROM public.memberships WHERE branch_id = '00000000-0000-4000-8000-000000000102'),
  0,
  'branch_admin A cannot read Branch B memberships'
);

RESET ROLE;

SELECT * FROM finish();

ROLLBACK;
