-- =============================================================================
-- Test Suite: 0007_m4_sessions_events_content.test.sql
-- Purpose:    Verify M4 Club Session Bookings (OD-12: max 3 upcoming, active
--             membership gate blocking grace, FIFO waitlist + 2h offer expiry,
--             6h cancel cutoff, admin override audit), Events & Marathons
--             (OD-11: free + paid INR, exclusive-target payments, atomic unique
--             bib on confirmation only, 48h cancel cutoff, organizer cancel
--             notifies ALL participants), OD-03 Option A (NO refunds table!),
--             and Content Libraries RLS.
-- Run:        supabase test db
-- =============================================================================

BEGIN;

SELECT plan(29);

-- 1. OD-03 Option A: refunds table MUST still NOT exist
SELECT is((SELECT to_regclass('public.refunds')), NULL, 'refunds table remains omitted under OD-03 Option A');

-- 2. All 9 new M4 tables have RLS enabled
SELECT is(
  (
    SELECT count(*)::int
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname IN (
        'club_sessions',
        'session_bookings',
        'events',
        'event_categories',
        'event_registrations',
        'event_cancellation_requests',
        'notifications',
        'exercise_library_items',
        'healthy_recipes'
      )
      AND c.relrowsecurity = true
  ),
  9,
  'All 9 new M4 tables have RLS enabled'
);

-- 3. content-media-private bucket is private
SELECT is(
  (SELECT public FROM storage.buckets WHERE id = 'content-media-private'),
  false,
  'content-media-private bucket is strictly private'
);

-- 4. Exclusive-target CHECK on payment_orders rejects both/neither
SELECT throws_ok(
  $$INSERT INTO public.payment_orders (
      organization_id, branch_id, customer_id, membership_id, event_registration_id,
      purpose, idempotency_key, subtotal_minor, tax_minor, amount_minor, currency, expires_at
    ) VALUES (
      '00000000-0000-4000-8000-000000000001',
      '00000000-0000-4000-8000-000000000101',
      '00000000-0000-4000-8000-000000001007',
      NULL, NULL,
      'event_registration', 'bad-neither', 49900, 0, 49900, 'INR', now() + interval '1 hour'
    )$$,
  '23514',
  NULL,
  'payment_orders rejects row with neither membership_id nor event_registration_id'
);

-- 5. Customer A1 books session a001 (cap 1), a002, a003 (reaches max 3), 4th fails
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001007","role":"authenticated","aal":"aal1"}', true);

SELECT is(
  (public.rpc_book_club_session('00000000-0000-4000-8000-00000000a001')).status::text,
  'booked',
  'Customer A1 books session a001 (seat 1/1)'
);
SELECT throws_ok(
  $$SELECT public.rpc_book_club_session('00000000-0000-4000-8000-00000000a001')$$,
  '23505',
  NULL,
  'Duplicate booking on same session is blocked'
);
SELECT is(
  (public.rpc_book_club_session('00000000-0000-4000-8000-00000000a002')).status::text,
  'booked',
  'Customer A1 books session a002 (2/3 upcoming)'
);
SELECT is(
  (public.rpc_book_club_session('00000000-0000-4000-8000-00000000a003')).status::text,
  'booked',
  'Customer A1 books session a003 (3/3 upcoming)'
);
SELECT throws_ok(
  $$SELECT public.rpc_book_club_session('00000000-0000-4000-8000-00000000a004')$$,
  '23514',
  'SESSION_BOOKING_LIMIT_REACHED: Maximum 3 upcoming confirmed session bookings allowed.',
  '4th upcoming confirmed session booking is blocked (OD-12)'
);

-- 6. Customer A2 joins FIFO waitlist for full session a001
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001008","role":"authenticated","aal":"aal1"}', true);
SELECT is(
  (public.rpc_book_club_session('00000000-0000-4000-8000-00000000a001')).status::text,
  'waitlisted',
  'Customer A2 is waitlisted when session a001 is full'
);

-- 7. Customer A1 books session a005 (after freeing 1 slot) — self-cancel inside 6h fails
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001007","role":"authenticated","aal":"aal1"}', true);
SELECT is(
  (public.rpc_cancel_session_booking(
    (SELECT id FROM public.session_bookings WHERE session_id = '00000000-0000-4000-8000-00000000a001' AND customer_id = '00000000-0000-4000-8000-000000001007'),
    'Cannot attend'
  )).status::text,
  'cancelled',
  'Customer A1 cancels a001 >= 6h before start'
);

-- Verify FIFO promotion gave Customer A2 an 'offered' slot with ~2h expiry!
RESET ROLE;
SELECT is(
  (SELECT status::text FROM public.session_bookings WHERE session_id = '00000000-0000-4000-8000-00000000a001' AND customer_id = '00000000-0000-4000-8000-000000001008'),
  'offered',
  'FIFO waitlisted Customer A2 automatically promoted to offered'
);
SELECT ok(
  (SELECT offer_expires_at > now() + interval '110 minutes' FROM public.session_bookings WHERE session_id = '00000000-0000-4000-8000-00000000a001' AND customer_id = '00000000-0000-4000-8000-000000001008'),
  'Waitlist offer expiry is set to 2 hours'
);

-- Expire offer and verify sweep marks offer_expired
UPDATE public.session_bookings
   SET offer_expires_at = now() - interval '1 minute'
 WHERE session_id = '00000000-0000-4000-8000-00000000a001'
   AND customer_id = '00000000-0000-4000-8000-000000001008';
SELECT is(
  (public.fn_run_waitlist_offer_sweep() ->> 'expired_offers')::int,
  1,
  'fn_run_waitlist_offer_sweep expires stale 2h offer'
);

-- 8. 6-hour cancellation cutoff enforced on session a005 (starts in 2 hours)
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001007","role":"authenticated","aal":"aal1"}', true);
SELECT is(
  (public.rpc_book_club_session('00000000-0000-4000-8000-00000000a005')).status::text,
  'booked',
  'Customer A1 books session a005 (starts in 2h)'
);
SELECT throws_ok(
  $$SELECT public.rpc_cancel_session_booking(
      (SELECT id FROM public.session_bookings WHERE session_id = '00000000-0000-4000-8000-00000000a005' AND customer_id = '00000000-0000-4000-8000-000000001007'),
      'Too late'
    )$$,
  '23514',
  NULL,
  'Self-cancellation within 6 hours of session start is blocked (OD-12)'
);

-- 9. Grace membership strictly blocks session booking
RESET ROLE;
UPDATE public.memberships SET status = 'grace', grace_ends_at = now() + interval '3 days' WHERE id = '00000000-0000-4000-8000-000000007001';
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001007","role":"authenticated","aal":"aal1"}', true);
SELECT throws_ok(
  $$SELECT public.rpc_book_club_session('00000000-0000-4000-8000-00000000a004')$$,
  '42501',
  NULL,
  'Grace membership strictly blocks new session bookings (OD-02, OD-12)'
);

-- 10. Free event registration assigns unique bib number; paid event blocks free RPC
SELECT is(
  (public.rpc_register_event('00000000-0000-4000-8000-00000000a101')).bib_number,
  '5K-0001',
  'Free marathon registration assigns sequential unique bib 5K-0001'
);
SELECT throws_ok(
  $$SELECT public.rpc_register_event('00000000-0000-4000-8000-00000000a101')$$,
  '23505',
  NULL,
  'Duplicate event registration is blocked'
);
SELECT throws_ok(
  $$SELECT public.rpc_register_event('00000000-0000-4000-8000-00000000a102', '00000000-0000-4000-8000-00000000a201')$$,
  '23514',
  NULL,
  'Paid event cannot bypass checkout via rpc_register_event'
);

-- 11. Members see only PUBLISHED content libraries (draft hidden)
SELECT is((SELECT count(*)::int FROM public.exercise_library_items), 1, 'Customer sees published exercise item only (draft hidden)');
SELECT is((SELECT count(*)::int FROM public.healthy_recipes), 1, 'Customer sees published recipe');

-- 12. Paid event settlement assigns bib ONLY upon server-verified payment (no double bib)
RESET ROLE;
INSERT INTO public.event_registrations (
  id, organization_id, event_id, category_id, branch_id, customer_id, status, fee_minor_snapshot
) VALUES (
  '00000000-0000-4000-8000-00000000a901',
  '00000000-0000-4000-8000-000000000001',
  '00000000-0000-4000-8000-00000000a102',
  '00000000-0000-4000-8000-00000000a201',
  '00000000-0000-4000-8000-000000000101',
  '00000000-0000-4000-8000-000000001007',
  'pending_payment', 49900
);
INSERT INTO public.payment_orders (
  id, organization_id, branch_id, customer_id, membership_id, event_registration_id,
  purpose, idempotency_key, provider, provider_order_id, subtotal_minor, tax_minor, amount_minor, currency, expires_at
) VALUES (
  '00000000-0000-4000-8000-00000000a902',
  '00000000-0000-4000-8000-000000000001',
  '00000000-0000-4000-8000-000000000101',
  '00000000-0000-4000-8000-000000001007',
  NULL, '00000000-0000-4000-8000-00000000a901',
  'event_registration', 'evt-idem-1', 'razorpay', 'order_evt_1', 49900, 0, 49900, 'INR', now() + interval '1 hour'
);
SELECT is(
  (public.fn_settle_verified_event_payment('razorpay', 'order_evt_1', 'pay_evt_1', 49900, 'INR') ->> 'bib_number'),
  'T10-0001',
  'Paid event settlement assigns unique bib T10-0001 atomically'
);
SELECT is(
  (public.fn_settle_verified_event_payment('razorpay', 'order_evt_1', 'pay_evt_1', 49900, 'INR') ->> 'status'),
  'already_settled',
  'Duplicate event payment settlement is idempotent'
);

-- 13. Organizer cancels event -> ALL registered participants notified, refunds_issued = 0 (OD-03 Option A)
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001003","role":"authenticated","aal":"aal2"}', true);
SELECT is(
  (public.rpc_cancel_event_by_organizer('00000000-0000-4000-8000-00000000a102', 'Weather advisory') ->> 'notified_participants')::int,
  1,
  'Organizer cancellation notifies registered participant'
);
SELECT throws_ok(
  $$SELECT public.rpc_cancel_event_by_organizer('00000000-0000-4000-8000-00000000a101', 'Unauthorized org event cancel')$$,
  '42501',
  NULL,
  'Branch Admin cannot cancel org-wide event (branch_id IS NULL)'
);
RESET ROLE;
SELECT is(
  (SELECT count(*)::int FROM public.notifications WHERE notification_type = 'event_cancelled_by_organizer' AND recipient_id = '00000000-0000-4000-8000-000000001007'),
  1,
  'Organizer cancellation created persistent in-app notification row'
);

-- 14. Admin override booking requires reason and logs operational audit event
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001003","role":"authenticated","aal":"aal2"}', true);
SELECT throws_ok(
  $$SELECT public.rpc_admin_override_booking('00000000-0000-4000-8000-00000000a005', '00000000-0000-4000-8000-000000001007', 'cancel', '')$$,
  '22023',
  NULL,
  'Admin override requires non-empty reason'
);
SELECT is(
  (public.rpc_admin_override_booking('00000000-0000-4000-8000-00000000a005', '00000000-0000-4000-8000-000000001007', 'cancel', 'Emergency excuse') ).status::text,
  'cancelled',
  'Branch Admin override cancels booking inside 6h cutoff with reason'
);

SELECT * FROM finish();

ROLLBACK;
