-- =============================================================================
-- Migration: 20261226003000_m6_dpdp_consents_retention_and_deletion.sql
-- Purpose:   M6 DPDP Act 2023 / Rules 2025 foundations: 18+ age attestation
--            (zero govt ID documents), versioned privacy notices & consents,
--            category-specific retention policies, legal holds, 7d/30d account
--            deletion workflow, non-PII deletion tombstone registry, and
--            server-side export job audit table.
-- Decisions: OD-14 (Proposed — counsel/CA review pre-launch),
--            OD-03 Option A1 (NO refunds table),
--            Option B1 (NO challenges / challenge_enrolments tables).
-- =============================================================================

CREATE TYPE public.deletion_request_status AS ENUM (
  'requested',
  'in_review',
  'legal_hold',
  'verified_pending_purge',
  'completed',
  'cancelled'
);

CREATE TYPE public.retention_data_category AS ENUM (
  'food_gallery_photos',
  'pending_uploads',
  'exports_private_files',
  'operational_personal_data',
  'security_access_logs',
  'gst_accounting_records',
  'backups_post_deletion'
);

CREATE TYPE public.export_format AS ENUM (
  'csv',
  'pdf',
  'json'
);

CREATE TYPE public.export_status AS ENUM (
  'queued',
  'ready',
  'expired',
  'failed'
);

-- 1. Versioned privacy notices (English & Hindi target per provisional OD-17)
CREATE TABLE public.privacy_notice_versions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  notice_code TEXT NOT NULL CHECK (char_length(trim(notice_code)) BETWEEN 2 AND 60),
  version_label TEXT NOT NULL CHECK (char_length(trim(version_label)) BETWEEN 1 AND 32),
  language_code TEXT NOT NULL CHECK (language_code IN ('en', 'hi')),
  title TEXT NOT NULL CHECK (char_length(trim(title)) BETWEEN 1 AND 160),
  summary TEXT NOT NULL CHECK (char_length(trim(summary)) BETWEEN 1 AND 2000),
  is_active BOOLEAN NOT NULL DEFAULT true,
  published_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT uq_privacy_notice_version UNIQUE (organization_id, notice_code, version_label, language_code)
);

ALTER TABLE public.privacy_notice_versions ENABLE ROW LEVEL SECURITY;

-- 2. Explicit 18+ age eligibility attestation (ZERO govt ID docs collected)
CREATE TABLE public.age_eligibility_attestations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  user_id UUID NOT NULL UNIQUE REFERENCES public.profiles(id) ON DELETE RESTRICT,
  is_18_plus_confirmed BOOLEAN NOT NULL CHECK (is_18_plus_confirmed = true),
  notice_version_id UUID NULL REFERENCES public.privacy_notice_versions(id) ON DELETE RESTRICT,
  attested_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.age_eligibility_attestations ENABLE ROW LEVEL SECURITY;

-- 3. Unbundled consent grant & withdrawal ledger (append-only)
CREATE TABLE public.user_consents (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  notice_version_id UUID NOT NULL REFERENCES public.privacy_notice_versions(id) ON DELETE RESTRICT,
  purpose_code TEXT NOT NULL CHECK (
    purpose_code IN (
      'terms_and_privacy',
      'wellness_tracking',
      'food_gallery_coach_view',
      'promotional_notifications'
    )
  ),
  granted BOOLEAN NOT NULL,
  ip_hash TEXT NULL CHECK (ip_hash IS NULL OR char_length(ip_hash) <= 128),
  recorded_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_user_consents_user_purpose
  ON public.user_consents (user_id, purpose_code, recorded_at DESC);

CREATE TRIGGER trg_user_consents_append_only
  BEFORE UPDATE OR DELETE ON public.user_consents
  FOR EACH ROW EXECUTE FUNCTION app_private.prevent_mutation();

ALTER TABLE public.user_consents ENABLE ROW LEVEL SECURITY;

-- 4. Configurable retention schedule by data category (NOT one global window)
CREATE TABLE public.data_retention_policies (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  data_category public.retention_data_category NOT NULL,
  retention_days INTEGER NULL CHECK (retention_days IS NULL OR retention_days >= 1),
  description TEXT NOT NULL CHECK (char_length(trim(description)) BETWEEN 1 AND 500),
  requires_legal_ca_review BOOLEAN NOT NULL DEFAULT false,
  updated_by UUID NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT uq_org_retention_category UNIQUE (organization_id, data_category),
  CONSTRAINT chk_food_gallery_max_90d CHECK (
    data_category <> 'food_gallery_photos' OR (retention_days IS NOT NULL AND retention_days <= 90)
  ),
  CONSTRAINT chk_backup_max_90d CHECK (
    data_category <> 'backups_post_deletion' OR (retention_days IS NOT NULL AND retention_days <= 90)
  ),
  CONSTRAINT chk_security_log_min_1y CHECK (
    data_category <> 'security_access_logs' OR (retention_days IS NOT NULL AND retention_days >= 365)
  )
);

CREATE TRIGGER trg_retention_policies_updated_at
  BEFORE UPDATE ON public.data_retention_policies
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.data_retention_policies ENABLE ROW LEVEL SECURITY;

-- 5. Statutory / dispute legal holds
CREATE TABLE public.legal_holds (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  hold_scope TEXT NOT NULL CHECK (hold_scope IN ('full_profile', 'financial_only', 'security_only', 'dispute')),
  reason TEXT NOT NULL CHECK (char_length(trim(reason)) BETWEEN 1 AND 500),
  counsel_reference TEXT NULL CHECK (char_length(counsel_reference) <= 120),
  is_active BOOLEAN NOT NULL DEFAULT true,
  placed_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  placed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  lifted_by UUID NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  lifted_at TIMESTAMPTZ NULL,
  expires_at TIMESTAMPTZ NULL
);

CREATE INDEX idx_legal_holds_customer_active
  ON public.legal_holds (customer_id)
  WHERE is_active = true;

ALTER TABLE public.legal_holds ENABLE ROW LEVEL SECURITY;

-- 6. Account deletion requests (7d verification SLA, 30d fulfillment SLA)
CREATE TABLE public.account_deletion_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  status public.deletion_request_status NOT NULL DEFAULT 'requested',
  reason_category TEXT NULL CHECK (char_length(reason_category) <= 80),
  requested_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  review_due_at TIMESTAMPTZ NOT NULL DEFAULT (now() + interval '7 days'),
  fulfillment_due_at TIMESTAMPTZ NOT NULL DEFAULT (now() + interval '30 days'),
  reviewed_by UUID NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  reviewed_at TIMESTAMPTZ NULL,
  review_notes TEXT NULL CHECK (char_length(review_notes) <= 500),
  retained_categories_jsonb JSONB NOT NULL DEFAULT '[]'::jsonb,
  completed_at TIMESTAMPTZ NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX uq_open_deletion_request_per_user
  ON public.account_deletion_requests (user_id)
  WHERE status IN ('requested', 'in_review', 'legal_hold', 'verified_pending_purge');

CREATE TRIGGER trg_adr_updated_at
  BEFORE UPDATE ON public.account_deletion_requests
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.account_deletion_requests ENABLE ROW LEVEL SECURITY;

-- 7. Non-PII deletion tombstone registry (replayed after DR backup restores)
CREATE TABLE public.deletion_tombstone_registry (
  deleted_user_id UUID PRIMARY KEY,
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  deletion_request_id UUID NOT NULL REFERENCES public.account_deletion_requests(id) ON DELETE RESTRICT,
  completed_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TRIGGER trg_tombstone_append_only
  BEFORE UPDATE OR DELETE ON public.deletion_tombstone_registry
  FOR EACH ROW EXECUTE FUNCTION app_private.prevent_mutation();

ALTER TABLE public.deletion_tombstone_registry ENABLE ROW LEVEL SECURITY;

-- 8. Server-side data export jobs & audit metadata (zero Food Gallery / wellness notes)
CREATE TABLE public.data_export_jobs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID NULL,
  requested_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  requested_role public.app_role NOT NULL,
  report_type TEXT NOT NULL CHECK (char_length(trim(report_type)) BETWEEN 2 AND 80),
  format public.export_format NOT NULL,
  status public.export_status NOT NULL DEFAULT 'queued',
  filters_jsonb JSONB NOT NULL DEFAULT '{}'::jsonb,
  storage_path TEXT NULL,
  row_count INTEGER NULL CHECK (row_count IS NULL OR row_count >= 0),
  error_message TEXT NULL CHECK (char_length(error_message) <= 500),
  expires_at TIMESTAMPTZ NOT NULL DEFAULT (now() + interval '1 hour'),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  completed_at TIMESTAMPTZ NULL,
  CONSTRAINT dej_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id) ON DELETE RESTRICT
);

CREATE INDEX idx_data_export_jobs_requester
  ON public.data_export_jobs (requested_by, created_at DESC);

ALTER TABLE public.data_export_jobs ENABLE ROW LEVEL SECURITY;
