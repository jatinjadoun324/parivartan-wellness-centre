-- =============================================================================
-- Migration: 20261220000800_m1_coach_reassign_rpc.sql
-- Purpose:   Atomic, service_role-only RPC for assigning/reassigning a
--            customer's single active coach while preserving full history
--            and writing an operational audit log in the same transaction.
-- Decisions: OD-04 (1 active coach/customer + history), OD-06 (audit scoping)
-- =============================================================================

CREATE OR REPLACE FUNCTION public.fn_assign_or_reassign_coach(
  p_organization_id UUID,
  p_branch_id UUID,
  p_customer_id UUID,
  p_coach_id UUID,
  p_actor_id UUID,
  p_actor_role public.app_role,
  p_reason TEXT DEFAULT NULL,
  p_request_id TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_prev public.coach_customer_assignments%ROWTYPE;
  v_new_id UUID;
  v_action TEXT := 'coach.assign';
BEGIN
  -- Serialize concurrent assignments/reassignments for the same customer
  PERFORM 1
  FROM public.profiles
  WHERE id = p_customer_id
    AND organization_id = p_organization_id
    AND home_branch_id = p_branch_id
    AND status = 'active'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Customer % is not an active member of branch %.',
      p_customer_id, p_branch_id
      USING ERRCODE = '22023';
  END IF;

  -- Close existing active assignment if present (preserve full history)
  SELECT * INTO v_prev
  FROM public.coach_customer_assignments
  WHERE customer_id = p_customer_id
    AND is_active = true
  FOR UPDATE;

  IF FOUND THEN
    IF v_prev.coach_id = p_coach_id AND v_prev.branch_id = p_branch_id THEN
      RETURN jsonb_build_object(
        'status', 'unchanged',
        'assignment_id', v_prev.id,
        'coach_id', v_prev.coach_id,
        'previous_coach_id', NULL
      );
    END IF;

    UPDATE public.coach_customer_assignments
    SET is_active = false,
        unassigned_at = now(),
        unassigned_by = p_actor_id
    WHERE id = v_prev.id;

    v_action := 'coach.reassign';
  END IF;

  -- Insert new active assignment (role/branch validated by trigger; uniqueness by partial index)
  INSERT INTO public.coach_customer_assignments (
    organization_id,
    branch_id,
    coach_id,
    customer_id,
    is_active,
    assigned_by,
    assigned_at,
    reason
  )
  VALUES (
    p_organization_id,
    p_branch_id,
    p_coach_id,
    p_customer_id,
    true,
    p_actor_id,
    now(),
    p_reason
  )
  RETURNING id INTO v_new_id;

  -- Record operational audit log inside the same transaction
  PERFORM app_private.write_audit_log(
    p_organization_id,
    p_branch_id,
    p_actor_id,
    p_actor_role,
    'operational',
    v_action,
    'coach_customer_assignments',
    v_new_id,
    p_request_id,
    NULL,
    CASE WHEN v_prev.id IS NOT NULL THEN
      jsonb_build_object('coach_id', v_prev.coach_id, 'assignment_id', v_prev.id)
    ELSE NULL END,
    jsonb_build_object('coach_id', p_coach_id, 'customer_id', p_customer_id, 'assignment_id', v_new_id),
    CASE WHEN p_reason IS NOT NULL THEN jsonb_build_object('reason', p_reason) ELSE '{}'::jsonb END
  );

  RETURN jsonb_build_object(
    'status', v_action,
    'assignment_id', v_new_id,
    'coach_id', p_coach_id,
    'previous_coach_id', v_prev.coach_id
  );
END;
$$;

-- Strictly server-only (called by coach-assignment-manage Edge Function using service_role)
REVOKE ALL ON FUNCTION public.fn_assign_or_reassign_coach(
  UUID, UUID, UUID, UUID, UUID, public.app_role, TEXT, TEXT
) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.fn_assign_or_reassign_coach(
  UUID, UUID, UUID, UUID, UUID, public.app_role, TEXT, TEXT
) TO service_role;
