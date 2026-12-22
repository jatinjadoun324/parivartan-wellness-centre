-- =============================================================================
-- Migration: 20261222001500_m3_wellness_enums_and_tracker.sql
-- Purpose:   Normalized Daily Wellness Tracker tables (hydration, activity,
--            sleep, custom habits, check-in, reflection) + summary view.
-- Decisions: OD-08 (NO calorie-deficit, weight-loss targets, or body comparisons),
--            OD-15 (client UUID v4 PKs & offline sync timestamps).
-- =============================================================================

CREATE TYPE public.wellness_checkin_status AS ENUM (
  'thriving',
  'steady',
  'tired',
  'stressed',
  'low_energy',
  'unwell'
);

-- -----------------------------------------------------------------------------
-- 1. daily_wellness_logs (1 canonical row per customer per branch-local date)
-- -----------------------------------------------------------------------------
CREATE TABLE public.daily_wellness_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL,
  branch_id UUID NOT NULL,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  log_date DATE NOT NULL,
  sleep_minutes INTEGER NULL CHECK (sleep_minutes BETWEEN 0 AND 1440),
  checkin_status public.wellness_checkin_status NULL,
  personal_reflection TEXT NULL CHECK (char_length(personal_reflection) <= 2000),
  client_created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  client_updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  synced_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT daily_wellness_logs_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id)
    ON DELETE RESTRICT,
  CONSTRAINT daily_wellness_logs_customer_date_uniq
    UNIQUE (customer_id, log_date)
);

CREATE INDEX idx_daily_wellness_logs_customer_date
  ON public.daily_wellness_logs (customer_id, log_date DESC);

CREATE TRIGGER trg_daily_wellness_logs_updated_at
  BEFORE UPDATE ON public.daily_wellness_logs
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.daily_wellness_logs ENABLE ROW LEVEL SECURITY;

-- -----------------------------------------------------------------------------
-- 2. wellness_hydration_entries (multiple water intake entries per day)
-- -----------------------------------------------------------------------------
CREATE TABLE public.wellness_hydration_entries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL,
  branch_id UUID NOT NULL,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  log_date DATE NOT NULL,
  amount_ml INTEGER NOT NULL CHECK (amount_ml BETWEEN 1 AND 5000),
  logged_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at TIMESTAMPTZ NULL,
  client_created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  client_updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  synced_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT wellness_hydration_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id)
    ON DELETE RESTRICT
);

CREATE INDEX idx_wellness_hydration_customer_date
  ON public.wellness_hydration_entries (customer_id, log_date DESC)
  WHERE deleted_at IS NULL;

CREATE TRIGGER trg_wellness_hydration_updated_at
  BEFORE UPDATE ON public.wellness_hydration_entries
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.wellness_hydration_entries ENABLE ROW LEVEL SECURITY;

-- -----------------------------------------------------------------------------
-- 3. wellness_activity_entries (multiple activity entries per day)
-- -----------------------------------------------------------------------------
CREATE TABLE public.wellness_activity_entries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL,
  branch_id UUID NOT NULL,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  log_date DATE NOT NULL,
  activity_type TEXT NOT NULL CHECK (char_length(trim(activity_type)) BETWEEN 1 AND 80),
  duration_minutes INTEGER NOT NULL CHECK (duration_minutes BETWEEN 1 AND 720),
  step_count INTEGER NULL CHECK (step_count BETWEEN 0 AND 200000),
  logged_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at TIMESTAMPTZ NULL,
  client_created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  client_updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  synced_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT wellness_activity_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id)
    ON DELETE RESTRICT
);

CREATE INDEX idx_wellness_activity_customer_date
  ON public.wellness_activity_entries (customer_id, log_date DESC)
  WHERE deleted_at IS NULL;

CREATE TRIGGER trg_wellness_activity_updated_at
  BEFORE UPDATE ON public.wellness_activity_entries
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.wellness_activity_entries ENABLE ROW LEVEL SECURITY;

-- -----------------------------------------------------------------------------
-- 4. wellness_habits (user-created daily habits)
-- -----------------------------------------------------------------------------
CREATE TABLE public.wellness_habits (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL,
  branch_id UUID NOT NULL,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  title TEXT NOT NULL CHECK (char_length(trim(title)) BETWEEN 1 AND 120),
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_archived BOOLEAN NOT NULL DEFAULT false,
  client_created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  client_updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  synced_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT wellness_habits_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id)
    ON DELETE RESTRICT
);

CREATE INDEX idx_wellness_habits_customer
  ON public.wellness_habits (customer_id, is_archived, sort_order);

CREATE TRIGGER trg_wellness_habits_updated_at
  BEFORE UPDATE ON public.wellness_habits
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.wellness_habits ENABLE ROW LEVEL SECURITY;

-- -----------------------------------------------------------------------------
-- 5. wellness_habit_completions (per-habit daily completion state)
-- -----------------------------------------------------------------------------
CREATE TABLE public.wellness_habit_completions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL,
  branch_id UUID NOT NULL,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  habit_id UUID NOT NULL REFERENCES public.wellness_habits(id) ON DELETE CASCADE,
  log_date DATE NOT NULL,
  is_completed BOOLEAN NOT NULL DEFAULT false,
  client_created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  client_updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  synced_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT wellness_habit_completions_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id)
    ON DELETE RESTRICT,
  CONSTRAINT wellness_habit_completions_uniq
    UNIQUE (habit_id, log_date)
);

CREATE INDEX idx_wellness_habit_completions_customer_date
  ON public.wellness_habit_completions (customer_id, log_date DESC);

CREATE TRIGGER trg_wellness_habit_completions_updated_at
  BEFORE UPDATE ON public.wellness_habit_completions
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.wellness_habit_completions ENABLE ROW LEVEL SECURITY;

-- -----------------------------------------------------------------------------
-- 6. Daily summary view (security_invoker = true so caller RLS applies)
-- -----------------------------------------------------------------------------
CREATE VIEW public.v_daily_wellness_summary
WITH (security_invoker = true)
AS
WITH all_dates AS (
  SELECT customer_id, log_date FROM public.daily_wellness_logs
  UNION
  SELECT customer_id, log_date FROM public.wellness_hydration_entries WHERE deleted_at IS NULL
  UNION
  SELECT customer_id, log_date FROM public.wellness_activity_entries WHERE deleted_at IS NULL
  UNION
  SELECT customer_id, log_date FROM public.wellness_habit_completions
),
hydration_agg AS (
  SELECT
    customer_id,
    log_date,
    SUM(amount_ml)::INTEGER AS hydration_ml,
    COUNT(*)::INTEGER AS hydration_entry_count
  FROM public.wellness_hydration_entries
  WHERE deleted_at IS NULL
  GROUP BY customer_id, log_date
),
activity_agg AS (
  SELECT
    customer_id,
    log_date,
    SUM(duration_minutes)::INTEGER AS activity_minutes,
    SUM(step_count)::INTEGER AS total_steps,
    COUNT(*)::INTEGER AS activity_entry_count
  FROM public.wellness_activity_entries
  WHERE deleted_at IS NULL
  GROUP BY customer_id, log_date
),
habits_agg AS (
  SELECT
    hc.customer_id,
    hc.log_date,
    COUNT(*) FILTER (WHERE hc.is_completed)::INTEGER AS habits_completed_count,
    COUNT(*)::INTEGER AS habits_total_count
  FROM public.wellness_habit_completions hc
  GROUP BY hc.customer_id, hc.log_date
)
SELECT
  ad.customer_id,
  ad.log_date,
  l.id AS wellness_log_id,
  l.sleep_minutes,
  l.checkin_status,
  l.personal_reflection,
  COALESCE(h.hydration_ml, 0) AS hydration_ml,
  COALESCE(h.hydration_entry_count, 0) AS hydration_entry_count,
  COALESCE(a.activity_minutes, 0) AS activity_minutes,
  a.total_steps,
  COALESCE(a.activity_entry_count, 0) AS activity_entry_count,
  COALESCE(hb.habits_completed_count, 0) AS habits_completed_count,
  COALESCE(hb.habits_total_count, 0) AS habits_total_count,
  l.updated_at
FROM all_dates ad
LEFT JOIN public.daily_wellness_logs l
  ON l.customer_id = ad.customer_id AND l.log_date = ad.log_date
LEFT JOIN hydration_agg h
  ON h.customer_id = ad.customer_id AND h.log_date = ad.log_date
LEFT JOIN activity_agg a
  ON a.customer_id = ad.customer_id AND a.log_date = ad.log_date
LEFT JOIN habits_agg hb
  ON hb.customer_id = ad.customer_id AND hb.log_date = ad.log_date;
