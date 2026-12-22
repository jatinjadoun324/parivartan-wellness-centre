-- =============================================================================
-- Migration: 20261223002400_m4_booking_and_event_rpcs.sql
-- Purpose:   Atomic transactional PostgreSQL RPCs for:
--              - Club session booking (two-lock order, max 3 upcoming, active
--                membership gate, FIFO waitlist + 2h offer, 6h cutoff, audits)
--              - Free & paid events/marathons (atomic unique bib allocation on
--                confirmation only, 48h cutoff, late-cancel approval, organizer
--                cancel alerting all participants, OD-03 Option A NO refunds!)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Internal helper: count upcoming confirmed ('booked') bookings for customer
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_private.upcoming_confirmed_booking_count(p_customer_id UUID)
RETURNS INTEGER
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT COUNT(*)::INTEGER
  FROM public.session_bookings sb
  JOIN public.club_sessions s ON s.id = sb.session_id
  WHERE sb.customer_id = p_customer_id
    AND sb.status = 'booked'
    AND s.starts_at > now();
$$;

REVOKE ALL ON FUNCTION app_private.upcoming_confirmed_booking_count(UUID) FROM PUBLIC;

-- -----------------------------------------------------------------------------
-- Internal helper: allocate unique bib inside an ALREADY-LOCKED event row txn
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_private.allocate_event_bib(
  p_event_id UUID,
  p_category_id UUID
)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_event public.events%ROWTYPE;
  v_cat_prefix TEXT;
  v_seq INTEGER;
  v_prefix TEXT;
BEGIN
  SELECT * INTO v_event FROM public.events WHERE id = p_event_id FOR UPDATE;
  IF NOT v_event.bib_numbers_enabled THEN
    RETURN NULL;
  END IF;

  IF p_category_id IS NOT NULL THEN
    SELECT c.bib_prefix INTO v_cat_prefix
    FROM public.event_categories c
    WHERE c.id = p_category_id AND c.event_id = p_event_id;
  END IF;

  v_seq := v_event.next_bib_number;
  UPDATE public.events SET next_bib_number = v_seq + 1 WHERE id = p_event_id;

  v_prefix := COALESCE(NULLIF(trim(v_cat_prefix), ''), NULLIF(trim(v_event.bib_prefix), ''), '');
  RETURN v_prefix || lpad(v_seq::text, 4, '0');
END;
$$;

REVOKE ALL ON FUNCTION app_private.allocate_event_bib(UUID, UUID) FROM PUBLIC;

-- -----------------------------------------------------------------------------
-- Internal helper: FIFO waitlist promotion with 2-hour offer expiry
-- Caller MUST already hold FOR UPDATE lock on club_sessions(p_session_id).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_private.promote_session_waitlist(p_session_id UUID)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_session public.club_sessions%ROWTYPE;
  v_occupied INTEGER;
  v_candidate RECORD;
  v_promoted INTEGER := 0;
BEGIN
  SELECT * INTO v_session FROM public.club_sessions WHERE id = p_session_id;
  IF NOT FOUND OR v_session.status <> 'published' OR v_session.starts_at <= now() THEN
    RETURN 0;
  END IF;

  SELECT COUNT(*)::INTEGER INTO v_occupied
  FROM public.session_bookings sb
  WHERE sb.session_id = p_session_id
    AND sb.status IN ('booked', 'offered', 'attended');

  IF v_occupied >= v_session.capacity THEN
    RETURN 0;
  END IF;

  FOR v_candidate IN
    SELECT sb.id, sb.customer_id
    FROM public.session_bookings sb
    WHERE sb.session_id = p_session_id
      AND sb.status = 'waitlisted'
    ORDER BY sb.waitlisted_at ASC NULLS LAST, sb.id ASC
    FOR UPDATE
  LOOP
    EXIT WHEN v_occupied >= v_session.capacity;

    -- Revalidate active membership (grace blocked) AND <3 upcoming confirmed cap
    IF app_private.can_book_session(v_candidate.customer_id)
       AND app_private.upcoming_confirmed_booking_count(v_candidate.customer_id) < 3 THEN

      UPDATE public.session_bookings
         SET status = 'offered',
             offered_at = now(),
             offer_expires_at = now() + interval '2 hours'
       WHERE id = v_candidate.id;

      INSERT INTO public.notifications (
        organization_id, branch_id, recipient_id, channel, notification_type,
        title, body, data_jsonb
      ) VALUES (
        v_session.organization_id, v_session.branch_id, v_candidate.customer_id,
        'in_app', 'session_waitlist_offer',
        'Seat available for your session',
        'A spot opened up in ' || v_session.title || '. Accept within 2 hours to confirm.',
        jsonb_build_object('session_id', v_session.id, 'booking_id', v_candidate.id)
      );

      INSERT INTO public.audit_logs (
        organization_id, branch_id, actor_id, log_category, action, entity_type, entity_id,
        metadata_jsonb
      ) VALUES (
        v_session.organization_id, v_session.branch_id, NULL, 'operational',
        'session.waitlist_offered', 'session_bookings', v_candidate.id,
        jsonb_build_object('session_id', v_session.id, 'customer_id', v_candidate.customer_id)
      );

      v_occupied := v_occupied + 1;
      v_promoted := v_promoted + 1;
    END IF;
  END LOOP;

  RETURN v_promoted;
END;
$$;

REVOKE ALL ON FUNCTION app_private.promote_session_waitlist(UUID) FROM PUBLIC;

-- -----------------------------------------------------------------------------
-- 1. rpc_book_club_session (two-lock order: profiles -> club_sessions)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.rpc_book_club_session(p_session_id UUID)
RETURNS public.session_bookings
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_org_id UUID;
  v_home_branch_id UUID;
  v_session public.club_sessions%ROWTYPE;
  v_occupied INTEGER;
  v_upcoming INTEGER;
  v_booking public.session_bookings%ROWTYPE;
  v_status public.booking_status;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHENTICATED: Login required.' USING ERRCODE = '42501';
  END IF;

  -- Lock 1: profiles row (serializes concurrent bookings across different sessions)
  SELECT p.organization_id, p.home_branch_id
    INTO v_org_id, v_home_branch_id
  FROM public.profiles p
  WHERE p.id = v_uid AND p.status = 'active'
  FOR UPDATE;

  IF v_org_id IS NULL OR v_home_branch_id IS NULL THEN
    RAISE EXCEPTION 'FORBIDDEN: Active customer profile required.' USING ERRCODE = '42501';
  END IF;

  -- Lock 2: club_sessions row (prevents overbooking)
  SELECT * INTO v_session
  FROM public.club_sessions s
  WHERE s.id = p_session_id
  FOR UPDATE;

  IF NOT FOUND OR v_session.organization_id <> v_org_id OR v_session.status <> 'published' THEN
    RAISE EXCEPTION 'NOT_FOUND: Published session not found.' USING ERRCODE = 'P0002';
  END IF;

  IF v_session.branch_id <> v_home_branch_id THEN
    RAISE EXCEPTION 'FORBIDDEN: Session belongs to a different branch.' USING ERRCODE = '42501';
  END IF;

  IF v_session.starts_at <= now() THEN
    RAISE EXCEPTION 'SESSION_STARTED: Cannot book a session that has already started.' USING ERRCODE = '23514';
  END IF;

  -- OD-02 & OD-12: Active membership strictly required (grace/frozen/expired blocked)
  IF NOT app_private.can_book_session(v_uid) THEN
    RAISE EXCEPTION 'MEMBERSHIP_REQUIRED: An active membership is required to book sessions (grace/frozen memberships cannot book).'
      USING ERRCODE = '42501';
  END IF;

  -- Duplicate active/waitlisted/offered booking check
  IF EXISTS (
    SELECT 1 FROM public.session_bookings sb
    WHERE sb.session_id = p_session_id
      AND sb.customer_id = v_uid
      AND sb.status IN ('booked', 'waitlisted', 'offered', 'attended')
  ) THEN
    RAISE EXCEPTION 'DUPLICATE_BOOKING: You already hold a booking or waitlist spot for this session.'
      USING ERRCODE = '23505';
  END IF;

  SELECT COUNT(*)::INTEGER INTO v_occupied
  FROM public.session_bookings sb
  WHERE sb.session_id = p_session_id
    AND sb.status IN ('booked', 'offered', 'attended');

  IF v_occupied < v_session.capacity THEN
    -- OD-12: Max 3 upcoming confirmed bookings per customer
    v_upcoming := app_private.upcoming_confirmed_booking_count(v_uid);
    IF v_upcoming >= 3 THEN
      RAISE EXCEPTION 'SESSION_BOOKING_LIMIT_REACHED: Maximum 3 upcoming confirmed session bookings allowed.'
        USING ERRCODE = '23514';
    END IF;
    v_status := 'booked';
  ELSE
    v_status := 'waitlisted';
  END IF;

  INSERT INTO public.session_bookings (
    organization_id, branch_id, session_id, customer_id, status,
    booked_at, waitlisted_at, confirmed_at
  ) VALUES (
    v_org_id, v_session.branch_id, p_session_id, v_uid, v_status,
    now(),
    CASE WHEN v_status = 'waitlisted' THEN now() ELSE NULL END,
    CASE WHEN v_status = 'booked' THEN now() ELSE NULL END
  )
  RETURNING * INTO v_booking;

  INSERT INTO public.audit_logs (
    organization_id, branch_id, actor_id, actor_role, log_category,
    action, entity_type, entity_id, metadata_jsonb
  ) VALUES (
    v_org_id, v_session.branch_id, v_uid, 'customer', 'operational',
    CASE WHEN v_status = 'booked' THEN 'session.booked' ELSE 'session.waitlisted' END,
    'session_bookings', v_booking.id,
    jsonb_build_object('session_id', p_session_id)
  );

  RETURN v_booking;
END;
$$;

-- -----------------------------------------------------------------------------
-- 2. rpc_accept_waitlist_offer (revalidates 2h window, membership, <3 cap)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.rpc_accept_waitlist_offer(p_booking_id UUID)
RETURNS public.session_bookings
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_booking public.session_bookings%ROWTYPE;
  v_session public.club_sessions%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHENTICATED: Login required.' USING ERRCODE = '42501';
  END IF;

  PERFORM 1 FROM public.profiles WHERE id = v_uid AND status = 'active' FOR UPDATE;

  SELECT * INTO v_booking FROM public.session_bookings WHERE id = p_booking_id;
  IF NOT FOUND OR v_booking.customer_id <> v_uid THEN
    RAISE EXCEPTION 'NOT_FOUND: Booking offer not found.' USING ERRCODE = 'P0002';
  END IF;

  SELECT * INTO v_session FROM public.club_sessions WHERE id = v_booking.session_id FOR UPDATE;
  SELECT * INTO v_booking FROM public.session_bookings WHERE id = p_booking_id FOR UPDATE;

  IF v_booking.status <> 'offered' THEN
    RAISE EXCEPTION 'INVALID_OFFER_STATE: Booking is not an active offer.' USING ERRCODE = '23514';
  END IF;

  IF v_booking.offer_expires_at IS NULL OR v_booking.offer_expires_at <= now() THEN
    UPDATE public.session_bookings SET status = 'offer_expired' WHERE id = p_booking_id;
    PERFORM app_private.promote_session_waitlist(v_booking.session_id);
    RAISE EXCEPTION 'OFFER_EXPIRED: Your 2-hour booking offer has expired.' USING ERRCODE = '23514';
  END IF;

  IF NOT app_private.can_book_session(v_uid) THEN
    RAISE EXCEPTION 'MEMBERSHIP_REQUIRED: Active membership required to confirm offer.' USING ERRCODE = '42501';
  END IF;

  IF app_private.upcoming_confirmed_booking_count(v_uid) >= 3 THEN
    RAISE EXCEPTION 'SESSION_BOOKING_LIMIT_REACHED: Maximum 3 upcoming confirmed session bookings allowed.'
      USING ERRCODE = '23514';
  END IF;

  UPDATE public.session_bookings
     SET status = 'booked',
         confirmed_at = now()
   WHERE id = p_booking_id
   RETURNING * INTO v_booking;

  INSERT INTO public.audit_logs (
    organization_id, branch_id, actor_id, actor_role, log_category,
    action, entity_type, entity_id, metadata_jsonb
  ) VALUES (
    v_booking.organization_id, v_booking.branch_id, v_uid, 'customer', 'operational',
    'session.waitlist_accepted', 'session_bookings', v_booking.id,
    jsonb_build_object('session_id', v_booking.session_id)
  );

  RETURN v_booking;
END;
$$;

-- -----------------------------------------------------------------------------
-- 3. rpc_cancel_session_booking (6h cutoff for customer; auto-promotes FIFO)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.rpc_cancel_session_booking(
  p_booking_id UUID,
  p_reason TEXT DEFAULT NULL
)
RETURNS public.session_bookings
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_booking public.session_bookings%ROWTYPE;
  v_session public.club_sessions%ROWTYPE;
  v_is_admin BOOLEAN;
  v_prev_status public.booking_status;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHENTICATED: Login required.' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_booking FROM public.session_bookings WHERE id = p_booking_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_FOUND: Booking not found.' USING ERRCODE = 'P0002';
  END IF;

  v_is_admin := app_private.can_access_branch(v_booking.organization_id, v_booking.branch_id);
  IF v_booking.customer_id <> v_uid AND NOT v_is_admin THEN
    RAISE EXCEPTION 'FORBIDDEN: Not permitted to cancel this booking.' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_session FROM public.club_sessions WHERE id = v_booking.session_id FOR UPDATE;
  SELECT * INTO v_booking FROM public.session_bookings WHERE id = p_booking_id FOR UPDATE;
  v_prev_status := v_booking.status;

  IF v_prev_status NOT IN ('booked', 'waitlisted', 'offered') THEN
    RAISE EXCEPTION 'INVALID_STATE: Booking cannot be cancelled.' USING ERRCODE = '23514';
  END IF;

  IF NOT v_is_admin AND v_prev_status = 'booked'
     AND v_session.starts_at - make_interval(hours => v_session.cancellation_cutoff_hours) < now() THEN
    RAISE EXCEPTION 'SESSION_CANCEL_CUTOFF_PASSED: Cancellations must be made at least % hours before the session.',
      v_session.cancellation_cutoff_hours
      USING ERRCODE = '23514';
  END IF;

  UPDATE public.session_bookings
     SET status = 'cancelled',
         cancelled_at = now(),
         cancellation_reason = left(trim(COALESCE(p_reason, '')), 500)
   WHERE id = p_booking_id
   RETURNING * INTO v_booking;

  INSERT INTO public.audit_logs (
    organization_id, branch_id, actor_id, actor_role, log_category,
    action, entity_type, entity_id, metadata_jsonb
  ) VALUES (
    v_booking.organization_id, v_booking.branch_id, v_uid,
    CASE WHEN v_is_admin THEN 'branch_admin'::public.app_role ELSE 'customer'::public.app_role END,
    'operational',
    CASE WHEN v_is_admin AND v_booking.customer_id <> v_uid THEN 'session.admin_cancel' ELSE 'session.cancelled' END,
    'session_bookings', v_booking.id,
    jsonb_build_object('session_id', v_booking.session_id, 'reason', COALESCE(p_reason, ''))
  );

  IF v_prev_status IN ('booked', 'offered') THEN
    PERFORM app_private.promote_session_waitlist(v_booking.session_id);
  END IF;

  RETURN v_booking;
END;
$$;

-- -----------------------------------------------------------------------------
-- 4. rpc_admin_override_booking (mandatory reason, always audited)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.rpc_admin_override_booking(
  p_session_id UUID,
  p_customer_id UUID,
  p_action TEXT,
  p_reason TEXT
)
RETURNS public.session_bookings
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_session public.club_sessions%ROWTYPE;
  v_booking public.session_bookings%ROWTYPE;
BEGIN
  IF p_reason IS NULL OR char_length(trim(p_reason)) = 0 THEN
    RAISE EXCEPTION 'VALIDATION_ERROR: A reason is mandatory for admin overrides.' USING ERRCODE = '22023';
  END IF;

  SELECT * INTO v_session FROM public.club_sessions WHERE id = p_session_id FOR UPDATE;
  IF NOT FOUND OR NOT app_private.can_access_branch(v_session.organization_id, v_session.branch_id) THEN
    RAISE EXCEPTION 'FORBIDDEN: Admin (aal2) access required for this session branch.' USING ERRCODE = '42501';
  END IF;

  IF p_action = 'book' THEN
    INSERT INTO public.session_bookings (
      organization_id, branch_id, session_id, customer_id, status, booked_at, confirmed_at
    ) VALUES (
      v_session.organization_id, v_session.branch_id, p_session_id, p_customer_id, 'booked', now(), now()
    )
    RETURNING * INTO v_booking;
  ELSIF p_action = 'cancel' THEN
    UPDATE public.session_bookings
       SET status = 'cancelled', cancelled_at = now(), cancellation_reason = left(trim(p_reason), 500)
     WHERE session_id = p_session_id
       AND customer_id = p_customer_id
       AND status IN ('booked', 'waitlisted', 'offered')
     RETURNING * INTO v_booking;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'NOT_FOUND: No active booking found to override.' USING ERRCODE = 'P0002';
    END IF;
    PERFORM app_private.promote_session_waitlist(p_session_id);
  ELSE
    RAISE EXCEPTION 'VALIDATION_ERROR: action must be book or cancel.' USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.audit_logs (
    organization_id, branch_id, actor_id, log_category, action, entity_type, entity_id,
    metadata_jsonb
  ) VALUES (
    v_session.organization_id, v_session.branch_id, v_uid, 'operational',
    'session.admin_override_' || p_action, 'session_bookings', v_booking.id,
    jsonb_build_object('session_id', p_session_id, 'customer_id', p_customer_id, 'reason', trim(p_reason))
  );

  RETURN v_booking;
END;
$$;

-- -----------------------------------------------------------------------------
-- 5. rpc_checkin_session_booking (assigned session coach or branch/org admin)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.rpc_checkin_session_booking(
  p_booking_id UUID,
  p_status public.booking_status
)
RETURNS public.session_bookings
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_booking public.session_bookings%ROWTYPE;
  v_session public.club_sessions%ROWTYPE;
BEGIN
  IF p_status NOT IN ('attended', 'no_show') THEN
    RAISE EXCEPTION 'VALIDATION_ERROR: Status must be attended or no_show.' USING ERRCODE = '22023';
  END IF;

  SELECT * INTO v_booking FROM public.session_bookings WHERE id = p_booking_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_FOUND: Booking not found.' USING ERRCODE = 'P0002';
  END IF;

  SELECT * INTO v_session FROM public.club_sessions WHERE id = v_booking.session_id;
  IF NOT (
    app_private.can_access_branch(v_session.organization_id, v_session.branch_id)
    OR v_session.coach_id = v_uid
  ) THEN
    RAISE EXCEPTION 'FORBIDDEN: Only assigned coach or branch/org admin may mark attendance.'
      USING ERRCODE = '42501';
  END IF;

  UPDATE public.session_bookings
     SET status = p_status, checked_in_at = now(), checked_in_by = v_uid
   WHERE id = p_booking_id
   RETURNING * INTO v_booking;

  RETURN v_booking;
END;
$$;

-- -----------------------------------------------------------------------------
-- 6. rpc_register_event (FREE events / categories only; atomic bib allocation)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.rpc_register_event(
  p_event_id UUID,
  p_category_id UUID DEFAULT NULL
)
RETURNS public.event_registrations
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_org_id UUID;
  v_home_branch_id UUID;
  v_event public.events%ROWTYPE;
  v_category public.event_categories%ROWTYPE;
  v_fee BIGINT := 0;
  v_active_count INTEGER;
  v_cat_count INTEGER;
  v_bib TEXT;
  v_reg public.event_registrations%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHENTICATED: Login required.' USING ERRCODE = '42501';
  END IF;

  SELECT p.organization_id, p.home_branch_id
    INTO v_org_id, v_home_branch_id
  FROM public.profiles p
  WHERE p.id = v_uid AND p.status = 'active';

  IF v_org_id IS NULL OR v_home_branch_id IS NULL THEN
    RAISE EXCEPTION 'FORBIDDEN: Active customer profile required.' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_event FROM public.events WHERE id = p_event_id FOR UPDATE;
  IF NOT FOUND OR v_event.organization_id <> v_org_id OR v_event.status <> 'published' THEN
    RAISE EXCEPTION 'NOT_FOUND: Published event not found.' USING ERRCODE = 'P0002';
  END IF;

  IF v_event.branch_id IS NOT NULL AND v_event.branch_id <> v_home_branch_id THEN
    RAISE EXCEPTION 'FORBIDDEN: Event is restricted to another branch.' USING ERRCODE = '42501';
  END IF;

  IF p_category_id IS NOT NULL THEN
    SELECT * INTO v_category FROM public.event_categories
    WHERE id = p_category_id AND event_id = p_event_id AND is_active = true
    FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'NOT_FOUND: Event category not found.' USING ERRCODE = 'P0002';
    END IF;
    v_fee := v_category.fee_minor;
  END IF;

  IF v_event.is_paid OR v_fee > 0 THEN
    RAISE EXCEPTION 'PAYMENT_REQUIRED: Paid events must use checkout (event-create-order).'
      USING ERRCODE = '23514';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.event_registrations r
    WHERE r.event_id = p_event_id AND r.customer_id = v_uid AND r.status <> 'cancelled'
  ) THEN
    RAISE EXCEPTION 'DUPLICATE_REGISTRATION: Already registered for this event.'
      USING ERRCODE = '23505';
  END IF;

  IF v_event.capacity IS NOT NULL THEN
    SELECT COUNT(*)::INTEGER INTO v_active_count
    FROM public.event_registrations r
    WHERE r.event_id = p_event_id AND r.status <> 'cancelled';
    IF v_active_count >= v_event.capacity THEN
      RAISE EXCEPTION 'EVENT_FULL: Event registration capacity reached.' USING ERRCODE = '23514';
    END IF;
  END IF;

  IF p_category_id IS NOT NULL AND v_category.capacity IS NOT NULL THEN
    SELECT COUNT(*)::INTEGER INTO v_cat_count
    FROM public.event_registrations r
    WHERE r.event_id = p_event_id AND r.category_id = p_category_id AND r.status <> 'cancelled';
    IF v_cat_count >= v_category.capacity THEN
      RAISE EXCEPTION 'EVENT_CATEGORY_FULL: Category capacity reached.' USING ERRCODE = '23514';
    END IF;
  END IF;

  v_bib := app_private.allocate_event_bib(p_event_id, p_category_id);

  INSERT INTO public.event_registrations (
    organization_id, event_id, category_id, branch_id, customer_id,
    status, fee_minor_snapshot, currency_snapshot, bib_number
  ) VALUES (
    v_org_id, p_event_id, p_category_id, v_home_branch_id, v_uid,
    'registered', 0, 'INR', v_bib
  )
  RETURNING * INTO v_reg;

  INSERT INTO public.audit_logs (
    organization_id, branch_id, actor_id, actor_role, log_category,
    action, entity_type, entity_id, metadata_jsonb
  ) VALUES (
    v_org_id, v_home_branch_id, v_uid, 'customer', 'operational',
    'event.registered', 'event_registrations', v_reg.id,
    jsonb_build_object('event_id', p_event_id, 'bib_number', v_bib)
  );

  RETURN v_reg;
END;
$$;

-- -----------------------------------------------------------------------------
-- 7. rpc_cancel_event_registration (>=48h immediate; <48h approval request)
--    NO refund under confirmed OD-03 Option A.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.rpc_cancel_event_registration(
  p_registration_id UUID,
  p_reason TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_reg public.event_registrations%ROWTYPE;
  v_event public.events%ROWTYPE;
  v_req_id UUID;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHENTICATED: Login required.' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_reg FROM public.event_registrations WHERE id = p_registration_id FOR UPDATE;
  IF NOT FOUND OR v_reg.customer_id <> v_uid THEN
    RAISE EXCEPTION 'NOT_FOUND: Registration not found.' USING ERRCODE = 'P0002';
  END IF;

  IF v_reg.status NOT IN ('registered', 'pending_payment') THEN
    RAISE EXCEPTION 'INVALID_STATE: Registration cannot be cancelled directly.' USING ERRCODE = '23514';
  END IF;

  SELECT * INTO v_event FROM public.events WHERE id = v_reg.event_id;

  IF v_event.starts_at - make_interval(hours => v_event.cancellation_cutoff_hours) >= now() THEN
    UPDATE public.event_registrations
       SET status = 'cancelled', cancelled_at = now()
     WHERE id = p_registration_id;

    INSERT INTO public.audit_logs (
      organization_id, branch_id, actor_id, actor_role, log_category,
      action, entity_type, entity_id, metadata_jsonb
    ) VALUES (
      v_reg.organization_id, v_reg.branch_id, v_uid, 'customer', 'operational',
      'event.registration_cancelled', 'event_registrations', v_reg.id,
      jsonb_build_object('event_id', v_event.id, 'refund_policy', 'no_refund_od03_option_a')
    );

    RETURN jsonb_build_object('status', 'cancelled', 'refund_issued', false);
  END IF;

  IF p_reason IS NULL OR char_length(trim(p_reason)) = 0 THEN
    RAISE EXCEPTION 'REASON_REQUIRED: Reason is mandatory for cancellations within % hours of event.',
      v_event.cancellation_cutoff_hours
      USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.event_cancellation_requests (
    organization_id, branch_id, event_id, registration_id, customer_id, reason
  ) VALUES (
    v_reg.organization_id, v_event.branch_id, v_event.id, v_reg.id, v_uid, trim(p_reason)
  )
  RETURNING id INTO v_req_id;

  UPDATE public.event_registrations
     SET status = 'cancellation_requested'
   WHERE id = p_registration_id;

  RETURN jsonb_build_object(
    'status', 'cancellation_requested',
    'request_id', v_req_id,
    'refund_issued', false
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 8. rpc_decide_event_cancellation (organizer approves/rejects <48h request)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.rpc_decide_event_cancellation(
  p_request_id UUID,
  p_approve BOOLEAN,
  p_notes TEXT DEFAULT NULL
)
RETURNS public.event_cancellation_requests
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_req public.event_cancellation_requests%ROWTYPE;
BEGIN
  SELECT * INTO v_req FROM public.event_cancellation_requests WHERE id = p_request_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_FOUND: Cancellation request not found.' USING ERRCODE = 'P0002';
  END IF;

  IF NOT (
    app_private.is_org_admin()
    OR (v_req.branch_id IS NOT NULL AND app_private.is_branch_admin(v_req.branch_id))
  ) THEN
    RAISE EXCEPTION 'FORBIDDEN: Authorized event organizer (aal2) required.' USING ERRCODE = '42501';
  END IF;

  IF v_req.status <> 'pending' THEN
    RAISE EXCEPTION 'CONFLICT: Request has already been decided.' USING ERRCODE = '23514';
  END IF;

  UPDATE public.event_cancellation_requests
     SET status = CASE WHEN p_approve THEN 'approved'::public.cancellation_request_status ELSE 'rejected'::public.cancellation_request_status END,
         decided_by = v_uid,
         decision_notes = left(trim(COALESCE(p_notes, '')), 500),
         decided_at = now()
   WHERE id = p_request_id
   RETURNING * INTO v_req;

  UPDATE public.event_registrations
     SET status = CASE WHEN p_approve THEN 'cancelled'::public.event_registration_status ELSE 'registered'::public.event_registration_status END,
         cancelled_at = CASE WHEN p_approve THEN now() ELSE NULL END
   WHERE id = v_req.registration_id;

  INSERT INTO public.notifications (
    organization_id, branch_id, recipient_id, channel, notification_type, title, body, data_jsonb
  ) VALUES (
    v_req.organization_id, v_req.branch_id, v_req.customer_id, 'in_app',
    'event_cancellation_decision',
    CASE WHEN p_approve THEN 'Cancellation request approved' ELSE 'Cancellation request declined' END,
    CASE WHEN p_approve
      THEN 'Your late cancellation request was approved. Per OD-03, registrations are non-refundable.'
      ELSE 'Your late cancellation request could not be approved.'
    END,
    jsonb_build_object('event_id', v_req.event_id, 'request_id', v_req.id)
  );

  RETURN v_req;
END;
$$;

-- -----------------------------------------------------------------------------
-- 9. rpc_cancel_event_by_organizer (notifies ALL registered participants!)
--    NO refund under confirmed OD-03 Option A.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.rpc_cancel_event_by_organizer(
  p_event_id UUID,
  p_reason TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_event public.events%ROWTYPE;
  v_reg RECORD;
  v_notified INTEGER := 0;
BEGIN
  IF p_reason IS NULL OR char_length(trim(p_reason)) = 0 THEN
    RAISE EXCEPTION 'VALIDATION_ERROR: Cancellation reason is mandatory.' USING ERRCODE = '22023';
  END IF;

  SELECT * INTO v_event FROM public.events WHERE id = p_event_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_FOUND: Event not found.' USING ERRCODE = 'P0002';
  END IF;

  IF NOT (
    app_private.is_org_admin()
    OR (v_event.branch_id IS NOT NULL AND app_private.is_branch_admin(v_event.branch_id))
  ) THEN
    RAISE EXCEPTION 'FORBIDDEN: Authorized organizer (aal2) required.' USING ERRCODE = '42501';
  END IF;

  UPDATE public.events
     SET status = 'cancelled',
         cancelled_reason = left(trim(p_reason), 500)
   WHERE id = p_event_id;

  FOR v_reg IN
    SELECT id, customer_id, branch_id
    FROM public.event_registrations
    WHERE event_id = p_event_id
      AND status IN ('pending_payment', 'registered', 'waitlisted', 'cancellation_requested')
    FOR UPDATE
  LOOP
    UPDATE public.event_registrations
       SET status = 'cancelled', cancelled_at = now()
     WHERE id = v_reg.id;

    INSERT INTO public.notifications (
      organization_id, branch_id, recipient_id, channel, notification_type, title, body, data_jsonb
    ) VALUES (
      v_event.organization_id, v_reg.branch_id, v_reg.customer_id, 'in_app',
      'event_cancelled_by_organizer',
      'Event cancelled: ' || v_event.title,
      'This event has been cancelled by the organizer. Reason: ' || left(trim(p_reason), 200),
      jsonb_build_object('event_id', v_event.id, 'registration_id', v_reg.id)
    );

    v_notified := v_notified + 1;
  END LOOP;

  INSERT INTO public.audit_logs (
    organization_id, branch_id, actor_id, log_category, action, entity_type, entity_id,
    metadata_jsonb
  ) VALUES (
    v_event.organization_id, v_event.branch_id, v_uid, 'operational',
    'event.cancelled_by_organizer', 'events', v_event.id,
    jsonb_build_object('notified_count', v_notified, 'refund_policy', 'no_refund_od03_option_a')
  );

  RETURN jsonb_build_object(
    'event_id', v_event.id,
    'status', 'cancelled',
    'notified_participants', v_notified,
    'refunds_issued', 0
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 10. service_role-only RPCs (cron waitlist sweep + paid event settlement)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_run_waitlist_offer_sweep()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_row RECORD;
  v_expired_count INTEGER := 0;
  v_promoted_total INTEGER := 0;
BEGIN
  FOR v_row IN
    SELECT DISTINCT session_id
    FROM public.session_bookings
    WHERE status = 'offered' AND offer_expires_at <= now()
  LOOP
    PERFORM 1 FROM public.club_sessions WHERE id = v_row.session_id FOR UPDATE;

    WITH expired AS (
      UPDATE public.session_bookings
         SET status = 'offer_expired'
       WHERE session_id = v_row.session_id
         AND status = 'offered'
         AND offer_expires_at <= now()
       RETURNING id
    )
    SELECT v_expired_count + COUNT(*)::INTEGER INTO v_expired_count FROM expired;

    v_promoted_total := v_promoted_total + app_private.promote_session_waitlist(v_row.session_id);
  END LOOP;

  RETURN jsonb_build_object(
    'expired_offers', v_expired_count,
    'promoted_offers', v_promoted_total
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_settle_verified_event_payment(
  p_provider TEXT,
  p_provider_order_id TEXT,
  p_provider_payment_id TEXT,
  p_amount_minor BIGINT,
  p_currency CHAR(3),
  p_payload_jsonb JSONB DEFAULT '{}'::jsonb
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order public.payment_orders%ROWTYPE;
  v_reg public.event_registrations%ROWTYPE;
  v_bib TEXT;
  v_receipt_no TEXT;
BEGIN
  SELECT * INTO v_order
  FROM public.payment_orders
  WHERE provider = p_provider AND provider_order_id = p_provider_order_id
  FOR UPDATE;

  IF NOT FOUND OR v_order.purpose <> 'event_registration' OR v_order.event_registration_id IS NULL THEN
    RAISE EXCEPTION 'EVENT_ORDER_NOT_FOUND: Matching event payment order not found.' USING ERRCODE = 'P0002';
  END IF;

  IF v_order.status = 'paid' THEN
    RETURN jsonb_build_object('status', 'already_settled', 'event_registration_id', v_order.event_registration_id);
  END IF;

  IF v_order.amount_minor <> p_amount_minor OR v_order.currency <> p_currency THEN
    RAISE EXCEPTION 'AMOUNT_MISMATCH: Verified payment does not match server order total.' USING ERRCODE = '23514';
  END IF;

  SELECT * INTO v_reg FROM public.event_registrations WHERE id = v_order.event_registration_id FOR UPDATE;
  v_bib := app_private.allocate_event_bib(v_reg.event_id, v_reg.category_id);
  v_receipt_no := public.fn_next_document_number(v_order.organization_id, 'payment_receipt', 'RCPT');

  INSERT INTO public.payments (
    organization_id, branch_id, customer_id, membership_id, event_registration_id,
    payment_order_id, document_type, receipt_number, method, provider,
    provider_payment_id, provider_signature_verified, subtotal_minor, tax_minor,
    tax_rate_bps_snapshot, amount_minor, currency, status, verified_at
  ) VALUES (
    v_order.organization_id, v_order.branch_id, v_order.customer_id, NULL, v_reg.id,
    v_order.id, 'payment_receipt', v_receipt_no, 'online_gateway', p_provider,
    p_provider_payment_id, true, v_order.subtotal_minor, v_order.tax_minor,
    v_order.tax_rate_bps_snapshot, v_order.amount_minor, v_order.currency, 'captured', now()
  );

  UPDATE public.payment_orders SET status = 'paid' WHERE id = v_order.id;

  UPDATE public.event_registrations
     SET status = 'registered',
         bib_number = v_bib
   WHERE id = v_reg.id;

  INSERT INTO public.notifications (
    organization_id, branch_id, recipient_id, channel, notification_type, title, body, data_jsonb
  ) VALUES (
    v_reg.organization_id, v_reg.branch_id, v_reg.customer_id, 'in_app',
    'event_registration_confirmed',
    'Event registration confirmed',
    CASE WHEN v_bib IS NOT NULL
      THEN 'Payment verified! Your bib number is ' || v_bib || '.'
      ELSE 'Payment verified! Your event registration is confirmed.'
    END,
    jsonb_build_object('event_id', v_reg.event_id, 'registration_id', v_reg.id, 'bib_number', v_bib)
  );

  RETURN jsonb_build_object(
    'status', 'settled',
    'event_registration_id', v_reg.id,
    'bib_number', v_bib,
    'receipt_number', v_receipt_no
  );
END;
$$;

-- Lock down execute privileges
REVOKE ALL ON FUNCTION public.rpc_book_club_session(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rpc_book_club_session(UUID) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.rpc_accept_waitlist_offer(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rpc_accept_waitlist_offer(UUID) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.rpc_cancel_session_booking(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rpc_cancel_session_booking(UUID, TEXT) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.rpc_admin_override_booking(UUID, UUID, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rpc_admin_override_booking(UUID, UUID, TEXT, TEXT) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.rpc_checkin_session_booking(UUID, public.booking_status) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rpc_checkin_session_booking(UUID, public.booking_status) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.rpc_register_event(UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rpc_register_event(UUID, UUID) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.rpc_cancel_event_registration(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rpc_cancel_event_registration(UUID, TEXT) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.rpc_decide_event_cancellation(UUID, BOOLEAN, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rpc_decide_event_cancellation(UUID, BOOLEAN, TEXT) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.rpc_cancel_event_by_organizer(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rpc_cancel_event_by_organizer(UUID, TEXT) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.fn_run_waitlist_offer_sweep() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_run_waitlist_offer_sweep() TO service_role;

REVOKE ALL ON FUNCTION public.fn_settle_verified_event_payment(TEXT, TEXT, TEXT, BIGINT, CHAR, JSONB)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_settle_verified_event_payment(TEXT, TEXT, TEXT, BIGINT, CHAR, JSONB)
  TO service_role;
