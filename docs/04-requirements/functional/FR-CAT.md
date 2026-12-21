# FR-CAT — Catalog

> Status: Baseline v1.1 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-PRC](FR-PRC.md) · [FR-ORD](FR-ORD.md) · [FR-KIT](FR-KIT.md) · [workflow](../../05-workflows/11-catalog-publish-and-sold-out.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | **Catalog** |
| Owns | Menu, MenuSchedule, Category, Product, Variant, ModifierGroup, Modifier, ProductModifierGroup (link), Combo (R2), AvailabilityRule, SoldOutState, CatalogVersion, MediaAsset reference, AllergenTag, DietaryTag, StationRouting |
| Depends on | Organization (brands, branches, stations), Configuration (languages, channel enablement), Pricing (prices are attached here as base price; price lists in PRC) |
| Publishes | `CatalogPublished(branchId, version)`, `ItemSoldOut`, `ItemBackInStock` |
| Out of scope | Recipes and ingredients (INV, R3), stock levels (INV) |

**Catalog model [Proposed]:** Menu → Category → Product → Variant. A Product has ModifierGroups. A ModifierGroup has Modifiers, each with a price delta. A Combo has component slots. The catalog is authored at **brand** level (a central menu) and **published per branch** as an immutable CatalogVersion. Branch differences are availability rules and price lists, not copies of the catalog.

## 2. Requirements

### FR-CAT-001 — Menus with day/time schedules
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want separate lunch and dinner menus that switch automatically.
- **Details:**
  - Menu: name (EN/BN), channels, branches, and a schedule of weekday + time ranges in branch timezone, with overnight ranges allowed (22:00–02:00).
  - A product may be in several menus.
  - An item is orderable if at least one active menu that contains it is active at the time of ordering.
- **Acceptance criteria:**
  - AC-1: Given a lunch menu 11:00–16:00 and a dinner menu 18:00–23:00, when the QR menu is opened at 17:00, then the guest sees only always-on menus, or "Kitchen opens at 18:00" if there are none.
  - AC-2: Given an overnight schedule 22:00–02:00, when ordering at 01:30, then the menu is active.
- **Business rules:** BR-CAT-001
- **Depends on:** FR-ORG-002

### FR-CAT-002 — Categories with sort order, image, schedule
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want to group items into categories in a set order with images.
- **Details:** Category: name (EN/BN), description, image, sort order, optional schedule (same structure as a menu), visibility per channel. One level of subcategories (proposed).
- **Acceptance criteria:**
  - AC-1: Given categories with sort orders 1–5, then every channel displays them in that order.
  - AC-2: Given a category hidden for KIOSK, then the kiosk does not show it while POS does.
- **Business rules:** BR-CAT-002
- **Depends on:** FR-CAT-001

### FR-CAT-003 — Products: bilingual name/description, images, SKU, base price, tax category, station routing, course
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want to define each dish once and sell it on every channel.
- **Details:**
  - Fields:
    - names, short and long descriptions (EN/BN), with a kitchen display name (short, used on KDS/KOT);
    - SKU (unique per brand) and optional barcode;
    - base price (poisha) and tax category (FR-PRC-003);
    - station routing: a default station type plus optional per-branch station overrides;
    - default course (FR-CAT-016);
    - images: up to 5, stored as resized variants;
    - allergens and dietary tags (FR-CAT-008);
    - packaging-unit flag (FR-PRC-006);
    - active flag.
  - Products are versioned through publishing (FR-CAT-012).
- **Acceptance criteria:**
  - AC-1: Given a product saved without a tax category or station routing, when publishing, then publish validation fails, naming the product.
  - AC-2: Given a duplicate SKU in the brand, then `SKU_EXISTS`.
  - AC-3: Given an image upload over 5 MB or not an image type, then it is rejected.
  - AC-4: Given a user without `catalog.product.manage`, then `PERMISSION_DENIED`.
- **Business rules:** BR-CAT-003, BR-CAT-004
- **Depends on:** FR-PRC-003, FR-ORG-006

### FR-CAT-004 — Variants (e.g. size) with own price
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want Regular and Large sizes with different prices.
- **Details:** A product either has no variants (it is sold as is) or ≥ 2 variants, exactly one of which is the default. Each variant has a name (EN/BN), price, SKU suffix, availability override and optional kitchen display name.
- **Acceptance criteria:**
  - AC-1: Given Chicken Burger Regular ৳250 / Large ৳350, when the guest selects Large, then the line price is ৳350 before modifiers.
  - AC-2: Given a product with variants, when an order line omits the variant, then `VARIANT_REQUIRED`.
- **Business rules:** BR-CAT-005
- **Depends on:** FR-CAT-003

### FR-CAT-005 — Modifier groups with min/max, required/optional, defaults, price deltas, reusable across products
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want "Choose your sauce (1 required)" and "Add-ons (max 3)" defined once and reused across burgers.
- **Details:**
  - ModifierGroup: name (EN/BN), `min`, `max`, `allowQuantity` (the same modifier more than once), defaults, sort order.
  - Modifier: name, price delta (may be 0 or negative for "No cheese −৳10" if allowed), kitchen display name, optional station override.
  - Reused by linking to products (with an optional per-product override of min/max).
  - The same validation runs everywhere (shared domain library).
- **Acceptance criteria:**
  - AC-1: Given Add-ons max 3, when 4 are selected, then client and server both reject (`MODIFIER_REQUIRED`, the min/max rule code).
  - AC-2: Given a default "Standard mayo", then it is preselected and prints on the KOT only if the setting `kitchen.print_default_modifiers=true`.
  - AC-3: Given Extra cheese +৳40, then the line price includes +৳40 × quantity.
- **Business rules:** BR-CAT-006, BR-CAT-007
- **Depends on:** FR-ORD-003, FR-PRC-012

### FR-CAT-006 — Nested modifiers (modifier with its own modifier group)
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want "Add side: Fries → choose size" style choices.
- **Details:** Maximum nesting depth of 2. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given a side "Fries" with a nested size group (min 1), when Fries is selected without a size, then validation fails.
- **Business rules:** BR-CAT-008
- **Depends on:** FR-CAT-005

### FR-CAT-007 — Combos/meal deals with selectable components and price rules
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As a guest, I want a burger + fries + drink meal at a bundle price, with my choice of drink.
- **Details:**
  - A combo has slots, each with eligible products/variants and upgrade price deltas.
  - The combo price is fixed or the sum minus a discount.
  - Kitchen routing works per component. Reporting shows both the combo and its components (allocation rule [Open Q-165]).
- **Acceptance criteria:**
  - AC-1: Given a combo ৳450 with drink slot choices (Coke +৳0, Shake +৳60), when Shake is chosen, then the combo line is ৳510 and the KDS shows the burger at Grill, fries at Fry and the shake at Bar.
- **Business rules:** BR-CAT-009
- **Depends on:** FR-KIT-001, FR-RPT-003

### FR-CAT-008 — Allergen and dietary tags shown on all customer channels
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a guest with an allergy, I want to see allergens before ordering.
- **Details:**
  - Allergen list (configurable; default set: gluten, crustaceans, eggs, fish, peanuts, soy, milk, nuts, celery, mustard, sesame, sulphites, lupin, molluscs).
  - Dietary tags: vegetarian, vegan, halal [Open Q-166], spicy level.
  - Shown on QR, kiosk and online, and on POS as an icon.
  - Allergen info is declared by the restaurant; the platform shows a disclaimer.
- **Acceptance criteria:**
  - AC-1: Given a product tagged "milk, gluten", then the QR product detail shows both icons with text labels (not colour-only, NFR-A11Y-001).
  - AC-2: Given a filter "Vegetarian" on the QR menu, then only tagged products are listed.
- **Business rules:** BR-CAT-010
- **Depends on:** NFR-A11Y-001

### FR-CAT-009 — Availability by branch, channel and fulfillment type
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want some items available online but not at the kiosk, or dine-in only.
- **Details:** AvailabilityRules on product/variant: include/exclude branches, channels and fulfillment types. They are evaluated at publish (to build each branch's version) and at order validation.
- **Acceptance criteria:**
  - AC-1: Given "Sizzling platter" restricted to DINE_IN, then online and takeaway menus don't show it, and API attempts return `FULFILLMENT_NOT_ALLOWED`.
  - AC-2: Given a product excluded from Branch 2, then Branch 2's published catalog doesn't contain it.
- **Business rules:** BR-CAT-011
- **Depends on:** FR-ORD-003, FR-CAT-012

### FR-CAT-010 — Real-time sold-out ("86") toggle from POS/KDS/admin with optional auto-reset next business day
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As KITCHEN_STAFF, I want to mark an item sold out once and have it disappear from every channel immediately.
- **Details:**
  - SoldOutState per branch and product/variant/modifier: `soldOut`, `until` (optional time), `resetAtDayClose` (default true), `by`, `reason`.
  - Published as `ItemSoldOut` / `ItemBackInStock` through the realtime stream (and over the LAN offline).
  - Customer channels hide the item or show it disabled (configurable).
  - Carts containing the item are revalidated (FR-ORD-003).
  - This is the high-frequency path: it does **not** need a catalog republish.
- **Acceptance criteria:**
  - AC-1: Given a cook marks "Beef Burger" sold out on the KDS, then QR, POS, waiter and kiosk menus show it unavailable within 5 s (online).
  - AC-2: Given auto-reset, when the business day closes, then the item becomes available again.
  - AC-3: Given LAN_ONLY, when sold out is toggled on POS, then the waiter devices reflect it (FR-SYN-010).
  - AC-4: Given a user without `catalog.availability.toggle_sold_out`, then `PERMISSION_DENIED`.
- **Business rules:** BR-CAT-012
- **Depends on:** FR-SYN-010, FR-POS-011, NFR-PERF-003

### FR-CAT-011 — Product-level time windows (e.g. breakfast items until 11:00)
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want an item limited to certain hours even within an always-on menu.
- **Details:** Same schedule structure as FR-CAT-001, applied to a product or variant.
- **Acceptance criteria:**
  - AC-1: Given "Paratha" available until 11:00, when ordered at 11:01, then `MENU_NOT_ACTIVE` (overridable by staff with permission).
- **Business rules:** BR-CAT-001
- **Depends on:** FR-CAT-001

### FR-CAT-012 — Catalog draft → publish workflow with versioning; devices sync the published version
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want to prepare menu changes and publish them together, so that guests never see half-finished changes.
- **Details:**
  - Editing works on a draft.
  - **Publish** steps:
    1. Validate: tax categories, routing, modifier rules, price-list ambiguity (BR-PRC-002), translations (warning only), images.
    2. Build an immutable CatalogVersion per affected branch.
    3. Emit `CatalogPublished`.
  - Optional scheduled publish.
  - Roll back by republishing a previous version as a new version.
  - Orders store the catalog version they were validated against.
- **Acceptance criteria:**
  - AC-1: Given draft changes, when not published, then no channel shows them.
  - AC-2: Given publish with a validation error, then nothing is published and the errors list each item.
  - AC-3: Given publish succeeds, then each branch's version increments and devices sync within FR-SYN-010 targets.
  - AC-4: Given a rollback to version 12, then a new version 15 with the content of 12 is created.
- **Business rules:** BR-CAT-013, BR-CAT-014
- **Depends on:** FR-SYN-010, FR-PRC-001, FR-PRC-003

### FR-CAT-013 — Product preparation-time estimates
`Release: R2 · Priority: P2 · Status: [Proposed]`
- **Story:** As a guest ordering takeaway, I want a realistic ready-time estimate.
- **Details:** Prep minutes per product. The order estimate is the max over its items plus a queue load factor. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given items with 8 and 12 minutes of prep and an empty queue, then the estimated ready time is now + 12 min.
- **Business rules:** BR-CAT-015
- **Depends on:** FR-TKW-003, FR-KIT-014

### FR-CAT-014 — Bulk menu import/export (CSV/XLSX)
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As PLATFORM_SUPPORT onboarding a client, I want to import a 200-item menu from a spreadsheet.
- **Details:** Template file. Dry-run validation report. Import into the draft only (never directly published). Export of the current draft or a published version. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given a file with 3 invalid rows, when dry-run, then a report lists the 3 rows with reasons and nothing is imported.
- **Business rules:** BR-CAT-016
- **Depends on:** FR-CAT-012

### FR-CAT-015 — Central chain menu with branch-level overrides
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As a chain OWNER, I want one central menu with controlled local differences per branch.
- **Details:** A brand-level catalog with lockable fields (FR-CFG-002 pattern). Branches may override availability, local specials and price lists where unlocked. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given a locked product name, when a branch manager edits it, then `FIELD_LOCKED`.
- **Business rules:** BR-CAT-017
- **Depends on:** FR-CFG-002

### FR-CAT-016 — Default course assignment (starter, main, dessert, drink)
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a WAITER, I want items to fall into the right course automatically, so that hold/fire is quick.
- **Details:** Configurable course list per tenant (default: DRINK, STARTER, MAIN, DESSERT) with fire order. Product default course; overridable per order line.
- **Acceptance criteria:**
  - AC-1: Given a soup with default course STARTER, when added by a waiter, then it lands in STARTER and can be fired separately from mains.
- **Business rules:** BR-CAT-018
- **Depends on:** FR-ORD-007

### FR-CAT-017 — Stock-linked availability when inventory module is enabled
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want items to sell out automatically when stock runs out.
- **Details:** INV publishes `StockDepleted` → CAT sets the item sold out with reason STOCK. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given stock-linked "Bottled water" at 0 units, then it is marked sold out automatically.
- **Business rules:** BR-CAT-019
- **Depends on:** FR-INV-005, FR-INV-004

### FR-CAT-018 — Upsell / cross-sell suggestion configuration
`Release: R2 · Priority: P2 · Status: [Proposed]`
- **Story:** As a MARKETING_MANAGER, I want the kiosk and online store to suggest a drink when a burger is added.
- **Details:** Rules: trigger product or category → suggested products, with channel filters and a maximum number of suggestions. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given a rule Burger → Drinks, when a burger is added on the kiosk, then up to 3 drinks are suggested.
- **Business rules:** BR-CAT-020
- **Depends on:** FR-KSK-003

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-CAT-001 | Schedules are evaluated in branch timezone; overnight ranges belong to the day they start. | [Proposed] | FR-CAT-001, 011 |
| BR-CAT-002 | A category hidden on a channel hides all its products on that channel. | [Proposed] | FR-CAT-002 |
| BR-CAT-003 | A product cannot be published without tax category and station routing. | [Proposed] | FR-CAT-003 |
| BR-CAT-004 | SKU is unique within a brand. | [Proposed] | FR-CAT-003 |
| BR-CAT-005 | A product has either zero or ≥ 2 variants, exactly one default. | [Proposed] | FR-CAT-004 |
| BR-CAT-006 | Modifier selections must satisfy min ≤ count ≤ max per group. | [Proposed] | FR-CAT-005 |
| BR-CAT-007 | Negative modifier deltas are allowed only if the group permits them and the line total stays ≥ 0. | [Proposed] | FR-CAT-005 |
| BR-CAT-008 | Modifier nesting depth ≤ 2. | [Proposed] | FR-CAT-006 |
| BR-CAT-009 | Combo revenue is allocated to components for product reporting by configured rule. | [Open Q-165] | FR-CAT-007 |
| BR-CAT-010 | Allergen/dietary information is restaurant-declared; customer channels show a disclaimer. | [Proposed] | FR-CAT-008 |
| BR-CAT-011 | Availability rules are evaluated at publish and at order validation. | [Proposed] | FR-CAT-009 |
| BR-CAT-012 | Sold-out toggles are branch-scoped and propagate without republishing. | [Proposed] | FR-CAT-010 |
| BR-CAT-013 | Published catalog versions are immutable. | [Proposed] | FR-CAT-012 |
| BR-CAT-014 | Publishing is atomic per branch: all or nothing. | [Proposed] | FR-CAT-012 |
| BR-CAT-015 | Prep-time estimate = max item prep time + load factor. | [Proposed] | FR-CAT-013 |
| BR-CAT-016 | Imports always land in draft. | [Proposed] | FR-CAT-014 |
| BR-CAT-017 | Locked central fields cannot be overridden by branches. | [Proposed] | FR-CAT-015 |
| BR-CAT-018 | Course fire order follows the tenant's course list order. | [Proposed] | FR-CAT-016 |
| BR-CAT-019 | Stock-driven sold-out has reason STOCK and resets when stock is replenished. | [Proposed] | FR-CAT-017 |
| BR-CAT-020 | Suggestions never include unavailable/sold-out items. | [Proposed] | FR-CAT-018 |

## 4. Data touched

| Entity | Owned / read |
|---|---|
| Menu, Category, Product, Variant, ModifierGroup, Modifier, Combo, AvailabilityRule, SoldOutState, CatalogVersion, AllergenTag, DietaryTag, StationRouting | Owned |
| Brand, Branch, Station | Read (ORG) |
| TaxCategory, PriceList | Read (PRC) — validated at publish |
| Media files | Object storage (infrastructure) |

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `catalog.product.manage`, `catalog.menu.manage`, `catalog.modifier.manage` | ORG_ADMIN, BRANCH_MANAGER (if unlocked) |
| `catalog.publish` | ORG_ADMIN, OWNER, BRANCH_MANAGER (own branches) [CR-003] |
| `catalog.availability.toggle_sold_out` (sold out) | KITCHEN_STAFF, KITCHEN_MANAGER, CASHIER, SUPERVISOR, BRANCH_MANAGER |
| `catalog.import` / `catalog.export` (R2, FR-CAT-014) | ORG_ADMIN, PLATFORM_SUPPORT (support access) |
| `catalog.view` | all staff roles |

## 6. Open questions

| ID | Question |
|---|---|
| Q-165 | How should combo revenue be allocated to components in product reports (proportional to standalone price, or fixed)? |
| Q-166 | Is a "Halal" tag needed and who certifies it, or is it assumed for all items in the BD market? |

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C20 ACs aligned to the error catalog; CR-C12 catalog permissions | CR-003 / APR-007 |
