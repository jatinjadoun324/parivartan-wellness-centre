-- =============================================================================
-- Migration: 20261225002500_m5_enums_and_branch_transfers.sql
-- Purpose:   M5 enums, multi-step branch_transfers table (OD-05), and
--            explicit allows_cross_branch_booking flag on membership_plans
--            (OD-05 Option 1 confirmed: default FALSE, org_admin/owner only).
-- =============================================================================

CREATE TYPE public.transfer_status AS ENUM (
  'requested',
  'source_reviewed',
  'destination_accepted',
  'approved',
  'completed',
  'rejected',
  'cancelled'
);

CREATE TYPE public.point_entry_type AS ENUM (
  'earn',
  'redeem',
  'expire',
  'adjustment',
  'reversal'
);

CREATE TYPE public.reward_type AS ENUM (
  'merchandise',
  'discount_coupon',
  'complimentary_session',
  'event_benefit'
);

CREATE TYPE public.redemption_status AS ENUM (
  'requested',
  'approved',
  'fulfilled',
  'cancelled_reversed'
);

CREATE TYPE public.adjustment_request_status AS ENUM (
  'pending',
  'approved',
  'rejected'
);

CREATE TYPE public.notification_priority AS ENUM (
  'standard',
  'promotional',
  'critical_security'
);

-- OD-05 Option 1: explicit opt-in flag for cross-branch session booking
ALTER TABLE public.membership_plans
  ADD COLUMN allows_cross_branch_booking BOOLEAN NOT NULL DEFAULT false;

-- Enforce that only org_admin / org_owner (or service_role) may enable cross-branch booking
CREATE OR REPLACE FUNCTION app_private.guard_cross_branch_plan_flag()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF auth.uid() IS NOT NULL AND NEW.allows_cross_branch_booking = true THEN
    IF (TG_OP = 'INSERT' OR NEW.allows_cross_branch_booking IS DISTINCT FROM OLD.allows_cross_branch_booking)
       AND NOT app_private.is_org_admin() THEN
      RAISE EXCEPTION 'FORBIDDEN: Only org_admin or org_owner may enable allows_cross_branch_booking.'
        USING ERRCODE = '42501';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION app_private.guard_cross_branch_plan_flag() FROM PUBLIC;

CREATE TRIGGER trg_plans_cross_branch_guard
  BEFORE INSERT OR UPDATE ON public.membership_plans
  FOR EACH ROW EXECUTE FUNCTION app_private.guard_cross_branch_plan_flag();

-- -----------------------------------------------------------------------------
-- branch_transfers (multi-step approval workflow — OD-05)
-- -----------------------------------------------------------------------------
CREATE TABLE public.branch_transfers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  from_branch_id UUID NOT NULL,
  to_branch_id UUID NOT NULL,
  status public.transfer_status NOT NULL DEFAULT 'requested',
  effective_at TIMESTAMPTZ NULL,
  reason TEXT NOT NULL CHECK (char_length(trim(reason)) BETWEEN 1 AND 500),
  requested_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  source_reviewed_by UUID NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  source_reviewed_at TIMESTAMPTZ NULL,
  dest_accepted_by UUID NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  dest_accepted_at TIMESTAMPTZ NULL,
  approved_by UUID NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  decided_at TIMESTAMPTZ NULL,
  is_owner_override BOOLEAN NOT NULL DEFAULT false,
  override_reason TEXT NULL CHECK (char_length(override_reason) <= 500),
  decision_notes TEXT NULL CHECK (char_length(decision_notes) <= 500),
  completed_at TIMESTAMPTZ NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT bt_from_branch_fk
    FOREIGN KEY (organization_id, from_branch_id)
    REFERENCES public.branches(organization_id, id) ON DELETE RESTRICT,
  CONSTRAINT bt_to_branch_fk
    FOREIGN KEY (organization_id, to_branch_id)
    REFERENCES public.branches(organization_id, id) ON DELETE RESTRICT,
  CONSTRAINT chk_bt_distinct_branches CHECK (from_branch_id <> to_branch_id),
  CONSTRAINT chk_bt_override_reason CHECK (
    is_owner_override = false OR char_length(trim(COALESCE(override_reason, ''))) > 0
  )
);

-- Only one open transfer request per customer at a time
CREATE UNIQUE INDEX uq_branch_transfers_open
  ON public.branch_transfers (customer_id)
  WHERE status IN ('requested', 'source_reviewed', 'destination_accepted', 'approved');

CREATE INDEX idx_branch_transfers_branches_status
  ON public.branch_transfers (organization_id, status, from_branch_id, to_branch_id);

CREATE TRIGGER trg_branch_transfers_updated_at
  BEFORE UPDATE ON public.branch_transfers
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.branch_transfers ENABLE ROW LEVEL SECURITY;
