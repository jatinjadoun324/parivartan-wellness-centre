# PARIVARTAN — Relational Database Schema

> **Status:** Draft v1.0 — Design blueprint prior to writing versioned SQL migrations in `supabase/migrations/`.  
> **Engine:** PostgreSQL (Supabase) with strict Row-Level Security (RLS) enabled on every table.

---

## 1. Design Conventions

- **Primary Keys:** `UUID` via `gen_random_uuid()` (except `profiles.id`, which equals `auth.users.id`).
- **Timestamps:** `TIMESTAMPTZ` stored in UTC (`created_at DEFAULT now()`, `updated_at` maintained by trigger).
- **Money:** Stored strictly as **`BIGINT` minor currency units** (`amount_minor`, e.g., paise/cents) + ISO-4217 `currency CHAR(3)` — never `FLOAT`/`DOUBLE`.
- **Multi-Location Integrity:**
  - `branches` exposes `UNIQUE (organization_id, id)`.
  - Every branch-scoped table holds both `organization_id` and `branch_id` and enforces `FOREIGN KEY (organization_id, branch_id) REFERENCES branches (organization_id, id)`. This makes cross-organization branch references impossible at the database layer.
- **Organization-Wide vs Branch-Specific Records:**
  - Tables supporting both scopes (`membership_plans`, `events`, `exercise_library_items`, `healthy_recipes`, `reward_rules`, `notifications`) use nullable `branch_id` (`NULL` = org-wide, non-`NULL` = branch-specific).
- **Append-Only Ledgers:** `membership_status_history`, `payments`, `payment_webhook_events`, `point_ledger`, and `audit_logs` prohibit `UPDATE`/`DELETE` via revoked grants and a guard trigger (`prevent_mutation()`). Corrections are recorded as offsetting entries (e.g., negative `point_ledger` rows). *(NO `refunds` table per `OD-03`.)*
- **Soft Deletion vs Retention:** Operational/personal tables support lifecycle statuses and `deleted_at` where needed. Financial/audit records are retained per legal obligations (`OD-14`) and anonymized rather than purged during account deletion.
- **Migrations:** Every schema change must be committed as a new numbered SQL file under `supabase/migrations/`. Never edit an already-applied migration.

---

## 2. Entity-Relationship Diagram

```mermaid
erDiagram
    ORGANIZATIONS ||--o{ BRANCHES : "operates"
    ORGANIZATIONS ||--o{ PROFILES : "contains"
    BRANCHES ||--o{ PROFILES : "home branch"
    PROFILES ||--o{ USER_ROLE_ASSIGNMENTS : "has roles"
    BRANCHES ||--o{ USER_ROLE_ASSIGNMENTS : "scopes"
    PROFILES ||--o{ COACH_CUSTOMER_ASSIGNMENTS : "coach / customer"
    PROFILES ||--o{ BRANCH_TRANSFERS : "transfers"

    ORGANIZATIONS ||--o{ MEMBERSHIP_PLANS : "offers"
    BRANCHES ||--o{ MEMBERSHIP_PLANS : "optional branch plan"
    MEMBERSHIP_PLANS ||--o{ MEMBERSHIPS : "instantiates"
    PROFILES ||--o{ MEMBERSHIPS : "holds"
    MEMBERSHIPS ||--o{ MEMBERSHIP_STATUS_HISTORY : "logs transitions"
    MEMBERSHIPS ||--o{ PAYMENT_ORDERS : "checkout intent"
    PAYMENT_ORDERS ||--o| PAYMENTS : "settled by"
    MEMBERSHIPS ||--o{ PAYMENTS : "paid via"

    PROFILES ||--o{ DAILY_WELLNESS_LOGS : "logs"
    PROFILES ||--o{ FOOD_GALLERY_ENTRIES : "uploads private"
    FOOD_GALLERY_ENTRIES ||--o{ COACH_FEEDBACK : "receives"
    DAILY_WELLNESS_LOGS ||--o{ COACH_FEEDBACK : "receives"

    BRANCHES ||--o{ CLUB_SESSIONS : "hosts"
    CLUB_SESSIONS ||--o{ SESSION_BOOKINGS : "booked via"
    PROFILES ||--o{ SESSION_BOOKINGS : "attends"

    ORGANIZATIONS ||--o{ EVENTS : "hosts"
    BRANCHES ||--o{ EVENTS : "optional branch event"
    EVENTS ||--o{ EVENT_REGISTRATIONS : "registers"
    PROFILES ||--o{ EVENT_REGISTRATIONS : "joins"

    REWARD_RULES ||--o{ POINT_LEDGER : "awards"
    PROFILES ||--o{ POINT_LEDGER : "earns/redeems"

    PROFILES ||--o{ NOTIFICATIONS : "receives"
    NOTIFICATIONS ||--o{ NOTIFICATION_DELIVERIES : "delivered via"
    PROFILES ||--o{ DEVICE_TOKENS : "registers"
    ORGANIZATIONS ||--o{ AUDIT_LOGS : "records"
```

---

## 3. PostgreSQL Enums

| Enum Name | Values |
|---|---|
| `app_role` | `'customer'`, `'coach'`, `'branch_admin'`, `'org_admin'`, `'org_owner'` |
| `record_status` | `'active'`, `'inactive'`, `'archived'` |
| `profile_status` | `'invited'`, `'active'`, `'suspended'`, `'pending_deletion'`, `'deleted'` |
| `invitation_status` | `'pending'`, `'accepted'`, `'revoked'`, `'expired'` |
| `transfer_status` | `'requested'`, `'source_reviewed'`, `'destination_accepted'`, `'approved'`, `'completed'`, `'rejected'`, `'cancelled'` |
| `point_entry_type` | `'earn'`, `'redeem'`, `'expire'`, `'adjustment'`, `'reversal'` |
| `reward_type` | `'merchandise'`, `'discount_coupon'`, `'complimentary_session'`, `'event_benefit'` |
| `redemption_status` | `'requested'`, `'approved'`, `'fulfilled'`, `'cancelled_reversed'` |
| `adjustment_request_status` | `'pending'`, `'approved'`, `'rejected'` |
| `notification_priority` | `'standard'`, `'promotional'`, `'critical_security'` |
| `membership_source` | `'manual_admin'`, `'online_purchase'`, `'renewal'`, `'upgrade'` |
| `membership_status` | `'pending_payment'`, `'active'`, `'grace'`, `'frozen'`, `'expired'`, `'cancelled'` |
| `membership_freeze_status` | `'requested'`, `'approved'`, `'active'`, `'ended'`, `'rejected'`, `'cancelled'` |
| `payment_order_purpose` | `'new_membership'`, `'renewal'`, `'upgrade_proration'`, `'auto_renewal'`, `'event_registration'` |
| `payment_order_status` | `'created'`, `'pending'`, `'paid'`, `'failed'`, `'expired'`, `'cancelled'` |
| `payment_method` | `'online_gateway'`, `'cash'`, `'bank_transfer'`, `'upi_manual'`, `'card_pos'`, `'other_manual'` |
| `payment_status` | `'captured'`, `'failed'` |
| `webhook_processing_status` | `'received'`, `'processed'`, `'ignored_duplicate'`, `'failed'`, `'invalid_signature'` |
| `tax_document_type` | `'payment_receipt'`, `'tax_invoice'` |
| `meal_type` | `'breakfast'`, `'lunch'`, `'dinner'`, `'snack'`, `'beverage'`, `'other'` |
| `upload_status` | `'pending_upload'`, `'uploaded'`, `'validated'`, `'rejected'`, `'deleted'` |
| `feedback_type` | `'food_entry'`, `'wellness_log'`, `'general'` |
| `wellness_checkin_status` | `'thriving'`, `'steady'`, `'tired'`, `'stressed'`, `'low_energy'`, `'unwell'` |
| `session_status` | `'draft'`, `'published'`, `'cancelled'`, `'completed'` |
| `booking_status` | `'booked'`, `'waitlisted'`, `'offered'`, `'offer_expired'`, `'cancelled'`, `'attended'`, `'no_show'` |
| `event_type` | `'event'`, `'marathon'`, `'workshop'`, `'other'` |
| `event_status` | `'draft'`, `'published'`, `'cancelled'`, `'completed'` |
| `event_registration_status` | `'pending_payment'`, `'registered'`, `'waitlisted'`, `'cancellation_requested'`, `'cancelled'`, `'checked_in'`, `'completed'` |
| `cancellation_request_status` | `'pending'`, `'approved'`, `'rejected'` |
| `content_status` | `'draft'`, `'published'`, `'archived'` |
| `exercise_category` | `'exercise'`, `'yoga'`, `'mobility'`, `'breathing'`, `'other'` |
| `difficulty_level` | `'beginner'`, `'intermediate'`, `'advanced'` |
| `notification_channel` | `'in_app'`, `'push'` |
| `notification_status` | `'queued'`, `'sent'`, `'failed'`, `'read'` |
| `deletion_request_status` | `'requested'`, `'in_review'`, `'scheduled'`, `'completed'`, `'cancelled'`, `'rejected'` |
| `audit_log_category` | `'operational'`, `'security'`, `'auth'`, `'ownership'`, `'system'` |

---

## 4. Table Specifications

### 4.1 Tenancy, Identity & Access

#### `organizations`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | Single org at launch, future-ready |
| `name` | `TEXT` | NOT NULL | Brand/legal name |
| `slug` | `TEXT` | UNIQUE NOT NULL | URL-safe identifier |
| `status` | `record_status` | NOT NULL DEFAULT `'active'` | |
| `default_currency` | `CHAR(3)` | NOT NULL | Confirmed via `OD-01` |
| `default_timezone` | `TEXT` | NOT NULL | e.g., IANA timezone string |
| `settings_jsonb` | `JSONB` | NOT NULL DEFAULT `'{}'` | Non-secret org config |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL | |

#### `branches`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL FK → `organizations(id)` | |
| `code` | `TEXT` | NOT NULL | Short branch code |
| `name` | `TEXT` | NOT NULL | Display name |
| `address_line1`, `address_line2`, `city`, `state`, `postal_code`, `country_code` | `TEXT` | NULLable except `city`, `country_code` | Physical location |
| `timezone` | `TEXT` | NOT NULL | Branch-local session/log dates |
| `phone` / `email` | `TEXT` | NULLable | Branch contact |
| `status` | `record_status` | NOT NULL DEFAULT `'active'` | |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL | |
| **Constraints:** | `UNIQUE (organization_id, id)` · `UNIQUE (organization_id, code)` | | Enables composite FKs |

#### `profiles`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK FK → `auth.users(id)` | Mirrors Supabase Auth user |
| `organization_id` | `UUID` | NOT NULL FK → `organizations(id)` | |
| `home_branch_id` | `UUID` | NULLable | Composite FK `(organization_id, home_branch_id)` → `branches` (NULL allowed for org-wide roles) |
| `full_name` | `TEXT` | NOT NULL | |
| `email` | `TEXT` | NULLable | Synced from Auth; unique per org where NOT NULL |
| `phone` | `TEXT` | NULLable | Format validated (E.164) |
| `avatar_storage_path` | `TEXT` | NULLable | Path in `avatars-private` |
| `preferred_language` | `TEXT` | NOT NULL DEFAULT `'en'` | Localization (`OD-17`) |
| `timezone` | `TEXT` | NULLable | Falls back to branch/org |
| `status` | `profile_status` | NOT NULL DEFAULT `'active'` | |
| `deletion_requested_at` | `TIMESTAMPTZ` | NULLable | Set during deletion flow |
| `deleted_at` | `TIMESTAMPTZ` | NULLable | Anonymization timestamp |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL | |

#### `user_role_assignments`
Single source of truth for RBAC and location scoping. Never read roles from JWT `user_metadata`.
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL FK → `organizations(id)` | |
| `user_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `role` | `app_role` | NOT NULL | |
| `branch_id` | `UUID` | NULLable | Composite FK `(organization_id, branch_id)` → `branches` |
| `is_active` | `BOOLEAN` | NOT NULL DEFAULT `true` | |
| `granted_by` | `UUID` | NULLable FK → `profiles(id)` | NULL for initial bootstrap |
| `granted_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |
| `revoked_by` | `UUID` | NULLable FK → `profiles(id)` | |
| `revoked_at` | `TIMESTAMPTZ` | NULLable | |
| `reason` | `TEXT` | NULLable | Audit note |
| **CHECK Constraint:** | `role IN ('org_owner','org_admin') AND branch_id IS NULL` OR `role IN ('branch_admin','coach','customer') AND branch_id IS NOT NULL` | | Prevents malformed scope |
| **Partial Unique Indexes:** | Unique active `(user_id, organization_id, role)` WHERE `branch_id IS NULL AND is_active`; unique active `(user_id, organization_id, role, branch_id)` WHERE `branch_id IS NOT NULL AND is_active` | | Prevents duplicate grants |

#### `user_invitations` *(Invite-Only Onboarding Audit — `OD-07`)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL FK → `organizations(id)` | |
| `branch_id` | `UUID` | NULLable | Composite FK `(organization_id, branch_id)` → `branches`; required for `branch_admin`/`coach`/`customer`, NULL for `org_admin`/`org_owner` |
| `email` | `TEXT` | NOT NULL | Stored normalized (lowercase trimmed) |
| `full_name` | `TEXT` | NOT NULL | Intended display name |
| `intended_role` | `app_role` | NOT NULL | CHECK matches `branch_id` nullability |
| `status` | `invitation_status` | NOT NULL DEFAULT `'pending'` | |
| `invited_by` | `UUID` | NOT NULL FK → `profiles(id)` | Authorized admin |
| `auth_user_id` | `UUID` | NULLable FK → `auth.users(id)` | Linked when Supabase Auth invite issued |
| `expires_at` | `TIMESTAMPTZ` | NOT NULL | Default 7 days |
| `accepted_at` | `TIMESTAMPTZ` | NULLable | |
| `revoked_by` | `UUID` | NULLable FK → `profiles(id)` | |
| `revoked_at` | `TIMESTAMPTZ` | NULLable | |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL | |
| **Partial Unique Index:** | Unique `(organization_id, lower(email))` WHERE `status = 'pending'` | | Prevents duplicate active invites |

#### `coach_customer_assignments` *(One Active Coach per Customer; Full History Retained)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NOT NULL | Composite FK → `branches` |
| `coach_id` | `UUID` | NOT NULL FK → `profiles(id)` | Must hold active `coach` role for branch |
| `customer_id` | `UUID` | NOT NULL FK → `profiles(id)` | Must hold active `customer` role for branch |
| `is_active` | `BOOLEAN` | NOT NULL DEFAULT `true` | Only one active row allowed per customer |
| `assigned_by` | `UUID` | NOT NULL FK → `profiles(id)` | Admin responsible for assignment |
| `assigned_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |
| `unassigned_at` | `TIMESTAMPTZ` | NULLable | Set when reassigned/unassigned |
| `unassigned_by` | `UUID` | NULLable FK → `profiles(id)` | Admin responsible for reassignment/unassignment |
| `reason` | `TEXT` | NULLable | Optional note for assignment/reassignment |
| **CHECK Constraint:** | `(is_active = true AND unassigned_at IS NULL AND unassigned_by IS NULL) OR (is_active = false AND unassigned_at IS NOT NULL)` | | Enforces clean lifecycle state |
| **Indexes:** | **Partial UNIQUE `(customer_id)` WHERE `is_active = true`** (enforces 1 active coach per customer at DB level); index `(organization_id, branch_id, coach_id)` WHERE `is_active = true`; history index `(customer_id, assigned_at DESC)` | | Atomic reassignment + fast RLS lookup |

#### `branch_transfers` *(Multi-Step Approval Workflow — `OD-05`)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `customer_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `from_branch_id` | `UUID` | NOT NULL | Composite FK → `branches` |
| `to_branch_id` | `UUID` | NOT NULL | Composite FK → `branches`; `CHECK (from_branch_id <> to_branch_id)` |
| `status` | `transfer_status` | NOT NULL DEFAULT `'requested'` | Multi-step state machine |
| `effective_at` | `TIMESTAMPTZ` | NULLable | Transfer executes when `now() >= effective_at` |
| `reason` | `TEXT` | NOT NULL | Mandatory transfer rationale |
| `requested_by` | `UUID` | NOT NULL FK → `profiles(id)` | Customer or source `branch_admin` |
| `source_reviewed_by` / `source_reviewed_at` | `UUID` / `TIMESTAMPTZ` | NULLable | Source `branch_admin` review |
| `dest_accepted_by` / `dest_accepted_at` | `UUID` / `TIMESTAMPTZ` | NULLable | Destination `branch_admin` acceptance |
| `approved_by` / `decided_at` | `UUID` / `TIMESTAMPTZ` | NULLable | `org_admin` final approval (`org_owner` override) |
| `is_owner_override` | `BOOLEAN` | NOT NULL DEFAULT `false` | Logged with `ownership` audit category |
| `override_reason` | `TEXT` | NULLable | Mandatory when `is_owner_override = true` |
| `completed_at` | `TIMESTAMPTZ` | NULLable | Set when transfer atomically applied |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL | |

#### `user_consents`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `user_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `consent_type` | `TEXT` | NOT NULL | e.g., `terms`, `privacy_policy`, `health_data`, `food_gallery_coach_access` |
| `document_version` | `TEXT` | NOT NULL | |
| `granted` | `BOOLEAN` | NOT NULL | |
| `granted_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |
| `revoked_at` | `TIMESTAMPTZ` | NULLable | |
| `metadata_jsonb` | `JSONB` | NOT NULL DEFAULT `'{}'` | Locale, acceptance channel |

#### `account_deletion_requests`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `user_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `status` | `deletion_request_status` | NOT NULL DEFAULT `'requested'` | |
| `reason` | `TEXT` | NULLable | |
| `requested_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |
| `scheduled_purge_at` | `TIMESTAMPTZ` | NULLable | Grace window per `OD-14` |
| `reviewed_by` | `UUID` | NULLable FK → `profiles(id)` | |
| `completed_at` | `TIMESTAMPTZ` | NULLable | |
| `completion_notes` | `TEXT` | NULLable | No PII retained |

---

### 4.2 Memberships & Payments

#### `membership_plans`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NULLable | `NULL` = org-wide; non-`NULL` = branch-specific |
| `code` | `TEXT` | NOT NULL | Unique within org |
| `name` | `TEXT` | NOT NULL | |
| `description` | `TEXT` | NULLable | |
| `duration_days` | `INTEGER` | NOT NULL `CHECK (duration_days > 0)` | |
| `price_minor` | `BIGINT` | NOT NULL `CHECK (price_minor >= 0)` | Minor units (e.g., paise) |
| `currency` | `CHAR(3)` | NOT NULL | `OD-01` |
| `is_online_purchasable` | `BOOLEAN` | NOT NULL DEFAULT `false` | |
| `is_active` | `BOOLEAN` | NOT NULL DEFAULT `true` | |
| `metadata_jsonb` | `JSONB` | NOT NULL DEFAULT `'{}'` | Plan inclusions (pending `OD-02`) |
| `created_by` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL | |

#### `memberships`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NOT NULL | Composite FK → `branches` (branch at enrollment) |
| `customer_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `plan_id` | `UUID` | NOT NULL FK → `membership_plans(id)` | |
| `plan_name_snapshot` | `TEXT` | NOT NULL | Immutable snapshot for history |
| `price_minor_snapshot` | `BIGINT` | NOT NULL `CHECK (price_minor_snapshot >= 0)` | |
| `currency_snapshot` | `CHAR(3)` | NOT NULL | |
| `source` | `membership_source` | NOT NULL | `manual_admin` / `online_purchase` / `renewal` |
| `status` | `membership_status` | NOT NULL | |
| `starts_at` | `TIMESTAMPTZ` | NOT NULL | |
| `ends_at` | `TIMESTAMPTZ` | NOT NULL `CHECK (ends_at > starts_at)` | |
| `renewed_from_membership_id` | `UUID` | NULLable FK → `memberships(id)` | Renewal lineage |
| `created_by` | `UUID` | NOT NULL FK → `profiles(id)` | Customer or admin |
| `notes` | `TEXT` | NULLable | Admin notes |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL | |
| **Indexes:** | `(organization_id, branch_id, status, ends_at)` · `(customer_id, status)` · expiry sweep index `(status, ends_at) WHERE status = 'active'` | | |

#### `membership_status_history` *(Append-Only)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NOT NULL | Composite FK → `branches` |
| `membership_id` | `UUID` | NOT NULL FK → `memberships(id)` | |
| `from_status` | `membership_status` | NULLable | `NULL` on initial creation |
| `to_status` | `membership_status` | NOT NULL | |
| `change_source` | `TEXT` | NOT NULL | e.g., `admin_manual`, `payment_webhook`, `expiry_job`, `freeze_approved`, `upgrade` |
| `reason` | `TEXT` | NULLable | |
| `changed_by` | `UUID` | NULLable FK → `profiles(id)` | `NULL` for system jobs |
| `metadata_jsonb` | `JSONB` | NOT NULL DEFAULT `'{}'` | |
| `created_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |

#### `payment_orders`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NOT NULL | Composite FK → `branches` |
| `customer_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `membership_id` | `UUID` | NOT NULL FK → `memberships(id)` | Linked `pending_payment` row |
| `idempotency_key` | `TEXT` | NOT NULL UNIQUE | Prevents duplicate orders |
| `provider` | `TEXT` | NOT NULL | Gateway adapter key (`OD-01`) |
| `provider_order_id` | `TEXT` | NULLable UNIQUE | Returned by gateway |
| `amount_minor` | `BIGINT` | NOT NULL `CHECK (amount_minor > 0)` | Authoritative server amount |
| `currency` | `CHAR(3)` | NOT NULL | |
| `status` | `payment_order_status` | NOT NULL DEFAULT `'created'` | |
| `expires_at` | `TIMESTAMPTZ` | NOT NULL | |
| `failure_reason` | `TEXT` | NULLable | Sanitized message |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL | |

#### `payments` *(Append-Only Ledger — status transitions only via controlled trigger/reconciliation)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NOT NULL | Original branch preserved for accounting |
| `customer_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `membership_id` | `UUID` | NOT NULL FK → `memberships(id)` | |
| `payment_order_id` | `UUID` | NULLable FK → `payment_orders(id)` | NULL for manual admin payments |
| `receipt_number` | `TEXT` | NOT NULL UNIQUE | Server-generated sequential/formatted receipt (`OD-01`) |
| `method` | `payment_method` | NOT NULL | |
| `provider` | `TEXT` | NULLable | Gateway key for online payments |
| `provider_payment_id` | `TEXT` | NULLable UNIQUE | Prevents double-booking webhook |
| `external_reference` | `TEXT` | NULLable | Manual UPI/bank ref |
| `amount_minor` | `BIGINT` | NOT NULL `CHECK (amount_minor >= 0)` | |
| `currency` | `CHAR(3)` | NOT NULL | |
| `status` | `payment_status` | NOT NULL DEFAULT `'captured'` | |
| `receipt_storage_path` | `TEXT` | NULLable | Path in `receipts-private` |
| `verified_at` | `TIMESTAMPTZ` | NOT NULL | Server verification timestamp |
| `verified_by` | `UUID` | NULLable FK → `profiles(id)` | Admin for manual; NULL for verified webhook |
| `notes` | `TEXT` | NULLable | |
| `created_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |

#### `payment_webhook_events` *(Append-Only Inbox — Edge Function Only, No Client Access)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `provider` | `TEXT` | NOT NULL | |
| `provider_event_id` | `TEXT` | NOT NULL | |
| `event_type` | `TEXT` | NOT NULL | |
| `signature_valid` | `BOOLEAN` | NOT NULL | Always logged, invalid rejected |
| `processing_status` | `webhook_processing_status` | NOT NULL | |
| `payload_jsonb` | `JSONB` | NOT NULL | Redacted of sensitive card tokens if any |
| `error_message` | `TEXT` | NULLable | |
| `received_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |
| `processed_at` | `TIMESTAMPTZ` | NULLable | |
| **Constraint:** | `UNIQUE (provider, provider_event_id)` | | Idempotent ingestion |

#### `refunds` *(Disabled under `OD-03` — NO Refund Policy)*
> Per finalized **`OD-03`**, PARIVARTAN enforces a **strict NO-refund policy** for memberships in the initial release. No `refunds` table workflow, Edge Function, or UI is enabled in M2. See [M2_IMPLEMENTATION_PLAN.md](M2_IMPLEMENTATION_PLAN.md) for the exact M2 tables (`organization_tax_settings`, `membership_plans`, `memberships`, `membership_freeze_requests`, `membership_status_history`, `payment_orders`, `payments`, `payment_webhook_events`, `invoice_sequences`).

---

### 4.3 Daily Wellness Tracker, Private Food Gallery & Coach Feedback

#### `daily_wellness_logs` *(Resolved `OD-08`; NO calorie/weight-loss targets)*
One canonical daily summary row per `(customer_id, log_date)`. Multi-entry hydration & activity live in child tables below and aggregate via `v_daily_wellness_summary`.
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | Accepts client-generated UUID v4 for offline sync idempotency |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NOT NULL | Composite FK → `branches` |
| `customer_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `log_date` | `DATE` | NOT NULL | Only required tracker input; edit window: today + prev 7 days |
| `sleep_minutes` | `INTEGER` | NULLable `CHECK (0..1440)` | Entered as hours + minutes |
| `checkin_status` | `wellness_checkin_status` | NULLable | Simple selectable status |
| `personal_reflection` | `TEXT` | NULLable `CHECK (len <= 2000)` | Optional text entry |
| `client_created_at` / `client_updated_at` | `TIMESTAMPTZ` | NOT NULL | Preserved for offline conflict resolution |
| `synced_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | Server sync timestamp |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL | |
| **Constraint:** | `UNIQUE (customer_id, log_date)` | | |

Additional `OD-08` tables (detailed in [M3_IMPLEMENTATION_PLAN.md](M3_IMPLEMENTATION_PLAN.md)):
- `wellness_hydration_entries` (`id` client UUID, `amount_ml` 1..5000, `log_date`, `logged_at`, `deleted_at`, offline timestamps)
- `wellness_activity_entries` (`id` client UUID, `activity_type`, `duration_minutes` 1..720, optional `step_count`, `log_date`, `logged_at`, `deleted_at`, offline timestamps)
- `wellness_habits` (`id` client UUID, `title`, `is_archived`)
- `wellness_habit_completions` (`id` client UUID, `habit_id`, `log_date`, `is_completed`, `UNIQUE (habit_id, log_date)`)
- View `v_daily_wellness_summary` (`security_invoker = true`) — auto-calculates daily total `hydration_ml`, `activity_minutes`, `total_steps`, and habit completion counts.

#### `food_gallery_entries` *(Resolved `OD-09`: 5/day, 8 MB, JPEG/PNG/WebP, 90-day retention)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NOT NULL | Composite FK → `branches` |
| `customer_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `meal_type` | `meal_type` | NOT NULL DEFAULT `'other'` | |
| `logged_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |
| `photo_date` | `DATE` | NOT NULL | Branch-local date for 5/day quota enforcement |
| `caption` | `TEXT` | NULLable | |
| `storage_bucket` | `TEXT` | NOT NULL DEFAULT `'food-gallery-private'` | CHECK `= 'food-gallery-private'` |
| `storage_path` | `TEXT` | NULLable UNIQUE | Randomized UUID path; cleared upon deletion/purge |
| `declared_mime_type` | `TEXT` | NOT NULL | `image/jpeg`, `image/png`, `image/webp` only |
| `verified_mime_type` | `TEXT` | NULLable | Set after magic-byte check in `media-finalize-upload` |
| `file_size_bytes` | `BIGINT` | NULLable `CHECK (file_size_bytes > 0 AND file_size_bytes <= 8388608)` | Max 8 MB verified server-side |
| `sha256_checksum` | `TEXT` | NULLable | Integrity verification |
| `upload_status` | `upload_status` | NOT NULL DEFAULT `'pending_upload'` | |
| `rejection_reason` | `TEXT` | NULLable | |
| `expires_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `(now() + interval '90 days')` | 90-day automated purge |
| `deletion_reason` | `TEXT` | NULLable | `customer_deleted` / `retention_90d` / `validation_rejected` |
| `deleted_at` | `TIMESTAMPTZ` | NULLable | Triggers binary object purge |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL | |

#### `coach_feedback`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NOT NULL | Composite FK → `branches` |
| `customer_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `coach_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `feedback_type` | `feedback_type` | NOT NULL | |
| `food_entry_id` | `UUID` | NULLable FK → `food_gallery_entries(id)` | |
| `wellness_log_id` | `UUID` | NULLable FK → `daily_wellness_logs(id)` | |
| `message` | `TEXT` | NOT NULL `CHECK (char_length(trim(message)) > 0)` | |
| `read_at` | `TIMESTAMPTZ` | NULLable | Set by customer |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL | |
| **CHECK Constraint:** | Links match `feedback_type` (`food_entry` requires `food_entry_id`, `wellness_log` requires `wellness_log_id`, `general` requires both NULL) | | Clean polymorphism |

---

### 4.4 Club Sessions & Events / Marathons

#### `club_sessions`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NOT NULL | Composite FK → `branches` |
| `coach_id` | `UUID` | NULLable FK → `profiles(id)` | Assigned session coach |
| `title` | `TEXT` | NOT NULL | |
| `description` | `TEXT` | NULLable | |
| `location_room` | `TEXT` | NULLable | Optional area within branch |
| `starts_at` | `TIMESTAMPTZ` | NOT NULL | |
| `ends_at` | `TIMESTAMPTZ` | NOT NULL `CHECK (ends_at > starts_at)` | |
| `capacity` | `INTEGER` | NOT NULL `CHECK (capacity > 0)` | |
| `booking_opens_at` | `TIMESTAMPTZ` | NULLable | |
| `booking_closes_at` | `TIMESTAMPTZ` | NULLable | |
| `cancellation_deadline_at` | `TIMESTAMPTZ` | NULLable | Policy per `OD-12` |
| `status` | `session_status` | NOT NULL DEFAULT `'draft'` | |
| `created_by` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL | |

#### `session_bookings` *(Resolved `OD-12`: FIFO waitlist, 2h offer, 6h cutoff, max 3 upcoming)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NOT NULL | Composite FK → `branches` |
| `session_id` | `UUID` | NOT NULL FK → `club_sessions(id)` | |
| `customer_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `status` | `booking_status` | NOT NULL | Includes `'offered'` and `'offer_expired'` |
| `booked_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |
| `waitlisted_at` | `TIMESTAMPTZ` | NULLable | Authoritative FIFO ordering key |
| `offered_at` | `TIMESTAMPTZ` | NULLable | Set when seat offered to waitlisted member |
| `offer_expires_at` | `TIMESTAMPTZ` | NULLable | `offered_at + interval '2 hours'` |
| `confirmed_at` | `TIMESTAMPTZ` | NULLable | Set on direct book or accepted offer |
| `cancelled_at` | `TIMESTAMPTZ` | NULLable | |
| `cancellation_reason` | `TEXT` | NULLable | |
| `checked_in_at` | `TIMESTAMPTZ` | NULLable | |
| `checked_in_by` | `UUID` | NULLable FK → `profiles(id)` | |
| **Constraint:** | Partial unique `(session_id, customer_id)` WHERE `status IN ('booked','waitlisted','offered','attended')` | | Prevents duplicate active booking |

#### `events` *(Updated `OD-11`: free + paid INR, categories, optional bib numbers, 48h cutoff)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NULLable | `NULL` = org-wide event; non-`NULL` = branch-specific |
| `event_type` | `event_type` | NOT NULL DEFAULT `'event'` | Includes `marathon` |
| `title` | `TEXT` | NOT NULL | |
| `description` | `TEXT` | NULLable | |
| `location_text` | `TEXT` | NULLable | Venue/route description |
| `starts_at` | `TIMESTAMPTZ` | NOT NULL | |
| `ends_at` | `TIMESTAMPTZ` | NOT NULL `CHECK (ends_at > starts_at)` | |
| `registration_opens_at` | `TIMESTAMPTZ` | NULLable | |
| `registration_closes_at` | `TIMESTAMPTZ` | NULLable | |
| `cancellation_cutoff_hours` | `INTEGER` | NOT NULL DEFAULT `48` | Participant self-cancel cutoff |
| `cancellation_terms_text` | `TEXT` | NOT NULL | Displayed pre-registration & pre-payment |
| `capacity` | `INTEGER` | NULLable `CHECK (capacity IS NULL OR capacity > 0)` | NULL = unlimited |
| `is_paid` | `BOOLEAN` | NOT NULL DEFAULT `false` | INR via Razorpay (`OD-01`) |
| `currency` | `CHAR(3)` | NOT NULL DEFAULT `'INR'` | CHECK `= 'INR'` |
| `bib_numbers_enabled` | `BOOLEAN` | NOT NULL DEFAULT `false` | Optional event-specific bibs |
| `bib_prefix` | `TEXT` | NULLable | Optional prefix (e.g., `PAR-`) |
| `next_bib_number` | `INTEGER` | NOT NULL DEFAULT `1` | Incremented atomically on confirmation only |
| `cover_storage_path` | `TEXT` | NULLable | Path in `content-media-private` |
| `status` | `event_status` | NOT NULL DEFAULT `'draft'` | |
| `created_by` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL | |

#### `event_categories` *(Admin-configurable categories & pricing)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `event_id` | `UUID` | NOT NULL FK → `events(id)` | |
| `name` | `TEXT` | NOT NULL | e.g., 5K Fun Run, 10K Timed |
| `description` | `TEXT` | NULLable | |
| `fee_minor` | `BIGINT` | NOT NULL DEFAULT `0 CHECK (fee_minor >= 0)` | Paise (`0` for free category) |
| `capacity` | `INTEGER` | NULLable `CHECK (capacity IS NULL OR capacity > 0)` | Optional per-category cap |
| `bib_prefix` | `TEXT` | NULLable | Overrides `events.bib_prefix` if set |
| `sort_order` | `INTEGER` | NOT NULL DEFAULT `0` | |
| `is_active` | `BOOLEAN` | NOT NULL DEFAULT `true` | |

#### `event_registrations`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `event_id` | `UUID` | NOT NULL FK → `events(id)` | |
| `category_id` | `UUID` | NULLable FK → `event_categories(id)` | Required when event defines categories |
| `branch_id` | `UUID` | NOT NULL | Customer's branch at registration |
| `customer_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `status` | `event_registration_status` | NOT NULL | Paid starts as `pending_payment` |
| `fee_minor_snapshot` | `BIGINT` | NOT NULL DEFAULT `0` | Server-copied at checkout/registration |
| `currency_snapshot` | `CHAR(3)` | NOT NULL DEFAULT `'INR'` | |
| `bib_number` | `TEXT` | NULLable | Assigned **only on confirmed registration** |
| `registered_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |
| `cancelled_at` | `TIMESTAMPTZ` | NULLable | |
| `checked_in_at` | `TIMESTAMPTZ` | NULLable | |
| `checked_in_by` | `UUID` | NULLable FK → `profiles(id)` | |
| `result_notes` | `TEXT` | NULLable | Optional marathon finish notes (`OD-11`) |
| **Constraints:** | Partial unique `(event_id, customer_id)` WHERE `status <> 'cancelled'` · Partial unique `(event_id, bib_number)` WHERE `bib_number IS NOT NULL` | | No duplicates; unique bibs per event |

#### `event_cancellation_requests` *(Late cancellations <48h requiring organizer approval)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NULLable | Matches event scope |
| `event_id` | `UUID` | NOT NULL FK → `events(id)` | |
| `registration_id` | `UUID` | NOT NULL FK → `event_registrations(id)` | |
| `customer_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `reason` | `TEXT` | NOT NULL | Mandatory participant explanation |
| `status` | `cancellation_request_status` | NOT NULL DEFAULT `'pending'` | |
| `decided_by` | `UUID` | NULLable FK → `profiles(id)` | |
| `decision_notes` | `TEXT` | NULLable | |
| `decided_at` | `TIMESTAMPTZ` | NULLable | |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL | |

> **Payment ledger reuse (`OD-01`, `OD-11`):** M4 extends `payment_orders` and `payments` with nullable `event_registration_id` alongside nullable `membership_id` and a strict exclusive-target CHECK (`num_nonnulls(membership_id, event_registration_id) = 1`). No duplicate event payment tables are created. **Strict NO-Refund Policy (`OD-03` Option A confirmed):** no `refunds` table is created (see [M4_IMPLEMENTATION_PLAN.md](M4_IMPLEMENTATION_PLAN.md)).

---

### 4.5 Content Libraries & Rewards

#### `exercise_library_items`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NULLable | `NULL` = org-wide |
| `category` | `exercise_category` | NOT NULL | |
| `title` | `TEXT` | NOT NULL | |
| `slug` | `TEXT` | NOT NULL | Unique per org |
| `summary` | `TEXT` | NULLable | |
| `instructions` | `TEXT` | NOT NULL | |
| `difficulty` | `difficulty_level` | NULLable | |
| `duration_seconds` | `INTEGER` | NULLable `CHECK (duration_seconds > 0)` | |
| `media_storage_path` | `TEXT` | NULLable | In `content-media-private` |
| `thumbnail_storage_path` | `TEXT` | NULLable | In `content-media-private` |
| `status` | `content_status` | NOT NULL DEFAULT `'draft'` | |
| `created_by` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `published_at` | `TIMESTAMPTZ` | NULLable | |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL | |

#### `healthy_recipes`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NULLable | `NULL` = org-wide |
| `title` | `TEXT` | NOT NULL | |
| `slug` | `TEXT` | NOT NULL | Unique per org |
| `summary` | `TEXT` | NULLable | |
| `ingredients_jsonb` | `JSONB` | NOT NULL DEFAULT `'[]'` | Structured list |
| `instructions_jsonb` | `JSONB` | NOT NULL DEFAULT `'[]'` | Ordered steps |
| `prep_time_minutes` | `INTEGER` | NULLable `CHECK (prep_time_minutes >= 0)` | |
| `cook_time_minutes` | `INTEGER` | NULLable `CHECK (cook_time_minutes >= 0)` | |
| `servings` | `INTEGER` | NULLable `CHECK (servings > 0)` | |
| `nutrition_summary_jsonb` | `JSONB` | NULLable | Optional macros/calories |
| `dietary_tags` | `TEXT[]` | NOT NULL DEFAULT `'{}'` | Indexed with GIN |
| `image_storage_path` | `TEXT` | NULLable | In `content-media-private` |
| `status` | `content_status` | NOT NULL DEFAULT `'draft'` | |
| `created_by` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `published_at` | `TIMESTAMPTZ` | NULLable | |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL | |

#### `reward_rules` *(Resolved `OD-10`: configurable earn rules, 30/day routine cap, zero forbidden actions)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NULLable | `NULL` = org-wide |
| `action_code` | `TEXT` | NOT NULL | `wellness_checkin` (5), `daily_habits_completed` (5), `session_attended` (15), `lesson_completed` (10), `challenge_completed` (25), `event_participated` (20), `marathon_completed` (50) |
| `title` | `TEXT` | NOT NULL | |
| `points_delta` | `INTEGER` | NOT NULL `CHECK (points_delta > 0)` | Positive earn value |
| `counts_toward_daily_cap` | `BOOLEAN` | NOT NULL DEFAULT `true` | `false` for events & challenges |
| `max_per_day` | `INTEGER` | NULLable `CHECK (max_per_day > 0)` | Per-action cap |
| `expiry_months` | `INTEGER` | NOT NULL DEFAULT `12` | 12-month expiry window |
| `is_active` | `BOOLEAN` | NOT NULL DEFAULT `true` | |
| `created_by` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL | |

#### `point_ledger` *(Append-Only — NEVER overwrite balance directly)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NOT NULL | Preserved historical branch attribution |
| `customer_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `rule_id` | `UUID` | NULLable FK → `reward_rules(id)` | |
| `entry_type` | `point_entry_type` | NOT NULL | `earn`, `redeem`, `expire`, `adjustment`, `reversal` |
| `source_type` | `TEXT` | NOT NULL | e.g., `wellness_log`, `session_booking`, `event_registration`, `redemption`, `manual_adjustment`, `expiry_job` |
| `source_id` | `UUID` | NULLable | |
| `points_delta` | `INTEGER` | NOT NULL `CHECK (points_delta <> 0)` | Positive or negative |
| `expires_at` | `TIMESTAMPTZ` | NULLable | `created_at + 12 months` for positive earn lots |
| `reason` | `TEXT` | NOT NULL | |
| `idempotency_key` | `TEXT` | NOT NULL UNIQUE | Prevents duplicate awards/expiries |
| `awarded_by` | `UUID` | NULLable FK → `profiles(id)` | NULL for automated awards |
| `created_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |

Additional `OD-10` tables (detailed in [M5_IMPLEMENTATION_PLAN.md](M5_IMPLEMENTATION_PLAN.md)):
- `rewards_catalog` (`reward_type`, `points_cost > 0`, `stock_quantity`, `is_active`, `branch_id` NULL = org-wide)
- `reward_redemptions` (`status`: `requested` → `approved` → `fulfilled` | `cancelled_reversed`, `points_spent`, `ledger_entry_id`, `reversal_ledger_entry_id`)
- `point_adjustment_requests` (`requested_by`, `points_delta`, mandatory `reason`, `approved_by`, `status`; `org_admin` limit enforced via org config, `org_owner` for exceptional)
- `customer_point_balances` view (`SUM(points_delta)` excluding expired unredeemed lots, non-negative enforced atomically on redemption).

---

### 4.6 Notifications & Audit Logs

#### `device_tokens`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `user_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `platform` | `TEXT` | NOT NULL `CHECK (platform IN ('android','ios','web'))` | |
| `fcm_token` | `TEXT` | NOT NULL UNIQUE | |
| `device_label` | `TEXT` | NULLable | Non-sensitive label |
| `is_active` | `BOOLEAN` | NOT NULL DEFAULT `true` | Cleared on logout / invalid FCM token |
| `last_seen_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL | |

#### `notification_preferences` *(Updated `OD-13`: category toggles + quiet hours)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `user_id` | `UUID` | PK FK → `profiles(id)` | |
| `promotional_enabled` | `BOOLEAN` | NOT NULL DEFAULT `false` | Opt-in recommended |
| `session_event_reminders_enabled` | `BOOLEAN` | NOT NULL DEFAULT `true` | |
| `wellness_reminders_enabled` | `BOOLEAN` | NOT NULL DEFAULT `true` | |
| `challenge_reward_enabled` | `BOOLEAN` | NOT NULL DEFAULT `true` | |
| `quiet_hours_enabled` | `BOOLEAN` | NOT NULL DEFAULT `true` | Non-urgent deferred during quiet hours |
| `quiet_hours_start` | `TIME` | NOT NULL DEFAULT `'21:00'` | User's local timezone |
| `quiet_hours_end` | `TIME` | NOT NULL DEFAULT `'08:00'` | User's local timezone |
| `updated_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |

> **Note:** `notifications` gains `priority notification_priority NOT NULL DEFAULT 'standard'`, `scheduled_for TIMESTAMPTZ`, `deferred_until TIMESTAMPTZ`, and `dedupe_key TEXT UNIQUE` (prevents repeated/duplicate reminders). Critical account-security notifications (`priority = 'critical_security'`) always bypass quiet hours.

#### `notifications`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NULLable | Optional branch context |
| `recipient_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `channel` | `notification_channel` | NOT NULL | |
| `notification_type` | `TEXT` | NOT NULL | |
| `title` | `TEXT` | NOT NULL | |
| `body` | `TEXT` | NOT NULL | Never include sensitive health/food details on lock-screen push body |
| `data_jsonb` | `JSONB` | NOT NULL DEFAULT `'{}'` | Deep-link route metadata only |
| `status` | `notification_status` | NOT NULL DEFAULT `'queued'` | |
| `read_at` | `TIMESTAMPTZ` | NULLable | |
| `created_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |

#### `notification_deliveries`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `notification_id` | `UUID` | NOT NULL FK → `notifications(id)` | |
| `device_token_id` | `UUID` | NOT NULL FK → `device_tokens(id)` | |
| `provider` | `TEXT` | NOT NULL DEFAULT `'fcm'` | |
| `provider_message_id` | `TEXT` | NULLable | |
| `status` | `TEXT` | NOT NULL | `sent`, `failed`, `invalid_token` |
| `error_code` | `TEXT` | NULLable | |
| `attempted_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |

#### `audit_logs` *(Append-Only)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK | |
| `organization_id` | `UUID` | NOT NULL | |
| `branch_id` | `UUID` | NULLable | Branch context when applicable |
| `actor_id` | `UUID` | NULLable FK → `profiles(id)` | NULL for system/webhook |
| `actor_role` | `app_role` | NULLable | Role exercised |
| `log_category` | `audit_log_category` | NOT NULL | Drives strict RLS separation (`operational` vs `security`/`auth`/`ownership`/`system`) |
| `action` | `TEXT` | NOT NULL | e.g., `membership.manual_create`, `coach.assign`, `role.grant`, `invite.create` |
| `entity_type` | `TEXT` | NOT NULL | Table/domain entity |
| `entity_id` | `UUID` | NULLable | |
| `request_id` | `TEXT` | NULLable | Log correlation |
| `ip_hash` | `TEXT` | NULLable | Hashed IP (privacy-minimized; retention per `OD-14`) |
| `before_state_jsonb` | `JSONB` | NULLable | Redacted of secrets/tokens |
| `after_state_jsonb` | `JSONB` | NULLable | Redacted of secrets/tokens |
| `metadata_jsonb` | `JSONB` | NOT NULL DEFAULT `'{}'` | |
| `created_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |

---

## 5. RLS Helper Functions (Schema: `app_private`)

Keep security helper functions in a **non-exposed** schema (`app_private`) with locked `search_path = ''`, marked `STABLE SECURITY DEFINER`, and granted `EXECUTE` only to `authenticated` (never `anon` where not needed).

- `app_private.current_org_id()` → caller's active `organization_id` from `profiles`.
- `app_private.is_active_profile()` → `true` if caller's `profiles.status = 'active'`.
- `app_private.is_org_owner()` → `true` if active `org_owner` AND `app_private.is_mfa_verified()` (`aal2`).
- `app_private.is_org_admin()` → `true` if active `org_owner` or `org_admin` AND `app_private.is_mfa_verified()` (`aal2`).
- `app_private.is_branch_admin(p_branch_id uuid)` → `true` if active `branch_admin` for `p_branch_id` AND `app_private.is_mfa_verified()` (`aal2`).
- `app_private.can_access_branch(p_org_id uuid, p_branch_id uuid)` → `is_org_admin()` within `p_org_id` OR `is_branch_admin(p_branch_id)`.
- `app_private.target_is_org_privileged(p_user_id uuid)` → `true` if target holds active `org_owner` or `org_admin` role (used to prevent `branch_admin` from reading/modifying org leadership profiles).
- `app_private.is_assigned_coach(p_customer_id uuid, p_branch_id uuid)` → `true` if active `coach` role on `p_branch_id` AND active row in `coach_customer_assignments` (`OD-04`).
- `app_private.has_active_membership(p_customer_id uuid)` → helper used if `OD-12` requires active membership for bookings.

> **Performance Tip:** Index `user_role_assignments (user_id, organization_id, role, branch_id) WHERE is_active` and `coach_customer_assignments (coach_id, customer_id, branch_id) WHERE is_active` so RLS predicates stay index-only lookups.

---

## 6. Analytics Views (Read-Only, Role/Branch-Scoped — `OD-18` Option A1 / B1)

Analytics are computed through `SECURITY INVOKER` views (`security_invoker = true`) or strictly guarded RPCs so PostgreSQL RLS automatically scopes results. All collection metrics are explicitly **management cash-collection metrics**, never statutory accounting revenue; GST/tax (`tax_minor`) remains separated from `subtotal_minor` / `amount_minor`, and pending `payment_orders` are excluded from collections.

- `analytics_branch_membership_summary`: active (`status = 'active' AND now() >= starts_at AND now() < ends_at`), grace, frozen *(separate from active)*, expired, new, renewals, and renewal rate per branch. *(Uses `starts_at` / `membership_status_history` — no `activated_at` column on `memberships`.)*
- `analytics_collections_daily`: `payments.amount_minor`, `subtotal_minor`, `tax_minor`, grouped by `verified_at::date`, `method`, membership vs event (`membership_id IS NOT NULL` vs `event_registration_id IS NOT NULL`), plus separate pending `payment_orders` & failed `payments`. **Option A1:** zero `refunds` table; `completed_refunds_minor = 0` (`"N/A — Strict NO-Refund Policy"`) and `net_collections_minor = gross_collections_minor`.
- `analytics_session_attendance`: confirmed bookings (`booked`, `attended`, `no_show`), verified attendance (`attended`), attendance rate, waitlisted, no-show, utilization % per session/branch (cancelled excluded).
- `analytics_event_participation`: confirmed registrations (`registered`, `checked_in`, `completed`), checked-in/verified participation per event & customer branch (unconfirmed/failed/cancelled excluded).
- `analytics_rewards_summary`: points issued (`earn`), points redeemed (`redeem`), reversals, successful redemptions (`approved`, `fulfilled`), and **Option B1** verified challenge completions strictly from `point_ledger` JOIN `reward_rules` (`action_code = 'challenge_completed'`). Challenge enrolments = `"N/A — Module Deferred"` (no `challenges` / `challenge_enrolments` tables in M6.1).
- `customer_point_balances`: derived sum of `point_ledger.points_delta` per customer.

Materialized views (if needed later for scale) must NEVER be exposed directly via PostgREST without a branch/role-checking wrapper RPC.

---

## 7. Related Documents

- [PROJECT_RULES.md](PROJECT_RULES.md)
- [PRD.md](PRD.md)
- [ARCHITECTURE.md](ARCHITECTURE.md)
- [PERMISSIONS.md](PERMISSIONS.md)
- [SECURITY.md](SECURITY.md)
- [API_DOCUMENTATION.md](API_DOCUMENTATION.md)
