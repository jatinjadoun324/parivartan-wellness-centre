# PARIVARTAN — Role & Location Permission Matrix

> **Status:** v1.1 — Updated with finalized `OD-04`, `OD-06`, and `OD-07` decisions. Enforced at the **PostgreSQL RLS** and **Edge Function** layers (UI hiding is strictly convenience, never security).  
> **Default Principle:** **Deny by default, least privilege.** Remaining unresolved boundary choices are flagged with `OD-*` IDs and default to the **most restrictive** option until approved.

---

## 1. Role Definitions & Authentication Assurance

| Role Key | Client | Location Scope | MFA Requirement |
|---|---|---|---|
| `customer` | Mobile App | Own records; `home_branch_id` | Optional (user opt-in) |
| `coach` | Mobile App | Assigned branch(es); **explicitly assigned customers only** (`OD-04` resolved — cannot browse other branch customers) | Recommended (policy review before M7) |
| `branch_admin` | Web Admin Dashboard | **Assigned `branch_id` only** (`OD-06` resolved — no cross-branch access, no Org Owner/Admin management, no global security settings, no unrestricted org reports) | **Mandatory (`aal2`)** |
| `org_admin` | Web Admin Dashboard | **All branches** within organization (`branch_id IS NULL`); cannot manage `org_owner` or ownership settings | **Mandatory (`aal2`)** |
| `org_owner` | Web Admin Dashboard | **All branches** + full organization, security & ownership controls (`branch_id IS NULL`) | **Mandatory (`aal2`)** |

**Onboarding Policy (`OD-07` resolved):**
- Public self-registration is **disabled** (`enable_signup = false`).
- All accounts use **invite-only email/password authentication** (Google, Apple, and phone OTP deferred to a later milestone).
- Invite authority: `branch_admin` → `customer`/`coach` in own branch only; `org_admin` → `customer`/`coach`/`branch_admin` across org; `org_owner` → all roles.

**Dual-Role Support:** A user may hold multiple active rows in `user_role_assignments` (e.g., a `coach` who is also a `customer`). Permissions are the union of valid active scopes, while `coach` access to *other* users' data still requires active assignment and branch matching.

---

## 2. Legend

- **All (Org)** — All records within the caller's `organization_id`
- **Own Branch** — Records where `branch_id` matches caller's assigned branch
- **Org + Branch** — Org-wide (`branch_id IS NULL`) plus own branch (`branch_id = assigned`)
- **Assigned** — Only customers with an active `coach_customer_assignments` row with caller
- **Self** — Only records where `customer_id = auth.uid()` or `user_id = auth.uid()`
- **EF** — Must execute via Edge Function (not direct table write)
- **RPC** — Must execute via transactional PostgreSQL RPC
- **—** — Denied
- **TBD (`OD-*`)** — Default-denied until stakeholder confirms decision

---

## 3. Master Permission Matrix

| Resource / Action | `customer` | `coach` | `branch_admin` (AAL2) | `org_admin` (AAL2) | `org_owner` (AAL2) |
|---|---|---|---|---|---|
| **Organizations** — Read | Own org (basic) | Own org (basic) | Own org (basic) | All (Org) | All (Org) |
| **Organizations** — Update settings / global security | — | — | — | — | All (Org) via EF |
| **Branches** — Read | Own active branch (basic) | Own active branch (basic) | **Own Branch only** (`OD-06`) | All (Org) | All (Org) |
| **Branches** — Create / Archive | — | — | — | All (Org) | All (Org) |
| **Branches** — Update details | — | — | Own Branch (non-status fields) | All (Org) | All (Org) |
| **Profiles** — Read | Self | Self + **Assigned customers only** (`OD-04`) | Self + **Own Branch non-org-admin users** (`OD-06`) | All (Org) | All (Org) |
| **Profiles** — Update | Self (safe fields only*) | Self (safe fields only*) | Own Branch `customer`/`coach` (EF for email/status) | All (Org) except `org_owner` | All (Org) |
| **User Invitations** — Read | — | — | Own Branch (`customer`/`coach`) | All (Org) | All (Org) |
| **User Invitations** — Create / Revoke (`OD-07`) | — | — | Own Branch (`customer`/`coach`) via EF | All (Org, except `org_owner`) via EF | All (Org) via EF |
| **Role Assignments** — Read | Self | Self | Own Branch (`customer`/`coach`) | All (Org) | All (Org) |
| **Role Assignments** — Grant/Revoke `customer`/`coach` | — | — | Own Branch via EF (`OD-06`) | All (Org) via EF | All (Org) via EF |
| **Role Assignments** — Grant/Revoke `branch_admin` | — | — | — | All (Org) via EF | All (Org) via EF |
| **Role Assignments** — Grant/Revoke `org_admin`/`org_owner` | — | — | — | — | All (Org) via EF |
| **Coach–Customer Assignments** — Read | Self (my active coach) | Assigned (active only) | Own Branch (active + full history) | All (Org, active + history) | All (Org, active + history) |
| **Coach–Customer Assignments** — Assign / Reassign | — | — | **Own Branch** via EF (`OD-04`, `OD-06`; 1 active coach/customer, history preserved) | All (Org) via EF | All (Org) via EF |
| **Branch Transfers** — Request | Self (`OD-05`) | — | Own Branch (source) | All (Org) | All (Org) |
| **Branch Transfers** — Source Review / Dest Accept | — | — | Source review (from) / Dest accept (to) | All (Org) | All (Org) |
| **Branch Transfers** — Final Approve / Execute | — | — | — | All (Org) via EF (`OD-05`) | All (Org) via EF (incl. exceptional override, `ownership` audit) |
| **Tax / GST Settings** — Read | — | — | Own org (read-only flags) | All (Org, read-only) | All (Org) |
| **Tax / GST Settings** — Update (`OD-01`) | — | — | — | — | All (Org) via EF (`ownership` audit) |
| **Membership Plans** — Read | Active (Org + Own Branch) | Active (Org + Own Branch) | Org + Own Branch | All (Org) | All (Org) |
| **Membership Plans** — Create / Update | — | — | Own Branch (`branch_id = own`) | All (Org) | All (Org) |
| **Memberships** — Read | Self | Assigned (status/grace/frozen only, no billing; `OD-04`) | **Own Branch** (`OD-06`) | All (Org) | All (Org) |
| **Memberships** — Create Manual / Renew (≤7d backdate w/ reason) | — | — | **Own Branch** via EF (`OD-02`, `OD-06`) | All (Org) via EF | All (Org) via EF |
| **Memberships** — Backdate >7 days | — | — | — (requires `org_owner` approval) | — (requires `org_owner` approval) | All (Org) via EF (`ownership` audit) |
| **Memberships** — Initiate Online Purchase / Upgrade / Auto-Renew Auth | Self via EF | — | — | — | — |
| **Membership Freeze** — Request | Self (optional) | — | Own Branch via EF | All (Org) via EF | All (Org) via EF |
| **Membership Freeze** — Approve / End (≤30d/term) | — | — | **Own Branch** via EF (`OD-02`) | All (Org) via EF | All (Org) via EF |
| **Membership Status History** — Read | Self | — | Own Branch | All (Org) | All (Org) |
| **Membership Status History** — Mutate | — (System/EF only) | — | — | — | — |
| **Payments & Receipts/Invoices** — Read | Self | — | Own Branch | All (Org) | All (Org) |
| **Payments** — Direct Write | — (System/EF only) | — | — (via manual EF only) | — (via manual EF only) | — (via manual EF only) |
| **Payment Orders** — Read | Self | — | Own Branch | All (Org) | All (Org) |
| **Payment Webhook Events** — Any Access | — | — | — | — | — (EF/service only) |
| **Refunds (`OD-03`)** | **— (NO Refund Policy)** | **—** | **— (NO Refund Policy)** | **— (NO Refund Policy)** | **— (NO Refund Policy)** |
| **Daily Wellness Logs, Hydration, Activity & Habits** — Read | Self | **Assigned only** (`OD-04`) | — (no individual access) | — (no individual access) | — (no individual access) |
| **Daily Wellness Logs, Hydration, Activity & Habits** — Create / Update | Self (today + prev 7 days; older read-only, `OD-08`) | — | — | — | — |
| **Private Food Gallery** — Read & View Signed URL | Self | **Assigned only** via EF (120s signed URL, `OD-04`, `OD-09`) | **— (NO access)** | **— (NO access)** | **— (NO access by default)** |
| **Private Food Gallery** — Upload / Delete | Self via EF (5/day, ≤8 MB, JPEG/PNG/WebP, 90d retention) | — | — | — | — |
| **Coach Feedback** — Read | Self | **Assigned only** (educational/supportive, `OD-04`, `OD-09`) | — (no access) | — (no access) | — (no access) |
| **Coach Feedback** — Create / Update | — (Mark `read_at` Self) | Assigned | — | — | — |
| **Club Sessions** — Read | Published (Own Branch) | Own Branch | Own Branch | All (Org) | All (Org) |
| **Club Sessions** — Create / Update / Cancel | — | — | Own Branch | All (Org) | All (Org) |
| **Session Bookings** — Read | Self | Sessions they coach | Own Branch | All (Org) | All (Org) |
| **Session Bookings** — Book / Accept Offer / Cancel | Self via RPC (`OD-12`: active only, max 3 upcoming, 6h cutoff, 2h offer) | — | Own Branch (cancel/override w/ reason via RPC) | All (Org) via RPC | All (Org) via RPC |
| **Session Bookings** — Check-in / Attendance | — | Sessions they coach via RPC | Own Branch via RPC | All (Org) via RPC | All (Org) via RPC |
| **Events & Marathons** — Read | Published (Org + Own Branch) | Published (Org + Own Branch) | Org + Own Branch | All (Org) | All (Org) |
| **Events & Marathons** — Create / Update / Categories / Cancel Event | — | — | Own Branch only (`branch_id = own`) | All (Org, incl. org-wide) | All (Org, incl. org-wide) |
| **Event Registrations** — Read | Self | Event metadata counts | Own Branch (branch events & own branch members) | All (Org) | All (Org) |
| **Event Registrations** — Register / Cancel (≥48h) / Request Late Cancel (<48h) | Self via RPC/EF (`OD-11`) | — | Own Branch via RPC | All (Org) via RPC | All (Org) via RPC |
| **Event Late Cancellation Requests** — Approve / Reject | — | — | Own Branch via RPC | All (Org) via RPC | All (Org) via RPC |
| **Event Registrations** — Check-in | — | Assigned event check-in (`OD-11`) | Own Branch via RPC | All (Org) via RPC | All (Org) via RPC |
| **Exercise & Yoga Library** — Read | Published (Org + Own Branch) | Published (Org + Own Branch) | Org + Own Branch | All (Org) | All (Org) |
| **Exercise & Yoga Library** — Create / Publish | — | — | Own Branch (`OD-06`) | All (Org) | All (Org) |
| **Healthy Recipes** — Read | Published (Org + Own Branch) | Published (Org + Own Branch) | Org + Own Branch | All (Org) | All (Org) |
| **Healthy Recipes** — Create / Publish | — | — | Own Branch (`OD-06`) | All (Org) | All (Org) |
| **Reward Rules & Catalog** — Read | Active (Org + Own Branch) | Active (Org + Own Branch) | Org + Own Branch | All (Org) | All (Org) |
| **Reward Rules & Catalog** — Manage | — | — | — | All (Org) | All (Org) |
| **Point Ledger** — Read | Self | Assigned (optional; `OD-04`) | Own Branch | All (Org) | All (Org) |
| **Point Redemptions** — Request / Fulfill / Reverse | Self via RPC (`OD-10`: non-negative, non-cash) | — | Fulfill/cancel own branch | Fulfill/reverse all (Org) | Fulfill/reverse all (Org) |
| **Point Manual Adjustments** — Request / Approve | — | — | Request own branch w/ mandatory reason | Approve within org limit via EF | Approve exceptional via EF (`ownership` audit) |
| **Notifications** — Read / Mark Read | Self | Self | Self | Self | Self |
| **Notifications** — Broadcast / Announcements | — | — | **Own Branch** via EF (`OD-06`) | All (Org) via EF | All (Org) via EF |
| **Device Tokens & Preferences** | Self | Self | Self | Self | Self |
| **Business Analytics** — Read | — | — | **Own Branch only** (`OD-06`; no unrestricted org reports) | All (Org) | All (Org) |
| **Audit Logs** — Read | — | — | **Own Branch `operational` logs only** (excludes `security`, `auth`, `ownership`, `system`, `org_owner`/`org_admin` actions, & other branches) | All (Org) except `ownership` | **Full Org** (all categories) |
| **Audit Logs** — Write / Update / Delete | — (System/EF only) | — | — | — | — |
| **Account Deletion Requests** — Create | Self via EF | Self via EF | Self via EF | Self via EF | Self via EF |
| **Account Deletion Requests** — Review / Execute | — | — | — (org privacy ops only) | All (Org) via EF | All (Org) via EF |

> **\*Safe profile fields editable by Self:** `full_name`, `phone`, `preferred_language`, `timezone`, `avatar_storage_path` (via media EF). Users can **never** directly update `organization_id`, `home_branch_id`, `status`, `deleted_at`, or `email` (email changes go through Supabase Auth verification).

---

## 4. Storage Bucket Access Matrix

| Bucket | `customer` | `coach` | `branch_admin` | `org_admin` | `org_owner` |
|---|---|---|---|---|---|
| `food-gallery-private` | Upload/View/Delete Self via EF (5/day, ≤8 MB, JPEG/PNG/WebP, 90d retention) | View Assigned via EF (120s signed URL; `OD-04`) | **— (NO access)** | **— (NO access)** | **— (NO access by default)** |
| `avatars-private` | Upload/View Self (via EF) | View Self + Assigned | View Own Branch | View All (Org) | View All (Org) |
| `content-media-private` | Read Published (signed URL) | Read Published | Upload/Read Own Branch (`OD-06`) | Full (Org) | Full (Org) |
| `receipts-private` | Read Self (signed URL) | — | Read Own Branch (signed URL) | Read All (Org) | Read All (Org) |
| `exports-private` | Self personal activity/history export only (signed URL) | — (no bulk export) | Own Branch CSV exports only (`OD-18`, audited) | Org CSV & PDF exports (`OD-18`, audited) | Org CSV & PDF exports (`OD-18`, audited) |

> Direct public object access is **disabled** on all buckets (`public = false`). Signed URLs are generated server-side after verifying relational permissions.

---

## 5. Privilege Escalation Safeguards

1. **No Self-Role Changes:** Users cannot insert/update/delete `user_role_assignments` directly; only authorized Edge Functions do so after checking caller hierarchy (`branch_admin` < `org_admin` < `org_owner`).
2. **Last Owner Protection:** System blocks revoking or deleting the last active `org_owner` within an organization.
3. **Immutable `organization_id` & `branch_id` on Client Updates:** RLS `WITH CHECK` clauses and column-level privileges prevent clients from reassigning a record to another branch or organization.
4. **MFA Enforcement at Database Level:** Admin RLS policies check `(auth.jwt() ->> 'aal') = 'aal2'` so even a stolen `aal1` session token for an admin cannot read or modify branch/org records through PostgREST.
5. **Cross-Branch Coach Isolation:** A coach assigned to Branch A cannot query a customer in Branch B even if they guess the customer's UUID.

---

## 6. Related Documents

- [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md)
- [SECURITY.md](SECURITY.md)
- [API_DOCUMENTATION.md](API_DOCUMENTATION.md)
