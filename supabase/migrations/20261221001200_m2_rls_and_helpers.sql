-- =============================================================================
-- Migration: 20261221001200_m2_rls_and_helpers.sql
-- Purpose:   Default-deny privileges, RLS helpers (including booking gate
--            blocking grace/frozen/expired memberships), coach zero-billing
--            view, and strict RLS policies for all M2 tables.
-- Decisions: OD-01, OD-02, OD-03 (NO refunds), OD-04, OD-06
-- =============================================================================

-- Booking gate helper: returns TRUE only when customer holds an ACTIVE
-- membership within [starts_at, ends_at). Strictly FALSE during grace/frozen/expired.
CREATE OR REPLACE FUNCTION app_private.can_book_session(p_customer_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.memberships m
    WHERE m.customer_id = p_customer_id
      AND m.status = 'active'
      AND now() >= m.starts_at
      AND now() < m.ends_at
  );
$$;

REVOKE ALL ON FUNCTION app_private.can_book_session(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION app_private.can_book_session(UUID) TO authenticated, service_role;

-- -----------------------------------------------------------------------------
-- Reset privileges (default deny)
-- -----------------------------------------------------------------------------
REVOKE ALL ON TABLE public.organization_tax_settings FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.invoice_sequences FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.membership_plans FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.memberships FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.membership_freeze_requests FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.membership_status_history FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.payment_orders FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.payments FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.payment_webhook_events FROM PUBLIC, anon, authenticated;

GRANT SELECT ON TABLE public.organization_tax_settings TO authenticated;
GRANT INSERT, UPDATE ON TABLE public.organization_tax_settings TO authenticated;

GRANT SELECT, INSERT, UPDATE ON TABLE public.membership_plans TO authenticated;
GRANT SELECT ON TABLE public.memberships TO authenticated;
GRANT SELECT ON TABLE public.membership_freeze_requests TO authenticated;
GRANT SELECT ON TABLE public.membership_status_history TO authenticated;
GRANT SELECT ON TABLE public.payment_orders TO authenticated;
GRANT SELECT ON TABLE public.payments TO authenticated;

GRANT ALL ON TABLE public.organization_tax_settings, public.invoice_sequences,
  public.membership_plans, public.memberships, public.membership_freeze_requests,
  public.payment_orders TO service_role;
GRANT SELECT, INSERT ON TABLE public.membership_status_history, public.payments TO service_role;
GRANT SELECT, INSERT, UPDATE ON TABLE public.payment_webhook_events TO service_role;

-- -----------------------------------------------------------------------------
-- 1. organization_tax_settings (Org Owner ONLY write — OD-01, OD-06)
-- -----------------------------------------------------------------------------
CREATE POLICY tax_settings_select_admins
  ON public.organization_tax_settings
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND (
      app_private.is_org_admin()
      OR EXISTS (
        SELECT 1 FROM public.user_role_assignments ura
        WHERE ura.user_id = auth.uid()
          AND ura.role = 'branch_admin'
          AND ura.is_active = true
          AND app_private.is_mfa_verified()
      )
    )
  );

CREATE POLICY tax_settings_insert_owner
  ON public.organization_tax_settings
  FOR INSERT
  TO authenticated
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND app_private.is_org_owner()
  );

CREATE POLICY tax_settings_update_owner
  ON public.organization_tax_settings
  FOR UPDATE
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_org_owner()
  )
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND app_private.is_org_owner()
  );

-- -----------------------------------------------------------------------------
-- 2. membership_plans (Branch-specific allowed for branch_admin; org-wide org_admin+)
-- -----------------------------------------------------------------------------
CREATE POLICY plans_select_org_admin
  ON public.membership_plans
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_org_admin()
  );

CREATE POLICY plans_select_branch_admin
  ON public.membership_plans
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND (
      (branch_id IS NULL AND EXISTS (
        SELECT 1 FROM public.user_role_assignments ura
        WHERE ura.user_id = auth.uid()
          AND ura.role = 'branch_admin'
          AND ura.is_active = true
          AND app_private.is_mfa_verified()
      ))
      OR (branch_id IS NOT NULL AND app_private.is_branch_admin(branch_id))
    )
  );

CREATE POLICY plans_select_members_active
  ON public.membership_plans
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND is_active = true
    AND (branch_id IS NULL OR branch_id = app_private.current_home_branch_id())
  );

CREATE POLICY plans_insert_org_admin
  ON public.membership_plans
  FOR INSERT
  TO authenticated
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND app_private.is_org_admin()
  );

CREATE POLICY plans_insert_branch_admin_own
  ON public.membership_plans
  FOR INSERT
  TO authenticated
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND branch_id IS NOT NULL
    AND app_private.is_branch_admin(branch_id)
  );

CREATE POLICY plans_update_org_admin
  ON public.membership_plans
  FOR UPDATE
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_org_admin()
  )
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND app_private.is_org_admin()
  );

CREATE POLICY plans_update_branch_admin_own
  ON public.membership_plans
  FOR UPDATE
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND branch_id IS NOT NULL
    AND app_private.is_branch_admin(branch_id)
  )
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND branch_id IS NOT NULL
    AND app_private.is_branch_admin(branch_id)
  );

-- -----------------------------------------------------------------------------
-- 3. memberships (NO direct client writes; coaches use zero-billing view)
-- -----------------------------------------------------------------------------
CREATE POLICY memberships_select_self
  ON public.memberships
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  );

CREATE POLICY memberships_select_admin
  ON public.memberships
  FOR SELECT
  TO authenticated
  USING (app_private.can_access_branch(organization_id, branch_id));

-- Coaches must NEVER query raw public.memberships (contains price_minor_snapshot).
-- They read status-only fields through app_private-guarded v_coach_customer_membership_status below.
CREATE VIEW public.v_coach_customer_membership_status AS
SELECT
  m.id AS membership_id,
  m.customer_id,
  m.branch_id,
  m.plan_name_snapshot,
  m.status,
  m.starts_at,
  m.ends_at,
  m.grace_ends_at,
  m.frozen_days_used
FROM public.memberships m
WHERE m.organization_id = app_private.current_org_id()
  AND app_private.is_assigned_coach(m.customer_id, m.branch_id);

REVOKE ALL ON TABLE public.v_coach_customer_membership_status FROM PUBLIC, anon;
GRANT SELECT ON TABLE public.v_coach_customer_membership_status TO authenticated;

-- -----------------------------------------------------------------------------
-- 4. membership_freeze_requests & membership_status_history
-- -----------------------------------------------------------------------------
CREATE POLICY freeze_select_self
  ON public.membership_freeze_requests
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  );

CREATE POLICY freeze_select_admin
  ON public.membership_freeze_requests
  FOR SELECT
  TO authenticated
  USING (app_private.can_access_branch(organization_id, branch_id));

CREATE POLICY msh_select_self
  ON public.membership_status_history
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND EXISTS (
      SELECT 1 FROM public.memberships m
      WHERE m.id = membership_id AND m.customer_id = auth.uid()
    )
  );

CREATE POLICY msh_select_admin
  ON public.membership_status_history
  FOR SELECT
  TO authenticated
  USING (app_private.can_access_branch(organization_id, branch_id));

-- -----------------------------------------------------------------------------
-- 5. payment_orders & payments (strictly NO coach access!)
-- -----------------------------------------------------------------------------
CREATE POLICY payment_orders_select_self
  ON public.payment_orders
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  );

CREATE POLICY payment_orders_select_admin
  ON public.payment_orders
  FOR SELECT
  TO authenticated
  USING (app_private.can_access_branch(organization_id, branch_id));

CREATE POLICY payments_select_self
  ON public.payments
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  );

CREATE POLICY payments_select_admin
  ON public.payments
  FOR SELECT
  TO authenticated
  USING (app_private.can_access_branch(organization_id, branch_id));
