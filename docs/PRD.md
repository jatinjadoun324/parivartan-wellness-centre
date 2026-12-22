# PARIVARTAN — Product Requirements Document (PRD)

> **Status:** Draft v1.0 — Awaiting stakeholder approval before feature implementation.  
> **Source of Truth:** Derived strictly from `docs/PROJECT_RULES.md` and the platform initialization brief. No unapproved business rules have been invented; all open items are tracked in Section 10 (Unresolved Decisions).

---

## 1. Product Overview

**Product Name:** PARIVARTAN Wellness Platform  
**Purpose:** A production-oriented, multi-location wellness management platform connecting customers, coaches, branch administrators, and organization leadership across one organization operating multiple physical branches.

**Client Applications:**
- **Mobile Application (Flutter, Android-first with iOS compatibility):** Used by **Customers** and **Coaches**.
- **Web Admin Dashboard (Next.js + TypeScript + Tailwind CSS):** Used by **Organization Owner**, **Organization Admin**, and **Branch Admin**.
- **Shared Backend (Supabase):** PostgreSQL database, Auth, Edge Functions, Private Storage, plus Firebase Cloud Messaging (FCM) for push notifications.

---

## 2. Goals & Non-Goals

### 2.1 Goals
1. Operate one organization with multiple physical locations (branches) on a single shared backend with strict backend-enforced location access.
2. Support both manual (admin-created) and online (server-verified) membership lifecycles, renewals, expiry tracking, payment history, and status history (NO refund policy — `OD-03`).
3. Enable daily customer wellness tracking, a **private** Food Gallery, and asynchronous coach feedback.
4. Support club session bookings, organization-wide and branch-specific events/marathons, an exercise & yoga library, healthy recipes, rewards/participation points, notifications, and business analytics.
5. Enforce security, privacy, auditability, MFA for privileged accounts, and account deletion workflows from day one.

### 2.2 Explicit Non-Goals (Out of Scope for Initial Release)
- Multi-tenant SaaS onboarding for unrelated third-party organizations (schema includes `organization_id` for isolation and future extensibility, without building self-service SaaS org provisioning).
- Public social feed or public sharing of customer food gallery photos.
- Client-side payment verification or direct frontend membership activation.
- Hardcoded production data, mock production customer data in development, or unapproved third-party integrations.

---

## 3. User Personas & Application Mapping

| Role Key | Display Name | Primary App | Scope |
|---|---|---|---|
| `customer` | Customer | Mobile (Android / iOS) | Own data; home branch context |
| `coach` | Coach | Mobile (Android / iOS) | Assigned customers **only** within assigned branch(es) (`OD-04` resolved) |
| `branch_admin` | Branch Admin | Web Admin Dashboard | Operational authority restricted to assigned branch only (`OD-06` resolved) |
| `org_admin` | Organization Admin | Web Admin Dashboard | All branches within the organization |
| `org_owner` | Organization Owner | Web Admin Dashboard | Full organization control, ownership & billing settings |

Detailed access rules live in [PERMISSIONS.md](PERMISSIONS.md).

---

## 4. Functional Scope by Domain

### 4.1 Authentication, Profiles & Account Lifecycle
- **Invite-only onboarding with email/password authentication** via Supabase Auth (`OD-07` resolved). Unrestricted public self-registration is **disabled** in both app UI and Supabase Auth backend config (`enable_signup = false`).
- Organization Owners, Organization Admins, and authorized Branch Admins (within their own branch for `customer` and `coach` roles) invite users via privileged Edge Function.
- Google Sign-In, Apple Sign-In, and phone OTP authentication are deferred to a later milestone.
- User profile management (basic identity, home branch reference, notification preferences, consents).
- MFA **mandatory** for privileged roles (`org_owner`, `org_admin`, `branch_admin`; optional/recommended for `coach` per `SECURITY.md`).
- Account deletion request & fulfillment workflow compliant with retention obligations (`OD-14`).

### 4.2 Multi-Location & Branch Transfers
- Organization record linked to multiple physical branch records (status, timezone, contact details, address).
- Branch-specific customer and coach assignments.
- Customer branch transfer workflow with full audit history (source branch, destination branch, requester, approver, effective date, reason). Detailed transfer behavior in `OD-05`.
- Support for both organization-wide and branch-specific events, plans, and wellness content.

### 4.3 Membership & Payment Management
- **Plan catalog:** Organization-wide or branch-specific membership plans (duration, INR minor-unit pricing, `tier_rank` for upgrade/downgrade ordering, online purchasability).
- **Manual admin-created memberships:** Created by authorized admins (cash/offline/POS/bank/UPI manual) with admin confirmation, audit trail, and backdating rules (`branch_admin`: up to 7 calendar days with mandatory reason; > 7 days requires `org_owner` approval).
- **Online membership purchases:** Powered by **Razorpay** (primary Indian gateway; INR domestic only, no international payments) behind a provider-agnostic adapter. Activated **exclusively** after server-side HMAC webhook verification or gateway reconciliation.
- **Configurable GST & invoicing:** Payment receipts generated for every verified payment; GST-compliant tax invoices issued **only when legally configured and enabled** by the business owner/CA. Never hardcode a GST rate.
- **Membership lifecycle (`OD-02`):**
  - **3-calendar-day grace period** after expiry (limited access; new session bookings blocked).
  - **Freeze/pause:** Admin approval required; max **30 days per membership term**; approved freeze extends `ends_at` by frozen duration.
  - **Upgrades & downgrades:** Immediate upgrades with server-calculated prorated difference; downgrades scheduled for next renewal date.
  - **Auto-renewal:** Optional; requires explicit customer authorization; failed renewals enter the 3-day grace-period workflow.
- **Payment history:** Immutable ledger of verified payments and private receipts/invoices.
- **Refund policy (`OD-03`):** **Strict NO-Refund Policy** — no customer or admin refund workflow is enabled for initial release.
- **Membership status history:** Append-only transition history capturing actor, timestamp, previous/new status, and reason; all lifecycle mutations also logged in `audit_logs`.

### 4.4 Daily Wellness Tracker (`OD-08` resolved)
- All fields optional except `log_date`:
  1. **Hydration:** Multiple daily water intake entries in `ml` with auto-calculated daily total.
  2. **Activity:** Multiple daily physical activity entries (duration in minutes + optional step count).
  3. **Sleep:** Duration recorded in hours and minutes (stored as integer minutes).
  4. **Habits:** User-created daily habits with completed / not-completed status.
  5. **Wellness Check-in:** Simple selectable daily status (non-diagnostic).
  6. **Personal Reflection:** Optional free-text entry.
- **Edit window:** Today + previous 7 calendar days editable; older entries are **read-only** (enforced by DB trigger).
- Maintains `created_at`, `updated_at`, `client_created_at`, and `synced_at` timestamps.
- **Explicitly excluded in initial release:** calorie-deficit tracking, weight-loss targets, and public body comparisons.

### 4.5 Private Food Gallery & Coach Feedback (`OD-09` resolved)
- **Limits & formats:** Max **5 photos/customer/day**, max **8 MB/photo**, JPEG / PNG / WebP only (no SVG/HTML/executables).
- **Private storage & retention:** Private Supabase Storage bucket (`food-gallery-private`, `public = false`), **90-day retention** with automated daily purge, plus customer-initiated immediate deletion.
- **Strict access control (enforced by RLS, Storage policies & Edge Functions):**
  - Customer: own photos only.
  - Coach: explicitly assigned customers only (`OD-04`), via short-lived signed URLs (120s TTL).
  - **Branch Admin, Org Admin, Org Owner:** **No access** (default deny).
- Never expose public storage URLs; **do not use uploaded photos for AI model training**.
- **Coach feedback:** Educational and supportive only (not diagnostic or judgmental), linked to food entries, wellness logs, or general follow-up.

### 4.6 Club Session Bookings (`OD-12` resolved)
- Branch-scoped club sessions with schedule, optional coach, capacity, booking/cancellation windows, and status lifecycle.
- **Eligibility:** Active membership strictly required (`app_private.can_book_session()`). Customers in `grace`, `frozen`, `expired`, or `cancelled` states **cannot** make new bookings; eligibility is revalidated when confirming a booking or accepting a waitlist offer.
- **Concurrency & limits:** Max **3 upcoming confirmed session bookings** per customer; no duplicate active booking per session; atomic PostgreSQL row locks prevent overbooking.
- **Waitlist & promotion:** First-come, first-served waitlist. When a seat opens, the first eligible waitlisted member receives an offer with a **2-hour acceptance window**; expired offers advance automatically to the next eligible customer.
- **Cancellation cutoff:** Customers may self-cancel up to **6 hours** before session start.
- **Auditability:** Bookings, cancellations, waitlist promotions/expirations, and administrative overrides are recorded in `audit_logs`.

### 4.7 Events & Marathons (`OD-11` proposed — refund policy confirmation pending `OD-03`)
- Organization-wide (`branch_id IS NULL`) or branch-specific (`branch_id IS NOT NULL`) **free and paid** events and marathons.
- **Payments & pricing:** Uses **INR (`₹`)** and the existing **Razorpay** integration (`OD-01`) with server-side payment verification (never client-callback confirmation). Fees and cancellation conditions are displayed clearly before registration and payment.
- **Categories & bibs:** Admin-configurable event categories (per-category fee/capacity), optional event-specific **bib numbers** unique within each event, and duplicate-registration prevention.
- **Cancellations:** Participant self-cancellation allowed up to **48 hours** before event start; later requests require organizer approval. Organizer-initiated event cancellations notify all registered participants.
- **Refund handling (`OD-03` Option A — Confirmed):** Strict **NO-Refund Policy** applies to paid events as well (including ≥48h participant cancellations and organizer-cancelled events). No `refunds` table or refund workflow exists; checkout terms clearly state registrations are non-refundable (any statutory or chargeback dispute is handled offline by `org_owner`).

### 4.8 Exercise & Yoga Library and Healthy Recipes
- Curated **Exercise & Yoga Library** (org-wide or branch-specific, categories, difficulty, instructions, duration, media via controlled storage).
- Curated **Healthy Recipes** (ingredients, instructions, prep/cook time, servings, optional nutrition summary, dietary tags, image via controlled storage).
- Draft / Published / Archived workflow controlled by authorized admins.

### 4.9 Rewards & Participation Points
- Append-only `point_ledger` tracking points earned/reversed/adjusted with idempotency keys to prevent double-awarding.
- Configurable `reward_rules` (exact scoring rules and redemption mechanics pending `OD-10`).
- Customer points history and balance view.

### 4.10 Notifications
- Push notifications via Firebase Cloud Messaging (FCM) and persistent in-app notification inbox.
- Per-user notification preferences and device token registration/cleanup.
- Event-driven triggers (e.g., membership activation/expiry, booking confirmation/cancellation, coach feedback, event reminders) finalized in `OD-13`.

### 4.11 Business Analytics
- Role- and branch-scoped analytics on the Web Admin Dashboard:
  - Active/expired/renewed memberships and churn trends.
  - Verified revenue and payment methods (NO refund workflow — `OD-03`).
  - Club session capacity utilization & attendance.
  - Event/marathon registrations and participation.
  - Wellness/food gallery engagement aggregates (privacy-preserving; no exposure of raw private photos in analytics).
- Exact KPIs and export formats finalized in `OD-18`.

---

## 5. Non-Functional Requirements

- **Security & Privacy:** PostgreSQL RLS on every table in exposed schemas; zero exposed service-role keys; private storage buckets; server-side payment verification; MFA for privileged web roles; append-only audit logs; validated uploads.
- **Platform Targets:** Mobile designed Android-first with iOS parity/compatibility from project setup (build config, permissions, push notifications, file picker/camera, deep links). Web targets modern desktop/tablet browsers for admin operations (responsive layout).
- **Performance & Reliability:** Indexed relational queries scoped by `(organization_id, branch_id)`, transactional booking/payment invariants, idempotent webhooks & point awards, proper loading/empty/error states in all UI flows.
- **Maintainability:** Strong typing (Dart strict analysis, TypeScript strict mode), modular feature-based structure, versioned SQL migrations for every schema change, automated tests for critical flows and RLS policies.
- **Observability:** Structured logging with correlation `request_id`, audit trail for privileged/financial mutations, error tracking (provider finalized during deployment setup).

---

## 6. Design & Brand Identity Summary

Per `docs/PROJECT_RULES.md`:
- **Brand:** PARIVARTAN
- **Primary Palette:** Warm orange, Forest green, White, Charcoal (exact hex tokens tracked in `OD-17`).
- **Visual Direction:** Premium, minimal, warm, modern, human-centred.
- **Avoid:** Generic AI-generated interfaces, excessive gradients, unnecessary animations.
- **Assets:** Use real, approved brand assets wherever available.

---

## 7. High-Level Success Criteria

Success metrics and numerical SLA/KPI targets are **not yet defined** by stakeholders. Architectural readiness gates for each milestone are documented in [ARCHITECTURE.md](ARCHITECTURE.md) and [DEPLOYMENT.md](DEPLOYMENT.md).

---

## 8. Key Risks

| Risk | Impact | Mitigation |
|---|---|---|
| Cross-branch data leak via missing RLS or Edge Function bypass | Critical | Default-deny RLS, composite `(organization_id, branch_id)` FKs, automated pgTAP/SQL isolation tests |
| Forged payment activation from client callback | Critical | Server-created `payment_orders` + signed webhook verification + idempotency in Edge Functions |
| Exposure of private customer food photos | Critical | Private storage bucket, randomized paths, validated uploads, short-lived signed URLs |
| Overbooking of limited club sessions / events | High | Transactional row-level locking (`SELECT ... FOR UPDATE`) in PostgreSQL RPC |
| Unresolved payment/tax/privacy compliance rules (`OD-01`, `OD-14`) | High | Keep gateway behind adapter interface; finalize legal policies before production launch |

---

## 9. Assumptions (Strictly Grounded)

- One organization operates multiple physical branches at initial launch.
- Mobile users are Customers and Coaches; Web Dashboard users are Org Owner, Org Admin, and Branch Admin.
- Both manual admin-created and online-purchased memberships coexist on the same ledger and status lifecycle.
- Push notifications use FCM; no SMS/WhatsApp provider is assumed yet.

---

## 10. Unresolved Decisions Register

All documents reference the exact IDs below. Approval or resolution is required before implementing the dependent modules.

| ID | Decision Topic | Dependent Phase / Module | Status |
|---|---|---|---|
| `OD-01` | Payment gateway, currency & GST — **Razorpay** (initial Indian release), default currency **INR (`₹`)**, UPI/cards/merchant-enabled domestic methods (**no international payments**), manual offline payment recording, payment-provider abstraction adapter, configurable GST & invoice settings (**no hardcoded GST rate**; never charge GST unless configured). *Final tax treatment & GSTIN require business owner + CA confirmation prior to live launch.* | Memberships & Payments | **Resolved** *(CA tax sign-off pre-launch)* |
| `OD-02` | Membership lifecycle — **3-calendar-day grace period** (limited access, no new session bookings); **freeze** with admin approval only (max **30 days/term**, extends expiry by approved duration); **immediate prorated upgrades**; **downgrades scheduled for next renewal**; **optional auto-renewal** with explicit customer authorization; **failed renewals enter grace**; manual offline memberships; backdating up to **7 days** by `branch_admin` with mandatory reason (**>7 days requires `org_owner` approval**); all changes audited. | Memberships | **Resolved** |
| `OD-03` | Refund policy — **Strict NO-Refund Policy (Option A confirmed globally for memberships AND paid events):** No `refunds` table, refund endpoints, or UI workflows are enabled. Checkout terms clearly disclose non-refundable status. *(Any statutory/chargeback dispute adjustment is handled offline under explicit `org_owner` legal direction.)* | Payments & Paid Events | **Resolved (Option A)** |
| `OD-04` | Coach visibility scope — **Assigned customers only, one active coach per customer**: coaches view permitted profile info, progress, food gallery submissions, and follow-up data solely for explicitly assigned customers and cannot browse other branch customers. Branch Admins assign/reassign customers to coaches while preserving full assignment history (enforced by DB partial unique index). *(Pre-transfer history rules remain under `OD-05`.)* | Coaching, Wellness, Food Gallery | **Resolved** |
| `OD-05` | Branch transfer policy (who initiates/approves, historical record attribution, cross-branch booking rules) | Multi-location | Open |
| `OD-06` | Branch Admin authority boundaries — **Operational authority restricted to assigned branch**: manage customers, coaches, coach assignments, branch-specific membership plans, memberships, payments, sessions, events, announcements, and branch-level analytics. **Audit logs:** non-security `operational` events in own branch only (no `org_owner`, global security, auth/authz, or other-branch logs). **Cannot** access/modify other branches' data, manage Organization Owners/Org Admins, change global security settings, or view unrestricted org-wide reports. Org Owner retains full org-wide authority & audit visibility. *(NO refund workflow per `OD-03`; private food gallery admin visibility remains default-deny under `OD-09`.)* | Admin Dashboard & RBAC | **Resolved** |
| `OD-07` | Auth & onboarding methods — **Invite-only email/password authentication** for initial release. Org Admins/Owners and authorized Branch Admins invite users; no public self-registration for Customers or Coaches. Google, Apple, and phone OTP deferred to a later milestone. | Auth & Onboarding | **Resolved** |
| `OD-08` | Daily wellness tracker — Hydration (`ml`, multi-entry + auto daily total), Activity (minutes + optional steps, multi-entry), Sleep (hours+minutes), User-created Habits (complete/incomplete), selectable Wellness Check-in, optional Personal Reflection. All optional except date. Edit window: **today + previous 7 days** (older read-only). **No** calorie-deficit tracking, weight-loss targets, or public body comparisons. | Wellness Tracker | **Resolved** |
| `OD-09` | Private Food Gallery — **Max 5 photos/customer/day**, **max 8 MB/photo**, JPEG/PNG/WebP only, private bucket (`food-gallery-private`), **90-day retention** + customer delete + auto-purge, short-lived signed URLs, zero public URLs. Access: Customer (own), Coach (assigned only). **Branch Admin / Org Admin / Org Owner: NO access.** Photos **never** used for AI model training. Feedback is educational & supportive (not diagnostic/judgmental). | Private Food Gallery | **Resolved** |
| `OD-10` | Rewards & participation points rules (earning events, point values, caps, expiry, redemption, manual adjustment) | Rewards | Open |
| `OD-11` | Paid events & marathons — Free + paid events (`INR`/`₹` via Razorpay `OD-01`), admin-configurable categories, optional event-unique bib numbers, configurable capacity, no duplicate registrations, **48h** self-cancellation cutoff (later requires organizer approval), organizer cancellation notifies all registered participants, fees & cancellation terms shown pre-payment, server-side verification only. **Strict NO-Refund Policy applies (`OD-03` Option A confirmed).** | Events & Marathons | **Resolved** |
| `OD-12` | Session booking policies — FIFO waitlist auto-promotion (**2-hour** offer acceptance window), **6-hour** cancellation cutoff, max **3 upcoming confirmed bookings** per customer, active membership required (`grace` blocked), no duplicate bookings, eligibility revalidated on confirm, atomic DB locking, full audit logging of bookings/cancellations/promotions/admin overrides. | Club Sessions | **Resolved** |
| `OD-13` | Notification channels & schedules (SMS/WhatsApp/email providers beyond FCM/in-app; reminder timing) | Notifications | Open |
| `OD-14` | Legal/compliance & data retention (applicable privacy law e.g. DPDP Act India, retention windows for audit/payments/deleted accounts, age eligibility) | Security & Account Deletion | Open |
| `OD-15` | Mobile offline capabilities — **Encrypted local wellness queue** scoped to authenticated user (wiped on logout). **Offline-supported:** history view, water intake, activity, sleep, habits, check-ins. **Online-only:** Food Gallery uploads, coach feedback, memberships/payments, session bookings, account/permission changes. Auto-sync on reconnect, visible `pending`/`synced`/`failed` states, client-generated UUIDs, preserved timestamps, explicit conflict resolution. | Mobile App | **Resolved** |
| `OD-16` | Hosting platform, Supabase region, and environment topology (e.g., Vercel vs Docker; Supabase Cloud region) | Deployment & Infra | Open |
| `OD-17` | Official brand assets, exact color hex tokens, typography, and localization languages | Design System | Open |
| `OD-18` | Business analytics KPI definitions, reconciliation reports, and export formats | Analytics | Open |

---

## 11. Related Documents

- [PROJECT_RULES.md](PROJECT_RULES.md)
- [ARCHITECTURE.md](ARCHITECTURE.md)
- [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md)
- [PERMISSIONS.md](PERMISSIONS.md)
- [SECURITY.md](SECURITY.md)
- [API_DOCUMENTATION.md](API_DOCUMENTATION.md)
- [DEPLOYMENT.md](DEPLOYMENT.md)
