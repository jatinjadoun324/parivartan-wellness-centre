# PARIVARTAN — System Architecture

> **Status:** Approved v1.1 — M0 scaffold complete; `OD-04`, `OD-06`, and `OD-07` finalized for Milestone M1 planning (see [M1_IMPLEMENTATION_PLAN.md](M1_IMPLEMENTATION_PLAN.md)).  
> **Aligned with:** [PROJECT_RULES.md](PROJECT_RULES.md), [PRD.md](PRD.md), [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md), [PERMISSIONS.md](PERMISSIONS.md), [SECURITY.md](SECURITY.md), [API_DOCUMENTATION.md](API_DOCUMENTATION.md), [DEPLOYMENT.md](DEPLOYMENT.md).

---

## 1. Architectural Overview

PARIVARTAN follows a **shared-backend, modular-monolith architecture** built on Supabase, serving two distinct client applications from one monorepo (recommended) with strict backend enforcement of tenancy, location access, payments, and privacy.

```mermaid
flowchart TD
    subgraph Clients
        M["Mobile App (Flutter / Dart)<br/>Riverpod + GoRouter<br/>Customer & Coach | Android-first + iOS"]
        W["Web Admin Dashboard (Next.js / TS)<br/>Tailwind CSS + Reusable UI<br/>Org Owner / Org Admin / Branch Admin"]
    end

    subgraph Edge["Supabase Edge Functions (Deno / TypeScript)"]
        EF_PAY["Payment & Webhook Functions"]
        EF_MEDIA["Private Media Signing & Validation"]
        EF_ADMIN["Admin Provisioning, Transfers & Deletion"]
        EF_NOTIF["Notification Dispatcher & Cron Jobs"]
    end

    subgraph Supabase["Supabase Platform"]
        AUTH["Supabase Auth (JWT + MFA)"]
        PG["PostgreSQL + RLS + Transactional RPCs"]
        STG["Private Storage Buckets"]
        CRON["Scheduled Jobs (pg_cron / scheduled invoke)"]
    end

    subgraph External["External Services"]
        PGW["Payment Gateway (TBD: OD-01)"]
        FCM["Firebase Cloud Messaging (FCM)"]
    end

    M -->|HTTPS + User JWT| AUTH
    W -->|HTTPS + User JWT (AAL2 MFA)| AUTH
    M -->|PostgREST / RPC (RLS enforced)| PG
    W -->|PostgREST / RPC (RLS enforced)| PG
    M -->|JWT-authenticated invoke| Edge
    W -->|JWT-authenticated invoke| Edge
    EF_MEDIA -->|Signed URLs / Validation| STG
    EF_PAY -->|Order API & Verify| PGW
    PGW -->|Signed Webhook| EF_PAY
    EF_PAY -->|Service Role (server-only)| PG
    EF_ADMIN -->|Service Role (server-only)| PG
    EF_ADMIN -->|Admin Auth API| AUTH
    EF_NOTIF -->|Service Role (server-only)| PG
    EF_NOTIF -->|Push API| FCM
    CRON --> EF_NOTIF
    FCM --> M
```

### Core Architectural Principles
1. **Database-First Security:** PostgreSQL Row-Level Security (RLS) is the primary enforcement boundary for every table. Edge Functions perform privileged workflows only after verifying caller identity, role, branch scope, and MFA level (`aal2` for web admins).
2. **Never Trust Client State for Money or Permissions:** Payment orders are created server-side; memberships activate only on verified gateway webhooks/reconciliation; roles/branch assignments are stored in relational tables (never trusted from client payloads or mutable user metadata).
3. **Composite Tenant & Location Integrity:** Every business record carries `organization_id` (and `branch_id` where applicable) with composite foreign keys so cross-organization or invalid branch references are impossible at the database layer.
4. **Private-by-Default Media:** All personal imagery and sensitive documents live in private buckets accessed strictly through short-lived signed URLs issued after authorization checks.
5. **Android-First, iOS-Ready Mobile:** Flutter codebase avoids Android-only assumptions in state, routing, storage, media handling, notifications, and deep links.

---

## 2. Repository & Folder Structure

A single monorepo keeps database migrations, shared API/domain contracts, docs, mobile, and web versioned together in lockstep.

```text
parivartan-wellness-centre/
├── docs/                                # Architecture & governance documentation
│   ├── PROJECT_RULES.md
│   ├── PRD.md
│   ├── ARCHITECTURE.md
│   ├── DATABASE_SCHEMA.md
│   ├── SECURITY.md
│   ├── PERMISSIONS.md
│   ├── API_DOCUMENTATION.md
│   └── DEPLOYMENT.md
│
├── supabase/                            # Backend source of truth
│   ├── config.toml
│   ├── migrations/                      # Ordered SQL migrations (never edit applied ones)
│   │   ├── 0001_extensions_and_enums.sql
│   │   ├── 0002_tenancy_and_identity.sql
│   │   ├── 0003_memberships_and_payments.sql
│   │   ├── 0004_wellness_and_food_gallery.sql
│   │   ├── 0005_sessions_and_events.sql
│   │   ├── 0006_content_and_rewards.sql
│   │   ├── 0007_notifications_and_audit.sql
│   │   ├── 0008_rls_policies.sql
│   │   ├── 0009_rpc_functions.sql
│   │   ├── 0010_storage_buckets_and_policies.sql
│   │   └── 0011_analytics_views.sql
│   ├── functions/                       # Supabase Edge Functions (Deno / TypeScript)
│   │   ├── _shared/                     # Auth guard, CORS, logger, Zod schemas, gateway adapter
│   │   ├── payment-create-order/
│   │   ├── payment-webhook/
│   │   ├── payment-reconcile/
│   │   ├── membership-create-manual/
│   │   ├── membership-renew/
│   │   ├── membership-expiry-job/
│   │   ├── media-create-upload-url/
│   │   ├── media-finalize-upload/
│   │   ├── media-create-view-url/
│   │   ├── branch-transfer-process/
│   │   ├── admin-invite-user/
│   │   ├── account-deletion-request/
│   │   ├── account-deletion-execute/
│   │   └── notifications-dispatch/
│   ├── seed/                            # Synthetic dev/test seed data ONLY (never prod PII)
│   └── tests/                           # pgTAP / SQL RLS & invariant test suites
│
├── apps/
│   ├── mobile/                          # Flutter (Dart, Riverpod, GoRouter, Supabase SDK)
│   │   ├── android/
│   │   ├── ios/
│   │   ├── lib/
│   │   │   ├── app/                     # App widget, theme (PARIVARTAN tokens), GoRouter, guards
│   │   │   ├── core/                    # Config, Supabase client, error types, logger, validators
│   │   │   ├── shared/                  # Reusable widgets, formatters, pagination, async states
│   │   │   └── features/
│   │   │       ├── auth/
│   │   │       ├── profile/
│   │   │       ├── memberships/
│   │   │       ├── wellness_tracker/
│   │   │       ├── food_gallery/
│   │   │       ├── coach_feedback/
│   │   │       ├── sessions/
│   │   │       ├── events/
│   │   │       ├── exercise_library/
│   │   │       ├── recipes/
│   │   │       ├── rewards/
│   │   │       ├── notifications/
│   │   │       └── coach_workspace/     # Assigned clients, feedback queue, attendance check-in
│   │   ├── test/
│   │   ├── integration_test/
│   │   └── pubspec.yaml
│   │
│   └── web/                             # Next.js (App Router) + TypeScript + Tailwind CSS
│       ├── src/
│       │   ├── app/
│       │   │   ├── (auth)/              # Login, MFA challenge/enroll, password reset
│       │   │   ├── (dashboard)/         # Authenticated + AAL2-enforced admin layout
│       │   │   │   ├── overview/
│       │   │   │   ├── branches/
│       │   │   │   ├── customers/
│       │   │   │   ├── coaches/
│       │   │   │   ├── transfers/
│       │   │   │   ├── membership-plans/
│       │   │   │   ├── memberships/
│       │   │   │   ├── payments/
│       │   │   │   ├── tax-settings/
│       │   │   │   ├── sessions/
│       │   │   │   ├── events/
│       │   │   │   ├── content/         # Exercise/yoga library & healthy recipes
│       │   │   │   ├── rewards/
│       │   │   │   ├── notifications/
│       │   │   │   ├── analytics/
│       │   │   │   ├── audit-logs/
│       │   │   │   ├── deletion-requests/
│       │   │   │   └── settings/
│       │   │   └── api/                 # Minimal BFF routes if needed (no service-role leaks)
│       │   ├── components/              # Reusable design system & data-table components
│       │   ├── lib/                     # Supabase SSR client, typed API wrappers, permissions
│       │   ├── types/                   # Generated DB types from Supabase CLI
│       │   └── middleware.ts            # Session refresh & AAL2/role route protection
│       ├── tests/                       # Unit + Playwright E2E tests
│       └── package.json
│
├── packages/
│   └── contracts/                       # Shared enums, generated schemas, doc specs (optional)
│
├── .github/
│   └── workflows/                       # CI pipelines: lint, typecheck, tests, migration check
├── .env.example                         # Documented env var names only (no secrets)
└── README.md
```

---

## 3. Application Architecture Details

### 3.1 Mobile Application (`apps/mobile`)
- **Pattern:** Feature-first clean architecture (`presentation` / `application` / `data` / `domain` per feature).
- **State Management:** Riverpod (`AsyncNotifier`, `FutureProvider`, repository providers with dependency injection for testability).
- **Navigation:** GoRouter with declarative route guards reacting to:
  1. Auth state (unauthenticated → auth flow)
  2. Active role (`customer` vs `coach` — dual-role users get an explicit workspace switcher)
  3. Account deletion pending state (read/cancel/logout screen)
  4. Deep links (notifications, event details, session bookings)
- **Supabase Integration:** Uses publishable/anon key ONLY. Token refresh handled automatically via secure platform storage (`flutter_secure_storage` / encrypted keystore on Android, Keychain on iOS).
- **Media Handling:** Image picker/camera → client-side compression & basic extension/size pre-check → Edge Function upload URL → direct private bucket upload → Edge Function server-side finalize/validation.
- **Push Notifications:** Firebase Cloud Messaging initialized for Android (FCM channels, runtime notification permission for Android 13+) and iOS (APNs bridging via FCM). Token synced to `device_tokens` on login/refresh and deactivated on logout.
- **Offline Strategy (`OD-15` resolved):** Limited offline support with an **encrypted local wellness logging queue** scoped strictly to the authenticated `userId` (key stored in Android Keystore / iOS Keychain; wiped immediately on logout). Offline-supported: viewing cached wellness history, hydration, activity, sleep, habits, check-ins. Online-only: Food Gallery uploads, coach feedback, memberships/payments, session bookings, account/permission changes. See [M3_IMPLEMENTATION_PLAN.md](M3_IMPLEMENTATION_PLAN.md).

### 3.2 Web Admin Dashboard (`apps/web`)
- **Framework:** Next.js App Router, strict TypeScript, Tailwind CSS, reusable accessible component primitives.
- **Auth & Sessions:** `@supabase/ssr` with HTTP-only, `Secure`, `SameSite=Lax` cookies.
- **Privileged Gate:** Next.js middleware + server layout verify active session, **AAL2 MFA status**, and allowed admin role (`org_owner`, `org_admin`, `branch_admin`). Users with `aal1` are redirected to MFA enrollment/challenge before accessing any dashboard route.
- **Data Access:** Standard reads/CRUD go through RLS-enforced Supabase queries with generated TypeScript types. Privileged actions (manual membership creation with ledger entry, invites, branch transfer execution, account deletion, receipts) invoke validated Edge Functions. *(No refund workflow — `OD-03`.)*
- **Branch Context Switcher:** Org Owners/Admins can filter by `All Branches` or a specific branch. Branch Admins are strictly locked to their assigned branch in both UI and PostgreSQL RLS.
- **Zero Service-Role Exposure:** `SUPABASE_SERVICE_ROLE_KEY` is never prefixed with `NEXT_PUBLIC_` and is not even required in the browser or standard Next.js client bundles (kept inside Supabase Edge Functions).

---

## 4. Backend Responsibilities Split

| Operation Category | Executed Via | Why |
|---|---|---|
| Standard scoped reads & user-owned writes (profile, wellness logs, notification read state, coach feedback) | Direct PostgREST + PostgreSQL RLS | Low latency, zero duplicated auth logic, database-enforced isolation |
| Transactional multi-row invariants (session booking/waitlist, event registration, check-in, point awards) | PostgreSQL `SECURITY INVOKER` or tightly guarded `SECURITY DEFINER` RPCs | Atomic transactions + row-level locks prevent race conditions and overbooking |
| Online payment order creation, webhook verification, reconciliation | Supabase Edge Functions (`service_role`) | Holds gateway secrets & HMAC verification; enforces server-side truth (NO refund workflow — `OD-03`) |
| Manual admin-created memberships & renewals | Edge Function (wrapping transactional DB RPC) | Ensures atomic membership + payment + status history + audit log creation |
| Private image upload authorization, file signature validation & signed read URLs | Supabase Edge Functions | Enforces MIME/magic-bytes, size, checksum, authorization & short TTL |
| User invitations, role grants, branch transfer execution, account deletion | Supabase Edge Functions | Uses Auth Admin API, validates hierarchy rules, writes immutable audit logs |
| Membership expiry sweep & FCM notification dispatch | Scheduled Edge Functions (`pg_cron` / cron trigger) | Reliable background execution with retry & dead-letter tracking |

---

## 5. Payment Lifecycle Architecture

> **Hard Invariant:** Frontend payment callbacks/deep links NEVER activate a membership or mark a payment as succeeded. They may only trigger UI polling against server status (or an optional server-side reconciliation call).

```mermaid
stateDiagram-v2
    [*] --> OrderCreated: Customer initiates checkout<br/>(Edge Function: payment-create-order)
    OrderCreated --> PendingGateway: Server creates gateway order<br/>& pending payment_order + membership(pending_payment)
    PendingGateway --> WebhookReceived: Gateway sends signed webhook<br/>(Edge Function: payment-webhook)
    WebhookReceived --> VerifiedCaptured: HMAC verified + amount/currency match<br/>+ idempotent event recorded
    WebhookReceived --> Failed: Payment failed / cancelled
    WebhookReceived --> Reconciling: Ambiguous state / delayed webhook
    Reconciling --> VerifiedCaptured: payment-reconcile confirms capture
    Reconciling --> Failed: payment-reconcile confirms failure
    VerifiedCaptured --> ActiveMembership: Atomic DB txn: insert payments,<br/>membership -> active, status_history,<br/>audit_log, enqueue notification
    ActiveMembership --> Expired: Expiry job after ends_at
    ActiveMembership --> Grace: Ends or renewal failed (3d grace)
    Grace --> ActiveMembership: Verified renewal payment
    Grace --> Expired: Grace elapsed
    ActiveMembership --> Cancelled: Admin cancel (NO refund — OD-03)
    Failed --> ExpiredOrder: Order TTL elapsed
    OrderCreated --> ExpiredOrder: Checkout abandoned
```

### Key Safeguards
1. **Idempotency:** `payment_orders.idempotency_key` prevents duplicate orders on retries; `payment_webhook_events.provider_event_id` unique constraint prevents duplicate webhook processing; `payments.provider_payment_id` unique constraint prevents double ledger insertion.
2. **Exact Amount & Currency Matching:** Prices are always looked up from `membership_plans` on the server (never accepted from client payloads) and verified against the gateway webhook payload in minor currency units (`BIGINT`).
3. **Gateway Adapter Pattern:** `_shared/payment-gateway/` defines a clean interface (`createOrder`, `verifyWebhookSignature`, `fetchPaymentStatus`, `cancelRecurringMandate`) with Razorpay (`razorpay.ts`) and Mock (`mock.ts`) adapters so additional gateways can be added later without changing membership logic. *(No refund method — `OD-03`.)*
4. **Manual Payments:** Cash/POS/UPI/bank transfer memberships run through `membership-create-manual` Edge Function, which records the payment with `method` + `verified_by` (admin ID) + optional reference number, writes `membership_status_history` + `audit_logs`, and sets membership active atomically.
5. **Audit & Reconciliation:** Daily reconciliation job checks stale `pending_payment` orders against the gateway API to recover from missed webhooks.

---

## 6. Private Image & Media Storage Architecture

### 6.1 Bucket Topology (Zero Public Customer Buckets)

| Bucket Name | Visibility | Contents | Object Path Convention | Signed URL TTL |
|---|---|---|---|---|
| `food-gallery-private` | **PRIVATE** | Customer meal photographs | `{org_id}/{branch_id}/{customer_id}/{entry_id}/{uuid}.{ext}` | 120s (max 300s) |
| `avatars-private` | **PRIVATE** | User profile avatars | `{org_id}/avatars/{user_id}/{uuid}.{ext}` | 300s |
| `content-media-private` | **PRIVATE** | Exercise/yoga videos & thumbnails, recipe photos | `{org_id}/content/{type}/{item_id}/{uuid}.{ext}` | 900s (or cacheable private TTL) |
| `receipts-private` | **PRIVATE** | Server-generated PDF/HTML payment receipts & GST tax invoices | `{org_id}/{branch_id}/receipts/{payment_id}.pdf` | 120s |
| `exports-private` | **PRIVATE** | Temporary analytics/data exports | `{org_id}/exports/{user_id}/{export_id}.{ext}` | 60s (auto-deleted) |

### 6.2 Secure Upload Pipeline (Food Gallery)

1. **Request Upload Slot (`media-create-upload-url`):**
   - Authenticated customer sends metadata (`meal_type`, `caption`, `declared_mime_type`, `declared_size_bytes`).
   - Server validates: active user, allowed MIME (`image/jpeg`, `image/png`, `image/webp` — pending `OD-09`), max byte limit (default provisional 10 MB pending `OD-09`), rate/daily quota (`OD-09`).
   - Server inserts `food_gallery_entries` with `upload_status = 'pending_upload'` and server-generated randomized UUID path (never user-supplied filenames).
   - Server returns a short-lived signed upload URL (e.g., 120s) bound to that exact path.
2. **Direct Binary Upload:**
   - Mobile app uploads compressed image bytes directly to the signed private storage URL.
3. **Server-Side Finalization & Validation (`media-finalize-upload`):**
   - Server downloads/reads object metadata & header bytes from private storage.
   - Verifies actual **file size**, **magic bytes** (real JPEG/PNG/WebP header — rejects disguised executables/HTML/SVG), and computes **SHA-256 checksum**.
   - **SVG uploads are explicitly disallowed** to prevent stored XSS.
   - On validation failure: immediately deletes object from storage and marks entry `rejected`.
   - On validation success: marks entry `validated`, records checksum/size/MIME, optionally queues EXIF-stripping/thumbnail generation (recommended to strip GPS/device metadata!).
4. **Authorized Read (`media-create-view-url`):**
   - Checks caller identity, role, branch, and coach-customer assignment (`OD-04`, `OD-09`).
   - Logs sensitive cross-user access if accessed by someone other than the owning customer (configurable audit level).
   - Issues short-lived signed read URL; mobile client displays it without writing unencrypted copies to shared public galleries.

> **EXIF Metadata Protection:** Strip GPS location and device metadata during client compression AND/OR server-side image re-encoding before final availability.

---

## 7. Multi-Location & Branch Transfer Architecture

- Every customer and coach has a `home_branch_id` and active `user_role_assignments` row(s).
- **Events, Plans, Content, Reward Rules:** Support nullable `branch_id` — `NULL` = organization-wide, non-NULL = scoped strictly to that branch.
- **Branch Transfers (`branch_transfers`):**
  - Executed via Edge Function `branch-transfer-process`.
  - Updates `profiles.home_branch_id`, updates active `customer` role assignment in `user_role_assignments`, closes previous `coach_customer_assignments` (unless retained per `OD-05`), and writes an immutable `branch_transfers` + `audit_logs` entry inside one transaction.
  - Historical financial records (`payments`) and past logs **always preserve their original `branch_id`** for accurate accounting and auditability. (Exact visibility rules post-transfer are documented in `OD-05`.)

---

## 8. Key Architecture Decision Records (ADRs)

| ADR | Decision | Rationale |
|---|---|---|
| ADR-001 | Single Supabase backend (modular monolith) with Edge Functions | Reduces operational overhead, gives native RLS, Auth, Storage, and ACID transactions for payments & bookings |
| ADR-002 | Monorepo (`apps/mobile`, `apps/web`, `supabase/`) | Atomic schema + client type updates, single CI workflow, unified docs |
| ADR-003 | Relational `user_role_assignments` instead of single `role` column or JWT `user_metadata` | Supports multiple roles/branches safely, prevents client-tamperable metadata escalation, allows instant revocation |
| ADR-004 | Immutable ledgers for `payments`, `membership_status_history`, `point_ledger`, `audit_logs` | Financial reconciliation, fraud prevention, accurate analytics, compliance readiness |
| ADR-005 | All customer images in private buckets + signed URLs + magic-byte validation | Protects sensitive health/wellness imagery and blocks disguised malicious uploads |
| ADR-006 | Minor-unit `BIGINT` storage for all monetary amounts | Eliminates floating-point rounding bugs across pricing, proration, and configurable GST |
| ADR-007 | Gateway adapter abstraction behind Edge Functions | Allows `OD-01` payment provider selection without changing core membership/payment schema |
| ADR-008 | Invite-only email/password Auth (`enable_signup = false`) + `user_invitations` audit table (`OD-07`) | Eliminates unrestricted public registration; ties every account to an explicit org/branch/role invitation created by an authorized admin |
| ADR-009 | Strictly assigned-only coach RLS via `coach_customer_assignments` (`OD-04`) with DB-enforced 1 active coach per customer | Enforces least privilege in PostgreSQL; preserves full reassignment history via `is_active = false` + timestamps/actors |
| ADR-010 | Branch-isolated `branch_admin` RLS excluding `org_owner`/`org_admin`, global settings, and other branches (`OD-06`) | Prevents lateral cross-branch access and upward privilege escalation at the DB boundary |
| ADR-011 | Explicit `audit_log_category` enum on `audit_logs` (`operational`, `security`, `auth`, `ownership`, `system`) | Guarantees deterministic RLS filtering so `branch_admin` can never see security, auth, ownership, or `org_owner` events |

---

## 9. Phased Implementation Roadmap (Milestones)

Feature coding begins **only after stakeholder approval** of this documentation pack and resolution of blocking `OD-*` items for each phase.

| Phase | Milestone | Scope | Blocking ODs | Exit Gate |
|---|---|---|---|---|
| **M0** | Foundation & Repo Setup | Monorepo scaffold, Supabase local setup, CI pipelines, env templates, initial migrations (`0001`–`0002`), Flutter & Next.js skeletons with brand tokens | `OD-16`, `OD-17` | CI passes; local Supabase boots; empty apps build (Android, iOS check, Web) |
| **M1** | Identity, Multi-Location & RBAC | Invite-only email/password auth, mandatory MFA for web admins, `organizations`, `branches`, `profiles`, `user_role_assignments`, `user_invitations`, `coach_customer_assignments`, `audit_logs`, strict RLS + pgTAP tests | `OD-04`, `OD-06`, `OD-07` (**Resolved**) | Automated RLS isolation tests pass for all 5 roles across 2+ synthetic branches ([M1_IMPLEMENTATION_PLAN.md](M1_IMPLEMENTATION_PLAN.md)) |
| **M2** | Memberships & Payments | Razorpay adapter + INR domestic only, configurable GST/invoice settings (no hardcoded rate), manual memberships (≤7d `branch_admin` backdate / >7d `org_owner`), 3-day grace period, admin-approved freezes (≤30d/term), prorated upgrades, scheduled downgrades, optional auto-renewal, webhook verification, reconciliation, expiry job. **NO refund workflow (`OD-03`).** | `OD-01`, `OD-02`, `OD-03` (**Resolved**; CA tax sign-off pre-launch) | Webhook HMAC, idempotency, mismatch rejection, grace/freeze/backdate & expiry tests pass ([M2_IMPLEMENTATION_PLAN.md](M2_IMPLEMENTATION_PLAN.md)) |
| **M3** | Core Wellness & Coaching | Daily wellness tracker (hydration/activity multi-entry, sleep, habits, check-in, reflection, 7d edit window), private Food Gallery (5/day, ≤8 MB, 90d retention, zero admin access, no AI training), educational coach feedback, encrypted offline wellness sync queue | `OD-08`, `OD-09`, `OD-15` (**Resolved**) | Malicious/oversized/quota upload rejection, 90d purge, zero admin photo access, offline sync dedup & conflict tests pass ([M3_IMPLEMENTATION_PLAN.md](M3_IMPLEMENTATION_PLAN.md)) |
| **M4** | Sessions, Events & Content | Club session bookings (atomic capacity, max 3 upcoming, 6h cutoff, FIFO waitlist w/ 2h offer), free & paid INR events/marathons (Razorpay `OD-01`, categories, unique bibs, 48h cancel cutoff, late-cancel approval, organizer cancel alerts, **strict NO-Refund `OD-03` Option A**), exercise & yoga library, healthy recipes | `OD-03` (Option A), `OD-11`, `OD-12` (**Resolved**) | Zero overbooking stress test, waitlist 2h expiry/promotion, paid event HMAC/bib tests pass ([M4_IMPLEMENTATION_PLAN.md](M4_IMPLEMENTATION_PLAN.md)) |
| **M5** | Rewards, Notifications & Transfers | Multi-step branch transfers (history preserved, old coach ended, explicit `allows_cross_branch_booking` flag default `false`), append-only rewards ledger (30/day routine cap, 12m expiry, atomic redemption/reversal, BA→OA→OO adjustments), FCM push + in-app centre (schedules, 21:00–08:00 quiet hours, `critical_security` priority, dedup) | `OD-05` (Option 1), `OD-10`, `OD-13` (**Resolved**) | Transfer approval/coach-cutoff, idempotent reward award/cap/expiry/redemption, quiet-hour & FCM retry tests pass ([M5_IMPLEMENTATION_PLAN.md](M5_IMPLEMENTATION_PLAN.md)) |
| **M6** | Business Analytics & Compliance | Branch/org analytics dashboard, exports, account deletion fulfillment, security review, load testing, staging UAT | `OD-14`, `OD-18` | Security checklist signed off; deletion workflow verified; staging UAT complete |
| **M7** | Production Launch | Prod provisioning, backups/PITR verified, Play Store / App Store builds, Web deployment, monitoring/alerts active | All ODs closed | Go-live checklist signed off |

---

## 10. Related Documents

- [PROJECT_RULES.md](PROJECT_RULES.md)
- [PRD.md](PRD.md)
- [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md)
- [PERMISSIONS.md](PERMISSIONS.md)
- [SECURITY.md](SECURITY.md)
- [API_DOCUMENTATION.md](API_DOCUMENTATION.md)
- [DEPLOYMENT.md](DEPLOYMENT.md)
