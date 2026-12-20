-- =============================================================================
-- Migration: 20261221001000_m2_plans_and_memberships.sql
-- Purpose:   Membership plans (org-wide & branch-specific allowed),
--            memberships lifecycle (grace, freeze <=30d/term, prorated upgrades,
--            scheduled downgrades, optional auto-renewal, backdating rules),
--            freeze requests, and append-only membership_status_history.
-- Decisions: OD-01 (INR domestic only), OD-02 (lifecycle), OD-03 (NO refunds)
-- =============================================================================

CREATE TABLE public.membership_plans (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID,
  code TEXT NOT NULL CHECK (code ~ '^[A-Za-z0-9_-]{2,40}$'),
  name TEXT NOT NULL CHECK (char_length(trim(name)) > 0),
  description TEXT,
  duration_days INTEGER NOT NULL CHECK (duration_days > 0),
  price_minor BIGINT NOT NULL CHECK (price_minor >= 0),
  currency CHAR(3) NOT NULL DEFAULT 'INR' CHECK (currency = 'INR'),
  tier_rank INTEGER NOT NULL DEFAULT 1 CHECK (tier_rank >= 1),
  is_online_purchasable BOOLEAN NOT NULL DEFAULT false,
  is_active BOOLEAN NOT NULL DEFAULT true,
  metadata_jsonb JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT fk_plans_org_branch
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches (organization_id, id)
    ON DELETE RESTRICT,
  CONSTRAINT uq_plans_org_code UNIQUE (organization_id, code)
);

CREATE INDEX idx_plans_org_branch_active
  ON public.membership_plans (organization_id, branch_id, is_active);

CREATE TRIGGER trg_membership_plans_updated_at
  BEFORE UPDATE ON public.membership_plans
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.membership_plans ENABLE ROW LEVEL SECURITY;

-- Memberships (core lifecycle entity)
CREATE TABLE public.memberships (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID NOT NULL,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  plan_id UUID NOT NULL REFERENCES public.membership_plans(id) ON DELETE RESTRICT,
  plan_name_snapshot TEXT NOT NULL,
  price_minor_snapshot BIGINT NOT NULL CHECK (price_minor_snapshot >= 0),
  duration_days_snapshot INTEGER NOT NULL CHECK (duration_days_snapshot > 0),
  currency_snapshot CHAR(3) NOT NULL DEFAULT 'INR' CHECK (currency_snapshot = 'INR'),
  source public.membership_source NOT NULL,
  status public.membership_status NOT NULL,
  starts_at TIMESTAMPTZ NOT NULL,
  ends_at TIMESTAMPTZ NOT NULL,
  grace_ends_at TIMESTAMPTZ,
  frozen_days_used INTEGER NOT NULL DEFAULT 0 CHECK (frozen_days_used >= 0 AND frozen_days_used <= 30),
  scheduled_plan_id UUID REFERENCES public.membership_plans(id) ON DELETE RESTRICT,
  scheduled_change_at TIMESTAMPTZ,
  auto_renew_enabled BOOLEAN NOT NULL DEFAULT false,
  auto_renew_authorized_at TIMESTAMPTZ,
  auto_renew_consent_ref TEXT,
  provider_subscription_id TEXT UNIQUE,
  renewed_from_membership_id UUID REFERENCES public.memberships(id) ON DELETE RESTRICT,
  upgraded_from_membership_id UUID REFERENCES public.memberships(id) ON DELETE RESTRICT,
  backdated_days INTEGER NOT NULL DEFAULT 0 CHECK (backdated_days >= 0),
  backdate_reason TEXT,
  backdate_approved_by UUID REFERENCES public.profiles(id) ON DELETE RESTRICT,
  created_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT fk_memberships_org_branch
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches (organization_id, id)
    ON DELETE RESTRICT,
  CONSTRAINT chk_memberships_window CHECK (ends_at > starts_at),
  CONSTRAINT chk_memberships_grace CHECK (
    status <> 'grace' OR grace_ends_at IS NOT NULL
  ),
  CONSTRAINT chk_memberships_backdate_reason CHECK (
    backdated_days = 0
    OR (backdate_reason IS NOT NULL AND char_length(trim(backdate_reason)) > 0)
  ),
  CONSTRAINT chk_memberships_autorenew_consent CHECK (
    auto_renew_enabled = false OR auto_renew_authorized_at IS NOT NULL
  )
);

CREATE INDEX idx_memberships_org_branch_status
  ON public.memberships (organization_id, branch_id, status, ends_at);

CREATE INDEX idx_memberships_customer_status
  ON public.memberships (customer_id, status, ends_at DESC);

CREATE INDEX idx_memberships_expiry_sweep
  ON public.memberships (status, ends_at)
  WHERE status = 'active';

CREATE INDEX idx_memberships_grace_sweep
  ON public.memberships (status, grace_ends_at)
  WHERE status = 'grace';

CREATE TRIGGER trg_memberships_updated_at
  BEFORE UPDATE ON public.memberships
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.memberships ENABLE ROW LEVEL SECURITY;

-- Admin-approved freeze requests (max 30 days cumulative per membership term)
CREATE TABLE public.membership_freeze_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID NOT NULL,
  membership_id UUID NOT NULL REFERENCES public.memberships(id) ON DELETE RESTRICT,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  requested_start_at TIMESTAMPTZ NOT NULL,
  requested_end_at TIMESTAMPTZ NOT NULL,
  approved_days INTEGER CHECK (approved_days IS NULL OR (approved_days > 0 AND approved_days <= 30)),
  status public.membership_freeze_status NOT NULL DEFAULT 'requested',
  reason TEXT NOT NULL CHECK (char_length(trim(reason)) > 0),
  requested_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  approved_by UUID REFERENCES public.profiles(id) ON DELETE RESTRICT,
  decided_at TIMESTAMPTZ,
  ended_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT fk_freeze_org_branch
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches (organization_id, id)
    ON DELETE RESTRICT,
  CONSTRAINT chk_freeze_window CHECK (requested_end_at > requested_start_at)
);

CREATE INDEX idx_freeze_org_branch_status
  ON public.membership_freeze_requests (organization_id, branch_id, status);

CREATE INDEX idx_freeze_membership
  ON public.membership_freeze_requests (membership_id, created_at DESC);

CREATE TRIGGER trg_membership_freeze_updated_at
  BEFORE UPDATE ON public.membership_freeze_requests
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.membership_freeze_requests ENABLE ROW LEVEL SECURITY;

-- Append-only membership status transition history
CREATE TABLE public.membership_status_history (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID NOT NULL,
  membership_id UUID NOT NULL REFERENCES public.memberships(id) ON DELETE RESTRICT,
  from_status public.membership_status,
  to_status public.membership_status NOT NULL,
  change_source TEXT NOT NULL CHECK (char_length(trim(change_source)) > 0),
  reason TEXT,
  changed_by UUID REFERENCES public.profiles(id) ON DELETE RESTRICT,
  metadata_jsonb JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT fk_msh_org_branch
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches (organization_id, id)
    ON DELETE RESTRICT
);

CREATE INDEX idx_msh_membership_created
  ON public.membership_status_history (membership_id, created_at DESC);

CREATE TRIGGER trg_membership_status_history_append_only
  BEFORE UPDATE OR DELETE ON public.membership_status_history
  FOR EACH ROW EXECUTE FUNCTION app_private.prevent_mutation();

ALTER TABLE public.membership_status_history ENABLE ROW LEVEL SECURITY;
