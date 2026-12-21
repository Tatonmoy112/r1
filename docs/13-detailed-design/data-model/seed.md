# Seed — platform reference data

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · DDL: [sql/900_seed.sql](sql/900_seed.sql) · Related: [permissions-matrix](../../04-requirements/permissions-matrix.md), [FR-CFG](../../04-requirements/functional/FR-CFG.md), [FR-NTF](../../04-requirements/functional/FR-NTF.md), [cfg](cfg.md), [ntf](ntf.md), [design-conventions](../design-conventions.md)

`900_seed.sql` loads after every schema file. It inserts the platform-global reference data that every environment must share.

It does **not** seed tenants, users, plans or prices. Plans wait for Q-168; tenants come from onboarding. Demo and test data belong to the test fixtures, not the migrations.

## 1. Contents

| Table | Rows | Source |
|---|---|---|
| `plt.feature` | 30: 7 CHANNEL, 13 MODULE, 10 LIMIT | FR-CFG-004/005, FR-PLT-004, ADR-013 |
| `iam.permission` | 146 R1 permissions: 137 TENANT realm, 9 PLATFORM realm (14 added by CR-003, `billing.check.write_off` by CR-005, `iam.user.reset_mfa` by CR-007) | permissions-matrix §2.1–2.9 and the R1 rows of §2.10 |
| `iam.role_template` | 15 | permissions-matrix §3 |
| `iam.role_template_permission` | 509 grants | permissions-matrix §3; owning FRs where finer |
| `cfg.setting_definition` | 74 keys (4 added by CR-005, CR-C27) | FR-CFG-008 and every other key named in the baseline (§4) |
| `cfg.business_template` | 1: CASUAL_DINING v1, PUBLISHED | FR-CFG-010 AC-1, Q-227 pilot defaults |
| `ntf.notification_type` | 19 | FR-NTF-001 and the producer FRs |

**Grants per role template:**

| Role | Grants | Role | Grants | Role | Grants |
|---|---|---|---|---|---|
| OWNER | 134 | HOST | 6 | EXPO | 7 |
| ORG_ADMIN | 56 | KITCHEN_MANAGER | 9 | PACKER | 4 |
| BRANCH_MANAGER | 107 | KITCHEN_STAFF | 5 | ACCOUNTANT | 16 |
| SUPERVISOR | 71 | BARTENDER | 3 | AUDITOR | 21 |
| CASHIER | 43 | WAITER | 23 | MARKETING_MANAGER | 4 |

## 2. Deterministic IDs

Every seeded row gets a name-based UUID (RFC 9562 version 8), so IDs are identical in every environment and in the generated docs. Fixtures and tests can refer to them by name.

```sql
pg_temp.seed_uuid(name) = md5('r1-seed:' || name), with version nibble 8 and variant 8
```

| Kind | Name pattern | Example |
|---|---|---|
| feature | `feature:<code>` | `feature:channel.qr` |
| permission | `permission:<code>` | `permission:billing.check.void` |
| role template | `role_template:<code>` | `role_template:CASHIER` |
| setting | `setting:<key>` | `setting:offline.max_hours` |
| business template | `business_template:<code>:<version>` | `business_template:CASUAL_DINING:1` |
| notification type | `notification_type:<code>` | `notification_type:ITEM_READY` |

Application rows still use UUIDv7. Version 8 marks reference data and never collides with v7.

The seed can be re-run: every insert is `ON CONFLICT DO NOTHING`. Changing a seeded row needs a new forward migration (design-conventions §1); the seed file is never edited after release.

## 3. Role templates

- **Template permissions are a copy-on-create source.** When a tenant is created, `iam.role` and `iam.role_permission` rows are copied from the templates, so a tenant can later change its roles without touching the templates (FR-IAM-003).
- **OWNER** gets every TENANT-realm R1 permission except three:
  - `kitchen.ticket.bump` and `kitchen.ticket.recall`, which are hands-on KDS actions;
  - `pricing.discount.request`, because an owner applies discounts and never requests them.

  This keeps the owner's grant list complete when R1 permissions are added.
- **PACKER** holds `fulfillment.pickup.collect`, so a packer can hand over a takeaway order (CR-005, CR-C35; permissions-matrix §3).
- **`billing.check.write_off`** (CR-005, CR-C28) goes to BRANCH_MANAGER; OWNER holds it as a TENANT-realm R1 permission.
- **`iam.user.reset_mfa`** (CR-007, CR-C51) is held by OWNER only (as a TENANT-realm R1 permission).
- **No PLATFORM-realm permission is in any tenant template.** A seed check verifies it. Platform roles (SUPPORT_L1/L2, PLATFORM_ADMIN, …) map to permissions in code (`plt.platform_user.platform_role`), so there is no seeded platform role mapping (CR-003; recorded in permissions-matrix §3).
- **Where the matrix and an owning FR differ**, the stricter source is used, as listed in §6.
- **Limits are not permissions.** Discount, refund and paid-out limits are `ROLE_MAP` settings (cfg §4).

## 4. Setting definitions

**Coverage.**
- **Enablement:** `channel.<code>.enabled` for the 7 channels, `channel.qr.mode`, `module.<code>.enabled` and `fulfillment.<type>.enabled`. Each enablement key has `requires_feature_code`.
- **FR-CFG-008:** every business-rule parameter.
- **Offline guardrails:** `offline.*`.
- **Other keys named in the FRs**, for example ordering, dining, pricing, kitchen, device and security keys.
- **Localization:** FR-CFG-013.
- **Platform-level operation:** PLATFORM only; grace periods and retention.

**Key naming normalization.** Keys are lower snake_case, dot-separated, `<context>.<name>`.

| Baseline spelling | Registry key | Why |
|---|---|---|
| `sync.offline.maxHours`, `…maxDiscountPercent` (offline-and-sync §8) | `offline.max_hours`, `offline.max_discount_percent` | FR-CFG-008 names the `offline.*` family |
| `sync.offline.allowManualMfsReference` | `payments.mfs_manual_offline_allowed` | Payments owns the rule (BR-SYN-008) |
| `sync.offline.allowRefunds` | — (dropped) | Refunds are never allowed offline; BR-SYN-008 is not configurable |
| `ordering.qr.mode = ORDER_ENABLED` (multi-tenancy §4.2) | `channel.qr.mode = ORDER` | FR-CFG-004 wording |
| `billing.serviceCharge.percent` | — (PRC charge rule) | Service charge is a pricing rule with scope, not a setting (FR-PRC-005) |
| `kitchen.ticketAging.thresholdsMin` | `kitchen.ticket_aging_thresholds_min` | Snake case |
| `payment.timing.<channel>` with level CHANNEL | `payment.timing.<channel>`, levels TENANT, BRANCH | The channel is already in the key |

**[Proposed] defaults.** These values are not stated in the baseline. They are marked in the definitions and must be confirmed with the client before go-live:

| Key | Default | Note |
|---|---|---|
| `ordering.acceptance_timeout_minutes` | 5 | Escalation of unaccepted orders |
| `dining.service_request_escalation_seconds` | 120 | |
| `kitchen.ready_escalation_minutes` | 3 | |
| `pricing.cash_rounding_unit` | 0 (off) | Rounding rule is part of G-TAX |
| `pricing.max_manual_discount_percent` | CASHIER 10, WAITER 0, OWNER unlimited | SUPERVISOR and BRANCH_MANAGER have no value in FR-CFG-008 ("per role limit"), so they are left out (limit 0 until set at onboarding) |
| `retention.audit_years`, `retention.financial_years`, `training.retention_days` | 6, 6, 30 | New keys for NFR-RET and FR-PLT-016 |
| `pricing.max_manual_discount_amount` | no amount cap | New key: FR-PRC-008 "max amount per check" per role (CR-003, CR-C16) |
| `qr.order_caps` | order value ৳10,000; 10 per line | New key: FR-QR-014 AC-2, BR-QR-004 (CR-005, CR-C27) |
| `dining.service_request_rate_limit_seconds` | 60 | New key: FR-QR-010 AC-2 (CR-005, CR-C27) |
| `kitchen.print_default_modifiers` | false | New key: FR-CAT-005 AC-2 (CR-005, CR-C27) |
| `cash.shift_close_open_orders_policy` | TRANSFER | New key: FR-CSH-006 (a) BLOCK, (b) TRANSFER, (c) FLAG; default (b) (CR-005, CR-C27) |

## 5. Business template CASUAL_DINING v1

The pilot template (FR-CFG-010 AC-1). Applying it creates or keeps, as listed in `cfg.template_application`:

| Part | Content |
|---|---|
| Settings | Channels QR (ORDER), POS, waiter and phone on; dine-in and takeaway on; KDS and offline on; manual acceptance; void-after-fire needs approval; Q-227 limits (discount CASHIER 10 %, paid-out CASHIER ৳500, refunds BRANCH_MANAGER ৳5,000); single-cashier shifts; variance threshold ৳100; offline 12 h and 10 % discount cap |
| Roles | 12 of the 15 templates. PACKER, AUDITOR and MARKETING_MANAGER are added on request. |
| Stations (sample) | KITCHEN, GRILL, BAR, EXPO |
| Categories (sample) | Starters, Mains, Rice & biryani, Desserts, Drinks (EN/BN) |
| Charge rule | Service charge on dine-in, 0 % (configurable, FR-PRC-005) |
| Document templates | All 8 kinds, 80 mm, bilingual (X/Z reports EN) |
| Reason codes | 16 codes over 12 action types, plus a system OTHER for every action type |

## 6. Notification types

19 R1 types. Each has a producer context, priority, default target, EN/BN title, ack and escalation key, LAN capability and TTL.

- **Ordering:** QR_ORDER_TO_ACCEPT, ORDER_ACCEPTANCE_OVERDUE.
- **Kitchen:** ITEM_READY, ORDER_READY, READY_NOT_SERVED, PRINTER_FAILED.
- **Dining:** SERVICE_REQUEST, BILL_REQUESTED.
- **Approvals:**
  - Pricing: DISCOUNT_APPROVAL_REQUESTED.
  - Payments: REFUND_APPROVAL_REQUESTED.
  - Cash: SHIFT_VARIANCE_APPROVAL.
- **Sync:** CONFLICT_RAISED, SYNC_STUCK, BRANCH_OFFLINE, OFFLINE_LIMIT_APPROACHING.
- **Payments:** PAYMENTS_TO_VERIFY.
- **IAM:** PIN_LOCKOUT.
- **Platform:** SUPPORT_ACCESS_REQUESTED and SUPPORT_EMERGENCY_ACCESS, both targeting the owner user.

## 7. Seed checks (run in validation)

- No PLATFORM permission in a tenant template.
- Every `default_value` matches its `value_type` and enum.
- Every template setting key exists and is written at an allowed level.
- Every template role code exists.
- Every `escalation_setting_key` exists in the registry.

## 8. CR candidates

Decided with APR-007 and applied as CR-003: SEED-1..4 → CR-C12/C19 (permissions added to the matrix; `catalog.publish` for BRANCH_MANAGER kept; ORG_ADMIN exports not granted; platform mapping in code recorded in matrix §3); SEED-5 resolved in design; SEED-6 → CR-C16 (defaults confirmed at onboarding).

| # | Candidate |
|---|---|
| SEED-1 | FR-CAT §5 uses `catalog.view`, `catalog.import` and `catalog.export`, which are **missing from the permissions matrix**. Not seeded; add them to matrix §2 or change FR-CAT. |
| SEED-2 | `catalog.publish`: matrix §3 grants it to BRANCH_MANAGER, FR-CAT does not. The seed follows the matrix; confirm. |
| SEED-3 | ORG_ADMIN `audit.log.export` and `reports.export`: the matrix ✓, the owning FRs do not list ORG_ADMIN. The seed follows the FRs (not granted); confirm. |
| SEED-4 | The platform role → permission mapping is code, not data; record this in the permissions matrix §2.10. |
| SEED-5 | Discount reason codes: `aud.reason_code` (DISCOUNT) is the single list. G2's pricing model must not keep a second one. |
| SEED-6 | Confirm the [Proposed] defaults in §4 with the client. |
