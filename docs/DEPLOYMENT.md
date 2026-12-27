# PARIVARTAN — Deployment, Environments & Operations Guide

> **Status:** Draft v1.1 — Provisional `OD-16` stack set (Supabase Cloud, Vercel, FCM, GitHub); final region, vendor contracts, and cross-border terms require pre-production verification.

---

## 1. Environment Strategy

Maintain three strictly isolated environments. **Never share databases, storage buckets, Firebase projects, payment keys, or customer data across environments.** All production accounts and billing ownership must remain directly under **PARIVARTAN** (never vendor/developer personal accounts).

| Environment | Purpose | Data | Payment Mode |
|---|---|---|---|
| **Local / Dev** | Feature development & automated tests | Synthetic seed data only (`supabase/seed/`) | Mock / Test sandbox |
| **Staging** | QA, UAT, integration & webhook testing, security checks | Synthetic / anonymized test accounts | Gateway sandbox |
| **Production** | Live customer, coach, and admin traffic | Live organization data (encrypted, backed up) | Gateway live |

---

## 2. Hosting Components (Target Topology — `OD-16`)

| Component | Recommended Target (`OD-16` to confirm) | Notes |
|---|---|---|
| **Database, Auth, Storage, Edge Functions** | Supabase Cloud — prefer supported **India region** (e.g., `ap-south-1`, subject to availability, DPA/contractual terms & cross-border review before launch) | PITR & daily backups enabled in Production; ≤90d backup expiry target (`OD-14`) |
| **Web Admin Dashboard (Next.js)** | Vercel (HTTPS, custom domain, strict per-environment env scoping; PARIVARTAN-owned team/billing) | Zero `service_role` env vars exposed to client |
| **Mobile App — Android (primary)** | Google Play Console (Internal → Closed → Production tracks) | Signed via Play App Signing; Android App Bundle (`.aab`) |
| **Mobile App — iOS (compatible)** | Apple App Store Connect (TestFlight → Production) | Built on macOS/CI runner; APNs key uploaded to Firebase FCM |
| **Push Notifications** | Firebase Cloud Messaging (HTTP v1 API) | Separate Firebase projects for staging and production |
| **CI/CD & Source Control** | GitHub (`jatinjadoun324/parivartan-wellness-centre`, private) + GitHub Actions | Branch protection on `main`; PR reviews required |

---

## 3. Environment Variables Template

Commit **only** `.env.example` with empty placeholders. Never commit `.env`, keystores, or service account JSON files.

### 3.1 Supabase Edge Functions (Secrets Vault)
- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY` *(server-only)*
- `SUPABASE_ANON_KEY`
- `PAYMENT_GATEWAY_PROVIDER` (`OD-01`)
- `PAYMENT_GATEWAY_KEY_ID`
- `PAYMENT_GATEWAY_KEY_SECRET`
- `PAYMENT_GATEWAY_WEBHOOK_SECRET`
- `FCM_PROJECT_ID`
- `FCM_SERVICE_ACCOUNT_JSON`
- `CRON_SHARED_SECRET`
- `ALLOWED_WEB_ORIGINS`

### 3.2 Web Admin (`apps/web`)
- `NEXT_PUBLIC_SUPABASE_URL`
- `NEXT_PUBLIC_SUPABASE_ANON_KEY`
- `NEXT_PUBLIC_APP_ENV` (`development` | `staging` | `production`)
- *(No `SUPABASE_SERVICE_ROLE_KEY` needed in Next.js client or public bundle.)*

### 3.3 Mobile App (`apps/mobile`, via `--dart-define-from-file`)
- `SUPABASE_URL`
- `SUPABASE_ANON_KEY`
- `APP_ENV`
- Firebase platform config files (`google-services.json`, `GoogleService-Info.plist`) scoped per environment flavor (dev/staging/prod). Note: verify Android/iOS package/bundle IDs before store creation.

---

## 4. Database Migration & Local Testing Workflow

Local Supabase runs via Docker Desktop + Supabase CLI (`supabase/config.toml`). GitHub Actions CI (`.github/workflows/ci.yml`) automatically runs the same `supabase start`, `supabase db reset`, `supabase test db`, and Deno Edge Function checks on pull requests and pushes to `main` and `development`.

1. Create a new migration locally: `supabase migration new <descriptive_name>`.
2. Start local Supabase (requires Docker Desktop running): `supabase start`.
3. Test against clean local database: `supabase db reset` (runs all migrations + synthetic seeds).
4. Run RLS & invariant tests: `supabase test db` (pgTAP).
5. Regenerate TypeScript types (and Dart models if generated) and commit with the migration.
6. Open PR → CI validates migration cleanliness & tests automatically.
7. Apply to **Staging** automatically on merge to `staging` (or release tag) via `supabase db push` with backup check.
8. Apply to **Production** via gated manual approval workflow (`supabase db push`) — **expand-and-contract** pattern for breaking schema changes so older mobile app versions continue working during rollout.

---

## 5. CI/CD Pipeline Blueprint (`.github/workflows/`)

### Pull Request Checks
1. **Secret scanning** (blocks leaked keys/tokens).
2. **Supabase:** `supabase start` → apply migrations → run pgTAP RLS & booking/payment tests → fail if any `public` table lacks RLS.
3. **Edge Functions:** Deno lint, type check, unit tests (webhook HMAC, idempotency, upload validation).
4. **Web Admin:** `eslint`, `tsc --noEmit`, unit tests, `next build`.
5. **Mobile:** `flutter analyze`, `dart format --output=none --set-exit-if-changed .`, unit/widget tests, Android debug/profile build check (+ iOS build check on macOS runner).

### Release Flows
- **Staging:** Deploy migrations → Edge Functions → Web Admin staging → Android Internal Testing build (+ TestFlight when macOS runner configured).
- **Production:** Require manual approval, passing Staging smoke tests, verified backup, and migration compatibility review before promoting.

---

## 6. Mobile Platform Readiness (Android-First + iOS)

- **Flavors / Environments:** `dev`, `staging`, `prod` with distinct application IDs / bundle IDs so test and prod apps can coexist on one device.
- **Android:**
  - Target current Google Play required API level.
  - Runtime permissions requested contextually (`POST_NOTIFICATIONS` on Android 13+, camera/photo picker via Android Photo Picker without broad storage permissions).
  - Secure token storage via Android Keystore.
  - Release signing keystore stored strictly outside Git with backed-up credentials.
- **iOS Compatibility:**
  - Camera, Photo Library, and Push Notifications usage strings configured in `Info.plist`.
  - APNs Auth Key (`.p8`) configured in Firebase Console for FCM iOS delivery.
  - Universal Links / deep link configuration aligned with GoRouter routes.
  - Secure token storage via iOS Keychain.
  - Account deletion entry point accessible in-app (App Store requirement and `PROJECT_RULES.md` requirement).

---

## 7. Scheduled Jobs

| Job | Frequency | Edge Function / Routine | Purpose |
|---|---|---|---|
| Membership Expiry Sweep | Every 15–60 min (or daily per `OD-02`) | `membership-expiry-job` | Expire overdue active memberships & queue reminders |
| Payment Reconciliation | Daily (+ retry backoff for pending) | `payment-reconcile` | Recover missed webhooks / expire stale orders |
| Notification Dispatch | Every 1 min (or queue trigger) | `notifications-dispatch` | Deliver queued FCM push notifications & clean invalid tokens |
| Pending Upload Cleanup | Daily | Cleanup job | Remove abandoned `pending_upload` objects older than TTL |
| Deletion Purge Execution | Daily | `account-deletion-execute` | Fulfill deletion requests past grace period (`OD-14`) |
| Export Purge | Hourly | Cleanup job | Delete expired files in `exports-private` |

---

## 8. Monitoring, Backups & Recovery

- **Backups:** Daily automated PostgreSQL backups + Point-in-Time Recovery (PITR) enabled in Production. Storage lifecycle/backup policy documented prior to launch.
- **Restore Drill:** Test restoring a production-like staging backup at least once before M7 launch and periodically thereafter.
- **Alerting Thresholds (to configure in M6/M7):**
  - Payment webhook failure rate > 0 or invalid HMAC spike.
  - Unreconciled `pending` orders older than threshold.
  - Edge Function 5xx error spikes.
  - Scheduled job missed runs.
  - Elevated unauthorized (403) signed-URL requests.
- **Rollback Plan:**
  - Web Admin: instant rollback to previous deployment.
  - Edge Functions: redeploy previous version tag.
  - Database: backward-compatible forward-fix migration (never destructive down-migration on live financial data); restore from backup/PITR only for catastrophic incidents.
  - Mobile: staged rollout (10% → 25% → 50% → 100%) with force-update flag only for critical security fixes.

---

## 9. Key Rotation & Incident Response

- Rotate `SUPABASE_SERVICE_ROLE_KEY`, payment gateway secrets, and FCM service account credentials immediately on any suspected leak or team member offboarding.
- First `org_owner` account bootstrapped via controlled one-time script; disable bootstrap path after setup.
- Incident steps: **Contain** (revoke compromised keys/accounts) → **Assess** (inspect `audit_logs`, webhook logs, Auth logs) → **Remediate** (patch & verify) → **Notify** (per legal obligations in `OD-14`) → **Post-mortem**.

---

## 10. Pre-Launch Checklist (M7 Gate)

- [ ] All blocking `OD-*` decisions signed off (especially `OD-01`, `OD-03`, `OD-09`, `OD-14`, `OD-16`).
- [ ] All `public` tables have RLS enabled & automated isolation tests pass.
- [ ] All customer/personal Storage buckets verified `public = false`.
- [ ] Mandatory MFA (`aal2`) verified for `org_owner`, `org_admin`, and `branch_admin`.
- [ ] Live Razorpay webhook HMAC verification & small end-to-end test payment completed (NO refund workflow — `OD-03`).
- [ ] FCM push notifications verified on real Android and iOS devices.
- [ ] Backups, PITR, and restore drill verified.
- [ ] Privacy Policy, Terms of Service, and Account Deletion flow verified for Play Store / App Store review.
- [ ] Zero secrets in Git history or client bundles.

---

## 11. Related Documents

- [PROJECT_RULES.md](PROJECT_RULES.md)
- [PRD.md](PRD.md)
- [ARCHITECTURE.md](ARCHITECTURE.md)
- [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md)
- [PERMISSIONS.md](PERMISSIONS.md)
- [SECURITY.md](SECURITY.md)
- [API_DOCUMENTATION.md](API_DOCUMENTATION.md)
