-- =============================================================================
-- Migration: 20261223002100_m4_events_categories_and_payment_links.sql
-- Purpose:   Events & Marathons (free + paid INR via Razorpay), configurable
--            categories, unique bib numbers, 48h cancellation requests, minimal
--            in-app notifications table, and exclusive-target extension on
--            payment_orders & payments.
-- Decisions: OD-01 (Razorpay INR + configurable GST),
--            OD-03 Option A (STRICT NO-Refund Policy — zero refunds table!),
--            OD-11 (paid events, categories, bibs, 48h cancel, organizer alerts).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. events (branch_id NULL = org-wide; non-NULL = branch-specific)
-- -----------------------------------------------------------------------------
CREATE TABLE public.events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID NULL,
  event_type public.event_type NOT NULL DEFAULT 'event',
  title TEXT NOT NULL CHECK (char_length(trim(title)) BETWEEN 1 AND 180),
  description TEXT NULL CHECK (char_length(description) <= 4000),
  location_text TEXT NULL CHECK (char_length(location_text) <= 500),
  starts_at TIMESTAMPTZ NOT NULL,
  ends_at TIMESTAMPTZ NOT NULL CHECK (ends_at > starts_at),
  registration_opens_at TIMESTAMPTZ NULL,
  registration_closes_at TIMESTAMPTZ NULL,
  cancellation_cutoff_hours INTEGER NOT NULL DEFAULT 48
    CHECK (cancellation_cutoff_hours >= 0 AND cancellation_cutoff_hours <= 720),
  cancellation_terms_text TEXT NOT NULL
    DEFAULT 'Self-cancellation is allowed up to 48 hours before the event. Later requests require organizer approval. All registrations are non-refundable (OD-03).',
  capacity INTEGER NULL CHECK (capacity IS NULL OR capacity > 0),
  is_paid BOOLEAN NOT NULL DEFAULT false,
  currency CHAR(3) NOT NULL DEFAULT 'INR' CHECK (currency = 'INR'),
  bib_numbers_enabled BOOLEAN NOT NULL DEFAULT false,
  bib_prefix TEXT NULL CHECK (char_length(bib_prefix) <= 16),
  next_bib_number INTEGER NOT NULL DEFAULT 1 CHECK (next_bib_number >= 1),
  cover_storage_path TEXT NULL,
  status public.event_status NOT NULL DEFAULT 'draft',
  cancelled_reason TEXT NULL CHECK (char_length(cancelled_reason) <= 500),
  created_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT events_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id)
    ON DELETE RESTRICT
);

CREATE INDEX idx_events_org_branch_status_starts
  ON public.events (organization_id, branch_id, status, starts_at);

CREATE TRIGGER trg_events_updated_at
  BEFORE UPDATE ON public.events
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.events ENABLE ROW LEVEL SECURITY;

-- -----------------------------------------------------------------------------
-- 2. event_categories (admin-configurable categories & INR minor-unit pricing)
-- -----------------------------------------------------------------------------
CREATE TABLE public.event_categories (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  event_id UUID NOT NULL REFERENCES public.events(id) ON DELETE CASCADE,
  name TEXT NOT NULL CHECK (char_length(trim(name)) BETWEEN 1 AND 120),
  description TEXT NULL CHECK (char_length(description) <= 500),
  fee_minor BIGINT NOT NULL DEFAULT 0 CHECK (fee_minor >= 0),
  capacity INTEGER NULL CHECK (capacity IS NULL OR capacity > 0),
  bib_prefix TEXT NULL CHECK (char_length(bib_prefix) <= 16),
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT uq_event_category_name UNIQUE (event_id, name)
);

CREATE INDEX idx_event_categories_event
  ON public.event_categories (event_id, sort_order)
  WHERE is_active = true;

CREATE TRIGGER trg_event_categories_updated_at
  BEFORE UPDATE ON public.event_categories
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.event_categories ENABLE ROW LEVEL SECURITY;

-- -----------------------------------------------------------------------------
-- 3. event_registrations (unique active per customer; unique bib per event)
-- -----------------------------------------------------------------------------
CREATE TABLE public.event_registrations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL,
  event_id UUID NOT NULL REFERENCES public.events(id) ON DELETE RESTRICT,
  category_id UUID NULL REFERENCES public.event_categories(id) ON DELETE RESTRICT,
  branch_id UUID NOT NULL,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  status public.event_registration_status NOT NULL,
  fee_minor_snapshot BIGINT NOT NULL DEFAULT 0 CHECK (fee_minor_snapshot >= 0),
  currency_snapshot CHAR(3) NOT NULL DEFAULT 'INR' CHECK (currency_snapshot = 'INR'),
  bib_number TEXT NULL CHECK (char_length(trim(bib_number)) BETWEEN 1 AND 32),
  registered_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  cancelled_at TIMESTAMPTZ NULL,
  checked_in_at TIMESTAMPTZ NULL,
  checked_in_by UUID NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  result_notes TEXT NULL CHECK (char_length(result_notes) <= 500),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT event_registrations_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id)
    ON DELETE RESTRICT
);

CREATE UNIQUE INDEX uq_event_registrations_active
  ON public.event_registrations (event_id, customer_id)
  WHERE status <> 'cancelled';

CREATE UNIQUE INDEX uq_event_registrations_bib
  ON public.event_registrations (event_id, bib_number)
  WHERE bib_number IS NOT NULL;

CREATE INDEX idx_event_registrations_event_status
  ON public.event_registrations (event_id, status);

CREATE INDEX idx_event_registrations_customer
  ON public.event_registrations (customer_id, created_at DESC);

CREATE TRIGGER trg_event_registrations_updated_at
  BEFORE UPDATE ON public.event_registrations
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.event_registrations ENABLE ROW LEVEL SECURITY;

-- -----------------------------------------------------------------------------
-- 4. event_cancellation_requests (<48h participant requests requiring approval)
-- -----------------------------------------------------------------------------
CREATE TABLE public.event_cancellation_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID NULL,
  event_id UUID NOT NULL REFERENCES public.events(id) ON DELETE RESTRICT,
  registration_id UUID NOT NULL REFERENCES public.event_registrations(id) ON DELETE RESTRICT,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  reason TEXT NOT NULL CHECK (char_length(trim(reason)) BETWEEN 1 AND 500),
  status public.cancellation_request_status NOT NULL DEFAULT 'pending',
  decided_by UUID NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  decision_notes TEXT NULL CHECK (char_length(decision_notes) <= 500),
  decided_at TIMESTAMPTZ NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT ecr_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id)
    ON DELETE RESTRICT
);

CREATE UNIQUE INDEX uq_ecr_pending_per_registration
  ON public.event_cancellation_requests (registration_id)
  WHERE status = 'pending';

CREATE TRIGGER trg_ecr_updated_at
  BEFORE UPDATE ON public.event_cancellation_requests
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.event_cancellation_requests ENABLE ROW LEVEL SECURITY;

-- -----------------------------------------------------------------------------
-- 5. Minimal in-app notifications queue (used by organizer cancels & waitlist
--    offers in M4; M5 layers FCM device_tokens & delivery tracking on top)
-- -----------------------------------------------------------------------------
CREATE TABLE public.notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID NULL,
  recipient_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  channel public.notification_channel NOT NULL DEFAULT 'in_app',
  notification_type TEXT NOT NULL CHECK (char_length(trim(notification_type)) BETWEEN 1 AND 80),
  title TEXT NOT NULL CHECK (char_length(trim(title)) BETWEEN 1 AND 160),
  body TEXT NOT NULL CHECK (char_length(trim(body)) BETWEEN 1 AND 500),
  data_jsonb JSONB NOT NULL DEFAULT '{}'::jsonb,
  status public.notification_status NOT NULL DEFAULT 'queued',
  read_at TIMESTAMPTZ NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_notifications_recipient_created
  ON public.notifications (recipient_id, created_at DESC);

ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

-- -----------------------------------------------------------------------------
-- 6. Extend existing M2 payment_orders & payments with exclusive-target event FK
--    Zero duplicate ledger tables; preserves 100% of M2 membership rows.
-- -----------------------------------------------------------------------------
ALTER TABLE public.payment_orders
  ALTER COLUMN membership_id DROP NOT NULL,
  ADD COLUMN event_registration_id UUID NULL
    REFERENCES public.event_registrations(id) ON DELETE RESTRICT,
  ADD CONSTRAINT chk_payment_orders_exclusive_target
    CHECK (num_nonnulls(membership_id, event_registration_id) = 1);

CREATE INDEX idx_payment_orders_event_reg
  ON public.payment_orders (event_registration_id)
  WHERE event_registration_id IS NOT NULL;

ALTER TABLE public.payments
  ALTER COLUMN membership_id DROP NOT NULL,
  ADD COLUMN event_registration_id UUID NULL
    REFERENCES public.event_registrations(id) ON DELETE RESTRICT,
  ADD CONSTRAINT chk_payments_exclusive_target
    CHECK (num_nonnulls(membership_id, event_registration_id) = 1);

CREATE INDEX idx_payments_event_reg
  ON public.payments (event_registration_id)
  WHERE event_registration_id IS NOT NULL;
