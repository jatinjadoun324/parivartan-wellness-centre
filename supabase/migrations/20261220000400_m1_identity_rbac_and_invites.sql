-- =============================================================================
-- Migration: 20261220000400_m1_identity_rbac_and_invites.sql
-- Purpose:   M1 identity, relational RBAC, invite-only tracking,
--            1-active-coach-per-customer assignments with full history, and
--            typed append-only audit logs.
-- Decisions: OD-04, OD-06, OD-07
-- =============================================================================

-- User profiles (mirrors auth.users)
CREATE TABLE public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE RESTRICT,
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  home_branch_id UUID,
  full_name TEXT NOT NULL CHECK (char_length(trim(full_name)) > 0),
  email TEXT,
  phone TEXT,
  avatar_storage_path TEXT,
  preferred_language TEXT NOT NULL DEFAULT 'en',
  timezone TEXT,
  status public.profile_status NOT NULL DEFAULT 'invited',
  deletion_requested_at TIMESTAMPTZ,
  deleted_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT fk_profiles_org_branch
    FOREIGN KEY (organization_id, home_branch_id)
    REFERENCES public.branches (organization_id, id)
    ON DELETE RESTRICT
);

CREATE UNIQUE INDEX uq_profiles_org_lower_email
  ON public.profiles (organization_id, lower(email))
  WHERE email IS NOT NULL AND deleted_at IS NULL;

CREATE INDEX idx_profiles_org_branch_status
  ON public.profiles (organization_id, home_branch_id, status);

CREATE TRIGGER trg_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

-- Single source of truth for RBAC & location scoping (never JWT user_metadata)
CREATE TABLE public.user_role_assignments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  role public.app_role NOT NULL,
  branch_id UUID,
  is_active BOOLEAN NOT NULL DEFAULT true,
  granted_by UUID REFERENCES public.profiles(id) ON DELETE RESTRICT,
  granted_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  revoked_by UUID REFERENCES public.profiles(id) ON DELETE RESTRICT,
  revoked_at TIMESTAMPTZ,
  reason TEXT,
  CONSTRAINT fk_role_assignments_org_branch
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches (organization_id, id)
    ON DELETE RESTRICT,
  CONSTRAINT chk_role_branch_scope CHECK (
    (role IN ('org_owner', 'org_admin') AND branch_id IS NULL)
    OR (role IN ('branch_admin', 'coach', 'customer') AND branch_id IS NOT NULL)
  ),
  CONSTRAINT chk_role_revocation_state CHECK (
    (is_active = true AND revoked_at IS NULL AND revoked_by IS NULL)
    OR (is_active = false AND revoked_at IS NOT NULL)
  )
);

CREATE UNIQUE INDEX uq_active_org_role
  ON public.user_role_assignments (user_id, organization_id, role)
  WHERE branch_id IS NULL AND is_active = true;

CREATE UNIQUE INDEX uq_active_branch_role
  ON public.user_role_assignments (user_id, organization_id, role, branch_id)
  WHERE branch_id IS NOT NULL AND is_active = true;

CREATE INDEX idx_role_assignments_lookup
  ON public.user_role_assignments (user_id, organization_id, role, branch_id)
  WHERE is_active = true;

CREATE INDEX idx_role_assignments_branch_active
  ON public.user_role_assignments (organization_id, branch_id, role)
  WHERE is_active = true;

-- Prevent revoking or deleting the last active org_owner in an organization
CREATE OR REPLACE FUNCTION app_private.prevent_last_org_owner_removal()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_remaining INTEGER;
BEGIN
  IF OLD.role = 'org_owner' AND OLD.is_active = true THEN
    IF TG_OP = 'DELETE' OR NEW.is_active = false OR NEW.role <> 'org_owner' THEN
      SELECT count(*)::int INTO v_remaining
      FROM public.user_role_assignments
      WHERE organization_id = OLD.organization_id
        AND role = 'org_owner'
        AND is_active = true
        AND id <> OLD.id;

      IF v_remaining = 0 THEN
        RAISE EXCEPTION 'Cannot revoke or remove the last active org_owner for organization %.',
          OLD.organization_id
          USING ERRCODE = '23514';
      END IF;
    END IF;
  END IF;

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION app_private.prevent_last_org_owner_removal() FROM PUBLIC;

CREATE TRIGGER trg_protect_last_org_owner
  BEFORE UPDATE OR DELETE ON public.user_role_assignments
  FOR EACH ROW EXECUTE FUNCTION app_private.prevent_last_org_owner_removal();

ALTER TABLE public.user_role_assignments ENABLE ROW LEVEL SECURITY;

-- Invite-only onboarding audit table (OD-07)
CREATE TABLE public.user_invitations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID,
  email TEXT NOT NULL CHECK (char_length(trim(email)) > 3 AND position('@' IN email) > 1),
  full_name TEXT NOT NULL CHECK (char_length(trim(full_name)) > 0),
  intended_role public.app_role NOT NULL,
  status public.invitation_status NOT NULL DEFAULT 'pending',
  invited_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  auth_user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  expires_at TIMESTAMPTZ NOT NULL DEFAULT (now() + interval '7 days'),
  accepted_at TIMESTAMPTZ,
  revoked_by UUID REFERENCES public.profiles(id) ON DELETE RESTRICT,
  revoked_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT fk_invitations_org_branch
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches (organization_id, id)
    ON DELETE RESTRICT,
  CONSTRAINT chk_invitation_branch_scope CHECK (
    (intended_role IN ('org_owner', 'org_admin') AND branch_id IS NULL)
    OR (intended_role IN ('branch_admin', 'coach', 'customer') AND branch_id IS NOT NULL)
  )
);

CREATE UNIQUE INDEX uq_invitations_pending_email
  ON public.user_invitations (organization_id, lower(email))
  WHERE status = 'pending';

CREATE INDEX idx_invitations_org_branch_status
  ON public.user_invitations (organization_id, branch_id, status);

CREATE TRIGGER trg_user_invitations_updated_at
  BEFORE UPDATE ON public.user_invitations
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.user_invitations ENABLE ROW LEVEL SECURITY;

-- Coach <-> Customer assignments: ONE active coach per customer, FULL history kept (OD-04)
CREATE TABLE public.coach_customer_assignments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID NOT NULL,
  coach_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  is_active BOOLEAN NOT NULL DEFAULT true,
  assigned_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  assigned_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  unassigned_at TIMESTAMPTZ,
  unassigned_by UUID REFERENCES public.profiles(id) ON DELETE RESTRICT,
  reason TEXT,
  CONSTRAINT fk_cca_org_branch
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches (organization_id, id)
    ON DELETE RESTRICT,
  CONSTRAINT chk_cca_distinct_users CHECK (coach_id <> customer_id),
  CONSTRAINT chk_cca_lifecycle_state CHECK (
    (is_active = true AND unassigned_at IS NULL AND unassigned_by IS NULL)
    OR (is_active = false AND unassigned_at IS NOT NULL)
  )
);

-- DB-enforced invariant: at most ONE active coach per customer at any time
CREATE UNIQUE INDEX uq_cca_one_active_per_customer
  ON public.coach_customer_assignments (customer_id)
  WHERE is_active = true;

-- Fast RLS lookup for coach reading their assigned customers
CREATE INDEX idx_cca_active_coach_lookup
  ON public.coach_customer_assignments (organization_id, branch_id, coach_id, customer_id)
  WHERE is_active = true;

-- History timeline index
CREATE INDEX idx_cca_customer_history
  ON public.coach_customer_assignments (customer_id, assigned_at DESC);

-- Validate both users hold the expected active role inside the same org & branch
CREATE OR REPLACE FUNCTION app_private.validate_coach_customer_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NEW.is_active = true THEN
    IF NOT EXISTS (
      SELECT 1
      FROM public.user_role_assignments ura
      WHERE ura.organization_id = NEW.organization_id
        AND ura.branch_id = NEW.branch_id
        AND ura.user_id = NEW.coach_id
        AND ura.role = 'coach'
        AND ura.is_active = true
    ) THEN
      RAISE EXCEPTION 'Assigned coach % does not hold an active coach role in branch %.',
        NEW.coach_id, NEW.branch_id
        USING ERRCODE = '23514';
    END IF;

    IF NOT EXISTS (
      SELECT 1
      FROM public.user_role_assignments ura
      WHERE ura.organization_id = NEW.organization_id
        AND ura.branch_id = NEW.branch_id
        AND ura.user_id = NEW.customer_id
        AND ura.role = 'customer'
        AND ura.is_active = true
    ) THEN
      RAISE EXCEPTION 'Target customer % does not hold an active customer role in branch %.',
        NEW.customer_id, NEW.branch_id
        USING ERRCODE = '23514';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION app_private.validate_coach_customer_assignment() FROM PUBLIC;

CREATE TRIGGER trg_validate_coach_customer_assignment
  BEFORE INSERT OR UPDATE ON public.coach_customer_assignments
  FOR EACH ROW EXECUTE FUNCTION app_private.validate_coach_customer_assignment();

ALTER TABLE public.coach_customer_assignments ENABLE ROW LEVEL SECURITY;

-- Append-only typed audit logs (OD-06)
CREATE TABLE public.audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID,
  actor_id UUID REFERENCES public.profiles(id) ON DELETE RESTRICT,
  actor_role public.app_role,
  log_category public.audit_log_category NOT NULL,
  action TEXT NOT NULL CHECK (char_length(trim(action)) > 0),
  entity_type TEXT NOT NULL CHECK (char_length(trim(entity_type)) > 0),
  entity_id UUID,
  request_id TEXT,
  ip_hash TEXT,
  before_state_jsonb JSONB,
  after_state_jsonb JSONB,
  metadata_jsonb JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT fk_audit_logs_org_branch
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches (organization_id, id)
    ON DELETE RESTRICT
);

CREATE INDEX idx_audit_logs_org_created
  ON public.audit_logs (organization_id, created_at DESC);

CREATE INDEX idx_audit_logs_branch_category_created
  ON public.audit_logs (organization_id, branch_id, log_category, created_at DESC)
  WHERE branch_id IS NOT NULL;

CREATE TRIGGER trg_audit_logs_append_only
  BEFORE UPDATE OR DELETE ON public.audit_logs
  FOR EACH ROW EXECUTE FUNCTION app_private.prevent_mutation();

ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;
