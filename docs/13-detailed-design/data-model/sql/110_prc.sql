-- =============================================================================
-- 110_prc.sql — PRC Pricing, tax & promotions (schema prc)
-- Phase 2 / D-02 · Conventions: ../../design-conventions.md · Doc: ../prc.md
-- Owns: price mode (per tenant, effective-dated), tax categories, platform tax-profile templates,
--       tenant tax profiles + effective-dated tax rules (VAT/SD components), branch → profile
--       assignment, price lists + entries, charge rules (service, packaging; delivery R2),
--       discount reasons, and immutable per-branch pricing snapshots (the calculator's rulesSnapshot).
-- Not here (by design): role discount limits and rounding settings are CFG settings
--       (pricing.max_manual_discount_percent, pricing.cash_rounding_unit, pricing.round_all_methods,
--       pricing.service_charge_taxable — FR-CFG-008); promotions/coupons are R2/R3.
-- Cross-context: price_list_entry targets cat products/variants/modifiers by soft reference.
-- =============================================================================

create schema if not exists prc;
comment on schema prc is 'PRC Pricing, tax & promotions: price mode, tax categories/profiles/rules, price lists, charge rules, discount reasons and published pricing snapshots for the shared calculator (packages/domain). [FR-PRC-001, 003..006, 008, 011..014, ADR-009]';

-- ---------------------------------------------------------------------------
-- Price mode (tenant, effective-dated) — BR-PRC-006, Q-114
-- ---------------------------------------------------------------------------
create table prc.price_mode_period (
  id                   uuid        not null,
  tenant_id            uuid        not null,
  price_mode           text        not null check (price_mode in ('TAX_EXCLUSIVE','TAX_INCLUSIVE')),
  effective_from       timestamptz not null,
  created_by_user_id   uuid        not null,
  created_at           timestamptz not null default now(),
  constraint pk_price_mode_period primary key (id),
  constraint uq_price_mode_period_from unique (tenant_id, effective_from),
  constraint fk_price_mode_period_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_price_mode_period_user foreign key (tenant_id, created_by_user_id) references iam.app_user (tenant_id, id)
);
comment on table prc.price_mode_period is '[FR-PRC-003, BR-PRC-006, Q-114, Q-156] Tenant price mode over time: TAX_EXCLUSIVE (default; menus show "Prices exclude 5% VAT") or TAX_INCLUSIVE (tax extracted from the price). Inherited by every branch and channel. The mode in force at submission is snapshotted on each order; a change never re-prices submitted lines. A tenant with no row is TAX_EXCLUSIVE.';
alter table prc.price_mode_period enable row level security;
alter table prc.price_mode_period force row level security;
create policy tenant_isolation on prc.price_mode_period
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Tax: categories, platform templates, tenant profiles, rules, branch assignment
-- ---------------------------------------------------------------------------
create table prc.tax_category (
  id            uuid        not null,
  tenant_id     uuid        not null,
  code          text        not null check (code ~ '^[A-Z][A-Z0-9_]{0,31}$'),
  name          core.i18n_text not null,
  archived_at   timestamptz,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  constraint pk_tax_category primary key (id),
  constraint uq_tax_category_tenant_id unique (tenant_id, id),
  constraint uq_tax_category_code unique (tenant_id, code),
  constraint fk_tax_category_tenant foreign key (tenant_id) references plt.tenant (id)
);
comment on table prc.tax_category is '[FR-PRC-003, BR-PRC-005] Tenant tax categories (e.g. STANDARD_FOOD, BEVERAGE, ZERO; SERVICE_CHARGE for charges). Every sellable product needs one to publish (cat.product.tax_category_id). Rates never sit on products: categories map to tax rules inside a tax profile.';
create trigger trg_tax_category_touch before update on prc.tax_category for each row execute function core.touch_updated_at();
alter table prc.tax_category enable row level security;
alter table prc.tax_category force row level security;
create policy tenant_isolation on prc.tax_category
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table prc.tax_profile_template (
  id            uuid        not null,
  code          text        not null check (code ~ '^[A-Z][A-Z0-9_]{0,31}$'),
  name          core.i18n_text not null,
  description   core.i18n_text,
  is_default    boolean     not null default false,
  reviewed_on   date,
  source_ref    text,
  archived_at   timestamptz,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  constraint pk_tax_profile_template primary key (id),
  constraint uq_tax_profile_template_code unique (code)
);
comment on table prc.tax_profile_template is 'PLATFORM-GLOBAL: NBR-derived tax profiles maintained by the platform and copied into a tenant at onboarding. [FR-PRC-003, Q-007, Q-153, Q-112, G-TAX] Seeded: RESTAURANT_STANDARD (VAT 5%, default, pilot), HOTEL_BAR_RESTAURANT (VAT 15%, 3★+ hotel / bar restaurant), CATERING (VAT 15%); the SD component exists but is disabled in the pilot profile. Values are [Verify] at gate G-TAX and re-reviewed after each national budget.';
comment on column prc.tax_profile_template.reviewed_on is 'Date the rates were last reviewed against current NBR rules.';
create unique index uq_tax_profile_template_default on prc.tax_profile_template (is_default) where is_default;
create trigger trg_tax_profile_template_touch before update on prc.tax_profile_template for each row execute function core.touch_updated_at();

create table prc.tax_profile_template_rule (
  id                     uuid        not null,
  template_id            uuid        not null,
  tax_category_code      text        not null check (tax_category_code ~ '^[A-Z][A-Z0-9_]{0,31}$'),
  tax_type               text        not null check (tax_type in ('VAT','SD')),
  rate_percent           core.percent not null,
  taxable_base           text        not null default 'NET' check (taxable_base in ('NET','NET_PLUS_SD')),
  calc_order             smallint    not null default 1 check (calc_order between 1 and 9),
  fulfillment_types      text[]      check (fulfillment_types <@ array['DINE_IN','TAKEAWAY','SCHEDULED_PICKUP','DELIVERY','CURBSIDE','ROOM_SERVICE']::text[]),
  is_enabled             boolean     not null default true,
  effective_from         date        not null,
  effective_to           date,
  created_at             timestamptz not null default now(),
  constraint pk_tax_profile_template_rule primary key (id),
  constraint fk_tax_profile_template_rule_template foreign key (template_id) references prc.tax_profile_template (id),
  constraint chk_tax_profile_template_rule_dates check (effective_to is null or effective_to > effective_from)
);
comment on table prc.tax_profile_template_rule is 'PLATFORM-GLOBAL: rules of a platform tax-profile template, keyed by tax-category code; copied to prc.tax_rule when a tenant adopts the template. [FR-PRC-003, Q-112]';
create index ix_tax_profile_template_rule_template on prc.tax_profile_template_rule (template_id);

create table prc.tax_profile (
  id                    uuid        not null,
  tenant_id             uuid        not null,
  code                  text        not null check (code ~ '^[A-Z][A-Z0-9_]{0,31}$'),
  name                  core.i18n_text not null,
  template_id           uuid,
  archived_at           timestamptz,
  version               integer     not null default 1,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  constraint pk_tax_profile primary key (id),
  constraint uq_tax_profile_tenant_id unique (tenant_id, id),
  constraint uq_tax_profile_code unique (tenant_id, code),
  constraint fk_tax_profile_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_tax_profile_template foreign key (template_id) references prc.tax_profile_template (id)
);
comment on table prc.tax_profile is '[FR-PRC-003, BR-PRC-004, Q-153] A tenant tax profile (usually adopted from a platform template). Its components are effective-dated prc.tax_rule rows; branches are assigned to a profile by prc.branch_tax_profile.';
create trigger trg_tax_profile_touch before update on prc.tax_profile for each row execute function core.touch_updated_at();
alter table prc.tax_profile enable row level security;
alter table prc.tax_profile force row level security;
create policy tenant_isolation on prc.tax_profile
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table prc.tax_rule (
  id                     uuid        not null,
  tenant_id              uuid        not null,
  tax_profile_id         uuid        not null,
  tax_category_id        uuid        not null,
  tax_type               text        not null check (tax_type in ('VAT','SD')),
  rate_percent           core.percent not null,
  taxable_base           text        not null default 'NET' check (taxable_base in ('NET','NET_PLUS_SD')),
  calc_order             smallint    not null default 1 check (calc_order between 1 and 9),
  fulfillment_types      text[]      check (fulfillment_types <@ array['DINE_IN','TAKEAWAY','SCHEDULED_PICKUP','DELIVERY','CURBSIDE','ROOM_SERVICE']::text[]),
  is_enabled             boolean     not null default true,
  effective_from         date        not null,
  effective_to           date,
  created_by_user_id     uuid,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  constraint pk_tax_rule primary key (id),
  constraint uq_tax_rule_tenant_id unique (tenant_id, id),
  constraint fk_tax_rule_profile foreign key (tenant_id, tax_profile_id) references prc.tax_profile (tenant_id, id),
  constraint fk_tax_rule_category foreign key (tenant_id, tax_category_id) references prc.tax_category (tenant_id, id),
  constraint fk_tax_rule_created_by foreign key (tenant_id, created_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_tax_rule_dates check (effective_to is null or effective_to > effective_from)
);
comment on table prc.tax_rule is '[FR-PRC-003, FR-PRC-004, BR-PRC-004, BR-PRC-009, Q-112, CAND-05] One tax component (VAT or SD) of a category inside a profile, valid from effective_from (inclusive) to effective_to (exclusive), both dates in the branch time zone (AC-3: an order at 23:59 on the day before the change uses the old rate). taxable_base NET = discounted line/charge net; NET_PLUS_SD = net plus the SD amount (VAT on SD-inclusive value). Each component is stored as a separate ord.order_item_tax line. A rate change is a new row (close the old one with effective_to), never an edit of a used rate.';
comment on column prc.tax_rule.rate_percent is 'Rate in percent, numeric(6,3) (5% = 5.000; equals 500 basis points). FR-PRC speaks of basis points and ADR-009 of numeric(9,4); see prc.md §4.';
comment on column prc.tax_rule.fulfillment_types is 'appliesToFulfillment filter; NULL = all fulfillment types.';
comment on column prc.tax_rule.is_enabled is 'Component switched off without deleting it (the SD component of the pilot profile is OFF, Q-112).';
create index ix_tax_rule_profile on prc.tax_rule (tenant_id, tax_profile_id, tax_category_id, effective_from);
create trigger trg_tax_rule_touch before update on prc.tax_rule for each row execute function core.touch_updated_at();
alter table prc.tax_rule enable row level security;
alter table prc.tax_rule force row level security;
create policy tenant_isolation on prc.tax_rule
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table prc.branch_tax_profile (
  id                   uuid        not null,
  tenant_id            uuid        not null,
  branch_id            uuid        not null,
  tax_profile_id       uuid        not null,
  effective_from       date        not null,
  created_by_user_id   uuid        not null,
  created_at           timestamptz not null default now(),
  constraint pk_branch_tax_profile primary key (id),
  constraint uq_branch_tax_profile_from unique (tenant_id, branch_id, effective_from),
  constraint fk_branch_tax_profile_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_branch_tax_profile_profile foreign key (tenant_id, tax_profile_id) references prc.tax_profile (tenant_id, id),
  constraint fk_branch_tax_profile_user foreign key (tenant_id, created_by_user_id) references iam.app_user (tenant_id, id)
);
comment on table prc.branch_tax_profile is '[FR-PRC-003, CAND-05, FR-PLT-016] Effective-dated assignment of a tax profile to a branch (branch time zone). Switching profile takes effect from effective_from and never re-prices existing lines. A branch needs a profile before go-live (checklist).';
alter table prc.branch_tax_profile enable row level security;
alter table prc.branch_tax_profile force row level security;
create policy tenant_isolation on prc.branch_tax_profile
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Price lists
-- ---------------------------------------------------------------------------
create table prc.price_list (
  id                  uuid        not null,
  tenant_id           uuid        not null,
  name                core.i18n_text not null,
  scope_kind          text        not null check (scope_kind in ('TENANT','BRAND','BRANCH')),
  brand_id            uuid,
  branch_id           uuid,
  channel             core.channel,
  fulfillment_type    core.fulfillment_type,
  priority            integer     not null default 0,
  valid_from          timestamptz,
  valid_to            timestamptz,
  is_active           boolean     not null default true,
  archived_at         timestamptz,
  version             integer     not null default 1,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  constraint pk_price_list primary key (id),
  constraint uq_price_list_tenant_id unique (tenant_id, id),
  constraint fk_price_list_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_price_list_brand foreign key (tenant_id, brand_id) references org.brand (tenant_id, id),
  constraint fk_price_list_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint chk_price_list_scope check (
    (scope_kind = 'TENANT' and brand_id is null and branch_id is null)
    or (scope_kind = 'BRAND' and brand_id is not null and branch_id is null)
    or (scope_kind = 'BRANCH' and branch_id is not null)),
  constraint chk_price_list_validity check (valid_to is null or valid_from is null or valid_to > valid_from)
);
comment on table prc.price_list is '[FR-PRC-001, BR-PRC-001, BR-PRC-002] Price overrides for a scope (tenant, brand or branch) with optional channel and fulfillment filters, validity window and priority. Resolution: most specific scope (branch > brand > tenant; channel+fulfillment > channel > none) → priority → catalog base price. Equal specificity and priority is an ambiguity that blocks catalog publishing. The resolved list id is snapshotted on each order line. Time-of-day recurrence (happy hour) is R3.';
create index ix_price_list_scope on prc.price_list (tenant_id, scope_kind, brand_id, branch_id) where archived_at is null;
create trigger trg_price_list_touch before update on prc.price_list for each row execute function core.touch_updated_at();
alter table prc.price_list enable row level security;
alter table prc.price_list force row level security;
create policy tenant_isolation on prc.price_list
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table prc.price_list_entry (
  id              uuid        not null,
  tenant_id       uuid        not null,
  price_list_id   uuid        not null,
  target_kind     text        not null check (target_kind in ('PRODUCT','VARIANT','MODIFIER')),
  target_id       uuid        not null,
  price_minor     bigint      not null,
  removed_at      timestamptz,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  constraint pk_price_list_entry primary key (id),
  constraint uq_price_list_entry_target unique (tenant_id, price_list_id, target_kind, target_id),
  constraint fk_price_list_entry_list foreign key (tenant_id, price_list_id) references prc.price_list (tenant_id, id),
  constraint chk_price_list_entry_price check (target_kind = 'MODIFIER' or price_minor >= 0)
);
comment on table prc.price_list_entry is '[FR-PRC-001] Price of one product, variant or modifier (delta) in a price list, in poisha. Soft-removed with removed_at (re-adding clears it); published pricing snapshots carry history.';
comment on column prc.price_list_entry.target_id is 'ref cat.product / cat.variant / cat.modifier according to target_kind (cross-context, no FK). Validated at catalog publish.';
create index ix_price_list_entry_target on prc.price_list_entry (tenant_id, target_kind, target_id) where removed_at is null;
create trigger trg_price_list_entry_touch before update on prc.price_list_entry for each row execute function core.touch_updated_at();
alter table prc.price_list_entry enable row level security;
alter table prc.price_list_entry force row level security;
create policy tenant_isolation on prc.price_list_entry
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Charge rules (service, packaging; delivery R2)
-- ---------------------------------------------------------------------------
create table prc.charge_rule (
  id                   uuid        not null,
  tenant_id            uuid        not null,
  branch_id            uuid,
  kind                 text        not null check (kind in ('SERVICE','PACKAGING','DELIVERY')),
  name                 core.i18n_text not null,
  calc_method          text        not null check (calc_method in ('PERCENT','FIXED_PER_ORDER','FIXED_PER_ITEM')),
  rate_percent         core.percent,
  amount_minor         bigint      check (amount_minor >= 0),
  channels             text[]      check (channels <@ array['QR','KIOSK','POS','WAITER','ONLINE','PHONE','AGGREGATOR']::text[]),
  fulfillment_types    text[]      check (fulfillment_types <@ array['DINE_IN','TAKEAWAY','SCHEDULED_PICKUP','DELIVERY','CURBSIDE','ROOM_SERVICE']::text[]),
  min_guests           smallint    check (min_guests between 1 and 99),
  tax_category_id      uuid,
  is_waivable          boolean     not null default true,
  priority             integer     not null default 0,
  valid_from           timestamptz,
  valid_to             timestamptz,
  is_active            boolean     not null default true,
  archived_at          timestamptz,
  version              integer     not null default 1,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  constraint pk_charge_rule primary key (id),
  constraint uq_charge_rule_tenant_id unique (tenant_id, id),
  constraint fk_charge_rule_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_charge_rule_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_charge_rule_tax_category foreign key (tenant_id, tax_category_id) references prc.tax_category (tenant_id, id),
  constraint chk_charge_rule_amount check (
    (calc_method = 'PERCENT' and rate_percent is not null and amount_minor is null)
    or (calc_method in ('FIXED_PER_ORDER','FIXED_PER_ITEM') and amount_minor is not null and rate_percent is null)),
  constraint chk_charge_rule_per_item check (calc_method <> 'FIXED_PER_ITEM' or kind = 'PACKAGING'),
  constraint chk_charge_rule_packaging check (kind <> 'PACKAGING' or not (fulfillment_types && array['DINE_IN']::text[])),
  constraint chk_charge_rule_validity check (valid_to is null or valid_from is null or valid_to > valid_from)
);
comment on table prc.charge_rule is '[FR-PRC-005, FR-PRC-006, FR-PRC-007, BR-PRC-010, BR-PRC-011, BR-PRC-012, FR-TKW-004] Check-level charges: SERVICE (percent or fixed; channel, fulfillment and min-guest filters; pilot default rate 0%), PACKAGING (per eligible item — product flag is_packaging_unit — or per order; never dine-in) and DELIVERY (R2, zone-based). branch_id NULL = every branch of the tenant. Taxable when tax_category_id is set (VAT on the service charge is the default, pricing.service_charge_taxable). Waiving a SERVICE charge needs pricing.service_charge.waive. Applied amounts are snapshotted on bil check charges.';
comment on column prc.charge_rule.channels is 'Channel filter; NULL = all channels.';
comment on column prc.charge_rule.fulfillment_types is 'Fulfillment filter; NULL = all (PACKAGING rules must not include DINE_IN, BR-PRC-011).';
create index ix_charge_rule_branch on prc.charge_rule (tenant_id, branch_id, kind) where archived_at is null;
create trigger trg_charge_rule_touch before update on prc.charge_rule for each row execute function core.touch_updated_at();
alter table prc.charge_rule enable row level security;
alter table prc.charge_rule force row level security;
create policy tenant_isolation on prc.charge_rule
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- Discount and comp reasons are rows of aud.reason_code (action_type = DISCOUNT; applies_to, is_comp), the single reason list.

-- ---------------------------------------------------------------------------
-- Published pricing snapshot per branch (rulesSnapshot of the shared calculator)
-- ---------------------------------------------------------------------------
create table prc.pricing_snapshot (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  snapshot_no             integer     not null check (snapshot_no >= 1),
  status                  text        not null default 'PUBLISHED' check (status in ('PUBLISHED','SUPERSEDED')),
  catalog_version_id      uuid,
  content                 jsonb       not null check (jsonb_typeof(content) = 'object'),
  content_sha256          bytea       not null check (length(content_sha256) = 32),
  min_calculator_version  text        not null check (min_calculator_version ~ '^[0-9]+\.[0-9]+\.[0-9]+$'),
  trigger_kind            text        not null check (trigger_kind in ('CATALOG_PUBLISH','PRICE_CHANGE','TAX_CHANGE','CHARGE_CHANGE','MODE_CHANGE','SCHEDULED')),
  published_at            timestamptz not null,
  superseded_at           timestamptz,
  created_at              timestamptz not null default now(),
  constraint pk_pricing_snapshot primary key (id),
  constraint uq_pricing_snapshot_tenant_id unique (tenant_id, id),
  constraint uq_pricing_snapshot_no unique (tenant_id, branch_id, snapshot_no),
  constraint fk_pricing_snapshot_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint chk_pricing_snapshot_superseded check ((status = 'SUPERSEDED') = (superseded_at is not null))
);
comment on table prc.pricing_snapshot is '[FR-PRC-012, BR-PRC-019, FR-PRC-014, FR-SYN-010, ADR-009] Immutable rulesSnapshot for one branch: price mode, resolved price lists, tax profile rules (with effective dates), charge rules and discount reasons, as consumed by calculate(input, rulesSnapshot) in packages/domain on the server and on offline devices. Rebuilt and published (one PUBLISHED per branch) whenever the catalog is published or a pricing input changes; orders record the snapshot and calculator version they were priced with. Content never changes (trigger prc.guard_pricing_snapshot).';
comment on column prc.pricing_snapshot.catalog_version_id is 'ref cat.catalog_version the snapshot was built against (cross-context, no FK).';
comment on column prc.pricing_snapshot.min_calculator_version is 'Lowest packages/domain calculator version able to evaluate this snapshot (semver); older devices must update (NFR-UPG-002).';
create unique index uq_pricing_snapshot_published on prc.pricing_snapshot (tenant_id, branch_id) where status = 'PUBLISHED';

create or replace function prc.guard_pricing_snapshot() returns trigger
  language plpgsql
as $$
begin
  if tg_op = 'DELETE' then
    if current_setting('app.retention_purge', true) = 'on' and pg_has_role(current_user, 'app_platform', 'MEMBER') then
      return old;
    end if;
    raise exception 'IMMUTABLE: pricing snapshots are never deleted' using errcode = 'P0001';
  end if;
  if new.id <> old.id or new.tenant_id <> old.tenant_id or new.branch_id <> old.branch_id
     or new.snapshot_no <> old.snapshot_no or new.catalog_version_id is distinct from old.catalog_version_id
     or new.content <> old.content or new.content_sha256 <> old.content_sha256
     or new.min_calculator_version <> old.min_calculator_version or new.trigger_kind <> old.trigger_kind
     or new.published_at <> old.published_at or new.created_at <> old.created_at then
    raise exception 'IMMUTABLE: a published pricing snapshot cannot change (BR-PRC-020)' using errcode = 'P0001';
  end if;
  if not (old.status = 'PUBLISHED' and new.status = 'SUPERSEDED') then
    raise exception 'IMMUTABLE: only PUBLISHED -> SUPERSEDED is allowed' using errcode = 'P0001';
  end if;
  return new;
end $$;
comment on function prc.guard_pricing_snapshot() is 'BEFORE UPDATE OR DELETE guard on prc.pricing_snapshot: only PUBLISHED → SUPERSEDED; DELETE only as an audited app_platform purge. [FR-PRC-012, BR-PRC-020]';
create trigger trg_pricing_snapshot_guard before update or delete on prc.pricing_snapshot
  for each row execute function prc.guard_pricing_snapshot();
alter table prc.pricing_snapshot enable row level security;
alter table prc.pricing_snapshot force row level security;
create policy tenant_isolation on prc.pricing_snapshot
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
grant usage on schema prc to app_runtime, app_platform, app_readonly;
grant select, insert, update on all tables in schema prc to app_runtime;
revoke insert, update on prc.tax_profile_template, prc.tax_profile_template_rule from app_runtime;  -- platform catalogs
grant select on all tables in schema prc to app_readonly;
grant all on all tables in schema prc to app_platform;
