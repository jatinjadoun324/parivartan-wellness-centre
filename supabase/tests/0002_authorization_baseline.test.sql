-- =============================================================================
-- Test Suite: 0002_authorization_baseline.test.sql
-- Purpose:    Enforce security invariants on every schema migration:
--             1. Zero tables in `public` without Row-Level Security enabled.
--             2. `anon` role cannot execute privileged `app_private` helpers.
--             3. `is_mfa_verified()` denies missing/aal1 claims and allows aal2.
-- Run:        supabase test db
-- =============================================================================

BEGIN;

SELECT plan(5);

-- 1. Every table in `public` MUST have RLS enabled (default-deny invariant)
SELECT is(
  (
    SELECT count(*)::int
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relkind = 'r'
      AND c.relrowsecurity = false
  ),
  0,
  'All tables in public schema must have RLS enabled'
);

-- 2. Anonymous users must NOT have USAGE on app_private schema
SELECT ok(
  NOT has_schema_privilege('anon', 'app_private', 'USAGE'),
  'anon role must not have USAGE on app_private schema'
);

-- 3. Unauthenticated (no claims) must NOT satisfy is_mfa_verified()
SELECT set_config('request.jwt.claims', '', true);
SELECT is(
  app_private.is_mfa_verified(),
  false,
  'is_mfa_verified() must be false when JWT claims are empty'
);

-- 4. AAL1 (password-only, no MFA) must NOT satisfy is_mfa_verified()
SELECT set_config('request.jwt.claims', '{"aal":"aal1","role":"authenticated"}', true);
SELECT is(
  app_private.is_mfa_verified(),
  false,
  'is_mfa_verified() must be false for aal1 session'
);

-- 5. AAL2 (MFA verified) satisfies is_mfa_verified()
SELECT set_config('request.jwt.claims', '{"aal":"aal2","role":"authenticated"}', true);
SELECT is(
  app_private.is_mfa_verified(),
  true,
  'is_mfa_verified() must be true for aal2 session'
);

SELECT * FROM finish();

ROLLBACK;
