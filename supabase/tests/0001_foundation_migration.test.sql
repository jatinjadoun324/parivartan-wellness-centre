-- =============================================================================
-- Test Suite: 0001_foundation_migration.test.sql
-- Purpose:    Verify M0 foundational migrations apply cleanly and create
--             expected extensions, private schema, and trigger/auth helpers.
-- Run:        supabase test db
-- =============================================================================

BEGIN;

SELECT plan(6);

SELECT has_extension('pgcrypto', 'pgcrypto extension must be installed');
SELECT has_schema('app_private', 'app_private non-exposed schema must exist');
SELECT has_function('app_private', 'set_updated_at', 'set_updated_at helper exists');
SELECT has_function('app_private', 'prevent_mutation', 'prevent_mutation append-only guard exists');
SELECT has_function('app_private', 'current_aal', 'current_aal helper exists');
SELECT has_function('app_private', 'is_mfa_verified', 'is_mfa_verified helper exists');

SELECT * FROM finish();

ROLLBACK;
