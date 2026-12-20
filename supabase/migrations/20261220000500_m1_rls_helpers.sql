-- =============================================================================
-- Migration: 20261220000500_m1_rls_helpers.sql
-- Purpose:   Non-recursive SECURITY DEFINER helper functions in non-exposed
--            schema `app_private` with locked `search_path = ''`.
-- Decisions: OD-04 (assigned coach only), OD-06 (branch admin isolation + MFA)
-- =============================================================================

-- Caller's active organization_id (returns NULL for anon, invited, suspended, deleted)
CREATE OR REPLACE FUNCTION app_private.current_org_id()
RETURNS UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT p.organization_id
  FROM public.profiles p
  WHERE p.id = auth.uid()
    AND p.status = 'active';
$$;

-- True iff caller has an active profile
CREATE OR REPLACE FUNCTION app_private.is_active_profile()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = auth.uid()
      AND p.status = 'active'
  );
$$;

-- True iff caller is an active org_owner AND MFA-verified (aal2)
CREATE OR REPLACE FUNCTION app_private.is_org_owner()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT app_private.is_mfa_verified()
    AND EXISTS (
      SELECT 1
      FROM public.user_role_assignments ura
      JOIN public.profiles p ON p.id = ura.user_id
      WHERE ura.user_id = auth.uid()
        AND p.status = 'active'
        AND ura.organization_id = p.organization_id
        AND ura.role = 'org_owner'
        AND ura.branch_id IS NULL
        AND ura.is_active = true
    );
$$;

-- True iff caller is an active org_owner OR org_admin AND MFA-verified (aal2)
CREATE OR REPLACE FUNCTION app_private.is_org_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT app_private.is_mfa_verified()
    AND EXISTS (
      SELECT 1
      FROM public.user_role_assignments ura
      JOIN public.profiles p ON p.id = ura.user_id
      WHERE ura.user_id = auth.uid()
        AND p.status = 'active'
        AND ura.organization_id = p.organization_id
        AND ura.role IN ('org_owner', 'org_admin')
        AND ura.branch_id IS NULL
        AND ura.is_active = true
    );
$$;

-- True iff caller is an active branch_admin for the exact branch AND MFA-verified (aal2)
CREATE OR REPLACE FUNCTION app_private.is_branch_admin(p_branch_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT app_private.is_mfa_verified()
    AND p_branch_id IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.user_role_assignments ura
      JOIN public.profiles p ON p.id = ura.user_id
      WHERE ura.user_id = auth.uid()
        AND p.status = 'active'
        AND ura.organization_id = p.organization_id
        AND ura.role = 'branch_admin'
        AND ura.branch_id = p_branch_id
        AND ura.is_active = true
    );
$$;

-- True iff caller can administer the specified (organization_id, branch_id)
CREATE OR REPLACE FUNCTION app_private.can_access_branch(p_org_id UUID, p_branch_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT p_org_id = app_private.current_org_id()
    AND (
      app_private.is_org_admin()
      OR app_private.is_branch_admin(p_branch_id)
    );
$$;

-- True iff caller holds an active coach role for the specified branch
CREATE OR REPLACE FUNCTION app_private.has_active_coach_role(p_branch_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT p_branch_id IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.user_role_assignments ura
      JOIN public.profiles p ON p.id = ura.user_id
      WHERE ura.user_id = auth.uid()
        AND p.status = 'active'
        AND ura.organization_id = p.organization_id
        AND ura.role = 'coach'
        AND ura.branch_id = p_branch_id
        AND ura.is_active = true
    );
$$;

-- True iff caller is the currently assigned active coach for this customer (OD-04)
CREATE OR REPLACE FUNCTION app_private.is_assigned_coach(p_customer_id UUID, p_branch_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT app_private.has_active_coach_role(p_branch_id)
    AND EXISTS (
      SELECT 1
      FROM public.coach_customer_assignments cca
      WHERE cca.coach_id = auth.uid()
        AND cca.customer_id = p_customer_id
        AND cca.branch_id = p_branch_id
        AND cca.organization_id = app_private.current_org_id()
        AND cca.is_active = true
    );
$$;

-- True iff target user holds an active org_owner or org_admin role
-- Used to block branch_admin from seeing or modifying org leadership rows (OD-06)
CREATE OR REPLACE FUNCTION app_private.target_is_org_privileged(p_user_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.user_role_assignments ura
    WHERE ura.user_id = p_user_id
      AND ura.role IN ('org_owner', 'org_admin')
      AND ura.is_active = true
  );
$$;

-- True iff caller is a customer actively assigned to this coach
CREATE OR REPLACE FUNCTION app_private.is_my_assigned_coach(p_coach_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT app_private.is_active_profile()
    AND EXISTS (
      SELECT 1
      FROM public.coach_customer_assignments cca
      WHERE cca.customer_id = auth.uid()
        AND cca.coach_id = p_coach_id
        AND cca.organization_id = app_private.current_org_id()
        AND cca.is_active = true
    );
$$;

-- Caller's active home_branch_id
CREATE OR REPLACE FUNCTION app_private.current_home_branch_id()
RETURNS UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT p.home_branch_id
  FROM public.profiles p
  WHERE p.id = auth.uid()
    AND p.status = 'active';
$$;

-- True iff caller holds an active mobile-only member role (customer/coach) for p_branch_id
-- AND does not hold any privileged admin role (ensures aal1 admins cannot bypass MFA via member policy)
CREATE OR REPLACE FUNCTION app_private.is_non_admin_branch_member(p_branch_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT p_branch_id IS NOT NULL
    AND app_private.is_active_profile()
    AND NOT EXISTS (
      SELECT 1
      FROM public.user_role_assignments admin_ura
      WHERE admin_ura.user_id = auth.uid()
        AND admin_ura.role IN ('org_owner', 'org_admin', 'branch_admin')
        AND admin_ura.is_active = true
    )
    AND EXISTS (
      SELECT 1
      FROM public.user_role_assignments ura
      JOIN public.profiles p ON p.id = ura.user_id
      WHERE ura.user_id = auth.uid()
        AND p.status = 'active'
        AND ura.organization_id = p.organization_id
        AND ura.role IN ('customer', 'coach')
        AND ura.branch_id = p_branch_id
        AND ura.is_active = true
    );
$$;

-- Lock down execute privileges: revoked from PUBLIC/anon, granted only to authenticated/service_role
DO $$
DECLARE
  fn_sig TEXT;
  helper_sigs TEXT[] := ARRAY[
    'app_private.current_org_id()',
    'app_private.current_home_branch_id()',
    'app_private.is_active_profile()',
    'app_private.is_org_owner()',
    'app_private.is_org_admin()',
    'app_private.is_branch_admin(uuid)',
    'app_private.can_access_branch(uuid, uuid)',
    'app_private.has_active_coach_role(uuid)',
    'app_private.is_assigned_coach(uuid, uuid)',
    'app_private.target_is_org_privileged(uuid)',
    'app_private.is_my_assigned_coach(uuid)',
    'app_private.is_non_admin_branch_member(uuid)'
  ];
BEGIN
  FOREACH fn_sig IN ARRAY helper_sigs LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', fn_sig);
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated, service_role', fn_sig);
  END LOOP;
END;
$$;
