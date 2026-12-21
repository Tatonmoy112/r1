# PRC — Pricing, tax and charges (schema `prc`)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · DDL: [sql/110_prc.sql](sql/110_prc.sql) · Related: [FR-PRC](../../04-requirements/functional/FR-PRC.md), [business-rules](../../04-requirements/business-rules.md) (BR-PRC), [ADR-009](../../11-adr/ADR-009-money-snapshots-append-only.md), [conceptual-erd §4.3](../../06-domain-model/conceptual-erd.md), [cat](cat.md), [ord](ord.md), [design-conventions](../design-conventions.md)

`prc` holds every input of the shared price calculator (`calculate(input, rulesSnapshot)` in `packages/domain`):
- the tenant price mode over time (tax-exclusive or tax-inclusive);
- tax categories, platform tax-profile templates, tenant tax profiles and their effective-dated VAT/SD rules, and the branch → profile assignment;
- price lists with their entries;
- charge rules (service, packaging; delivery in R2);
- discount reasons;
- the immutable, per-branch **pricing snapshot**, which servers and offline devices evaluate.

**Model decision: one published snapshot per branch.** The master tables are edited freely, but the calculator never reads them. Publishing the catalog, or changing any pricing input, rebuilds `prc.pricing_snapshot` for the affected branches. Each order records the snapshot and calculator version it was priced with (FR-PRC-012, BR-PRC-019), so the cloud and an offline POS compute the same totals.

**Not tables, by design:**
- Per-role discount limits and rounding are CFG settings: `pricing.max_manual_discount_percent`, `pricing.cash_rounding_unit`, `pricing.round_all_methods`, `pricing.service_charge_taxable` (FR-CFG-008). They travel in the snapshot.
- Discount approvals are `iam.approval` rows.
- Applied discounts and charges live on the order and the check: `ord.order_item_discount`, and `bil` check discounts and charges.
- Promotions and coupons are R2/R3.

## 1. ERD

```mermaid
erDiagram
  TENANT ||--o{ PRICE_MODE_PERIOD : "price mode over time"
  TENANT ||--o{ TAX_CATEGORY : defines
  TAX_PROFILE_TEMPLATE ||--|{ TAX_PROFILE_TEMPLATE_RULE : contains
  TAX_PROFILE_TEMPLATE |o--o{ TAX_PROFILE : "adopted as"
  TAX_PROFILE ||--|{ TAX_RULE : "VAT/SD components"
  TAX_CATEGORY ||--o{ TAX_RULE : "taxed by"
  BRANCH ||--o{ BRANCH_TAX_PROFILE : "assigned over time"
  TAX_PROFILE ||--o{ BRANCH_TAX_PROFILE : "used by"
  PRICE_LIST ||--o{ PRICE_LIST_ENTRY : prices
  BRAND |o--o{ PRICE_LIST : "brand scope"
  BRANCH |o--o{ PRICE_LIST : "branch scope"
  BRANCH |o--o{ CHARGE_RULE : "branch scope"
  TAX_CATEGORY |o--o{ CHARGE_RULE : "taxes charge"
  BRANCH ||--o{ PRICING_SNAPSHOT : receives
```

`PRICE_LIST_ENTRY.target_id` points to a `cat` product, variant or modifier, and `PRICING_SNAPSHOT.catalog_version_id` to `cat.catalog_version`. Both are soft references.

## 2. Tables

There are 11 tables. Nine are tenant-scoped, with RLS ENABLE + FORCE and policy `tenant_isolation`. Two are PLATFORM-GLOBAL.

| Table | Scope | Key columns | Purpose |
|---|---|---|---|
| `prc.price_mode_period` | tenant | `price_mode` (TAX_EXCLUSIVE/TAX_INCLUSIVE), `effective_from` | Tenant price mode over time; no row = TAX_EXCLUSIVE (BR-PRC-006) |
| `prc.tax_category` | tenant | `code`, `name` | STANDARD_FOOD, BEVERAGE, SERVICE_CHARGE … (BR-PRC-005) |
| `prc.tax_profile_template` | **global** | `code`, `is_default`, `reviewed_on`, `source_ref` | NBR-derived profiles maintained by the platform |
| `prc.tax_profile_template_rule` | **global** | `tax_category_code`, `tax_type`, `rate_percent`, `taxable_base`, `effective_from/_to` | Template components |
| `prc.tax_profile` | tenant | `code`, `template_id` | Tenant profile, usually adopted from a template |
| `prc.tax_rule` | tenant | `tax_type` (VAT/SD), `rate_percent`, `taxable_base` (NET/NET_PLUS_SD), `calc_order`, `fulfillment_types[]`, `is_enabled`, `effective_from/_to` (dates) | One tax component of a category in a profile (FR-PRC-003/004) |
| `prc.branch_tax_profile` | tenant | `branch_id`, `tax_profile_id`, `effective_from` (date) | Profile assignment per branch over time |
| `prc.price_list` | tenant | `scope_kind` (TENANT/BRAND/BRANCH), `brand_id`, `branch_id`, `channel`, `fulfillment_type`, `priority`, `valid_from/_to` | Price overrides (FR-PRC-001) |
| `prc.price_list_entry` | tenant | `target_kind` (PRODUCT/VARIANT/MODIFIER), `target_id`, `price_minor`, `removed_at` | One override price |
| `prc.charge_rule` | tenant | `kind` (SERVICE/PACKAGING/DELIVERY), `calc_method` (PERCENT/FIXED_PER_ORDER/FIXED_PER_ITEM), `rate_percent`/`amount_minor`, `channels[]`, `fulfillment_types[]`, `min_guests`, `tax_category_id`, `is_waivable` | Check-level charges (FR-PRC-005/006/007) |
| `prc.pricing_snapshot` | tenant | `snapshot_no`, `status` (PUBLISHED/SUPERSEDED), `catalog_version_id`, `content`, `content_sha256`, `min_calculator_version`, `trigger_kind` | Immutable calculator rules of one branch |

## 3. Mapping from the conceptual model

| Conceptual (§4.3) | Physical | Note |
|---|---|---|
| TENANT.price_mode | `prc.price_mode_period` | Effective-dated, so a change never re-prices submitted orders (Q-114, Q-156) |
| TAX_CATEGORY | `prc.tax_category` | |
| TAX_PROFILE / TAX_RATE | `prc.tax_profile` + `prc.tax_rule`; platform templates `prc.tax_profile_template(_rule)` | One row per component (VAT, SD), so VAT-on-SD (`NET_PLUS_SD`) is expressible (Q-112) |
| BRANCH.tax_profile | `prc.branch_tax_profile` | Effective-dated (CAND-05) |
| PRICE_LIST / PRICE_ENTRY | `prc.price_list` + `prc.price_list_entry` | Entry targets are soft references into `cat` |
| SERVICE_CHARGE_RULE, PACKAGING_RULE | `prc.charge_rule` (`kind`) | One table for all check-level charges; DELIVERY is R2 |
| DISCOUNT_RULE (limits) | CFG settings + `iam.approval` | Not a table (FR-CFG-008) |
| DISCOUNT_REASON | `aud.reason_code` with `action_type = DISCOUNT` (`applies_to`, `is_comp`) | Single reason list; managed with `pricing.discount_reason.manage` |
| (rulesSnapshot, ADR-009) | `prc.pricing_snapshot` | Physical form of the calculator input |
| PROMOTION / COUPON | not modelled | R2/R3 |

## 4. Design notes

- **Rates.** `rate_percent` is `core.percent`, numeric(6,3): 5% is stored as `5.000`, which equals 500 basis points. FR-PRC speaks of basis points and ADR-009 of numeric(9,4); the conventions type is used here and the mismatch is raised as a CR candidate. All amounts are bigint poisha (`*_minor`).
- **Effective dating.** Tax rules and branch profile assignments use `date` values in the **branch time zone**: `effective_from` is inclusive and `effective_to` exclusive. An order at 23:59 on the day before a change uses the old rate (FR-PRC-004 AC-3). A rate change closes the old row and inserts a new one; a rate that has been used is never edited.
- **Tax lines.** Each enabled component that applies to the line's category and fulfillment type becomes one `ord.order_item_tax` row, evaluated in `calc_order`. `taxable_base = NET_PLUS_SD` means VAT is charged on the net amount plus SD. The pilot profile has SD switched off (`is_enabled = false`, Q-112).
- **Templates.** Three templates are seeded: RESTAURANT_STANDARD (VAT 5%, default), HOTEL_BAR_RESTAURANT (VAT 15%) and CATERING (VAT 15%). The values are [Verify] at gate G-TAX. The seed rows belong in `900_seed.sql`, owned by G4. Onboarding copies the default template into `prc.tax_profile` and `prc.tax_rule`. `app_runtime` can read the templates but not write them.
- **Price resolution (BR-PRC-001/002).** The most specific scope wins: branch > brand > tenant, then channel + fulfillment > channel > none, then `priority`, then the catalog base price. Two candidate lists with the same specificity and priority are an ambiguity that **blocks catalog publishing** (SI-CAT-07). The resolved `price_list_id` and `price_source` are stored on `ord.order_item`.
- **Charges.**
  - SERVICE: percent or fixed, with channel, fulfillment and minimum-guest filters. The pilot rate is 0%.
  - PACKAGING: fixed per eligible item (products with `is_packaging_unit`) or per order. It never applies to DINE_IN, which a CHECK enforces (BR-PRC-011).
  - A charge is taxable when `tax_category_id` is set.
  - Waiving a SERVICE charge needs `pricing.service_charge.waive`.
  - The applied amounts are snapshotted on `bil` check charges, not here.
- **Snapshot content.** The snapshot contains:
  - the price mode;
  - the resolved price lists of the branch;
  - the tax profile with its rules and effective dates;
  - charge rules and discount reasons;
  - the CFG pricing settings.

  Its JSON Schema belongs to D-03 (`schema_version` 1). `content_sha256` lets devices verify what they downloaded. `min_calculator_version` blocks devices whose calculator is too old (NFR-UPG-002).
- **Immutability.** The trigger `prc.guard_pricing_snapshot()` allows only PUBLISHED → SUPERSEDED. DELETE is allowed only as an `app_platform` purge with `app.retention_purge = on`. The unique partial index `uq_pricing_snapshot_published` keeps one live snapshot per branch.
- **Deletes.** Masters are archived (`archived_at`) and price-list entries are soft-removed (`removed_at`). `app_runtime` never deletes.
- **RLS.** All tenant tables use the standard `tenant_isolation` policy. The two template tables have no `tenant_id` (PLATFORM-GLOBAL), are readable by `app_runtime`, and only `app_platform` writes them. Devices and guests never read `prc` tables directly: they receive the snapshot through sync and the API.

## 5. Service-enforced invariants

| # | Invariant | Rule |
|---|---|---|
| SI-PRC-01 | For one profile, category and tax type, the `[effective_from, effective_to)` ranges of `tax_rule` do not overlap (no btree_gist exclusion on PGlite) | BR-PRC-004 |
| SI-PRC-02 | A used rate is never edited: a change closes the row (`effective_to`) and inserts a new one. Only `is_enabled` and `effective_to` may change after first use. | BR-PRC-009, FR-PRC-004 |
| SI-PRC-03 | Every active branch has a `branch_tax_profile` in force before go-live and before any order | FR-PLT-016 |
| SI-PRC-04 | Every tax category used by a published product or a taxable charge has at least one enabled rule in each profile assigned to a branch that sells it | BR-PRC-005 |
| SI-PRC-05 | Price lists with the same specificity, priority and overlapping validity, which both price the same target, are an ambiguity that blocks publishing | BR-PRC-002 |
| SI-PRC-06 | `price_list_entry.target_id` exists in `cat` with the matching `target_kind` and belongs to a brand in the list's scope; checked at publish | FR-PRC-001 |
| SI-PRC-07 | A BRANCH-scope list with `brand_id` set requires that the branch serves the brand (`org.branch_brand`) | FR-PRC-001 |
| SI-PRC-08 | A pricing snapshot is rebuilt and published for each affected branch, in the same transaction as the catalog publish or the pricing change; `snapshot_no` increases by 1 per branch | FR-PRC-012 |
| SI-PRC-09 | A manual discount above the role limit (`pricing.max_manual_discount_percent`) needs an approved `iam.approval`; a discount always carries a reason, and a note when `requires_note` | BR-PRC-013, FR-PRC-008 |
| SI-PRC-10 | Waiving a waivable SERVICE charge needs `pricing.service_charge.waive`; a non-waivable charge cannot be waived | FR-PRC-005 |
| SI-PRC-11 | The calculator (`packages/domain`) is the only producer of order and check totals. Server and device run the same version, and the server recomputes and compares the client quote hash at submission. | ADR-009, BR-PRC-019 |
| SI-PRC-12 | Price-mode periods take effect at `effective_from` and never re-price submitted orders; a tenant has only one current mode | BR-PRC-006 |

## 6. Indexes, retention and partitioning

| Table | Indexes beyond PK/unique | Retention | Partitioning |
|---|---|---|---|
| `price_mode_period` | — | Life of tenant | none |
| `tax_category` | — | Life of tenant (archived) | none |
| `tax_profile_template`, `_rule` | `uq_tax_profile_template_default` (partial), `ix_tax_profile_template_rule_template` | Platform; kept as history | none |
| `tax_profile` | — | Life of tenant (archived) | none |
| `tax_rule` | `ix_tax_rule_profile` | ≥ 6 years after `effective_to`: invoices reference the rates (NFR-AUD-001) | none |
| `branch_tax_profile` | — | ≥ 6 years | none |
| `price_list` | `ix_price_list_scope` (partial) | Life of tenant (archived) | none |
| `price_list_entry` | `ix_price_list_entry_target` (partial) | Life of list | none |
| `charge_rule` | `ix_charge_rule_branch` (partial) | Life of tenant (archived) | none |
| `pricing_snapshot` | `uq_pricing_snapshot_published` (partial) | ≥ 6 years: orders reference the snapshot (NFR-AUD-001) | none (about 1 row per branch per change) |
