-- =============================================================================
-- Migration: 20261225002900_m5_rpcs.sql
-- Purpose:   Transactional RPCs for:
--              1. Multi-step Branch Transfers + atomic execution (OD-05 Option 1)
--              2. Rewards earning (30/day routine cap + forbidden guard + dedup),
--                 atomic non-negative redemption, reversal, expiry sweep, and
--                 BA -> OA (within limit) -> OO manual adjustments (OD-10)
--              3. Update rpc_book_club_session to honor allows_cross_branch_booking
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Branch Transfer RPCs (OD-05)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.rpc_request_branch_transfer(
  p_customer_id UUID,
  p_to_branch_id UUID,
  p_reason TEXT
)
RETURNS public.branch_transfers
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_org_id UUID;
  v_from_branch_id UUID;
  v_row public.branch_transfers%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHENTICATED: Login required.' USING ERRCODE = '42501';
  END IF;
  IF p_reason IS NULL OR char_length(trim(p_reason)) = 0 THEN
    RAISE EXCEPTION 'VALIDATION_ERROR: Transfer reason is mandatory.' USING ERRCODE = '22023';
  END IF;

  SELECT p.organization_id, p.home_branch_id
    INTO v_org_id, v_from_branch_id
  FROM public.profiles p
  WHERE p.id = p_customer_id AND p.status = 'active';

  IF v_org_id IS NULL OR v_from_branch_id IS NULL THEN
    RAISE EXCEPTION 'NOT_FOUND: Active customer profile not found.' USING ERRCODE = 'P0002';
  END IF;

  IF NOT (
    p_customer_id = v_uid
    OR app_private.is_branch_admin(v_from_branch_id)
    OR app_private.is_org_admin()
  ) THEN
    RAISE EXCEPTION 'FORBIDDEN: Only the customer, source branch_admin, or org_admin may initiate a transfer.'
      USING ERRCODE = '42501';
  END IF;

  INSERT INTO public.branch_transfers (
    organization_id, customer_id, from_branch_id, to_branch_id,
    status, reason, requested_by
  ) VALUES (
    v_org_id, p_customer_id, v_from_branch_id, p_to_branch_id,
    'requested', trim(p_reason), v_uid
  )
  RETURNING * INTO v_row;

  INSERT INTO public.audit_logs (
    organization_id, branch_id, actor_id, log_category, action, entity_type, entity_id, metadata_jsonb
  ) VALUES (
    v_org_id, v_from_branch_id, v_uid, 'operational', 'transfer.requested',
    'branch_transfers', v_row.id,
    jsonb_build_object('customer_id', p_customer_id, 'to_branch_id', p_to_branch_id)
  );

  RETURN v_row;
END;
$$;

CREATE OR REPLACE FUNCTION public.rpc_advance_branch_transfer(
  p_transfer_id UUID,
  p_action TEXT,
  p_effective_at TIMESTAMPTZ DEFAULT NULL,
  p_notes TEXT DEFAULT NULL
)
RETURNS public.branch_transfers
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_row public.branch_transfers%ROWTYPE;
BEGIN
  SELECT * INTO v_row FROM public.branch_transfers WHERE id = p_transfer_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_FOUND: Transfer request not found.' USING ERRCODE = 'P0002';
  END IF;

  IF p_action = 'source_review' THEN
    IF v_row.status <> 'requested' THEN
      RAISE EXCEPTION 'INVALID_STATE: Expected requested status.' USING ERRCODE = '23514';
    END IF;
    IF NOT (app_private.is_branch_admin(v_row.from_branch_id) OR app_private.is_org_admin()) THEN
      RAISE EXCEPTION 'FORBIDDEN: Source branch_admin (aal2) required.' USING ERRCODE = '42501';
    END IF;
    UPDATE public.branch_transfers
       SET status = 'source_reviewed', source_reviewed_by = v_uid, source_reviewed_at = now(),
           decision_notes = left(trim(COALESCE(p_notes, '')), 500)
     WHERE id = p_transfer_id RETURNING * INTO v_row;

  ELSIF p_action = 'destination_accept' THEN
    IF v_row.status <> 'source_reviewed' THEN
      RAISE EXCEPTION 'INVALID_STATE: Source review required before destination acceptance.' USING ERRCODE = '23514';
    END IF;
    IF NOT (app_private.is_branch_admin(v_row.to_branch_id) OR app_private.is_org_admin()) THEN
      RAISE EXCEPTION 'FORBIDDEN: Destination branch_admin (aal2) required.' USING ERRCODE = '42501';
    END IF;
    UPDATE public.branch_transfers
       SET status = 'destination_accepted', dest_accepted_by = v_uid, dest_accepted_at = now(),
           decision_notes = left(trim(COALESCE(p_notes, '')), 500)
     WHERE id = p_transfer_id RETURNING * INTO v_row;

  ELSIF p_action = 'final_approve' THEN
    IF v_row.status <> 'destination_accepted' THEN
      RAISE EXCEPTION 'INVALID_STATE: Destination acceptance required before final approval.' USING ERRCODE = '23514';
    END IF;
    IF NOT app_private.is_org_admin() THEN
      RAISE EXCEPTION 'FORBIDDEN: org_admin (aal2) required for final approval.' USING ERRCODE = '42501';
    END IF;
    UPDATE public.branch_transfers
       SET status = 'approved', approved_by = v_uid, decided_at = now(),
           effective_at = COALESCE(p_effective_at, now()),
           decision_notes = left(trim(COALESCE(p_notes, '')), 500)
     WHERE id = p_transfer_id RETURNING * INTO v_row;

  ELSIF p_action = 'owner_override' THEN
    IF NOT app_private.is_org_owner() THEN
      RAISE EXCEPTION 'FORBIDDEN: Only org_owner (aal2) may execute an exceptional transfer override.' USING ERRCODE = '42501';
    END IF;
    IF p_notes IS NULL OR char_length(trim(p_notes)) = 0 THEN
      RAISE EXCEPTION 'VALIDATION_ERROR: Override reason is mandatory.' USING ERRCODE = '22023';
    END IF;
    IF v_row.status IN ('completed', 'rejected', 'cancelled') THEN
      RAISE EXCEPTION 'INVALID_STATE: Transfer is already closed.' USING ERRCODE = '23514';
    END IF;
    UPDATE public.branch_transfers
       SET status = 'approved', approved_by = v_uid, decided_at = now(),
           is_owner_override = true, override_reason = left(trim(p_notes), 500),
           effective_at = COALESCE(p_effective_at, now())
     WHERE id = p_transfer_id RETURNING * INTO v_row;

    INSERT INTO public.audit_logs (
      organization_id, branch_id, actor_id, actor_role, log_category,
      action, entity_type, entity_id, metadata_jsonb
    ) VALUES (
      v_row.organization_id, NULL, v_uid, 'org_owner', 'ownership',
      'transfer.owner_override', 'branch_transfers', v_row.id,
      jsonb_build_object('customer_id', v_row.customer_id, 'override_reason', trim(p_notes))
    );

  ELSIF p_action = 'reject' THEN
    IF NOT (
      app_private.is_org_admin()
      OR app_private.is_branch_admin(v_row.from_branch_id)
      OR app_private.is_branch_admin(v_row.to_branch_id)
    ) THEN
      RAISE EXCEPTION 'FORBIDDEN: Authorized admin required to reject.' USING ERRCODE = '42501';
    END IF;
    UPDATE public.branch_transfers
       SET status = 'rejected', decided_at = now(),
           decision_notes = left(trim(COALESCE(p_notes, '')), 500)
     WHERE id = p_transfer_id RETURNING * INTO v_row;

  ELSE
    RAISE EXCEPTION 'VALIDATION_ERROR: Unknown transfer action %', p_action USING ERRCODE = '22023';
  END IF;

  RETURN v_row;
END;
$$;

-- Atomic execution (service_role): updates home branch, role scope, ends old coach!
-- NEVER rewrites historical branch_id on wellness, payments, events, or rewards!
CREATE OR REPLACE FUNCTION public.fn_execute_branch_transfer(p_transfer_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_row public.branch_transfers%ROWTYPE;
BEGIN
  SELECT * INTO v_row FROM public.branch_transfers WHERE id = p_transfer_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_FOUND: Transfer not found.' USING ERRCODE = 'P0002';
  END IF;
  IF v_row.status = 'completed' THEN
    RETURN jsonb_build_object('status', 'already_completed', 'transfer_id', v_row.id);
  END IF;
  IF v_row.status <> 'approved' THEN
    RAISE EXCEPTION 'INVALID_STATE: Transfer must be approved before execution.' USING ERRCODE = '23514';
  END IF;
  IF v_row.effective_at IS NOT NULL AND v_row.effective_at > now() THEN
    RETURN jsonb_build_object('status', 'not_yet_effective', 'effective_at', v_row.effective_at);
  END IF;

  -- Lock customer profile
  PERFORM 1 FROM public.profiles WHERE id = v_row.customer_id FOR UPDATE;

  -- 1. Move home_branch_id on profile
  UPDATE public.profiles SET home_branch_id = v_row.to_branch_id WHERE id = v_row.customer_id;

  -- 2. Move active customer role assignment to destination branch
  UPDATE public.user_role_assignments
     SET is_active = false, revoked_at = now(), revoked_by = v_row.approved_by, reason = 'branch_transfer'
   WHERE user_id = v_row.customer_id
     AND organization_id = v_row.organization_id
     AND role = 'customer'
     AND branch_id = v_row.from_branch_id
     AND is_active = true;

  INSERT INTO public.user_role_assignments (
    organization_id, user_id, role, branch_id, is_active, granted_by, reason
  ) VALUES (
    v_row.organization_id, v_row.customer_id, 'customer', v_row.to_branch_id,
    true, v_row.approved_by, 'branch_transfer'
  )
  ON CONFLICT DO NOTHING;

  -- 3. End previous branch's active coach assignment (full history preserved!)
  UPDATE public.coach_customer_assignments
     SET is_active = false,
         unassigned_at = now(),
         unassigned_by = COALESCE(v_row.approved_by, v_row.requested_by),
         reason = 'branch_transfer'
   WHERE customer_id = v_row.customer_id
     AND branch_id = v_row.from_branch_id
     AND is_active = true;

  -- 4. Mark transfer completed
  UPDATE public.branch_transfers
     SET status = 'completed', completed_at = now()
   WHERE id = v_row.id;

  -- 5. Queue customer notification (critical_security so transfer alert isn't suppressed)
  INSERT INTO public.notifications (
    organization_id, branch_id, recipient_id, channel, notification_type,
    priority, title, body, dedupe_key
  ) VALUES (
    v_row.organization_id, v_row.to_branch_id, v_row.customer_id, 'in_app',
    'security_branch_transfer_completed', 'critical_security',
    'Branch transfer completed',
    'Your home branch has been updated. Your destination branch will assign your new coach shortly.',
    'transfer_done:' || v_row.id
  )
  ON CONFLICT (dedupe_key) WHERE dedupe_key IS NOT NULL DO NOTHING;

  INSERT INTO public.audit_logs (
    organization_id, branch_id, actor_id, log_category, action, entity_type, entity_id, metadata_jsonb
  ) VALUES (
    v_row.organization_id, v_row.to_branch_id, v_row.approved_by,
    CASE WHEN v_row.is_owner_override THEN 'ownership'::public.audit_log_category ELSE 'operational'::public.audit_log_category END,
    'transfer.completed', 'branch_transfers', v_row.id,
    jsonb_build_object('from_branch_id', v_row.from_branch_id, 'to_branch_id', v_row.to_branch_id)
  );

  RETURN jsonb_build_object('status', 'completed', 'transfer_id', v_row.id);
END;
$$;

-- -----------------------------------------------------------------------------
-- 2. Rewards Engine RPCs (OD-10: 30/day routine cap, 12m expiry, atomic redeem)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_award_points(
  p_customer_id UUID,
  p_action_code TEXT,
  p_source_type TEXT,
  p_source_id UUID,
  p_idempotency_key TEXT,
  p_reason TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_org_id UUID;
  v_branch_id UUID;
  v_rule public.reward_rules%ROWTYPE;
  v_daily_cap INTEGER := 30;
  v_today_routine INTEGER := 0;
  v_award INTEGER;
  v_existing_id UUID;
  v_entry_id UUID;
BEGIN
  IF p_action_code ~* '(food_photo|food_gallery|weight_loss|calorie|body_measurement|extreme_exercise)' THEN
    RAISE EXCEPTION 'FORBIDDEN_REWARD_ACTION: Points are never awarded for %.', p_action_code
      USING ERRCODE = '22023';
  END IF;

  SELECT id INTO v_existing_id FROM public.point_ledger WHERE idempotency_key = p_idempotency_key;
  IF FOUND THEN
    RETURN jsonb_build_object('status', 'duplicate_ignored', 'ledger_entry_id', v_existing_id);
  END IF;

  SELECT organization_id, home_branch_id INTO v_org_id, v_branch_id
  FROM public.profiles WHERE id = p_customer_id AND status = 'active' FOR UPDATE;

  IF v_org_id IS NULL OR v_branch_id IS NULL THEN
    RAISE EXCEPTION 'NOT_FOUND: Active customer profile required.' USING ERRCODE = 'P0002';
  END IF;

  SELECT * INTO v_rule
  FROM public.reward_rules
  WHERE organization_id = v_org_id
    AND action_code = p_action_code
    AND is_active = true
    AND (branch_id IS NULL OR branch_id = v_branch_id)
  ORDER BY (branch_id IS NOT NULL) DESC
  LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_FOUND: Active reward rule % not found.', p_action_code USING ERRCODE = 'P0002';
  END IF;

  v_award := v_rule.points_delta;

  IF v_rule.counts_toward_daily_cap THEN
    SELECT COALESCE(routine_daily_point_cap, 30) INTO v_daily_cap
    FROM public.organization_reward_settings WHERE organization_id = v_org_id;

    SELECT COALESCE(SUM(pl.points_delta), 0)::INTEGER INTO v_today_routine
    FROM public.point_ledger pl
    JOIN public.reward_rules rr ON rr.id = pl.rule_id
    WHERE pl.customer_id = p_customer_id
      AND pl.entry_type = 'earn'
      AND rr.counts_toward_daily_cap = true
      AND (pl.created_at AT TIME ZONE 'Asia/Kolkata')::date = (now() AT TIME ZONE 'Asia/Kolkata')::date;

    IF v_today_routine >= v_daily_cap THEN
      RETURN jsonb_build_object('status', 'daily_cap_reached', 'awarded', 0, 'daily_cap', v_daily_cap);
    END IF;
    v_award := LEAST(v_award, v_daily_cap - v_today_routine);
  END IF;

  INSERT INTO public.point_ledger (
    organization_id, branch_id, customer_id, rule_id, entry_type,
    source_type, source_id, points_delta, expires_at, reason, idempotency_key
  ) VALUES (
    v_org_id, v_branch_id, p_customer_id, v_rule.id, 'earn',
    p_source_type, p_source_id, v_award,
    now() + make_interval(months => v_rule.expiry_months),
    COALESCE(NULLIF(trim(p_reason), ''), v_rule.title),
    p_idempotency_key
  )
  RETURNING id INTO v_entry_id;

  INSERT INTO public.notifications (
    organization_id, branch_id, recipient_id, channel, notification_type,
    priority, title, body, dedupe_key
  ) VALUES (
    v_org_id, v_branch_id, p_customer_id, 'in_app', 'reward_earned', 'standard',
    'Participation points earned!',
    'You earned ' || v_award || ' participation points for ' || v_rule.title || '.',
    'reward:' || p_idempotency_key
  )
  ON CONFLICT (dedupe_key) WHERE dedupe_key IS NOT NULL DO NOTHING;

  RETURN jsonb_build_object('status', 'awarded', 'awarded', v_award, 'ledger_entry_id', v_entry_id);
END;
$$;

CREATE OR REPLACE FUNCTION public.rpc_redeem_reward(p_reward_id UUID)
RETURNS public.reward_redemptions
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_org_id UUID;
  v_branch_id UUID;
  v_reward public.rewards_catalog%ROWTYPE;
  v_balance INTEGER;
  v_ledger_id UUID;
  v_redemption public.reward_redemptions%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHENTICATED: Login required.' USING ERRCODE = '42501';
  END IF;

  -- Lock customer profile to serialize concurrent redemptions (no negative balance!)
  SELECT organization_id, home_branch_id INTO v_org_id, v_branch_id
  FROM public.profiles WHERE id = v_uid AND status = 'active' FOR UPDATE;

  IF v_org_id IS NULL OR v_branch_id IS NULL THEN
    RAISE EXCEPTION 'FORBIDDEN: Active customer profile required.' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_reward FROM public.rewards_catalog WHERE id = p_reward_id FOR UPDATE;
  IF NOT FOUND OR v_reward.organization_id <> v_org_id OR NOT v_reward.is_active
     OR (v_reward.branch_id IS NOT NULL AND v_reward.branch_id <> v_branch_id) THEN
    RAISE EXCEPTION 'NOT_FOUND: Reward not available.' USING ERRCODE = 'P0002';
  END IF;

  IF v_reward.stock_quantity IS NOT NULL AND v_reward.stock_quantity <= 0 THEN
    RAISE EXCEPTION 'OUT_OF_STOCK: Reward is currently out of stock.' USING ERRCODE = '23514';
  END IF;

  SELECT COALESCE(SUM(points_delta), 0)::INTEGER INTO v_balance
  FROM public.point_ledger WHERE customer_id = v_uid AND organization_id = v_org_id;

  IF v_balance < v_reward.points_cost THEN
    RAISE EXCEPTION 'INSUFFICIENT_POINTS: Available balance (%) is less than cost (%).',
      v_balance, v_reward.points_cost
      USING ERRCODE = '23514';
  END IF;

  IF v_reward.stock_quantity IS NOT NULL THEN
    UPDATE public.rewards_catalog SET stock_quantity = stock_quantity - 1 WHERE id = v_reward.id;
  END IF;

  INSERT INTO public.point_ledger (
    organization_id, branch_id, customer_id, entry_type, source_type,
    source_id, points_delta, reason, idempotency_key, awarded_by
  ) VALUES (
    v_org_id, v_branch_id, v_uid, 'redeem', 'redemption',
    v_reward.id, -v_reward.points_cost, 'Redeemed: ' || v_reward.title,
    'redeem:' || gen_random_uuid(), v_uid
  )
  RETURNING id INTO v_ledger_id;

  INSERT INTO public.reward_redemptions (
    organization_id, branch_id, customer_id, reward_id, status, points_spent, ledger_entry_id
  ) VALUES (
    v_org_id, v_branch_id, v_uid, v_reward.id, 'requested', v_reward.points_cost, v_ledger_id
  )
  RETURNING * INTO v_redemption;

  RETURN v_redemption;
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_reverse_redemption(
  p_redemption_id UUID,
  p_reason TEXT
)
RETURNS public.reward_redemptions
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_red public.reward_redemptions%ROWTYPE;
  v_rev_id UUID;
BEGIN
  SELECT * INTO v_red FROM public.reward_redemptions WHERE id = p_redemption_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_FOUND: Redemption not found.' USING ERRCODE = 'P0002';
  END IF;
  IF v_red.status = 'cancelled_reversed' THEN
    RETURN v_red;
  END IF;

  INSERT INTO public.point_ledger (
    organization_id, branch_id, customer_id, entry_type, source_type,
    source_id, points_delta, reason, idempotency_key
  ) VALUES (
    v_red.organization_id, v_red.branch_id, v_red.customer_id, 'reversal',
    'redemption_reversal', v_red.id, v_red.points_spent,
    COALESCE(NULLIF(trim(p_reason), ''), 'Redemption unfulfilled — points returned'),
    'reversal:' || v_red.id
  )
  RETURNING id INTO v_rev_id;

  UPDATE public.rewards_catalog
     SET stock_quantity = CASE WHEN stock_quantity IS NULL THEN NULL ELSE stock_quantity + 1 END
   WHERE id = v_red.reward_id;

  UPDATE public.reward_redemptions
     SET status = 'cancelled_reversed',
         reversal_ledger_entry_id = v_rev_id,
         notes = left(trim(COALESCE(p_reason, '')), 500)
   WHERE id = v_red.id
   RETURNING * INTO v_red;

  RETURN v_red;
END;
$$;

CREATE OR REPLACE FUNCTION public.rpc_request_point_adjustment(
  p_customer_id UUID,
  p_points_delta INTEGER,
  p_reason TEXT
)
RETURNS public.point_adjustment_requests
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_org_id UUID;
  v_branch_id UUID;
  v_req public.point_adjustment_requests%ROWTYPE;
BEGIN
  IF p_points_delta = 0 OR p_reason IS NULL OR char_length(trim(p_reason)) = 0 THEN
    RAISE EXCEPTION 'VALIDATION_ERROR: Non-zero delta and mandatory reason required.' USING ERRCODE = '22023';
  END IF;

  SELECT organization_id, home_branch_id INTO v_org_id, v_branch_id
  FROM public.profiles WHERE id = p_customer_id AND status = 'active';

  IF NOT app_private.can_access_branch(v_org_id, v_branch_id) THEN
    RAISE EXCEPTION 'FORBIDDEN: Authorized admin (aal2) required.' USING ERRCODE = '42501';
  END IF;

  INSERT INTO public.point_adjustment_requests (
    organization_id, branch_id, customer_id, requested_by, points_delta, reason
  ) VALUES (
    v_org_id, v_branch_id, p_customer_id, v_uid, p_points_delta, trim(p_reason)
  )
  RETURNING * INTO v_req;

  RETURN v_req;
END;
$$;

CREATE OR REPLACE FUNCTION public.rpc_decide_point_adjustment(
  p_request_id UUID,
  p_approve BOOLEAN,
  p_notes TEXT DEFAULT NULL
)
RETURNS public.point_adjustment_requests
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_req public.point_adjustment_requests%ROWTYPE;
  v_max_oa INTEGER := 500;
  v_ledger_id UUID;
BEGIN
  SELECT * INTO v_req FROM public.point_adjustment_requests WHERE id = p_request_id FOR UPDATE;
  IF NOT FOUND OR v_req.status <> 'pending' THEN
    RAISE EXCEPTION 'INVALID_STATE: Pending adjustment request not found.' USING ERRCODE = '23514';
  END IF;

  IF NOT app_private.is_org_admin() THEN
    RAISE EXCEPTION 'FORBIDDEN: Only org_admin or org_owner (aal2) may approve point adjustments.' USING ERRCODE = '42501';
  END IF;

  IF p_approve THEN
    SELECT COALESCE(org_admin_max_adjustment, 500) INTO v_max_oa
    FROM public.organization_reward_settings WHERE organization_id = v_req.organization_id;

    IF abs(v_req.points_delta) > v_max_oa AND NOT app_private.is_org_owner() THEN
      RAISE EXCEPTION 'OWNER_APPROVAL_REQUIRED: Adjustment exceeds org_admin limit (%).', v_max_oa
        USING ERRCODE = '42501';
    END IF;

    INSERT INTO public.point_ledger (
      organization_id, branch_id, customer_id, entry_type, source_type,
      source_id, points_delta, reason, idempotency_key, awarded_by
    ) VALUES (
      v_req.organization_id, v_req.branch_id, v_req.customer_id, 'adjustment',
      'manual_adjustment', v_req.id, v_req.points_delta, v_req.reason,
      'adj:' || v_req.id, v_uid
    )
    RETURNING id INTO v_ledger_id;

    INSERT INTO public.audit_logs (
      organization_id, branch_id, actor_id, log_category, action, entity_type, entity_id, metadata_jsonb
    ) VALUES (
      v_req.organization_id, v_req.branch_id, v_uid,
      CASE WHEN abs(v_req.points_delta) > v_max_oa THEN 'ownership'::public.audit_log_category ELSE 'operational'::public.audit_log_category END,
      'rewards.manual_adjustment_approved', 'point_adjustment_requests', v_req.id,
      jsonb_build_object('customer_id', v_req.customer_id, 'points_delta', v_req.points_delta)
    );
  END IF;

  UPDATE public.point_adjustment_requests
     SET status = CASE WHEN p_approve THEN 'approved'::public.adjustment_request_status ELSE 'rejected'::public.adjustment_request_status END,
         approved_by = v_uid,
         decision_notes = left(trim(COALESCE(p_notes, '')), 500),
         ledger_entry_id = v_ledger_id,
         decided_at = now()
   WHERE id = p_request_id
   RETURNING * INTO v_req;

  RETURN v_req;
END;
$$;

-- -----------------------------------------------------------------------------
-- 3. Update rpc_book_club_session to honor allows_cross_branch_booking (Option 1)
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
  v_has_cross_branch BOOLEAN := false;
  v_occupied INTEGER;
  v_upcoming INTEGER;
  v_booking public.session_bookings%ROWTYPE;
  v_status public.booking_status;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHENTICATED: Login required.' USING ERRCODE = '42501';
  END IF;

  SELECT p.organization_id, p.home_branch_id
    INTO v_org_id, v_home_branch_id
  FROM public.profiles p
  WHERE p.id = v_uid AND p.status = 'active'
  FOR UPDATE;

  IF v_org_id IS NULL OR v_home_branch_id IS NULL THEN
    RAISE EXCEPTION 'FORBIDDEN: Active customer profile required.' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_session FROM public.club_sessions WHERE id = p_session_id FOR UPDATE;
  IF NOT FOUND OR v_session.organization_id <> v_org_id OR v_session.status <> 'published' THEN
    RAISE EXCEPTION 'NOT_FOUND: Published session not found.' USING ERRCODE = 'P0002';
  END IF;

  IF NOT app_private.can_book_session(v_uid) THEN
    RAISE EXCEPTION 'MEMBERSHIP_REQUIRED: An active membership is required to book sessions (grace/frozen memberships cannot book).'
      USING ERRCODE = '42501';
  END IF;

  IF v_session.branch_id <> v_home_branch_id THEN
    SELECT EXISTS (
      SELECT 1
      FROM public.memberships m
      JOIN public.membership_plans mp ON mp.id = m.plan_id
      WHERE m.customer_id = v_uid
        AND m.status = 'active'
        AND now() >= m.starts_at
        AND now() < m.ends_at
        AND mp.allows_cross_branch_booking = true
    ) INTO v_has_cross_branch;

    IF NOT v_has_cross_branch THEN
      RAISE EXCEPTION 'FORBIDDEN: Session belongs to a different branch and your plan does not allow cross-branch booking.'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  IF v_session.starts_at <= now() THEN
    RAISE EXCEPTION 'SESSION_STARTED: Cannot book a session that has already started.' USING ERRCODE = '23514';
  END IF;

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
    jsonb_build_object('session_id', p_session_id, 'cross_branch', v_session.branch_id <> v_home_branch_id)
  );

  RETURN v_booking;
END;
$$;

-- Lock down execute privileges
REVOKE ALL ON FUNCTION public.rpc_request_branch_transfer(UUID, UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rpc_request_branch_transfer(UUID, UUID, TEXT) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.rpc_advance_branch_transfer(UUID, TEXT, TIMESTAMPTZ, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rpc_advance_branch_transfer(UUID, TEXT, TIMESTAMPTZ, TEXT) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.fn_execute_branch_transfer(UUID) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_execute_branch_transfer(UUID) TO service_role;

REVOKE ALL ON FUNCTION public.fn_award_points(UUID, TEXT, TEXT, UUID, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_award_points(UUID, TEXT, TEXT, UUID, TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION public.rpc_redeem_reward(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rpc_redeem_reward(UUID) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.fn_reverse_redemption(UUID, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_reverse_redemption(UUID, TEXT) TO service_role;

REVOKE ALL ON FUNCTION public.rpc_request_point_adjustment(UUID, INTEGER, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rpc_request_point_adjustment(UUID, INTEGER, TEXT) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.rpc_decide_point_adjustment(UUID, BOOLEAN, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rpc_decide_point_adjustment(UUID, BOOLEAN, TEXT) TO authenticated, service_role;
