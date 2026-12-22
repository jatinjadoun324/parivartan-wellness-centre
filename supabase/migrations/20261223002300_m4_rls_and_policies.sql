-- =============================================================================
-- Migration: 20261223002300_m4_rls_and_policies.sql
-- Purpose:   Default-deny privileges and strict RBAC/location RLS policies
--            for all M4 tables (sessions, bookings, events, categories,
--            registrations, cancellation requests, notifications, content).
-- =============================================================================

REVOKE ALL ON TABLE public.club_sessions FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.session_bookings FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.events FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.event_categories FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.event_registrations FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.event_cancellation_requests FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.notifications FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.exercise_library_items FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.healthy_recipes FROM PUBLIC, anon, authenticated;

-- Admin CRUD tables (RLS enforces branch scope + MFA aal2)
GRANT SELECT, INSERT, UPDATE ON TABLE public.club_sessions TO authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.events TO authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.event_categories TO authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.exercise_library_items TO authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.healthy_recipes TO authenticated;

-- Booking/registration mutations strictly through transactional RPCs / EFs
GRANT SELECT ON TABLE public.session_bookings TO authenticated;
GRANT SELECT ON TABLE public.event_registrations TO authenticated;
GRANT SELECT ON TABLE public.event_cancellation_requests TO authenticated;

-- Notifications: users read & mark their own read_at/status
GRANT SELECT, UPDATE (read_at, status) ON TABLE public.notifications TO authenticated;

GRANT ALL ON TABLE
  public.club_sessions,
  public.session_bookings,
  public.events,
  public.event_categories,
  public.event_registrations,
  public.event_cancellation_requests,
  public.notifications,
  public.exercise_library_items,
  public.healthy_recipes
  TO service_role;

-- -----------------------------------------------------------------------------
-- 1. club_sessions
-- -----------------------------------------------------------------------------
CREATE POLICY cs_select_member_published
  ON public.club_sessions FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND status = 'published'
    AND (
      (branch_id = app_private.current_home_branch_id() AND app_private.is_non_admin_branch_member(branch_id))
      OR app_private.has_active_coach_role(branch_id)
    )
  );

CREATE POLICY cs_select_admin
  ON public.club_sessions FOR SELECT TO authenticated
  USING (app_private.can_access_branch(organization_id, branch_id));

CREATE POLICY cs_insert_admin
  ON public.club_sessions FOR INSERT TO authenticated
  WITH CHECK (app_private.can_access_branch(organization_id, branch_id));

CREATE POLICY cs_update_admin
  ON public.club_sessions FOR UPDATE TO authenticated
  USING (app_private.can_access_branch(organization_id, branch_id))
  WITH CHECK (app_private.can_access_branch(organization_id, branch_id));

-- -----------------------------------------------------------------------------
-- 2. session_bookings (NO direct client writes)
-- -----------------------------------------------------------------------------
CREATE POLICY sb_select_self
  ON public.session_bookings FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND customer_id = auth.uid()
  );

CREATE POLICY sb_select_session_coach
  ON public.session_bookings FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND EXISTS (
      SELECT 1 FROM public.club_sessions s
      WHERE s.id = session_id
        AND s.coach_id = auth.uid()
        AND s.branch_id = branch_id
    )
  );

CREATE POLICY sb_select_admin
  ON public.session_bookings FOR SELECT TO authenticated
  USING (app_private.can_access_branch(organization_id, branch_id));

-- -----------------------------------------------------------------------------
-- 3. events (branch_id NULL = org-wide, writable by org_admin/org_owner only)
-- -----------------------------------------------------------------------------
CREATE POLICY ev_select_org_admin
  ON public.events FOR SELECT TO authenticated
  USING (organization_id = app_private.current_org_id() AND app_private.is_org_admin());

CREATE POLICY ev_select_branch_admin
  ON public.events FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND (
      (branch_id IS NULL AND EXISTS (
        SELECT 1 FROM public.user_role_assignments ura
        WHERE ura.user_id = auth.uid()
          AND ura.role = 'branch_admin'
          AND ura.is_active = true
          AND app_private.is_mfa_verified()
      ))
      OR (branch_id IS NOT NULL AND app_private.is_branch_admin(branch_id))
    )
  );

CREATE POLICY ev_select_members_published
  ON public.events FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND status = 'published'
    AND (branch_id IS NULL OR branch_id = app_private.current_home_branch_id())
  );

CREATE POLICY ev_insert_org_admin
  ON public.events FOR INSERT TO authenticated
  WITH CHECK (organization_id = app_private.current_org_id() AND app_private.is_org_admin());

CREATE POLICY ev_insert_branch_admin
  ON public.events FOR INSERT TO authenticated
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND branch_id IS NOT NULL
    AND app_private.is_branch_admin(branch_id)
  );

CREATE POLICY ev_update_org_admin
  ON public.events FOR UPDATE TO authenticated
  USING (organization_id = app_private.current_org_id() AND app_private.is_org_admin())
  WITH CHECK (organization_id = app_private.current_org_id() AND app_private.is_org_admin());

CREATE POLICY ev_update_branch_admin
  ON public.events FOR UPDATE TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND branch_id IS NOT NULL
    AND app_private.is_branch_admin(branch_id)
  )
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND branch_id IS NOT NULL
    AND app_private.is_branch_admin(branch_id)
  );

-- -----------------------------------------------------------------------------
-- 4. event_categories (inherits parent event access)
-- -----------------------------------------------------------------------------
CREATE POLICY ec_select_visible_event
  ON public.event_categories FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND EXISTS (SELECT 1 FROM public.events e WHERE e.id = event_id)
  );

CREATE POLICY ec_write_authorized_event
  ON public.event_categories FOR ALL TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND EXISTS (
      SELECT 1 FROM public.events e
      WHERE e.id = event_id
        AND (
          app_private.is_org_admin()
          OR (e.branch_id IS NOT NULL AND app_private.is_branch_admin(e.branch_id))
        )
    )
  )
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND EXISTS (
      SELECT 1 FROM public.events e
      WHERE e.id = event_id
        AND (
          app_private.is_org_admin()
          OR (e.branch_id IS NOT NULL AND app_private.is_branch_admin(e.branch_id))
        )
    )
  );

-- -----------------------------------------------------------------------------
-- 5. event_registrations & event_cancellation_requests
-- -----------------------------------------------------------------------------
CREATE POLICY er_select_self
  ON public.event_registrations FOR SELECT TO authenticated
  USING (organization_id = app_private.current_org_id() AND customer_id = auth.uid());

CREATE POLICY er_select_admin
  ON public.event_registrations FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND (
      app_private.is_org_admin()
      OR app_private.is_branch_admin(branch_id)
    )
  );

CREATE POLICY ecr_select_self
  ON public.event_cancellation_requests FOR SELECT TO authenticated
  USING (organization_id = app_private.current_org_id() AND customer_id = auth.uid());

CREATE POLICY ecr_select_admin
  ON public.event_cancellation_requests FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND (
      app_private.is_org_admin()
      OR (branch_id IS NOT NULL AND app_private.is_branch_admin(branch_id))
    )
  );

-- -----------------------------------------------------------------------------
-- 6. notifications (strictly recipient-scoped)
-- -----------------------------------------------------------------------------
CREATE POLICY notif_select_self
  ON public.notifications FOR SELECT TO authenticated
  USING (organization_id = app_private.current_org_id() AND recipient_id = auth.uid());

CREATE POLICY notif_update_self
  ON public.notifications FOR UPDATE TO authenticated
  USING (organization_id = app_private.current_org_id() AND recipient_id = auth.uid())
  WITH CHECK (organization_id = app_private.current_org_id() AND recipient_id = auth.uid());

-- -----------------------------------------------------------------------------
-- 7. exercise_library_items & healthy_recipes
-- -----------------------------------------------------------------------------
CREATE POLICY ex_select_org_admin
  ON public.exercise_library_items FOR SELECT TO authenticated
  USING (organization_id = app_private.current_org_id() AND app_private.is_org_admin());

CREATE POLICY ex_select_branch_admin
  ON public.exercise_library_items FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND (
      (branch_id IS NULL AND EXISTS (
        SELECT 1 FROM public.user_role_assignments ura
        WHERE ura.user_id = auth.uid() AND ura.role = 'branch_admin'
          AND ura.is_active = true AND app_private.is_mfa_verified()
      ))
      OR (branch_id IS NOT NULL AND app_private.is_branch_admin(branch_id))
    )
  );

CREATE POLICY ex_select_members_published
  ON public.exercise_library_items FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND status = 'published'
    AND (branch_id IS NULL OR branch_id = app_private.current_home_branch_id())
  );

CREATE POLICY ex_insert_admin
  ON public.exercise_library_items FOR INSERT TO authenticated
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND (app_private.is_org_admin() OR (branch_id IS NOT NULL AND app_private.is_branch_admin(branch_id)))
  );

CREATE POLICY ex_update_admin
  ON public.exercise_library_items FOR UPDATE TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND (app_private.is_org_admin() OR (branch_id IS NOT NULL AND app_private.is_branch_admin(branch_id)))
  )
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND (app_private.is_org_admin() OR (branch_id IS NOT NULL AND app_private.is_branch_admin(branch_id)))
  );

CREATE POLICY hr_select_org_admin
  ON public.healthy_recipes FOR SELECT TO authenticated
  USING (organization_id = app_private.current_org_id() AND app_private.is_org_admin());

CREATE POLICY hr_select_branch_admin
  ON public.healthy_recipes FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND (
      (branch_id IS NULL AND EXISTS (
        SELECT 1 FROM public.user_role_assignments ura
        WHERE ura.user_id = auth.uid() AND ura.role = 'branch_admin'
          AND ura.is_active = true AND app_private.is_mfa_verified()
      ))
      OR (branch_id IS NOT NULL AND app_private.is_branch_admin(branch_id))
    )
  );

CREATE POLICY hr_select_members_published
  ON public.healthy_recipes FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND status = 'published'
    AND (branch_id IS NULL OR branch_id = app_private.current_home_branch_id())
  );

CREATE POLICY hr_insert_admin
  ON public.healthy_recipes FOR INSERT TO authenticated
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND (app_private.is_org_admin() OR (branch_id IS NOT NULL AND app_private.is_branch_admin(branch_id)))
  );

CREATE POLICY hr_update_admin
  ON public.healthy_recipes FOR UPDATE TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND (app_private.is_org_admin() OR (branch_id IS NOT NULL AND app_private.is_branch_admin(branch_id)))
  )
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND (app_private.is_org_admin() OR (branch_id IS NOT NULL AND app_private.is_branch_admin(branch_id)))
  );
