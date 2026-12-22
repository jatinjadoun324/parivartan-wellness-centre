# Milestone M4 — Sessions, Paid Events & Content Plan

> **Status:** Finalized for Implementation Approval — **`OD-03` Option A confirmed (strict NO-Refund Policy globally)**. **NO M4 code, migrations, or Edge Functions have been implemented yet.**  
> **Target Branch (once approved):** `feature/m4-sessions-events-content` (branched from `development`)  
> **Decisions:**
> - `OD-11` (Paid Events & Marathons): Free + paid events (`INR` / `₹` via Razorpay `OD-01`), admin-configurable categories, optional event-unique bib numbers, configurable capacity, no duplicate registrations, **48-hour** participant self-cancellation cutoff (later requires organizer approval), organizer cancellation notifies all registered participants, pre-payment fee & cancellation-term display, server-side payment verification only. **Refunds must follow `OD-03`.**
> - `OD-12` (Club Session Booking Policies): FIFO waitlist auto-promotion (**2-hour** offer acceptance window), **6-hour** cancellation cutoff, max **3 upcoming confirmed bookings** per customer, active membership required (`grace` blocked), no duplicate bookings, eligibility revalidated on confirm, atomic DB locking, full audit logging of bookings, cancellations, waitlist promotions, and admin overrides.

---

## `OD-03` Refund Policy — **RESOLVED (Option A Confirmed)**

> **Confirmed Decision (2026-12-22):** **Option A — Strict NO-Refund Policy applies globally to both memberships and paid events** (including ≥48h participant cancellations and organizer-cancelled events).
> - `public.refunds` remains **omitted completely**; zero refund endpoints or UI workflows are created.
> - Checkout screens explicitly disclose non-refundable terms prior to Razorpay payment.
> - Organizer-cancelled events still notify **all** registered participants immediately.
> - Any exceptional statutory or chargeback dispute adjustment is handled offline under explicit `org_owner` legal direction.

---

## 1. Event & Marathon Registration Lifecycle (`OD-11`)

```mermaid
stateDiagram-v2
    [*] --> registered: Free event / category<br/>(rpc_register_event, atomic cap & bib)
    [*] --> pending_payment: Paid event / category<br/>(EF: event-create-order, Razorpay INR)

    pending_payment --> registered: Verified Razorpay webhook<br/>or reconciliation confirms capture<br/>(atomic bib assigned here)
    pending_payment --> cancelled: Checkout abandoned / order TTL expired<br/>(seat released, NO bib wasted)

    registered --> cancelled: Participant cancels >= 48h pre-start<br/>(NO refund — OD-03 Option A)
    registered --> cancellation_requested: Participant requests cancel < 48h pre-start<br/>(mandatory reason)
    cancellation_requested --> cancelled: Organizer approves request<br/>(NO refund — OD-03 Option A)
    cancellation_requested --> registered: Organizer rejects request

    registered --> cancelled: Organizer cancels entire event<br/>(all participants notified;<br/>NO refund — OD-03 Option A)
    registered --> checked_in: Coach / Admin checks in on event day
    checked_in --> completed: Marked finished (+ optional result_notes)
```

---

## 2. Paid Event Checkout & Server-Side Verification Workflow (`OD-11`, `OD-01`)

Reuses M2's **exact** Razorpay adapter (`_shared/payment-gateway/razorpay.ts`), HMAC-SHA256 webhook verification, `payment_webhook_events` idempotent inbox, sequential receipts/invoices, and `organization_tax_settings` (never hardcodes GST):

1. **Pre-payment disclosure:** Mobile app clearly renders:
   - Event title, branch/org scope, category name, authoritative INR fee (`₹` formatted from `fee_minor`), configurable tax note (GST `0` unless `gst_enabled = true AND ca_verified_at IS NOT NULL`).
   - Exact **48-hour cancellation cutoff**, late-cancel approval requirement, and **non-refundable (`OD-03` Option A)** disclosure.
2. **Order creation (`POST /event-create-order`):**
   - Verifies active customer, branch eligibility (`events.branch_id IS NULL OR = home_branch_id`), registration window open, event status `published`, no duplicate active registration (`status <> 'cancelled'`).
   - Locks `events` row (+ `event_categories` row if set) `FOR UPDATE` to reserve capacity temporarily until `order.expires_at`.
   - Inserts `event_registrations` (`status = 'pending_payment'`, `bib_number = NULL`, `fee_minor_snapshot` copied server-side) and `payment_orders` (`purpose = 'event_registration'`, `event_registration_id`, `membership_id = NULL`, `idempotency_key` unique).
   - Creates Razorpay INR order. **Never accepts `amount`, `tax`, `currency`, or `status` from client.**
3. **Client callback NEVER confirms registration:** Redirect returns to *"Confirming registration…"* polling screen (optional rate-limited `POST /payment-reconcile`).
4. **Settlement (`POST /payment-webhook` / `POST /payment-reconcile`):**
   - Verifies HMAC signature on raw body, records unique `payment_webhook_events`, matches `amount_minor`, `currency = 'INR'`, and `provider_order_id`.
   - Single atomic PostgreSQL transaction (`fn_settle_verified_event_payment`):
     1. Inserts immutable `payments` row (`event_registration_id`, `receipt_number` / optional `invoice_number`).
     2. Marks `payment_orders.status = 'paid'`.
     3. Transitions `event_registrations.status = 'registered'`.
     4. Assigns unique `bib_number` **if `events.bib_numbers_enabled = true`**.
     5. Appends `audit_logs` + queues confirmation notification.
5. **Payment failure / abandoned order expiry:** Marks `payment_orders.status = 'failed'`/`'expired'`, transitions `pending_payment` registration to `cancelled`, releases reserved capacity, and **never consumes a bib number**.

### Payment Schema Extension (Zero Duplication)
- Add `'event_registration'` to enum `public.payment_order_purpose`.
- Alter `public.payment_orders` and `public.payments`:
  - `membership_id` becomes `NULL`able.
  - Add `event_registration_id UUID NULL REFERENCES public.event_registrations(id) ON DELETE RESTRICT`.
  - Add exclusive-target CHECK: `num_nonnulls(membership_id, event_registration_id) = 1`.

---

## 3. Bib-Number Allocation Strategy (`OD-11`)

- **Optional per event:** Controlled by `events.bib_numbers_enabled` (default `false`).
- **Format:** `COALESCE(event_categories.bib_prefix, events.bib_prefix, '') || lpad(next_seq::text, 4, '0')` (e.g., `10K-0001`, `5K-0042`, or `0001`).
- **Uniqueness enforced at DB level:** Partial unique index `UNIQUE (event_id, bib_number) WHERE bib_number IS NOT NULL`.
- **Zero wasted bibs on abandoned checkouts:** Bibs are allocated **strictly inside the confirmation transaction** (`rpc_register_event` for free events; `fn_settle_verified_event_payment` for paid events) while holding `SELECT ... FROM public.events WHERE id = p_event_id FOR UPDATE` and incrementing `events.next_bib_number`.
- **Cancelled bibs:** Not recycled automatically (preserves audit integrity and prevents duplicate printed bib collisions).

---

## 4. Event Cancellation & Refund Handling (`OD-11` + `OD-03`)

| Trigger | Cutoff / Authority | State Change & Notifications | Refund Handling |
|---|---|---|---|
| **Participant cancels ≥ 48h before `starts_at`** | Self (`customer`) via `rpc_cancel_event_registration` | Immediate `registered → cancelled`; seat released; `audit_logs` written | **No refund (`OD-03` Option A)** |
| **Participant cancels < 48h before `starts_at`** | Creates `event_cancellation_requests` (`pending`, mandatory reason); decided by `branch_admin` (own branch, `aal2`) / `org_admin` / `org_owner` | `registered → cancellation_requested → cancelled` (if approved) or `registered` (if rejected); participant notified; `audit_logs` written | **No refund (`OD-03` Option A)** |
| **Organizer cancels entire event** | `branch_admin` (own branch, `aal2`) / `org_admin` / `org_owner` via `rpc_cancel_event_by_organizer` | `events.status = 'cancelled'`; all active registrations → `cancelled`; **notifications queued for EVERY registered participant**; `audit_logs` written | **No refund (`OD-03` Option A)** |

---

## 5. Club Session Booking State Diagram (`OD-12`)

```mermaid
stateDiagram-v2
    [*] --> booked: Seat open + active membership<br/>+ <3 upcoming confirmed bookings<br/>(rpc_book_club_session)
    [*] --> waitlisted: Session full + active membership<br/>(FIFO waitlisted_at timestamp)

    waitlisted --> offered: Seat opens (cancel / offer expired)<br/>First eligible waitlisted member promoted<br/>(offer_expires_at = now + 2 hours)
    offered --> booked: Customer accepts offer within 2h<br/>(revalidates active membership & <3 cap)
    offered --> offer_expired: 2-hour window elapsed<br/>(session-waitlist-job promotes next FIFO)

    booked --> cancelled: Customer self-cancel >= 6h pre-start<br/>OR Admin override w/ reason<br/>(triggers FIFO waitlist promotion)
    waitlisted --> cancelled: Customer leaves waitlist

    booked --> attended: Coach / Admin check-in
    booked --> no_show: Coach / Admin marks no-show
```

---

## 6. Waitlist Promotion & 2-Hour Timeout Workflow (`OD-12`)

1. **FIFO ordering:** Index `(session_id, waitlisted_at ASC, id ASC) WHERE status = 'waitlisted'`.
2. **Seat release trigger:** Runs inside `rpc_cancel_session_booking`, `rpc_admin_override_booking`, and scheduled `POST /session-waitlist-job`:
   - Holds `SELECT ... FROM public.club_sessions WHERE id = p_session_id FOR UPDATE`.
   - Computes `confirmed_plus_held := count(status IN ('booked','offered','attended'))`.
   - While `confirmed_plus_held < session.capacity`, scans oldest `waitlisted` row:
     - **Revalidates eligibility:** `app_private.can_book_session(candidate.customer_id)` is `true` (active membership, NOT `grace`/`frozen`/`expired`) AND candidate holds **`< 3` upcoming confirmed bookings**.
     - If **eligible**: transitions `waitlisted → offered`, sets `offered_at = now()`, `offer_expires_at = now() + interval '2 hours'`, queues notification (*"A session seat is available — accept within 2 hours"*), writes `audit_logs` (`session.waitlist_offered`).
     - If **ineligible** (e.g., membership lapsed into `grace` while waitlisted): skips safely (leaves row waitlisted or logs skip reason without blocking subsequent eligible members!).
3. **2-hour offer timeout (`POST /session-waitlist-job`):**
   - Cron-secret protected scheduled Edge Function (runs every 1–5 minutes).
   - Transitions all `offered` rows with `offer_expires_at <= now()` → `offer_expired`, writes `audit_logs` (`session.offer_expired`), and immediately calls the promotion routine to offer the seat to the next eligible FIFO member.
4. **Accepting an offer (`rpc_accept_waitlist_offer`):**
   - Locks `profiles` (`FOR UPDATE`) + `club_sessions` (`FOR UPDATE`) + booking row.
   - Verifies `status = 'offered'`, `offer_expires_at > now()`, `app_private.can_book_session(auth.uid()) = true`, and upcoming confirmed bookings `< 3` (excluding this offer).
   - Transitions `offered → booked`, sets `confirmed_at = now()`, writes `audit_logs` (`session.waitlist_accepted`).

---

## 7. Booking Concurrency & Capacity Protection (`OD-12`)

**Two-lock canonical ordering (prevents BOTH overbooking AND deadlocks AND 3-booking-cap races):**
1. **Lock order ALWAYS:**
   1. `SELECT id FROM public.profiles WHERE id = v_customer_id FOR UPDATE;` *(serializes concurrent requests by the **same** customer for **different** sessions so two parallel taps can never sneak past the **max 3 upcoming confirmed bookings** limit!)*
   2. `SELECT * FROM public.club_sessions WHERE id = p_session_id FOR UPDATE;` *(serializes concurrent requests by **different** customers for the **same** session so `booked + offered` NEVER exceeds `capacity`!)*
2. **Duplicate prevention:** Partial unique index `(session_id, customer_id) WHERE status IN ('booked','waitlisted','offered','attended')`.
3. **Membership revalidation:** `app_private.can_book_session(v_customer_id)` executes **inside** the locked transaction for both direct booking and waitlist offer acceptance — `grace`, `frozen`, `expired`, and `cancelled` strictly rejected.
4. **Upcoming count definition:** `COUNT(*) WHERE customer_id = v_customer_id AND status = 'booked' AND session.starts_at > now()`.
5. **Audit trail:** Every `book`, `waitlist`, `waitlist_offered`, `waitlist_accepted`, `offer_expired`, `cancel`, and `admin_override` appends to `audit_logs` (`log_category = 'operational'`).

---

## 8. Permission Matrix & Automated Test Cases

### 8.1 M4 Permission Summary
| Resource / Action | `customer` | `coach` | `branch_admin` (`aal2`) | `org_admin` / `org_owner` (`aal2`) |
|---|---|---|---|---|
| **Club Sessions** — Read / Manage | Read published (own branch) | Read own branch | Full (own branch) | Full (all branches) |
| **Session Bookings** — Book / Offer Accept / Cancel (≥6h) | Self via RPC | — | Cancel / Override w/ reason (own branch) | Cancel / Override w/ reason (all) |
| **Session Bookings** — Check-in | — | Sessions they coach via RPC | Own branch via RPC | All via RPC |
| **Events & Categories** — Read / Manage / Cancel | Read published (org + own branch) | Read published | Manage/cancel **own branch only** | Manage/cancel all (incl. org-wide) |
| **Event Registrations** — Free / Paid Checkout / Cancel (≥48h) / Request (<48h) | Self via RPC / `event-create-order` | Read counts | Own branch via RPC | All via RPC |
| **Event Late Cancel Requests** — Approve/Reject | — | — | Own branch via RPC | All via RPC |
| **Exercise/Yoga Library & Healthy Recipes** | Read published | Read published | Create/publish own branch | Create/publish all |

### 8.2 Automated Test Suite Plan
- **pgTAP (`0007_m4_sessions_events_content.test.sql`):**
  1. Max **3 upcoming confirmed bookings** enforced; 4th throws `SESSION_BOOKING_LIMIT_REACHED`.
  2. Active membership allowed; `grace`, `frozen`, `expired` strictly rejected for direct booking **and** waitlist offer acceptance.
  3. Duplicate booking on same session rejected.
  4. Capacity full → `waitlisted` with `waitlisted_at`; cancel → FIFO member promoted to `offered` (`offer_expires_at = now + 2h`).
  5. Expired 2h offer → `offer_expired` and next eligible FIFO member promoted (ineligible `grace` member skipped cleanly).
  6. Self-cancel ≥6h succeeds; self-cancel <6h rejected (`SESSION_CANCEL_CUTOFF_PASSED`); admin override w/ mandatory reason succeeds and audits.
  7. Free event registration assigns unique bib (`UNIQUE (event_id, bib_number)`); duplicate registration rejected.
  8. `payment_orders` / `payments` exclusive-target CHECK rejects rows with both or neither `membership_id` and `event_registration_id`.
  9. Paid event `pending_payment` does **not** assign a bib; settlement RPC assigns bib atomically once.
  10. Event cancel ≥48h immediate; <48h creates `event_cancellation_requests` (`pending`); organizer cancel marks event cancelled and queues notification rows for all registered participants.
  11. `branch_admin` cannot manage other branches' sessions, events, or org-wide events (`branch_id IS NULL`).
  12. Content libraries (`exercise_library_items`, `healthy_recipes`): members read `published` only; drafts hidden.
- **Deno tests (`m4_events_waitlist_test.ts`):**
  - `event-create-order`: ignores client price/status, computes authoritative fee + configurable GST, enforces branch eligibility & capacity.
  - `payment-webhook` / `payment-reconcile`: verifies HMAC, handles `purpose = 'event_registration'`, prevents duplicate webhook double-bib allocation.
  - `session-waitlist-job`: requires `CRON_SHARED_SECRET`, invokes expiry & FIFO promotion cleanly.
- **Next.js & Flutter tests:**
  - Pre-payment event fee & 48h cancellation terms disclosure rendering.
  - Session waitlist offer countdown/accept UI & `grace` booking-blocked notice.
  - Content library browsing & admin session/event management forms.

---

## 9. Proposed Migration Sequence & Stages *(Starts Only After Approval)*

Continuing from M3 (`20261222001900`):

| Order | Migration File | Contents |
|---|---|---|
| **1** | `20261223002000_m4_enums_and_sessions.sql` | Extend `booking_status` (`offered`, `offer_expired`), `event_registration_status` (`pending_payment`, `cancellation_requested`), `payment_order_purpose` (`event_registration`), add `cancellation_request_status`; create `club_sessions`, `session_bookings` |
| **2** | `20261223002100_m4_events_categories_and_payment_links.sql` | Create `events`, `event_categories`, `event_registrations` (unique bib index), `event_cancellation_requests`; extend `payment_orders` & `payments` with nullable exclusive-target `event_registration_id` |
| **3** | `20261223002200_m4_content_libraries.sql` | Create `exercise_library_items`, `healthy_recipes`, and private `content-media-private` bucket |
| **4** | `20261223002300_m4_rls_and_policies.sql` | Default-deny RLS policies across all M4 tables & views |
| **5** | `20261223002400_m4_booking_and_event_rpcs.sql` | All atomic RPCs (`rpc_book_club_session`, `rpc_accept_waitlist_offer`, `rpc_cancel_session_booking`, `rpc_admin_override_booking`, `rpc_checkin_session_booking`, `rpc_register_event`, `rpc_cancel_event_registration`, `rpc_decide_event_cancellation`, `rpc_cancel_event_by_organizer`, `fn_run_waitlist_offer_sweep`, `fn_settle_verified_event_payment`) |

*(Per confirmed `OD-03` Option A, **no `refunds` table or refund adapter** is added.)*

- **Stage M4.1:** Migrations + seed + pgTAP `0007_m4_sessions_events_content.test.sql` + typegen
- **Stage M4.2:** Edge Functions (`event-create-order`, `session-waitlist-job`, extending `payment-webhook` / `payment-reconcile`) + Deno tests
- **Stage M4.3:** Web Admin (`apps/web`): sessions, events/categories/cancel requests, content libraries + Vitest
- **Stage M4.4:** Mobile (`apps/mobile`): session booking/waitlist, free/paid events + pre-payment terms, exercise/yoga & recipe libraries + Flutter tests
- **Stage M4.5:** Full local + CI verification, PR into `development`, merge
