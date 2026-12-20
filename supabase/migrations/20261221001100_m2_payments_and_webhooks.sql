-- =============================================================================
-- Migration: 20261221001100_m2_payments_and_webhooks.sql
-- Purpose:   Server-created payment orders, append-only verified payments
--            ledger (INR minor units / configurable GST snapshots), and
--            idempotent webhook inbox.
-- Decision:  OD-03 — NO `refunds` table created (strict NO Refund Policy).
-- =============================================================================

CREATE TABLE public.payment_orders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID NOT NULL,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  membership_id UUID NOT NULL REFERENCES public.memberships(id) ON DELETE RESTRICT,
  target_plan_id UUID REFERENCES public.membership_plans(id) ON DELETE RESTRICT,
  purpose public.payment_order_purpose NOT NULL DEFAULT 'new_membership',
  idempotency_key TEXT NOT NULL UNIQUE,
  provider TEXT NOT NULL DEFAULT 'razorpay',
  provider_order_id TEXT UNIQUE,
  subtotal_minor BIGINT NOT NULL CHECK (subtotal_minor >= 0),
  proration_credit_minor BIGINT NOT NULL DEFAULT 0 CHECK (proration_credit_minor >= 0),
  tax_minor BIGINT NOT NULL DEFAULT 0 CHECK (tax_minor >= 0),
  tax_rate_bps_snapshot INTEGER NOT NULL DEFAULT 0 CHECK (tax_rate_bps_snapshot >= 0 AND tax_rate_bps_snapshot <= 2800),
  amount_minor BIGINT NOT NULL CHECK (amount_minor > 0),
  currency CHAR(3) NOT NULL DEFAULT 'INR' CHECK (currency = 'INR'),
  status public.payment_order_status NOT NULL DEFAULT 'created',
  expires_at TIMESTAMPTZ NOT NULL,
  failure_reason TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT fk_payment_orders_org_branch
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches (organization_id, id)
    ON DELETE RESTRICT,
  CONSTRAINT chk_payment_order_total CHECK (amount_minor = subtotal_minor + tax_minor)
);

CREATE INDEX idx_payment_orders_org_branch_status
  ON public.payment_orders (organization_id, branch_id, status, created_at DESC);

CREATE INDEX idx_payment_orders_customer
  ON public.payment_orders (customer_id, created_at DESC);

CREATE TRIGGER trg_payment_orders_updated_at
  BEFORE UPDATE ON public.payment_orders
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.payment_orders ENABLE ROW LEVEL SECURITY;

-- Append-only verified payments ledger (NO refund columns or table — OD-03)
CREATE TABLE public.payments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID NOT NULL,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  membership_id UUID NOT NULL REFERENCES public.memberships(id) ON DELETE RESTRICT,
  payment_order_id UUID REFERENCES public.payment_orders(id) ON DELETE RESTRICT,
  document_type public.tax_document_type NOT NULL DEFAULT 'payment_receipt',
  receipt_number TEXT NOT NULL UNIQUE,
  invoice_number TEXT UNIQUE,
  method public.payment_method NOT NULL,
  provider TEXT,
  provider_payment_id TEXT UNIQUE,
  provider_signature_verified BOOLEAN NOT NULL DEFAULT false,
  external_reference TEXT,
  subtotal_minor BIGINT NOT NULL CHECK (subtotal_minor >= 0),
  tax_minor BIGINT NOT NULL DEFAULT 0 CHECK (tax_minor >= 0),
  tax_rate_bps_snapshot INTEGER NOT NULL DEFAULT 0 CHECK (tax_rate_bps_snapshot >= 0 AND tax_rate_bps_snapshot <= 2800),
  amount_minor BIGINT NOT NULL CHECK (amount_minor >= 0),
  currency CHAR(3) NOT NULL DEFAULT 'INR' CHECK (currency = 'INR'),
  tax_breakdown_jsonb JSONB NOT NULL DEFAULT '{}'::jsonb,
  status public.payment_status NOT NULL DEFAULT 'captured',
  receipt_storage_path TEXT,
  verified_at TIMESTAMPTZ NOT NULL,
  verified_by UUID REFERENCES public.profiles(id) ON DELETE RESTRICT,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT fk_payments_org_branch
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches (organization_id, id)
    ON DELETE RESTRICT,
  CONSTRAINT chk_payment_total CHECK (amount_minor = subtotal_minor + tax_minor),
  CONSTRAINT chk_tax_invoice_number CHECK (
    document_type <> 'tax_invoice' OR invoice_number IS NOT NULL
  )
);

CREATE INDEX idx_payments_org_branch_created
  ON public.payments (organization_id, branch_id, created_at DESC);

CREATE INDEX idx_payments_customer_created
  ON public.payments (customer_id, created_at DESC);

CREATE TRIGGER trg_payments_append_only
  BEFORE UPDATE OR DELETE ON public.payments
  FOR EACH ROW EXECUTE FUNCTION app_private.prevent_mutation();

ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;

-- Append-only webhook inbox (service_role ONLY; zero client access)
CREATE TABLE public.payment_webhook_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  provider TEXT NOT NULL,
  provider_event_id TEXT NOT NULL,
  event_type TEXT NOT NULL,
  signature_valid BOOLEAN NOT NULL,
  processing_status public.webhook_processing_status NOT NULL,
  payload_jsonb JSONB NOT NULL,
  error_message TEXT,
  received_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  processed_at TIMESTAMPTZ,
  CONSTRAINT uq_webhook_provider_event UNIQUE (provider, provider_event_id)
);

CREATE TRIGGER trg_payment_webhook_events_no_delete
  BEFORE DELETE ON public.payment_webhook_events
  FOR EACH ROW EXECUTE FUNCTION app_private.prevent_mutation();

ALTER TABLE public.payment_webhook_events ENABLE ROW LEVEL SECURITY;
