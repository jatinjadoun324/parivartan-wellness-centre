# Supabase Edge Functions

Privileged backend operations run here (Deno / TypeScript). Never expose `SUPABASE_SERVICE_ROLE_KEY`, payment gateway secrets, or FCM credentials to mobile or web clients.

## Current Functions (M0)
- `health/` — Runtime sanity check (zero secrets / zero DB access).
- `_shared/` — Strict CORS allowlist, standard error envelope, auth/MFA guard scaffolds.

## Planned Functions (See `docs/API_DOCUMENTATION.md`)
- M1: `admin-invite-user`, `account-deletion-request`
- M2: `payment-create-order`, `payment-webhook`, `payment-reconcile`, `membership-create-manual`, `membership-renew`, `payment-refund`, `membership-expiry-job`
- M3: `media-create-upload-url`, `media-finalize-upload`, `media-create-view-url`
- M5: `branch-transfer-process`, `notifications-dispatch`
- M6: `account-deletion-execute`
