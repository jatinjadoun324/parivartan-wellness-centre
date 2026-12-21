# Supabase Edge Functions

Privileged backend operations run here (Deno / TypeScript). Never expose `SUPABASE_SERVICE_ROLE_KEY`, payment gateway secrets, or FCM credentials to mobile or web clients.

## Current Functions (M0–M1.2)
- `health/` — Runtime sanity check (zero secrets / zero DB access).
- `admin-invite-user/` — Invite-only onboarding (`OD-07`), enforces `OD-06` role/branch hierarchy + `aal2` MFA.
- `admin-revoke-invite/` — Revokes pending invitations and suspends unaccepted accounts.
- `admin-manage-role/` — Grants/revokes relational `user_role_assignments` (last `org_owner` protected by DB trigger).
- `coach-assignment-manage/` — Atomically assigns/reassigns a customer's single active coach (`fn_assign_or_reassign_coach`, full history preserved).
- `_shared/` — Strict CORS allowlist, error envelope, JWT/MFA/role guards, pure RBAC hierarchy rules, audit writer, input validators, and Deno unit tests.

## Planned Functions (See `docs/API_DOCUMENTATION.md`)
- M2: `payment-create-order`, `payment-webhook`, `payment-reconcile`, `membership-create-manual`, `membership-freeze-manage`, `membership-schedule-downgrade`, `membership-auto-renew`, `membership-expiry-job` *(no refund endpoint — `OD-03`)*
- M3: `media-create-upload-url`, `media-finalize-upload`, `media-create-view-url`
- M5: `branch-transfer-process`, `notifications-dispatch`
- M6: `account-deletion-request`, `account-deletion-execute`
