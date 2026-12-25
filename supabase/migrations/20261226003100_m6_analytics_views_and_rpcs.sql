-- =============================================================================
-- Migration: 20261226003100_m6_analytics_views_and_rpcs.sql
-- Purpose:   SECURITY INVOKER analytics views (exact verified columns from
--            migrations 0001-0029, Option A1 NO-refund, Option B1 challenges
--            deferred) + transactional DPDP/deletion/age-attestation RPCs.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. SECURITY INVOKER Analytics Views (RLS automatically scopes caller rows)
-- -----------------------------------------------------------------------------

-- 1a. Membership status & period metrics (frozen strictly separate from active)
CREATE VIEW public.analytics_branch_membership_summary
WITH (security_invoker = true)
AS
SELECT
  m.organization_id,
  m.branch_id,
  COUNT(*) FILTER (
    WHERE m.status = 'active' AND now() >= m.starts_at AND now() < m.ends_at
  )::INTEGER AS active_count,
  COUNT(*) FILTER (
    WHERE m.status = 'grace' AND (m.grace_ends_at IS NULL OR now() < m.grace_ends_at)
  )::INTEGER AS grace_count,
  COUNT(*) FILTER (
    WHERE m.status = 'frozen'
  )::INTEGER AS frozen_count,
  COUNT(*) FILTER (
    WHERE m.status = 'expired'
       OR (m.status = 'grace' AND m.grace_ends_at IS NOT NULL AND now() >= m.grace_ends_at)
  )::INTEGER AS expired_count,
  COUNT(*) FILTER (
    WHERE m.source IN ('manual_admin', 'online_purchase') AND m.status <> 'pending_payment'
  )::INTEGER AS new_count_all_time,
  COUNT(*) FILTER (
    WHERE m.source = 'renewal' AND m.status IN ('active', 'grace', 'frozen', 'expired')
  )::INTEGER AS renewals_all_time
FROM public.memberships m
GROUP BY m.organization_id, m.branch_id;

-- 1b. Management cash collections (NOT statutory accounting revenue!)
--     Option A1: completed_refunds_minor = 0, net_collections_minor = gross.
CREATE VIEW public.analytics_collections_daily
WITH (security_invoker = true)
AS
SELECT
  p.organization_id,
  p.branch_id,
  (p.verified_at AT TIME ZONE 'Asia/Kolkata')::date AS collection_date,
  p.currency,
  p.method,
  CASE
    WHEN p.membership_id IS NOT NULL THEN 'membership'
    ELSE 'event'
  END AS revenue_source,
  (p.method = 'online_gateway') AS is_online,
  p.status,
  COUNT(*)::INTEGER AS payment_count,
  COALESCE(SUM(p.subtotal_minor) FILTER (WHERE p.status = 'captured'), 0)::BIGINT AS subtotal_minor,
  COALESCE(SUM(p.tax_minor) FILTER (WHERE p.status = 'captured'), 0)::BIGINT AS tax_minor,
  COALESCE(SUM(p.amount_minor) FILTER (WHERE p.status = 'captured'), 0)::BIGINT AS gross_collections_minor,
  0::BIGINT AS completed_refunds_minor,
  COALESCE(SUM(p.amount_minor) FILTER (WHERE p.status = 'captured'), 0)::BIGINT AS net_collections_minor,
  'N/A — Strict NO-Refund Policy'::TEXT AS refund_policy_label
FROM public.payments p
GROUP BY
  p.organization_id,
  p.branch_id,
  (p.verified_at AT TIME ZONE 'Asia/Kolkata')::date,
  p.currency,
  p.method,
  CASE WHEN p.membership_id IS NOT NULL THEN 'membership' ELSE 'event' END,
  (p.method = 'online_gateway'),
  p.status;

-- 1c. Club session booking & verified attendance summary (cancelled excluded)
CREATE VIEW public.analytics_session_attendance
WITH (security_invoker = true)
AS
SELECT
  cs.organization_id,
  cs.branch_id,
  cs.id AS session_id,
  cs.starts_at,
  cs.capacity,
  cs.status AS session_status,
  COUNT(sb.id) FILTER (WHERE sb.status IN ('booked', 'attended', 'no_show'))::INTEGER AS confirmed_bookings,
  COUNT(sb.id) FILTER (WHERE sb.status = 'attended')::INTEGER AS verified_attendance,
  COUNT(sb.id) FILTER (WHERE sb.status = 'no_show')::INTEGER AS no_show_count,
  COUNT(sb.id) FILTER (WHERE sb.status = 'waitlisted')::INTEGER AS waitlisted_count,
  ROUND(
    (COUNT(sb.id) FILTER (WHERE sb.status = 'attended')::NUMERIC
      / NULLIF(COUNT(sb.id) FILTER (WHERE sb.status IN ('booked', 'attended', 'no_show')), 0)) * 100,
    2
  ) AS attendance_rate_pct
FROM public.club_sessions cs
LEFT JOIN public.session_bookings sb ON sb.session_id = cs.id
GROUP BY cs.organization_id, cs.branch_id, cs.id, cs.starts_at, cs.capacity, cs.status;

-- 1d. Event registration & verified participation (unconfirmed/cancelled excluded)
CREATE VIEW public.analytics_event_participation
WITH (security_invoker = true)
AS
SELECT
  er.organization_id,
  er.branch_id,
  er.event_id,
  COUNT(*) FILTER (WHERE er.status IN ('registered', 'checked_in', 'completed'))::INTEGER AS confirmed_registrations,
  COUNT(*) FILTER (WHERE er.status IN ('checked_in', 'completed'))::INTEGER AS verified_participation
FROM public.event_registrations er
GROUP BY er.organization_id, er.branch_id, er.event_id;

-- 1e. Rewards & Option B1 challenge completions (zero inferred enrolments!)
CREATE VIEW public.analytics_rewards_summary
WITH (security_invoker = true)
AS
SELECT
  pl.organization_id,
  pl.branch_id,
  COALESCE(SUM(pl.points_delta) FILTER (WHERE pl.entry_type = 'earn'), 0)::BIGINT AS points_issued,
  COALESCE(ABS(SUM(pl.points_delta) FILTER (WHERE pl.entry_type = 'redeem')), 0)::BIGINT AS points_redeemed,
  COUNT(*) FILTER (
    WHERE pl.entry_type = 'earn' AND rr.action_code = 'challenge_completed'
  )::INTEGER AS verified_challenge_completions,
  'N/A — Module Deferred'::TEXT AS challenge_enrolments_label
FROM public.point_ledger pl
LEFT JOIN public.reward_rules rr ON rr.id = pl.rule_id
GROUP BY pl.organization_id, pl.branch_id;

-- -----------------------------------------------------------------------------
-- 2. Scoped Analytics Summary RPC (returns management KPIs + Option A1/B1 labels)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.rpc_get_analytics_summary(
  p_branch_id UUID DEFAULT NULL,
  p_date_from TIMESTAMPTZ DEFAULT (now() - interval '30 days'),
  p_date_to TIMESTAMPTZ DEFAULT now(),
  p_plan_id UUID DEFAULT NULL,
  p_payment_status public.payment_status DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_org_id UUID := app_private.current_org_id();
  v_is_org BOOLEAN := app_private.is_org_admin();
  v_target_branch UUID := p_branch_id;
  v_memberships JSONB;
  v_collections JSONB;
  v_pending_minor BIGINT := 0;
  v_failed_minor BIGINT := 0;
  v_failed_count INTEGER := 0;
  v_redemptions_ok INTEGER := 0;
  v_challenge_done INTEGER := 0;
  v_sessions JSONB;
  v_events JSONB;
  v_points_issued BIGINT := 0;
  v_points_redeemed BIGINT := 0;
BEGIN
  IF v_org_id IS NULL OR NOT app_private.is_mfa_verified() THEN
    RAISE EXCEPTION 'FORBIDDEN: Authenticated admin (aal2) required.' USING ERRCODE = '42501';
  END IF;

  IF NOT v_is_org THEN
    IF v_target_branch IS NULL OR NOT app_private.is_branch_admin(v_target_branch) THEN
      RAISE EXCEPTION 'FORBIDDEN: Branch admins must query their own assigned branch only.'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  SELECT jsonb_build_object(
    'active', COUNT(*) FILTER (WHERE m.status = 'active' AND now() >= m.starts_at AND now() < m.ends_at),
    'grace', COUNT(*) FILTER (WHERE m.status = 'grace' AND (m.grace_ends_at IS NULL OR now() < m.grace_ends_at)),
    'frozen', COUNT(*) FILTER (WHERE m.status = 'frozen'),
    'expired', COUNT(*) FILTER (WHERE m.status = 'expired' OR (m.status = 'grace' AND m.grace_ends_at IS NOT NULL AND now() >= m.grace_ends_at)),
    'new_in_period', COUNT(*) FILTER (WHERE m.source IN ('manual_admin', 'online_purchase') AND m.status <> 'pending_payment' AND m.starts_at BETWEEN p_date_from AND p_date_to),
    'renewals_in_period', COUNT(*) FILTER (WHERE m.source = 'renewal' AND m.status IN ('active', 'grace', 'frozen', 'expired') AND m.starts_at BETWEEN p_date_from AND p_date_to),
    'renewal_rate_pct', ROUND(
      (COUNT(*) FILTER (WHERE m.renewed_from_membership_id IS NOT NULL AND m.starts_at BETWEEN p_date_from AND p_date_to)::NUMERIC
        / NULLIF(COUNT(*) FILTER (WHERE m.ends_at BETWEEN p_date_from AND p_date_to AND m.status IN ('active', 'grace', 'frozen', 'expired')), 0)) * 100,
      2
    )
  ) INTO v_memberships
  FROM public.memberships m
  WHERE m.organization_id = v_org_id
    AND (v_target_branch IS NULL OR m.branch_id = v_target_branch)
    AND (p_plan_id IS NULL OR m.plan_id = p_plan_id);

  SELECT jsonb_build_object(
    'metric_disclaimer', 'Management cash-collection metrics (not statutory accounting revenue).',
    'currency', 'INR',
    'gross_collections_minor', COALESCE(SUM(p.amount_minor) FILTER (WHERE p.status = 'captured'), 0),
    'subtotal_minor', COALESCE(SUM(p.subtotal_minor) FILTER (WHERE p.status = 'captured'), 0),
    'tax_minor', COALESCE(SUM(p.tax_minor) FILTER (WHERE p.status = 'captured'), 0),
    'completed_refunds_minor', 0,
    'refund_policy_label', 'N/A — Strict NO-Refund Policy',
    'net_collections_minor', COALESCE(SUM(p.amount_minor) FILTER (WHERE p.status = 'captured'), 0),
    'membership_collections_minor', COALESCE(SUM(p.amount_minor) FILTER (WHERE p.status = 'captured' AND p.membership_id IS NOT NULL), 0),
    'event_collections_minor', COALESCE(SUM(p.amount_minor) FILTER (WHERE p.status = 'captured' AND p.event_registration_id IS NOT NULL), 0),
    'offline_collections_minor', COALESCE(SUM(p.amount_minor) FILTER (WHERE p.status = 'captured' AND p.method <> 'online_gateway'), 0),
    'online_collections_minor', COALESCE(SUM(p.amount_minor) FILTER (WHERE p.status = 'captured' AND p.method = 'online_gateway'), 0)
  ) INTO v_collections
  FROM public.payments p
  WHERE p.organization_id = v_org_id
    AND (v_target_branch IS NULL OR p.branch_id = v_target_branch)
    AND p.verified_at BETWEEN p_date_from AND p_date_to
    AND (p_payment_status IS NULL OR p.status = p_payment_status);

  SELECT COALESCE(SUM(po.amount_minor), 0)::BIGINT INTO v_pending_minor
  FROM public.payment_orders po
  WHERE po.organization_id = v_org_id
    AND (v_target_branch IS NULL OR po.branch_id = v_target_branch)
    AND po.status IN ('created', 'pending')
    AND po.created_at BETWEEN p_date_from AND p_date_to;

  SELECT COUNT(*)::INTEGER, COALESCE(SUM(p.amount_minor), 0)::BIGINT
    INTO v_failed_count, v_failed_minor
  FROM public.payments p
  WHERE p.organization_id = v_org_id
    AND (v_target_branch IS NULL OR p.branch_id = v_target_branch)
    AND p.status = 'failed'
    AND p.verified_at BETWEEN p_date_from AND p_date_to;

  SELECT jsonb_build_object(
    'confirmed_bookings', COUNT(*) FILTER (WHERE sb.status IN ('booked', 'attended', 'no_show')),
    'verified_attendance', COUNT(*) FILTER (WHERE sb.status = 'attended'),
    'attendance_rate_pct', ROUND(
      (COUNT(*) FILTER (WHERE sb.status = 'attended')::NUMERIC
        / NULLIF(COUNT(*) FILTER (WHERE sb.status IN ('booked', 'attended', 'no_show')), 0)) * 100,
      2
    )
  ) INTO v_sessions
  FROM public.session_bookings sb
  WHERE sb.organization_id = v_org_id
    AND (v_target_branch IS NULL OR sb.branch_id = v_target_branch)
    AND sb.booked_at BETWEEN p_date_from AND p_date_to;

  SELECT jsonb_build_object(
    'confirmed_registrations', COUNT(*) FILTER (WHERE er.status IN ('registered', 'checked_in', 'completed')),
    'verified_participation', COUNT(*) FILTER (WHERE er.status IN ('checked_in', 'completed'))
  ) INTO v_events
  FROM public.event_registrations er
  WHERE er.organization_id = v_org_id
    AND (v_target_branch IS NULL OR er.branch_id = v_target_branch)
    AND er.registered_at BETWEEN p_date_from AND p_date_to;

  SELECT COUNT(*)::INTEGER INTO v_redemptions_ok
  FROM public.reward_redemptions rr
  WHERE rr.organization_id = v_org_id
    AND (v_target_branch IS NULL OR rr.branch_id = v_target_branch)
    AND rr.status IN ('approved', 'fulfilled')
    AND rr.created_at BETWEEN p_date_from AND p_date_to;

  SELECT
    COALESCE(SUM(pl.points_delta) FILTER (WHERE pl.entry_type = 'earn'), 0)::BIGINT,
    COALESCE(ABS(SUM(pl.points_delta) FILTER (WHERE pl.entry_type = 'redeem')), 0)::BIGINT,
    COUNT(*) FILTER (WHERE pl.entry_type = 'earn' AND rule.action_code = 'challenge_completed')::INTEGER
    INTO v_points_issued, v_points_redeemed, v_challenge_done
  FROM public.point_ledger pl
  LEFT JOIN public.reward_rules rule ON rule.id = pl.rule_id
  WHERE pl.organization_id = v_org_id
    AND (v_target_branch IS NULL OR pl.branch_id = v_target_branch)
    AND pl.created_at BETWEEN p_date_from AND p_date_to;

  RETURN jsonb_build_object(
    'memberships', v_memberships,
    'collections', v_collections || jsonb_build_object(
      'pending_orders_minor', v_pending_minor,
      'failed_payments_count', v_failed_count,
      'failed_payments_minor', v_failed_minor
    ),
    'engagement', jsonb_build_object(
      'sessions', v_sessions,
      'events', v_events,
      'successful_reward_redemptions', v_redemptions_ok,
      'points_issued', v_points_issued,
      'points_redeemed', v_points_redeemed,
      'verified_challenge_completions', v_challenge_done,
      'challenge_enrolments_label', 'N/A — Module Deferred'
    )
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 3. DPDP Age Attestation & Account Deletion RPCs
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.rpc_record_18plus_attestation(
  p_is_18_plus BOOLEAN,
  p_notice_version_id UUID DEFAULT NULL
)
RETURNS public.age_eligibility_attestations
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_org_id UUID := app_private.current_org_id();
  v_row public.age_eligibility_attestations%ROWTYPE;
BEGIN
  IF v_uid IS NULL OR v_org_id IS NULL THEN
    RAISE EXCEPTION 'UNAUTHENTICATED: Login required.' USING ERRCODE = '42501';
  END IF;
  IF p_is_18_plus IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'AGE_ELIGIBILITY_FAILED: Initial release requires users to be 18 years or older.'
      USING ERRCODE = '23514';
  END IF;

  INSERT INTO public.age_eligibility_attestations (
    organization_id, user_id, is_18_plus_confirmed, notice_version_id
  ) VALUES (
    v_org_id, v_uid, true, p_notice_version_id
  )
  ON CONFLICT (user_id) DO UPDATE SET
    is_18_plus_confirmed = true,
    notice_version_id = COALESCE(EXCLUDED.notice_version_id, public.age_eligibility_attestations.notice_version_id),
    attested_at = now()
  RETURNING * INTO v_row;

  RETURN v_row;
END;
$$;

CREATE OR REPLACE FUNCTION public.rpc_submit_account_deletion(
  p_reason_category TEXT DEFAULT 'user_request'
)
RETURNS public.account_deletion_requests
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_org_id UUID;
  v_req public.account_deletion_requests%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHENTICATED: Login required.' USING ERRCODE = '42501';
  END IF;

  SELECT organization_id INTO v_org_id FROM public.profiles WHERE id = v_uid FOR UPDATE;
  IF v_org_id IS NULL THEN
    RAISE EXCEPTION 'NOT_FOUND: Profile not found.' USING ERRCODE = 'P0002';
  END IF;

  -- Block deleting last active org_owner
  IF EXISTS (
    SELECT 1 FROM public.user_role_assignments
    WHERE user_id = v_uid AND organization_id = v_org_id AND role = 'org_owner' AND is_active = true
  ) AND (
    SELECT COUNT(*) FROM public.user_role_assignments
    WHERE organization_id = v_org_id AND role = 'org_owner' AND is_active = true
  ) <= 1 THEN
    RAISE EXCEPTION 'LAST_OWNER_PROTECTED: Assign another active org_owner before requesting deletion.'
      USING ERRCODE = '23514';
  END IF;

  -- Immediate deactivation & device token shutoff
  UPDATE public.profiles
     SET status = 'pending_deletion',
         deletion_requested_at = now()
   WHERE id = v_uid;

  UPDATE public.device_tokens
     SET is_active = false
   WHERE user_id = v_uid AND is_active = true;

  INSERT INTO public.account_deletion_requests (
    organization_id, user_id, status, reason_category,
    requested_at, review_due_at, fulfillment_due_at
  ) VALUES (
    v_org_id, v_uid, 'requested', left(trim(COALESCE(p_reason_category, 'user_request')), 80),
    now(), now() + interval '7 days', now() + interval '30 days'
  )
  RETURNING * INTO v_req;

  INSERT INTO public.audit_logs (
    organization_id, branch_id, actor_id, log_category, action, entity_type, entity_id, metadata_jsonb
  ) VALUES (
    v_org_id, NULL, v_uid, 'security', 'privacy.deletion_requested',
    'account_deletion_requests', v_req.id,
    jsonb_build_object('review_due_at', v_req.review_due_at, 'fulfillment_due_at', v_req.fulfillment_due_at)
  );

  RETURN v_req;
END;
$$;

CREATE OR REPLACE FUNCTION public.rpc_review_account_deletion(
  p_request_id UUID,
  p_decision TEXT,
  p_notes TEXT DEFAULT NULL,
  p_hold_scope TEXT DEFAULT NULL
)
RETURNS public.account_deletion_requests
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_req public.account_deletion_requests%ROWTYPE;
BEGIN
  IF NOT app_private.is_org_admin() THEN
    RAISE EXCEPTION 'FORBIDDEN: Only org_admin or org_owner (aal2) may review deletion requests.'
      USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_req FROM public.account_deletion_requests WHERE id = p_request_id FOR UPDATE;
  IF NOT FOUND OR v_req.status IN ('completed', 'cancelled') THEN
    RAISE EXCEPTION 'INVALID_STATE: Open deletion request not found.' USING ERRCODE = '23514';
  END IF;

  IF p_decision = 'verify_purge' THEN
    UPDATE public.account_deletion_requests
       SET status = 'verified_pending_purge',
           reviewed_by = v_uid,
           reviewed_at = now(),
           review_notes = left(trim(COALESCE(p_notes, '')), 500)
     WHERE id = p_request_id RETURNING * INTO v_req;

  ELSIF p_decision = 'legal_hold' THEN
    INSERT INTO public.legal_holds (
      organization_id, customer_id, hold_scope, reason, placed_by
    ) VALUES (
      v_req.organization_id, v_req.user_id,
      COALESCE(p_hold_scope, 'full_profile'),
      COALESCE(NULLIF(trim(p_notes), ''), 'Statutory legal hold placed during review'),
      v_uid
    );
    UPDATE public.account_deletion_requests
       SET status = 'legal_hold',
           reviewed_by = v_uid,
           reviewed_at = now(),
           review_notes = left(trim(COALESCE(p_notes, '')), 500)
     WHERE id = p_request_id RETURNING * INTO v_req;

  ELSE
    RAISE EXCEPTION 'VALIDATION_ERROR: Unknown decision %', p_decision USING ERRCODE = '22023';
  END IF;

  RETURN v_req;
END;
$$;

-- Service-role execution: scrubs PII, preserves detached statutory financial rows
CREATE OR REPLACE FUNCTION public.fn_complete_account_deletion(p_request_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_req public.account_deletion_requests%ROWTYPE;
BEGIN
  SELECT * INTO v_req FROM public.account_deletion_requests WHERE id = p_request_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_FOUND: Deletion request not found.' USING ERRCODE = 'P0002';
  END IF;
  IF v_req.status = 'completed' THEN
    RETURN jsonb_build_object('status', 'already_completed', 'request_id', v_req.id);
  END IF;
  IF v_req.status <> 'verified_pending_purge' THEN
    RAISE EXCEPTION 'INVALID_STATE: Request must be verified_pending_purge before execution.'
      USING ERRCODE = '23514';
  END IF;

  -- Block purge if a full_profile or dispute legal hold is active
  IF EXISTS (
    SELECT 1 FROM public.legal_holds lh
    WHERE lh.customer_id = v_req.user_id
      AND lh.is_active = true
      AND lh.hold_scope IN ('full_profile', 'dispute')
  ) THEN
    RAISE EXCEPTION 'LEGAL_HOLD_ACTIVE: Cannot purge while a blocking legal hold is active.'
      USING ERRCODE = '23514';
  END IF;

  -- Delete personal wellness, food gallery metadata, feedback, tokens, notifications
  DELETE FROM public.wellness_habit_completions WHERE customer_id = v_req.user_id;
  DELETE FROM public.wellness_habits WHERE customer_id = v_req.user_id;
  DELETE FROM public.wellness_hydration_entries WHERE customer_id = v_req.user_id;
  DELETE FROM public.wellness_activity_entries WHERE customer_id = v_req.user_id;
  DELETE FROM public.daily_wellness_logs WHERE customer_id = v_req.user_id;
  DELETE FROM public.food_gallery_entries WHERE customer_id = v_req.user_id;
  DELETE FROM public.coach_feedback WHERE customer_id = v_req.user_id;
  DELETE FROM public.device_tokens WHERE user_id = v_req.user_id;
  DELETE FROM public.notification_preferences WHERE user_id = v_req.user_id;
  DELETE FROM public.notifications WHERE recipient_id = v_req.user_id;

  -- Revoke active roles & coach assignments
  UPDATE public.user_role_assignments
     SET is_active = false, revoked_at = now(), reason = 'account_deleted'
   WHERE user_id = v_req.user_id AND is_active = true;

  UPDATE public.coach_customer_assignments
     SET is_active = false, unassigned_at = now(), reason = 'account_deleted'
   WHERE customer_id = v_req.user_id AND is_active = true;

  -- Scrub profile PII (keeps FK tombstone for statutory payments/invoices/CGST s36)
  UPDATE public.profiles
     SET full_name = 'Deleted Member',
         email = NULL,
         phone = NULL,
         avatar_storage_path = NULL,
         timezone = NULL,
         status = 'deleted',
         deleted_at = now()
   WHERE id = v_req.user_id;

  UPDATE public.account_deletion_requests
     SET status = 'completed',
         completed_at = now(),
         retained_categories_jsonb = jsonb_build_array('gst_accounting_records', 'security_access_logs')
   WHERE id = v_req.id;

  INSERT INTO public.deletion_tombstone_registry (
    deleted_user_id, organization_id, deletion_request_id
  ) VALUES (
    v_req.user_id, v_req.organization_id, v_req.id
  )
  ON CONFLICT (deleted_user_id) DO NOTHING;

  INSERT INTO public.audit_logs (
    organization_id, branch_id, actor_id, log_category, action, entity_type, entity_id, metadata_jsonb
  ) VALUES (
    v_req.organization_id, NULL, NULL, 'security', 'privacy.deletion_completed',
    'account_deletion_requests', v_req.id,
    jsonb_build_object('retained_categories', jsonb_build_array('gst_accounting_records', 'security_access_logs'))
  );

  RETURN jsonb_build_object('status', 'completed', 'request_id', v_req.id, 'deleted_user_id', v_req.user_id);
END;
$$;

REVOKE ALL ON FUNCTION public.rpc_get_analytics_summary(UUID, TIMESTAMPTZ, TIMESTAMPTZ, UUID, public.payment_status) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rpc_get_analytics_summary(UUID, TIMESTAMPTZ, TIMESTAMPTZ, UUID, public.payment_status) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.rpc_record_18plus_attestation(BOOLEAN, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rpc_record_18plus_attestation(BOOLEAN, UUID) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.rpc_submit_account_deletion(TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rpc_submit_account_deletion(TEXT) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.rpc_review_account_deletion(UUID, TEXT, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rpc_review_account_deletion(UUID, TEXT, TEXT, TEXT) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.fn_complete_account_deletion(UUID) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_complete_account_deletion(UUID) TO service_role;
