# FR-PLT — Platform & Subscription

> Status: Baseline v1.3 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-CFG](FR-CFG.md) · [FR-IAM](FR-IAM.md) · [multi-tenancy-and-config](../../07-architecture/multi-tenancy-and-config.md) · [ADR-003](../../11-adr/ADR-003-postgresql-multitenancy-rls.md) · [ADR-013](../../11-adr/ADR-013-configuration-entitlements.md) · [workflow](../../05-workflows/10-tenant-onboarding-and-configuration.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | **Platform & Subscription** |
| Owns | Tenant, Plan, PlanModule, PlanLimit, Subscription, AddOn, EntitlementSnapshot, SupportAccessGrant, PlatformInvoice (R2), Announcement (R3), DataExportJob |
| Depends on | IAM (platform users, tenant owner creation), Configuration (templates), Audit |
| Publishes | `platform.tenant.created`, `platform.tenant.suspended`, `platform.tenant.reactivated`, `platform.entitlements.changed`, `platform.subscription.changed` (expiry reminders are notifications), `platform.support_access.approved/revoked` |
| Out of scope | Collecting card payments from tenants (handled externally; R2 only records invoices), CRM/sales pipeline |

**Tenant isolation [Proposed]:** a tenant is the root of isolation. Every tenant-owned row carries a `tenant_id`, enforced by application scoping **and** PostgreSQL Row-Level Security ([ADR-003](../../11-adr/ADR-003-postgresql-multitenancy-rls.md), NFR-SEC-001). Platform users never get blanket access. They see tenant data only through audited support grants (FR-PLT-011).

## 2. Requirements

### FR-PLT-001 — Platform admin creates a tenant (legal name, country, currency, timezone, default language, owner account)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a PLATFORM_SUPER_ADMIN, I want to create a client organization with its owner account, so that the client can start configuring.
- **Details:**
  - Input: legal name, trade name, country (default BD), currency (default BDT), timezone (default Asia/Dhaka), default language, VAT BIN (optional at tenant level), owner name/email/phone, plan, and an optional template.
  - Processing, in one transaction:
    1. Create the Tenant (state ACTIVE, or TRIAL if the plan has a trial).
    2. Create the subscription (FR-PLT-004).
    3. Create the owner user with the OWNER role (FR-IAM-003).
    4. Send the invitation (FR-NTF-003, or a manual link in R1).
  - Template application (FR-PLT-012) is optional.
  - A unique tenant slug is used for subdomains.
- **Acceptance criteria:**
  - AC-1: Given valid input, when created, then the tenant, subscription and owner exist, `platform.tenant.created` is published and an audit entry is written.
  - AC-2: Given a duplicate slug, then `SLUG_TAKEN`.
  - AC-3: Given a PLATFORM_SUPPORT user (no create permission), then `PERMISSION_DENIED`.
  - AC-4: Given the owner email already belongs to another tenant's user, then creation is allowed (identities are per tenant) and the email is flagged for review ([Open Q-167]).
- **Business rules:** BR-PLT-001, BR-PLT-002
- **Depends on:** FR-IAM-012, FR-PLT-004

### FR-PLT-002 — Platform admin suspends/reactivates a tenant; suspended tenants follow a defined restricted mode without data loss
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a PLATFORM_SUPER_ADMIN, I want to suspend a tenant (e.g. for non-payment or abuse) without destroying data.
- **Details:**
  - Suspend requires a reason. Tenant state becomes SUSPENDED.
  - Restricted mode:
    - customer channels are closed;
    - staff can sign in to admin read-only (reports, exports);
    - devices show "Service suspended — contact your administrator";
    - active dining sessions can still be settled for `platform.suspension_grace_minutes` (default 120) so guests can pay.
  - Reactivate restores the previous state. Both actions are audited and visible to the tenant owner.
- **Acceptance criteria:**
  - AC-1: Given a suspended tenant, when a QR guest tries to order, then they see "Ordering unavailable" and the API returns `TENANT_SUSPENDED`.
  - AC-2: Given a suspended tenant, when the owner logs into admin, then reports and export work and any write is rejected.
  - AC-3: Given open sessions at suspension, then payments on them succeed during the grace period.
  - AC-4: Given reactivation, then all channels resume with no data changed.
- **Business rules:** BR-PLT-003, BR-PLT-004
- **Depends on:** FR-CFG-014, FR-AUD-001

### FR-PLT-003 — Platform admin defines plans (packages) with included modules, channels and limits (branches, devices, users)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As PLATFORM_FINANCE, I want Starter/Professional/Enterprise plans that define what clients get.
- **Details:**
  - Plan: code, name, included channels and modules, limits (max branches, devices per type, staff users, monthly orders [optional]), trial days, and price (informational in R1).
  - Plans are versioned. Editing a plan creates a new version; existing subscriptions keep their version unless migrated.
  - The demo plan's package table is a starting point only ([Open Q-168]).
- **Acceptance criteria:**
  - AC-1: Given a plan edited from v1 to v2, then tenants on v1 keep v1 entitlements until migrated.
  - AC-2: Given a plan that includes QR_PAY but not ONLINE_PAYMENTS, then saving fails dependency validation (plan-level FR-CFG-006 rules).
- **Business rules:** BR-PLT-005
- **Depends on:** FR-CFG-006

### FR-PLT-004 — Platform admin assigns a subscription (plan, term, trial, start/end, status) to a tenant
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As PLATFORM_FINANCE, I want to record each tenant's subscription period and status.
- **Details:**
  - Subscription states: TRIAL → ACTIVE → PAST_DUE → GRACE → EXPIRED; CANCELLED.
  - Fields: plan version, term (monthly/annual), start, end, renewal flag, and billing basis (per branch/terminal [Open Q-168]).
  - State changes trigger `EntitlementsChanged`.
- **Acceptance criteria:**
  - AC-1: Given a trial of 14 days, when day 15 starts, then the state becomes PAST_DUE (or ACTIVE if converted) and the owner is notified.
  - AC-2: Given a subscription change, then an audit entry is written and the entitlements are recomputed.
- **Business rules:** BR-PLT-006
- **Depends on:** FR-PLT-005, FR-PLT-007

### FR-PLT-005 — System resolves effective entitlements (modules, channels, limits) per tenant from plan + add-ons + overrides
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As the system, I need one authoritative answer to "is tenant T entitled to X, and how many?", so that every context enforces it consistently.
- **Details:**
  - EntitlementSnapshot = plan version modules and limits ∪ active add-ons, + platform overrides (with expiry and reason), filtered by subscription state (EXPIRED leaves only read-only modules).
  - Cached and versioned. Consumers call `isEntitled(tenant, feature)` and `limit(tenant, key)`.
- **Acceptance criteria:**
  - AC-1: Given a Starter plan without KIOSK and an add-on KIOSK, then `isEntitled(KIOSK)` = true.
  - AC-2: Given an override "+2 devices until 2027-03-01", then the device limit increases until that date.
  - AC-3: Given an entitlement change, then caches are invalidated within 60 s and the change is visible in the tenant admin.
- **Business rules:** BR-PLT-007
- **Depends on:** [ADR-013](../../11-adr/ADR-013-configuration-entitlements.md)

### FR-PLT-006 — System enforces entitlement limits when creating branches, devices and users
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As PLATFORM_FINANCE, I want limits enforced, so that pricing tiers mean something.
- **Details:**
  - Branch, device and user creation check the counts atomically: a row lock on the tenant counter prevents races.
  - Above a numeric cap → `LIMIT_REACHED` (403) with an upgrade hint. A module that is not in the plan is `NOT_ENTITLED` (403) [CR-003].
  - Deactivated items don't count.
- **Acceptance criteria:**
  - AC-1: Given a limit of 3 branches with 3 active, when a 4th is created, then `LIMIT_REACHED`.
  - AC-2: Given two simultaneous device registrations for the last slot, then exactly one succeeds.
- **Business rules:** BR-PLT-008
- **Depends on:** FR-ORG-002, FR-ORG-007, FR-IAM-013

### FR-PLT-007 — Subscription expiry applies grace period, then restricted mode; operational data is never deleted or corrupted
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER whose renewal is late, I want time to renew without the restaurant suddenly stopping mid-service.
- **Details:**
  - Expiry → GRACE (`platform.grace_days`, default 7) with full function and daily banners.
  - After grace → EXPIRED: channels drain (FR-CFG-014) **at the next business-day close**, never mid-service. Then the same restricted mode as suspension (read-only admin and exports).
  - Data is retained per FR-PLT-014.
  - The entitlements read (`plt_getEntitlements`) returns the subscription state, term, trial end and grace end, so the admin shows trial, renewal and grace banners (CR-005).
- **Acceptance criteria:**
  - AC-1: Given a subscription in GRACE, then all functions work and owners see a renewal banner.
  - AC-2: Given grace ends at 14:00 during service, then ordering continues until that day's business-day close, after which channels close.
  - AC-3: Given EXPIRED, then no order, payment or audit data is deleted or modified.
- **Business rules:** BR-PLT-009
- **Depends on:** FR-CFG-014, FR-CSH-008

### FR-PLT-008 — Platform admin adds/removes add-on modules for a tenant
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As PLATFORM_FINANCE, I want to sell a single extra module without changing the plan.
- **Details:** An add-on has a module or limit increment, start/end dates and a price. Removal drains as in FR-CFG-014. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given an add-on removed, then the module goes through draining and becomes disabled; its data is retained.
- **Business rules:** BR-PLT-007
- **Depends on:** FR-PLT-005

### FR-PLT-009 — Platform records subscription invoices and payment status for tenants
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As PLATFORM_FINANCE, I want invoice records per tenant, to track who has paid.
- **Details:** PlatformInvoice: period, lines, amount, due date, status (ISSUED, PAID, OVERDUE, VOID), external payment reference. Payment collection happens outside the platform in R2. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given an invoice marked PAID, then the subscription moves from PAST_DUE to ACTIVE.
- **Business rules:** BR-PLT-010
- **Depends on:** FR-PLT-004

### FR-PLT-010 — Platform operations dashboard: tenants, branches, device health, sync backlog, error rates
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As PLATFORM_SUPPORT, I want to spot struggling branches before clients call.
- **Details:** Aggregated, non-PII metrics per tenant: device heartbeat status, offline branches, outbox backlog, payment failure rate, error rate, version distribution. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given a branch whose edge agent is offline for more than 15 min during trading hours, then it appears in the "attention" list.
  - AC-2: **Dead-letter queue view and event replay (CAND-10).** Given an outbox event or job that exhausted its retries, then it appears in a DLQ view with tenant, event type, error and attempt count (payload shown only under an approved support grant, FR-PLT-011). A user with `platform.event.replay` can replay one or a selection; replays go through the normal idempotent handlers (ADR-008, ADR-010), and every view of a payload and every replay is audited.
- **Business rules:** BR-PLT-011
- **Depends on:** FR-SYN-011, NFR-OBS-001

### FR-PLT-011 — Support access: tenant-approved, time-boxed, audited access by platform support
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want platform support to see my data only when I allow it, and to know what they did.
- **Details:**
  - PLATFORM_SUPPORT requests access with scope (read-only or read-write; specific branches), reason, ticket reference and duration (≤ 24 h).
  - The OWNER or ORG_ADMIN approves in the admin app. An emergency override by PLATFORM_SUPER_ADMIN requires a second platform approver and notifies the owner immediately.
  - Every action under the grant is tagged `supportGrantId` and audited.
  - Grants expire automatically and can be revoked at any time.
- **Acceptance criteria:**
  - AC-1: Given no approved grant, when support opens tenant data, then `PERMISSION_DENIED` (enforced by RLS context).
  - AC-2: Given a read-only grant, when support tries to change a setting, then `PERMISSION_DENIED`.
  - AC-3: Given a grant expiring at 18:00, then requests after 18:00 fail.
  - AC-4: Given any support action, then the tenant's audit viewer shows it (FR-AUD-006).
  - AC-5: Given an approved grant, when support enters it with a platform session whose last MFA verification is older than **5 minutes** [Proposed], then entry is refused until support re-verifies MFA (step-up, CR-007).
- **Business rules:** BR-PLT-012, BR-PLT-013
- **Depends on:** FR-AUD-006, FR-IAM-012, NFR-SEC-001

### FR-PLT-012 — Tenant onboarding wizard applies a business template (casual dining, QSR, café, cloud kitchen)
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As an OWNER, I want a guided setup that gets my first branch ready to take orders.
- **Details:**
  - Steps:
    1. Business profile.
    2. Brand (logo/colors).
    3. First branch (address, BIN, hours).
    4. Template (FR-CFG-010).
    5. Floors/tables.
    6. Stations and printers.
    7. Menu (manual or import).
    8. Staff and roles.
    9. Devices pairing.
    10. Test order.
  - Progress is saved, and a checklist shows go-live readiness: dependency validation (FR-CFG-006) plus a test order completed. The full go-live checklist and the training mode used for test orders are specified in FR-PLT-016.
- **Acceptance criteria:**
  - AC-1: Given all steps completed and a test order fired and paid, then the readiness checklist shows "Ready to go live".
  - AC-2: Given step 7 skipped, then readiness shows "Menu: not published".
- **Business rules:** BR-PLT-014
- **Depends on:** FR-CFG-010, FR-ORG-002, FR-CAT-012, FR-ORG-007

### FR-PLT-013 — Tenant data export for portability
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As an OWNER, I want to export all my data in an open format.
- **Details:** An async job produces CSV/JSON files per entity plus a manifest; download through a signed, expiring link; audited. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given an export request, then a downloadable archive is produced and the action is audited; the link expires after 24 h.
- **Business rules:** BR-PLT-015
- **Depends on:** NFR-PORT-001

### FR-PLT-014 — Tenant offboarding with retention period and verified deletion
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As a PLATFORM_SUPER_ADMIN, I want to offboard a tenant lawfully: retain records as required, then delete.
- **Details:** Offboarding: export offered → retention period (financial records per BD law [Verify], see NFR-AUD-001) → deletion job with a certificate. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given a tenant offboarded, then personal data not under a legal retention duty is deleted within 30 days, and financial records are kept until the retention end.
- **Business rules:** BR-PLT-016
- **Depends on:** NFR-AUD-001, NFR-PRIV-002

### FR-PLT-015 — Platform announcements and maintenance notices to tenants
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As PLATFORM_SUPPORT, I want to inform tenants about maintenance.
- **Details:** Banner and email by audience (all, plan, tenant), with a schedule. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given an announcement for all tenants, then admin users see the banner during its window.
- **Business rules:** BR-PLT-017
- **Depends on:** FR-NTF-003

### FR-PLT-016 — Training/sandbox mode and go-live checklist per branch
`Release: R1 · Priority: P1 · Status: [Confirmed CR-001]`
- **Story:** As a BRANCH_MANAGER, I want staff to practise on the real devices and menu without creating real sales, and to switch the branch to live only when everything is ready, so that the first day of trading goes smoothly.
- **Details:** **[Confirmed Q-268]**
  - Branch mode: **TRAINING** or **LIVE** (new branches start in TRAINING). Switching uses `config.training_mode.manage`; going LIVE uses `config.branch.go_live` and is audited.
  - In TRAINING, every order, check, payment and shift is flagged `training=true`. Training records are **excluded from reports, VAT returns, invoices, inventory and legal invoice numbering**: receipts print "TRAINING — NOT A TAX INVOICE / প্রশিক্ষণ — কর চালান নয়" and never consume a number from the register's invoice series (BR-BIL-012).
  - Every screen of the ops, kiosk and QR apps shows a "TRAINING" banner; KOTs print a "TRAINING" header so the kitchen does not cook them by mistake.
  - While a new branch is in SETUP and TRAINING, paired devices and staff-preview QR codes can reach it; public customers cannot (BR-ORG-002) [CR-003].
  - Training data is purged on switching to LIVE (after confirmation) or kept in a separate training view for 30 days **[Proposed]**.
  - **Go-live checklist** (must pass before LIVE; each item links to the screen that fixes it):
    1. Catalog published to the branch (FR-CAT-012).
    2. Branch tax profile and price mode set (FR-PRC-003).
    3. Invoice template with BIN, and register series configured (FR-BIL-005).
    4. Devices paired, with the edge agent online and on the LAN certificate (FR-ORG-007, FR-SYN).
    5. Every printer test-printed in Bangla and English (FR-INT-001).
    6. Users created with PINs; roles and limits reviewed (FR-IAM).
    7. Opening float counted on every register (FR-CSH-002).
    8. A complete test order (order → KOT → payment → receipt) done in TRAINING.
    9. Site survey (G-SITE) recorded for pilot branches.
- **Acceptance criteria:**
  - AC-1: Given a branch in TRAINING, when a cash order of ৳500 is paid, then it appears in no sales report, VAT report or Z report, and the receipt is marked "TRAINING — NOT A TAX INVOICE".
  - AC-2: Given a branch in TRAINING, then the next LIVE invoice number on each register is the same as before training started.
  - AC-3: Given checklist item 5 is not done, then "Go live" is disabled and the checklist shows "Printers: not tested".
  - AC-4: Given all items pass, when a BRANCH_MANAGER chooses "Go live" and confirms, then the branch becomes LIVE, devices show no banner within 10 s, and an audit entry records who switched and when.
  - AC-5: Given a LIVE branch, then switching back to TRAINING needs OWNER approval and is blocked while any shift is OPEN.
- **Business rules:** BR-PLT-018, BR-PLT-014
- **Depends on:** FR-PLT-012, FR-CFG-006, FR-BIL-005, FR-INT-001, FR-ORG-007, FR-RPT-001

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-PLT-001 | Every tenant has exactly one OWNER user at creation; ownership transfer requires platform involvement. | [Proposed] | FR-PLT-001 |
| BR-PLT-002 | Tenant slug is unique and immutable after go-live. | [Proposed] | FR-PLT-001 |
| BR-PLT-003 | Suspension/expiry never deletes or alters tenant data. | [Proposed] | FR-PLT-002, 007 |
| BR-PLT-004 | Active dining sessions may be settled during a suspension grace window. | [Proposed] | FR-PLT-002 |
| BR-PLT-005 | Plans are versioned; existing subscriptions keep their plan version until migrated. | [Proposed] | FR-PLT-003 |
| BR-PLT-006 | Subscription state changes recompute entitlements immediately. | [Proposed] | FR-PLT-004 |
| BR-PLT-007 | Effective entitlement = plan ∪ add-ons ∪ overrides, constrained by subscription state. | [Proposed] | FR-PLT-005, 008 |
| BR-PLT-008 | Limit checks are atomic. | [Proposed] | FR-PLT-006 |
| BR-PLT-009 | Expiry-driven channel closure takes effect only at business-day close, never mid-service. | [Proposed] | FR-PLT-007 |
| BR-PLT-010 | Platform invoices are immutable once issued; corrections via credit. | [Proposed] | FR-PLT-009 |
| BR-PLT-011 | Platform dashboards show aggregates only; no customer PII. | [Proposed] | FR-PLT-010 |
| BR-PLT-012 | Platform staff have no standing access to tenant data; access only through time-boxed approved grants. | [Proposed] | FR-PLT-011 |
| BR-PLT-013 | Emergency support access needs two platform approvers and immediate owner notification. | [Proposed] | FR-PLT-011 |
| BR-PLT-014 | A branch cannot go live until dependency validation passes and a test order is completed. | [Proposed] | FR-PLT-012 |
| BR-PLT-015 | Data exports are audited and links expire. | [Proposed] | FR-PLT-013 |
| BR-PLT-016 | Records under legal retention are kept until retention ends, then deleted. | [Verify] | FR-PLT-014 |
| BR-PLT-017 | Announcements cannot contain tenant-specific data when targeted at multiple tenants. | [Proposed] | FR-PLT-015 |
| BR-PLT-018 | Training-mode records never appear in sales, VAT or Z reports, never consume legal invoice numbers, and are always visibly marked "TRAINING" on screens and printouts. | [Confirmed Q-268] | FR-PLT-016 |

## 4. Data touched

| Entity | Owned / read |
|---|---|
| Tenant, Plan, PlanModule, PlanLimit, Subscription, AddOn, EntitlementOverride, EntitlementSnapshot, SupportAccessGrant, PlatformInvoice, Announcement, DataExportJob | Owned |
| User (owner), Role | Written via IAM |
| Template | Read (CFG) |

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `platform.tenant.manage` | PLATFORM_SUPER_ADMIN |
| `platform.plan.manage`, `platform.subscription.manage`, `platform.invoice.manage` | PLATFORM_FINANCE, PLATFORM_SUPER_ADMIN |
| `platform.support.request_access` | PLATFORM_SUPPORT |
| `platform.support.emergency_access` | PLATFORM_SUPER_ADMIN (dual approval) |
| `tenant.support_access.approve` | OWNER, ORG_ADMIN |
| `tenant.export.request` | OWNER |
| `platform.ops.view` | PLATFORM_SUPPORT, PLATFORM_SUPER_ADMIN |
| `platform.event.replay` | PLATFORM_SUPER_ADMIN; PLATFORM_SUPPORT under an approved support grant |
| `config.training_mode.manage` | BRANCH_MANAGER, OWNER (switch back from LIVE: OWNER) |
| `config.branch.go_live` | BRANCH_MANAGER, OWNER |

## 6. Open questions

| ID | Question |
|---|---|
| Q-167 | Can one person (same email/phone) be a user in several tenants with one login, or is identity strictly per tenant? (Proposed: per tenant in R1.) |
| Q-168 | Commercial model: per branch, per device, or per plan tier? What are the plan contents and limits for launch? (Business owner) |

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C03 SETUP branch reachable in training; CR-C18 event names aligned to the event catalog; CR-C20 ACs aligned to the error catalog | CR-003 / APR-007 |
| v1.2 | 2026-12-21 | CR-C35 entitlements read returns subscription state, term, trial end, grace | CR-005 / APR-008 |
| v1.3 | 2026-12-21 | CR-C50 step-up MFA to enter a support grant (FR-PLT-011 AC-5) | CR-007 / APR-009 |
