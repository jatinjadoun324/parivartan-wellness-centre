# PARIVARTAN — API & Backend Contract Documentation

> **Status:** Draft v1.0 — Design contract before implementing Edge Functions and RPCs.  
> **Transports:**
> 1. **Supabase PostgREST** — Standard RLS-enforced CRUD reads/writes on exposed tables & views.
> 2. **PostgreSQL RPCs** — Atomic multi-row operations requiring transactional locks.
> 3. **Supabase Edge Functions** — Privileged operations, external integrations (payments, FCM), private media signing/validation, and scheduled background jobs.

---

## 1. Global Conventions

### 1.1 Base URLs
- PostgREST: `https://<project-ref>.supabase.co/rest/v1/`
- RPC: `https://<project-ref>.supabase.co/rest/v1/rpc/<function_name>`
- Edge Functions: `https://<project-ref>.supabase.co/functions/v1/<function_name>`

### 1.2 Authentication & Headers
- All client requests include `Authorization: Bearer <user_jwt>` and `apikey: <publishable_anon_key>`.
- Mutating Edge Functions accept `Idempotency-Key: <uuid>` where retries may duplicate side effects.
- Clients may pass `X-Request-Id: <uuid>` for tracing; server echoes it in responses and logs.
- Webhooks authenticate via gateway HMAC signature header (no user JWT) — verified on raw request body.

### 1.3 Standard Edge Function Error Envelope
```json
{
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "Human-readable safe error message.",
    "details": {},
    "request_id": "req_01J..."
  }
}
```
Standard codes: `UNAUTHENTICATED` (401), `MFA_REQUIRED` (403), `FORBIDDEN` (403), `NOT_FOUND` (404), `CONFLICT` (409), `VALIDATION_ERROR` (422), `RATE_LIMITED` (429), `PAYMENT_VERIFICATION_FAILED` (400), `INTERNAL_ERROR` (500).

---

## 2. Transactional PostgreSQL RPCs

All RPCs validate `auth.uid()`, organization, branch scope, and business preconditions atomically.

| RPC Name | Allowed Roles | Purpose | Key Input | Output / Guarantees |
|---|---|---|---|---|
| `rpc_book_club_session` | `customer`, `branch_admin`+ | Book or waitlist a club session | `p_session_id` | Locks `profiles` (3-booking cap) + `club_sessions` (`FOR UPDATE`), checks active membership (`grace` blocked), booking window, duplicate check, capacity → returns `booked` or `waitlisted` (`waitlisted_at`); writes `audit_logs` |
| `rpc_accept_waitlist_offer` | `customer` (self) | Accept a 2-hour waitlist offer | `p_booking_id` | Revalidates active membership (`grace` blocked), `offer_expires_at > now()`, & <3 upcoming confirmed bookings; atomically transitions `offered` → `booked` + audits |
| `rpc_cancel_session_booking` | `customer` (self), `branch_admin`+ | Cancel booking | `p_booking_id`, `p_reason` | Enforces **6h** cutoff for self-cancel (admin may override w/ reason); marks `cancelled`; promotes first eligible FIFO waitlisted member to `offered` (`offer_expires_at = now() + 2h`) + audits |
| `rpc_admin_override_booking` | `branch_admin` (own branch, AAL2), `org_admin`/`org_owner` (AAL2) | Force cancel/book override | `p_session_id`, `p_customer_id`, `p_action`, `p_reason` | Mandatory reason; always audited (`operational`) |
| `rpc_checkin_session_booking` | `coach` (assigned session), `branch_admin`+ | Mark attendance / no-show | `p_booking_id`, `p_status` | Records `checked_in_at`/`by`; emits idempotent reward point evaluation if rule active (`OD-10`) |
| `rpc_register_event` | `customer`, `branch_admin`+ | Register for **free** event or marathon | `p_event_id`, `p_category_id` | Locks event (+ category) row, checks branch eligibility, capacity, duplicate check; assigns unique bib atomically if `bib_numbers_enabled` |
| `rpc_cancel_event_registration` | `customer` (self), `branch_admin`+ | Cancel registration / request late cancel | `p_registration_id`, `p_reason` | ≥**48h** before start → immediate `cancelled`; <**48h** → creates `event_cancellation_requests` (`pending`) and sets `cancellation_requested` (NO refund — `OD-03` Option A) |
| `rpc_decide_event_cancellation` | `branch_admin` (own branch, AAL2), `org_admin`/`org_owner` (AAL2) | Approve/reject <48h cancellation request | `p_request_id`, `p_approve`, `p_notes` | Updates request + registration state + writes `audit_logs` |
| `rpc_cancel_event_by_organizer` | `branch_admin` (own branch, AAL2), `org_admin`/`org_owner` (AAL2) | Cancel entire event | `p_event_id`, `p_reason` | Marks event `cancelled`, cancels active registrations, **queues notifications for all registered participants**, writes `audit_logs` (NO refund — `OD-03` Option A) |
| `rpc_checkin_event_registration` | `coach` (assigned), `branch_admin`+ | Check in / mark event completed | `p_registration_id`, `p_status`, `p_result_notes` | Updates status; triggers idempotent reward evaluation if rule active (`OD-10`) |
| `rpc_mark_notification_read` | Any authenticated (self) | Mark notification(s) read | `p_notification_ids uuid[]` | Updates `read_at` & `status = 'read'` scoped to `auth.uid()` |
| `rpc_analytics_summary` | `branch_admin` (own branch, AAL2), `org_admin`/`org_owner` (AAL2) | Parameterized dashboard KPIs | `p_branch_id`, `p_from`, `p_to` | Enforces branch scope; returns aggregated counts & minor-unit totals (`OD-18`) |

---

## 3. Supabase Edge Functions Specification

### 3.1 Memberships & Payments

#### `POST /payment-create-order`
- **Auth:** Authenticated `customer` (self) — checks `profiles.status = 'active'`.
- **Purpose:** Creates a `memberships` row (`status = 'pending_payment'`), a `payment_orders` row with authoritative server price, and a gateway order via the adapter (`OD-01`).
- **Request:**
  ```json
  {
    "plan_id": "uuid",
    "renewed_from_membership_id": "uuid | null",
    "idempotency_key": "string"
  }
  ```
- **Response (201):**
  ```json
  {
    "payment_order_id": "uuid",
    "membership_id": "uuid",
    "provider": "gateway_key",
    "provider_order_id": "order_xxx",
    "amount_minor": 299900,
    "currency": "INR",
    "expires_at": "2026-12-19T13:30:00Z",
    "checkout_params": {}
  }
  ```
- **Note:** Never accepts `amount`, `price`, `status`, or `branch_id` from client.

#### `POST /payment-webhook` *(Server-to-Server Only)*
- **Auth:** Payment gateway cryptographic HMAC signature over raw body. **No user JWT.**
- **Purpose:**
  1. Verifies HMAC signature; rejects invalid signatures (HTTP 400) and logs `signature_valid = false`.
  2. Persists immutable event in `payment_webhook_events` (`UNIQUE (provider, provider_event_id)`). Duplicates return `200 OK` safely (`ignored_duplicate`).
  3. On payment capture: verifies `amount_minor`, `currency`, and `provider_order_id` match `payment_orders`.
  4. Atomically inserts `payments`, updates `payment_orders.status = 'paid'`, transitions `memberships.status = 'active'`, appends `membership_status_history` + `audit_logs`, and queues notification.
  5. On `payment.failed` / renewal failure: marks `payment_orders.status = 'failed'` and transitions ending memberships to `grace` (`grace_ends_at = ends_at + 3 days`). *(NO refund workflow per `OD-03`.)*

#### `POST /payment-reconcile`
- **Auth:** Authenticated `customer` (own order only, rate-limited) OR `branch_admin`+/cron.
- **Purpose:** Queries the payment gateway API server-side for the authoritative status of a `pending` order (used after checkout return or by daily reconciliation job). Applies the exact same atomic verification routine as the webhook.

#### `POST /membership-create-manual`
- **Auth:** `branch_admin` (own branch, `aal2`, subject to `OD-06`) / `org_admin` / `org_owner` (`aal2`).
- **Purpose:** Atomically creates a manual membership, records verified manual payment (`cash`, `upi_manual`, `bank_transfer`, `card_pos`, `other_manual`), generates receipt number, appends `membership_status_history` + `audit_logs`, and notifies customer.
- **Request:**
  ```json
  {
    "customer_id": "uuid",
    "plan_id": "uuid",
    "starts_at": "ISO-8601",
    "payment_method": "cash | upi_manual | bank_transfer | card_pos | other_manual",
    "amount_minor": 299900,
    "external_reference": "string | null",
    "notes": "string | null",
    "idempotency_key": "string"
  }
  ```

#### `POST /membership-renew`
- **Auth:** Authorized admin (`aal2`) for manual renewal (online renewal uses `payment-create-order` with `renewed_from_membership_id`).
- **Purpose:** Creates renewal membership linked via `renewed_from_membership_id`, records payment, logs history & audit trail (`OD-02`).

#### `payment-refund` *(NOT IMPLEMENTED — NO Refund Policy `OD-03`)*
- Per finalized **`OD-03`**, no refund endpoint is exposed for memberships.

#### `POST /membership-expiry-job` *(Scheduled / Service-Only)*
- **Auth:** Internal cron secret / service verification.
- **Purpose:** Transitions active memberships with `ends_at <= now()` to `expired` (respecting grace period if defined in `OD-02`), appends `membership_status_history`, and queues expiry/reminder notifications.

---

### 3.2 Private Media Pipeline

#### `POST /media-create-upload-url`
- **Auth:** Authenticated `customer` (for `food-gallery-private`), any user (for own `avatars-private`), authorized admin (for `content-media-private`).
- **Food Gallery Rules (`OD-09`):** Enforces max **5 photos/customer/day** (serialized with row lock), max **8 MB** (`8,388,608` bytes), and allowlist MIME (`image/jpeg`, `image/png`, `image/webp` only). Zero public URLs.
- **Request:**
  ```json
  {
    "bucket": "food-gallery-private",
    "meal_type": "lunch",
    "caption": "optional string",
    "declared_mime_type": "image/jpeg",
    "declared_size_bytes": 1450200
  }
  ```
- **Response (201):** Returns `entry_id`, `storage_path`, short-lived `upload_url`, and `expires_at` (120s).

#### `POST /media-finalize-upload`
- **Auth:** Same owner who created the pending entry.
- **Purpose:** Reads uploaded object from private storage, checks real size `<= 8 MB`, validates **magic bytes** (JPEG/PNG/WebP — rejects SVG/HTML/executables), computes `sha256_checksum`, sets `upload_status = 'validated'` and `expires_at = now() + 90 days` (or immediately deletes object & marks `rejected`).

#### `POST /media-create-view-url`
- **Auth:** Owning customer; OR actively assigned coach (`OD-04`). **`branch_admin`, `org_admin`, and `org_owner` are strictly denied (HTTP 403; `OD-09`).**
- **Purpose:** Verifies authorization, writes `security` audit entry for cross-user coach view, and returns short-lived signed read URL (`120s` TTL).

#### `POST /media-delete-food-photo`
- **Auth:** Owning customer only.
- **Purpose:** Deletes binary object from `food-gallery-private` immediately, marks `upload_status = 'deleted'`, `deleted_at = now()`, `deletion_reason = 'customer_deleted'`, clears `storage_path`.

#### `POST /food-gallery-retention-job` *(Scheduled / Cron-Only)*
- **Auth:** `CRON_SHARED_SECRET` (constant-time compare).
- **Purpose:** Purges binary objects for entries past `expires_at` (**90-day retention**) and abandoned `pending_upload` objects older than 24h; marks DB rows `deleted` (`deletion_reason = 'retention_90d'`).

#### `POST /event-create-order` *(Paid Events — `OD-11`, `OD-01`)*
- **Auth:** Authenticated `customer` (self) — checks `profiles.status = 'active'`, branch eligibility, event open & capacity available, no duplicate registration.
- **Purpose:** Creates `event_registrations` (`status = 'pending_payment'`), `payment_orders` (`purpose = 'event_registration'`, authoritative server fee + configurable GST snapshot), and a Razorpay INR order. **Never** confirms registration or assigns a bib number on the client callback — confirmation & atomic bib assignment happen exclusively inside `payment-webhook` / `payment-reconcile`.

#### `POST /session-waitlist-job` *(Scheduled / Cron-Only — `OD-12`)*
- **Auth:** `CRON_SHARED_SECRET` (constant-time compare).
- **Purpose:** Expires `session_bookings` where `status = 'offered'` AND `offer_expires_at <= now()` (`offer_expired`), promotes the next eligible FIFO `waitlisted` member (revalidating active membership + <3 upcoming confirmed bookings), sets `offer_expires_at = now() + 2 hours`, queues notification, and writes `audit_logs`.

#### `POST /wellness-sync` *(Offline Queue Sync — `OD-15`)*
- **Auth:** Authenticated `customer` (self only, **online**).
- **Purpose:** Accepts batched client-UUID-keyed hydration, activity, sleep/check-in/reflection, habit, and habit-completion mutations; applies explicit conflict-resolution rules and enforces the 7-day edit window; returns per-item `synced` / `duplicate_ignored` / `failed` (`WINDOW_EXPIRED` | `VALIDATION_ERROR`) status with server `synced_at`.

---

### 3.3 Administration, Transfers & Account Lifecycle

#### `POST /admin-invite-user`
- **Auth:** `branch_admin` (own branch, `customer`/`coach` only per `OD-06` & `OD-07`), `org_admin` (any branch, `customer`/`coach`/`branch_admin`), `org_owner` (all roles), all `aal2`.
- **Purpose:** Creates an invite record in `user_invitations`, invites Auth user via `auth.admin.inviteUserByEmail()` (since public signup is disabled), creates `profiles` (`status = 'invited'`) + `user_role_assignments` (`is_active = true` or activated upon invite acceptance — see `M1_IMPLEMENTATION_PLAN.md`), and writes `audit_logs`.

#### `POST /admin-revoke-invite`
- **Auth:** Same hierarchy as `admin-invite-user`, all `aal2`.
- **Purpose:** Marks a pending `user_invitations` row as `revoked`, disables/cleans unaccepted Auth invite identity, revokes unaccepted role assignment, and writes `audit_logs`.

#### `POST /admin-manage-role`
- **Auth:** `branch_admin` (own branch, `customer`/`coach` suspend/reactivate only), `org_admin` (+ `branch_admin`), `org_owner` (all roles, last-owner protected), all `aal2`.
- **Purpose:** Grants or revokes `user_role_assignments` (never allowed via direct client writes) and writes `audit_logs`.

#### `POST /coach-assignment-manage`
- **Auth:** `branch_admin` (own branch, `aal2` — `OD-04`, `OD-06`), `org_admin` / `org_owner` (`aal2`).
- **Purpose:** Assigns or reassigns a customer to a coach **within the same `(organization_id, branch_id)`**, deactivates previous assignment if reassigning, and writes `audit_logs`.

#### `POST /branch-transfer-process` *(Multi-Step Workflow — `OD-05`)*
- **Auth:** Customer / source `branch_admin` (`request`); source `branch_admin` (`source_review`); destination `branch_admin` (`destination_accept`); `org_admin` (`final_approve`); `org_owner` (`override`, logged under `ownership`). All admin steps require `aal2`.
- **Execution on `effective_at`:** Atomically updates `profiles.home_branch_id`, updates active `customer` role assignment, ends old `coach_customer_assignments` (preserving history & immediately cutting old coach access), marks `branch_transfers.status = 'completed'`, **never** rewrites historical branch attribution or financial rows, writes `audit_logs`, and queues notification.

#### `POST /rewards-redeem` & `POST /rewards-adjustment` *(OD-10)*
- **`POST /rewards-redeem`:** Authenticated customer atomically locks `profiles`, verifies non-expired available balance ≥ `points_cost` and catalog stock, inserts negative `point_ledger` entry (`redeem`), and creates `reward_redemptions` row. Fulfillment failure triggers `reversal` ledger credit.
- **`POST /rewards-adjustment`:** `branch_admin` (`aal2`) submits request w/ mandatory reason; `org_admin` (`aal2`) approves within configurable org limit; `org_owner` (`aal2`) approves exceptional requests (`ownership` audit).

#### `POST /rewards-expiry-job` *(Scheduled / Cron-Only — `OD-10`)*
- **Auth:** `CRON_SHARED_SECRET`. Expires unredeemed positive earn lots older than **12 months** via idempotent `expire` ledger debits (never deletes/edits history).

#### `POST /account-deletion-request`
- **Auth:** Authenticated user (self).
- **Purpose:** Creates `account_deletion_requests` row, sets `profiles.status = 'pending_deletion'`, records audit event, schedules grace period per `OD-14`.

#### `POST /account-deletion-execute` *(Privacy Ops / Scheduled)*
- **Auth:** `org_owner` / `org_admin` (`aal2`) or scheduled system job after grace window.
- **Purpose:** Purges private storage objects, removes/anonymizes personal data per `OD-14`, retains anonymized financial/audit ledger records, disables/deletes `auth.users`, logs anonymized completion record.

#### `POST /notifications-schedule-job` *(Scheduled / Cron-Only — `OD-13`)*
- **Auth:** `CRON_SHARED_SECRET`. Generates deduplicated (`dedupe_key`) scheduled reminders: sessions (`24h`/`2h`), events (`24h`), membership expiry (`7d`/`3d`/`0d`), and challenge deadlines (`24h`). Respects user preferences & quiet hours (`21:00–08:00` local default).

#### `POST /notifications-dispatch` *(Internal / Scheduled + Admin Broadcast)*
- **Auth:** Cron/internal secret for queue processing; `branch_admin`+ (`aal2`) for targeted branch/org broadcasts.
- **Purpose:** Resolves active FCM `device_tokens` respecting `notification_preferences` & quiet hours (`critical_security` bypasses quiet hours), sends via FCM HTTP v1 API with generic privacy-safe lock-screen copy, logs `notification_deliveries`, retries transient failures with backoff, and deactivates invalid/expired tokens. *(SMS/WhatsApp/email deferred behind adapter interface.)*

### 3.8 M6 Compliance, Deletion & Analytics Exports *(Planned — pending approval of [M6_IMPLEMENTATION_PLAN.md](M6_IMPLEMENTATION_PLAN.md))*
- `POST /account-deletion-request` — Customer (`authenticated`): immediate deactivation, session revocation, activity freeze, 7-day verification SLA.
- `POST /account-deletion-review` — `org_admin`/`org_owner` (`aal2`): verify request & record legal hold(s) if statutorily required.
- `POST /account-deletion-execute` — Cron/internal or `org_owner` (`aal2`): ≤30-day PII purge/anonymization, storage purge, minimum statutory record decoupling.
- `POST /retention-purge-job` — Cron-only (`CRON_SHARED_SECRET`): enforces configurable `data_retention_policies` per category (never touching legally held records).
- `POST /data-export-create` — `customer` (self only), `branch_admin` (own-branch CSV), `org_admin`/`org_owner` (org CSV/PDF); `coach` denied bulk export. Server-side generation to `exports-private`, 15-min signed URL, audited in `audit_logs` & `data_export_jobs`.
- `GET /data-export-download` — Verifies caller ownership/scope & TTL, returns short-lived signed URL for `exports-private`.

---

## 4. Direct PostgREST Resource Patterns

Clients query tables/views directly with RLS enforcement (examples):
- `GET /rest/v1/profiles?id=eq.<uid>` — Own profile.
- `GET /rest/v1/branches?status=eq.active&select=id,code,name,city,timezone` — Branch list.
- `GET /rest/v1/membership_plans?is_active=eq.true` — Org + branch plans.
- `GET /rest/v1/memberships?customer_id=eq.<uid>&order=created_at.desc` — Customer membership history.
- `GET /rest/v1/daily_wellness_logs?customer_id=eq.<uid>&log_date=gte.<start>&log_date=lte.<end>` — Wellness timeline.
- `POST /rest/v1/daily_wellness_logs` / `PATCH` — Customer daily wellness entry (`OD-08`).
- `GET /rest/v1/food_gallery_entries?customer_id=eq.<uid>&upload_status=eq.validated` — Metadata only (image bytes fetched via `/media-create-view-url`).
- `GET /rest/v1/coach_feedback?customer_id=eq.<uid>` / `POST` (assigned coach only).
- `GET /rest/v1/club_sessions?status=eq.published` — Branch sessions.
- `GET /rest/v1/events?status=eq.published` — Org-wide + branch events.
- `GET /rest/v1/exercise_library_items?status=eq.published` — Library catalog.
- `GET /rest/v1/healthy_recipes?status=eq.published` — Recipe catalog.
- `GET /rest/v1/point_ledger?customer_id=eq.<uid>` & `GET /rest/v1/customer_point_balances`.
- `GET /rest/v1/notifications?recipient_id=eq.<uid>&order=created_at.desc`.

---

## 5. Related Documents

- [ARCHITECTURE.md](ARCHITECTURE.md)
- [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md)
- [PERMISSIONS.md](PERMISSIONS.md)
- [SECURITY.md](SECURITY.md)
