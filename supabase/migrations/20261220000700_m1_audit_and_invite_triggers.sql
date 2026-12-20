-- =============================================================================
-- Migration: 20261220000700_m1_audit_and_invite_triggers.sql
-- Purpose:   Privileged audit-log writer helper, invite acceptance activation
--            trigger on auth.users, and minimal coach customer view.
-- Decisions: OD-04, OD-07
-- =============================================================================

-- Server-only audit writer (service_role only; clients cannot forge audit rows)
CREATE OR REPLACE FUNCTION app_private.write_audit_log(
  p_organization_id UUID,
  p_branch_id UUID,
  p_actor_id UUID,
  p_actor_role public.app_role,
  p_log_category public.audit_log_category,
  p_action TEXT,
  p_entity_type TEXT,
  p_entity_id UUID DEFAULT NULL,
  p_request_id TEXT DEFAULT NULL,
  p_ip_hash TEXT DEFAULT NULL,
  p_before_state JSONB DEFAULT NULL,
  p_after_state JSONB DEFAULT NULL,
  p_metadata JSONB DEFAULT '{}'::jsonb
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_id UUID;
BEGIN
  INSERT INTO public.audit_logs (
    organization_id,
    branch_id,
    actor_id,
    actor_role,
    log_category,
    action,
    entity_type,
    entity_id,
    request_id,
    ip_hash,
    before_state_jsonb,
    after_state_jsonb,
    metadata_jsonb
  )
  VALUES (
    p_organization_id,
    p_branch_id,
    p_actor_id,
    p_actor_role,
    p_log_category,
    p_action,
    p_entity_type,
    p_entity_id,
    p_request_id,
    p_ip_hash,
    p_before_state,
    p_after_state,
    coalesce(p_metadata, '{}'::jsonb)
  )
  RETURNING id INTO v_id;

  RETURN v_id;
END;
$$;

REVOKE ALL ON FUNCTION app_private.write_audit_log(
  UUID, UUID, UUID, public.app_role, public.audit_log_category,
  TEXT, TEXT, UUID, TEXT, TEXT, JSONB, JSONB, JSONB
) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION app_private.write_audit_log(
  UUID, UUID, UUID, public.app_role, public.audit_log_category,
  TEXT, TEXT, UUID, TEXT, TEXT, JSONB, JSONB, JSONB
) TO service_role;

-- Activate invited profile & mark invitation accepted once user confirms email / signs in
CREATE OR REPLACE FUNCTION app_private.handle_invited_user_activation()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_invite RECORD;
BEGIN
  IF (OLD.email_confirmed_at IS NULL AND NEW.email_confirmed_at IS NOT NULL)
     OR (OLD.last_sign_in_at IS NULL AND NEW.last_sign_in_at IS NOT NULL) THEN
    SELECT id, organization_id, branch_id, intended_role
    INTO v_invite
    FROM public.user_invitations
    WHERE auth_user_id = NEW.id
      AND status = 'pending'
    ORDER BY created_at DESC
    LIMIT 1;

    IF FOUND THEN
      UPDATE public.user_invitations
      SET status = 'accepted',
          accepted_at = now()
      WHERE id = v_invite.id;

      UPDATE public.profiles
      SET status = 'active'
      WHERE id = NEW.id
        AND status = 'invited';

      PERFORM app_private.write_audit_log(
        v_invite.organization_id,
        v_invite.branch_id,
        NEW.id,
        v_invite.intended_role,
        'auth',
        'invitation.accepted',
        'user_invitations',
        v_invite.id
      );
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION app_private.handle_invited_user_activation() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_auth_user_invite_activation
  AFTER UPDATE OF email_confirmed_at, last_sign_in_at ON auth.users
  FOR EACH ROW EXECUTE FUNCTION app_private.handle_invited_user_activation();

-- Minimal view for coaches reading assigned customers (SECURITY INVOKER preserves RLS)
CREATE VIEW public.v_coach_assigned_customers
WITH (security_invoker = true) AS
SELECT
  p.id AS customer_id,
  p.organization_id,
  p.home_branch_id AS branch_id,
  p.full_name,
  p.avatar_storage_path,
  p.preferred_language,
  p.status,
  cca.assigned_at,
  cca.id AS assignment_id
FROM public.coach_customer_assignments cca
JOIN public.profiles p ON p.id = cca.customer_id
WHERE cca.is_active = true
  AND cca.coach_id = auth.uid();

REVOKE ALL ON TABLE public.v_coach_assigned_customers FROM PUBLIC, anon;
GRANT SELECT ON TABLE public.v_coach_assigned_customers TO authenticated;
