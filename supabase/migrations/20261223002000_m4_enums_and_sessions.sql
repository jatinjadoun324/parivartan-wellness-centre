-- =============================================================================
-- Migration: 20261223002000_m4_enums_and_sessions.sql
-- Purpose:   M4 enums (incl. adding 'event_registration' to payment_order_purpose)
--            and Club Session + Booking tables supporting FIFO waitlist, 2h offer
--            expiry, 6h cancellation cutoff, and max 3 upcoming bookings (OD-12).
-- =============================================================================

ALTER TYPE public.payment_order_purpose ADD VALUE IF NOT EXISTS 'event_registration';

CREATE TYPE public.session_status AS ENUM (
  'draft',
  'published',
  'cancelled',
  'completed'
);

CREATE TYPE public.booking_status AS ENUM (
  'booked',
  'waitlisted',
  'offered',
  'offer_expired',
  'cancelled',
  'attended',
  'no_show'
);

CREATE TYPE public.event_type AS ENUM (
  'event',
  'marathon',
  'workshop',
  'other'
);

CREATE TYPE public.event_status AS ENUM (
  'draft',
  'published',
  'cancelled',
  'completed'
);

CREATE TYPE public.event_registration_status AS ENUM (
  'pending_payment',
  'registered',
  'waitlisted',
  'cancellation_requested',
  'cancelled',
  'checked_in',
  'completed'
);

CREATE TYPE public.cancellation_request_status AS ENUM (
  'pending',
  'approved',
  'rejected'
);

CREATE TYPE public.content_status AS ENUM (
  'draft',
  'published',
  'archived'
);

CREATE TYPE public.exercise_category AS ENUM (
  'exercise',
  'yoga',
  'mobility',
  'breathing',
  'other'
);

CREATE TYPE public.difficulty_level AS ENUM (
  'beginner',
  'intermediate',
  'advanced'
);

CREATE TYPE public.notification_channel AS ENUM (
  'in_app',
  'push'
);

CREATE TYPE public.notification_status AS ENUM (
  'queued',
  'sent',
  'failed',
  'read'
);

-- -----------------------------------------------------------------------------
-- 1. club_sessions
-- -----------------------------------------------------------------------------
CREATE TABLE public.club_sessions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL,
  branch_id UUID NOT NULL,
  coach_id UUID NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  title TEXT NOT NULL CHECK (char_length(trim(title)) BETWEEN 1 AND 160),
  description TEXT NULL CHECK (char_length(description) <= 2000),
  location_room TEXT NULL CHECK (char_length(location_room) <= 120),
  starts_at TIMESTAMPTZ NOT NULL,
  ends_at TIMESTAMPTZ NOT NULL CHECK (ends_at > starts_at),
  capacity INTEGER NOT NULL CHECK (capacity > 0),
  booking_opens_at TIMESTAMPTZ NULL,
  booking_closes_at TIMESTAMPTZ NULL,
  cancellation_cutoff_hours INTEGER NOT NULL DEFAULT 6
    CHECK (cancellation_cutoff_hours >= 0 AND cancellation_cutoff_hours <= 168),
  status public.session_status NOT NULL DEFAULT 'draft',
  created_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT club_sessions_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id)
    ON DELETE RESTRICT
);

CREATE INDEX idx_club_sessions_branch_starts
  ON public.club_sessions (organization_id, branch_id, starts_at)
  WHERE status = 'published';

CREATE TRIGGER trg_club_sessions_updated_at
  BEFORE UPDATE ON public.club_sessions
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.club_sessions ENABLE ROW LEVEL SECURITY;

-- -----------------------------------------------------------------------------
-- 2. session_bookings (OD-12 FIFO waitlist, 2h offer, max 3 upcoming confirmed)
-- -----------------------------------------------------------------------------
CREATE TABLE public.session_bookings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL,
  branch_id UUID NOT NULL,
  session_id UUID NOT NULL REFERENCES public.club_sessions(id) ON DELETE RESTRICT,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  status public.booking_status NOT NULL,
  booked_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  waitlisted_at TIMESTAMPTZ NULL,
  offered_at TIMESTAMPTZ NULL,
  offer_expires_at TIMESTAMPTZ NULL,
  confirmed_at TIMESTAMPTZ NULL,
  cancelled_at TIMESTAMPTZ NULL,
  cancellation_reason TEXT NULL CHECK (char_length(cancellation_reason) <= 500),
  checked_in_at TIMESTAMPTZ NULL,
  checked_in_by UUID NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT session_bookings_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id)
    ON DELETE RESTRICT
);

-- Prevent duplicate active/held bookings for the same session
CREATE UNIQUE INDEX uq_session_bookings_active
  ON public.session_bookings (session_id, customer_id)
  WHERE status IN ('booked', 'waitlisted', 'offered', 'attended');

-- Fast FIFO waitlist queue lookup
CREATE INDEX idx_session_bookings_waitlist_fifo
  ON public.session_bookings (session_id, waitlisted_at ASC, id ASC)
  WHERE status = 'waitlisted';

-- Fast offer expiry sweep
CREATE INDEX idx_session_bookings_offer_expiry
  ON public.session_bookings (offer_expires_at)
  WHERE status = 'offered';

CREATE INDEX idx_session_bookings_customer_status
  ON public.session_bookings (customer_id, status);

CREATE TRIGGER trg_session_bookings_updated_at
  BEFORE UPDATE ON public.session_bookings
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.session_bookings ENABLE ROW LEVEL SECURITY;
