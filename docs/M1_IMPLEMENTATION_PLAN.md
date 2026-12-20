# Milestone M1 — Finalized Architecture, RBAC & Migration Plan

> **Status:** Finalized for Implementation Approval — **NO M1 code, migrations, or `supabase/config.toml` edits have been made yet.**  
> **Target Branch (once approved):** `feature/m1-auth-rbac` (branched from `development`)  
> **All M1 Decisions Resolved:**
> - `OD-04`: Assigned customers only; **one active coach per customer** (DB-enforced), full reassignment history preserved.
> - `OD-06`: Branch Admin operational authority restricted to assigned branch; **audit logs restricted to own-branch `operational` events only** (no `org_owner`, global `security`, `auth`, `ownership`, `system`, or other-branch logs).
> - `OD-07`: **Invite-only email/password authentication** (`enable_signup = false`); Google, Apple, and phone OTP deferred.
> - **Testing:** Local Docker Desktop (`supabase start`, `supabase db reset`, `supabase test db`) + automated GitHub Actions CI on PRs/pushes to `main` and `development`.

---

## 1. M1 Scope

### Included
1. Disable public self-registration in `supabase/config.toml` (`enable_signup = false`) and hosted Supabase Auth settings checklist.
2. Five versioned SQL migrations (`20261220000300`–`20261220000700`) covering tenancy, identity, RBAC, invitations, 1:1 active coach assignments with history, typed append-only audit logs, non-recursive `app_private` RLS helpers, strict RLS policies, and column-level grants.
3. Synthetic local seed (`supabase/seed/seed.sql`) with 1 org, **2 branches** (`branch-a`, `branch-b`), and synthetic users covering all 5 roles (zero real PII).
4. Edge Functions (`supabase/functions/`):
   - `_shared/auth.ts` (real JWT verification + `aal2` MFA + active profile/role lookup)
   - `admin-invite-user`
   - `admin-revoke-invite`
   - `admin-manage-role`
   - `coach-assignment-manage` (atomic assign/reassign preserving history)
5. Web Admin (`apps/web`):
   - Generated TypeScript DB types (`src/types/database.ts`)
   - Invite-only email/password login, invite-acceptance password setup, password reset
   - Mandatory **TOTP MFA enrollment & challenge (`aal2`)**
   - `requireAdminSession()` connected to real RLS-enforced `user_role_assignments`
   - Branch-scoped pages: Branches, Invitations, Members & Coaches, Coach Assignments, Audit Logs
6. Mobile App (`apps/mobile`):
   - Invite-only email/password login, invite link / password setup, password reset (zero public signup UI/routes)
   - Role-aware GoRouter guards (`customer` vs `coach`, switcher for dual-role users)
   - Safe Profile editor (editable columns only)
   - Coach workspace customer list (strictly backend-filtered assigned customers)
7. Automated test suites: pgTAP (`0003_m1_rbac_isolation.test.sql`), Deno Edge Function tests, Vitest web tests, Flutter unit & widget tests, and GitHub Actions CI.

### Out of Scope (Later Milestones)
- Memberships, plans, payments, refunds (`M2`)
- Daily wellness tracker, private Food Gallery storage pipeline, coach feedback (`M3`)
- Club sessions, events/marathons, exercise library, recipes (`M4`)
- Rewards, FCM notifications, customer branch transfers (`M5`)
- Analytics dashboard, exports, account deletion fulfillment (`M6`)
- Google, Apple, and phone OTP auth (deferred per `OD-07`)

---

## 2. Database Migration Sequence

Continuing from M0 (`20261219000100`, `20261219000200`):

| Order | Migration File | Exact Objects & Key Constraints |
|---|---|---|
| **1** | `20261220000300_m1_enums_and_tenancy.sql` | Enums: `app_role`, `record_status`, `profile_status`, `invitation_status`, `audit_log_category` (`'operational'`, `'security'`, `'auth'`, `'ownership'`, `'system'`). Tables: `organizations`, `branches` (`UNIQUE (organization_id, id)`, `UNIQUE (organization_id, code)`). `updated_at` triggers. `ENABLE ROW LEVEL SECURITY`. |
| **2** | `20261220000400_m1_identity_rbac_and_invites.sql` | Tables: `profiles` (FK → `auth.users(id)`, composite FK → `branches`), `user_role_assignments` (CHECK matching role vs `branch_id` nullability, partial unique active indexes, **last `org_owner` protection trigger**), `user_invitations` (partial unique pending `(organization_id, lower(email))`), `coach_customer_assignments` (**partial UNIQUE `(customer_id) WHERE is_active = true`** enforcing 1 active coach/customer, lifecycle CHECK, history index `(customer_id, assigned_at DESC)`, role/branch validation trigger), `audit_logs` (`log_category NOT NULL`, `prevent_mutation()` trigger). `ENABLE ROW LEVEL SECURITY` on all tables. |
| **3** | `20261220000500_m1_rls_helpers.sql` | Non-recursive `STABLE SECURITY DEFINER` helpers in non-exposed `app_private` (`SET search_path = ''`): `current_org_id()`, `is_active_profile()`, `is_org_owner()`, `is_org_admin()`, `is_branch_admin(uuid)`, `can_access_branch(uuid, uuid)`, `has_active_coach_role(uuid)`, `is_assigned_coach(uuid, uuid)`, `target_is_org_privileged(uuid)`, `shares_coach_branch(uuid)`. Strict `REVOKE`/`GRANT`. Covering indexes for index-only RLS lookups. |
| **4** | `20261220000600_m1_rls_policies.sql` | Explicit default-deny RLS policies for every M1 table (matrix below) + column-level `REVOKE`/`GRANT UPDATE` locking safe self-edit columns on `profiles` and non-status columns on `branches`. |
| **5** | `20261220000700_m1_audit_and_invite_triggers.sql` | `app_private.write_audit_log(...)` (`service_role` only), safe invite-acceptance activation trigger updating `profiles.status = 'active'` & `user_invitations.status = 'accepted'`, and minimal `SECURITY INVOKER` view `v_coach_assigned_customers`. |

---

## 3. Finalized M1 Authorization Matrix (Backend-Enforced via RLS & Edge Functions)

> All privileged web roles (`branch_admin`, `org_admin`, `org_owner`) require **`app_private.is_mfa_verified()` (`aal = 'aal2'`)** on every RLS policy and Edge Function.

| Table / Action | `anon` | `customer` | `coach` | `branch_admin` (`aal2`) | `org_admin` (`aal2`) | `org_owner` (`aal2`) |
|---|---|---|---|---|---|---|
| `organizations` — `SELECT` | — | Own org | Own org | Own org | Own org | Own org |
| `organizations` — `UPDATE` | — | — | — | — | — | Via EF (`ownership` audit) |
| `branches` — `SELECT` | — | Own `home_branch_id` | Own `home_branch_id` | **Own branch only** | All org branches | All org branches |
| `branches` — `INSERT` | — | — | — | — | All org | All org |
| `branches` — `UPDATE` | — | — | — | Own branch (non-status/code fields) | All org | All org |
| `profiles` — `SELECT` | — | Self + assigned active coach | Self + **assigned customers only** | Self + own branch **AND `NOT target_is_org_privileged(id)`** | All org | All org |
| `profiles` — `UPDATE` | — | Self: `full_name`, `phone`, `preferred_language`, `timezone` only | Self: same 4 columns only | Own branch `customer`/`coach` (EF for email/status) | All org except `org_owner` (via EF) | All org (via EF) |
| `user_role_assignments` — `SELECT` | — | Self | Self | Own branch `customer`/`coach` only | All org | All org |
| `user_role_assignments` — Mutate | — | — | — | Own branch `customer`/`coach` via EF | `customer`/`coach`/`branch_admin` via EF | All roles via EF (last-owner guard) |
| `user_invitations` — `SELECT` | — | — | — | Own branch `customer`/`coach` only | All org | All org |
| `user_invitations` — Create/Revoke | — | — | — | Own branch `customer`/`coach` via EF | `customer`/`coach`/`branch_admin` via EF | All roles via EF |
| `coach_customer_assignments` — `SELECT` | — | Self (active coach) | Own active rows only | Own branch (**active + full history**) | All org (**active + history**) | All org (**active + history**) |
| `coach_customer_assignments` — Assign/Reassign | — | — | — | Own branch via EF (1 active coach/customer) | All org via EF | All org via EF |
| `audit_logs` — `SELECT` | — | — | — | **Own branch + `log_category = 'operational'` + non-org-privileged actor only** | All org **except `log_category = 'ownership'`** | **Full org (all categories)** |
| `audit_logs` — `INSERT`/`UPDATE`/`DELETE` | — | — | — | — (`INSERT` via `service_role` only; `UPDATE`/`DELETE` blocked by trigger) | — | — |

### Exact `audit_logs` `SELECT` RLS Logic
- **`org_owner` (`aal2`):** `organization_id = app_private.current_org_id() AND app_private.is_org_owner()`
- **`org_admin` (`aal2`):** `organization_id = app_private.current_org_id() AND app_private.is_org_admin() AND log_category <> 'ownership'`
- **`branch_admin` (`aal2`):**
  ```sql
  organization_id = app_private.current_org_id()
  AND branch_id IS NOT NULL
  AND app_private.is_branch_admin(branch_id)
  AND log_category = 'operational'
  AND (actor_role IS NULL OR actor_role NOT IN ('org_owner', 'org_admin'))
  AND (actor_id IS NULL OR NOT app_private.target_is_org_privileged(actor_id))
  ```

### Atomic Reassignment Behavior (`coach-assignment-manage`)
Inside one PostgreSQL transaction:
1. Validate caller JWT, `aal2`, role, and branch scope.
2. Validate both `coach_id` (active `coach` role in `branch_id`) and `customer_id` (active `customer` role in `branch_id`).
3. If an active assignment already exists for `customer_id`: update that row to `is_active = false, unassigned_at = now(), unassigned_by = caller_id` (**history preserved, never deleted**).
4. Insert new row with `is_active = true, assigned_at = now(), assigned_by = caller_id, reason = p_reason` (DB partial unique index guarantees concurrency safety — zero possibility of two active coaches for one customer!).
5. Write `audit_logs` row with `log_category = 'operational'`, `action = 'coach.assign'` or `'coach.reassign'`, capturing `before_state_jsonb` (previous coach) and `after_state_jsonb` (new coach).

---

## 4. Testing Strategy (Local Docker + GitHub Actions CI)

### 4.1 Local Workflow (Docker Desktop + Supabase CLI)
```bash
# Start Docker Desktop, then from repository root:
supabase start          # Boot local PostgreSQL, Auth, Storage, Studio
supabase db reset       # Apply all migrations (0001..0007) + synthetic seed
supabase test db        # Execute pgTAP migration & RBAC isolation suites
deno check supabase/functions/**/*.ts
deno test --allow-env supabase/functions/
```

### 4.2 GitHub Actions CI (`.github/workflows/ci.yml`)
On every pull request and push to `main` and `development`, CI automatically runs:
1. **Secret Scan** — blocks `.env*` (except `*.example`) and signing/key files.
2. **Supabase Job** — `supabase start` → `supabase db reset` → `supabase test db` (fails if any `public` table lacks RLS or any authorization test fails) → `deno check` across all Edge Functions (+ Deno unit tests once added in M1.2).
3. **Web Job** — `npm install`, `typecheck`, `lint`, `test` (Vitest), `build`.
4. **Mobile Job** — `flutter pub get`, `dart format --set-exit-if-changed`, `flutter analyze --no-fatal-infos`, `flutter test`.

*(Note: in Stage M1.2 we will update `.github/workflows/ci.yml` so `deno check` covers all new M1 Edge Functions and runs `deno test`.)*

### 4.3 pgTAP Test Cases (`supabase/tests/0003_m1_rbac_isolation.test.sql`)
- `0002_authorization_baseline.test.sql` continues verifying **zero** `public` tables lack RLS.
- `anon` denied on all 7 M1 tables.
- `aal1` `org_owner` / `org_admin` / `branch_admin` denied all privileged reads/writes.
- **1-active-coach DB constraint:** Direct second active insert for same `customer_id` fails with unique violation (`23505`); reassigning (`is_active = false` + new active row) succeeds and retains previous coach, timestamps, and actor.
- **Coach isolation (`OD-04`):** Coach A1 reads own profile + Customer A1; receives **0 rows** for unassigned Customer A2, Branch B Customer B1, and other coaches.
- **Branch Admin isolation (`OD-06`):** Branch Admin A reads Branch A, Branch A members/coaches/invites/assignments (active + history); receives **0 rows** for Branch B, `org_owner`, `org_admin`.
- **Audit log isolation:**
  - Branch Admin A sees Branch A `operational` logs (e.g., `coach.assign`).
  - Branch Admin A receives **0 rows** for Branch A `security`, `auth`, `ownership`, `system` logs, any `org_owner`/`org_admin` actor log, and any Branch B log.
  - Org Admin sees org-wide non-`ownership` logs; receives **0 rows** for `ownership` logs.
  - Org Owner sees **all** org audit categories across both branches.
  - `UPDATE`/`DELETE` on `audit_logs` raises exception.
- **Privilege escalation blocks:** Direct client mutations on `user_role_assignments`, `user_invitations`, `coach_customer_assignments`, and forbidden columns on `profiles`/`branches` are rejected; revoking the last active `org_owner` raises exception.

---

## 5. Staged Execution Order (Upon Approval)

1. **M1.1** — `supabase/config.toml` (`enable_signup = false`), migrations `0003`–`0007`, synthetic seed, `0003_m1_rbac_isolation.test.sql`, verify with `supabase start && supabase db reset && supabase test db`.
2. **M1.2** — Shared Edge Function auth/MFA/RBAC guard + `admin-invite-user`, `admin-revoke-invite`, `admin-manage-role`, `coach-assignment-manage` + Deno tests + CI `deno check`/`deno test` update.
3. **M1.3** — `apps/web` generated types, real login/MFA flow, `requireAdminSession()`, Branches/Invites/Members/Coach-Assignments/Audit-Logs UI + Vitest tests.
4. **M1.4** — `apps/mobile` invite-only email/password login, GoRouter role guards, safe Profile screen, Coach assigned-customers screen + Flutter tests.
5. **M1.5** — Full local + CI verification, security checklist review, PR `feature/m1-auth-rbac` → `development`.

> **Ready for your approval to branch `feature/m1-auth-rbac` from `development` and begin Stage M1.1.**
