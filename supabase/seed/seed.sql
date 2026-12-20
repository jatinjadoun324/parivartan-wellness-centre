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
