# Milestone M5 — Branch Transfers, Rewards Ledger & FCM Notifications Plan

> **Status:** Finalized for Implementation Approval — **`OD-05` Option 1 confirmed (`allows_cross_branch_booking BOOLEAN NOT NULL DEFAULT false`)**. **NO M5 code, migrations, or Edge Functions have been implemented yet.**  
> **Target Branch (once approved):** `feature/m5-transfers-rewards-notifications` (branched from `development`)  
> **Resolved Decisions:**
> - `OD-05`: Multi-step branch transfers (customer / source `branch_admin` → source review → destination accept → `org_admin` final approval; `org_owner` override w/ audit), historical records & financial attribution never rewritten, old coach assignment ended on `effective_at`, destination branch assigns new coach, home-branch booking default. *(**Explicit dependency flagged below** before implementing cross-branch booking.)*
> - `OD-10`: Configurable append-only points ledger (`5` check-in, `5` habits, `15` session, `10` lesson, `25` challenge, `20` event, `50` marathon), max **30 pts/day** routine cap, **12-month expiry**, zero points for food photos/weight loss/calories/measurements/extreme exercise, configurable rewards catalog, atomic non-negative redemption + reversal if unfulfilled, non-transferable & non-cash, BA → OA (within limit) → OO (exceptional) manual adjustments.
> - `OD-13`: **FCM push + persistent in-app notification centre** (SMS/WhatsApp/email deferred behind adapter seam), reminder schedules (`24h`/`2h` sessions, `24h` events/challenges, `7d`/`3d`/`0d` expiry, immediate waitlist/coach feedback/reward), customizable **21:00–08:00** quiet hours, `critical_security` priority bypass, deduplication keys, transparent push permission prompt.

---

## Cross-Branch Membership Scope (`OD-05`) — **RESOLVED (Option 1 Confirmed)**

> **Confirmed Decision (2026-12-25):** **Option 1 — Explicit Per-Plan Flag.**
> - Add `allows_cross_branch_booking BOOLEAN NOT NULL DEFAULT false` to `public.membership_plans`.
> - Only `org_admin`/`org_owner` (`aal2`) may set `allows_cross_branch_booking = true`.
> - Home-branch booking remains the default; branch transfers never automatically grant cross-branch access.

---

## 1. Branch Transfer State Diagram & Approval Workflow (`OD-05`)

```mermaid
stateDiagram-v2
    [*] --> requested: Customer OR source branch_admin<br/>submits transfer (mandatory reason)

    requested --> source_reviewed: Source branch_admin reviews (aal2)
    source_reviewed --> destination_accepted: Destination branch_admin accepts (aal2)
    destination_accepted --> approved: org_admin approves w/ effective_at (aal2)

    requested --> approved: org_owner exceptional override<br/>(mandatory override_reason; ownership audit)
    source_reviewed --> approved: org_owner exceptional override
    destination_accepted --> approved: org_owner exceptional override

    approved --> completed: Atomic execution when now() >= effective_at<br/>(profiles + customer role + end old coach)

    requested --> rejected: Source / Dest / Org Admin rejects
    source_reviewed --> rejected: Dest / Org Admin rejects
    destination_accepted --> rejected: Org Admin rejects
    requested --> cancelled: Requester withdraws before completion
```

### Atomic Execution Invariants (`branch-transfer-process`)
1. Executes **only** when `status = 'approved'` AND `now() >= effective_at`.
2. Inside one transaction:
   - Updates `profiles.home_branch_id := to_branch_id`.
   - Deactivates old `user_role_assignments` (`role = 'customer'`, `branch_id = from_branch_id`) and inserts/activates `role = 'customer'`, `branch_id = to_branch_id`.
   - Ends any active `coach_customer_assignments` row for `from_branch_id` (`is_active = false`, `unassigned_at = now()`, `unassigned_by = actor`, `reason = 'branch_transfer'`).
   - Sets `branch_transfers.status = 'completed'`, `completed_at = now()`.
   - Writes `audit_logs` (`operational`, or `ownership` if `is_owner_override = true`) and queues in-app/FCM notification to customer + destination `branch_admin` (*"New member transferred — please assign a coach"*).

---

## 2. Historical Data Ownership & Coach Reassignment Rules (`OD-05`)

| Domain / Table | On Transfer Completion | Historical `branch_id` | New Activity After `effective_at` |
|---|---|---|---|
| `profiles` | `home_branch_id` → destination branch | N/A | Scoped to destination |
| `daily_wellness_logs`, `wellness_*` | Preserved intact | **Never rewritten** (`from_branch_id`) | Uses destination `branch_id` |
| `food_gallery_entries`, `coach_feedback` | Preserved under `OD-09` privacy rules (admins still NO access) | **Never rewritten** | Uses destination `branch_id` |
| `memberships`, `payments`, `payment_orders` | Preserved intact; **zero financial rows moved** | **Never rewritten** | New purchases use destination `branch_id` |
| `event_registrations`, `point_ledger`, `reward_redemptions` | Preserved intact | **Never rewritten** | New records use destination `branch_id` |
| `coach_customer_assignments` | Active row for `from_branch_id` **ended** (`is_active = false`); full history kept | Preserved | Destination `branch_admin` assigns new coach |

**Immediate coach access revocation:** Because `app_private.is_assigned_coach(customer_id, branch_id)` checks `cca.is_active = true AND cca.branch_id = branch_id`, the previous coach **immediately loses access** to the customer's profile, wellness logs, Food Gallery photos, and feedback the instant the transfer completes.

---

## 3. Cross-Branch Membership & Booking Authorization Matrix (`OD-05`)

*(Effective **only after** explicit approval of the `allows_cross_branch_booking` dependency flag above; default = home-branch only.)*

| Customer Plan Type | Home Branch Session | Other Branch Session | Branch Transfer Effect |
|---|---|---|---|
| **Branch-specific plan** (`branch_id = home`) | Allowed (active, <3 upcoming) | **Denied** | Transfer does **NOT** grant cross-branch access |
| **Org-wide plan** (`allows_cross_branch_booking = false`) | Allowed (active, <3 upcoming) | **Denied** | Home branch updates to destination; other branches stay denied |
| **Plan with `allows_cross_branch_booking = true`** *(Option 1 confirmed)* | Allowed (active, <3 upcoming) | Allowed if destination branch active, session published, capacity open, & booking rules pass (`OD-12`) | Transfer never expands access automatically |

---

## 4. Rewards Earning Rules & Points Ledger Schema (`OD-10`)

### 4.1 Initial Configurable `reward_rules` Seed
| Action Code | Points | Routine Daily Cap (`30/day`)? | Idempotency Key Format |
|---|---|---|---|
| `wellness_checkin` | **+5** | Yes | `earn:checkin:{customer_id}:{log_date}` |
| `daily_habits_completed` | **+5** | Yes | `earn:habits:{customer_id}:{log_date}` |
| `session_attended` | **+15** | Yes | `earn:session:{booking_id}` |
| `lesson_completed` | **+10** | Yes | `earn:lesson:{customer_id}:{lesson_id}` |
| `challenge_completed` | **+25** | **No** (separate) | `earn:challenge:{customer_id}:{challenge_id}` |
| `event_participated` | **+20** | **No** (separate) | `earn:event:{registration_id}` |
| `marathon_completed` | **+50** | **No** (separate) | `earn:marathon:{registration_id}` |

**Strictly Forbidden (DB trigger / rule allowlist guard — never award points for):**
- Uploading food photographs (`food_gallery`)
- Weight loss, calorie restriction, body measurements, or extreme exercise

### 4.2 New Tables
- `rewards_catalog`: `id`, `organization_id`, `branch_id` (NULL = org-wide), `reward_type` (`merchandise`, `discount_coupon`, `complimentary_session`, `event_benefit`), `title`, `description`, `points_cost CHECK (> 0)`, `stock_quantity` (NULL = unlimited), `is_active`, `created_by`.
- `reward_redemptions`: `id`, `organization_id`, `branch_id`, `customer_id`, `reward_id`, `status` (`requested`, `approved`, `fulfilled`, `cancelled_reversed`), `points_spent CHECK (> 0)`, `ledger_entry_id FK → point_ledger(id)`, `reversal_ledger_entry_id FK NULL`, `notes`, `fulfilled_by`, `fulfilled_at`.
- `point_adjustment_requests`: `id`, `organization_id`, `branch_id`, `customer_id`, `requested_by`, `points_delta CHECK (<> 0)`, `reason NOT NULL`, `status` (`pending`, `approved`, `rejected`), `approved_by`, `decision_notes`, `ledger_entry_id`, `decided_at`.
- Organization config column (or table `organization_reward_settings`): `routine_daily_point_cap INTEGER DEFAULT 30`, `org_admin_max_adjustment INTEGER DEFAULT 500`, `default_expiry_months INTEGER DEFAULT 12`.

---

## 5. Points Expiry, Redemption & Manual Adjustment Workflows (`OD-10`)

```mermaid
stateDiagram-v2
    [*] --> earned_lot: Automated / approved award<br/>(expires_at = now + 12 months;<br/>idempotency_key UNIQUE)
    earned_lot --> redeemed: Atomic rpc_redeem_reward<br/>(locks profiles; checks balance >= cost;<br/>negative 'redeem' ledger row)
    redeemed --> fulfilled: Admin fulfills reward
    redeemed --> cancelled_reversed: Fulfillment fails / cancelled<br/>(positive 'reversal' ledger row returns points)
    earned_lot --> expired: rewards-expiry-job after 12m<br/>(negative 'expire' ledger row for unused remainder)
```

- **Atomic non-negative balance protection:** `fn_redeem_reward` locks `profiles` (`FOR UPDATE`), computes `available_balance = SUM(points_delta)` across active ledger rows (accounting for expired unredeemed lots using FIFO consumption), verifies `available_balance >= reward.points_cost` and `stock_quantity IS NULL OR stock_quantity > 0`, decrements stock, inserts immutable negative `point_ledger` row (`entry_type = 'redeem'`), and inserts `reward_redemptions` (`status = 'requested'`).
- **Non-transferable & non-cash:** Zero peer-to-peer transfer RPCs or cash-out fields exist.
- **Manual adjustment hierarchy:**
  1. `branch_admin` (`aal2`, own branch) submits `point_adjustment_requests` with **mandatory `reason`**.
  2. `org_admin` (`aal2`) may approve when `abs(points_delta) <= org_admin_max_adjustment` → inserts `point_ledger` (`entry_type = 'adjustment'`) + `audit_logs` (`operational`).
  3. Larger / exceptional adjustments require **`org_owner` (`aal2`)** approval → inserts `point_ledger` + `audit_logs` (`ownership`).
- **Never overwrite balance:** Balance is always derived from append-only `point_ledger` (enforced by `prevent_mutation()` trigger).

---

## 6. Notification Event Catalogue & Scheduling Architecture (`OD-13`)

**M5 Channels:** **FCM Push** + **In-App Persistent Notification Centre**.  
*(SMS, WhatsApp Business, and Email stay out of M5 scope behind a pluggable `NotificationChannelAdapter` interface.)*

| Event / Type | Timing | Priority | User Preference Toggle | Respects Quiet Hours? | Lock-Screen Copy Rule |
|---|---|---|---|---|---|
| `session_reminder_24h` / `session_reminder_2h` | 24h & 2h pre-start | `standard` | `session_event_reminders_enabled` | Yes (deferred) | Session title & time only |
| `event_reminder_24h` | 24h pre-start | `standard` | `session_event_reminders_enabled` | Yes (deferred) | Event title & venue only |
| `membership_expiry_7d` / `3d` / `0d` | 7d, 3d, & expiry day | `standard` | Always in-app; push respects reminders | Yes (deferred) | Generic renewal prompt |
| `challenge_deadline_24h` | 24h before deadline | `standard` | `challenge_reward_enabled` | Yes (deferred) | Challenge title only |
| `session_waitlist_offer` | **Immediate** | `standard` (time-sensitive) | `session_event_reminders_enabled` | **No** (2h offer window) | Generic seat-available copy |
| `coach_feedback_received` | **Immediate** | `standard` | `wellness_reminders_enabled` | Yes (deferred) | *"New feedback from your coach"* (NO health/meal details!) |
| `reward_earned` | **Immediate** | `standard` | `challenge_reward_enabled` | Yes (deferred) | Generic points-earned copy |
| `promotional_broadcast` | Admin scheduled | `promotional` | `promotional_enabled` (default `false`) | Yes (deferred) | Brand-approved copy |
| `security_*` (MFA/role/password/deletion/transfer) | **Immediate** | **`critical_security`** | **Cannot disable** | **Bypassed** | Generic security alert |

**Deduplication:** Every generated notification computes a deterministic `dedupe_key` (e.g., `session_24h:{booking_id}`, `expiry_7d:{membership_id}`) with a `UNIQUE` partial index so repeated cron runs never send duplicates.

---

## 7. FCM Token Lifecycle & Retry Strategy (`OD-13`)

1. **Registration:** Mobile app asks OS push permission with a calm, transparent pre-prompt explaining value & noting **in-app notifications remain available if push is declined**. On grant, upserts `device_tokens (user_id, platform, fcm_token, is_active = true, last_seen_at = now())`.
2. **Token refresh:** Updates existing token mapping (deactivating stale token if rotated).
3. **Logout / Account deletion:** Immediately marks `device_tokens.is_active = false` so shared devices never receive prior user's alerts.
4. **Dispatch & Retry (`POST /notifications-dispatch`):**
   - Uses FCM HTTP v1 API with service account stored only in Edge Function secrets vault.
   - `200 OK` → records `notification_deliveries.status = 'sent'`, stores `provider_message_id`.
   - `UNREGISTERED` / `INVALID_ARGUMENT` → marks `device_tokens.is_active = false` (`invalid_token`), stops retrying.
   - Transient `429` / `5xx` / timeout → retries up to **3 attempts** with exponential backoff (`1m → 5m → 15m`), then logs `failed` (in-app row remains readable!).

---

## 8. Quiet-Hour & Preference Enforcement (`OD-13`)

- Defaults: `quiet_hours_enabled = true`, `quiet_hours_start = '21:00'`, `quiet_hours_end = '08:00'` in user's timezone (falling back to home branch timezone, then `Asia/Kolkata`).
- Handles overnight wrap-around ranges (`start > end`, e.g., `21:00 → 08:00`) AND same-day ranges (`13:00 → 15:00`).
- During quiet hours:
  - **In-app row** is always inserted cleanly immediately.
  - **FCM push** for `standard`/`promotional` non-time-sensitive items sets `deferred_until` = next quiet-hour end timestamp and dispatches on the first cron tick after quiet hours end.
  - **`critical_security`** and time-sensitive `session_waitlist_offer` bypass quiet hours immediately.

---

## 9. RLS, Authorization, Duplicate-Event & Concurrency Test Plan

- **pgTAP (`0008_m5_transfers_rewards_notifications.test.sql`):**
  1. Multi-step transfer enforces sequence (`requested → source_reviewed → destination_accepted → approved → completed`); `branch_admin` cannot self-approve final transfer.
  2. `org_owner` override requires `override_reason` and logs `ownership` audit entry.
  3. Transfer completion updates `profiles.home_branch_id`, closes active old coach assignment, **preserves historical `branch_id` on `payments`/`daily_wellness_logs`/`point_ledger`**, and **immediately revokes previous coach's RLS access**.
  4. Routine daily cap stops routine earnings at **30 pts/day**, while event (`+20`) & challenge (`+25`) completions still award cleanly.
  5. Duplicate `idempotency_key` never double-awards points.
  6. Forbidden action codes (`food_photo_upload`, `weight_loss`, `calorie_deficit`, `body_measurement`) are rejected.
  7. Atomic redemption blocks negative balances (`INSUFFICIENT_POINTS`); reversal restores points via offsetting ledger row.
  8. `branch_admin` can request adjustment w/ mandatory reason; cannot approve it directly; `org_admin` capped by `org_admin_max_adjustment`; `org_owner` approves exceptional.
  9. `point_ledger` blocks `UPDATE` / `DELETE` (`prevent_mutation()`).
  10. `notifications` `dedupe_key` blocks duplicate reminders; users can read/update only their own `notification_preferences` & `device_tokens`.
- **Deno unit tests (`m5_transfers_rewards_notifications_test.ts`):**
  - Quiet-hour overnight wrap-around calculation across IST / UTC timezones (`21:00–08:00` default + custom ranges).
  - `critical_security` bypass vs deferred `standard` vs opt-out `promotional`.
  - FCM invalid token deactivation & transient backoff scheduling.
  - Cross-branch eligibility helper respecting `allows_cross_branch_booking` flag.
- **Next.js & Flutter tests:**
  - Transfer approval stepper & coach reassignment prompt.
  - Rewards balance, history, non-negative redemption confirmation, and zero food-photo/weight-loss awards copy.
  - Notification centre, category toggles, quiet-hour pickers, and transparent push permission prompt (in-app intact when push disabled).

---

## 10. Proposed Migration Sequence & Stages *(Starts Only After Approval)*

Continuing from M4 (`20261223002400`):

| Order | Migration File | Contents |
|---|---|---|
| **1** | `20261225002500_m5_enums_and_branch_transfers.sql` | Extend `transfer_status`, add M5 enums (`point_entry_type`, `reward_type`, `redemption_status`, `adjustment_request_status`, `notification_priority`); create `branch_transfers`; add `allows_cross_branch_booking BOOLEAN NOT NULL DEFAULT false` to `membership_plans` (**Option 1 confirmed**) |
| **2** | `20261225002600_m5_rewards_and_ledger.sql` | `organization_reward_settings`, `reward_rules` (seeded w/ approved values), append-only `point_ledger` (`prevent_mutation()`), `rewards_catalog`, `reward_redemptions`, `point_adjustment_requests`, `customer_point_balances` view |
| **3** | `20261225002700_m5_notifications_fcm.sql` | Extend `notifications` (`priority`, `scheduled_for`, `deferred_until`, `dedupe_key UNIQUE`), create `device_tokens`, `notification_preferences`, `notification_deliveries` |
| **4** | `20261225002800_m5_rls_and_policies.sql` | Default-deny RLS across all M5 tables |
| **5** | `20261225002900_m5_rpcs.sql` | Transfer state-machine & execution RPCs, `fn_award_points` (30/day routine cap + dedup + forbidden-action guard), `rpc_redeem_reward`, `fn_reverse_redemption`, `fn_decide_point_adjustment`, `fn_run_point_expiry_sweep` |

- **Stage M5.1:** Migrations + synthetic seed + pgTAP `0008` + typegen
- **Stage M5.2:** Edge Functions (`branch-transfer-process`, `rewards-redeem`, `rewards-adjustment`, `rewards-expiry-job`, `notifications-schedule-job`, `notifications-dispatch`) + Deno tests
- **Stage M5.3:** Web Admin (`apps/web`): `/transfers`, `/rewards`, `/notifications` + Vitest
- **Stage M5.4:** Mobile (`apps/mobile`): branch transfer request screen, rewards balance/catalog/redemption, in-app notification centre + quiet-hours preferences + FCM token lifecycle + Flutter tests
- **Stage M5.5:** Full local + CI verification, PR #5 into `development`, merge
