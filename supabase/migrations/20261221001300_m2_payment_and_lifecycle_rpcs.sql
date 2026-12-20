-- =============================================================================
-- Migration: 20261221001300_m2_payment_and_lifecycle_rpcs.sql
-- Purpose:   Atomic, service_role-only RPCs for sequential receipts/invoices,
--            verified payment settlement, manual/backdated memberships,
--            admin-approved freezes (<=30d/term), and grace/expiry sweep.
-- Decisions: OD-01, OD-02, OD-03 (NO refund RPCs)
-- =============================================================================

-- Helper: Indian financial year string (Apr-Mar), e.g. '2026-27'
CREATE OR REPLACE FUNCTION app_private.indian_fy(p_ts TIMESTAMPTZ DEFAULT now())
RETURNS TEXT
LANGUAGE plpgsql
IMMUTABLE
SET search_path = ''
AS $$
DECLARE
  v_year INTEGER := extract(year FROM p_ts AT TIME ZONE 'Asia/Kolkata')::int;
  v_month INTEGER := extract(month FROM p_ts AT TIME ZONE 'Asia/Kolkata')::int;
  v_start INTEGER := CASE WHEN v_month >= 4 THEN v_year ELSE v_year - 1 END;
BEGIN
  RETURN format('%s-%s', v_start, lpad(((v_start + 1) % 100)::text, 2, '0'));
END;
$$;

-- Atomic sequential receipt / tax invoice number generator
CREATE OR REPLACE FUNCTION public.fn_next_document_number(
  p_organization_id UUID,
  p_document_type public.tax_document_type,
  p_prefix TEXT DEFAULT NULL
)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_fy TEXT := app_private.indian_fy(now());
  v_seq BIGINT;
  v_prefix TEXT := coalesce(
    nullif(trim(p_prefix), ''),
    CASE WHEN p_document_type = 'tax_invoice' THEN 'INV' ELSE 'RCPT' END
  );
BEGIN
  INSERT INTO public.invoice_sequences (organization_id, document_type, financial_year, last_value)
  VALUES (p_organization_id, p_document_type, v_fy, 1)
  ON CONFLICT (organization_id, document_type, financial_year)
  DO UPDATE SET last_value = public.invoice_sequences.last_value + 1,
                updated_at = now()
  RETURNING last_value INTO v_seq;

  RETURN format('%s/%s/%s', v_prefix, v_fy, lpad(v_seq::text, 6, '0'));
END;
$$;

-- Atomic settlement for verified gateway webhook / reconciliation
CREATE OR REPLACE FUNCTION public.fn_settle_verified_payment(
  p_provider TEXT,
  p_provider_order_id TEXT,
  p_provider_payment_id TEXT,
  p_paid_amount_minor BIGINT,
  p_paid_currency CHAR(3),
  p_tax_breakdown JSONB DEFAULT '{}'::jsonb,
  p_request_id TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order public.payment_orders%ROWTYPE;
  v_membership public.memberships%ROWTYPE;
  v_target_plan public.membership_plans%ROWTYPE;
  v_tax public.organization_tax_settings%ROWTYPE;
  v_doc_type public.tax_document_type := 'payment_receipt';
  v_receipt_no TEXT;
  v_invoice_no TEXT;
  v_payment_id UUID;
  v_prev_status public.membership_status;
BEGIN
  -- Lock order row to serialize duplicate webhook/reconciliation races
  SELECT * INTO v_order
  FROM public.payment_orders
  WHERE provider = p_provider
    AND provider_order_id = p_provider_order_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Payment order not found for provider order %.', p_provider_order_id
      USING ERRCODE = 'P0002';
  END IF;

  -- Idempotency: already settled
  IF v_order.status = 'paid' THEN
    RETURN jsonb_build_object('status', 'already_paid', 'payment_order_id', v_order.id);
  END IF;

  -- Strict server-side currency & amount verification
  IF p_paid_currency <> 'INR' OR p_paid_currency <> v_order.currency THEN
    RAISE EXCEPTION 'Currency mismatch: expected %, received %.', v_order.currency, p_paid_currency
      USING ERRCODE = '22023';
  END IF;

  IF p_paid_amount_minor <> v_order.amount_minor THEN
    RAISE EXCEPTION 'Amount mismatch: expected %, received %.', v_order.amount_minor, p_paid_amount_minor
      USING ERRCODE = '22023';
  END IF;

  -- Check configurable GST tax invoice eligibility
  SELECT * INTO v_tax
  FROM public.organization_tax_settings
  WHERE organization_id = v_order.organization_id;

  v_receipt_no := public.fn_next_document_number(
    v_order.organization_id,
    'payment_receipt',
    coalesce(v_tax.receipt_prefix, 'RCPT')
  );

  IF v_order.tax_minor > 0 AND coalesce(v_tax.gst_enabled, false) AND v_tax.ca_verified_at IS NOT NULL THEN
    v_doc_type := 'tax_invoice';
    v_invoice_no := public.fn_next_document_number(
      v_order.organization_id,
      'tax_invoice',
      coalesce(v_tax.invoice_prefix, 'INV')
    );
  END IF;

  INSERT INTO public.payments (
    organization_id, branch_id, customer_id, membership_id, payment_order_id,
    document_type, receipt_number, invoice_number, method, provider,
    provider_payment_id, provider_signature_verified, subtotal_minor, tax_minor,
    tax_rate_bps_snapshot, amount_minor, currency, tax_breakdown_jsonb, status,
    verified_at
  )
  VALUES (
    v_order.organization_id, v_order.branch_id, v_order.customer_id, v_order.membership_id, v_order.id,
    v_doc_type, v_receipt_no, v_invoice_no, 'online_gateway', p_provider,
    p_provider_payment_id, true, v_order.subtotal_minor, v_order.tax_minor,
    v_order.tax_rate_bps_snapshot, v_order.amount_minor, v_order.currency,
    coalesce(p_tax_breakdown, '{}'::jsonb), 'captured', now()
  )
  RETURNING id INTO v_payment_id;

  UPDATE public.payment_orders
  SET status = 'paid', failure_reason = NULL
  WHERE id = v_order.id;

  SELECT * INTO v_membership
  FROM public.memberships
  WHERE id = v_order.membership_id
  FOR UPDATE;

  v_prev_status := v_membership.status;

  IF v_order.purpose = 'upgrade_proration' AND v_order.target_plan_id IS NOT NULL THEN
    SELECT * INTO v_target_plan
    FROM public.membership_plans
    WHERE id = v_order.target_plan_id;

    UPDATE public.memberships
    SET plan_id = v_target_plan.id,
        plan_name_snapshot = v_target_plan.name,
        price_minor_snapshot = v_target_plan.price_minor,
        duration_days_snapshot = v_target_plan.duration_days,
        scheduled_plan_id = NULL,
        scheduled_change_at = NULL,
        status = 'active',
        grace_ends_at = NULL
    WHERE id = v_membership.id;
  ELSE
    UPDATE public.memberships
    SET status = 'active',
        grace_ends_at = NULL
    WHERE id = v_membership.id;
  END IF;

  INSERT INTO public.membership_status_history (
    organization_id, branch_id, membership_id, from_status, to_status,
    change_source, reason, metadata_jsonb
  )
  VALUES (
    v_order.organization_id, v_order.branch_id, v_membership.id, v_prev_status, 'active',
    'payment_webhook', 'Verified online payment captured',
    jsonb_build_object('payment_id', v_payment_id, 'purpose', v_order.purpose)
  );

  PERFORM app_private.write_audit_log(
    v_order.organization_id, v_order.branch_id, NULL, NULL,
    'operational', 'payment.captured', 'payments', v_payment_id, p_request_id, NULL,
    jsonb_build_object('membership_status', v_prev_status),
    jsonb_build_object('membership_status', 'active', 'amount_minor', v_order.amount_minor, 'receipt_number', v_receipt_no)
  );

  RETURN jsonb_build_object(
    'status', 'settled',
    'payment_id', v_payment_id,
    'membership_id', v_membership.id,
    'receipt_number', v_receipt_no,
    'invoice_number', v_invoice_no
  );
END;
$$;

-- Atomic manual membership creation enforcing 7-day Branch Admin backdate limit
CREATE OR REPLACE FUNCTION public.fn_create_manual_membership(
  p_organization_id UUID,
  p_branch_id UUID,
  p_customer_id UUID,
  p_plan_id UUID,
  p_starts_at TIMESTAMPTZ,
  p_payment_method public.payment_method,
  p_external_reference TEXT,
  p_actor_id UUID,
  p_actor_role public.app_role,
  p_backdate_reason TEXT DEFAULT NULL,
  p_notes TEXT DEFAULT NULL,
  p_request_id TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_plan public.membership_plans%ROWTYPE;
  v_tax public.organization_tax_settings%ROWTYPE;
  v_branch_today DATE := (now() AT TIME ZONE 'Asia/Kolkata')::date;
  v_start_date DATE := (p_starts_at AT TIME ZONE 'Asia/Kolkata')::date;
  v_backdated_days INTEGER := 0;
  v_subtotal BIGINT;
  v_tax_minor BIGINT := 0;
  v_rate_bps INTEGER := 0;
  v_total BIGINT;
  v_doc_type public.tax_document_type := 'payment_receipt';
  v_receipt_no TEXT;
  v_invoice_no TEXT;
  v_membership_id UUID;
  v_payment_id UUID;
BEGIN
  IF p_payment_method = 'online_gateway' THEN
    RAISE EXCEPTION 'Manual memberships cannot use online_gateway payment method.'
      USING ERRCODE = '22023';
  END IF;

  v_backdated_days := greatest(0, v_branch_today - v_start_date);

  IF v_backdated_days > 0 AND (p_backdate_reason IS NULL OR char_length(trim(p_backdate_reason)) = 0) THEN
    RAISE EXCEPTION 'A mandatory reason is required when backdating a manual membership.'
      USING ERRCODE = '23514';
  END IF;

  IF v_backdated_days > 7 AND p_actor_role <> 'org_owner' THEN
    RAISE EXCEPTION 'Backdating more than 7 days requires org_owner approval.'
      USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_plan
  FROM public.membership_plans
  WHERE id = p_plan_id
    AND organization_id = p_organization_id
    AND is_active = true
    AND (branch_id IS NULL OR branch_id = p_branch_id);

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active membership plan not found for this branch.'
      USING ERRCODE = 'P0002';
  END IF;

  SELECT * INTO v_tax
  FROM public.organization_tax_settings
  WHERE organization_id = p_organization_id;

  IF coalesce(v_tax.gst_enabled, false) AND v_tax.ca_verified_at IS NOT NULL THEN
    v_rate_bps := v_tax.gst_rate_bps;
    v_doc_type := 'tax_invoice';
    IF v_tax.tax_inclusive THEN
      v_subtotal := round(v_plan.price_minor::numeric * 10000 / (10000 + v_rate_bps))::bigint;
      v_tax_minor := v_plan.price_minor - v_subtotal;
    ELSE
      v_subtotal := v_plan.price_minor;
      v_tax_minor := floor(v_plan.price_minor::numeric * v_rate_bps / 10000)::bigint;
    END IF;
  ELSE
    v_subtotal := v_plan.price_minor;
    v_tax_minor := 0;
  END IF;

  v_total := v_subtotal + v_tax_minor;

  INSERT INTO public.memberships (
    organization_id, branch_id, customer_id, plan_id,
    plan_name_snapshot, price_minor_snapshot, duration_days_snapshot, currency_snapshot,
    source, status, starts_at, ends_at,
    backdated_days, backdate_reason,
    backdate_approved_by, created_by, notes
  )
  VALUES (
    p_organization_id, p_branch_id, p_customer_id, v_plan.id,
    v_plan.name, v_plan.price_minor, v_plan.duration_days, 'INR',
    'manual_admin', 'active', p_starts_at, p_starts_at + make_interval(days => v_plan.duration_days),
    v_backdated_days, nullif(trim(coalesce(p_backdate_reason, '')), ''),
    CASE WHEN v_backdated_days > 7 THEN p_actor_id ELSE NULL END,
    p_actor_id, p_notes
  )
  RETURNING id INTO v_membership_id;

  v_receipt_no := public.fn_next_document_number(
    p_organization_id, 'payment_receipt', coalesce(v_tax.receipt_prefix, 'RCPT')
  );
  IF v_doc_type = 'tax_invoice' THEN
    v_invoice_no := public.fn_next_document_number(
      p_organization_id, 'tax_invoice', coalesce(v_tax.invoice_prefix, 'INV')
    );
  END IF;

  INSERT INTO public.payments (
    organization_id, branch_id, customer_id, membership_id,
    document_type, receipt_number, invoice_number, method,
    external_reference, subtotal_minor, tax_minor, tax_rate_bps_snapshot,
    amount_minor, currency, status, verified_at, verified_by, notes
  )
  VALUES (
    p_organization_id, p_branch_id, p_customer_id, v_membership_id,
    v_doc_type, v_receipt_no, v_invoice_no, p_payment_method,
    p_external_reference, v_subtotal, v_tax_minor, v_rate_bps,
    v_total, 'INR', 'captured', now(), p_actor_id, p_notes
  )
  RETURNING id INTO v_payment_id;

  INSERT INTO public.membership_status_history (
    organization_id, branch_id, membership_id, from_status, to_status,
    change_source, reason, changed_by, metadata_jsonb
  )
  VALUES (
    p_organization_id, p_branch_id, v_membership_id, NULL, 'active',
    'admin_manual', coalesce(p_backdate_reason, 'Manual offline membership created'),
    p_actor_id, jsonb_build_object('backdated_days', v_backdated_days, 'payment_id', v_payment_id)
  );

  PERFORM app_private.write_audit_log(
    p_organization_id, p_branch_id, p_actor_id, p_actor_role,
    CASE WHEN v_backdated_days > 7 THEN 'ownership'::public.audit_log_category ELSE 'operational'::public.audit_log_category END,
    'membership.manual_create', 'memberships', v_membership_id, p_request_id, NULL,
    NULL,
    jsonb_build_object('customer_id', p_customer_id, 'plan_id', v_plan.id, 'backdated_days', v_backdated_days, 'amount_minor', v_total)
  );

  RETURN jsonb_build_object(
    'membership_id', v_membership_id,
    'payment_id', v_payment_id,
    'receipt_number', v_receipt_no,
    'invoice_number', v_invoice_no,
    'backdated_days', v_backdated_days,
    'amount_minor', v_total
  );
END;
$$;

-- Atomic admin-approved freeze (<= 30 days cumulative/term; extends ends_at)
CREATE OR REPLACE FUNCTION public.fn_approve_membership_freeze(
  p_organization_id UUID,
  p_branch_id UUID,
  p_membership_id UUID,
  p_days INTEGER,
  p_reason TEXT,
  p_actor_id UUID,
  p_actor_role public.app_role,
  p_request_id TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_membership public.memberships%ROWTYPE;
  v_freeze_id UUID;
  v_new_ends_at TIMESTAMPTZ;
BEGIN
  IF p_days IS NULL OR p_days <= 0 OR p_days > 30 THEN
    RAISE EXCEPTION 'Freeze duration must be between 1 and 30 days.'
      USING ERRCODE = '23514';
  END IF;

  SELECT * INTO v_membership
  FROM public.memberships
  WHERE id = p_membership_id
    AND organization_id = p_organization_id
    AND branch_id = p_branch_id
  FOR UPDATE;

  IF NOT FOUND OR v_membership.status <> 'active' THEN
    RAISE EXCEPTION 'Only active memberships in this branch can be frozen.'
      USING ERRCODE = '22023';
  END IF;

  IF v_membership.frozen_days_used + p_days > 30 THEN
    RAISE EXCEPTION 'Cumulative freeze days (%) exceed 30-day limit per membership term.',
      v_membership.frozen_days_used + p_days
      USING ERRCODE = '23514';
  END IF;

  v_new_ends_at := v_membership.ends_at + make_interval(days => p_days);

  INSERT INTO public.membership_freeze_requests (
    organization_id, branch_id, membership_id, customer_id,
    requested_start_at, requested_end_at, approved_days, status,
    reason, requested_by, approved_by, decided_at
  )
  VALUES (
    p_organization_id, p_branch_id, p_membership_id, v_membership.customer_id,
    now(), now() + make_interval(days => p_days), p_days, 'active',
    p_reason, p_actor_id, p_actor_id, now()
  )
  RETURNING id INTO v_freeze_id;

  UPDATE public.memberships
  SET status = 'frozen',
      frozen_days_used = frozen_days_used + p_days,
      ends_at = v_new_ends_at
  WHERE id = p_membership_id;

  INSERT INTO public.membership_status_history (
    organization_id, branch_id, membership_id, from_status, to_status,
    change_source, reason, changed_by, metadata_jsonb
  )
  VALUES (
    p_organization_id, p_branch_id, p_membership_id, 'active', 'frozen',
    'freeze_approved', p_reason, p_actor_id,
    jsonb_build_object('freeze_id', v_freeze_id, 'approved_days', p_days, 'new_ends_at', v_new_ends_at)
  );

  PERFORM app_private.write_audit_log(
    p_organization_id, p_branch_id, p_actor_id, p_actor_role,
    'operational', 'membership.freeze_approved', 'memberships', p_membership_id, p_request_id, NULL,
    jsonb_build_object('ends_at', v_membership.ends_at, 'frozen_days_used', v_membership.frozen_days_used),
    jsonb_build_object('ends_at', v_new_ends_at, 'frozen_days_used', v_membership.frozen_days_used + p_days)
  );

  RETURN jsonb_build_object(
    'freeze_id', v_freeze_id,
    'status', 'frozen',
    'frozen_days_used', v_membership.frozen_days_used + p_days,
    'new_ends_at', v_new_ends_at
  );
END;
$$;

-- Automated expiry sweep: active -> grace (3 calendar days) -> expired
CREATE OR REPLACE FUNCTION public.fn_run_membership_expiry_sweep()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_moved_grace INTEGER := 0;
  v_moved_expired INTEGER := 0;
  v_row RECORD;
BEGIN
  FOR v_row IN
    SELECT id, organization_id, branch_id, ends_at
    FROM public.memberships
    WHERE status = 'active'
      AND ends_at <= now()
    FOR UPDATE SKIP LOCKED
  LOOP
    UPDATE public.memberships
    SET status = 'grace',
        grace_ends_at = v_row.ends_at + interval '3 days'
    WHERE id = v_row.id;

    INSERT INTO public.membership_status_history (
      organization_id, branch_id, membership_id, from_status, to_status,
      change_source, reason
    )
    VALUES (
      v_row.organization_id, v_row.branch_id, v_row.id, 'active', 'grace',
      'expiry_job', 'Membership term ended; entered 3-day grace period'
    );

    PERFORM app_private.write_audit_log(
      v_row.organization_id, v_row.branch_id, NULL, NULL,
      'system', 'membership.entered_grace', 'memberships', v_row.id
    );

    v_moved_grace := v_moved_grace + 1;
  END LOOP;

  FOR v_row IN
    SELECT id, organization_id, branch_id
    FROM public.memberships
    WHERE status = 'grace'
      AND grace_ends_at <= now()
    FOR UPDATE SKIP LOCKED
  LOOP
    UPDATE public.memberships
    SET status = 'expired'
    WHERE id = v_row.id;

    INSERT INTO public.membership_status_history (
      organization_id, branch_id, membership_id, from_status, to_status,
      change_source, reason
    )
    VALUES (
      v_row.organization_id, v_row.branch_id, v_row.id, 'grace', 'expired',
      'expiry_job', '3-day grace period elapsed without renewal'
    );

    PERFORM app_private.write_audit_log(
      v_row.organization_id, v_row.branch_id, NULL, NULL,
      'system', 'membership.expired', 'memberships', v_row.id
    );

    v_moved_expired := v_moved_expired + 1;
  END LOOP;

  RETURN jsonb_build_object(
    'moved_to_grace', v_moved_grace,
    'moved_to_expired', v_moved_expired
  );
END;
$$;

-- Lock down ALL M2 RPCs strictly to service_role
REVOKE ALL ON FUNCTION public.fn_next_document_number(UUID, public.tax_document_type, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_next_document_number(UUID, public.tax_document_type, TEXT) TO service_role;

REVOKE ALL ON FUNCTION public.fn_settle_verified_payment(TEXT, TEXT, TEXT, BIGINT, CHAR(3), JSONB, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_settle_verified_payment(TEXT, TEXT, TEXT, BIGINT, CHAR(3), JSONB, TEXT) TO service_role;

REVOKE ALL ON FUNCTION public.fn_create_manual_membership(UUID, UUID, UUID, UUID, TIMESTAMPTZ, public.payment_method, TEXT, UUID, public.app_role, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_create_manual_membership(UUID, UUID, UUID, UUID, TIMESTAMPTZ, public.payment_method, TEXT, UUID, public.app_role, TEXT, TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION public.fn_approve_membership_freeze(UUID, UUID, UUID, INTEGER, TEXT, UUID, public.app_role, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_approve_membership_freeze(UUID, UUID, UUID, INTEGER, TEXT, UUID, public.app_role, TEXT) TO service_role;

REVOKE ALL ON FUNCTION public.fn_run_membership_expiry_sweep() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_run_membership_expiry_sweep() TO service_role;
