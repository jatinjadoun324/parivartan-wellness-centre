-- =============================================================================
-- Migration: 20261225002700_m5_notifications_fcm.sql
-- Purpose:   Extend notifications for priority, scheduling, quiet-hour deferral,
--            and deduplication; add device_tokens, notification_preferences
--            (default 21:00-08:00 quiet hours), and notification_deliveries (OD-13).
-- =============================================================================

ALTER TABLE public.notifications
  ADD COLUMN priority public.notification_priority NOT NULL DEFAULT 'standard',
  ADD COLUMN scheduled_for TIMESTAMPTZ NULL,
  ADD COLUMN deferred_until TIMESTAMPTZ NULL,
  ADD COLUMN dedupe_key TEXT NULL;

CREATE UNIQUE INDEX uq_notifications_dedupe_key
  ON public.notifications (dedupe_key)
  WHERE dedupe_key IS NOT NULL;

CREATE INDEX idx_notifications_dispatch_queue
  ON public.notifications (status, deferred_until, scheduled_for)
  WHERE status = 'queued';

CREATE TABLE public.device_tokens (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  platform TEXT NOT NULL CHECK (platform IN ('android', 'ios', 'web')),
  fcm_token TEXT NOT NULL UNIQUE CHECK (char_length(trim(fcm_token)) >= 16),
  device_label TEXT NULL CHECK (char_length(device_label) <= 100),
  is_active BOOLEAN NOT NULL DEFAULT true,
  last_seen_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_device_tokens_user_active
  ON public.device_tokens (user_id)
  WHERE is_active = true;

CREATE TRIGGER trg_device_tokens_updated_at
  BEFORE UPDATE ON public.device_tokens
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.device_tokens ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.notification_preferences (
  user_id UUID PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  promotional_enabled BOOLEAN NOT NULL DEFAULT false,
  session_event_reminders_enabled BOOLEAN NOT NULL DEFAULT true,
  wellness_reminders_enabled BOOLEAN NOT NULL DEFAULT true,
  challenge_reward_enabled BOOLEAN NOT NULL DEFAULT true,
  quiet_hours_enabled BOOLEAN NOT NULL DEFAULT true,
  quiet_hours_start TIME NOT NULL DEFAULT '21:00',
  quiet_hours_end TIME NOT NULL DEFAULT '08:00',
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TRIGGER trg_notification_preferences_updated_at
  BEFORE UPDATE ON public.notification_preferences
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.notification_preferences ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.notification_deliveries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  notification_id UUID NOT NULL REFERENCES public.notifications(id) ON DELETE CASCADE,
  device_token_id UUID NOT NULL REFERENCES public.device_tokens(id) ON DELETE CASCADE,
  provider TEXT NOT NULL DEFAULT 'fcm',
  provider_message_id TEXT NULL,
  status TEXT NOT NULL CHECK (status IN ('sent', 'failed', 'invalid_token')),
  attempt_count INTEGER NOT NULL DEFAULT 1 CHECK (attempt_count >= 1),
  next_retry_at TIMESTAMPTZ NULL,
  error_code TEXT NULL,
  attempted_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_notification_deliveries_notif
  ON public.notification_deliveries (notification_id);

ALTER TABLE public.notification_deliveries ENABLE ROW LEVEL SECURITY;
