-- =============================================================================
-- 100_cat.sql — CAT Catalog (schema cat)
-- Phase 2 / D-02 · Conventions: ../../design-conventions.md · Doc: ../cat.md
-- Owns: courses, tags (allergen/dietary), menus + schedules, categories, products, variants,
--       modifier groups/modifiers, availability rules, branch station routing, runtime sold-out
--       state, publications and immutable per-branch catalog versions.
-- Model: the mutable master tables ARE the brand-level draft. Publishing validates the draft and
--        builds one immutable cat.catalog_version per affected branch (content snapshot). Sold-out
--        state sits outside the version (FR-CAT-010). Combos (R2), upsell rules (R2), nested
--        modifiers (R3) and imports (R2) are not modelled yet.
-- Cross-context: tax_category_id → prc.tax_category is a soft reference (prc is not an anchor).
-- =============================================================================

create schema if not exists cat;
comment on schema cat is 'CAT Catalog: menus, categories, products, variants, modifiers, availability, sold-out state and published catalog versions. [FR-CAT-001..005, 008..010, 012, 016]';

-- ---------------------------------------------------------------------------
-- Tenant lists: courses and tags
-- ---------------------------------------------------------------------------
create table cat.course (
  id            uuid        not null,
  tenant_id     uuid        not null,
  code          text        not null check (code ~ '^[A-Z][A-Z0-9_]{0,23}$'),
  name          core.i18n_text not null,
  fire_order    smallint    not null check (fire_order between 1 and 99),
  archived_at   timestamptz,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  constraint pk_course primary key (id),
  constraint uq_course_tenant_id unique (tenant_id, id),
  constraint uq_course_code unique (tenant_id, code),
  constraint fk_course_tenant foreign key (tenant_id) references plt.tenant (id)
);
comment on table cat.course is '[FR-CAT-016, BR-CAT-018, FR-ORD-007] Tenant course list with fire order (default DRINK 1, STARTER 2, MAIN 3, DESSERT 4, seeded by the onboarding template). Products carry a default course; order lines may override it; hold/fire works per course.';
comment on column cat.course.fire_order is 'Course fire sequence (BR-CAT-018): lower fires first. Unique among active courses (uq_course_fire_order).';
create unique index uq_course_fire_order on cat.course (tenant_id, fire_order) where archived_at is null;
create trigger trg_course_touch before update on cat.course for each row execute function core.touch_updated_at();
alter table cat.course enable row level security;
alter table cat.course force row level security;
create policy tenant_isolation on cat.course
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table cat.tag (
  id            uuid        not null,
  tenant_id     uuid        not null,
  kind          text        not null check (kind in ('ALLERGEN','DIETARY')),
  code          text        not null check (code ~ '^[A-Z][A-Z0-9_]{0,31}$'),
  name          core.i18n_text not null,
  icon_key      text,
  spice_level   smallint    check (spice_level between 1 and 5),
  sort_order    integer     not null default 0,
  archived_at   timestamptz,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  constraint pk_tag primary key (id),
  constraint uq_tag_tenant_id unique (tenant_id, id),
  constraint uq_tag_code unique (tenant_id, kind, code),
  constraint fk_tag_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint chk_tag_spice check (spice_level is null or kind = 'DIETARY')
);
comment on table cat.tag is '[FR-CAT-008, BR-CAT-010, NFR-A11Y-001] Allergen and dietary tags. The default allergen set (gluten, crustaceans, eggs, fish, peanuts, soy, milk, nuts, celery, mustard, sesame, sulphites, lupin, molluscs) and dietary tags (vegetarian, vegan, spicy levels) are copied in at onboarding; HALAL is [Open Q-166]. Shown with text labels, never colour only. Restaurant-declared: customer channels show a disclaimer.';
comment on column cat.tag.spice_level is 'Optional spicy level 1–5 for DIETARY spice tags.';
create trigger trg_tag_touch before update on cat.tag for each row execute function core.touch_updated_at();
alter table cat.tag enable row level security;
alter table cat.tag force row level security;
create policy tenant_isolation on cat.tag
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Menus, categories, schedules
-- ---------------------------------------------------------------------------
create table cat.menu (
  id            uuid        not null,
  tenant_id     uuid        not null,
  brand_id      uuid        not null,
  name          core.i18n_text not null,
  description   core.i18n_text,
  channels      text[]      not null default array['QR','KIOSK','POS','WAITER','ONLINE','PHONE']::text[]
                check (cardinality(channels) > 0 and channels <@ array['QR','KIOSK','POS','WAITER','ONLINE','PHONE','AGGREGATOR']::text[]),
  is_always_on  boolean     not null default false,
  sort_order    integer     not null default 0,
  is_active     boolean     not null default true,
  archived_at   timestamptz,
  version       integer     not null default 1,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  constraint pk_menu primary key (id),
  constraint uq_menu_tenant_id unique (tenant_id, id),
  constraint fk_menu_brand foreign key (tenant_id, brand_id) references org.brand (tenant_id, id)
);
comment on table cat.menu is '[FR-CAT-001, BR-CAT-001] A brand menu (e.g. Lunch, Dinner, Drinks) with channels and a weekly schedule (cat.schedule_window) in branch time; overnight ranges allowed. An item is orderable when at least one active menu containing it is active at the business time. is_always_on menus ignore schedules.';
comment on column cat.menu.channels is 'Channels that show this menu (canonical channel values).';
create index ix_menu_brand on cat.menu (tenant_id, brand_id) where archived_at is null;
create trigger trg_menu_touch before update on cat.menu for each row execute function core.touch_updated_at();
alter table cat.menu enable row level security;
alter table cat.menu force row level security;
create policy tenant_isolation on cat.menu
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table cat.menu_branch (
  tenant_id    uuid        not null,
  menu_id      uuid        not null,
  branch_id    uuid        not null,
  removed_at   timestamptz,
  created_at   timestamptz not null default now(),
  constraint pk_menu_branch primary key (tenant_id, menu_id, branch_id),
  constraint fk_menu_branch_menu foreign key (tenant_id, menu_id) references cat.menu (tenant_id, id),
  constraint fk_menu_branch_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id)
);
comment on table cat.menu_branch is '[FR-CAT-001, FR-CAT-009] Branches a menu is published to. No active rows = every branch that serves the menu brand (org.branch_brand). Removal sets removed_at (app_runtime has no DELETE); re-adding clears it.';
create index ix_menu_branch_branch on cat.menu_branch (tenant_id, branch_id);
alter table cat.menu_branch enable row level security;
alter table cat.menu_branch force row level security;
create policy tenant_isolation on cat.menu_branch
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table cat.category (
  id                   uuid        not null,
  tenant_id            uuid        not null,
  brand_id             uuid        not null,
  parent_category_id   uuid,
  name                 core.i18n_text not null,
  description          core.i18n_text,
  image_key            text,
  sort_order           integer     not null default 0,
  hidden_channels      text[]      not null default '{}'::text[]
                       check (hidden_channels <@ array['QR','KIOSK','POS','WAITER','ONLINE','PHONE','AGGREGATOR']::text[]),
  has_schedule         boolean     not null default false,
  is_active            boolean     not null default true,
  archived_at          timestamptz,
  version              integer     not null default 1,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  constraint pk_category primary key (id),
  constraint uq_category_tenant_id unique (tenant_id, id),
  constraint fk_category_brand foreign key (tenant_id, brand_id) references org.brand (tenant_id, id),
  constraint fk_category_parent foreign key (tenant_id, parent_category_id) references cat.category (tenant_id, id),
  constraint chk_category_parent check (parent_category_id is null or parent_category_id <> id)
);
comment on table cat.category is '[FR-CAT-002, BR-CAT-002] Product category of a brand: EN/BN name, image, sort order, optional schedule (cat.schedule_window when has_schedule) and per-channel visibility. One level of subcategories (parent must itself be top-level, service-enforced). A category hidden on a channel hides all its products there.';
comment on column cat.category.hidden_channels is 'Channels on which the category (and therefore its products) is hidden (BR-CAT-002).';
comment on column cat.category.image_key is 'Object-storage key of the category image (resized variants derived by the media pipeline).';
create index ix_category_brand on cat.category (tenant_id, brand_id, sort_order) where archived_at is null;
create trigger trg_category_touch before update on cat.category for each row execute function core.touch_updated_at();
alter table cat.category enable row level security;
alter table cat.category force row level security;
create policy tenant_isolation on cat.category
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table cat.menu_category (
  tenant_id     uuid        not null,
  menu_id       uuid        not null,
  category_id   uuid        not null,
  sort_order    integer     not null default 0,
  removed_at    timestamptz,
  created_at    timestamptz not null default now(),
  constraint pk_menu_category primary key (tenant_id, menu_id, category_id),
  constraint fk_menu_category_menu foreign key (tenant_id, menu_id) references cat.menu (tenant_id, id),
  constraint fk_menu_category_category foreign key (tenant_id, category_id) references cat.category (tenant_id, id)
);
comment on table cat.menu_category is '[FR-CAT-001, FR-CAT-002] Categories shown in a menu, in menu order. A product is in a menu through its category; a category (hence product) may be in several menus. Menu and category belong to the same brand (service-enforced). Soft-removed with removed_at.';
create index ix_menu_category_category on cat.menu_category (tenant_id, category_id);
alter table cat.menu_category enable row level security;
alter table cat.menu_category force row level security;
create policy tenant_isolation on cat.menu_category
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Products, variants, modifiers
-- ---------------------------------------------------------------------------
create table cat.product (
  id                        uuid        not null,
  tenant_id                 uuid        not null,
  brand_id                  uuid        not null,
  category_id               uuid        not null,
  sku                       text        not null check (sku ~ '^[A-Za-z0-9][A-Za-z0-9._-]{0,31}$'),
  barcode                   text,
  name                      core.i18n_text not null,
  short_description         core.i18n_text,
  long_description          core.i18n_text,
  kitchen_name              core.i18n_text,
  base_price_minor          bigint      check (base_price_minor >= 0),
  tax_category_id           uuid,
  default_station_type_id   uuid,
  default_course_id         uuid,
  is_packaging_unit         boolean     not null default false,
  images                    jsonb       not null default '[]'::jsonb
                            check (jsonb_typeof(images) = 'array' and jsonb_array_length(images) <= 5),
  prep_minutes              smallint    check (prep_minutes between 0 and 240),
  sort_order                integer     not null default 0,
  is_active                 boolean     not null default true,
  archived_at               timestamptz,
  version                   integer     not null default 1,
  created_at                timestamptz not null default now(),
  updated_at                timestamptz not null default now(),
  constraint pk_product primary key (id),
  constraint uq_product_tenant_id unique (tenant_id, id),
  constraint fk_product_brand foreign key (tenant_id, brand_id) references org.brand (tenant_id, id),
  constraint fk_product_category foreign key (tenant_id, category_id) references cat.category (tenant_id, id),
  constraint fk_product_station_type foreign key (tenant_id, default_station_type_id) references org.station_type (tenant_id, id),
  constraint fk_product_course foreign key (tenant_id, default_course_id) references cat.course (tenant_id, id)
);
comment on table cat.product is '[FR-CAT-003, FR-CAT-004, BR-CAT-003, BR-CAT-004, FR-PRC-006] A sellable dish defined once per brand and sold on every channel: EN/BN names and descriptions, kitchen display name, SKU (unique per brand), base price (fallback when no price list matches, FR-PRC-001), tax category, default station type, default course, packaging-unit flag, up to 5 images. Draft master data: changes reach channels only through publishing (FR-CAT-012).';
comment on column cat.product.base_price_minor is 'Base price in poisha (tenant currency). NULL when the product is sold only through variants (each variant has its own price).';
comment on column cat.product.tax_category_id is 'ref prc.tax_category (cross-context, no FK). Nullable in the draft; required to publish (BR-CAT-003, BR-PRC-005).';
comment on column cat.product.default_station_type_id is 'Default routing (FR-KIT-001 step 3). Required to publish (BR-CAT-003). Branch overrides: cat.station_routing.';
comment on column cat.product.kitchen_name is 'Short name for KDS/KOT; falls back to name (FR-KIT-002).';
comment on column cat.product.images is 'Up to 5 images: [{"key": "<object key>", "alt": {"en": "…"}}]. Resized variants are derived by the media pipeline.';
comment on column cat.product.prep_minutes is 'Preparation estimate (FR-CAT-013, R2); optional in R1.';
create unique index uq_product_sku on cat.product (tenant_id, brand_id, lower(sku)) where archived_at is null;
create index ix_product_category on cat.product (tenant_id, category_id) where archived_at is null;
create trigger trg_product_touch before update on cat.product for each row execute function core.touch_updated_at();
alter table cat.product enable row level security;
alter table cat.product force row level security;
create policy tenant_isolation on cat.product
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table cat.product_component_route (
  id                uuid        not null,
  tenant_id         uuid        not null,
  product_id        uuid        not null,
  station_type_id   uuid        not null,
  component_name    core.i18n_text not null,
  sort_order        integer     not null default 0,
  removed_at        timestamptz,
  created_at        timestamptz not null default now(),
  constraint pk_product_component_route primary key (id),
  constraint uq_product_component_route_type unique (tenant_id, product_id, station_type_id),
  constraint fk_product_component_route_product foreign key (tenant_id, product_id) references cat.product (tenant_id, id),
  constraint fk_product_component_route_type foreign key (tenant_id, station_type_id) references org.station_type (tenant_id, id)
);
comment on table cat.product_component_route is '[FR-KIT-001] Component routing: additional station types a product is also prepared at (e.g. burger at GRILL plus its fries at FRY). Without active rows the product goes to exactly one station. Soft-removed with removed_at.';
alter table cat.product_component_route enable row level security;
alter table cat.product_component_route force row level security;
create policy tenant_isolation on cat.product_component_route
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table cat.product_tag (
  tenant_id    uuid        not null,
  product_id   uuid        not null,
  tag_id       uuid        not null,
  removed_at   timestamptz,
  created_at   timestamptz not null default now(),
  constraint pk_product_tag primary key (tenant_id, product_id, tag_id),
  constraint fk_product_tag_product foreign key (tenant_id, product_id) references cat.product (tenant_id, id),
  constraint fk_product_tag_tag foreign key (tenant_id, tag_id) references cat.tag (tenant_id, id)
);
comment on table cat.product_tag is '[FR-CAT-008] Allergen and dietary tags of a product (filters such as "Vegetarian" on the QR menu). Soft-removed with removed_at.';
create index ix_product_tag_tag on cat.product_tag (tenant_id, tag_id);
alter table cat.product_tag enable row level security;
alter table cat.product_tag force row level security;
create policy tenant_isolation on cat.product_tag
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table cat.variant (
  id             uuid        not null,
  tenant_id      uuid        not null,
  product_id     uuid        not null,
  name           core.i18n_text not null,
  kitchen_name   core.i18n_text,
  sku_suffix     text        check (sku_suffix ~ '^[A-Za-z0-9._-]{1,16}$'),
  price_minor    bigint      not null check (price_minor >= 0),
  is_default     boolean     not null default false,
  sort_order     integer     not null default 0,
  is_active      boolean     not null default true,
  archived_at    timestamptz,
  version        integer     not null default 1,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  constraint pk_variant primary key (id),
  constraint uq_variant_tenant_id unique (tenant_id, id),
  constraint fk_variant_product foreign key (tenant_id, product_id) references cat.product (tenant_id, id)
);
comment on table cat.variant is '[FR-CAT-004, BR-CAT-005] Size/variant with its own price (e.g. Regular ৳250 / Large ৳350). A product has zero or ≥ 2 active variants with exactly one default (count rule service-enforced; at most one default by index). An order line for a product with variants must name one (VARIANT_REQUIRED).';
create unique index uq_variant_default on cat.variant (tenant_id, product_id) where is_default and archived_at is null;
create index ix_variant_product on cat.variant (tenant_id, product_id) where archived_at is null;
create trigger trg_variant_touch before update on cat.variant for each row execute function core.touch_updated_at();
alter table cat.variant enable row level security;
alter table cat.variant force row level security;
create policy tenant_isolation on cat.variant
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table cat.modifier_group (
  id                     uuid        not null,
  tenant_id              uuid        not null,
  brand_id               uuid        not null,
  name                   core.i18n_text not null,
  min_select             smallint    not null default 0 check (min_select >= 0),
  max_select             smallint    not null default 1 check (max_select >= 1),
  allow_quantity         boolean     not null default false,
  allow_negative_delta   boolean     not null default false,
  sort_order             integer     not null default 0,
  archived_at            timestamptz,
  version                integer     not null default 1,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  constraint pk_modifier_group primary key (id),
  constraint uq_modifier_group_tenant_id unique (tenant_id, id),
  constraint fk_modifier_group_brand foreign key (tenant_id, brand_id) references org.brand (tenant_id, id),
  constraint chk_modifier_group_range check (min_select <= max_select)
);
comment on table cat.modifier_group is '[FR-CAT-005, BR-CAT-006, BR-CAT-007] Reusable choice group ("Choose your sauce", min 1 / max 1; "Add-ons", max 3). required = min_select > 0. allow_quantity lets the same modifier be chosen more than once; allow_negative_delta permits "No cheese −৳10" style deltas. The same validation runs on client and server (packages/domain).';
create trigger trg_modifier_group_touch before update on cat.modifier_group for each row execute function core.touch_updated_at();
alter table cat.modifier_group enable row level security;
alter table cat.modifier_group force row level security;
create policy tenant_isolation on cat.modifier_group
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table cat.modifier (
  id                  uuid        not null,
  tenant_id           uuid        not null,
  modifier_group_id   uuid        not null,
  name                core.i18n_text not null,
  kitchen_name        core.i18n_text,
  price_delta_minor   bigint      not null default 0,
  is_default          boolean     not null default false,
  is_removal          boolean     not null default false,
  station_type_id     uuid,
  sort_order          integer     not null default 0,
  is_active           boolean     not null default true,
  archived_at         timestamptz,
  version             integer     not null default 1,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  constraint pk_modifier primary key (id),
  constraint uq_modifier_tenant_id unique (tenant_id, id),
  constraint fk_modifier_group foreign key (tenant_id, modifier_group_id) references cat.modifier_group (tenant_id, id),
  constraint fk_modifier_station_type foreign key (tenant_id, station_type_id) references org.station_type (tenant_id, id)
);
comment on table cat.modifier is '[FR-CAT-005, BR-CAT-007, FR-KIT-002] One option of a modifier group: name, kitchen name, price delta (poisha; negative only if the group allows it and the line stays ≥ 0, BR-CAT-007), default flag (preselected; printed on KOT only if kitchen.print_default_modifiers), removal flag (rendered "NO …" on KDS/KOT) and optional station override.';
comment on column cat.modifier.is_removal is 'Removal of an ingredient ("No onion"); KDS/KOT render it visually distinct (FR-KIT-002 AC-1).';
create index ix_modifier_group on cat.modifier (tenant_id, modifier_group_id) where archived_at is null;
create trigger trg_modifier_touch before update on cat.modifier for each row execute function core.touch_updated_at();
alter table cat.modifier enable row level security;
alter table cat.modifier force row level security;
create policy tenant_isolation on cat.modifier
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table cat.product_modifier_group (
  tenant_id           uuid        not null,
  product_id          uuid        not null,
  modifier_group_id   uuid        not null,
  sort_order          integer     not null default 0,
  min_select_override smallint    check (min_select_override >= 0),
  max_select_override smallint    check (max_select_override >= 1),
  removed_at          timestamptz,
  created_at          timestamptz not null default now(),
  constraint pk_product_modifier_group primary key (tenant_id, product_id, modifier_group_id),
  constraint fk_product_modifier_group_product foreign key (tenant_id, product_id) references cat.product (tenant_id, id),
  constraint fk_product_modifier_group_group foreign key (tenant_id, modifier_group_id) references cat.modifier_group (tenant_id, id),
  constraint chk_product_modifier_group_range check (
    min_select_override is null or max_select_override is null or min_select_override <= max_select_override)
);
comment on table cat.product_modifier_group is '[FR-CAT-005] Links a reusable modifier group to a product, with optional per-product min/max override. Soft-removed with removed_at.';
create index ix_product_modifier_group_group on cat.product_modifier_group (tenant_id, modifier_group_id);
alter table cat.product_modifier_group enable row level security;
alter table cat.product_modifier_group force row level security;
create policy tenant_isolation on cat.product_modifier_group
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Schedules (menus, categories; products R2)
-- ---------------------------------------------------------------------------
create table cat.schedule_window (
  id             uuid        not null,
  tenant_id      uuid        not null,
  menu_id        uuid,
  category_id    uuid,
  product_id     uuid,
  day_of_week    smallint    not null check (day_of_week between 1 and 7),
  starts_at      time        not null,
  ends_at        time        not null,
  removed_at     timestamptz,
  created_at     timestamptz not null default now(),
  constraint pk_schedule_window primary key (id),
  constraint fk_schedule_window_menu foreign key (tenant_id, menu_id) references cat.menu (tenant_id, id),
  constraint fk_schedule_window_category foreign key (tenant_id, category_id) references cat.category (tenant_id, id),
  constraint fk_schedule_window_product foreign key (tenant_id, product_id) references cat.product (tenant_id, id),
  constraint chk_schedule_window_owner check (num_nonnulls(menu_id, category_id, product_id) = 1),
  constraint chk_schedule_window_range check (starts_at <> ends_at)
);
comment on table cat.schedule_window is '[FR-CAT-001, FR-CAT-002, FR-CAT-011, BR-CAT-001] Weekly time window of a menu, a category or (R2) a product, in the branch time zone. ends_at ≤ starts_at crosses midnight and belongs to the day it starts (22:00–02:00 on Friday is active at 01:30 Saturday). Soft-removed with removed_at.';
comment on column cat.schedule_window.day_of_week is 'ISO day of week (1 = Monday … 7 = Sunday) on which the window starts.';
create index ix_schedule_window_menu on cat.schedule_window (tenant_id, menu_id) where menu_id is not null and removed_at is null;
create index ix_schedule_window_category on cat.schedule_window (tenant_id, category_id) where category_id is not null and removed_at is null;
create index ix_schedule_window_product on cat.schedule_window (tenant_id, product_id) where product_id is not null and removed_at is null;
alter table cat.schedule_window enable row level security;
alter table cat.schedule_window force row level security;
create policy tenant_isolation on cat.schedule_window
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Availability and routing (evaluated at publish and at order validation)
-- ---------------------------------------------------------------------------
create table cat.availability_rule (
  id                 uuid        not null,
  tenant_id          uuid        not null,
  product_id         uuid        not null,
  variant_id         uuid,
  effect             text        not null check (effect in ('INCLUDE','EXCLUDE')),
  branch_id          uuid,
  channel            core.channel,
  fulfillment_type   core.fulfillment_type,
  removed_at         timestamptz,
  created_at         timestamptz not null default now(),
  created_by_user_id uuid,
  constraint pk_availability_rule primary key (id),
  constraint fk_availability_rule_product foreign key (tenant_id, product_id) references cat.product (tenant_id, id),
  constraint fk_availability_rule_variant foreign key (tenant_id, variant_id) references cat.variant (tenant_id, id),
  constraint fk_availability_rule_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_availability_rule_created_by foreign key (tenant_id, created_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_availability_rule_dimension check (num_nonnulls(branch_id, channel, fulfillment_type) >= 1)
);
comment on table cat.availability_rule is '[FR-CAT-009, BR-CAT-011] Where a product (or one variant) may be sold. Per dimension (branch, channel, fulfillment): if any INCLUDE rule exists the product is sold only where an INCLUDE matches; any matching EXCLUDE removes it. Evaluated at publish (a product excluded from a branch is not in that branch''s version) and at order validation (FULFILLMENT_NOT_ALLOWED / ITEM_UNAVAILABLE). Soft-removed with removed_at.';
create index ix_availability_rule_product on cat.availability_rule (tenant_id, product_id) where removed_at is null;
alter table cat.availability_rule enable row level security;
alter table cat.availability_rule force row level security;
create policy tenant_isolation on cat.availability_rule
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table cat.station_routing (
  id                 uuid        not null,
  tenant_id          uuid        not null,
  branch_id          uuid        not null,
  target_kind        text        not null check (target_kind in ('PRODUCT','CATEGORY','BRANCH_DEFAULT')),
  product_id         uuid,
  category_id        uuid,
  station_id         uuid        not null,
  removed_at         timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  constraint pk_station_routing primary key (id),
  constraint fk_station_routing_station foreign key (tenant_id, branch_id, station_id) references org.station (tenant_id, branch_id, id),
  constraint fk_station_routing_product foreign key (tenant_id, product_id) references cat.product (tenant_id, id),
  constraint fk_station_routing_category foreign key (tenant_id, category_id) references cat.category (tenant_id, id),
  constraint chk_station_routing_target check (
    (target_kind = 'PRODUCT' and product_id is not null and category_id is null)
    or (target_kind = 'CATEGORY' and category_id is not null and product_id is null)
    or (target_kind = 'BRANCH_DEFAULT' and product_id is null and category_id is null))
);
comment on table cat.station_routing is '[FR-KIT-001, BR-KIT-001, FR-CAT-003] Branch routing overrides. Resolution: branch product override → branch category override → product default station type (mapped to the branch station of that type) → branch default station (target BRANCH_DEFAULT). The resolved routing is snapshotted on the order item at submission and on the ticket item at fire (BR-KIT-002). Soft-removed with removed_at.';
create unique index uq_station_routing_product on cat.station_routing (tenant_id, branch_id, product_id) where target_kind = 'PRODUCT' and removed_at is null;
create unique index uq_station_routing_category on cat.station_routing (tenant_id, branch_id, category_id) where target_kind = 'CATEGORY' and removed_at is null;
create unique index uq_station_routing_default on cat.station_routing (tenant_id, branch_id) where target_kind = 'BRANCH_DEFAULT' and removed_at is null;
create trigger trg_station_routing_touch before update on cat.station_routing for each row execute function core.touch_updated_at();
alter table cat.station_routing enable row level security;
alter table cat.station_routing force row level security;
create policy tenant_isolation on cat.station_routing
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Runtime sold-out ("86") state per branch — outside the published version
-- ---------------------------------------------------------------------------
create table cat.sold_out_state (
  id                    uuid        not null,
  tenant_id             uuid        not null,
  branch_id             uuid        not null,
  product_id            uuid,
  variant_id            uuid,
  modifier_id           uuid,
  is_sold_out           boolean     not null,
  until_at              timestamptz,
  reset_at_day_close    boolean     not null default true,
  reason                text        not null default 'MANUAL' check (reason in ('MANUAL','STOCK')),
  note                  text        check (length(note) <= 200),
  set_by_user_id        uuid,
  set_by_device_id      uuid,
  set_at                timestamptz not null,
  version               integer     not null default 1,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  constraint pk_sold_out_state primary key (id),
  constraint fk_sold_out_state_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_sold_out_state_product foreign key (tenant_id, product_id) references cat.product (tenant_id, id),
  constraint fk_sold_out_state_variant foreign key (tenant_id, variant_id) references cat.variant (tenant_id, id),
  constraint fk_sold_out_state_modifier foreign key (tenant_id, modifier_id) references cat.modifier (tenant_id, id),
  constraint fk_sold_out_state_user foreign key (tenant_id, set_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_sold_out_state_device foreign key (tenant_id, branch_id, set_by_device_id) references org.device (tenant_id, branch_id, id),
  constraint chk_sold_out_state_target check (num_nonnulls(product_id, variant_id, modifier_id) = 1),
  constraint chk_sold_out_state_actor check (num_nonnulls(set_by_user_id, set_by_device_id) >= 1 or reason = 'STOCK')
);
comment on table cat.sold_out_state is '[FR-CAT-010, BR-CAT-012, FR-POS-011, FR-SYN-010] Current sold-out ("86") state of a product, variant or modifier at one branch (one row per target, upserted; history in the order of catalog.availability.changed events and the audit log). Toggling needs no republish and propagates within 5 s online / over the LAN offline. reset_at_day_close (default true) clears it at business-day close; until_at clears it at a time. reason STOCK is R3 (FR-CAT-017).';
comment on column cat.sold_out_state.set_at is 'When the toggle happened (device time for offline toggles, FR-SYN-008).';
create unique index uq_sold_out_state_product on cat.sold_out_state (tenant_id, branch_id, product_id) where product_id is not null;
create unique index uq_sold_out_state_variant on cat.sold_out_state (tenant_id, branch_id, variant_id) where variant_id is not null;
create unique index uq_sold_out_state_modifier on cat.sold_out_state (tenant_id, branch_id, modifier_id) where modifier_id is not null;
create index ix_sold_out_state_active on cat.sold_out_state (tenant_id, branch_id) where is_sold_out;
create trigger trg_sold_out_state_touch before update on cat.sold_out_state for each row execute function core.touch_updated_at();
alter table cat.sold_out_state enable row level security;
alter table cat.sold_out_state force row level security;
create policy tenant_isolation on cat.sold_out_state
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Publishing: publication (request) → immutable catalog version per branch
-- ---------------------------------------------------------------------------
create table cat.catalog_publication (
  id                        uuid        not null,
  tenant_id                 uuid        not null,
  brand_id                  uuid        not null,
  status                    text        not null default 'PENDING'
                            check (status in ('PENDING','SCHEDULED','SUCCEEDED','FAILED','CANCELLED')),
  scheduled_for             timestamptz,
  rollback_of_version_id    uuid,
  validation_errors         jsonb       check (validation_errors is null or jsonb_typeof(validation_errors) = 'array'),
  validation_warnings       jsonb       check (validation_warnings is null or jsonb_typeof(validation_warnings) = 'array'),
  requested_by_user_id      uuid        not null,
  requested_at              timestamptz not null default now(),
  completed_at              timestamptz,
  version                   integer     not null default 1,
  created_at                timestamptz not null default now(),
  updated_at                timestamptz not null default now(),
  constraint pk_catalog_publication primary key (id),
  constraint uq_catalog_publication_tenant_id unique (tenant_id, id),
  constraint fk_catalog_publication_brand foreign key (tenant_id, brand_id) references org.brand (tenant_id, id),
  constraint fk_catalog_publication_user foreign key (tenant_id, requested_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_catalog_publication_scheduled check (status <> 'SCHEDULED' or scheduled_for is not null),
  constraint chk_catalog_publication_failed check (status <> 'FAILED' or validation_errors is not null),
  constraint chk_catalog_publication_done check ((status in ('SUCCEEDED','FAILED','CANCELLED')) = (completed_at is not null))
);
comment on table cat.catalog_publication is '[FR-CAT-012, BR-CAT-013, BR-CAT-014, BR-PRC-002] One publish (or scheduled publish, or rollback) request for a brand draft. Validation covers tax categories, routing, modifier rules, price-list ambiguity (prc), translations (warnings) and images. All-or-nothing: SUCCEEDED creates one catalog_version per affected branch in the same transaction; FAILED stores the per-item error list and publishes nothing.';
comment on column cat.catalog_publication.rollback_of_version_id is 'Rollback: republishes the content of an earlier cat.catalog_version as a new version (AC-4: rollback to 12 creates 15 with the content of 12).';
create index ix_catalog_publication_scheduled on cat.catalog_publication (scheduled_for) where status = 'SCHEDULED';
create trigger trg_catalog_publication_touch before update on cat.catalog_publication for each row execute function core.touch_updated_at();
alter table cat.catalog_publication enable row level security;
alter table cat.catalog_publication force row level security;
create policy tenant_isolation on cat.catalog_publication
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table cat.catalog_version (
  id                    uuid        not null,
  tenant_id             uuid        not null,
  branch_id             uuid        not null,
  brand_id              uuid        not null,
  version_no            integer     not null check (version_no >= 1),
  publication_id        uuid        not null,
  source_version_id     uuid,
  status                text        not null default 'PUBLISHED' check (status in ('PUBLISHED','SUPERSEDED')),
  content               jsonb       not null check (jsonb_typeof(content) = 'object'),
  content_sha256        bytea       not null check (length(content_sha256) = 32),
  schema_version        smallint    not null default 1,
  published_at          timestamptz not null,
  superseded_at         timestamptz,
  created_at            timestamptz not null default now(),
  constraint pk_catalog_version primary key (id),
  constraint uq_catalog_version_tenant_id unique (tenant_id, id),
  constraint uq_catalog_version_no unique (tenant_id, branch_id, version_no),
  constraint fk_catalog_version_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_catalog_version_brand foreign key (tenant_id, brand_id) references org.brand (tenant_id, id),
  constraint fk_catalog_version_publication foreign key (tenant_id, publication_id) references cat.catalog_publication (tenant_id, id),
  constraint fk_catalog_version_source foreign key (tenant_id, source_version_id) references cat.catalog_version (tenant_id, id),
  constraint chk_catalog_version_superseded check ((status = 'SUPERSEDED') = (superseded_at is not null))
);
comment on table cat.catalog_version is '[FR-CAT-012, BR-CAT-013, BR-CAT-014, FR-SYN-010, BR-ORD-007] Immutable published catalog of one branch: version number increments per branch; content is the full device-ready snapshot (menus, schedules, categories, products, variants, modifier groups, tags, availability and resolved routing for that branch). Exactly one PUBLISHED version per branch; publishing a new one marks the previous SUPERSEDED. Orders record the version they were validated against. Content and identity never change (trigger cat.guard_catalog_version).';
comment on column cat.catalog_version.content is 'Device-ready snapshot document (schema_version 1, defined with the D-03 API Catalog schema). Not queried relationally.';
comment on column cat.catalog_version.content_sha256 is 'SHA-256 of the canonical content; devices compare it after sync.';
comment on column cat.catalog_version.source_version_id is 'For a rollback: the earlier version whose content was republished.';
create unique index uq_catalog_version_published on cat.catalog_version (tenant_id, branch_id) where status = 'PUBLISHED';

create or replace function cat.guard_catalog_version() returns trigger
  language plpgsql
as $$
begin
  if tg_op = 'DELETE' then
    if current_setting('app.retention_purge', true) = 'on' and pg_has_role(current_user, 'app_platform', 'MEMBER') then
      return old;
    end if;
    raise exception 'IMMUTABLE: published catalog versions are never deleted' using errcode = 'P0001';
  end if;
  if new.id <> old.id or new.tenant_id <> old.tenant_id or new.branch_id <> old.branch_id or new.brand_id <> old.brand_id
     or new.version_no <> old.version_no or new.publication_id <> old.publication_id
     or new.source_version_id is distinct from old.source_version_id or new.content <> old.content
     or new.content_sha256 <> old.content_sha256 or new.schema_version <> old.schema_version
     or new.published_at <> old.published_at or new.created_at <> old.created_at then
    raise exception 'IMMUTABLE: a published catalog version cannot change (BR-CAT-013)' using errcode = 'P0001';
  end if;
  if not (old.status = 'PUBLISHED' and new.status = 'SUPERSEDED') then
    raise exception 'IMMUTABLE: only PUBLISHED -> SUPERSEDED is allowed' using errcode = 'P0001';
  end if;
  return new;
end $$;
comment on function cat.guard_catalog_version() is 'BEFORE UPDATE OR DELETE guard on cat.catalog_version: the only change allowed is PUBLISHED → SUPERSEDED (with superseded_at). DELETE only as an audited app_platform purge. [BR-CAT-013]';
create trigger trg_catalog_version_guard before update or delete on cat.catalog_version
  for each row execute function cat.guard_catalog_version();
alter table cat.catalog_version enable row level security;
alter table cat.catalog_version force row level security;
create policy tenant_isolation on cat.catalog_version
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

alter table cat.catalog_publication add constraint fk_catalog_publication_rollback
  foreign key (tenant_id, rollback_of_version_id) references cat.catalog_version (tenant_id, id);

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
grant usage on schema cat to app_runtime, app_platform, app_readonly;
grant select, insert, update on all tables in schema cat to app_runtime;
grant select on all tables in schema cat to app_readonly;
grant all on all tables in schema cat to app_platform;
