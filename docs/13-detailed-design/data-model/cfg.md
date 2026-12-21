# CFG — Configuration (schema `cfg`)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · DDL: [sql/040_cfg.sql](sql/040_cfg.sql) · Seed: [seed](seed.md) · Related: [FR-CFG](../../04-requirements/functional/FR-CFG.md), [multi-tenancy-and-config](../../07-architecture/multi-tenancy-and-config.md), [ADR-013](../../11-adr/ADR-013-configuration-entitlements.md), [conceptual-erd §4.2](../../06-domain-model/conceptual-erd.md), [design-conventions](../design-conventions.md)

`cfg` answers "is it switched on here, and how does it behave?" It holds:
- the typed setting registry;
- setting values at every level, with locks and history;
- the tenant's config version, which devices sync against;
- enablement drains;
- the dependency-check log, which also records the go-live checklist evaluation;
- business templates and document templates.

It never grants anything: entitlements are in `plt`, permissions in `iam`. The branch TRAINING/LIVE mode is on `org.branch` ([org](org.md) §4).

## 1. ERD

```mermaid
erDiagram
  SETTING_DEFINITION ||--o{ PLATFORM_SETTING_VALUE : "platform / plan value"
  SETTING_DEFINITION ||--o{ SETTING_VALUE : "tenant-level revisions"
  PLAN_VERSION ||--o{ PLATFORM_SETTING_VALUE : "plan defaults"
  FEATURE ||--o{ SETTING_DEFINITION : "requires entitlement"
  TENANT ||--|| CONFIG_VERSION : "versioned by"
  TENANT ||--o{ SETTING_VALUE : sets
  BRAND ||--o{ SETTING_VALUE : "BRAND level"
  BRANCH ||--o{ SETTING_VALUE : "BRANCH / CHANNEL level"
  DEVICE ||--o{ SETTING_VALUE : "DEVICE level"
  SETTING_VALUE |o--o{ SETTING_VALUE : "rollback of"
  SETTING_DEFINITION ||--o{ DRAIN_OPERATION : "disabling key"
  BRANCH ||--o{ DRAIN_OPERATION : drains
  BRANCH ||--o{ DEPENDENCY_CHECK : "validated for"
  BUSINESS_TEMPLATE ||--o{ TEMPLATE_APPLICATION : "applied as"
  TEMPLATE_APPLICATION ||--o{ SETTING_VALUE : writes
  TENANT ||--o{ DOCUMENT_TEMPLATE : prints
  BRANCH ||--o{ DOCUMENT_TEMPLATE : "branch override"
```

## 2. Tables

| Table | Tenant-scoped | Mutability | Purpose |
|---|---|---|---|
| `cfg.setting_definition` | PLATFORM-GLOBAL | seeded | Typed registry: schema, default, allowed and lockable levels, entitlement, dependency rules, sensitivity, offline relevance, timing, FR refs |
| `cfg.platform_setting_value` | PLATFORM-GLOBAL | **append-only** | PLATFORM overrides (incl. compliance locks) and PLAN-level values |
| `cfg.config_version` | tenant · RLS | mutable counter | Monotonic config version per tenant |
| `cfg.setting_value` | tenant · RLS | **append-only** | Revisions per (key, level, scope): TENANT, BRAND, BRANCH, CHANNEL (per branch), DEVICE |
| `cfg.drain_operation` | tenant · RLS | mutable | DRAINING → DISABLED / CANCELLED when a channel, module or fulfillment type is switched off |
| `cfg.dependency_check` | tenant · RLS | **append-only** | Results of FR-CFG-006 rules and of the go-live checklist |
| `cfg.business_template` | PLATFORM-GLOBAL | versioned | CASUAL_DINING (pilot) and later templates |
| `cfg.template_application` | tenant · RLS | **append-only** | What a template application changed, kept or skipped |
| `cfg.document_template` | tenant · RLS | mutable | Editable parts of the receipt, pre-bill, VAT invoice, KOT, change KOT, X/Z report and token |

**Platform-global tables and why.**
- `setting_definition` is code-defined and the same for every tenant (BR-CFG-001).
- `platform_setting_value` holds platform defaults and plan values, which have no tenant.
- `business_template` is the platform's onboarding catalog.

`app_runtime` reads these tables and never writes them.

## 3. Mapping from the conceptual model

| Conceptual (§4.2) | Physical | Note |
|---|---|---|
| SETTING_DEFINITION (`lowest_overridable_level`, `lockable`) | `cfg.setting_definition` (`allowed_levels[]`, `lockable_levels[]`, …) | ADR-013 §1 fields; a level *set* replaces "lowest level", so e.g. `dining.qr_auto_open_session` can be BRANCH-only |
| SETTING_VALUE (`level`, `scope_id`, `locked`, `version`) | `cfg.setting_value` + `cfg.platform_setting_value` | Scope is typed columns with composite FKs instead of one `scope_id`. History is append-only revisions (ADR-013 §2). PLATFORM and PLAN values are split out because they have no tenant. |
| ConfigVersion (FR-CFG §1) | `cfg.config_version` + `setting_value.config_version_no` | |
| Template (FR-CFG-009) | `cfg.document_template` | Layout is code; only the editable parts are rows |
| Theme (FR-CFG-011) | `org.brand.theme` (G1) | Not duplicated in `cfg` (CR-003, CR-C15) |
| (FR-CFG-010 templates) | `cfg.business_template`, `cfg.template_application` | |
| (FR-CFG-014 draining) | `cfg.drain_operation` | |
| (FR-CFG-006 AC-2 "check result is logged") | `cfg.dependency_check` | |

## 4. Design notes

- **One mechanism for enablement.** Channel, module and fulfillment enablement are ordinary BOOLEAN settings: `channel.<code>.enabled`, `module.<code>.enabled` and `fulfillment.<type>.enabled`. Each has `requires_feature_code`, so the resolver caps them by entitlement (BR-CFG-005).
  - When one is switched off while transactions are in flight, a `drain_operation` row records the drain. The value itself is already `false`, so new intake is rejected at once (BR-CFG-006). Existing orders, sessions and payments finish.
  - The drain completes automatically when nothing remains, or when an admin confirms.
- **Resolution** follows ADR-013 §3. The pure resolver runs in `packages/domain`, on the server and on devices:
  1. Start from `setting_definition.default_value`.
  2. Apply the current `platform_setting_value` (PLATFORM, then the subscription's PLAN version).
  3. Apply `setting_value` at TENANT → BRAND → BRANCH → CHANNEL → DEVICE, taking for each scope the latest revision with `effective_from ≤ now()`.
  4. Stop at a locked value.
  5. If the key requires a feature the tenant is not entitled to, return the disabled value with source `ENTITLEMENT`.

  The result carries its source level and revision. The "effective configuration" view (FR-CFG-003) reads it.
- **History and rollback.** Every change inserts a new revision; nothing is updated (FR-CFG-007).
  - A rollback is `change_kind = ROLLBACK` pointing at the restored revision.
  - CLEAR removes an override, so the key falls back to the level above.
  - Before and after values also go to `aud.audit_entry` in the same transaction (BR-CFG-008).
- **Scheduled changes.** `effective_from` in the future (FR-CFG-007 AC-1). The revision is shipped to devices immediately with the delta, and the device resolver applies it by time.
  - Server caches carry `valid_until` = the next pending `effective_from`, so they expire at the switch time without a job.
  - `effective_timing = NEXT_BUSINESS_DAY` keys, such as `cash.shift_mode` and `business_day.cutover_time`, get `effective_from` = the branch's next business-day open, computed by the service.
- **Config version.** One counter per tenant. Each change takes the row lock and increments it, then stamps the number on the changed rows: setting revisions, document templates and template applications.
  - Devices and the edge agent keep it as their `CONFIG` cursor (`syn.sync_cursor`) and pull rows above it.
  - The outbox event carries the number. Devices never apply an older version (BR-SYN-015).
- **Safe points.** Values of FINANCIAL and SECURITY keys apply on devices only to new orders and new checks. Open checks keep their priced snapshot (FR-PRC-013).
- **Per-role limits** are `ROLE_MAP` values `{"CASHIER": 10, …}`, keyed by tenant role code: discount %, paid-out and refund limits. The permissions matrix makes limits role attributes, not permissions. A role missing from the map has limit 0, so it needs an override; `null` means unlimited.
- **Go-live checklist (FR-PLT-016).** ORG's go-live command calls CFG's checklist evaluation. CFG writes a `dependency_check` row with `trigger_kind = GO_LIVE_CHECKLIST`, one item per checklist entry 1–9. ORG switches `org.branch.operating_mode` only after a PASS row in the same transaction.
- **Document templates.** Layout and legal content are code (`layout_version`), rendered by the edge agent (Bangla as raster, Q-169). Tenants edit header and footer text, logo, toggles, paper width and language.
  - A CHECK guarantees the minimum locked fields of the VAT invoice. The full legal list is fixed at G-TAX.
  - TRAINING receipts get their marker from the renderer.

## 5. Service-enforced invariants

| # | Invariant | Rule |
|---|---|---|
| SI-CFG-01 | A value is written only at a level in `allowed_levels`; otherwise `LEVEL_NOT_ALLOWED` | BR-CFG-003, FR-CFG-002 AC-2 |
| SI-CFG-02 | A value below a locked level is rejected with `SETTING_LOCKED`; `is_locked` only at `lockable_levels` and with `config.setting.lock` | FR-CFG-002 AC-1 |
| SI-CFG-03 | Every value validates against `value_schema` on save; the resolver re-validates defensively | FR-CFG-001 AC-3, FR-CFG-008 AC-2 |
| SI-CFG-04 | `revision_no` is contiguous per (key, level, scope), and `config_version_no` is the counter value taken under the lock in the same transaction | FR-CFG-007, BR-SYN-015 |
| SI-CFG-05 | Enabling a key with `requires_feature_code` needs the entitlement (`NOT_ENTITLED`); a plan never enables beyond itself | BR-CFG-005, FR-CFG-004 AC-2 |
| SI-CFG-06 | Saving a key with `dependency_rules` runs them and writes a `dependency_check`; FAIL ⇒ `DEPENDENCY_MISSING: <items>` and nothing saved | FR-CFG-006, BR-CFG-007 |
| SI-CFG-07 | Rules re-run on catalog publish and branch publish (BR-CFG-007) | FR-CFG-006 |
| SI-CFG-08 | Setting `*.enabled` to false with in-flight work starts exactly one DRAINING `drain_operation` per (scope, key); re-enabling cancels it; completion is audited | FR-CFG-014, BR-CFG-014 |
| SI-CFG-09 | Subscription EXPIRED starts drains only at the next business-day close of each branch | BR-PLT-009 |
| SI-CFG-10 | A template application never writes a non-entitled key and keeps existing values unless `is_overwrite`; the result lists applied, kept and skipped items | BR-CFG-010, FR-CFG-010 AC-2 |
| SI-CFG-11 | Theme colours and document template text pass validation (WCAG AA contrast for themes, `CONTRAST_TOO_LOW`; Bangla renders) | BR-CFG-011, FR-CFG-009 AC-1 |
| SI-CFG-12 | VAT invoice `locked_fields` include every legally mandatory field (G-TAX list) | BR-CFG-009 |
| SI-CFG-13 | Platform support writes only under an approved READ_WRITE grant (`support_grant_id`); FINANCIAL and SECURITY keys need `config.setting.lock` or edit permission at that level | FR-PLT-011, BR-CFG-004 |
| SI-CFG-14 | A device applies FINANCIAL and SECURITY changes only at safe points | multi-tenancy-and-config §5 |

## 6. Indexes, retention and partitioning

| Table | Indexes beyond PK/unique | Retention | Partitioning |
|---|---|---|---|
| `setting_value` | `uq_setting_value_revision` (expression), `ix_setting_value_config_version`, `ix_setting_value_branch` (partial) | Life of tenant (configuration history is audit evidence) | none (low volume) |
| `platform_setting_value` | `uq_platform_setting_value_revision` | forever | none |
| `drain_operation` | `uq_drain_operation_active` (partial) | Life of tenant | none |
| `dependency_check` | `ix_dependency_check_branch` | 2 years; go-live rows for the life of the branch | none |
| `document_template` | `uq_document_template_active` (partial) | Life of tenant | none |
| `business_template` | `uq_business_template_published` (partial) | forever | none |

## 7. Events (input to D-04)

Event names follow design-conventions §3:
- `config.settings.changed`: carries `configVersion`, the scopes and the keys. It is consumed by every context's cache, realtime (device delta) and the edge agent.
- `config.enablement.draining` and `config.enablement.disabled`.
- `config.template.applied`.
- `config.document_template.changed`.

## 8. CR candidates

All accepted with APR-007 and applied as CR-003 (CFG-1, CFG-2 → CR-C13; CFG-3, CFG-4 → CR-C15; CFG-5 → CR-C16). The DDL kinds now include CREDIT_NOTE and TEST.

| # | Candidate |
|---|---|
| CFG-1 | [multi-tenancy-and-config §4.2](../../07-architecture/multi-tenancy-and-config.md) uses `ordering.qr.mode = ORDER_ENABLED`, `billing.serviceCharge.percent` and `kitchen.ticketAging.thresholdsMin`. Align them with FR-CFG-004 `channel.qr.mode = ORDER`, with the PRC charge rule (not a setting), and with snake_case `kitchen.ticket_aging_thresholds_min`. |
| CFG-2 | FR-CFG-008 `payment.timing.<channel>` lists allowed levels "tenant, branch, channel". With the channel in the key, the CHANNEL level is redundant, so the seed uses TENANT and BRANCH with lower-case channel suffixes. Record this in FR-CFG-008. |
| CFG-3 | FR-CFG §1 and §4 list Theme as CFG-owned. The physical model keeps it on `org.brand.theme` (one per brand, G1). Update FR-CFG §4. |
| CFG-4 | FR-CFG-009 template types lack a CREDIT_NOTE (Mushak 6.7) print template, which BIL needs. Add it (G-TAX). |
| CFG-5 | FR-CFG-008 says SUPERVISOR/BRANCH_MANAGER discount limit = "per role limit" but gives no number. The seed leaves them out of the map (limit 0, so they act by override). The pilot values are to be set at onboarding. Confirm with the client (Q-227 follow-up). |
