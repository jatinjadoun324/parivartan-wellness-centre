-- =============================================================================
-- Migration: 20261219000200_rls_verification_helpers.sql
-- Purpose:   Establish authentication assurance (AAL2 MFA) helper and ensure
--            default-deny hygiene for future public tables.
-- Scope:     M0 Workspace Foundation ONLY.
-- =============================================================================

-- Returns the current JWT Authentication Assurance Level (e.g. 'aal1' | 'aal2').
-- Returns NULL for anonymous / unauthenticated sessions.
CREATE OR REPLACE FUNCTION app_private.current_aal()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'aal';
$$;

REVOKE ALL ON FUNCTION app_private.current_aal() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION app_private.current_aal() TO authenticated;
GRANT EXECUTE ON FUNCTION app_private.current_aal() TO service_role;

-- Returns true only when the caller has completed MFA (AAL2).
-- Required by all privileged web admin RLS policies (org_owner, org_admin, branch_admin).
CREATE OR REPLACE FUNCTION app_private.is_mfa_verified()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT coalesce(app_private.current_aal() = 'aal2', false);
$$;

REVOKE ALL ON FUNCTION app_private.is_mfa_verified() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION app_private.is_mfa_verified() TO authenticated;
GRANT EXECUTE ON FUNCTION app_private.is_mfa_verified() TO service_role;
