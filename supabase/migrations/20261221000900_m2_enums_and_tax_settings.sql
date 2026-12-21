-- =============================================================================
-- Migration: 20261221000900_m2_enums_and_tax_settings.sql
-- Purpose:   M2 enums (NO refund policy — OD-03), configurable GST/invoice
--            settings (zero hardcoded GST rate — OD-01), and atomic sequential
--            document numbering table.
-- Decisions: OD-01 (Razorpay, INR, configurable GST), OD-02 (grace/freeze),
--            OD-03 (NO refund policy — no refund enums or tables)
-- =============================================================================

CREATE TYPE public.membership_source AS ENUM (
  'manual_admin',
  'online_purchase',
  'renewal',
  'upgrade'
);

CREATE TYPE public.membership_status AS ENUM (
  'pending_payment',
  'active',
  'grace',
  'frozen',
  'expired',
  'cancelled'
);

CREATE TYPE public.membership_freeze_status AS ENUM (
  'requested',
  'approved',
  'active',
  'ended',
  'rejected',
  'cancelled'
);

CREATE TYPE public.payment_order_purpose AS ENUM (
  'new_membership',
  'renewal',
  'upgrade_proration',
  'auto_renewal'
);

CREATE TYPE public.payment_order_status AS ENUM (
  'created',
  'pending',
  'paid',
  'failed',
  'expired',
  'cancelled'
);

CREATE TYPE public.payment_method AS ENUM (
  'online_gateway',
  'cash',
  'bank_transfer',
  'upi_manual',
  'card_pos',
  'other_manual'
);

CREATE TYPE public.payment_status AS ENUM (
  'captured',
  'failed'
);

CREATE TYPE public.webhook_processing_status AS ENUM (
  'received',
  'processed',
  'ignored_duplicate',
  'failed',
  'invalid_signature'
);

CREATE TYPE public.tax_document_type AS ENUM (
  'payment_receipt',
  'tax_invoice'
);

-- Configurable GST & invoice settings (NEVER hardcode a GST rate; CA verification required)
CREATE TABLE public.organization_tax_settings (
  organization_id UUID PRIMARY KEY REFERENCES public.organizations(id) ON DELETE RESTRICT,
  gst_enabled BOOLEAN NOT NULL DEFAULT false,
  gstin TEXT,
  legal_name TEXT,
  registered_address TEXT,
  state_code TEXT,
  sac_code TEXT,
  gst_rate_bps INTEGER NOT NULL DEFAULT 0 CHECK (gst_rate_bps >= 0 AND gst_rate_bps <= 2800),
  tax_inclusive BOOLEAN NOT NULL DEFAULT false,
  receipt_prefix TEXT NOT NULL DEFAULT 'RCPT',
  invoice_prefix TEXT NOT NULL DEFAULT 'INV',
  ca_verified_at TIMESTAMPTZ,
  ca_verified_by UUID REFERENCES public.profiles(id) ON DELETE RESTRICT,
  updated_by UUID REFERENCES public.profiles(id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT chk_gst_enabled_requires_config CHECK (
    gst_enabled = false
    OR (
      gstin IS NOT NULL
      AND char_length(trim(gstin)) > 0
      AND legal_name IS NOT NULL
      AND char_length(trim(legal_name)) > 0
      AND gst_rate_bps > 0
    )
  )
);

CREATE TRIGGER trg_org_tax_settings_updated_at
  BEFORE UPDATE ON public.organization_tax_settings
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.organization_tax_settings ENABLE ROW LEVEL SECURITY;

-- Atomic sequential receipt/invoice counters per organization & financial year
CREATE TABLE public.invoice_sequences (
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  document_type public.tax_document_type NOT NULL,
  financial_year TEXT NOT NULL CHECK (financial_year ~ '^[0-9]{4}-[0-9]{2}$'),
  last_value BIGINT NOT NULL DEFAULT 0 CHECK (last_value >= 0),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (organization_id, document_type, financial_year)
);

CREATE TRIGGER trg_invoice_sequences_updated_at
  BEFORE UPDATE ON public.invoice_sequences
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.invoice_sequences ENABLE ROW LEVEL SECURITY;
