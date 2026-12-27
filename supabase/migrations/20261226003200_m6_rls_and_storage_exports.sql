-- =============================================================================
-- Migration: 20261226003200_m6_rls_and_storage_exports.sql
-- Purpose:   Default-deny privileges, strict RBAC/location RLS on all 8 new
--            M6 tables, private `exports-private` Storage bucket, and immediate
--            pending_deletion write-block triggers on normal customer actions.
-- =============================================================================

REVOKE ALL ON TABLE
  public.privacy_notice_versions,
  public.age_eligibility_attestations,
  public.user_consents,
  public.data_retention_policies,
  public.legal_holds,
  public.account_deletion_requests,
  public.deletion_tombstone_registry,
  public.data_export_jobs
FROM PUBLIC, anon, authenticated;

GRANT SELECT ON TABLE public.privacy_notice_versions TO authenticated;
GRANT SELECT ON TABLE public.age_eligibility_attestations TO authenticated;
GRANT SELECT, INSERT ON TABLE public.user_consents TO authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.data_retention_policies TO authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.legal_holds TO authenticated;
GRANT SELECT ON TABLE public.account_deletion_requests TO authenticated;
GRANT SELECT ON TABLE public.data_export_jobs TO authenticated;

GRANT SELECT ON TABLE
  public.analytics_branch_membership_summary,
  public.analytics_collections_daily,
  public.analytics_session_attendance,
  public.analytics_event_participation,
  public.analytics_rewards_summary
TO authenticated, service_role;

GRANT ALL ON TABLE
  public.privacy_notice_versions,
  public.age_eligibility_attestations,
  public.data_retention_policies,
  public.legal_holds,
  public.account_deletion_requests,
  public.data_export_jobs
TO service_role;
GRANT SELECT, INSERT ON TABLE public.user_consents, public.deletion_tombstone_registry TO service_role;

-- 1. privacy_notice_versions
CREATE POLICY pnv_select_org
  ON public.privacy_notice_versions FOR SELECT TO authenticated
  USING (organization_id = app_private.current_org_id() AND is_active = true);

-- 2. age_eligibility_attestations (self or org_admin aal2)
CREATE POLICY aea_select_self_or_org
  ON public.age_eligibility_attestations FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND (user_id = auth.uid() OR app_private.is_org_admin())
  );

-- 3. user_consents (self append-only; org_admin read)
CREATE POLICY uc_select_self_or_org
  ON public.user_consents FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND (user_id = auth.uid() OR app_private.is_org_admin())
  );

CREATE POLICY uc_insert_self
  ON public.user_consents FOR INSERT TO authenticated
  WITH CHECK (
    organization_id = app_private.current_org_id()
    AND user_id = auth.uid()
    AND app_private.is_active_profile()
  );

-- 4. data_retention_policies (org_admin read; org_owner aal2 write ONLY)
CREATE POLICY drp_select_org_admin
  ON public.data_retention_policies FOR SELECT TO authenticated
  USING (organization_id = app_private.current_org_id() AND app_private.is_org_admin());

CREATE POLICY drp_write_org_owner
  ON public.data_retention_policies FOR ALL TO authenticated
  USING (organization_id = app_private.current_org_id() AND app_private.is_org_owner())
  WITH CHECK (organization_id = app_private.current_org_id() AND app_private.is_org_owner());

-- 5. legal_holds (org_admin / org_owner aal2 ONLY)
CREATE POLICY lh_all_org_admin
  ON public.legal_holds FOR ALL TO authenticated
  USING (organization_id = app_private.current_org_id() AND app_private.is_org_admin())
  WITH CHECK (organization_id = app_private.current_org_id() AND app_private.is_org_admin());

-- 6. account_deletion_requests (self or org_admin aal2)
CREATE POLICY adr_select_self_or_org
  ON public.account_deletion_requests FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND (user_id = auth.uid() OR app_private.is_org_admin())
  );

-- 7. deletion_tombstone_registry (service_role only — zero client policy)

-- 8. data_export_jobs (self, own-branch BA, or org_admin/owner; coaches denied bulk)
CREATE POLICY dej_select_scoped
  ON public.data_export_jobs FOR SELECT TO authenticated
  USING (
    organization_id = app_private.current_org_id()
    AND (
      requested_by = auth.uid()
      OR app_private.is_org_admin()
      OR (branch_id IS NOT NULL AND app_private.is_branch_admin(branch_id))
    )
  );

-- Immediate pending_deletion / deleted block on customer write tables
CREATE OR REPLACE FUNCTION app_private.guard_active_profile_write()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_status public.profile_status;
BEGIN
  IF auth.uid() IS NULL THEN
    RETURN NEW;
  END IF;

  SELECT status INTO v_status FROM public.profiles WHERE id = auth.uid();
  IF v_status IS DISTINCT FROM 'active' THEN
    RAISE EXCEPTION 'ACCOUNT_DEACTIVATED: Account is % and cannot perform this action.', v_status
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION app_private.guard_active_profile_write() FROM PUBLIC;

CREATE TRIGGER trg_block_deleted_wellness_logs
  BEFORE INSERT OR UPDATE ON public.daily_wellness_logs
  FOR EACH ROW EXECUTE FUNCTION app_private.guard_active_profile_write();

CREATE TRIGGER trg_block_deleted_food_gallery
  BEFORE INSERT OR UPDATE ON public.food_gallery_entries
  FOR EACH ROW EXECUTE FUNCTION app_private.guard_active_profile_write();

CREATE TRIGGER trg_block_deleted_session_bookings
  BEFORE INSERT OR UPDATE ON public.session_bookings
  FOR EACH ROW EXECUTE FUNCTION app_private.guard_active_profile_write();

-- Private exports storage bucket (zero public access; 15m signed URLs only)
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'exports-private',
  'exports-private',
  false,
  10485760,
  ARRAY['text/csv', 'application/pdf', 'application/json']
)
ON CONFLICT (id) DO NOTHING;
