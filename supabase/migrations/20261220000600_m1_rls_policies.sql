-- =============================================================================
-- Migration: 20261220000600_m1_rls_policies.sql
-- Purpose:   Default-deny table privileges, column-level UPDATE locks, and
--            strict PostgreSQL RLS policies for all M1 tables.
-- Decisions: OD-04 (coach assigned-only), OD-06 (branch admin + audit scoping),
--            OD-07 (invite-only; no client role/invite mutations)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 0. Reset table-level privileges (default deny for anon & authenticated)
-- -----------------------------------------------------------------------------
REVOKE ALL ON TABLE public.organizations FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.branches FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.profiles FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.user_role_assignments FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.user_invitations FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.coach_customer_assignments FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.audit_logs FROM PUBLIC, anon, authenticated;

-- Grant strictly scoped privileges to authenticated role (further filtered by RLS)
GRANT SELECT ON TABLE public.organizations TO authenticated;
GRANT SELECT, INSERT ON TABLE public.branches TO authenticated;
GRANT UPDATE (name, address_line1, address_line2, city, state, postal_code, country_code, timezone, phone, email)
  ON TABLE public.branches TO authenticated;

GRANT SELECT ON TABLE public.profiles TO authenticated;
GRANT UPDATE (full_name, phone, preferred_language, timezone)
  ON TABLE public.profiles TO authenticated;

GRANT SELECT ON TABLE public.user_role_assignments TO authenticated;
GRANT SELECT ON TABLE public.user_invitations TO authenticated;
GRANT SELECT ON TABLE public.coach_customer_assignments TO authenticated;
GRANT SELECT ON TABLE public.audit_logs TO authenticated;

-- Ensure service_role has required operational privileges (audit_logs stays append-only via trigger)
GRANT ALL ON TABLE public.organizations, public.branches, public.profiles,
  public.user_role_assignments, public.user_invitations,
  public.coach_customer_assignments TO service_role;
GRANT SELECT, INSERT ON TABLE public.audit_logs TO service_role;

-- -----------------------------------------------------------------------------
-- 1. organizations
-- -----------------------------------------------------------------------------
CREATE POLICY org_select_own
  ON public.organizations
  FOR SELECT
  TO authenticated
  USING (id = app_private.current_org_id());

-- Note: UPDATE/settings changes execute strictly via Edge Function restricted to org_owner (aal2).

-- -----------------------------------------------------------------------------
-- 2. branches
-- -----------------------------------------------------------------------------
CREATE POLICY branches_select_org_admin
  ON public.branches
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_org_admin()
  );

-- Branch Admin can ONLY see their own assigned branch (OD-06)
CREATE POLICY branches_select_branch_admin_own
  ON public.branches
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_branch_admin(id)
  );

-- Customers & coaches (non-admin) can ONLY see their own active home branch
-- Admins must satisfy MFA (aal2) via branches_select_org_admin / branches_select_branch_admin_own
CREATE POLICY branches_select_member_home
  ON public.branches
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND id = app_private.current_home_branch_id()
    AND app_private.is_non_admin_branch_member(id)
    AND status = 'active'
  );

CREATE POLICY branches_insert_org_admin
  ON public.branches
  FOR INSERT
  TO authenticated
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND app_private.is_org_admin()
  );

CREATE POLICY branches_update_org_admin
  ON public.branches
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

CREATE POLICY branches_update_branch_admin_own
  ON public.branches
  FOR UPDATE
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_branch_admin(id)
  )
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND app_private.is_branch_admin(id)
  );

-- -----------------------------------------------------------------------------
-- 3. profiles
-- -----------------------------------------------------------------------------
-- Self (includes invited users completing onboarding)
CREATE POLICY profiles_select_self
  ON public.profiles
  FOR SELECT
  TO authenticated
  USING (id = auth.uid());

-- Org Owner & Org Admin (aal2): all profiles in org
CREATE POLICY profiles_select_org_admin
  ON public.profiles
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_org_admin()
  );

-- Branch Admin (aal2): own branch profiles ONLY, excluding org_owner/org_admin (OD-06)
CREATE POLICY profiles_select_branch_admin
  ON public.profiles
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND home_branch_id IS NOT NULL
    AND app_private.is_branch_admin(home_branch_id)
    AND NOT app_private.target_is_org_privileged(id)
  );

-- Coach: ONLY actively assigned customers in matching branch (OD-04)
CREATE POLICY profiles_select_assigned_coach
  ON public.profiles
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND home_branch_id IS NOT NULL
    AND app_private.is_assigned_coach(id, home_branch_id)
  );

-- Customer: ONLY their own actively assigned coach
CREATE POLICY profiles_select_my_coach
  ON public.profiles
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_my_assigned_coach(id)
  );

-- Self safe column updates only (enforced by column-level GRANT above)
CREATE POLICY profiles_update_self
  ON public.profiles
  FOR UPDATE
  TO authenticated
  USING (id = auth.uid() AND status = 'active')
  WITH CHECK (id = auth.uid() AND status = 'active');

-- -----------------------------------------------------------------------------
-- 4. user_role_assignments (SELECT only for clients; mutations strictly via EF)
-- -----------------------------------------------------------------------------
CREATE POLICY roles_select_self
  ON public.user_role_assignments
  FOR SELECT
  TO authenticated
  USING (user_id = auth.uid());

CREATE POLICY roles_select_org_admin
  ON public.user_role_assignments
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_org_admin()
  );

CREATE POLICY roles_select_branch_admin
  ON public.user_role_assignments
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND branch_id IS NOT NULL
    AND app_private.is_branch_admin(branch_id)
    AND role IN ('customer', 'coach')
  );

-- -----------------------------------------------------------------------------
-- 5. user_invitations (SELECT only for admins; mutations strictly via EF)
-- -----------------------------------------------------------------------------
CREATE POLICY invitations_select_org_admin
  ON public.user_invitations
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_org_admin()
  );

CREATE POLICY invitations_select_branch_admin
  ON public.user_invitations
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND branch_id IS NOT NULL
    AND app_private.is_branch_admin(branch_id)
    AND intended_role IN ('customer', 'coach')
  );

-- -----------------------------------------------------------------------------
-- 6. coach_customer_assignments (SELECT only for clients; mutations via EF)
-- -----------------------------------------------------------------------------
CREATE POLICY cca_select_customer_active
  ON public.coach_customer_assignments
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
    AND is_active = true
  );

CREATE POLICY cca_select_coach_active
  ON public.coach_customer_assignments
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND coach_id = auth.uid()
    AND is_active = true
  );

CREATE POLICY cca_select_org_admin
  ON public.coach_customer_assignments
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_org_admin()
  );

CREATE POLICY cca_select_branch_admin
  ON public.coach_customer_assignments
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_branch_admin(branch_id)
  );

-- -----------------------------------------------------------------------------
-- 7. audit_logs (Strict category & actor scoping; append-only)
-- -----------------------------------------------------------------------------
-- Org Owner (aal2): full org-wide audit visibility (all categories)
CREATE POLICY audit_select_org_owner
  ON public.audit_logs
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_org_owner()
  );

-- Org Admin (aal2): org-wide audit visibility excluding ownership events
CREATE POLICY audit_select_org_admin
  ON public.audit_logs
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_org_admin()
    AND log_category <> 'ownership'
  );

-- Branch Admin (aal2): own-branch operational logs only; NO security/auth/ownership/system
-- logs and NO org_owner/org_admin actor logs (OD-06)
CREATE POLICY audit_select_branch_admin_operational
  ON public.audit_logs
  FOR SELECT
  TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND branch_id IS NOT NULL
    AND app_private.is_branch_admin(branch_id)
    AND log_category = 'operational'
    AND (actor_role IS NULL OR actor_role NOT IN ('org_owner', 'org_admin'))
    AND (actor_id IS NULL OR NOT app_private.target_is_org_privileged(actor_id))
  );
