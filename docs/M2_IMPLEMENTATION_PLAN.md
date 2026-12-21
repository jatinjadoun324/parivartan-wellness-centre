# Milestone M2 — Finalized Memberships & Payments Architecture Plan

> **Status:** Finalized for Review — **NO M2 code, migrations, or Edge Functions have been implemented yet.**  
> **Target Branch (once approved):** `feature/m2-memberships-payments` (branched from `development`)  
> **Resolved Decisions:**
> - `OD-01`: **Razorpay** (domestic Indian release), **INR (`₹`)** only (minor units / paise `BIGINT`), UPI/cards/merchant-enabled methods, no international payments, manual offline recording, **provider-agnostic adapter**, **configurable GST & invoice settings** (never hardcode a GST rate; CA & owner sign-off required before enabling live GST).
> - `OD-02`: **3-calendar-day grace period** (limited access, **no new session bookings**), admin-approved **freeze ≤ 30 days/term** extending `ends_at`, **immediate prorated upgrades**, **scheduled downgrades** on next renewal, **optional auto-renewal** with explicit customer authorization, **failed renewals enter grace**, manual backdating (**≤ 7 days by `branch_admin` w/ mandatory reason; > 7 days requires `org_owner` approval**), all lifecycle changes audited.
> - `OD-03`: **Strict NO-Refund Policy** — zero refund request/approval/execution workflows, endpoints, or UI.

---

## 1. Updated Membership Lifecycle State Diagram

```mermaid
stateDiagram-v2
    [*] --> pending_payment: Online checkout initiated<br/>(payment-create-order)
    [*] --> active: Manual admin membership<br/>(backdate <=7d Branch Admin w/ reason;<br/>>7d requires Org Owner approval)

    pending_payment --> active: Verified Razorpay webhook<br/>or reconciliation confirms capture
    pending_payment --> cancelled: Checkout abandoned / order TTL expired

    active --> frozen: Admin approves freeze request<br/>(total frozen_days_used <= 30/term)
    frozen --> active: Freeze ends (early or scheduled)<br/>ends_at extended by approved days

    active --> active: Immediate upgrade<br/>(prorated payment verified)
    active --> active: Renewal captured<br/>(or scheduled downgrade applied)

    active --> grace: ends_at passed OR<br/>auto-renewal / renewal payment failed<br/>(grace_ends_at = ends_at + 3 calendar days)

    grace --> active: Renewal payment verified<br/>(online or manual offline)
    grace --> expired: grace_ends_at elapsed<br/>without verified payment

    expired --> active: New membership / renewal purchased
    active --> cancelled: Explicit admin cancellation<br/>(NO refund issued — OD-03)
    grace --> cancelled: Explicit admin cancellation<br/>(NO refund issued — OD-03)
```

### Lifecycle Rules Enforced in Backend (`PostgreSQL` + `Edge Functions`)
- **During `grace` (3 calendar days post-`ends_at`):** Customer retains limited read access (profile, wellness history, recipes/exercise library, renewal CTA), **new club session bookings are blocked** via `app_private.can_book_session(customer_id)` returning `false` unless `status = 'active'`.
- **Freeze (`frozen`):** Requires admin approval (`branch_admin` own branch, `org_admin`, or `org_owner`). DB constraint + RPC enforce `frozen_days_used + approved_days <= 30` per membership term. Ending/approving a freeze atomically extends `ends_at` by the exact approved duration (or actual elapsed duration on early unfreeze).
- **No Refunds (`OD-03`):** Cancelled or expired memberships never trigger refund flows or revert `payments` ledger entries. Every transition appends to `membership_status_history` AND `audit_logs`.

---

## 2. Payment Workflows

### 2.1 Online New Membership Purchase (Razorpay, INR Domestic Only)
1. Mobile client calls `POST /payment-create-order` with `{ plan_id, idempotency_key, purpose: 'new_membership' }`.
   - **Never accepts `amount`, `tax`, `currency`, `branch_id`, or `status` from client.**
2. Server looks up `membership_plans` + `organization_tax_settings`:
   - Verifies `currency = 'INR'`, plan active & online-purchasable, branch eligible.
   - Computes `subtotal_minor`, `tax_minor` (**`0` unless `gst_enabled = true` AND `ca_verified_at IS NOT NULL`**), `amount_minor = subtotal_minor + tax_minor`.
3. Server creates `memberships` (`status = 'pending_payment'`) + `payment_orders` (`status = 'created'`, `idempotency_key` unique) + Razorpay Order (`currency: 'INR'`, domestic merchant methods only).
4. Client opens Razorpay Checkout using returned `provider_order_id` & public Key ID (**no Key Secret on client**).
5. **Client callback NEVER activates membership.** It only navigates to a "Confirming payment…" state that polls `memberships`/`payment_orders` (and may invoke rate-limited `POST /payment-reconcile`).
6. Razorpay calls `POST /payment-webhook` → server verifies HMAC-SHA256 signature on raw body, records idempotent event, checks amount/currency/order match, and atomically:
   - inserts immutable `payments` row (with sequential `receipt_number` and optional `invoice_number` if GST configured),
   - marks `payment_orders.status = 'paid'`,
   - transitions `memberships.status = 'active'`,
   - appends `membership_status_history` + `audit_logs`.

### 2.2 Immediate Upgrade with Proration
1. Client calls `POST /payment-create-order` with `{ plan_id: target_plan_id, source_membership_id, purpose: 'upgrade_proration', idempotency_key }`.
2. Server validates `target_plan.tier_rank > current_plan.tier_rank` and `current_membership.status = 'active'`.
3. Server calculates deterministic **integer minor-unit proration**:
   ```text
   remaining_days   = max(0, ceil((current.ends_at - now()) / 1 day))
   daily_old_minor  = floor(current.price_minor_snapshot / current_plan.duration_days)
   credit_minor     = min(current.price_minor_snapshot, daily_old_minor * remaining_days)
   daily_new_minor  = floor(target_plan.price_minor / target_plan.duration_days)
   new_cost_minor   = daily_new_minor * remaining_days
   subtotal_minor   = max(0, new_cost_minor - credit_minor)
   ```
   *(If `subtotal_minor = 0`, upgrade applies immediately via server transaction without gateway order; otherwise creates Razorpay order for `subtotal_minor + configurable_tax_minor` and upgrades membership atomically **only upon verified capture**.)*

### 2.3 Scheduled Downgrade
1. Customer (or admin) calls `POST /membership-schedule-downgrade` with `{ membership_id, target_plan_id }`.
2. Server validates `target_plan.tier_rank < current_plan.tier_rank`.
3. Current membership stays `active` unchanged until `ends_at`.
4. Server sets `scheduled_plan_id = target_plan_id`, `scheduled_change_at = ends_at`, logs `membership_status_history` + `audit_logs`. No refund or proration credit issued (`OD-03`).

### 2.4 Optional Auto-Renewal & Failed Renewal Handling
- Disabled by default (`auto_renew_enabled = false`).
- Customer explicitly opts in via `POST /membership-auto-renew` (captures `auto_renew_authorized_at`, versioned consent reference, and Razorpay recurring mandate/subscription ID via adapter).
- Customer can revoke authorization anytime (`auto_renew_enabled = false` + cancels future gateway mandate).
- On `subscription.charged` / `payment.captured` webhook: creates renewal membership/extends term, writes `payments` ledger row, resets grace state.
- On **`payment.failed` / renewal failure webhook**: transitions membership to **`grace`** (`grace_ends_at = ends_at + interval '3 days'`), logs `membership_status_history` + `audit_logs`, blocks new session bookings. If unpaid when `grace_ends_at` elapses, `membership-expiry-job` transitions `grace` → `expired`.

### 2.5 Manual / Offline Membership Creation & Backdating Rules
- Called via `POST /membership-create-manual` by `branch_admin` (`aal2`, own branch), `org_admin` (`aal2`), or `org_owner` (`aal2`).
- Supports `cash`, `upi_manual`, `bank_transfer`, `card_pos`, `other_manual` with optional `external_reference`.
- **Backdating enforcement (server-side + DB CHECK):**
  - `backdated_days = max(0, current_branch_date - starts_at_branch_date)`
  - `backdated_days == 0`: allowed for authorized admins.
  - `1 <= backdated_days <= 7`: allowed for `branch_admin` / `org_admin` / `org_owner` **with mandatory non-empty `backdate_reason`**.
  - `backdated_days > 7`: **rejected for `branch_admin` / `org_admin` (`403 FORBIDDEN`)** — requires **`org_owner` (`aal2`)** approval/execution, logged with `log_category = 'ownership'`.

### 2.6 Configurable GST & Invoicing (`OD-01`)
- `organization_tax_settings` defaults to **`gst_enabled = false`**, **`gst_rate_bps = 0`**, **`ca_verified_at = NULL`**.
- **Rule:** Never hardcode a GST rate (e.g., never assume 18%). If `gst_enabled = false` or `ca_verified_at IS NULL`, server sets `tax_minor = 0`, `document_type = 'payment_receipt'`, and issues a sequential **Payment Receipt** (`receipt_number`).
- Once the business owner & CA verify GSTIN, SAC code, applicable rate (`gst_rate_bps`), inclusive/exclusive mode, and place-of-supply rules (`CGST+SGST` vs `IGST`), `org_owner` updates `organization_tax_settings` via Edge Function (`ownership` audit), enabling **`tax_invoice`** numbering (`invoice_number`) and tax breakdown snapshots on future payments only (never retroactively alters past ledger rows!).

---

## 3. Database Schema & Migration Sequence

Continuing from M1 (`20261220000800`):

| Order | Migration File | Objects & Key Constraints |
|---|---|---|
| **1** | `20261221000900_m2_enums_and_tax_settings.sql` | Enums: `membership_source`, `membership_status` (`pending_payment`, `active`, `grace`, `frozen`, `expired`, `cancelled`), `membership_freeze_status`, `payment_order_purpose`, `payment_order_status`, `payment_method`, `payment_status` (`captured`, `failed`), `webhook_processing_status`, `tax_document_type`. Tables: `organization_tax_settings` (`gst_enabled DEFAULT false`, `gst_rate_bps DEFAULT 0 CHECK (0..2800)`), `invoice_sequences` (per-org/year sequential counter). |
| **2** | `20261221001000_m2_plans_and_memberships.sql` | `membership_plans` (`currency = 'INR'`, `price_minor BIGINT >= 0`, `tier_rank`), `memberships` (snapshots, `grace_ends_at`, `frozen_days_used CHECK (0..30)`, `scheduled_plan_id`, `auto_renew_*`, `backdated_days`, `backdate_reason`, `backdate_approved_by`, renewal/upgrade lineage FKs), `membership_freeze_requests` (DB constraint + cumulative ≤ 30d trigger), `membership_status_history` (append-only `prevent_mutation()` trigger). |
| **3** | `20261221001100_m2_payments_and_webhooks.sql` | `payment_orders` (`idempotency_key UNIQUE`, `provider DEFAULT 'razorpay'`, `provider_order_id UNIQUE`, `subtotal_minor`, `tax_minor`, `amount_minor`, `CHECK (amount_minor = subtotal_minor + tax_minor)`), `payments` (append-only ledger, `receipt_number UNIQUE`, `invoice_number UNIQUE`, `provider_payment_id UNIQUE`, `tax_breakdown_jsonb`, `receipt_storage_path`), `payment_webhook_events` (append-only inbox, `UNIQUE (provider, provider_event_id)`). **No `refunds` workflow enabled (`OD-03`).** |
| **4** | `20261221001200_m2_rls_and_helpers.sql` | `app_private.can_book_session(customer_id)` (returns `true` only if `status = 'active'`; returns `false` for `grace`/`frozen`/`expired`/`cancelled`), RLS policies across all M2 tables (`payment_webhook_events`: zero client access; `organization_tax_settings`: `org_owner`-only write; `branch_admin`: own branch only; `coach`: status/grace/frozen view only for assigned customers — **no billing/payment amounts**!). |
| **5** | `20261221001300_m2_payment_and_lifecycle_rpcs.sql` | `service_role`-only atomic RPCs: `fn_settle_verified_payment(...)`, `fn_create_manual_membership(...)` (enforces 7-day backdating rule + reason), `fn_approve_membership_freeze(...)` (enforces ≤ 30 days/term + extends `ends_at`), `fn_end_membership_freeze(...)`, `fn_run_membership_expiry_sweep(...)` (`active` → `grace` → `expired`), `fn_next_document_number(...)` (gap-safe sequential receipt/invoice numbering). |
| **6** | `20261221001400_m2_storage_receipts_bucket.sql` | Create **private** `receipts-private` storage bucket (`public = false`) + strict storage RLS mirroring `payments` access. |

---

## 4. Razorpay Webhook Verification & Idempotency Strategy

```text
POST /payment-webhook (no user JWT — server-to-server only)
  │
  ├─ 1. Read EXACT raw request body bytes (`await req.text()`).
  ├─ 2. Read header `x-razorpay-signature` and `x-razorpay-event-id`.
  ├─ 3. Verify HMAC-SHA256(rawBody, RAZORPAY_WEBHOOK_SECRET) using
  │     constant-time byte comparison (`timingSafeEqual`).
  │     └─ If missing/invalid: INSERT payment_webhook_events
  │        (signature_valid=false, processing_status='invalid_signature'),
  │        write `security` audit log, return HTTP 400.
  ├─ 4. INSERT into payment_webhook_events (UNIQUE (provider, provider_event_id)).
  │     └─ If duplicate (23505): return HTTP 200 `{ status: "ignored_duplicate" }`
  │        immediately without side effects!
  ├─ 5. Handle event type:
  │     • `payment.captured` / `order.paid` / `subscription.charged`:
  │       - Lookup `payment_orders` by `provider_order_id`.
  │       - Verify `currency === 'INR'` AND `amount_minor === payload.amount`.
  │       - If mismatch: mark webhook `failed`, write `security` audit log,
  │         DO NOT activate membership, return HTTP 200 (to halt retries) + alert ops.
  │       - Execute atomic RPC `fn_settle_verified_payment(...)`:
  │         (guards `provider_payment_id UNIQUE` to prevent double ledger rows!)
  │     • `payment.failed` / `subscription.halted`:
  │       - Update `payment_orders.status = 'failed'` (sanitized reason).
  │       - If renewal / auto-renewal on an ending membership, transition to
  │         `grace` (`grace_ends_at = ends_at + interval '3 days'`).
  └─ 6. Return HTTP 200. (Stale `pending` orders are recovered by daily `payment-reconcile`.)
```

**Provider-Agnostic Adapter (`supabase/functions/_shared/payment-gateway/`):**
- `interface.ts` — `PaymentGatewayAdapter`
- `razorpay.ts` — Razorpay Orders API, HMAC-SHA256 webhook verify, payment fetch, recurring mandate cancel (domestic INR only)
- `mock.ts` — Deterministic test adapter for automated CI & local development (zero live API keys)

**Zero Hardcoded Secrets:** `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, and `RAZORPAY_WEBHOOK_SECRET` stay strictly in Supabase Edge Function secrets vault. Only the public `key_id` returned per checkout order is exposed to the client.

---

## 5. Comprehensive M2 Test Strategy

### 5.1 Edge Function & Adapter Unit Tests (Deno)
- Valid Razorpay HMAC-SHA256 signature accepted; tampered body / wrong secret / missing header rejected (`invalid_signature`).
- Constant-time signature verification test.
- Duplicate `provider_event_id` replay returns `ignored_duplicate` (zero double payment / double activation).
- Amount mismatch (`payload.amount !== order.amount_minor`) or non-INR currency rejected without activating membership.
- Proration math tests (upgrade mid-term, day-1 upgrade, last-day upgrade, `subtotal_minor >= 0`, integer paise rounding).
- Configurable GST math tests (`gst_enabled = false` → `tax_minor = 0`, `payment_receipt`; `gst_enabled = true` without `ca_verified_at` → `tax_minor = 0`; `gst_enabled = true` + `ca_verified_at` set → exact integer basis-points calculation, `tax_invoice`).
- Backdating policy tests (`branch_admin`: 0d OK, 7d w/ reason OK, 7d w/o reason rejected, 8d rejected; `org_owner`: 8d+ w/ reason OK).
- Verify NO refund endpoint exists (`OD-03`).

### 5.2 pgTAP Database Tests (`supabase/tests/0005_m2_memberships_payments.test.sql`)
- `anon` & `authenticated` cannot read/write `payment_webhook_events` or call `fn_settle_verified_payment`.
- `payments` & `membership_status_history` reject `UPDATE`/`DELETE` (append-only).
- Duplicate `provider_payment_id` fails with unique violation (`23505`).
- `branch_admin` A sees only Branch A memberships/payments; receives `0` rows for Branch B.
- `coach` A1 sees assigned Customer A1 membership status (`active`/`grace`/`frozen`) via minimal view — **zero access to `payments` / amounts / invoices**; `0` rows for unassigned Customer A2.
- `organization_tax_settings` blocks `branch_admin` / `org_admin` updates (`org_owner` + `aal2` only).
- **Grace period & expiry sweep:**
  - `active` membership with `ends_at < now()` moves to `grace` (`grace_ends_at = ends_at + 3 days`).
  - `app_private.can_book_session(customer_id)` returns `true` for `active`, **`false` for `grace`**, `false` for `frozen`, `false` for `expired`.
  - `grace` membership with `grace_ends_at < now()` moves to `expired`.
  - Failed renewal moves membership to `grace` and logs `membership_status_history` + `audit_logs`.
- **Freeze rules:**
  - Approving 20 days + 10 days succeeds (`frozen_days_used = 30`, `ends_at` extended by 30 days).
  - Approving 1 more day (31 total) raises check violation (`23514`).
- **Backdating constraint:**
  - `branch_admin` backdating 7 days with reason succeeds.
  - `branch_admin` backdating 8 days fails (`42501` / `23514`).
  - `org_owner` backdating 15 days with reason succeeds and writes `ownership` audit log.
- **Sequential document numbering:** concurrent/repeated calls produce unique monotonic `receipt_number` values.

### 5.3 Web & Mobile Tests
- **Web (`apps/web`):** Vitest tests for tax settings form (disabled unless `org_owner`), manual membership form (requires backdate reason when date is in past; caps `branch_admin` at 7 days), freeze modal (shows remaining days out of 30), and zero refund UI.
- **Mobile (`apps/mobile`):** Flutter unit & widget tests for membership status badge (`active`, `grace` warning + booking-disabled banner, `frozen`, `expired`), optional auto-renew consent toggle (unchecked by default), and checkout return screen that polls server status instead of activating locally.

---

## 6. Staged M2 Execution Order (Upon Approval)

1. **M2.1** — Migrations `0009`–`0014`, synthetic M2 seed fixtures, `0005_m2_memberships_payments.test.sql`, verify via `supabase db reset && supabase test db`.
2. **M2.2** — Payment gateway adapter (`interface.ts`, `razorpay.ts`, `mock.ts`), GST/proration helpers, Edge Functions (`payment-create-order`, `payment-webhook`, `payment-reconcile`, `membership-create-manual`, `membership-freeze-manage`, `membership-schedule-downgrade`, `membership-auto-renew`, `membership-expiry-job`), Deno unit tests, CI update.
3. **M2.3** — `apps/web` regenerated types + Plans, Memberships (manual + freeze + backdating), Payments/Receipts, and Owner Tax/GST Settings pages + Vitest tests.
4. **M2.4** — `apps/mobile` Membership status/grace/history, Plans & Razorpay checkout flow (server-verified polling), Upgrade/Downgrade, optional Auto-Renew opt-in, Receipts view + Flutter tests.
5. **M2.5** — Full local + CI green, PR `feature/m2-memberships-payments` → `development`.

---

> **Approved Decisions Locked In:** `refunds` table **omitted completely** (`OD-03` NO Refund Policy), and `branch_admin` **is permitted to create/update branch-specific plans** (`branch_id = own branch`) while org-wide plans (`branch_id IS NULL`) remain `org_admin`/`org_owner` only.
