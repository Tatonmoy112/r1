# FR-CFG — Configuration

> Status: Baseline v1.2 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [multi-tenancy-and-config](../../07-architecture/multi-tenancy-and-config.md) · [ADR-013](../../11-adr/ADR-013-configuration-entitlements.md) · [FR-PLT](FR-PLT.md) · [FR-IAM](FR-IAM.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | **Configuration** |
| Owns | SettingDefinition (key, type, default, allowed levels, lockable, validation, dependency rules), SettingValue (per level and scope), ConfigVersion, Template. Theme is stored on the brand (`org.brand.theme`) and edited through FR-CFG-011 [CR-003] |
| Depends on | Platform (entitlements), Organization (brands, branches, devices) |
| Consumers | Every context reads *effective* settings through one resolver API, which is cached and versioned |
| Out of scope | Permissions (IAM) and subscription entitlements (PLT). This context never grants anything the subscription doesn't include. |

**Four concepts that must not be mixed [Confirmed from demo-plan principle]:**

| Concept | Question it answers | Owner | Example |
|---|---|---|---|
| Entitlement | Has the tenant *bought* it? | PLT | Tenant plan includes KIOSK channel, max 10 devices |
| Enablement (configuration) | Is it *switched on* here? | CFG | KIOSK enabled in Branch 3 only |
| Permission | May *this user* do it? | IAM | Cashier may apply discounts ≤ 10% |
| Business rule parameter | *How* does it behave? | CFG (values) used by owning context | Discounts > 10% need a manager PIN |

**Resolution order:** platform default → plan → tenant → brand → branch → channel → device. Lower levels override higher ones unless a higher level **locks** the key.

## 2. Requirements

### FR-CFG-001 — Hierarchical settings resolution: platform → plan → tenant → brand → branch → channel → device
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN of a 10-branch tenant, I want to set defaults once at tenant level and override them only where a branch differs.
- **Details:**
  - `resolve(key, context{tenant, brand?, branch?, channel?, device?})` walks from the most specific level to platform and returns the first value it finds.
  - A value set at a level whose key is locked by a higher level is ignored. Saving such a value is rejected (FR-CFG-002).
  - Results are cached per context and invalidated by ConfigVersion bumps.
  - Every value is type-checked against its SettingDefinition (boolean, integer with range, enum, money, duration, JSON with schema).
- **Acceptance criteria:**
  - AC-1: Given `ordering.acceptance_mode` = MANUAL at tenant and AUTO at branch B for channel QR, when resolving for branch B/QR, then AUTO; for branch C/QR, then MANUAL.
  - AC-2: Given no value at any tenant level, then the platform default is returned.
  - AC-3: Given an invalid type (string for an integer key), when saved, then a validation error is returned.
  - AC-4: Given a resolution request, then p95 ≤ 5 ms from cache (NFR-PERF-002 budget).
- **Business rules:** BR-CFG-001, BR-CFG-002
- **Depends on:** [ADR-013](../../11-adr/ADR-013-configuration-entitlements.md)

### FR-CFG-002 — Each setting declares which levels may override it, and higher levels can lock it
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER of a chain, I want to lock the tax configuration and the discount limits centrally, so that branches can't change them.
- **Details:**
  - SettingDefinition has `allowedLevels[]` (e.g. tax settings: tenant and branch only; device printer: device only).
  - A SettingValue can have `locked=true`, which stops lower levels from overriding the key. Only users with `config.setting.lock` at that level can lock or unlock.
  - Platform can lock keys for compliance.
- **Acceptance criteria:**
  - AC-1: Given `pricing.max_manual_discount_percent` locked at tenant = 10, when a branch manager sets 20 at branch level, then `SETTING_LOCKED`.
  - AC-2: Given a key not allowed at device level, when set for a device, then `LEVEL_NOT_ALLOWED`.
- **Business rules:** BR-CFG-003
- **Depends on:** FR-CFG-001

### FR-CFG-003 — "Effective configuration" view that shows each value and its source level
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As PLATFORM_SUPPORT, I want to see why a branch behaves a certain way.
- **Details:** For a chosen scope, the view lists each key with its effective value, source level, whether it is locked and by whom, and the last change (user, time). It can be filtered by context. It is read-only for support (FR-PLT-011).
- **Acceptance criteria:**
  - AC-1: Given branch B, then each setting shows a value such as "AUTO (branch override, set by A. Rahman on 2027-01-05)".
- **Business rules:** BR-CFG-004
- **Depends on:** FR-CFG-001, FR-CFG-007

### FR-CFG-004 — Channel enablement per branch (QR mode, POS, waiter, kiosk, online, takeaway, delivery) within entitlements
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want to switch channels on per branch, e.g. kiosks in only 3 of 10 branches.
- **Details:**
  - Keys per channel: `channel.<code>.enabled`, plus `channel.qr.mode` ∈ {MENU_ONLY, ORDER, ORDER_AND_PAY}, and fulfillment toggles `fulfillment.<type>.enabled`.
  - Enabling a channel needs an entitlement (FR-PLT-005) and passing dependency validation (FR-CFG-006).
  - The backend enforces enablement on every command (FR-ORD-001). Hiding the UI is not enough.
- **Acceptance criteria:**
  - AC-1: Given the tenant is entitled to the WAITER channel, when an admin enables it for Branch 3 only, then waiter devices in Branch 3 can submit orders, and waiter devices in Branch 4 get `CHANNEL_DISABLED`. *(R2: the same rule for KIOSK.)*
  - AC-2: Given the tenant is not entitled to KIOSK, when enabling is attempted, then `NOT_ENTITLED`.
  - AC-3: Given `channel.qr.mode=MENU_ONLY`, when a guest submits an order by API, then it is rejected server-side.
  - AC-4: Given `fulfillment.takeaway.enabled=false` with dine-in enabled, then the POS offers dine-in only and the API rejects takeaway orders (`FULFILLMENT_NOT_ALLOWED`). *(R2: the same rule for DELIVERY and PICKUP on the online storefront.)*
- **Business rules:** BR-CFG-005, BR-CFG-006
- **Depends on:** FR-PLT-005, FR-CFG-006, FR-ORD-001

### FR-CFG-005 — Module enablement per branch within entitlements
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want to turn on KDS or inventory only where we have the hardware and people.
- **Details:** Keys `module.<code>.enabled` (e.g. `module.kds`, `module.inventory`, `module.reservations`), checked by the owning context's commands and by navigation (UI hint only).
- **Acceptance criteria:**
  - AC-1: Given `module.kds` disabled for Branch 2, then orders in Branch 2 print KOTs only and no KDS tickets are expected.
  - AC-2: Given a module not entitled, when enabling is attempted, then `NOT_ENTITLED`.
- **Business rules:** BR-CFG-005
- **Depends on:** FR-PLT-005

### FR-CFG-006 — Module/channel dependency validation (e.g. QR ordering requires tables and dining sessions)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want the system to stop me from enabling something that can't work.
- **Details:** SettingDefinitions declare dependencies, which are validated when a setting is saved and again when a catalog or branch is published. Initial rules:

  | Enabling | Requires |
  |---|---|
  | QR mode ORDER | ≥1 active table with a QR code; dine-in fulfillment enabled; at least one staff role with `ordering.order.accept` if acceptance is MANUAL |
  | QR mode ORDER_AND_PAY | above + online payment method configured (R2) |
  | KDS module | ≥1 station with a KDS device or printer |
  | KIOSK channel | ≥1 kiosk device registered; at least one payment method or "pay at counter" enabled |
  | ONLINE channel | brand storefront domain; opening hours; at least one fulfillment (pickup/delivery) |
  | DELIVERY fulfillment | ≥1 delivery zone and fee rule |
  | Offline mode | edge agent paired for branch (LAN_ONLY) |

- **Acceptance criteria:**
  - AC-1: Given no tables in Branch 2, when QR ORDER is enabled, then `DEPENDENCY_MISSING: tables`.
  - AC-2: Given every dependency is met, then enabling succeeds and the dependency check result is logged.
- **Business rules:** BR-CFG-007
- **Depends on:** FR-ORG-005, FR-ORG-006, FR-ORG-007

### FR-CFG-007 — Configuration changes are versioned, audited, and can be scheduled
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want to schedule a policy change for the start of the next business day and see who changed what.
- **Details:**
  - Each change creates a new ConfigVersion for the affected scope, with an audit entry recording before and after values.
  - `effectiveFrom` is optional (default now).
  - Rollback restores the previous value as a new version.
  - Devices receive config deltas through FR-SYN-010.
- **Acceptance criteria:**
  - AC-1: Given a change scheduled for 2027-02-01 04:00, then it is resolved only from that time on.
  - AC-2: Given any change, then an audit entry shows user, scope, key, old value and new value.
  - AC-3: Given a rollback, then the old value is restored as a new version and devices receive it.
- **Business rules:** BR-CFG-008
- **Depends on:** FR-AUD-001, FR-SYN-010

### FR-CFG-008 — Business-rule parameters (approval thresholds, QR auto-accept, payment timing per channel, offline limits)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want to tune operational rules without code changes.
- **Details:** These are typed SettingDefinitions owned by the domain contexts. The R1 set includes:

  | Key | Default | Allowed levels |
  |---|---|---|
  | `ordering.acceptance_mode` (per customer channel) | MANUAL (QR: later rounds; the first QR round of a session always needs staff acceptance, BR-QR-005) | tenant, branch, channel |
  | `ordering.void_fired_requires_approval` | true (void after fire needs a manager) | tenant, branch |
  | `pricing.max_manual_discount_percent` (per role) | CASHIER 10; WAITER 0 (request only, Q-228); SUPERVISOR/BRANCH_MANAGER 0 until set at onboarding, so they act by override [Proposed] | tenant, branch |
  | `payment.timing.<channel>` | QR: POSTPAY; POS dine-in: POSTPAY; POS takeaway: POSTPAY (fires on send, Q-107); PHONE: POSTPAY; KIOSK: PREPAY (R2); ONLINE: PREPAY (R2) | tenant, branch (the channel is part of the key) |
  | `dining.qr_auto_open_session` | true (AUTO_OPEN, Q-213) | branch |
  | `qr.session_pin_enabled` | false | branch |
  | `qr.approval_escalation` | waiter 2 min → supervisor/POS 4 min → guest message 5 min (FR-QR-017) | tenant, branch |
  | `dining.allow_order_after_bill_request` | false (QR) / true (staff) | branch |
  | `cash.shift_mode` | SINGLE_CASHIER (SHARED_DRAWER available, off) | tenant, branch |
  | `cash.shift_variance_approval_threshold` | ৳100 | tenant, branch |
  | `cash.paid_out_limit` (per role) | CASHIER ৳500 per entry | tenant, branch |
  | `payments.refund_limit` (per role) | CASHIER ৳0 (request only); SUPERVISOR ৳0; BRANCH_MANAGER ৳5,000; OWNER unlimited | tenant, branch |
  | `payments.waiter_capture_enabled` | false | tenant, branch |
  | `payments.mfs_manual_offline_allowed` | true | tenant, branch |
  | `approvals.self_approval_allowed` (OWNER, BRANCH_MANAGER) | true (audited, flagged `self_approved`) | tenant |
  | `offline.max_hours` | 12 | tenant, branch |
  | `offline.max_discount_percent` | 10 | tenant, branch |
  | `business_day.cutover_time` | 04:00 | branch |
  | `fulfillment.auto_serve_on_ready` | false | branch |
  | `pricing.max_manual_discount_amount` (per role, per check) | no amount cap [Proposed] | tenant, branch |
  | `pricing.cash_rounding_unit` | 0 = off [Proposed · G-TAX] | tenant, branch |
  | `ordering.acceptance_timeout_minutes` | 5 [Proposed] | tenant, branch, channel |
  | `dining.service_request_escalation_seconds` | 120 [Proposed] | tenant, branch |
  | `kitchen.ready_escalation_minutes` | 3 [Proposed] | tenant, branch |
  | `kitchen.recall_window_minutes` | 30 [Proposed] (FR-KIT-004) | tenant, branch |
  | `retention.audit_years` / `retention.financial_years` | 6 / 6 [Proposed] (NFR-AUD-001) | platform, tenant |
  | `training.retention_days` | 30 [Proposed] (FR-PLT-016) | platform, tenant |

  | `qr.order_caps` | order value ৳10,000; 10 per line [Proposed] (FR-QR-014 AC-2, BR-QR-004) | tenant, branch |
  | `dining.service_request_rate_limit_seconds` | 60 [Proposed] (FR-QR-010 AC-2) | tenant, branch |
  | `kitchen.print_default_modifiers` | false [Proposed] (FR-CAT-005 AC-2) | tenant, branch |
  | `cash.shift_close_open_orders_policy` | TRANSFER [Proposed] ((a) BLOCK, (b) TRANSFER, (c) FLAG; FR-CSH-006) | tenant, branch |

  The keys added by CR-003 and CR-005 and their [Proposed] defaults are confirmed with the pilot client at onboarding (site survey).

  Pilot defaults for approval limits, shift mode, QR session policy, escalation and payment timing are **[Confirmed Q-227, Q-210, Q-213, Q-403, Q-107, Q-104, Q-209]** (seeded by the CASUAL_DINING template; the client may change them at onboarding). Other defaults are [Proposed].
- **Acceptance criteria:**
  - AC-1: Given the R1 default `payment.timing.pos=POSTPAY`, then a POS takeaway order fires on send before payment (Q-107), and the resolved value is the same on the server and the device. *(R2: with `payment.timing.kiosk=PREPAY`, kiosk orders are not fired until paid, FR-PAY-013.)*
  - AC-2: Given a value outside its range (e.g. offline.max_hours = 100 with max 48), then a validation error.
- **Business rules:** BR-CFG-001
- **Depends on:** FR-CFG-001

### FR-CFG-009 — Receipt, KOT and invoice templates per branch
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want our logo, address, VAT BIN and a thank-you message on receipts.
- **Details:**
  - Template types: RECEIPT, PRE_BILL, VAT_INVOICE (legal fields locked, [Verify] Mushak format), CREDIT_NOTE (Mushak 6.7, legal fields locked), KOT, CHANGE_KOT, X_REPORT, Z_REPORT, TOKEN, TEST (printer test page) [CR-003].
  - Editable: header/footer text (EN/BN), logo, toggles for optional fields, paper width (58/80 mm), and language.
  - Mandatory legal fields can't be removed.
  - Preview in admin.
- **Acceptance criteria:**
  - AC-1: Given a branch footer "ধন্যবাদ", when a receipt prints, then the footer renders correctly in Bangla (font support, NFR-L10N-001).
  - AC-2: Given the VAT invoice template, when an admin tries to remove the BIN field, then the field can't be disabled.
- **Business rules:** BR-CFG-009
- **Depends on:** FR-BIL-005, FR-INT-001

### FR-CFG-010 — Business templates (preset configuration bundles per business type)
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As PLATFORM_SUPPORT onboarding a café, I want to apply a "Café" template, so that sensible channels, settings and roles are set in one step.
- **Details:**
  - Templates: CASUAL_DINING (pilot), QSR, CAFE, CLOUD_KITCHEN, FINE_DINING (R3).
  - Each is a bundle of setting values, role templates, sample stations, sample categories and receipt templates.
  - Applying one writes values at tenant level; existing values are kept unless "overwrite" is chosen.
  - Applying a template never exceeds entitlements.
- **Acceptance criteria:**
  - AC-1: Given a new tenant with the CASUAL_DINING template, then QR (ORDER), WAITER, POS, KDS, TAKEAWAY are enabled (within entitlements), service charge is configured for dine-in, and the standard roles are created.
  - AC-2: Given a template that includes a non-entitled channel, then that part is skipped and reported.
- **Business rules:** BR-CFG-010
- **Depends on:** FR-PLT-012, FR-IAM-003

### FR-CFG-011 — Tenant/brand theming (colors, logo) applied across customer and staff apps
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As an OWNER, I want the QR menu and kiosk to use our brand colors and logo.
- **Details:**
  - A Theme sets design tokens (primary, accent, header and section colors), logo, favicon and optional font pairing, constrained to the token set of the [design-system](../../09-ui-ux/design-system.md).
  - Contrast validation: WCAG AA (NFR-A11Y-001); colors that fail are rejected.
  - Staff apps use the brand theme only for accents. Customer apps are fully themed.
  - Themes come from the server config, not only from localStorage (a finding from the [reference analysis](../../02-analysis/components-reference-analysis.md)).
- **Acceptance criteria:**
  - AC-1: Given brand primary #C0392B, then the QR menu buttons use it and pass the contrast check.
  - AC-2: Given a primary color with insufficient contrast against white text, when saved, then `CONTRAST_TOO_LOW` with a suggestion.
- **Business rules:** BR-CFG-011
- **Depends on:** [ADR-014](../../11-adr/ADR-014-design-system.md), NFR-A11Y-001

### FR-CFG-012 — Storefront subdomain and custom domain per brand
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As an OWNER, I want order.mybrand.com for our online store.
- **Details:** A platform subdomain `<brand>.<platform-domain>` by default. Custom domain through DNS verification (TXT/CNAME) and an automatic TLS certificate. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given a verified CNAME, then the storefront serves on the custom domain with valid TLS within 15 min.
- **Business rules:** BR-CFG-012
- **Depends on:** FR-ONL-001

### FR-CFG-013 — Localization settings: enabled languages, default language, number/date/currency format
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want Bangla and English menus and receipts, with Bangla as default for customers.
- **Details:**
  - Languages R1: `en`, `bn`.
  - Settings: enabled languages, default per app type, currency (BDT, symbol ৳), digits (Latin / Bengali numerals for customer UIs, [Open Q-163]), date format, 12/24 h, timezone (Asia/Dhaka default).
  - Content fields (product names etc.) have per-language values with fallback to the default language.
- **Acceptance criteria:**
  - AC-1: Given a product with only an English name, when shown in Bangla mode, then the English name appears (fallback) and no empty label.
  - AC-2: Given BDT, then amounts display as "৳1,250.00" (or the Bangla-digit variant if enabled).
- **Business rules:** BR-CFG-013
- **Depends on:** NFR-L10N-001, NFR-L10N-002

### FR-CFG-014 — Disabling a module or channel drains active transactions safely
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want to turn off QR ordering without losing orders that guests already placed.
- **Details:**
  - Disabling sets the channel or module to `DRAINING`: new orders are rejected while existing orders, sessions and payments continue through their lifecycle.
  - When no active items remain, or after an admin confirms, it becomes `DISABLED`.
  - The same applies when an entitlement expires (FR-PLT-007).
- **Acceptance criteria:**
  - AC-1: Given 3 open QR orders, when QR is disabled, then new QR submissions fail with `CHANNEL_DISABLED`, and the 3 orders can still be fired, served and paid.
  - AC-2: Given the drain completes, then the state becomes DISABLED and is audited.
- **Business rules:** BR-CFG-014
- **Depends on:** FR-PLT-007

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-CFG-001 | Every configurable behavior is a typed SettingDefinition with a default; no business parameter is hardcoded. | [Proposed] | FR-CFG-001, 008 |
| BR-CFG-002 | Resolution order: device → channel → branch → brand → tenant → plan → platform; first value wins unless a higher level locked the key. | [Proposed] | FR-CFG-001 |
| BR-CFG-003 | A setting can be written only at levels listed in `allowedLevels`. | [Proposed] | FR-CFG-002 |
| BR-CFG-004 | Platform support can view effective configuration only through audited support access. | [Proposed] | FR-CFG-003 |
| BR-CFG-005 | Enablement can never exceed entitlement. | [Proposed] | FR-CFG-004, 005 |
| BR-CFG-006 | Channel/module enablement is enforced server-side on every command. | [Proposed] | FR-CFG-004 |
| BR-CFG-007 | Dependencies are validated on save and on publish. | [Proposed] | FR-CFG-006 |
| BR-CFG-008 | Configuration changes are versioned and audited with old/new values. | [Proposed] | FR-CFG-007 |
| BR-CFG-009 | Legally mandatory invoice fields cannot be removed from templates. | [Proposed] [Verify] | FR-CFG-009 |
| BR-CFG-010 | Templates never override entitlements or existing values unless "overwrite" is explicitly chosen. | [Proposed] | FR-CFG-010 |
| BR-CFG-011 | Theme colors must pass WCAG AA contrast for their usage. | [Proposed] | FR-CFG-011 |
| BR-CFG-012 | Custom domains require verified DNS ownership. | [Proposed] | FR-CFG-012 |
| BR-CFG-013 | Missing translations fall back to the default language, never to an empty string. | [Proposed] | FR-CFG-013 |
| BR-CFG-014 | Disabling a channel/module drains in-flight transactions; it never deletes or orphans them. | [Proposed] | FR-CFG-014 |

## 4. Data touched

| Entity | Owned / read |
|---|---|
| SettingDefinition, SettingValue, ConfigVersion, Template | Owned |
| Theme | Stored on the brand (`org.brand.theme`, ORG); edited through FR-CFG-011 with `config.theme.manage` [CR-003] |
| Entitlement | Read (PLT) |
| Brand, Branch, Device, Table, Station | Read (ORG), for dependency checks |

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `config.setting.view` | ORG_ADMIN, BRANCH_MANAGER, OWNER, AUDITOR |
| `config.settings.edit_tenant` / `config.settings.edit_branch` (scope-bound) | ORG_ADMIN, OWNER; BRANCH_MANAGER at branch level |
| `config.setting.lock` | OWNER, ORG_ADMIN |
| `config.module.enable` | OWNER, ORG_ADMIN |
| `config.template.manage` | OWNER, ORG_ADMIN, PLATFORM_SUPPORT (via support access) |
| `config.theme.manage` | OWNER, ORG_ADMIN, MARKETING_MANAGER |

## 6. Open questions and resolved decisions

| ID | Question |
|---|---|
| Q-163 | Should customer UIs show Bengali digits (০-৯) for prices when Bangla is selected, or Latin digits? |
| Q-164 | **Answered 2026-12-21 (→ Q-227):** pilot defaults are seeded as listed in FR-CFG-008; the client may change them at onboarding. |

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C13/C15/C16/C24 setting keys, template kinds, theme owner | CR-003 / APR-007 |
| v1.2 | 2026-12-21 | CR-C27 four setting keys; CR-C30 R1 examples in FR-CFG-004 AC-1/AC-4 and FR-CFG-008 AC-1 | CR-005 / APR-008 |
