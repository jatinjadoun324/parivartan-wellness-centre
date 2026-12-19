-- =============================================================================
-- Migration: 20261219000100_foundation_extensions_and_schemas.sql
-- Purpose:   Initialize foundational extensions, non-exposed `app_private`
--            schema for security helpers, and reusable audit/timestamp triggers.
-- Scope:     M0 Workspace Foundation ONLY (no business/customer tables yet).
-- =============================================================================

-- Required PostgreSQL extensions
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Non-exposed schema for RLS helpers and internal security primitives
-- PostgREST `api.schemas` exposes `public` only (see supabase/config.toml).
CREATE SCHEMA IF NOT EXISTS app_private;

REVOKE ALL ON SCHEMA app_private FROM PUBLIC;
GRANT USAGE ON SCHEMA app_private TO authenticated;
GRANT USAGE ON SCHEMA app_private TO service_role;

-- Reusable trigger function: maintain `updated_at` in UTC
CREATE OR REPLACE FUNCTION app_private.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION app_private.set_updated_at() FROM PUBLIC;

-- Reusable trigger function: block UPDATE/DELETE on append-only ledgers
-- Used by: payments, membership_status_history, payment_webhook_events,
--          point_ledger, audit_logs (added in M1/M2 migrations).
CREATE OR REPLACE FUNCTION app_private.prevent_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  RAISE EXCEPTION 'Table %.% is append-only; % is not permitted.',
    TG_TABLE_SCHEMA, TG_TABLE_NAME, TG_OP
    USING ERRCODE = '42501';
END;
$$;

REVOKE ALL ON FUNCTION app_private.prevent_mutation() FROM PUBLIC;
