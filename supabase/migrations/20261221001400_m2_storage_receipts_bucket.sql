-- =============================================================================
-- Migration: 20261221001400_m2_storage_receipts_bucket.sql
-- Purpose:   Create strictly PRIVATE storage bucket for payment receipts &
--            GST tax invoices. No public URLs permitted.
-- Path:      {organization_id}/{branch_id}/receipts/{payment_id}.pdf
-- =============================================================================

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'receipts-private',
  'receipts-private',
  false,
  5242880,
  ARRAY['application/pdf']
)
ON CONFLICT (id) DO UPDATE
  SET public = false,
      file_size_limit = EXCLUDED.file_size_limit,
      allowed_mime_types = EXCLUDED.allowed_mime_types;

-- Only owning customer or authorized branch/org admin (aal2) may read receipts via storage API
CREATE POLICY receipts_select_authorized
  ON storage.objects
  FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'receipts-private'
    AND EXISTS (
      SELECT 1
      FROM public.payments p
      WHERE p.receipt_storage_path = storage.objects.name
        AND (
          (p.organization_id = app_private.current_org_id() AND p.customer_id = auth.uid())
          OR app_private.can_access_branch(p.organization_id, p.branch_id)
        )
    )
  );
