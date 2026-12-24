-- =============================================================================
-- Migration: 20261225002800_m5_rls_and_policies.sql
-- Purpose:   Default-deny privileges and strict RBAC/location RLS policies
--            for all M5 tables (transfers, rewards, ledger, notifications/FCM).
-- =============================================================================

REVOKE ALL ON TABLE public.branch_transfers FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.organization_reward_settings FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.reward_rules FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.point_ledger FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.rewards_catalog FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.reward_redemptions FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.point_adjustment_requests FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.customer_point_balances FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.device_tokens FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.notification_preferences FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.notification_deliveries FROM PUBLIC, anon, authenticated;

-- Reads + limited direct client writes (ledgers & transfers mutate via RPC/EF only!)
GRANT SELECT ON TABLE public.branch_transfers TO authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.organization_reward_settings TO authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.reward_rules TO authenticated;
GRANT SELECT ON TABLE public.point_ledger TO authenticated;
GRANT SELECT ON TABLE public.customer_point_balances TO authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.rewards_catalog TO authenticated;
GRANT SELECT ON TABLE public.reward_redemptions TO authenticated;
GRANT SELECT ON TABLE public.point_adjustment_requests TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.device_tokens TO authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.notification_preferences TO authenticated;

GRANT ALL ON TABLE
  public.branch_transfers,
  public.organization_reward_settings,
  public.reward_rules,
  public.rewards_catalog,
  public.reward_redemptions,
  public.point_adjustment_requests,
  public.device_tokens,
  public.notification_preferences,
  public.notification_deliveries
  TO service_role;
GRANT SELECT, INSERT ON TABLE public.point_ledger TO service_role;
GRANT SELECT ON TABLE public.customer_point_balances TO service_role;

-- 1. branch_transfers
CREATE POLICY bt_select_self
  ON public.branch_transfers FOR SELECT TO authenticated
  USING (organization_id = app_private.current_org_id() AND customer_id = auth.uid());

CREATE POLICY bt_select_admin
  ON public.branch_transfers FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND (
      app_private.is_org_admin()
      OR app_private.is_branch_admin(from_branch_id)
      OR app_private.is_branch_admin(to_branch_id)
    )
  );

-- 2. organization_reward_settings
CREATE POLICY ors_select_admin
  ON public.organization_reward_settings FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND (app_private.is_org_admin() OR EXISTS (
      SELECT 1 FROM public.user_role_assignments ura
      WHERE ura.user_id = auth.uid() AND ura.role = 'branch_admin'
        AND ura.is_active = true AND app_private.is_mfa_verified()
    ))
  );

CREATE POLICY ors_write_org_owner
  ON public.organization_reward_settings FOR ALL TO authenticated
  USING (organization_id = app_private.current_org_id() AND app_private.is_org_owner())
  WITH CHECK (organization_id = app_private.current_org_id() AND app_private.is_org_owner());

-- 3. reward_rules & rewards_catalog
CREATE POLICY rr_select_members
  ON public.reward_rules FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND is_active = true
    AND (branch_id IS NULL OR branch_id = app_private.current_home_branch_id())
  );

CREATE POLICY rr_select_admin
  ON public.reward_rules FOR SELECT TO authenticated
  USING (organization_id = app_private.current_org_id() AND (app_private.is_org_admin() OR app_private.is_branch_admin(branch_id)));

CREATE POLICY rr_write_org_admin
  ON public.reward_rules FOR ALL TO authenticated
  USING (organization_id = app_private.current_org_id() AND app_private.is_org_admin())
  WITH CHECK (organization_id = app_private.current_org_id() AND app_private.is_org_admin());

CREATE POLICY rc_select_members
  ON public.rewards_catalog FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND is_active = true
    AND (branch_id IS NULL OR branch_id = app_private.current_home_branch_id())
  );

CREATE POLICY rc_select_admin
  ON public.rewards_catalog FOR SELECT TO authenticated
  USING (organization_id = app_private.current_org_id() AND (app_private.is_org_admin() OR app_private.is_branch_admin(branch_id)));

CREATE POLICY rc_write_org_admin
  ON public.rewards_catalog FOR ALL TO authenticated
  USING (organization_id = app_private.current_org_id() AND app_private.is_org_admin())
  WITH CHECK (organization_id = app_private.current_org_id() AND app_private.is_org_admin());

-- 4. point_ledger (immutable; NO direct client writes)
CREATE POLICY pl_select_self
  ON public.point_ledger FOR SELECT TO authenticated
  USING (organization_id = app_private.current_org_id() AND customer_id = auth.uid());

CREATE POLICY pl_select_admin
  ON public.point_ledger FOR SELECT TO authenticated
  USING (app_private.can_access_branch(organization_id, branch_id));

-- 5. reward_redemptions
CREATE POLICY red_select_self
  ON public.reward_redemptions FOR SELECT TO authenticated
  USING (organization_id = app_private.current_org_id() AND customer_id = auth.uid());

CREATE POLICY red_select_admin
  ON public.reward_redemptions FOR SELECT TO authenticated
  USING (app_private.can_access_branch(organization_id, branch_id));

-- 6. point_adjustment_requests
CREATE POLICY par_select_admin
  ON public.point_adjustment_requests FOR SELECT TO authenticated
  USING (app_private.can_access_branch(organization_id, branch_id));

-- 7. device_tokens & notification_preferences (strictly self-scoped)
CREATE POLICY dt_all_self
  ON public.device_tokens FOR ALL TO authenticated
  USING (organization_id = app_private.current_org_id() AND user_id = auth.uid())
  WITH CHECK (organization_id = app_private.current_org_id() AND user_id = auth.uid());

CREATE POLICY np_all_self
  ON public.notification_preferences FOR ALL TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());
