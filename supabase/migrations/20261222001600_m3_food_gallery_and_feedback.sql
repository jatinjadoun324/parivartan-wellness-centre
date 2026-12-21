-- =============================================================================
-- Migration: 20261222001600_m3_food_gallery_and_feedback.sql
-- Purpose:   Private Food Gallery metadata (5/day, <=8 MB, JPEG/PNG/WebP,
--            90-day retention) and educational, non-diagnostic coach feedback.
-- Decisions: OD-04 (assigned coach only), OD-09 (zero admin access, no AI train).
-- =============================================================================

CREATE TYPE public.meal_type AS ENUM (
  'breakfast',
  'lunch',
  'dinner',
  'snack',
  'beverage',
  'other'
);

CREATE TYPE public.upload_status AS ENUM (
  'pending_upload',
  'uploaded',
  'validated',
  'rejected',
  'deleted'
);

CREATE TYPE public.feedback_type AS ENUM (
  'food_entry',
  'wellness_log',
  'general'
);

-- -----------------------------------------------------------------------------
-- 1. food_gallery_entries (strictly metadata; binary lives in private bucket)
-- -----------------------------------------------------------------------------
CREATE TABLE public.food_gallery_entries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL,
  branch_id UUID NOT NULL,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  meal_type public.meal_type NOT NULL DEFAULT 'other',
  logged_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  photo_date DATE NOT NULL,
  caption TEXT NULL CHECK (char_length(caption) <= 500),
  storage_bucket TEXT NOT NULL DEFAULT 'food-gallery-private'
    CHECK (storage_bucket = 'food-gallery-private'),
  storage_path TEXT NULL UNIQUE,
  declared_mime_type TEXT NOT NULL
    CHECK (declared_mime_type IN ('image/jpeg', 'image/png', 'image/webp')),
  verified_mime_type TEXT NULL
    CHECK (verified_mime_type IN ('image/jpeg', 'image/png', 'image/webp')),
  file_size_bytes BIGINT NULL
    CHECK (file_size_bytes > 0 AND file_size_bytes <= 8388608),
  sha256_checksum TEXT NULL,
  upload_status public.upload_status NOT NULL DEFAULT 'pending_upload',
  rejection_reason TEXT NULL,
  expires_at TIMESTAMPTZ NOT NULL DEFAULT (now() + interval '90 days'),
  deletion_reason TEXT NULL
    CHECK (deletion_reason IN (
      'customer_deleted',
      'retention_90d',
      'validation_rejected',
      'abandoned_upload',
      'account_deleted'
    )),
  deleted_at TIMESTAMPTZ NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT food_gallery_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id)
    ON DELETE RESTRICT,
  CONSTRAINT food_gallery_deleted_clears_path
    CHECK (upload_status <> 'deleted' OR (storage_path IS NULL AND deleted_at IS NOT NULL))
);

CREATE INDEX idx_food_gallery_customer_photo_date
  ON public.food_gallery_entries (customer_id, photo_date)
  WHERE upload_status IN ('pending_upload', 'uploaded', 'validated');

CREATE INDEX idx_food_gallery_retention_sweep
  ON public.food_gallery_entries (expires_at)
  WHERE upload_status = 'validated' AND storage_path IS NOT NULL;

CREATE INDEX idx_food_gallery_abandoned_sweep
  ON public.food_gallery_entries (created_at)
  WHERE upload_status IN ('pending_upload', 'uploaded');

CREATE TRIGGER trg_food_gallery_updated_at
  BEFORE UPDATE ON public.food_gallery_entries
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.food_gallery_entries ENABLE ROW LEVEL SECURITY;

-- -----------------------------------------------------------------------------
-- 2. coach_feedback (supportive, educational guidance — no diagnosis)
-- -----------------------------------------------------------------------------
CREATE TABLE public.coach_feedback (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL,
  branch_id UUID NOT NULL,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  coach_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  feedback_type public.feedback_type NOT NULL,
  food_entry_id UUID NULL REFERENCES public.food_gallery_entries(id) ON DELETE SET NULL,
  wellness_log_id UUID NULL REFERENCES public.daily_wellness_logs(id) ON DELETE SET NULL,
  message TEXT NOT NULL CHECK (char_length(trim(message)) BETWEEN 1 AND 2000),
  read_at TIMESTAMPTZ NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT coach_feedback_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id)
    ON DELETE RESTRICT,
  CONSTRAINT coach_feedback_polymorphic_check
    CHECK (
      (feedback_type = 'food_entry' AND food_entry_id IS NOT NULL AND wellness_log_id IS NULL)
      OR (feedback_type = 'wellness_log' AND wellness_log_id IS NOT NULL AND food_entry_id IS NULL)
      OR (feedback_type = 'general' AND food_entry_id IS NULL AND wellness_log_id IS NULL)
    )
);

CREATE INDEX idx_coach_feedback_customer_created
  ON public.coach_feedback (customer_id, created_at DESC);

CREATE INDEX idx_coach_feedback_food_entry
  ON public.coach_feedback (food_entry_id)
  WHERE food_entry_id IS NOT NULL;

CREATE INDEX idx_coach_feedback_wellness_log
  ON public.coach_feedback (wellness_log_id)
  WHERE wellness_log_id IS NOT NULL;

CREATE TRIGGER trg_coach_feedback_updated_at
  BEFORE UPDATE ON public.coach_feedback
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.coach_feedback ENABLE ROW LEVEL SECURITY;
