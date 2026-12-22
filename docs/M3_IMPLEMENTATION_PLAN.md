# Milestone M3 — Finalized Core Wellness, Private Food Gallery & Offline Sync Plan

> **Status:** Finalized for Review — **NO M3 code, migrations, or Edge Functions have been implemented yet.**  
> **Target Branch (once approved):** `feature/m3-wellness-food-gallery` (branched from `development`)  
> **Resolved Decisions:**
> - `OD-08`: Daily wellness tracker with hydration (multi-entry, `ml`, auto daily total), activity (multi-entry, minutes + optional steps), sleep (hours + minutes → `sleep_minutes`), user-created habits (complete/incomplete), selectable non-diagnostic wellness check-in, and optional personal reflection. All fields optional except `log_date`. **Edit window: today + previous 7 calendar days** (older read-only, DB-enforced). **No** calorie-deficit tracking, weight-loss targets, or public body comparisons.
> - `OD-09`: Private Food Gallery — **max 5 photos/customer/day**, **max 8 MB/photo** (`8,388,608` bytes), **JPEG/PNG/WebP only**, private bucket (`food-gallery-private`, `public = false`), **90-day retention** + customer immediate delete + automated daily purge, short-lived signed URLs (`120s` TTL), zero public URLs. Access: Customer (own), Coach (assigned only via EF; `OD-04`). **Branch Admin, Org Admin, Org Owner: NO access (default deny for Owner).** Photos are **never** used for AI model training. Coach feedback is **educational and supportive** (not diagnostic or judgmental).
> - `OD-15`: Limited mobile offline support with an **encrypted local wellness logging queue** scoped to the authenticated user (wiped on logout). Offline-supported: view cached wellness history, hydration, activity, sleep, habits, check-ins. Online-only: Food Gallery uploads, coach feedback, memberships/payments, session bookings, account/permission changes. Auto-sync on reconnect, visible `pending`/`syncing`/`synced`/`failed` states, client-generated UUIDs, preserved timestamps, explicit conflict resolution.

---

## 1. Final Daily Wellness Tracker Database Schema (`OD-08`)

> **Design rule:** Every tracker row uses a **client-generated UUID v4 primary key** (accepted on insert) for idempotent offline sync deduplication. `organization_id`, `branch_id`, and `customer_id` are verified server-side / by RLS `WITH CHECK` and composite FK `(organization_id, branch_id) → branches(organization_id, id)`. No calorie-deficit, weight-loss target, or body-comparison columns exist anywhere in M3.

```mermaid
erDiagram
    PROFILES ||--o{ DAILY_WELLNESS_LOGS : "logs daily summary"
    PROFILES ||--o{ WELLNESS_HYDRATION_ENTRIES : "logs water entries"
    PROFILES ||--o{ WELLNESS_ACTIVITY_ENTRIES : "logs activity entries"
    PROFILES ||--o{ WELLNESS_HABITS : "creates custom habits"
    WELLNESS_HABITS ||--o{ WELLNESS_HABIT_COMPLETIONS : "tracks completion"
    PROFILES ||--o{ FOOD_GALLERY_ENTRIES : "uploads private meals"
    FOOD_GALLERY_ENTRIES ||--o{ COACH_FEEDBACK : "receives feedback"
    DAILY_WELLNESS_LOGS ||--o{ COACH_FEEDBACK : "receives feedback"
```

### 1.1 New Enum
- `wellness_checkin_status`: `'thriving'`, `'steady'`, `'tired'`, `'stressed'`, `'low_energy'`, `'unwell'` (simple, non-diagnostic daily status).

### 1.2 Tables

#### `daily_wellness_logs` *(1 row per customer per branch-local calendar date)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK (default `gen_random_uuid()`, accepts client UUID v4) | Deduplication key |
| `organization_id` | `UUID` | NOT NULL | Composite FK → `branches` |
| `branch_id` | `UUID` | NOT NULL | Customer's active branch at write |
| `customer_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `log_date` | `DATE` | NOT NULL | **Only required field** |
| `sleep_minutes` | `INTEGER` | NULLable `CHECK (sleep_minutes BETWEEN 0 AND 1440)` | Entered as hours + minutes in UI |
| `checkin_status` | `wellness_checkin_status` | NULLable | Selectable non-diagnostic status |
| `personal_reflection` | `TEXT` | NULLable `CHECK (char_length(personal_reflection) <= 2000)` | Optional private reflection |
| `client_created_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | Preserved from mobile device |
| `client_updated_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | Used for LWW conflict resolution |
| `synced_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | Always set by server clock |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | DB audit timestamps |
| **Unique:** | `UNIQUE (customer_id, log_date)` | | One canonical summary per day |

#### `wellness_hydration_entries` *(multiple entries per day)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK (accepts client UUID v4) | Offline dedup |
| `organization_id` / `branch_id` | `UUID` | NOT NULL, composite FK → `branches` | |
| `customer_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `log_date` | `DATE` | NOT NULL | Checked against 7-day edit window |
| `amount_ml` | `INTEGER` | NOT NULL `CHECK (amount_ml BETWEEN 1 AND 5000)` | Millilitres |
| `logged_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | Time entry occurred |
| `deleted_at` | `TIMESTAMPTZ` | NULLable | Soft-delete tombstone for sync |
| `client_created_at` / `client_updated_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |
| `synced_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | Server clock |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |

#### `wellness_activity_entries` *(multiple entries per day)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK (accepts client UUID v4) | Offline dedup |
| `organization_id` / `branch_id` | `UUID` | NOT NULL, composite FK → `branches` | |
| `customer_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `log_date` | `DATE` | NOT NULL | Checked against 7-day edit window |
| `activity_type` | `TEXT` | NOT NULL `CHECK (char_length(trim(activity_type)) BETWEEN 1 AND 80)` | e.g., Walking, Yoga, Mobility |
| `duration_minutes` | `INTEGER` | NOT NULL `CHECK (duration_minutes BETWEEN 1 AND 720)` | Duration in minutes |
| `step_count` | `INTEGER` | NULLable `CHECK (step_count BETWEEN 0 AND 200000)` | Optional step count |
| `logged_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |
| `deleted_at` | `TIMESTAMPTZ` | NULLable | Soft-delete tombstone for sync |
| `client_created_at` / `client_updated_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |
| `synced_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | Server clock |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |

#### `wellness_habits` *(user-created daily habits)*
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK (accepts client UUID v4) | |
| `organization_id` / `branch_id` | `UUID` | NOT NULL, composite FK → `branches` | |
| `customer_id` | `UUID` | NOT NULL FK → `profiles(id)` | |
| `title` | `TEXT` | NOT NULL `CHECK (char_length(trim(title)) BETWEEN 1 AND 120)` | Custom habit label |
| `sort_order` | `INTEGER` | NOT NULL DEFAULT `0` | Display ordering |
| `is_archived` | `BOOLEAN` | NOT NULL DEFAULT `false` | Preserves past completion history |
| `client_created_at` / `client_updated_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |
| `synced_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |

#### `wellness_habit_completions`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `UUID` | PK (accepts client UUID v4) | |
| `organization_id` / `branch_id` | `UUID` | NOT NULL, composite FK → `branches` | |
| `customer_id` | `UUID` | NOT NULL FK → `profiles(id)` | Verified matches `wellness_habits.customer_id` |
| `habit_id` | `UUID` | NOT NULL FK → `wellness_habits(id)` | |
| `log_date` | `DATE` | NOT NULL | Checked against 7-day edit window |
| `is_completed` | `BOOLEAN` | NOT NULL DEFAULT `false` | |
| `client_created_at` / `client_updated_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | Used for LWW |
| `synced_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | NOT NULL DEFAULT `now()` | |
| **Unique:** | `UNIQUE (habit_id, log_date)` | | |

#### View `v_daily_wellness_summary` (`security_invoker = true`)
Computes per `(customer_id, log_date)` using caller RLS:
- `hydration_ml` = `COALESCE(SUM(amount_ml), 0)` where `deleted_at IS NULL`
- `hydration_entry_count`
- `activity_minutes` = `COALESCE(SUM(duration_minutes), 0)` where `deleted_at IS NULL`
- `total_steps` = `SUM(step_count)` (NULL if no step entries recorded)
- `activity_entry_count`
- `habits_completed_count` / `habits_total_count`
- `sleep_minutes`, `checkin_status`, `personal_reflection`, `updated_at`

### 1.3 Database-Enforced 7-Day Edit Window
A `BEFORE INSERT OR UPDATE` trigger (`app_private.enforce_wellness_edit_window()`) runs on `daily_wellness_logs`, `wellness_hydration_entries`, `wellness_activity_entries`, and `wellness_habit_completions`:
- Resolves `branch_today := (now() AT TIME ZONE b.timezone)::date` from `branches`.
- Allows mutations **only** when `NEW.log_date BETWEEN (branch_today - 7) AND branch_today`.
- Rejects older dates (`ERRCODE 'check_violation'`, message `'WELLNESS_WINDOW_EXPIRED: Entries older than 7 days are read-only.'`) and future dates (`'WELLNESS_FUTURE_DATE_NOT_ALLOWED'`).
- On `UPDATE`, also rejects changing `OLD.log_date` if `OLD.log_date` is outside the editable window, and blocks mutating `organization_id`, `branch_id`, or `customer_id`.
- `wellness_habit_completions` trigger also asserts `habit_id` belongs to the same `customer_id` and `organization_id`.

### 1.4 Indexes
- `daily_wellness_logs`: `(customer_id, log_date DESC)`
- `wellness_hydration_entries`: `(customer_id, log_date DESC)` WHERE `deleted_at IS NULL`
- `wellness_activity_entries`: `(customer_id, log_date DESC)` WHERE `deleted_at IS NULL`
- `wellness_habits`: `(customer_id, is_archived, sort_order)`
- `wellness_habit_completions`: `(customer_id, log_date DESC)`

---

## 2. Private Food Gallery Upload & Authorization Workflow (`OD-09`)

### 2.1 Database Table `food_gallery_entries`
Key columns & constraints:
- `id UUID PK`, `organization_id`, `branch_id` (composite FK → `branches`), `customer_id FK → profiles(id)`
- `meal_type meal_type NOT NULL DEFAULT 'other'`, `logged_at TIMESTAMPTZ NOT NULL DEFAULT now()`
- `photo_date DATE NOT NULL` (branch-local calendar date used for the **5 photos/day** quota)
- `caption TEXT NULL CHECK (char_length(caption) <= 500)`
- `storage_bucket TEXT NOT NULL DEFAULT 'food-gallery-private' CHECK (storage_bucket = 'food-gallery-private')`
- `storage_path TEXT NULL UNIQUE` (pattern `{org_id}/{branch_id}/{customer_id}/{entry_id}/{uuid}.{ext}`; cleared on deletion/purge)
- `declared_mime_type TEXT NOT NULL CHECK (declared_mime_type IN ('image/jpeg','image/png','image/webp'))`
- `verified_mime_type TEXT NULL CHECK (verified_mime_type IN ('image/jpeg','image/png','image/webp'))`
- `file_size_bytes BIGINT NULL CHECK (file_size_bytes > 0 AND file_size_bytes <= 8388608)` *(8 MB)*
- `sha256_checksum TEXT NULL`
- `upload_status upload_status NOT NULL DEFAULT 'pending_upload'` (`pending_upload`, `uploaded`, `validated`, `rejected`, `deleted`)
- `rejection_reason TEXT NULL`
- `expires_at TIMESTAMPTZ NOT NULL DEFAULT (now() + interval '90 days')`
- `deletion_reason TEXT NULL CHECK (deletion_reason IN ('customer_deleted','retention_90d','validation_rejected','abandoned_upload','account_deleted'))`
- `deleted_at TIMESTAMPTZ NULL`, `created_at / updated_at TIMESTAMPTZ NOT NULL DEFAULT now()`
- Index: `(customer_id, photo_date)` WHERE `upload_status IN ('pending_upload','uploaded','validated')` for fast serialized quota check; `(expires_at)` WHERE `upload_status = 'validated'` for daily retention purge.

### 2.2 Upload & Validation Sequence

```mermaid
sequenceDiagram
    actor Customer
    participant App as Flutter App (Online Only)
    participant CreateEF as EF: media-create-upload-url
    participant DB as PostgreSQL (RPC/Service)
    participant Storage as food-gallery-private (private)
    participant FinalizeEF as EF: media-finalize-upload

    Customer->>App: Select/capture meal photo
    App->>App: Strip EXIF (GPS/device), compress, check <= 8 MB & JPEG/PNG/WebP
    App->>CreateEF: POST { meal_type, caption, declared_mime_type, declared_size_bytes }
    CreateEF->>DB: Lock customer row (FOR UPDATE) & count active/pending photos for branch-local photo_date
    alt Quota >= 5 or invalid MIME or size > 8 MB
        DB-->>CreateEF: Reject (429/422)
        CreateEF-->>App: Error envelope (FOOD_QUOTA_EXCEEDED / INVALID_FILE)
    else Allowed
        DB-->>CreateEF: Insert pending_upload row (expires_at = now + 90d) + randomized storage_path
        CreateEF->>Storage: Create short-lived signed PUT URL (120s)
        CreateEF-->>App: 201 { entry_id, storage_path, upload_url, expires_at }
        App->>Storage: Direct PUT image bytes (no public ACL)
        App->>FinalizeEF: POST { entry_id }
        FinalizeEF->>Storage: Download uploaded object bytes
        FinalizeEF->>FinalizeEF: Verify real byte size <= 8,388,608; inspect magic bytes (JPEG/PNG/WebP); verify matches declared MIME; compute SHA-256
        alt Validation failed (e.g., SVG/HTML disguised as .jpg or > 8 MB)
            FinalizeEF->>Storage: Immediately delete object
            FinalizeEF->>DB: Mark upload_status='rejected', clear storage_path, deletion_reason='validation_rejected'
            FinalizeEF-->>App: 422 INVALID_MEDIA_CONTENT
        else Validation passed
            FinalizeEF->>DB: Mark upload_status='validated', store verified_mime_type, file_size_bytes, sha256_checksum
            FinalizeEF-->>App: 200 { entry_id, upload_status: 'validated', expires_at }
        end
    end
```

### 2.3 Strict Authorization & View Workflow (`POST /media-create-view-url`)
- **Permitted callers:**
  1. **Owning Customer** (`entry.customer_id = auth.uid()`).
  2. **Actively Assigned Coach** (`app_private.is_assigned_coach(entry.customer_id)` — single active coach within same `(organization_id, branch_id)` per `OD-04`).
- **Explicitly DENIED (`HTTP 403 FORBIDDEN` + zero DB rows via RLS):**
  - `branch_admin` — **NO access**.
  - `org_admin` — **NO access**.
  - `org_owner` — **NO access by default**.
  - Unassigned coaches (even within the same branch).
  - Other customers (even within the same branch).
  - `anon` / unauthenticated callers.
- **Audit trail:** Every cross-user coach view writes an append-only row to `audit_logs` with `log_category = 'security'`, `action = 'food_gallery.signed_url_issued'`, `target_id = entry_id` (zero signed URL or image bytes stored in the log).
- **Signed URL TTL:** `120` seconds. Client never caches signed URLs permanently, never writes decrypted photos to the public camera roll/external gallery, and requests a fresh URL when needed.
- **No AI Training Guarantee:** No image is ever transmitted to third-party AI APIs or included in model-training datasets. Documented in consent records (`user_consents`, `consent_type = 'food_gallery_coach_access'`) and privacy notice.

---

## 3. Storage Retention & Deletion Strategy (`OD-09`)

### 3.1 Private Bucket Configuration (`20261222001800_m3_storage_food_gallery_bucket.sql`)
- Bucket ID: `food-gallery-private`
- `public = false` (**zero public URLs**)
- `file_size_limit = 8388608` (8 MB hard limit at Storage API layer)
- `allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp']`
- **Storage RLS (`storage.objects`):**
  - **Direct client `SELECT` / `LIST`:** **Denied for admins, org_owner, and coaches** — coaches MUST go through `media-create-view-url` so every cross-user access is audited. Customers may upload only via server-issued signed PUT URLs (no arbitrary path writes).
  - No `UPDATE` or public `SELECT` policies exist. All binary deletions execute via `service_role` in Edge Functions after authorization or cron verification.

### 3.2 Customer-Initiated Immediate Deletion (`POST /media-delete-food-photo`)
1. Verifies caller is the owning `customer_id` and entry is not already `deleted`.
2. Removes the binary object from `food-gallery-private` immediately (`storage.from('food-gallery-private').remove([storage_path])`).
3. Updates row in DB: `upload_status = 'deleted'`, `deleted_at = now()`, `deletion_reason = 'customer_deleted'`, `storage_path = NULL`.
4. Associated `coach_feedback` rows referencing the deleted photo remain text-only (UI shows *"Meal photo deleted"* placeholder without exposing any broken link or cached bytes).

### 3.3 Automated 90-Day Retention & Orphan Cleanup (`POST /food-gallery-retention-job`)
- **Auth:** Constant-time compare of `Authorization: Bearer <CRON_SHARED_SECRET>` (or `x-cron-secret`). Zero user JWT access.
- **Schedule:** Daily via scheduled cron trigger (plus manual invoke in CI/testing).
- **Batch actions (idempotent, bounded batches of 100 rows per run):**
  1. **90-day expiry:** Rows with `upload_status = 'validated'` AND `expires_at <= now()` AND `storage_path IS NOT NULL`:
     - Delete binary object from `food-gallery-private` first.
     - On success (or object already 404), update `upload_status = 'deleted'`, `deleted_at = now()`, `deletion_reason = 'retention_90d'`, `storage_path = NULL`.
     - On transient Storage error, keep `storage_path` unchanged so the next run retries safely and log structured error count.
  2. **Abandoned uploads (>24h):** Rows with `upload_status IN ('pending_upload','uploaded')` AND `created_at <= now() - interval '24 hours'`:
     - Delete object if uploaded, update `upload_status = 'deleted'`, `deleted_at = now()`, `deletion_reason = 'abandoned_upload'`, `storage_path = NULL`.
- **Audit summary:** Logs aggregate purge counts (`purged_retention_count`, `purged_abandoned_count`, `failed_count`) under `log_category = 'system'` with zero PII or captions.
- **Account deletion compatibility (`OD-14`):** `account-deletion-execute` (M6) will reuse the same deletion helper with `deletion_reason = 'account_deleted'`.

---

## 4. Coach Feedback Workflow (`OD-04`, `OD-09`)

### 4.1 Table `coach_feedback`
- `id UUID PK`, `organization_id`, `branch_id` (composite FK → `branches`), `customer_id FK → profiles(id)`, `coach_id FK → profiles(id)`
- `feedback_type feedback_type NOT NULL` (`'food_entry'`, `'wellness_log'`, `'general'`)
- `food_entry_id UUID NULL FK → food_gallery_entries(id)`
- `wellness_log_id UUID NULL FK → daily_wellness_logs(id)`
- `message TEXT NOT NULL CHECK (char_length(trim(message)) BETWEEN 1 AND 2000)`
- `read_at TIMESTAMPTZ NULL` (set by customer only)
- `created_at / updated_at TIMESTAMPTZ NOT NULL DEFAULT now()`
- **Polymorphic CHECK:**
  - `feedback_type = 'food_entry'` → `food_entry_id IS NOT NULL AND wellness_log_id IS NULL`
  - `feedback_type = 'wellness_log'` → `wellness_log_id IS NOT NULL AND food_entry_id IS NULL`
  - `feedback_type = 'general'` → both NULL

### 4.2 Integrity & Privacy Controls
- `BEFORE INSERT` trigger validates:
  1. Caller/coach holds an **active** `coach_customer_assignments` row with `customer_id` in the same `(organization_id, branch_id)`.
  2. Linked `food_entry_id` belongs to `customer_id` and has `upload_status = 'validated'` (cannot attach new feedback to rejected/deleted photos).
  3. Linked `wellness_log_id` belongs to `customer_id`.
- **Tone & Product Guardrail:** Coach feedback UI displays a subtle coaching prompt (*"Share supportive, educational guidance — avoid diagnostic claims or judgmental language"*). No diagnosis tags, calorie prescriptions, or weight-loss grading controls exist.
- **Visibility:**
  - Customer: reads own feedback + can update **only `read_at`** (enforced via column/trigger guard).
  - Assigned Coach: reads & inserts feedback for actively assigned customers only; may edit own message text (never `customer_id`/`coach_id`).
  - **Branch Admin, Org Admin, Org Owner:** **NO access** to `coach_feedback` rows (default deny).
- **Notifications (hook for M5):** Only generic privacy-safe lock-screen copy (*"You have new feedback from your coach"* — never meal details or reflection text).

---

## 5. Mobile Offline Sync Architecture (`OD-15`)

### 5.1 Offline-Supported vs Online-Only Matrix

| Feature / Operation | Offline Mode | Reason |
|---|---|---|
| View previously loaded wellness history | **Supported** | Read from encrypted user-scoped local cache |
| Log hydration (`ml`) | **Supported** | Queued with client UUID v4 |
| Log activity (minutes + optional steps) | **Supported** | Queued with client UUID v4 |
| Log sleep (hours + minutes) | **Supported** | Queued with client UUID v4 |
| Create / complete daily habits | **Supported** | Queued with client UUID v4 |
| Submit wellness check-in & reflection | **Supported** | Queued with client UUID v4 |
| Food Gallery photo capture/upload & view | **Online-Only** | Quota lock, magic-byte validation, private signed URLs |
| Coach feedback (read live / send) | **Online-Only** | Real-time active coach assignment enforcement |
| Memberships, purchases & renewals | **Online-Only** | Server-verified payment lifecycle (`OD-01`/`OD-02`) |
| Club session bookings | **Online-Only** | Atomic capacity locking (`OD-12`) |
| Account, profile & permission changes | **Online-Only** | Auth & RBAC integrity |

When offline, online-only screens display a calm, clear offline notice with retry control — never silently failing or queuing unsupported mutations.

### 5.2 Encrypted Local Store & Queue Schema
- **Encryption:** Local wellness cache and mutation queue stored in an encrypted database (SQLite/Drift or encrypted local vault via AES-256-GCM) whose random 256-bit key is generated on first login and persisted exclusively in `flutter_secure_storage` (**Android Keystore** / **iOS Keychain**).
- **Strict User Scoping:** Every row includes `owner_user_id`; all repository queries filter strictly by the currently authenticated `auth.currentUser.id`.
- **Queue Table `offline_wellness_queue`:**
  - `local_id` (`TEXT` PK — matches entity client UUID v4 or mutation ID)
  - `owner_user_id` (`TEXT` NOT NULL)
  - `entity_type` (`daily_log` | `hydration` | `activity` | `habit` | `habit_completion`)
  - `operation` (`upsert` | `soft_delete`)
  - `log_date` (`TEXT` `YYYY-MM-DD`, NULL for `habit` definitions)
  - `payload_json` (`TEXT` — encrypted inside store)
  - `client_created_at` (`TEXT` ISO-8601 UTC)
  - `client_updated_at` (`TEXT` ISO-8601 UTC)
  - `sync_status` (`pending` | `syncing` | `synced` | `failed`)
  - `retry_count` (`INTEGER` DEFAULT `0`)
  - `last_error_code` (`TEXT` NULL — e.g., `NETWORK_ERROR`, `WINDOW_EXPIRED`, `VALIDATION_ERROR`)
  - `last_error_message` (`TEXT` NULL)
  - `synced_at` (`TEXT` NULL — server timestamp)

### 5.3 Synchronization Lifecycle
1. **Trigger points:** Connectivity restored (`connectivity_plus`), app resumed to foreground, pull-to-refresh, or user tapping **Retry sync**.
2. **Batch dispatch:** Serialized single-flight lock sends up to **50** pending items in chronological `client_created_at` order to `POST /wellness-sync` (authenticated online customer JWT).
3. **Visible UI states:**
   - `pending` — subtle warm-orange clock badge (*"Saved on device — waiting to sync"*)
   - `syncing` — subtle progress indicator
   - `synced` — synced timestamp / clean state (local queue entry pruned after cache refresh; history cache retained)
   - `failed` — clear inline error badge (*"Couldn't sync — tap to retry"* or *"Entry is older than 7 days and can't be saved"* for `WINDOW_EXPIRED`)
4. **Retry backoff:** Transient errors (`5xx` / timeout) retry with exponential backoff (`5s → 15s → 60s → 5m`, capped). Non-retryable validation errors (`WINDOW_EXPIRED`, `VALIDATION_ERROR`) transition immediately to `failed` without infinite retry loops.
5. **Logout wipe (mandatory security rule):**
   - Before signing out, if any `pending` / `failed` items exist, prompt user: *"You have N unsynced wellness entries. Logging out will erase them from this device."* (Cancel to stay online & sync, or Confirm logout.)
   - On sign-out (or session revocation/forced auth loss), **immediately purge** all local encrypted wellness history rows, all queue entries, and destroy/rotate the user's local encryption key so zero sensitive data remains readable on device.

---

## 6. Explicit Conflict-Resolution Strategy (`OD-15`)

Applied atomically inside `POST /wellness-sync` (wrapping `service_role` RPC `fn_sync_wellness_batch` after verifying caller JWT and deriving `organization_id`, `branch_id`, and `customer_id` exclusively from server records):

| Entity | Identity Key | Conflict Rule | Duplicate Handling | Out-of-Window (`log_date` < today-7 or > today) |
|---|---|---|---|---|
| `wellness_hydration_entries` | `id` (client UUID v4) | **Append-only merge**; soft-delete tombstone (`deleted_at IS NOT NULL`) **always wins** over non-deleted edits | Same `id` + same state → `duplicate_ignored` (HTTP 200 per-item, returns server `synced_at`) | Rejected per-item: `status: 'failed'`, `error_code: 'WINDOW_EXPIRED'` |
| `wellness_activity_entries` | `id` (client UUID v4) | **Append-only merge**; soft-delete tombstone (`deleted_at IS NOT NULL`) **always wins** over non-deleted edits | Same `id` + same state → `duplicate_ignored` | Rejected per-item: `status: 'failed'`, `error_code: 'WINDOW_EXPIRED'` |
| `daily_wellness_logs` | `(customer_id, log_date)` | **Last-Write-Wins (LWW)** comparing `client_updated_at` (clamped if >5 min ahead of server clock); tie goes to server | Older `client_updated_at` returns `duplicate_ignored` + winning server row so client reconciles | Rejected per-item: `status: 'failed'`, `error_code: 'WINDOW_EXPIRED'` |
| `wellness_habits` | `id` (client UUID v4) | **LWW** on `title`, `sort_order`, `is_archived` via `client_updated_at` | Same `id` older timestamp → `duplicate_ignored` | N/A (not date-bound) |
| `wellness_habit_completions` | `(habit_id, log_date)` | **LWW** on `is_completed` via `client_updated_at` | Older timestamp returns `duplicate_ignored` + winning server state | Rejected per-item: `status: 'failed'`, `error_code: 'WINDOW_EXPIRED'` |

**Clock-skew protection:** `effective_client_updated_at = LEAST(payload.client_updated_at, now() + interval '5 minutes')`. Server `synced_at` is **always** `now()`.

---

## 7. RLS, Storage & Security Test Plan

### 7.1 pgTAP Database Tests (`supabase/tests/0006_m3_wellness_and_food_gallery.test.sql`)
1. Every M3 table (`daily_wellness_logs`, `wellness_hydration_entries`, `wellness_activity_entries`, `wellness_habits`, `wellness_habit_completions`, `food_gallery_entries`, `coach_feedback`) has RLS enabled.
2. Customer can insert/read/update own wellness entries for `today` and `today - 7`.
3. DB trigger rejects inserts/updates for `today - 8` (`WELLNESS_WINDOW_EXPIRED`) and `today + 1` (`WELLNESS_FUTURE_DATE_NOT_ALLOWED`).
4. Customer cannot insert wellness rows with another customer's `customer_id`, another `branch_id`, or link a `habit_id` owned by another user.
5. `v_daily_wellness_summary` accurately sums multi-entry hydration/activity (excluding soft-deleted entries), optional steps, and habit counts.
6. **Zero admin visibility:** `branch_admin` (`aal2`), `org_admin` (`aal2`), and `org_owner` (`aal2`) select **0 rows** from `daily_wellness_logs`, `wellness_*`, `food_gallery_entries`, and `coach_feedback`.
7. **Coach isolation (`OD-04`):** Assigned coach reads assigned customer's wellness logs, validated food metadata, and feedback; **unassigned coach** in the same branch reads **0 rows**; coach in another branch reads **0 rows**; coach cannot insert feedback for unassigned customer or deleted photo.
8. Customer cannot directly insert/update `food_gallery_entries.upload_status = 'validated'` or spoof `file_size_bytes` > 8 MB or disallowed MIME types.
9. `food-gallery-private` bucket exists with `public = false`, `file_size_limit = 8388608`, and `allowed_mime_types = ['image/jpeg','image/png','image/webp']`.
10. Direct `storage.objects` SELECT for `food-gallery-private` returns **0 rows** for `branch_admin`, `org_admin`, `org_owner`, unassigned coach, and other customers.
11. `coach_feedback` polymorphic CHECK rejects invalid combinations; customer can update `read_at` but cannot alter `message`.
12. `fn_sync_wellness_batch` enforces UUID dedup, soft-delete tombstone winning, LWW clock-skew clamp, and `WINDOW_EXPIRED` per-item error without rolling back valid sibling items.

### 7.2 Deno Edge Function Tests (`supabase/functions/*/*.test.ts`)
1. `media-create-upload-url`: allows JPEG/PNG/WebP ≤ 8 MB; rejects SVG/PDF/HTML, > 8 MB, and the **6th photo on the same branch-local day** (including concurrent requests).
2. `media-finalize-upload`: accepts valid JPEG/PNG/WebP magic bytes and sets `expires_at = +90d` + SHA-256; rejects SVG/HTML/executable bytes disguised with `.jpg` / `image/jpeg` header and deletes the uploaded object immediately.
3. `media-create-view-url`: allows owner and actively assigned coach (writes `security` audit log with zero signed URL stored); denies `branch_admin`, `org_admin`, `org_owner`, and unassigned coach with HTTP `403`.
4. `media-delete-food-photo`: allows owner only; deletes binary object and sets `deletion_reason = 'customer_deleted'`, `storage_path = NULL`; rejects coach/admin with HTTP `403`.
5. `food-gallery-retention-job`: rejects missing/invalid cron secret (`401`/`403`); purges entries past `90d` (`retention_90d`) and abandoned uploads `>24h` (`abandoned_upload`); leaves active <90d photos untouched; handles retries cleanly if storage removal fails.
6. `wellness-sync`: derives `customer_id`/`branch_id` from JWT (ignores spoofed IDs); handles batch dedup, tombstone-wins, LWW tie-break, `WINDOW_EXPIRED`, and malformed payload `422`.

### 7.3 Flutter Unit & Widget Tests (`apps/mobile/test/`)
1. Wellness tracker form accepts any subset of optional fields with date only; disables editing for entries older than 7 days with clear read-only badge.
2. Hydration & activity support multiple daily entries and auto-compute totals matching `v_daily_wellness_summary`.
3. Offline queue encrypts/scopes items strictly by `owner_user_id`; switching users never exposes prior user's cached entries.
4. Logout wipes encrypted cache & queue (and warns when unsynced entries exist).
5. Sync badges render `pending`, `syncing`, `synced`, and `failed` (`WINDOW_EXPIRED` vs retryable network error).
6. Food Gallery & Coach Feedback screens show online-only gating when offline and display supportive/educational coaching copy without diagnostic or calorie/weight-loss language.

---

## 8. Migration Sequence & Staged Execution Order

Continuing from M2 (`20261221001400`):

| Order | Migration File | Contents |
|---|---|---|
| **1** | `20261222001500_m3_wellness_enums_and_tracker.sql` | `wellness_checkin_status` enum; `daily_wellness_logs`, `wellness_hydration_entries`, `wellness_activity_entries`, `wellness_habits`, `wellness_habit_completions`; `v_daily_wellness_summary` (`security_invoker = true`); indexes |
| **2** | `20261222001600_m3_food_gallery_and_feedback.sql` | `food_gallery_entries` (`photo_date`, 8 MB check, MIME allowlist, `expires_at` 90d, `deletion_reason`); `coach_feedback` (polymorphic CHECK); indexes |
| **3** | `20261222001700_m3_rls_and_triggers.sql` | 7-day edit window trigger, cross-owner/habit validation trigger, coach-feedback integrity trigger, strict RLS policies on all M3 tables (zero admin/owner access) |
| **4** | `20261222001800_m3_storage_food_gallery_bucket.sql` | Private `food-gallery-private` bucket (`public = false`, 8 MB, JPEG/PNG/WebP) + strict default-deny `storage.objects` policies |
| **5** | `20261222001900_m3_wellness_and_media_rpcs.sql` | `service_role`-only RPCs: `fn_reserve_food_gallery_slot` (serialized 5/day lock), `fn_sync_wellness_batch` (dedup/tombstone/LWW/7-day window) |

### Staged Implementation (Starts Only After Approval)
- **Stage M3.1:** Migrations `0015`–`0019`, `seed.sql` synthetic wellness/food fixtures (no real PII), pgTAP test suite `0006_m3_wellness_and_food_gallery.test.sql`, type regeneration.
- **Stage M3.2:** Shared magic-byte/EXIF utilities + Edge Functions (`media-create-upload-url`, `media-finalize-upload`, `media-create-view-url`, `media-delete-food-photo`, `food-gallery-retention-job`, `wellness-sync`) + Deno tests.
- **Stage M3.3:** Flutter encrypted local wellness store, offline sync queue manager, logout wipe, and Daily Wellness Tracker UI + Flutter tests.
- **Stage M3.4:** Flutter Private Food Gallery (online-only camera/picker, EXIF strip, 5/day counter, 90d notice, delete) + Assigned Coach Wellness & Educational Feedback workspace + Flutter tests.
- **Stage M3.5:** Full local verification (pgTAP + Deno + Vitest/Next build + Flutter analyze/test), open PR into `development`, confirm 4/4 GitHub Actions CI green, merge.

---

## 9. Related Documents

- [PROJECT_RULES.md](PROJECT_RULES.md)
- [PRD.md](PRD.md)
- [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md)
- [PERMISSIONS.md](PERMISSIONS.md)
- [SECURITY.md](SECURITY.md)
- [API_DOCUMENTATION.md](API_DOCUMENTATION.md)
- [ARCHITECTURE.md](ARCHITECTURE.md)
