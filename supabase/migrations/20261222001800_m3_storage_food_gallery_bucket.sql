-- =============================================================================
-- Migration: 20261222001800_m3_storage_food_gallery_bucket.sql
-- Purpose:   Create strictly PRIVATE storage bucket for customer Food Gallery.
--            Zero public URLs and ZERO direct client SELECT/INSERT/UPDATE/DELETE
--            policies on storage.objects — all uploads use server-issued signed
--            PUT URLs, all views (customer & assigned coach) use audited 120s
--            signed GET URLs via Edge Functions, and deletions run server-side.
-- Decisions: OD-09 (max 8 MB, JPEG/PNG/WebP only, zero admin/owner access).
-- =============================================================================

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'food-gallery-private',
  'food-gallery-private',
  false,
  8388608,
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE
  SET public = false,
      file_size_limit = EXCLUDED.file_size_limit,
      allowed_mime_types = EXCLUDED.allowed_mime_types;

-- Deliberately NO permissive policies on storage.objects for `food-gallery-private`:
--   * branch_admin, org_admin, org_owner: ZERO access (default deny)
--   * unassigned coaches & other customers: ZERO access (default deny)
--   * owning customer & assigned coach: access strictly via Edge Functions
--     (`media-create-upload-url`, `media-create-view-url`, `media-delete-food-photo`)
--     which enforce quota, magic-byte validation, 90d expiry, and security audit logs.
