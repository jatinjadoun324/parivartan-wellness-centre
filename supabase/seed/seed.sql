-- =============================================================================
-- PARIVARTAN Wellness Platform — Synthetic Development Seed Data (M1)
-- =============================================================================
-- SECURITY RULE (docs/PROJECT_RULES.md & docs/SECURITY.md):
-- ZERO production data, ZERO real PII, ZERO real credentials.
-- All emails use RFC 2606 `.test` domain and accounts have disabled passwords.
-- =============================================================================

-- Deterministic IDs for reproducible local dev & pgTAP testing
-- Org
INSERT INTO public.organizations (id, name, slug, default_currency, default_timezone)
VALUES (
  '00000000-0000-4000-8000-000000000001',
  'PARIVARTAN Dev Organization',
  'parivartan-dev',
  'INR',
  'Asia/Kolkata'
)
ON CONFLICT (id) DO NOTHING;

-- Branches: Branch A & Branch B
INSERT INTO public.branches (id, organization_id, code, name, city, state, country_code, timezone)
VALUES
  (
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000000001',
    'BRANCH-A',
    'Parivartan Branch A (Synthetic)',
    'Jaipur',
    'Rajasthan',
    'IN',
    'Asia/Kolkata'
  ),
  (
    '00000000-0000-4000-8000-000000000102',
    '00000000-0000-4000-8000-000000000001',
    'BRANCH-B',
    'Parivartan Branch B (Synthetic)',
    'Indore',
    'Madhya Pradesh',
    'IN',
    'Asia/Kolkata'
  )
ON CONFLICT (id) DO NOTHING;

-- Synthetic Auth users (non-loginable placeholder password hash)
INSERT INTO auth.users (
  id,
  instance_id,
  aud,
  role,
  email,
  encrypted_password,
  email_confirmed_at,
  raw_app_meta_data,
  raw_user_meta_data,
  created_at,
  updated_at
)
VALUES
  ('00000000-0000-4000-8000-000000001001', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'owner@parivartan.test', '!disabled!', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now()),
  ('00000000-0000-4000-8000-000000001002', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'orgadmin@parivartan.test', '!disabled!', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now()),
  ('00000000-0000-4000-8000-000000001003', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'branchadmin.a@parivartan.test', '!disabled!', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now()),
  ('00000000-0000-4000-8000-000000001004', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'branchadmin.b@parivartan.test', '!disabled!', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now()),
  ('00000000-0000-4000-8000-000000001005', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'coach.a1@parivartan.test', '!disabled!', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now()),
  ('00000000-0000-4000-8000-000000001006', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'coach.a2@parivartan.test', '!disabled!', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now()),
  ('00000000-0000-4000-8000-000000001007', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'customer.a1@parivartan.test', '!disabled!', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now()),
  ('00000000-0000-4000-8000-000000001008', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'customer.a2@parivartan.test', '!disabled!', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now()),
  ('00000000-0000-4000-8000-000000001009', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'customer.b1@parivartan.test', '!disabled!', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now())
ON CONFLICT (id) DO NOTHING;

-- Synthetic profiles
INSERT INTO public.profiles (id, organization_id, home_branch_id, full_name, email, status)
VALUES
  ('00000000-0000-4000-8000-000000001001', '00000000-0000-4000-8000-000000000001', NULL, 'Synthetic Org Owner', 'owner@parivartan.test', 'active'),
  ('00000000-0000-4000-8000-000000001002', '00000000-0000-4000-8000-000000000001', NULL, 'Synthetic Org Admin', 'orgadmin@parivartan.test', 'active'),
  ('00000000-0000-4000-8000-000000001003', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', 'Synthetic Branch Admin A', 'branchadmin.a@parivartan.test', 'active'),
  ('00000000-0000-4000-8000-000000001004', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000102', 'Synthetic Branch Admin B', 'branchadmin.b@parivartan.test', 'active'),
  ('00000000-0000-4000-8000-000000001005', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', 'Synthetic Coach A1', 'coach.a1@parivartan.test', 'active'),
  ('00000000-0000-4000-8000-000000001006', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', 'Synthetic Coach A2', 'coach.a2@parivartan.test', 'active'),
  ('00000000-0000-4000-8000-000000001007', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', 'Synthetic Customer A1', 'customer.a1@parivartan.test', 'active'),
  ('00000000-0000-4000-8000-000000001008', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', 'Synthetic Customer A2', 'customer.a2@parivartan.test', 'active'),
  ('00000000-0000-4000-8000-000000001009', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000102', 'Synthetic Customer B1', 'customer.b1@parivartan.test', 'active')
ON CONFLICT (id) DO NOTHING;

-- Synthetic RBAC role assignments
INSERT INTO public.user_role_assignments (id, organization_id, user_id, role, branch_id, granted_by, reason)
VALUES
  ('00000000-0000-4000-8000-000000002001', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001001', 'org_owner', NULL, NULL, 'Synthetic bootstrap'),
  ('00000000-0000-4000-8000-000000002002', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001002', 'org_admin', NULL, '00000000-0000-4000-8000-000000001001', 'Synthetic seed'),
  ('00000000-0000-4000-8000-000000002003', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001003', 'branch_admin', '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000001001', 'Synthetic seed'),
  ('00000000-0000-4000-8000-000000002004', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001004', 'branch_admin', '00000000-0000-4000-8000-000000000102', '00000000-0000-4000-8000-000000001001', 'Synthetic seed'),
  ('00000000-0000-4000-8000-000000002005', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001005', 'coach', '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000001003', 'Synthetic seed'),
  ('00000000-0000-4000-8000-000000002006', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001006', 'coach', '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000001003', 'Synthetic seed'),
  ('00000000-0000-4000-8000-000000002007', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001007', 'customer', '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000001003', 'Synthetic seed'),
  ('00000000-0000-4000-8000-000000002008', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001008', 'customer', '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000001003', 'Synthetic seed'),
  ('00000000-0000-4000-8000-000000002009', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001009', 'customer', '00000000-0000-4000-8000-000000000102', '00000000-0000-4000-8000-000000001004', 'Synthetic seed')
ON CONFLICT (id) DO NOTHING;

-- Synthetic coach assignment: Customer A1 previously had Coach A2 (history), now active with Coach A1
-- Customer A2 is intentionally UNASSIGNED (to prove Coach A1 cannot browse unassigned customers)
INSERT INTO public.coach_customer_assignments (
  id, organization_id, branch_id, coach_id, customer_id,
  is_active, assigned_by, assigned_at, unassigned_at, unassigned_by, reason
)
VALUES
  (
    '00000000-0000-4000-8000-000000003001',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001006',
    '00000000-0000-4000-8000-000000001007',
    false,
    '00000000-0000-4000-8000-000000001003',
    now() - interval '30 days',
    now() - interval '5 days',
    '00000000-0000-4000-8000-000000001003',
    'Initial onboarding assignment (reassigned)'
  ),
  (
    '00000000-0000-4000-8000-000000003002',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001005',
    '00000000-0000-4000-8000-000000001007',
    true,
    '00000000-0000-4000-8000-000000001003',
    now() - interval '5 days',
    NULL,
    NULL,
    'Reassigned to Coach A1'
  )
ON CONFLICT (id) DO NOTHING;

-- Synthetic pending invitations
INSERT INTO public.user_invitations (id, organization_id, branch_id, email, full_name, intended_role, invited_by)
VALUES
  (
    '00000000-0000-4000-8000-000000004001',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    'pending.a@parivartan.test',
    'Pending Member A',
    'customer',
    '00000000-0000-4000-8000-000000001003'
  ),
  (
    '00000000-0000-4000-8000-000000004002',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000102',
    'pending.b@parivartan.test',
    'Pending Member B',
    'customer',
    '00000000-0000-4000-8000-000000001004'
  )
ON CONFLICT (id) DO NOTHING;

-- Synthetic audit logs covering every category & branch scope
INSERT INTO public.audit_logs (id, organization_id, branch_id, actor_id, actor_role, log_category, action, entity_type)
VALUES
  ('00000000-0000-4000-8000-000000005001', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000001003', 'branch_admin', 'operational', 'coach.reassign', 'coach_customer_assignments'),
  ('00000000-0000-4000-8000-000000005002', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000001003', 'branch_admin', 'auth', 'auth.login_failed', 'auth'),
  ('00000000-0000-4000-8000-000000005003', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000001001', 'org_owner', 'operational', 'owner.branch_note', 'branches'),
  ('00000000-0000-4000-8000-000000005004', '00000000-0000-4000-8000-000000000001', NULL, '00000000-0000-4000-8000-000000001001', 'org_owner', 'ownership', 'org.security_policy_update', 'organizations'),
  ('00000000-0000-4000-8000-000000005005', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', NULL, NULL, 'security', 'security.rls_anomaly', 'system'),
  ('00000000-0000-4000-8000-000000005006', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000102', '00000000-0000-4000-8000-000000001004', 'branch_admin', 'operational', 'coach.assign', 'coach_customer_assignments'),
  ('00000000-0000-4000-8000-000000005007', '00000000-0000-4000-8000-000000000001', NULL, NULL, NULL, 'system', 'system.maintenance', 'system')
ON CONFLICT (id) DO NOTHING;

-- =============================================================================
-- M2 Synthetic Tax Settings, Plans & Membership Fixtures (ZERO real data)
-- =============================================================================

-- Default tax settings: GST disabled, rate 0 (NEVER hardcode a GST rate)
INSERT INTO public.organization_tax_settings (organization_id, gst_enabled, gst_rate_bps)
VALUES ('00000000-0000-4000-8000-000000000001', false, 0)
ON CONFLICT (organization_id) DO NOTHING;

-- Org-wide & Branch-specific INR membership plans
INSERT INTO public.membership_plans (
  id, organization_id, branch_id, code, name, duration_days, price_minor, currency, tier_rank, is_online_purchasable, created_by
)
VALUES
  (
    '00000000-0000-4000-8000-000000006001',
    '00000000-0000-4000-8000-000000000001',
    NULL,
    'ORG-BASIC-30',
    'Basic Monthly (Org)',
    30,
    199900,
    'INR',
    1,
    true,
    '00000000-0000-4000-8000-000000001001'
  ),
  (
    '00000000-0000-4000-8000-000000006002',
    '00000000-0000-4000-8000-000000000001',
    NULL,
    'ORG-PRO-30',
    'Pro Monthly (Org)',
    30,
    399900,
    'INR',
    2,
    true,
    '00000000-0000-4000-8000-000000001001'
  ),
  (
    '00000000-0000-4000-8000-000000006003',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    'BRA-SPECIAL-30',
    'Branch A Starter',
    30,
    149900,
    'INR',
    1,
    true,
    '00000000-0000-4000-8000-000000001003'
  )
ON CONFLICT (id) DO NOTHING;

-- Synthetic active membership for Customer A1 (Branch A) & Customer B1 (Branch B)
INSERT INTO public.memberships (
  id, organization_id, branch_id, customer_id, plan_id,
  plan_name_snapshot, price_minor_snapshot, duration_days_snapshot, currency_snapshot,
  source, status, starts_at, ends_at, created_by
)
VALUES
  (
    '00000000-0000-4000-8000-000000007001',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001007',
    '00000000-0000-4000-8000-000000006001',
    'Basic Monthly (Org)',
    199900,
    30,
    'INR',
    'manual_admin',
    'active',
    now() - interval '5 days',
    now() + interval '25 days',
    '00000000-0000-4000-8000-000000001003'
  ),
  (
    '00000000-0000-4000-8000-000000007002',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000102',
    '00000000-0000-4000-8000-000000001009',
    '00000000-0000-4000-8000-000000006001',
    'Basic Monthly (Org)',
    199900,
    30,
    'INR',
    'manual_admin',
    'active',
    now() - interval '2 days',
    now() + interval '28 days',
    '00000000-0000-4000-8000-000000001004'
  )
ON CONFLICT (id) DO NOTHING;

-- =============================================================================
-- M3 Synthetic Wellness Tracker, Food Gallery & Coach Feedback (ZERO real PII)
-- =============================================================================

-- Synthetic wellness log for Customer A1 (Branch A, assigned to Coach A1)
INSERT INTO public.daily_wellness_logs (
  id, organization_id, branch_id, customer_id, log_date,
  sleep_minutes, checkin_status, personal_reflection
)
VALUES (
  '00000000-0000-4000-8000-000000008001',
  '00000000-0000-4000-8000-000000000001',
  '00000000-0000-4000-8000-000000000101',
  '00000000-0000-4000-8000-000000001007',
  (now() AT TIME ZONE 'Asia/Kolkata')::date,
  450,
  'steady',
  'Synthetic wellness note: felt rested after morning walk.'
)
ON CONFLICT (id) DO NOTHING;

-- Synthetic hydration entries (multi-entry: 500 + 750 = 1250 ml active; 300 ml soft-deleted)
INSERT INTO public.wellness_hydration_entries (
  id, organization_id, branch_id, customer_id, log_date, amount_ml, deleted_at
)
VALUES
  (
    '00000000-0000-4000-8000-000000008101',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001007',
    (now() AT TIME ZONE 'Asia/Kolkata')::date,
    500,
    NULL
  ),
  (
    '00000000-0000-4000-8000-000000008102',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001007',
    (now() AT TIME ZONE 'Asia/Kolkata')::date,
    750,
    NULL
  ),
  (
    '00000000-0000-4000-8000-000000008103',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001007',
    (now() AT TIME ZONE 'Asia/Kolkata')::date,
    300,
    now() - interval '10 minutes'
  )
ON CONFLICT (id) DO NOTHING;

-- Synthetic activity entries (30 + 20 = 50 mins, 4500 steps)
INSERT INTO public.wellness_activity_entries (
  id, organization_id, branch_id, customer_id, log_date,
  activity_type, duration_minutes, step_count
)
VALUES
  (
    '00000000-0000-4000-8000-000000008201',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001007',
    (now() AT TIME ZONE 'Asia/Kolkata')::date,
    'Walking',
    30,
    4500
  ),
  (
    '00000000-0000-4000-8000-000000008202',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001007',
    (now() AT TIME ZONE 'Asia/Kolkata')::date,
    'Yoga',
    20,
    NULL
  )
ON CONFLICT (id) DO NOTHING;

-- Synthetic custom habits & completion for Customer A1
INSERT INTO public.wellness_habits (
  id, organization_id, branch_id, customer_id, title, sort_order
)
VALUES
  (
    '00000000-0000-4000-8000-000000008301',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001007',
    'Morning sunlight',
    1
  ),
  (
    '00000000-0000-4000-8000-000000008302',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001007',
    'Evening stretching',
    2
  )
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.wellness_habit_completions (
  id, organization_id, branch_id, customer_id, habit_id, log_date, is_completed
)
VALUES
  (
    '00000000-0000-4000-8000-000000008401',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001007',
    '00000000-0000-4000-8000-000000008301',
    (now() AT TIME ZONE 'Asia/Kolkata')::date,
    true
  ),
  (
    '00000000-0000-4000-8000-000000008402',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001007',
    '00000000-0000-4000-8000-000000008302',
    (now() AT TIME ZONE 'Asia/Kolkata')::date,
    false
  )
ON CONFLICT (id) DO NOTHING;

-- Synthetic validated food gallery metadata (no actual customer photo)
INSERT INTO public.food_gallery_entries (
  id, organization_id, branch_id, customer_id, meal_type, photo_date,
  caption, storage_bucket, storage_path,
  declared_mime_type, verified_mime_type, file_size_bytes, sha256_checksum,
  upload_status, expires_at
)
VALUES (
  '00000000-0000-4000-8000-000000009001',
  '00000000-0000-4000-8000-000000000001',
  '00000000-0000-4000-8000-000000000101',
  '00000000-0000-4000-8000-000000001007',
  'lunch',
  (now() AT TIME ZONE 'Asia/Kolkata')::date,
  'Synthetic meal placeholder (dal & veggies)',
  'food-gallery-private',
  '00000000-0000-4000-8000-000000000001/00000000-0000-4000-8000-000000000101/00000000-0000-4000-8000-000000001007/00000000-0000-4000-8000-000000009001/synthetic.jpg',
  'image/jpeg',
  'image/jpeg',
  245760,
  '0000000000000000000000000000000000000000000000000000000000000000',
  'validated',
  now() + interval '90 days'
)
ON CONFLICT (id) DO NOTHING;

-- Synthetic educational, supportive coach feedback from Coach A1 to Customer A1
INSERT INTO public.coach_feedback (
  id, organization_id, branch_id, customer_id, coach_id,
  feedback_type, food_entry_id, message
)
VALUES (
  '00000000-0000-4000-8000-000000009101',
  '00000000-0000-4000-8000-000000000001',
  '00000000-0000-4000-8000-000000000101',
  '00000000-0000-4000-8000-000000001007',
  '00000000-0000-4000-8000-000000001005',
  'food_entry',
  '00000000-0000-4000-8000-000000009001',
  'Nice balanced plate! Pairing dal with seasonal vegetables supports steady energy through the afternoon.'
)
ON CONFLICT (id) DO NOTHING;

-- =============================================================================
-- M4 Synthetic Club Sessions, Events, Categories & Content Libraries
-- =============================================================================

-- Active membership for Customer A2 (for waitlist testing alongside A1)
INSERT INTO public.memberships (
  id, organization_id, branch_id, customer_id, plan_id,
  plan_name_snapshot, price_minor_snapshot, duration_days_snapshot, currency_snapshot,
  source, status, starts_at, ends_at, created_by
)
VALUES (
  '00000000-0000-4000-8000-000000007003',
  '00000000-0000-4000-8000-000000000001',
  '00000000-0000-4000-8000-000000000101',
  '00000000-0000-4000-8000-000000001008',
  '00000000-0000-4000-8000-000000006001',
  'Basic Monthly (Org)',
  199900,
  30,
  'INR',
  'manual_admin',
  'active',
  now() - interval '3 days',
  now() + interval '27 days',
  '00000000-0000-4000-8000-000000001003'
)
ON CONFLICT (id) DO NOTHING;

-- Branch A published sessions (4 upcoming sessions to test 3-booking cap + cap=1 waitlist)
INSERT INTO public.club_sessions (
  id, organization_id, branch_id, coach_id, title, starts_at, ends_at, capacity,
  cancellation_cutoff_hours, status, created_by
)
VALUES
  (
    '00000000-0000-4000-8000-00000000a001',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001005',
    'Morning Yoga Flow (Cap 1)',
    now() + interval '2 days',
    now() + interval '2 days 1 hour',
    1,
    6,
    'published',
    '00000000-0000-4000-8000-000000001003'
  ),
  (
    '00000000-0000-4000-8000-00000000a002',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001005',
    'Mobility Reset',
    now() + interval '3 days',
    now() + interval '3 days 1 hour',
    10,
    6,
    'published',
    '00000000-0000-4000-8000-000000001003'
  ),
  (
    '00000000-0000-4000-8000-00000000a003',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001005',
    'Breathing & Recovery',
    now() + interval '4 days',
    now() + interval '4 days 1 hour',
    10,
    6,
    'published',
    '00000000-0000-4000-8000-000000001003'
  ),
  (
    '00000000-0000-4000-8000-00000000a004',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001005',
    'Evening Walk Club',
    now() + interval '5 days',
    now() + interval '5 days 1 hour',
    10,
    6,
    'published',
    '00000000-0000-4000-8000-000000001003'
  ),
  (
    '00000000-0000-4000-8000-00000000a005',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    '00000000-0000-4000-8000-000000001005',
    'Soon Session (Within 6h Cutoff)',
    now() + interval '2 hours',
    now() + interval '3 hours',
    5,
    6,
    'published',
    '00000000-0000-4000-8000-000000001003'
  )
ON CONFLICT (id) DO NOTHING;

-- Events: Free org-wide marathon (with bibs) + Paid Branch A event (Razorpay INR)
INSERT INTO public.events (
  id, organization_id, branch_id, event_type, title, starts_at, ends_at,
  cancellation_cutoff_hours, capacity, is_paid, currency,
  bib_numbers_enabled, bib_prefix, status, created_by
)
VALUES
  (
    '00000000-0000-4000-8000-00000000a101',
    '00000000-0000-4000-8000-000000000001',
    NULL,
    'marathon',
    'Parivartan Community 5K Walk (Free)',
    now() + interval '10 days',
    now() + interval '10 days 3 hours',
    48,
    50,
    false,
    'INR',
    true,
    '5K-',
    'published',
    '00000000-0000-4000-8000-000000001001'
  ),
  (
    '00000000-0000-4000-8000-00000000a102',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000101',
    'marathon',
    'Branch A Timed 10K Run (Paid)',
    now() + interval '14 days',
    now() + interval '14 days 4 hours',
    48,
    100,
    true,
    'INR',
    true,
    '10K-',
    'published',
    '00000000-0000-4000-8000-000000001003'
  )
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.event_categories (
  id, organization_id, event_id, name, fee_minor, capacity, bib_prefix, sort_order
)
VALUES
  (
    '00000000-0000-4000-8000-00000000a201',
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-00000000a102',
    '10K Timed',
    49900,
    100,
    'T10-',
    1
  )
ON CONFLICT (id) DO NOTHING;

-- Curated Exercise & Yoga Library + Healthy Recipes (1 published, 1 draft)
INSERT INTO public.exercise_library_items (
  id, organization_id, branch_id, category, title, slug, instructions,
  difficulty, duration_seconds, status, created_by, published_at
)
VALUES
  (
    '00000000-0000-4000-8000-00000000a301',
    '00000000-0000-4000-8000-000000000001',
    NULL,
    'yoga',
    'Surya Namaskar (Gentle Flow)',
    'surya-namaskar-gentle',
    'Move slowly through 12 breath-linked postures.',
    'beginner',
    600,
    'published',
    '00000000-0000-4000-8000-000000001001',
    now()
  ),
  (
    '00000000-0000-4000-8000-00000000a302',
    '00000000-0000-4000-8000-000000000001',
    NULL,
    'mobility',
    'Draft Shoulder Opener',
    'draft-shoulder-opener',
    'Draft instructions not yet published.',
    'beginner',
    300,
    'draft',
    '00000000-0000-4000-8000-000000001001',
    NULL
  )
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.healthy_recipes (
  id, organization_id, branch_id, title, slug, summary,
  ingredients_jsonb, instructions_jsonb, prep_time_minutes, cook_time_minutes,
  servings, dietary_tags, status, created_by, published_at
)
VALUES (
  '00000000-0000-4000-8000-00000000a401',
  '00000000-0000-4000-8000-000000000001',
  NULL,
  'Warm Moong Dal Khichdi',
  'warm-moong-dal-khichdi',
  'Comforting balanced one-pot meal with seasonal vegetables.',
  '["1/2 cup yellow moong dal", "1/2 cup rice", "Seasonal veggies", "Turmeric & cumin"]'::jsonb,
  '["Rinse dal and rice.", "Temper cumin gently.", "Simmer until soft and serve warm."]'::jsonb,
  10,
  20,
  2,
  ARRAY['vegetarian', 'balanced', 'gluten-free'],
  'published',
  '00000000-0000-4000-8000-000000001001',
  now()
)
ON CONFLICT (id) DO NOTHING;

-- =============================================================================
-- M5 Synthetic Rewards Rules, Catalog & Branch B Session (ZERO real PII)
-- =============================================================================

INSERT INTO public.organization_reward_settings (
  organization_id, routine_daily_point_cap, org_admin_max_adjustment, default_expiry_months
)
VALUES ('00000000-0000-4000-8000-000000000001', 30, 500, 12)
ON CONFLICT (organization_id) DO NOTHING;

INSERT INTO public.reward_rules (
  id, organization_id, branch_id, action_code, title, points_delta,
  counts_toward_daily_cap, expiry_months, is_active, created_by
)
VALUES
  ('00000000-0000-4000-8000-00000000b101', '00000000-0000-4000-8000-000000000001', NULL, 'wellness_checkin', 'Daily wellness check-in', 5, true, 12, true, '00000000-0000-4000-8000-000000001001'),
  ('00000000-0000-4000-8000-00000000b102', '00000000-0000-4000-8000-000000000001', NULL, 'daily_habits_completed', 'Complete daily habit tracking', 5, true, 12, true, '00000000-0000-4000-8000-000000001001'),
  ('00000000-0000-4000-8000-00000000b103', '00000000-0000-4000-8000-000000000001', NULL, 'session_attended', 'Verified club session attendance', 15, true, 12, true, '00000000-0000-4000-8000-000000001001'),
  ('00000000-0000-4000-8000-00000000b104', '00000000-0000-4000-8000-000000000001', NULL, 'lesson_completed', 'Educational lesson completion', 10, true, 12, true, '00000000-0000-4000-8000-000000001001'),
  ('00000000-0000-4000-8000-00000000b105', '00000000-0000-4000-8000-000000000001', NULL, 'challenge_completed', 'Healthy-lifestyle challenge completion', 25, false, 12, true, '00000000-0000-4000-8000-000000001001'),
  ('00000000-0000-4000-8000-00000000b106', '00000000-0000-4000-8000-000000000001', NULL, 'event_participated', 'Organized event participation', 20, false, 12, true, '00000000-0000-4000-8000-000000001001'),
  ('00000000-0000-4000-8000-00000000b107', '00000000-0000-4000-8000-000000000001', NULL, 'marathon_completed', 'Marathon completion', 50, false, 12, true, '00000000-0000-4000-8000-000000001001')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.rewards_catalog (
  id, organization_id, branch_id, reward_type, title, description,
  points_cost, stock_quantity, is_active, created_by
)
VALUES (
  '00000000-0000-4000-8000-00000000b201',
  '00000000-0000-4000-8000-000000000001',
  NULL,
  'complimentary_session',
  'Complimentary Guest Session Pass',
  'Non-cash, non-transferable single session pass.',
  50,
  5,
  true,
  '00000000-0000-4000-8000-000000001001'
)
ON CONFLICT (id) DO NOTHING;

-- Branch B session (for Option 1 cross-branch booking tests)
INSERT INTO public.club_sessions (
  id, organization_id, branch_id, title, starts_at, ends_at, capacity, status, created_by
)
VALUES (
  '00000000-0000-4000-8000-00000000b301',
  '00000000-0000-4000-8000-000000000001',
  '00000000-0000-4000-8000-000000000102',
  'Branch B Evening Mobility',
  now() + interval '6 days',
  now() + interval '6 days 1 hour',
  10,
  'published',
  '00000000-0000-4000-8000-000000001004'
)
ON CONFLICT (id) DO NOTHING;

-- =============================================================================
-- M6 Synthetic Seed: Privacy notices & category-specific retention defaults
-- (OD-14 proposed — pending counsel/CA review pre-launch)
-- =============================================================================
INSERT INTO public.privacy_notice_versions (
  id, organization_id, notice_code, version_label, language_code,
  title, summary, is_active, created_by
)
VALUES
  (
    '00000000-0000-4000-8000-00000000c101',
    '00000000-0000-4000-8000-000000000001',
    'dpdp_master',
    'v1.0-draft',
    'en',
    'PARIVARTAN Privacy Notice (Draft)',
    'Initial DPDP Act 2023 / Rules 2025 draft privacy notice for 18+ members. Pending counsel review.',
    true,
    '00000000-0000-4000-8000-000000001001'
  ),
  (
    '00000000-0000-4000-8000-00000000c102',
    '00000000-0000-4000-8000-000000000001',
    'dpdp_master',
    'v1.0-draft',
    'hi',
    'परिवर्तन गोपनीयता सूचना (प्रारूप)',
    '18+ सदस्यों के लिए प्रारंभिक DPDP अधिनियम 2023 गोपनीयता सूचना। कानूनी समीक्षा लंबित।',
    true,
    '00000000-0000-4000-8000-000000001001'
  )
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.data_retention_policies (
  organization_id, data_category, retention_days, description, requires_legal_ca_review, updated_by
)
VALUES
  ('00000000-0000-4000-8000-000000000001', 'food_gallery_photos', 90, 'Private Food Gallery images auto-purge after 90 days (OD-09).', false, '00000000-0000-4000-8000-000000001001'),
  ('00000000-0000-4000-8000-000000000001', 'pending_uploads', 1, 'Abandoned pending upload metadata cleaned after 24 hours.', false, '00000000-0000-4000-8000-000000001001'),
  ('00000000-0000-4000-8000-000000000001', 'exports_private_files', 1, 'Generated private exports purged shortly after expiry (15m signed URLs).', false, '00000000-0000-4000-8000-000000001001'),
  ('00000000-0000-4000-8000-000000000001', 'operational_personal_data', NULL, 'Retained until purpose ends or valid deletion request is fulfilled.', true, '00000000-0000-4000-8000-000000001001'),
  ('00000000-0000-4000-8000-000000000001', 'security_access_logs', 365, 'Minimum 1-year retention where required (counsel/CERT-In review).', true, '00000000-0000-4000-8000-000000001001'),
  ('00000000-0000-4000-8000-000000000001', 'gst_accounting_records', 2190, 'Provisional CGST Section 36 statutory window (CA sign-off required).', true, '00000000-0000-4000-8000-000000001001'),
  ('00000000-0000-4000-8000-000000000001', 'backups_post_deletion', 90, 'Maximum 90-day backup expiry post-deletion unless legally held.', true, '00000000-0000-4000-8000-000000001001')
ON CONFLICT (organization_id, data_category) DO NOTHING;
