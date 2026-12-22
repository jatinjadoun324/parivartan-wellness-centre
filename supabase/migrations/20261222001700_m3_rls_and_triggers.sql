-- =============================================================================
-- Migration: 20261222001700_m3_rls_and_triggers.sql
-- Purpose:   7-day branch-local edit window trigger, cross-owner integrity
--            triggers, coach feedback guards, default-deny grants, and strict
--            RLS policies across all M3 tables.
-- Decisions: OD-04 (assigned coach only),
--            OD-08 (today + prev 7 days editable; older read-only),
--            OD-09 (ZERO branch_admin / org_admin / org_owner access).
-- =============================================================================

-- Branch-local calendar date helper
CREATE OR REPLACE FUNCTION app_private.branch_local_today(p_branch_id UUID)
RETURNS DATE
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT (now() AT TIME ZONE b.timezone)::date
  FROM public.branches b
  WHERE b.id = p_branch_id;
$$;

REVOKE ALL ON FUNCTION app_private.branch_local_today(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION app_private.branch_local_today(UUID) TO authenticated, service_role;

-- Enforce today + previous 7 calendar days edit window & immutable ownership
CREATE OR REPLACE FUNCTION app_private.enforce_wellness_edit_window()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_today DATE;
BEGIN
  IF TG_OP = 'UPDATE' THEN
    IF NEW.organization_id <> OLD.organization_id
       OR NEW.branch_id <> OLD.branch_id
       OR NEW.customer_id <> OLD.customer_id THEN
      RAISE EXCEPTION 'WELLNESS_IMMUTABLE_OWNER: Cannot change organization, branch, or customer.'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  v_today := app_private.branch_local_today(NEW.branch_id);
  IF v_today IS NULL THEN
    RAISE EXCEPTION 'WELLNESS_INVALID_BRANCH: Unknown branch %', NEW.branch_id
      USING ERRCODE = '23503';
  END IF;

  IF TG_OP = 'UPDATE' AND (OLD.log_date < (v_today - 7) OR OLD.log_date > v_today) THEN
    RAISE EXCEPTION 'WELLNESS_WINDOW_EXPIRED: Entries older than 7 days are read-only.'
      USING ERRCODE = '23514';
  END IF;

  IF NEW.log_date > v_today THEN
    RAISE EXCEPTION 'WELLNESS_FUTURE_DATE_NOT_ALLOWED: Future wellness entries are not allowed.'
      USING ERRCODE = '23514';
  END IF;

  IF NEW.log_date < (v_today - 7) THEN
    RAISE EXCEPTION 'WELLNESS_WINDOW_EXPIRED: Entries older than 7 days are read-only.'
      USING ERRCODE = '23514';
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION app_private.enforce_wellness_edit_window() FROM PUBLIC;

CREATE TRIGGER trg_daily_wellness_logs_window
  BEFORE INSERT OR UPDATE ON public.daily_wellness_logs
  FOR EACH ROW EXECUTE FUNCTION app_private.enforce_wellness_edit_window();

CREATE TRIGGER trg_wellness_hydration_window
  BEFORE INSERT OR UPDATE ON public.wellness_hydration_entries
  FOR EACH ROW EXECUTE FUNCTION app_private.enforce_wellness_edit_window();

CREATE TRIGGER trg_wellness_activity_window
  BEFORE INSERT OR UPDATE ON public.wellness_activity_entries
  FOR EACH ROW EXECUTE FUNCTION app_private.enforce_wellness_edit_window();

CREATE TRIGGER trg_wellness_habit_completions_window
  BEFORE INSERT OR UPDATE ON public.wellness_habit_completions
  FOR EACH ROW EXECUTE FUNCTION app_private.enforce_wellness_edit_window();

-- Immutable owner on wellness_habits
CREATE OR REPLACE FUNCTION app_private.enforce_wellness_habit_owner()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NEW.organization_id <> OLD.organization_id
     OR NEW.branch_id <> OLD.branch_id
     OR NEW.customer_id <> OLD.customer_id THEN
    RAISE EXCEPTION 'WELLNESS_IMMUTABLE_OWNER: Cannot change habit ownership.'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION app_private.enforce_wellness_habit_owner() FROM PUBLIC;

CREATE TRIGGER trg_wellness_habits_owner
  BEFORE UPDATE ON public.wellness_habits
  FOR EACH ROW EXECUTE FUNCTION app_private.enforce_wellness_habit_owner();

-- Ensure habit_id belongs to same customer & organization
CREATE OR REPLACE FUNCTION app_private.enforce_habit_completion_owner()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM public.wellness_habits h
    WHERE h.id = NEW.habit_id
      AND h.customer_id = NEW.customer_id
      AND h.organization_id = NEW.organization_id
  ) THEN
    RAISE EXCEPTION 'WELLNESS_HABIT_OWNER_MISMATCH: Habit does not belong to customer.'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION app_private.enforce_habit_completion_owner() FROM PUBLIC;

CREATE TRIGGER trg_wellness_habit_completions_owner
  BEFORE INSERT OR UPDATE ON public.wellness_habit_completions
  FOR EACH ROW EXECUTE FUNCTION app_private.enforce_habit_completion_owner();

-- Coach feedback integrity & customer read_at-only update guard
CREATE OR REPLACE FUNCTION app_private.enforce_coach_feedback_integrity()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    -- Verify active coach-customer assignment in exact (org, branch)
    IF NOT EXISTS (
      SELECT 1
      FROM public.coach_customer_assignments cca
      WHERE cca.organization_id = NEW.organization_id
        AND cca.branch_id = NEW.branch_id
        AND cca.coach_id = NEW.coach_id
        AND cca.customer_id = NEW.customer_id
        AND cca.is_active = true
    ) THEN
      RAISE EXCEPTION 'COACH_NOT_ASSIGNED: Coach is not actively assigned to this customer.'
        USING ERRCODE = '42501';
    END IF;

    IF NEW.food_entry_id IS NOT NULL AND NOT EXISTS (
      SELECT 1
      FROM public.food_gallery_entries fg
      WHERE fg.id = NEW.food_entry_id
        AND fg.customer_id = NEW.customer_id
        AND fg.organization_id = NEW.organization_id
        AND fg.branch_id = NEW.branch_id
        AND fg.upload_status = 'validated'
    ) THEN
      RAISE EXCEPTION 'FEEDBACK_INVALID_FOOD_ENTRY: Food photo must exist, belong to customer, and be validated.'
        USING ERRCODE = '23514';
    END IF;

    IF NEW.wellness_log_id IS NOT NULL AND NOT EXISTS (
      SELECT 1
      FROM public.daily_wellness_logs wl
      WHERE wl.id = NEW.wellness_log_id
        AND wl.customer_id = NEW.customer_id
        AND wl.organization_id = NEW.organization_id
        AND wl.branch_id = NEW.branch_id
    ) THEN
      RAISE EXCEPTION 'FEEDBACK_INVALID_WELLNESS_LOG: Wellness log must belong to customer.'
        USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
  END IF;

  -- UPDATE guards
  IF NEW.organization_id <> OLD.organization_id
     OR NEW.branch_id <> OLD.branch_id
     OR NEW.customer_id <> OLD.customer_id
     OR NEW.coach_id <> OLD.coach_id
     OR NEW.feedback_type <> OLD.feedback_type
     OR NEW.food_entry_id IS DISTINCT FROM OLD.food_entry_id
     OR NEW.wellness_log_id IS DISTINCT FROM OLD.wellness_log_id THEN
    RAISE EXCEPTION 'FEEDBACK_IMMUTABLE_LINK: Cannot modify feedback ownership or linked target.'
      USING ERRCODE = '42501';
  END IF;

  -- If caller is the owning customer (not the authoring coach), ONLY read_at may change
  IF auth.uid() = OLD.customer_id AND auth.uid() <> OLD.coach_id THEN
    IF NEW.message IS DISTINCT FROM OLD.message THEN
      RAISE EXCEPTION 'FEEDBACK_CUSTOMER_READ_ONLY: Customers may only mark feedback as read.'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  -- If caller is the authoring coach, only message may change (not customer's read_at)
  IF auth.uid() = OLD.coach_id AND auth.uid() <> OLD.customer_id THEN
    IF NEW.read_at IS DISTINCT FROM OLD.read_at THEN
      RAISE EXCEPTION 'FEEDBACK_COACH_CANNOT_SET_READ: Coaches cannot alter customer read status.'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION app_private.enforce_coach_feedback_integrity() FROM PUBLIC;

CREATE TRIGGER trg_coach_feedback_integrity
  BEFORE INSERT OR UPDATE ON public.coach_feedback
  FOR EACH ROW EXECUTE FUNCTION app_private.enforce_coach_feedback_integrity();

-- -----------------------------------------------------------------------------
-- Default-deny table privileges
-- -----------------------------------------------------------------------------
REVOKE ALL ON TABLE public.daily_wellness_logs FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.wellness_hydration_entries FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.wellness_activity_entries FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.wellness_habits FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.wellness_habit_completions FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.food_gallery_entries FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.coach_feedback FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.v_daily_wellness_summary FROM PUBLIC, anon, authenticated;

GRANT SELECT, INSERT, UPDATE ON TABLE public.daily_wellness_logs TO authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.wellness_hydration_entries TO authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.wellness_activity_entries TO authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.wellness_habits TO authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.wellness_habit_completions TO authenticated;
GRANT SELECT ON TABLE public.v_daily_wellness_summary TO authenticated;

-- Food Gallery mutations go strictly through validated Edge Functions
GRANT SELECT ON TABLE public.food_gallery_entries TO authenticated;

GRANT SELECT, INSERT, UPDATE ON TABLE public.coach_feedback TO authenticated;

GRANT ALL ON TABLE public.daily_wellness_logs,
  public.wellness_hydration_entries,
  public.wellness_activity_entries,
  public.wellness_habits,
  public.wellness_habit_completions,
  public.food_gallery_entries,
  public.coach_feedback
  TO service_role;
GRANT SELECT ON TABLE public.v_daily_wellness_summary TO service_role;

-- -----------------------------------------------------------------------------
-- RLS Policies — ZERO policies for branch_admin, org_admin, org_owner!
-- -----------------------------------------------------------------------------

-- 1. daily_wellness_logs
CREATE POLICY dwl_select_self
  ON public.daily_wellness_logs FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  );

CREATE POLICY dwl_select_assigned_coach
  ON public.daily_wellness_logs FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_assigned_coach(customer_id, branch_id)
  );

CREATE POLICY dwl_insert_self
  ON public.daily_wellness_logs FOR INSERT TO authenticated
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND branch_id = app_private.current_home_branch_id()
    AND customer_id = auth.uid()
  );

CREATE POLICY dwl_update_self
  ON public.daily_wellness_logs FOR UPDATE TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  )
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  );

-- 2. wellness_hydration_entries
CREATE POLICY wh_select_self
  ON public.wellness_hydration_entries FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  );

CREATE POLICY wh_select_assigned_coach
  ON public.wellness_hydration_entries FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_assigned_coach(customer_id, branch_id)
  );

CREATE POLICY wh_insert_self
  ON public.wellness_hydration_entries FOR INSERT TO authenticated
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND branch_id = app_private.current_home_branch_id()
    AND customer_id = auth.uid()
  );

CREATE POLICY wh_update_self
  ON public.wellness_hydration_entries FOR UPDATE TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  )
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  );

-- 3. wellness_activity_entries
CREATE POLICY wa_select_self
  ON public.wellness_activity_entries FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  );

CREATE POLICY wa_select_assigned_coach
  ON public.wellness_activity_entries FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_assigned_coach(customer_id, branch_id)
  );

CREATE POLICY wa_insert_self
  ON public.wellness_activity_entries FOR INSERT TO authenticated
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND branch_id = app_private.current_home_branch_id()
    AND customer_id = auth.uid()
  );

CREATE POLICY wa_update_self
  ON public.wellness_activity_entries FOR UPDATE TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  )
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  );

-- 4. wellness_habits
CREATE POLICY whab_select_self
  ON public.wellness_habits FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  );

CREATE POLICY whab_select_assigned_coach
  ON public.wellness_habits FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_assigned_coach(customer_id, branch_id)
  );

CREATE POLICY whab_insert_self
  ON public.wellness_habits FOR INSERT TO authenticated
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND branch_id = app_private.current_home_branch_id()
    AND customer_id = auth.uid()
  );

CREATE POLICY whab_update_self
  ON public.wellness_habits FOR UPDATE TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  )
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  );

-- 5. wellness_habit_completions
CREATE POLICY whc_select_self
  ON public.wellness_habit_completions FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  );

CREATE POLICY whc_select_assigned_coach
  ON public.wellness_habit_completions FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_assigned_coach(customer_id, branch_id)
  );

CREATE POLICY whc_insert_self
  ON public.wellness_habit_completions FOR INSERT TO authenticated
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND branch_id = app_private.current_home_branch_id()
    AND customer_id = auth.uid()
  );

CREATE POLICY whc_update_self
  ON public.wellness_habit_completions FOR UPDATE TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  )
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  );

-- 6. food_gallery_entries (strictly metadata; NO admin/owner access — OD-09)
CREATE POLICY fge_select_self
  ON public.food_gallery_entries FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
    AND upload_status IN ('pending_upload', 'uploaded', 'validated', 'rejected')
  );

CREATE POLICY fge_select_assigned_coach
  ON public.food_gallery_entries FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND upload_status = 'validated'
    AND app_private.is_assigned_coach(customer_id, branch_id)
  );

-- 7. coach_feedback (NO admin/owner access — OD-04, OD-09)
CREATE POLICY cf_select_self_customer
  ON public.coach_feedback FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  );

CREATE POLICY cf_select_assigned_coach
  ON public.coach_feedback FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND app_private.is_assigned_coach(customer_id, branch_id)
  );

CREATE POLICY cf_insert_assigned_coach
  ON public.coach_feedback FOR INSERT TO authenticated
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND coach_id = auth.uid()
    AND app_private.is_assigned_coach(customer_id, branch_id)
  );

CREATE POLICY cf_update_self_customer_read
  ON public.coach_feedback FOR UPDATE TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  )
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  );

CREATE POLICY cf_update_assigned_coach_author
  ON public.coach_feedback FOR UPDATE TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND coach_id = auth.uid()
    AND app_private.is_assigned_coach(customer_id, branch_id)
  )
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND coach_id = auth.uid()
    AND app_private.is_assigned_coach(customer_id, branch_id)
  );
