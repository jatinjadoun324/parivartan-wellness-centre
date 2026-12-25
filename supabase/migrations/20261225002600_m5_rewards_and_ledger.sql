-- =============================================================================
-- Migration: 20261225002600_m5_rewards_and_ledger.sql
-- Purpose:   Configurable rewards rules, append-only point_ledger (30/day
--            routine cap, 12-month expiry, zero food-photo/weight-loss awards),
--            rewards catalog, redemptions, manual adjustment requests, and
--            derived customer_point_balances view (OD-10).
-- =============================================================================

CREATE TABLE public.organization_reward_settings (
  organization_id UUID PRIMARY KEY REFERENCES public.organizations(id) ON DELETE RESTRICT,
  routine_daily_point_cap INTEGER NOT NULL DEFAULT 30 CHECK (routine_daily_point_cap > 0),
  org_admin_max_adjustment INTEGER NOT NULL DEFAULT 500 CHECK (org_admin_max_adjustment > 0),
  default_expiry_months INTEGER NOT NULL DEFAULT 12 CHECK (default_expiry_months > 0),
  updated_by UUID NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.organization_reward_settings ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.reward_rules (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID NULL,
  action_code TEXT NOT NULL CHECK (
    char_length(trim(action_code)) BETWEEN 2 AND 80
    AND action_code !~* '(food_photo|food_gallery|weight_loss|calorie|body_measurement|extreme_exercise)'
  ),
  title TEXT NOT NULL CHECK (char_length(trim(title)) BETWEEN 1 AND 120),
  points_delta INTEGER NOT NULL CHECK (points_delta > 0),
  counts_toward_daily_cap BOOLEAN NOT NULL DEFAULT true,
  max_per_day INTEGER NULL CHECK (max_per_day IS NULL OR max_per_day > 0),
  expiry_months INTEGER NOT NULL DEFAULT 12 CHECK (expiry_months > 0),
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT rr_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id) ON DELETE RESTRICT,
  CONSTRAINT uq_reward_rule_org_action UNIQUE (organization_id, branch_id, action_code)
);

CREATE TRIGGER trg_reward_rules_updated_at
  BEFORE UPDATE ON public.reward_rules
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.reward_rules ENABLE ROW LEVEL SECURITY;

-- Append-only points ledger (never overwrite balances directly)
CREATE TABLE public.point_ledger (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID NOT NULL,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  rule_id UUID NULL REFERENCES public.reward_rules(id) ON DELETE RESTRICT,
  entry_type public.point_entry_type NOT NULL,
  source_type TEXT NOT NULL CHECK (
    char_length(trim(source_type)) BETWEEN 1 AND 60
    AND source_type !~* '(food_photo|food_gallery|weight_loss|calorie|body_measurement|extreme_exercise)'
  ),
  source_id UUID NULL,
  points_delta INTEGER NOT NULL CHECK (points_delta <> 0),
  expires_at TIMESTAMPTZ NULL,
  reason TEXT NOT NULL CHECK (char_length(trim(reason)) BETWEEN 1 AND 300),
  idempotency_key TEXT NOT NULL UNIQUE,
  awarded_by UUID NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT pl_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id) ON DELETE RESTRICT,
  CONSTRAINT chk_pl_earn_sign CHECK (
    (entry_type = 'earn' AND points_delta > 0)
    OR (entry_type IN ('redeem', 'expire') AND points_delta < 0)
    OR (entry_type = 'reversal' AND points_delta > 0)
    OR (entry_type = 'adjustment')
  )
);

CREATE INDEX idx_point_ledger_customer_created
  ON public.point_ledger (customer_id, created_at DESC);

CREATE INDEX idx_point_ledger_expiry
  ON public.point_ledger (expires_at)
  WHERE entry_type = 'earn' AND expires_at IS NOT NULL;

CREATE TRIGGER trg_point_ledger_append_only
  BEFORE UPDATE OR DELETE ON public.point_ledger
  FOR EACH ROW EXECUTE FUNCTION app_private.prevent_mutation();

ALTER TABLE public.point_ledger ENABLE ROW LEVEL SECURITY;

-- Configurable rewards catalog (non-cash, non-transferable)
CREATE TABLE public.rewards_catalog (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID NULL,
  reward_type public.reward_type NOT NULL,
  title TEXT NOT NULL CHECK (char_length(trim(title)) BETWEEN 1 AND 140),
  description TEXT NULL CHECK (char_length(description) <= 500),
  points_cost INTEGER NOT NULL CHECK (points_cost > 0),
  stock_quantity INTEGER NULL CHECK (stock_quantity IS NULL OR stock_quantity >= 0),
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT rc_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id) ON DELETE RESTRICT
);

CREATE TRIGGER trg_rewards_catalog_updated_at
  BEFORE UPDATE ON public.rewards_catalog
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.rewards_catalog ENABLE ROW LEVEL SECURITY;

-- Reward redemptions
CREATE TABLE public.reward_redemptions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID NOT NULL,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  reward_id UUID NOT NULL REFERENCES public.rewards_catalog(id) ON DELETE RESTRICT,
  status public.redemption_status NOT NULL DEFAULT 'requested',
  points_spent INTEGER NOT NULL CHECK (points_spent > 0),
  ledger_entry_id UUID NOT NULL REFERENCES public.point_ledger(id) ON DELETE RESTRICT,
  reversal_ledger_entry_id UUID NULL REFERENCES public.point_ledger(id) ON DELETE RESTRICT,
  notes TEXT NULL CHECK (char_length(notes) <= 500),
  fulfilled_by UUID NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  fulfilled_at TIMESTAMPTZ NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT red_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id) ON DELETE RESTRICT
);

CREATE TRIGGER trg_reward_redemptions_updated_at
  BEFORE UPDATE ON public.reward_redemptions
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.reward_redemptions ENABLE ROW LEVEL SECURITY;

-- Manual adjustment approval requests (BA -> OA within limit -> OO exceptional)
CREATE TABLE public.point_adjustment_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID NOT NULL,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  requested_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  points_delta INTEGER NOT NULL CHECK (points_delta <> 0),
  reason TEXT NOT NULL CHECK (char_length(trim(reason)) BETWEEN 1 AND 500),
  status public.adjustment_request_status NOT NULL DEFAULT 'pending',
  approved_by UUID NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  decision_notes TEXT NULL CHECK (char_length(decision_notes) <= 500),
  ledger_entry_id UUID NULL REFERENCES public.point_ledger(id) ON DELETE RESTRICT,
  decided_at TIMESTAMPTZ NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT par_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id) ON DELETE RESTRICT
);

CREATE TRIGGER trg_par_updated_at
  BEFORE UPDATE ON public.point_adjustment_requests
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.point_adjustment_requests ENABLE ROW LEVEL SECURITY;

-- Derived customer balance view (respects caller RLS)
CREATE VIEW public.customer_point_balances
WITH (security_invoker = true)
AS
SELECT
  pl.organization_id,
  pl.customer_id,
  COALESCE(SUM(pl.points_delta), 0)::INTEGER AS available_points,
  COALESCE(SUM(pl.points_delta) FILTER (WHERE pl.entry_type = 'earn'), 0)::INTEGER AS lifetime_earned,
  COALESCE(ABS(SUM(pl.points_delta) FILTER (WHERE pl.entry_type = 'redeem')), 0)::INTEGER AS total_redeemed
FROM public.point_ledger pl
GROUP BY pl.organization_id, pl.customer_id;
