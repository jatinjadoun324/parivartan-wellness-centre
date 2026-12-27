# PARIVARTAN — Milestone M6 Implementation Plan
## DPDP Compliance, Account Deletion, Configurable Retention, Business Analytics & Exports

> **Status:** Draft v1.1 — **Decisions A1 (`OD-03` NO-Refund) & B1 (Challenges Deferred) Confirmed. Pre-coding review for M6.1 on `feature/m6-dpdp-analytics-exports`.**  
> **Covers:** `OD-14` (Proposed — DPDP Act 2023 / Rules 2025, 18+, Account Deletion, Retention; counsel/CA sign-off required pre-launch), `OD-18` (Resolved — Option A1 / B1), Provisional `OD-16` (Hosting), Provisional `OD-17` (Brand Tokens & English/Hindi i18n).

---

## ✅ Confirmed Pre-Build Decisions (`OD-03` / `OD-18`)

1. **`OD-03` / `OD-18` — Option A1 Confirmed:**
   - Preserve strict global **NO-Refund Policy**. Zero `refunds` table, columns, or workflow.
   - Analytics & exports display **Completed refunds: `₹0.00` (`"N/A — Strict NO-Refund Policy"`)** and calculate **`net_collections = gross_collections`**.
2. **Challenges — Option B1 Confirmed:**
   - Defer challenge CRUD and enrolment functionality. **Zero `challenges` or `challenge_enrolments` tables in M6.1.**
   - Derive **verified challenge completions** strictly from `public.point_ledger` rows joined to `public.reward_rules` where `action_code = 'challenge_completed'` and `entry_type = 'earn'`.
   - Display **challenge enrolments** as **`"N/A — Module Deferred"`** (never inferred from points or rules).
3. **Legal & CA Review Boundary (Non-Blocking for Dev, Mandatory Pre-Production Gate):**
   - Formal written sign-off from **Indian privacy counsel**, **Chartered Accountant (CA)**, and **business owner** remains a mandatory **M7 pre-production launch gate** (not treated as already obtained).
4. **Verified Schema Constraint (`0001`–`0029` Audit):**
   - `public.profiles(id)` references `auth.users(id) ON DELETE RESTRICT`, and `payments`/`memberships`/`session_bookings`/`event_registrations`/`point_ledger` reference `public.profiles(id) ON DELETE RESTRICT`.
   - **Deletion Strategy:** Do **not** alter 20+ existing `ON DELETE RESTRICT` FKs in M6.1. On purge completion (`≤30d`), scrub all `public.profiles` PII (`full_name = 'Deleted Member'`, `email = NULL`, `phone = NULL`, `avatar_storage_path = NULL`, `status = 'deleted'`, `deleted_at = now()`) **and** permanently anonymize/ban/wipe `auth.users` via Admin API (`email = 'deleted+<uuid>@invalid.local'`, randomized password, `ban_duration = '876000h'`, cleared metadata/identities, global sign-out). Record `deletion_tombstone_registry` so restores never resurrect PII. *(Flagged for Indian privacy counsel confirmation.)*
   - Existing Storage buckets: `receipts-private` (`0014`), `food-gallery-private` (`0018`), `content-media-private` (`0022`). Only `exports-private` (`public = false`) is added in M6.1 (`avatars-private` not yet created).

---

## 1. DPDP Data Inventory & Processing-Purpose Matrix

Aligned to **India's Digital Personal Data Protection Act, 2023** & **DPDP Rules, 2025** (purpose limitation, data minimization, storage limitation):

| Data Category | Tables / Storage | Personal Data Elements | Primary Purpose | Lawful Basis (Counsel to confirm) | Default Retention (`OD-14`) | Post-Deletion Treatment |
|---|---|---|---|---|---|---|
| **Identity & Profile** | `auth.users`, `profiles`, `user_role_assignments`, `user_invitations` | Name, email, phone, timezone, preferred language, `home_branch_id`, 18+ attestation | Account auth, RBAC, invite-only onboarding | Consent + Contract | Until purpose ends or deletion request | Scrub PII to tombstone (`Deleted User`), delete `auth.users` identity |
| **Age Eligibility** | `age_eligibility_attestations` *(new M6)* | `is_18_plus_confirmed`, `attested_at`, `notice_version` *(zero govt ID docs)* | Block under-18 onboarding | Legal compliance (DPDP §9) | Same as account lifecycle | Anonymize link on deletion; retain non-PII aggregate proof only if counsel requires |
| **Consents & Notices** | `user_consents` *(new M6)*, `privacy_notice_versions` *(new M6)* | Notice version, purpose code, granted/withdrawn timestamp, `ip_hash` | Demonstrate valid notice & consent / withdrawal | Legal compliance | Active + counsel-confirmed proof window | Retain minimal non-PII consent-event hash if required for statutory defense |
| **Wellness Tracker** | `daily_wellness_logs`, `wellness_hydration_entries`, `wellness_activity_entries`, `wellness_habits`, `wellness_habit_completions` | Hydration, activity, sleep, habits, check-in, personal reflection | Self-tracking & assigned coach guidance | Explicit Consent | Until purpose ends or deletion | **Hard-delete** (never retain in analytics exports) |
| **Private Food Gallery** | `food_gallery_entries`, `food-gallery-private` bucket | Meal photos (≤8 MB, JPEG/PNG/WebP), caption, meal type | Private self-log & assigned coach educational feedback (`OD-09`) | Explicit Consent *(never AI training)* | **90 days max** | **Hard-delete** DB row & Storage object immediately |
| **Coach Feedback** | `coach_feedback`, `coach_customer_assignments` | Supportive guidance notes; coach↔customer assignment history | Coaching relationship & auditability | Consent + Service delivery | Until purpose ends or deletion | Scrub feedback text / hard-delete; keep minimal non-PII coach history ID if needed |
| **Memberships, Payments & GST Invoices** | `memberships`, `membership_status_history`, `membership_freeze_requests`, `payment_orders`, `payments`, `payment_webhook_events`, `organization_tax_settings`, `invoice_sequences`, `receipts-private` | Amounts (INR minor units), GST breakdown, invoice #, Razorpay IDs, timestamps *(no raw PAN/CVV)* | Billing, GST invoicing, audit & dispute defense | Legal obligation (**CGST §36** & accounting laws) | **Statutory period** *(confirm w/ CA — typically 72 months from annual return due date under CGST §36)* | **Retain minimum statutory financial record** decoupled from deleted profile (never keep full profile) |
| **Bookings, Events & Rewards** | `session_bookings`, `event_registrations`, `event_cancellation_requests`, `branch_transfers`, `point_ledger`, `reward_redemptions`, `point_adjustment_requests` | Attendance, bib numbers, transfer reasons, points ledger deltas | Club operations, marathon logistics, loyalty ledger | Contract / Legitimate service use | Operational window / deletion | Anonymize `customer_id` reference where ledger immutability applies; drop free-text reasons |
| **Push & Notifications** | `device_tokens`, `notification_preferences`, `notifications`, `notification_deliveries` | FCM token, preferences, quiet hours, inbox messages | Service & opt-in alerts (`OD-13`) | Consent / Service delivery | Device token deleted on logout/invalid; inbox per retention | **Hard-delete** tokens, preferences & inbox rows |
| **Security & Audit Logs** | `audit_logs`, `data_export_jobs` *(new M6)* | Actor UUID/role, action, `log_category`, `ip_hash`, entity refs *(no erased PII)* | Security monitoring, forensics, accountability | Legal obligation / cybersecurity | **≥ 1 year** where required *(confirm CERT-In / IT Rules applicability)* | Keep append-only record with zero erased personal identifiers |
| **Encrypted Backups** | Supabase Cloud PITR & daily backups | Point-in-time DB snapshots | Disaster recovery | Security & availability | **Max 90 days** post-deletion unless legally held | Natural expiry ≤90d; re-apply deletion tombstones after any restore |

---

## 2. Consent & 18+ Age-Verification Workflow

1. **Invite-Only Onboarding (`OD-07` + `OD-14`):**
   - Invited user opens `/set-password` (Web) or Mobile first-login onboarding screen.
   - **Step 1 — Explicit 18+ Eligibility Check (zero ID upload):** User affirms *"I confirm that I am 18 years of age or older"*. Declining blocks account activation cleanly without storing unnecessary personal details. No Aadhaar, PAN, passport, or DOB photograph is collected.
   - **Step 2 — Unbundled Notice & Consent Capture:** Present clear plain-language privacy notice (`English` / `Hindi` target per `OD-17`) with separate checkboxes for:
     - Terms of Service & Privacy Notice *(required for account)*
     - Daily Wellness Tracking *(optional; revocable)*
     - Private Food Gallery & Assigned Coach Viewing *(optional; explicitly discloses 90-day retention & no AI training)*
     - Promotional Notifications *(optional; default `false`)*
   - Recorded server-side in `user_consents` (version, purpose, granted/withdrawn timestamp, `ip_hash`).
2. **Consent Withdrawal:** Customers can withdraw optional consents anytime in-app; withdrawal halts future processing for that purpose (e.g., pausing Food Gallery uploads) without blocking account access.
3. **Under-18 Requests:** Out of scope for initial release. Any future minor access requires a separately reviewed verifiable parental consent and child-safety architecture (DPDP §9).

---

## 3. Account Deletion & Legal-Hold State Diagram

```mermaid
stateDiagram-v2
    [*] --> Active
    Active --> PendingDeletion: Customer submits deletion request\n(immediate deactivate, revoke sessions,\nblock bookings/uploads/activity)
    PendingDeletion --> InReview: Privacy Ops starts review\n(<= 7 calendar days SLA)
    InReview --> LegalHold: Statutory/dispute hold identified\n(reason + counsel reference logged)
    InReview --> VerifiedPendingPurge: No blocking hold for non-statutory PII\n(or partial hold flagged for finance only)
    LegalHold --> VerifiedPendingPurge: Hold lifted by org_owner + counsel
    VerifiedPendingPurge --> Purging: Automated job / account-deletion-execute
    Purging --> Completed: PII scrubbed/deleted, storage/caches cleared,\nauth.users removed, tombstone retained (<= 30 days SLA)
    PendingDeletion --> Active: Cancelled by customer BEFORE review purge\n(only if verified by privacy ops; optional)
```

**Mandatory invariants:**
- **Immediate (T+0):** `profiles.status = 'pending_deletion'`, `supabase.auth.admin.signOut(uid, 'global')`, revoke active sessions & refresh tokens, deactivate `device_tokens`, reject all new bookings/uploads/payments/writes via RLS & RPCs.
- **≤ 7 days:** Verify legitimacy of request & document any statutory legal hold (e.g., open payment dispute, GST inquiry, security investigation).
- **≤ 30 days:** Complete erasure/anonymization of all non-retained personal data across DB tables, private Storage (`food-gallery-private`, `avatars-private`, user `exports-private`), caches, search indexes (if added), and downstream processors (FCM).
- **Minimum statutory retention only:** Financial/tax/invoice rows stay linked to a **tombstone ID** — **never** retain full `profiles` PII just because an invoice exists.
- **Non-PII completion record:** `account_deletion_requests` and `audit_logs` log completion timestamp, SLA compliance, and retained category codes **with zero erased name/email/phone**.

---

## 4. Data Retention & Automated Deletion Architecture

- **`public.data_retention_policies` table** (configurable per `(organization_id, data_category)` — writable only by `org_owner` `aal2`, audited in `ownership` category):
  - `food_gallery_photos`: **90 days** *(active in M3 via `food-gallery-retention-job`)*
  - `pending_uploads`: **24 hours**
  - `exports_private_files`: **1 hour** (signed download TTL: **15 minutes**)
  - `operational_personal_data`: `null` *(purpose-bound / deleted on fulfillment)*
  - `security_access_logs`: **365 days minimum** *(adjustable upward per counsel)*
  - `gst_accounting_records`: **statutory window** *(default placeholder `2190` days / 6 yrs or `2920` days / 8 yrs — **CA MUST confirm exact CGST §36 trigger & duration**)*
  - `backups_post_deletion`: **90 days maximum** *(documented infra lifecycle)*
- **`public.legal_holds` table:** Tracks active holds scoped by `customer_id` or `record_scope` (`financial`, `security`, `dispute`) with `hold_reason`, `placed_by`, `expires_at`, `lifted_at`.
- **`POST /retention-purge-job` (Cron-only):** Iterates enabled categories, skips anything covered by an active `legal_hold`, purges expired objects from Storage **before** dropping DB metadata, records counts only (zero PII) in `audit_logs`.

---

## 5. Backup Deletion & Restoration Implications

- **Lifecycle:** Production PostgreSQL daily backups + PITR must be configured with a maximum **90-day retention ceiling** (confirm exact Supabase Cloud plan limits before `OD-16` sign-off; if PITR window is shorter, e.g., 7–30 days, that naturally satisfies ≤90 days).
- **Legal holds on backups:** If litigation/regulatory hold applies, export a targeted immutable snapshot into restricted legal-hold storage rather than extending global backup retention for all deleted customers.
- **Post-restore tombstone replay (CRITICAL):** Maintain an isolated, non-PII `deletion_tombstone_registry` (`deleted_user_uuid`, `completed_at`). **Every disaster-recovery restore runbook** must replay completed tombstones (`account-deletion-execute` re-run) **before** reopening app traffic so previously deleted users are **never resurrected** from backup snapshots.
- **Storage backups:** Note whether Supabase Storage objects are snapshotted separately from Postgres; ensure backup/CDN caches expire within ≤90 days.

---

## 6. Data Export & Deletion Authorization Matrix

| Action / Resource | `customer` | `coach` | `branch_admin` (`aal2`) | `org_admin` (`aal2`) | `org_owner` (`aal2`) |
|---|---|---|---|---|---|
| Submit self account deletion | ✅ Own | ✅ Own *(reassign active customers first)* | ⚠️ Org approval required | ⚠️ Org approval required | ⚠️ Last-owner blocked |
| Review deletion / place legal hold | — | — | — | ✅ Verify & flag hold | ✅ Full override |
| Execute deletion purge | — | — | — | Trigger verified (no hold) | Trigger / lift hold |
| Configure retention policies | — | — | — | Read only | ✅ Write (audited) |
| View retention / export audit | — | — | Own branch operational only | Org-wide | Org-wide + ownership |
| **Personal history export** | ✅ Self JSON/CSV | Self only | Self only | Self only | Self only |
| **Bulk / analytics CSV export** | — | **— (Denied)** | ✅ Own branch only | ✅ Org-wide | ✅ Org-wide |
| **Bulk / analytics PDF export** | — | **— (Denied)** | **— (Denied per `OD-18`)** | ✅ Org-wide | ✅ Org-wide |
| Raw Food Gallery / private wellness notes in analytics export | **Excluded** | **Excluded** | **Excluded** | **Excluded** | **Excluded** |

---

## 7. Membership, Financial & Engagement KPI Formula Catalogue (`OD-18`)

> **Important Disclosure:** All financial KPIs are **management cash-collection metrics**, **NOT** statutory accrual accounting revenue. GST/tax amounts are always reported separately. Pending transactions are **never** counted as collections.

### 7.1 Membership KPIs *(verified against `0010_m2_plans_and_memberships.sql`)*
| KPI | Exact SQL Formula | Source Table(s) | Notes |
|---|---|---|---|
| **Active memberships** | `COUNT(*) WHERE status = 'active' AND now() >= starts_at AND now() < ends_at` | `memberships` | **Frozen excluded** |
| **Grace memberships** | `COUNT(*) WHERE status = 'grace' AND now() < grace_ends_at` | `memberships` | Bookings blocked (`OD-02`) |
| **Frozen memberships** | `COUNT(*) WHERE status = 'frozen'` | `memberships` | Reported **separately** from active |
| **Expired memberships** | `COUNT(*) WHERE status = 'expired' OR (status = 'grace' AND now() >= grace_ends_at)` | `memberships` | Validity + grace ended |
| **New memberships** | `COUNT(*) WHERE source IN ('manual_admin','online_purchase') AND status <> 'pending_payment' AND starts_at BETWEEN :start AND :end` | `memberships` | No `activated_at` column exists; uses `starts_at` |
| **Renewals** | `COUNT(*) WHERE source = 'renewal' AND status IN ('active','grace','frozen','expired') AND starts_at BETWEEN :start AND :end` | `memberships` | Successful renewals only |
| **Renewal rate (%)** | `(COUNT(*) FILTER (WHERE renewed_from_membership_id IS NOT NULL) / NULLIF(COUNT(*) WHERE ends_at BETWEEN :start AND :end AND status IN ('active','grace','frozen','expired'), 0)) * 100` | `memberships`, `membership_status_history` | Returns `null` if denominator is `0` |

### 7.2 Cash-Collection (Management Revenue) KPIs *(verified against `0011` + `0021`)*
| KPI | Exact SQL Formula | Source Table(s) | Notes |
|---|---|---|---|
| **Gross collections (INR minor)** | `COALESCE(SUM(amount_minor), 0) WHERE status = 'captured' AND verified_at BETWEEN :start AND :end` | `payments` | Uses `amount_minor` & `verified_at`; excludes `failed` & pending `payment_orders` |
| **Base subtotal (ex-GST)** | `COALESCE(SUM(subtotal_minor), 0) WHERE status = 'captured' AND verified_at BETWEEN :start AND :end` | `payments` | Separated from GST |
| **Tax / GST component** | `COALESCE(SUM(tax_minor), 0) WHERE status = 'captured' AND verified_at BETWEEN :start AND :end` | `payments` | Always displayed separately |
| **Completed refunds (Option A1)** | `0::BIGINT` — display **`₹0.00 (N/A — Strict NO-Refund Policy)`** | *Policy-defined constant* | Zero `refunds` table (`OD-03` Option A) |
| **Net collections (Option A1)** | `gross_collections_minor` (`= gross - 0`) | `payments` | Management cash metric, NOT statutory revenue |
| **Membership collections** | `COALESCE(SUM(amount_minor), 0) WHERE status = 'captured' AND membership_id IS NOT NULL` | `payments` | Base + `tax_minor` split shown |
| **Event collections** | `COALESCE(SUM(amount_minor), 0) WHERE status = 'captured' AND event_registration_id IS NOT NULL` | `payments` | Base + `tax_minor` split shown |
| **Manual / offline collections** | `COALESCE(SUM(amount_minor), 0) WHERE status = 'captured' AND method IN ('cash','bank_transfer','upi_manual','card_pos','other_manual')` | `payments` | Uses `method` column |
| **Online collections** | `COALESCE(SUM(amount_minor), 0) WHERE status = 'captured' AND method = 'online_gateway'` | `payments` | Razorpay server-verified only |
| **Pending payments (separate)** | `COALESCE(SUM(amount_minor), 0) FROM payment_orders WHERE status IN ('created','pending')` | `payment_orders` | **Never** included in collections |
| **Failed payments (separate)** | `COUNT(*), COALESCE(SUM(amount_minor), 0) FROM payments WHERE status = 'failed'` | `payments` | Reported separately |

### 7.3 Engagement KPIs *(verified against `0020`, `0021`, `0026`, `seed.sql`)*
| KPI | Exact SQL Formula | Source Table(s) | Notes |
|---|---|---|---|
| **Confirmed session bookings** | `COUNT(*) WHERE status IN ('booked','attended','no_show')` | `session_bookings` | Excludes `cancelled`, `waitlisted`, `offer_expired` |
| **Verified session attendance** | `COUNT(*) WHERE status = 'attended'` | `session_bookings` | Staff/coach-verified |
| **Attendance rate (%)** | `(attended / NULLIF(eligible confirmed bookings for completed sessions, 0)) * 100` | `session_bookings`, `club_sessions` | `null` if denominator `0` |
| **Confirmed event registrations** | `COUNT(*) WHERE status IN ('registered','checked_in','completed')` | `event_registrations` | Excludes `pending_payment`, `cancelled`, `waitlisted` |
| **Verified event participation** | `COUNT(*) WHERE status IN ('checked_in','completed')` | `event_registrations` | Marathon/event verified |
| **Verified challenge completions (Option B1)** | `COUNT(*) FROM point_ledger pl JOIN reward_rules rr ON rr.id = pl.rule_id WHERE pl.entry_type = 'earn' AND rr.action_code = 'challenge_completed'` | `point_ledger`, `reward_rules` | Verified ledger txns only |
| **Challenge enrolments (Option B1)** | **`"N/A — Module Deferred"`** | *Deferred* | Never inferred from points or rules |
| **Successful reward redemptions** | `COUNT(*) WHERE status IN ('approved','fulfilled')` | `reward_redemptions` | Excludes `cancelled_reversed` |
| **Points issued** | `COALESCE(SUM(points_delta), 0) WHERE entry_type = 'earn'` | `point_ledger` | Filtered by `created_at` |
| **Points redeemed** | `COALESCE(ABS(SUM(points_delta)), 0) WHERE entry_type = 'redeem'` | `point_ledger` | Reversals shown separately |

---

## 8. Branch-Level vs Organization-Level Analytics Authorization Matrix

- **PostgreSQL `SECURITY INVOKER` views + explicit branch filter RPCs:**
  - `branch_admin` (`aal2`): forced `branch_id IN (assigned_branch_ids)` — cannot pass another branch ID or query org-wide rollups.
  - `org_admin` / `org_owner` (`aal2`): organization-wide + filterable by any branch, date range, membership plan, and payment status.
  - `coach`: zero access to analytics views or export endpoints; sees assigned-customer operational views only (`OD-04`).
  - `customer`: zero access to business analytics; own personal activity/history export only.
- **Privacy suppression:** Zero Food Gallery photos, captions, personal reflections, or private wellness logs ever enter analytics views or admin exports.

---

## 9. CSV / PDF Export Architecture & Audit Workflow

1. **Request (`POST /data-export-create`):**
   - Validates caller JWT, `aal2` (for admins), role-based format rule (`branch_admin` CSV only; `org_admin`/`org_owner` CSV & PDF; `coach` 403; `customer` self-only), and server-overrides `branch_id` scope so a `branch_admin` cannot spoof another branch.
   - Supported filters: `date_from`, `date_to`, `branch_id`, `plan_id`, `payment_status`, `report_type`.
2. **Server-Side Generation:**
   - Queries scoped views/tables via caller-respecting filters; **explicit column allowlist** excludes Food Gallery paths and private wellness notes.
   - **CSV:** Formula-injection sanitization (prefix cells starting with `=`, `+`, `-`, `@`, `\t`, `\r` with `'`).
   - **PDF:** Clean branded management report header noting provisional brand tokens (`OD-17`), generation timestamp, filter criteria, and `"Management cash-collection report — not statutory accounting revenue"`.
3. **Private Storage & Delivery (`exports-private`, `public = false`):**
   - Writes file to randomized UUID path `exports/<org_id>/<export_job_id>.<ext>`.
   - Issues **15-minute signed URL** via `GET /data-export-download` (verifying `requested_by = auth.uid()` and unexpired TTL).
   - Scheduled hourly purge deletes expired objects (`> 1 hour`).
4. **Mandatory Audit:**
   - Inserts row in `data_export_jobs` (`requested_by`, `role`, `branch_scope`, `format`, `filters_jsonb`, `row_count`, `status`, `expires_at`) and `audit_logs` (`action = 'export.generated'`, `log_category = 'operational'` or `'security'` for bulk org exports).

---

## 10. Automated Test Cases (M6 Verification Plan)

- **pgTAP / SQL Isolation (`0009_m6_privacy_analytics_exports.test.sql`):**
  1. Customer under 18 rejected / blocked from activation without ID doc columns.
  2. `profiles.status = 'pending_deletion'` immediately blocks session bookings, Food Gallery uploads, and profile updates.
  3. Deletion execution scrubs PII while preserving detached statutory `payments` row under tombstone.
  4. Active `legal_hold` blocks retention purge & deletion execution for held scope.
  5. `branch_admin` cannot read/export another branch's analytics, org-wide totals, or PDF format.
  6. `coach` denied access to analytics views and `data_export_jobs`.
  7. Frozen memberships excluded from `active_count`; pending orders excluded from `gross_collections`; cancelled bookings excluded from `attendance_rate`; `cancelled_reversed` excluded from `successful_redemptions`.
  8. Food Gallery paths & private wellness notes absent from all analytics views & exports.
  9. `data_retention_policies` writable only by `org_owner` (`aal2`), not `branch_admin` or `org_admin`.
- **Deno Edge Function Tests (`m6_privacy_exports_test.ts`):**
  1. CSV formula-injection neutralization (`=SUM(A1)` → `'=SUM(A1)`).
  2. `branch_admin` PDF export rejected with `403`.
  3. `coach` bulk export rejected with `403`.
  4. Retention purge skips legally held rows and deletes Storage object before DB metadata.
  5. Deletion SLA deadlines computed correctly (+7d review, +30d fulfillment).
- **Web Admin Vitest & Mobile Widget Tests:**
  - Web: Analytics KPI cards label *"Management cash collections (GST separate)"*, frozen shown separate from active, PDF button hidden for `branch_admin`, deletion review queue shows SLA & legal-hold controls.
  - Mobile: 18+ eligibility checkbox blocks under-18 submission; unbundled consent toggles; in-app account deletion confirmation warns of immediate deactivation & 7d/30d timeline; personal data export button; English/Hindi i18n scaffolding check (`OD-17`).

---

## 11. Proposed Database Migration Sequence (Do Not Execute Until Approved)

| # | Migration File | Contents |
|---|---|---|
| `0030` | `20261226003000_m6_dpdp_consents_retention_and_deletion.sql` | Enums (`deletion_request_status`, `retention_data_category`, `export_format`, `export_status`); tables `privacy_notice_versions`, `user_consents`, `age_eligibility_attestations`, `data_retention_policies`, `legal_holds`, `account_deletion_requests`, `deletion_tombstone_registry`, `data_export_jobs`; default retention seeds |
| `0031` | `20261226003100_m6_analytics_views_and_rpcs.sql` | `SECURITY INVOKER` views (`analytics_branch_membership_summary`, `analytics_collections_daily`, `analytics_session_attendance`, `analytics_event_participation`, `analytics_rewards_summary`) + guarded RPCs (`rpc_get_analytics_summary`, `rpc_submit_account_deletion`) |
| `0032` | `20261226003200_m6_rls_and_storage_exports.sql` | Default-deny grants + strict RLS on all new M6 tables + private `exports-private` bucket policies + pending-deletion write blocks on booking/upload RPCs |

*(Optional `0033` only if stakeholder chooses **Option A2** for refunds or **Option B2** for `challenges` / `challenge_enrolments`.)*

---

## 12. M6 Implementation Phases, Dependencies & Release Gates

| Phase | Scope | Key Dependency | Release Gate |
|---|---|---|---|
| **M6.1** | Migrations `0030`–`0032`, seed, `database.ts` regen, pgTAP `0009` | Stakeholder confirms `OD-03`/`OD-18` refund conflict & challenges gap | `supabase db reset && supabase test db` 100% pass |
| **M6.2** | Edge Functions (`account-deletion-*`, `retention-purge-job`, `data-export-*`) + Deno tests | M6.1 | `deno check` + `deno test` pass |
| **M6.3** | Web Admin (`/analytics`, `/exports`, `/privacy-requests`, `/retention-settings`, provisional `OD-17` color tokens) + Vitest | M6.2 | `typecheck`, `lint`, `test`, `next build` pass |
| **M6.4** | Mobile (18+ onboarding gate, consent manager, in-app deletion request, personal export, English/Hindi i18n scaffolding) + Flutter tests + CI update | M6.2 | `dart format`, `flutter analyze`, `flutter test` pass |
| **M6.5** | PR #6 → CI green → merge into `development` | M6.1–M6.4 | 4/4 GitHub Actions green |
| **M7 Pre-Launch Gate** | Legal/CA sign-off, India region check, PARIVARTAN-owned accounts, real brand assets, backup restore drill | **Indian privacy counsel + CA + Business Owner** | Signed launch checklist in `DEPLOYMENT.md` |

---

## 13. Legal Uncertainties Requiring Counsel / CA / Owner Sign-Off

| Item | Open Question | Required Sign-Off |
|---|---|---|
| **DPDP Rules 2025 timelines & Significant Data Fiduciary (SDF) status** | Verify exact effective dates, breach-reporting timelines (DPDP Board / CERT-In 6-hour rule), and whether PARIVARTAN qualifies as SDF (DPO/DPIA/audit) | Indian Privacy Counsel |
| **Coach Feedback retention post-deletion** | Should deleted customers' coach feedback text be hard-deleted immediately or retained pseudonymized for liability defense? | Indian Privacy Counsel |
| **Exact CGST §36 retention window & trigger** | Confirm exact statutory duration (e.g., 72 months from annual return due date / longer if audit/appeal pending) and required invoice fields | Chartered Accountant (CA) |
| **IT / Cybersecurity log retention** | Confirm applicability of CERT-In Directions (180-day India log mandate vs 1-year internal baseline) and log region residency | Privacy Counsel / Security |
| **Cross-border processing** | Verify whether Supabase Cloud / Vercel / FCM / GitHub data flows require contractual safeguards or India-only residency | Privacy Counsel + Owner (`OD-16`) |
| **Refund KPI vs `OD-03` Option A** | Confirm **Option A1** (keep NO-refund policy; refunds = ₹0/N/A) vs **Option A2** (reopen `OD-03`) | Business Owner |
| **Official Logo, Typography & Hindi Copy Review** | Supply approved brand assets and human-reviewed Hindi legal/privacy translations | Business Owner (`OD-17`) |
