# CAT — Catalog (schema `cat`)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · DDL: [sql/100_cat.sql](sql/100_cat.sql) · Related: [FR-CAT](../../04-requirements/functional/FR-CAT.md), [FR-KIT-001](../../04-requirements/functional/FR-KIT.md), [business-rules](../../04-requirements/business-rules.md) (BR-CAT), [conceptual-erd §4.3](../../06-domain-model/conceptual-erd.md), [workflow 11](../../05-workflows/11-catalog-publish-and-sold-out.md), [prc](prc.md), [design-conventions](../design-conventions.md)

`cat` holds what a brand sells and when:
- menus with schedules, categories, products, variants and modifiers;
- allergen and dietary tags, and the tenant course list;
- availability rules and branch station-routing overrides;
- the runtime sold-out ("86") state of each branch;
- publications, and the immutable catalog version that each branch receives.

**Model decision: the master tables are the draft.** Editing changes the brand-level rows, but no channel reads them directly. Publishing validates the draft and writes one immutable `cat.catalog_version` per affected branch. Each version holds a complete, device-ready content snapshot, and channels, devices and order validation read only that snapshot. This meets BR-CAT-013 (published versions are immutable) and BR-CAT-014 (publishing is all or nothing), and devices sync a single document per branch (FR-SYN-010).

## 1. ERD

```mermaid
erDiagram
  BRAND ||--o{ MENU : owns
  MENU ||--o{ MENU_BRANCH : "published to"
  MENU ||--o{ MENU_CATEGORY : lists
  CATEGORY ||--o{ MENU_CATEGORY : "appears in"
  CATEGORY |o--o{ CATEGORY : "sub-category"
  CATEGORY ||--o{ PRODUCT : groups
  PRODUCT ||--o{ VARIANT : "sold as"
  PRODUCT ||--o{ PRODUCT_MODIFIER_GROUP : offers
  MODIFIER_GROUP ||--o{ PRODUCT_MODIFIER_GROUP : "reused by"
  MODIFIER_GROUP ||--|{ MODIFIER : contains
  PRODUCT ||--o{ PRODUCT_TAG : tagged
  TAG ||--o{ PRODUCT_TAG : labels
  COURSE |o--o{ PRODUCT : "default course"
  STATION_TYPE |o--o{ PRODUCT : "default routing"
  PRODUCT ||--o{ PRODUCT_COMPONENT_ROUTE : "component routing"
  MENU ||--o{ SCHEDULE_WINDOW : "active during"
  CATEGORY ||--o{ SCHEDULE_WINDOW : "active during"
  PRODUCT ||--o{ AVAILABILITY_RULE : "restricted by"
  BRANCH ||--o{ STATION_ROUTING : overrides
  STATION ||--o{ STATION_ROUTING : "routes to"
  BRANCH ||--o{ SOLD_OUT_STATE : "86 state"
  PRODUCT |o--o{ SOLD_OUT_STATE : ""
  BRAND ||--o{ CATALOG_PUBLICATION : publishes
  CATALOG_PUBLICATION ||--|{ CATALOG_VERSION : builds
  BRANCH ||--o{ CATALOG_VERSION : receives
  CATALOG_VERSION |o--o{ CATALOG_VERSION : "rollback source"
```

## 2. Tables

All 19 tables are tenant-scoped, with RLS ENABLE + FORCE and policy `tenant_isolation`. None is platform-global.

| Table | Key columns | Purpose |
|---|---|---|
| `cat.course` | `code`, `fire_order` | Tenant course list: DRINK, STARTER, MAIN, DESSERT (FR-CAT-016) |
| `cat.tag` | `kind` (ALLERGEN/DIETARY), `code`, `spice_level` | Allergen and dietary tags (FR-CAT-008) |
| `cat.menu` | `brand_id`, `channels[]`, `is_always_on` | Brand menu (FR-CAT-001) |
| `cat.menu_branch` | (`menu_id`, `branch_id`), `removed_at` | Branches a menu goes to; no active rows = every branch of the brand |
| `cat.category` | `parent_category_id`, `hidden_channels[]`, `has_schedule` | Category, one sub-level (FR-CAT-002) |
| `cat.menu_category` | `sort_order` | Categories in a menu |
| `cat.product` | `sku`, names (i18n), `kitchen_name`, `base_price_minor`, `tax_category_id`, `default_station_type_id`, `default_course_id`, `is_packaging_unit`, `images` | Sellable dish (FR-CAT-003) |
| `cat.product_component_route` | `station_type_id`, `component_name` | Extra stations for one product (burger → GRILL, fries → FRY) |
| `cat.product_tag` | (`product_id`, `tag_id`) | Product tags |
| `cat.variant` | `price_minor`, `is_default` | Sizes (FR-CAT-004) |
| `cat.modifier_group` | `min_select`, `max_select`, `allow_quantity`, `allow_negative_delta` | Reusable choice group (FR-CAT-005) |
| `cat.modifier` | `price_delta_minor`, `is_default`, `is_removal`, `station_type_id` | One option |
| `cat.product_modifier_group` | `min/max_select_override` | Product ↔ group link |
| `cat.schedule_window` | exactly one of `menu_id` / `category_id` / `product_id`; `day_of_week`, `starts_at`, `ends_at` | Weekly windows, overnight allowed (BR-CAT-001) |
| `cat.availability_rule` | `effect` (INCLUDE/EXCLUDE), `branch_id`, `channel`, `fulfillment_type`, `variant_id` | Where a product may be sold (FR-CAT-009) |
| `cat.station_routing` | `target_kind` (PRODUCT/CATEGORY/BRANCH_DEFAULT), `station_id` | Branch routing overrides (FR-KIT-001) |
| `cat.sold_out_state` | exactly one of `product_id` / `variant_id` / `modifier_id`; `is_sold_out`, `until_at`, `reset_at_day_close`, `reason` | Runtime "86" per branch (FR-CAT-010) |
| `cat.catalog_publication` | `status`, `scheduled_for`, `rollback_of_version_id`, `validation_errors` | Publish / schedule / rollback request |
| `cat.catalog_version` | `version_no`, `status`, `content`, `content_sha256` | Immutable published catalog of one branch |

## 3. Mapping from the conceptual model

| Conceptual (§4.3) | Physical | Note |
|---|---|---|
| CATALOG_VERSION (draft → published → superseded) | Master tables (draft) + `cat.catalog_publication` + `cat.catalog_version` (PUBLISHED → SUPERSEDED) | The draft is the master data itself; a version exists only once it is published |
| MENU → MENU_CATEGORY ← CATEGORY | `cat.menu`, `cat.menu_category`, `cat.category` | Menu branches: `cat.menu_branch` |
| MENU / CATEGORY schedule (json) | `cat.schedule_window` rows | Same structure for menus, categories and (R2) products (FR-CAT-011) |
| PRODUCT (`name_en`, `name_bn`) | `cat.product.name` (`core.i18n_text`) | Bilingual domain; kitchen name added (FR-KIT-002) |
| PRODUCT }o--\|\| TAX_CATEGORY | `cat.product.tax_category_id` (soft ref) | `prc` is not an anchor, so there is no FK; validated at publish |
| PRODUCT → ROUTING_RULE | `cat.product.default_station_type_id` + `cat.product_component_route` + `cat.station_routing` | Default by station type; branch overrides point to a station |
| AVAILABILITY_RULE (`sold_out`) | `cat.availability_rule` + `cat.sold_out_state` | Sold-out is split off as runtime state (§4.3 note, BR-CAT-012) |
| VARIANT (`base_price_minor`) | `cat.variant.price_minor` | |
| COMBO / COMBO_SLOT | not modelled | R2 (FR-CAT-007, [Open Q-165]) |
| (not modelled) | `cat.course`, `cat.tag` | From FR-CAT-016 and FR-CAT-008 |

## 4. Design notes

- **Publishing (FR-CAT-012).**
  - `catalog_publication` records the request.
  - Validation runs in one transaction. It checks:
    - BR-CAT-003 and BR-PRC-005: every product has a tax category and routing;
    - modifier min/max;
    - price-list ambiguity (BR-PRC-002), checked against `prc`;
    - translations, as warnings only;
    - images.
  - On success, the same transaction:
    - inserts one `catalog_version` per affected branch, with `version_no` = previous + 1;
    - marks the previous version SUPERSEDED;
    - asks `prc` to rebuild the branch pricing snapshot;
    - writes `catalog.version.published` to the outbox.
  - On failure, nothing is written except the FAILED publication with its error list.
- **Immutability.** The trigger `cat.guard_catalog_version()` allows exactly one change: PUBLISHED → SUPERSEDED with `superseded_at`. Content, hash and identity are frozen, and DELETE is allowed only as an `app_platform` purge.
  - **Rollback** republishes old content as a new version: `source_version_id` points to the old one, and the old version is never reactivated (AC-4).
- **One live version per branch:** the unique partial index `uq_catalog_version_published`.
- **Content document.** `content` is the snapshot that devices cache. It contains:
  - menus with their schedules;
  - categories, with hidden channels applied per channel;
  - products and variants, with base prices;
  - modifier groups with min/max already resolved;
  - tags and courses;
  - routing already resolved for that branch, through `station_routing` and the branch station of each type.

  Its JSON Schema belongs to the D-03 Catalog API (`schema_version` 1). Prices from price lists are **not** in it; they are in `prc.pricing_snapshot` (FR-PRC-012).
- **Sold-out is not versioned (BR-CAT-012).** `cat.sold_out_state` has one row per target and branch and is upserted. The toggle emits `catalog.availability.changed`, which is pushed in realtime and over the LAN when offline.
  - `reset_at_day_close` rows are cleared by the `cash.business_day.closed` handler.
  - `until_at` rows are cleared by a job.
  - The history of toggles is kept by the events and the audit log, not in this table.
- **Availability semantics (FR-CAT-009).** For each dimension (branch, channel, fulfillment): if any INCLUDE rule exists, the item is sold only where an INCLUDE matches; any matching EXCLUDE removes it.
  - Branch rules are applied at publish: an excluded product is not in that branch's version.
  - Channel and fulfillment rules travel in the content and are re-checked at order validation.
- **Routing resolution (BR-KIT-001)** follows FR-KIT-001: branch product override → branch category override → the product's default station type, mapped to the branch station of that type (`org.uq_station_type_per_branch`) → the branch default (`target_kind = BRANCH_DEFAULT`). If no station resolves, the branch default is used and a configuration warning is raised. Ordering snapshots the result on `ord.order_item.routing_snapshot`.
- **SKU** is unique per brand among non-archived products, case-insensitive (BR-CAT-004).
- **Prices** are in tenant currency (BDT) poisha. Catalog rows have no `currency` column: the currency is fixed per tenant in R1 (D1), and orders snapshot it.
- **Deletes.** `app_runtime` has no DELETE on any table (design-conventions §1.9).
  - Products, categories, menus, variants and modifiers are archived (`archived_at`).
  - Link and rule tables are soft-removed with `removed_at`: `menu_branch`, `menu_category`, `product_tag`, `product_modifier_group`, `product_component_route`, `schedule_window`, `availability_rule` and `station_routing`. Re-adding a link with a composite key clears `removed_at` on the same row. Partial indexes and the publish build consider only rows with `removed_at IS NULL`.
  - Retired rows are never needed for history, because published versions carry the content. A later CR may allow an `app_platform` purge.
- **RLS.** Every table uses the standard `tenant_isolation` policy (`tenant_id = core.current_tenant()`). Guest and device reads never touch these tables: they receive the published `content` through the API or sync, which already applies branch, channel and schedule filtering.

## 5. Service-enforced invariants

| # | Invariant | Rule |
|---|---|---|
| SI-CAT-01 | A product has 0 or ≥ 2 active variants, and exactly one default when it has variants (the index allows at most one) | BR-CAT-005 |
| SI-CAT-02 | A product without variants has `base_price_minor`; with variants, each variant has a price | FR-CAT-003/004 |
| SI-CAT-03 | Sub-categories are one level deep: a parent category has no parent | FR-CAT-002 |
| SI-CAT-04 | Menu, category, product and modifier group of one link belong to the same brand | FR-CAT-001 |
| SI-CAT-05 | Publish needs, for every published product, a tax category and a routable station type (or a branch override) | BR-CAT-003, BR-PRC-005 |
| SI-CAT-06 | Modifier selections satisfy min ≤ count ≤ max, using the per-product override when set. A negative delta is allowed only if the group allows it and the line stays ≥ 0. The same check runs in `packages/domain`. | BR-CAT-006, BR-CAT-007 |
| SI-CAT-07 | Publishing is atomic per brand: all affected branches get a new version, or none does. Price-list ambiguity blocks it. | BR-CAT-014, BR-PRC-002 |
| SI-CAT-08 | Only the publish command writes `catalog_version`; `version_no` increases by 1 per branch | FR-CAT-012 |
| SI-CAT-09 | Schedules are evaluated in the branch time zone; an overnight window belongs to the day it starts | BR-CAT-001 |
| SI-CAT-10 | A category hidden on a channel hides its products on that channel (applied when building content) | BR-CAT-002 |
| SI-CAT-11 | A sold-out toggle needs `catalog.availability.toggle_sold_out` and emits `catalog.availability.changed`; `reset_at_day_close` rows clear at day close | FR-CAT-010 |
| SI-CAT-12 | `station_routing.station_id` belongs to the same branch (composite FK); its station type should match the product's type or a component route, and a mismatch is a publish warning | FR-KIT-001 |
| SI-CAT-13 | Allergen tags shown to customers carry the restaurant-declared disclaimer | BR-CAT-010 |
| SI-CAT-14 | `availability_rule.variant_id`, when set, belongs to `product_id` | FR-CAT-009 |
| SI-CAT-15 | Only rows with `removed_at IS NULL` (links, rules) and `archived_at IS NULL` (masters) take part in publishing; removal is a soft update, never a DELETE | design-conventions §1.9 |

## 6. Indexes, retention and partitioning

| Table | Indexes beyond PK/unique | Retention | Partitioning |
|---|---|---|---|
| `course` | `uq_course_fire_order` (partial) | Life of tenant | none |
| `menu` | `ix_menu_brand` (partial) | Life of tenant (archived) | none |
| `menu_branch` | `ix_menu_branch_branch` | Life of menu | none |
| `category` | `ix_category_brand` (partial) | Life of tenant (archived) | none |
| `menu_category` | `ix_menu_category_category` | Life of menu | none |
| `product` | `uq_product_sku` (partial, case-insensitive), `ix_product_category` (partial) | Life of tenant (archived) | none |
| `product_tag` | `ix_product_tag_tag` | Life of product | none |
| `variant` | `uq_variant_default` (partial), `ix_variant_product` (partial) | Life of product | none |
| `modifier` | `ix_modifier_group` (partial) | Life of tenant (archived) | none |
| `product_modifier_group` | `ix_product_modifier_group_group` | Life of product | none |
| `schedule_window` | `ix_schedule_window_menu/_category/_product` (partial) | Life of owner | none |
| `availability_rule` | `ix_availability_rule_product` | Life of product | none |
| `station_routing` | `uq_station_routing_product/_category/_default` (partial) | Life of branch | none |
| `sold_out_state` | `uq_sold_out_state_product/_variant/_modifier` (partial), `ix_sold_out_state_active` (partial) | Current state only | none |
| `catalog_publication` | `ix_catalog_publication_scheduled` (partial) | 2 years | none |
| `catalog_version` | `uq_catalog_version_published` (partial) | ≥ 6 years: orders reference the version (NFR-AUD-001). Superseded versions older than 90 days may later move their `content` to cold storage, after a CR. | none (about 1 row per branch per publish) |
