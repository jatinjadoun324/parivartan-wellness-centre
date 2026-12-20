-- =============================================================================
-- Migration: 20261220000300_m1_enums_and_tenancy.sql
-- Purpose:   M1 foundational enums plus `organizations` and `branches` tables.
--            Establishes composite `(organization_id, id)` anchor for strict
--            multi-location integrity across all downstream tables.
-- Decisions: OD-06 (branch isolation), OD-07 (invite-only status enums)
-- =============================================================================

-- Core M1 enums
CREATE TYPE public.app_role AS ENUM (
  'customer',
  'coach',
  'branch_admin',
  'org_admin',
  'org_owner'
);

CREATE TYPE public.record_status AS ENUM (
  'active',
  'inactive',
  'archived'
);

CREATE TYPE public.profile_status AS ENUM (
  'invited',
  'active',
  'suspended',
  'pending_deletion',
  'deleted'
);

CREATE TYPE public.invitation_status AS ENUM (
  'pending',
  'accepted',
  'revoked',
  'expired'
);

-- Drives deterministic RLS separation on audit_logs (OD-06)
CREATE TYPE public.audit_log_category AS ENUM (
  'operational',
  'security',
  'auth',
  'ownership',
  'system'
);

-- Organization anchor (single org at launch, schema-ready for multi-org)
CREATE TABLE public.organizations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL CHECK (char_length(trim(name)) > 0),
  slug TEXT NOT NULL UNIQUE CHECK (slug ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$'),
  status public.record_status NOT NULL DEFAULT 'active',
  default_currency CHAR(3) NOT NULL DEFAULT 'INR' CHECK (default_currency ~ '^[A-Z]{3}$'),
  default_timezone TEXT NOT NULL DEFAULT 'Asia/Kolkata',
  settings_jsonb JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TRIGGER trg_organizations_updated_at
  BEFORE UPDATE ON public.organizations
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.organizations ENABLE ROW LEVEL SECURITY;

-- Physical locations (branches)
CREATE TABLE public.branches (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  code TEXT NOT NULL CHECK (code ~ '^[A-Za-z0-9_-]{2,32}$'),
  name TEXT NOT NULL CHECK (char_length(trim(name)) > 0),
  address_line1 TEXT,
  address_line2 TEXT,
  city TEXT NOT NULL CHECK (char_length(trim(city)) > 0),
  state TEXT,
  postal_code TEXT,
  country_code CHAR(2) NOT NULL DEFAULT 'IN' CHECK (country_code ~ '^[A-Z]{2}$'),
  timezone TEXT NOT NULL DEFAULT 'Asia/Kolkata',
  phone TEXT,
  email TEXT,
  status public.record_status NOT NULL DEFAULT 'active',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT uq_branches_org_id UNIQUE (organization_id, id),
  CONSTRAINT uq_branches_org_code UNIQUE (organization_id, code)
);

CREATE INDEX idx_branches_org_status ON public.branches (organization_id, status);

CREATE TRIGGER trg_branches_updated_at
  BEFORE UPDATE ON public.branches
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.branches ENABLE ROW LEVEL SECURITY;
