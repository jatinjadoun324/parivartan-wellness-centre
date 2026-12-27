# PARIVARTAN — Security & Privacy Architecture

> **Status:** Draft v1.0 — Mandatory baseline enforced prior to any production deployment.  
> **Aligned with:** [PROJECT_RULES.md](PROJECT_RULES.md), [PERMISSIONS.md](PERMISSIONS.md), [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md), [ARCHITECTURE.md](ARCHITECTURE.md).

---

## 1. Security Objectives

1. Protect sensitive customer wellness data, private meal photographs, and personal identifiers from unauthorized access.
2. Prevent financial fraud, forged membership activations, and duplicate charges.
3. Enforce strict tenant (`organization_id`) and multi-location (`branch_id`) isolation inside PostgreSQL.
4. Ensure full accountability for privileged and financial actions through tamper-resistant audit logs.
5. Support privacy-compliant account deletion and data minimization (`OD-14`).

---

## 2. Threat Model & Key Risks

| ID | Threat | Attack Vector | Severity | Controls |
|---|---|---|---|---|
| **T-01** | Cross-branch / cross-user data exposure (IDOR) | Guessing UUIDs via PostgREST or Edge Functions | Critical | Default-deny RLS on all tables, composite FKs, pgTAP isolation test suite |
| **T-02** | Frontend payment forgery | Calling API or manipulating redirect callback to activate membership | Critical | Server-created `payment_orders`, HMAC-verified webhooks, amount/currency matching, idempotency |
| **T-03** | Private food gallery leak | Public bucket URL, cached share link, or unauthorized coach request | Critical | `public = false` buckets, randomized UUID paths, Edge Function auth check, 120s signed URLs, EXIF stripping |
| **T-04** | Malicious file upload (XSS / malware / polyglot) | Uploading SVG/HTML/executable disguised as `.jpg` | High | Allowlist MIME (`jpeg`/`png`/`webp`), magic-byte inspection, max size cap, reject SVG, SHA-256 checksum |
| **T-05** | Privilege escalation | Self-modifying role/branch in `profiles` or JWT `user_metadata` | Critical | Roles stored only in `user_role_assignments`; no client write grants; EF hierarchy checks |
| **T-06** | Compromised admin credentials | Phishing or password reuse on Web Admin Dashboard | Critical | **Mandatory MFA (`aal2`)** enforced in both Next.js middleware and PostgreSQL RLS |
| **T-07** | Secret leakage | Committing `service_role`, gateway, or FCM keys to Git / client bundle | Critical | Zero `NEXT_PUBLIC_` privileged vars, Edge Function-only secrets, CI secret scanning, `.env` gitignored |
| **T-08** | Replay / duplicate webhook or double point award | Retrying webhook or booking completion request | High | Unique constraints (`provider_event_id`, `provider_payment_id`, `idempotency_key`) + DB transactions |
| **T-09** | Race condition overbooking | Concurrent session bookings for last available slot | Medium | `SELECT ... FOR UPDATE` row locking inside PostgreSQL booking RPC |
| **T-10** | Audit log tampering | Malicious/accidental modification or deletion of logs | High | Revoked `UPDATE`/`DELETE` grants + `prevent_mutation()` trigger |
| **T-11** | Push notification privacy leak | Displaying sensitive health/food details on locked phone screens | Medium | Generic lock-screen push bodies (e.g., "You have new feedback from your coach") |
| **T-12** | Production PII leaking into dev/test | Copying prod DB dump to local/staging | Critical | Strictly forbidden; synthetic seed scripts only (`supabase/seed/`) |

---

## 3. Authentication & Session Security

- **Identity Provider:** Supabase Auth.
- **Onboarding & Auth Methods (`OD-07` resolved):** **Invite-only email/password authentication** for the initial release. Set `enable_signup = false` in `supabase/config.toml` and in hosted Supabase Auth dashboard settings so unrestricted public registration is blocked at the API level (not just hidden in the UI). Google, Apple, and phone OTP auth are deferred.
- **Password Policy:** Enforce minimum length (≥ 10 characters recommended), complexity guidelines, and leaked-password protection in Supabase Auth settings.
- **MFA Policy:**
  - `org_owner`, `org_admin`, `branch_admin`: **Mandatory TOTP MFA (`aal2`)** enforced both in Next.js middleware/layouts and inside PostgreSQL RLS helper functions (`app_private.is_mfa_verified()`).
  - `coach`: Strongly recommended (optional in initial release; revisit before M7).
  - `customer`: Optional opt-in MFA.
- **Global Security Settings (`OD-06` resolved):** Only `org_owner` (`aal2`) may modify organization-level configuration, security policies, or `org_owner`/`org_admin` role assignments. `branch_admin` is explicitly denied.
- **Session Storage:**
  - **Web Admin:** HTTP-only, `Secure`, `SameSite=Lax` cookies via `@supabase/ssr`. Never store tokens in `localStorage`.
  - **Mobile (Flutter):** Encrypted keystore (`EncryptedSharedPreferences` / Android Keystore on Android, Keychain on iOS).
- **Token Revocation & Role Deactivation:** Revoking `user_role_assignments.is_active` immediately cuts off RLS access even before the short-lived JWT expires. Short JWT expiry recommended (e.g., 15–60 min with rotating refresh tokens).

---

## 4. Database & RLS Security Controls

1. **RLS Enabled Everywhere:** Every table in `public` has `ALTER TABLE ... ENABLE ROW LEVEL SECURITY` (and `FORCE ROW LEVEL SECURITY` where appropriate). CI runs a verification check that fails if any table lacks RLS.
2. **Default Deny:** No permissive policy means zero access. Never create `USING (true)` policies on user, financial, or health tables.
3. **Hardened `SECURITY DEFINER` Functions:** Always placed in non-exposed `app_private` schema (or strictly audited RPCs), with `SET search_path = ''`, explicit role/branch/auth checks at the top, and revoked `PUBLIC` execute privileges.
4. **Column-Level & Trigger Guards:** Users cannot alter immutable foreign keys (`organization_id`, `branch_id`, `customer_id`), financial snapshots, or audit fields even on rows they can update.
5. **No `service_role` in Clients:** Edge Functions use `service_role` **only after** validating the caller's JWT and permissions (except external webhooks, which verify cryptographic HMAC signatures instead).
6. **Parameterized Queries:** Never concatenate untrusted user input into SQL strings.

---

## 5. Secrets & Key Management

| Secret / Credential | Where Allowed | Where Forbidden |
|---|---|---|
| `SUPABASE_URL`, `SUPABASE_ANON_KEY` (publishable) | Mobile build config, Web public env | Must NOT be treated as a security boundary (RLS protects data) |
| `SUPABASE_SERVICE_ROLE_KEY` | Supabase Edge Functions server env only | Mobile app, Web client bundle, `NEXT_PUBLIC_*`, Git |
| Payment Gateway API Secret & Webhook Secret (`OD-01`) | Supabase Edge Functions secrets vault | Mobile, Web, Git |
| Firebase Service Account JSON (FCM HTTP v1) | Supabase Edge Functions secrets vault | Mobile, Web, Git |
| Mobile Signing Keystores / Provisioning Profiles | CI/CD encrypted secrets & secure owner vault | Git |

- Enforce **separate** Supabase projects, Firebase projects, and payment sandbox/live keys for `dev`, `staging`, and `production`.
- Enable GitHub secret scanning & push protection (plus pre-commit secret checks) in CI.
- Document key rotation procedures in [DEPLOYMENT.md](DEPLOYMENT.md).

---

## 6. File Upload & Private Storage Security

- **All personal buckets are strictly private (`public = false`)** — no public URLs.
- **Food Gallery Policy (`OD-09` resolved):** Max **5 photos/customer/day**, max **8 MB** (`8,388,608` bytes), **90-day retention** with automated purge + customer-initiated immediate deletion. **Branch Admin, Org Admin, and Org Owner have NO access.** Uploaded photos are **never used for AI model training**.
- **Upload Allowlist (`food-gallery-private`):** JPEG, PNG, WebP only. **SVG, HTML, PDF, JS, and executables are rejected.**
- **Validation Pipeline (in `media-finalize-upload`):**
  1. Verify file exists at the server-generated path.
  2. Enforce max byte limit (server-checked, not client-declared).
  3. Inspect **magic bytes** to confirm actual file type matches declared MIME type.
  4. Compute and persist `sha256_checksum`.
  5. Strip EXIF metadata (especially GPS coordinates & camera serials) during processing/compression.
  6. Quarantine/delete immediately if any check fails.
- **Signed URLs:** Short TTL (120s for food photos/receipts, max 300s). Never persist signed URLs in database tables or push payloads.
- **Caching:** Do not save decrypted food gallery photos to public device photo rolls/external storage.
- **Storage RLS:** Mirror database permissions; clients cannot list bucket contents across users or craft arbitrary object paths.

---

## 7. Payment Security Controls

- All checkout orders are created server-side using authoritative prices from `membership_plans`.
- Payment webhooks verify **HMAC signature over raw request body** using constant-time comparison before parsing/processing.
- Timestamp/replay tolerance verified if supported by gateway.
- Amount, currency, `provider_order_id`, and `payment_status = captured` must match server records before activating membership.
- Never store raw PAN/CVV/card numbers anywhere in PARIVARTAN databases, logs, or analytics.
- **NO Refund Policy (`OD-03`):** Zero refund endpoints or tables are exposed for memberships.
- Daily reconciliation job detects orphaned/delayed payments and alerts operations.

---

## 8. Web & API Hardening

- **CORS:** Strict origin allowlist on Edge Functions (never `*` with credentials).
- **Security Headers (Next.js):** `Strict-Transport-Security`, `Content-Security-Policy`, `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin`, `Permissions-Policy`.
- **Input Validation:** Strict runtime schema validation (e.g., Zod in Edge Functions / Next.js; typed validators in Flutter) + DB `CHECK` constraints.
- **Rate Limiting:** Protect auth endpoints, upload URL issuance, checkout creation, notification broadcasts, and export endpoints against abuse (gateway/Edge Function rate limiter).
- **Error Handling:** Return sanitized error codes/messages to clients; log full structured diagnostics server-side with `request_id` (zero stack traces or SQL errors exposed to end users).

---

## 9. Audit Logging

### Events Mandatory to Audit
- Authentication anomalies / MFA enrollment & reset (via Auth logs + app events).
- Role grants, revocations, and user invitations/suspensions.
- Branch creation, archival, and customer branch transfers.
- Manual membership creation, renewals, cancellations, pauses, and plan price changes.
- Online payment verification failures and manual membership backdating (especially >7d `org_owner` approvals).
- Sensitive cross-user access to private customer food photos (by coach or policy-approved admin).
- Account deletion requests, approvals, and completions.
- Broadcast notifications and bulk data exports.

### Log Protection & Visibility Scoping
- `audit_logs` is append-only (UPDATE/DELETE blocked via DB trigger & revoked grants).
- Every log carries a typed `log_category` (`operational`, `security`, `auth`, `ownership`, `system`). `branch_admin` RLS permits reading **only** `operational` events in their assigned branch excluding `org_owner`/`org_admin` actions. `org_owner` retains full org-wide audit visibility.
- Redact secrets, tokens, passwords, and unnecessary health/photo content from `before_state_jsonb`/`after_state_jsonb`.
- Store `ip_hash` rather than raw IP where feasible; finalize retention window under `OD-14`.

---

## 10. Privacy, DPDP Compliance & Account Deletion Workflow (`OD-14` proposed)

Designed for **India's Digital Personal Data Protection Act, 2023** and **DPDP Rules, 2025**, plus applicable IT, cybersecurity, GST, and accounting requirements. **All retention periods, notice wording, and legal-hold rules are proposed product policies requiring sign-off from an Indian privacy lawyer and CA before production launch.**

1. **Age Eligibility (18+):** Initial customer app eligibility is **18+ only**. Onboarding performs an explicit age-eligibility attestation/check without collecting unnecessary identity documents (no Aadhaar/PAN/ID upload for age gating). Users under 18 are blocked from account creation; minor access remains out of scope pending a separately reviewed parental-consent and child-safety architecture.
2. **Consent & Notice Capture:** Versioned consent records (`user_consents`) + privacy notices covering purpose limitation, data minimization, health/wellness tracking, coach access to private Food Gallery photos, promotional notifications, and withdrawal tracking.
3. **Configurable Retention Schedule (`data_retention_policies`):** Retention is configured **per data category** (never one flat window for every table):
   - Food Gallery photographs: **90 days** (`OD-09`).
   - Operational personal data: until purpose ends or valid deletion fulfillment, subject to legal holds.
   - Applicable security/access logs: **≥ 1 year** where required.
   - GST/accounting/payment/tax-invoice records: statutory period (**incl. CGST §36 where applicable**; confirm exact duration & trigger with CA).
   - Backups: max **90 days** post-deletion via backup lifecycle unless legally held.
4. **Deletion Request (`account-deletion-request`):**
   - Customer submits request from mobile app → `account_deletion_requests` (`status = 'requested'`), `profiles.status = 'pending_deletion'`.
   - **Immediate effect:** account deactivated, active Auth sessions/refresh tokens revoked, device tokens deactivated, and all new bookings, uploads, payments, and normal activity blocked by RLS & RPCs.
5. **Verification & Legal-Hold Review (≤ 7 days):**
   - Privacy operations (`org_admin`/`org_owner`, `aal2`) verify identity/request legitimacy and flag any statutory legal hold (`status = 'in_review'` → `'legal_hold'` or `'verified_pending_purge'`).
6. **Deletion / Anonymization Execution (≤ 30 days via `account-deletion-execute`):**
   - Purges **personal storage objects** (`food-gallery-private`, `avatars-private`, user-scoped `exports-private`), caches, search indexes (when added), and downstream processor references (e.g., FCM tokens).
   - Hard-deletes or irreversibly anonymizes non-retained personal wellness logs, food gallery metadata, habits, coach feedback text (per counsel policy), and notifications.
   - **Minimum statutory retention only:** preserves legally required `payments`, tax invoices, `memberships` financial snapshots, and `audit_logs` linked to a scrubbed tombstone identifier — **never** preserving the full customer profile just to retain financial rows.
   - Disables/deletes the `auth.users` record and records a minimal non-PII completion entry in `account_deletion_requests` & `audit_logs`.
   - Residual encrypted backups expire on the documented ≤90-day lifecycle; restore runbooks must re-apply completed deletion tombstones before re-exposing restored data.

Full state diagram, data inventory, and legal uncertainties live in [M6_IMPLEMENTATION_PLAN.md](M6_IMPLEMENTATION_PLAN.md).

---

## 11. Development & CI Security Checklist

- [ ] No production customer data used in local/dev/staging environments.
- [ ] Dependency vulnerability scanning (Dart pub, npm audit, Dependabot/Snyk).
- [ ] Automated secret scanning on every PR/push.
- [ ] Automated pgTAP tests proving RLS denies cross-user, cross-branch, `aal1` admin, and anon access.
- [ ] Automated payment webhook tests proving invalid HMAC, wrong amount, and duplicate replays are rejected.
- [ ] Pre-release manual security review before M7 production launch.

---

## 12. Related Documents

- [PROJECT_RULES.md](PROJECT_RULES.md)
- [PERMISSIONS.md](PERMISSIONS.md)
- [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md)
- [API_DOCUMENTATION.md](API_DOCUMENTATION.md)
- [DEPLOYMENT.md](DEPLOYMENT.md)
