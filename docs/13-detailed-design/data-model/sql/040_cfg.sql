-- =============================================================================
-- 040_cfg.sql — CFG Configuration & enablement (schema cfg)
-- Phase 2 / D-02 · Conventions: ../../design-conventions.md · Doc: ../cfg.md
-- Owns: setting registry (definitions), setting values per level (append-only revisions),
--       per-tenant config version, drain operations (FR-CFG-014), dependency-check log
--       (FR-CFG-006, incl. the go-live checklist evaluation), business templates and their
--       application (FR-CFG-010), receipt / KOT / invoice document templates (FR-CFG-009).
-- Not here: entitlements (plt), permissions (iam), the branch TRAINING/LIVE mode (org.branch),
--           themes (org.brand.theme, see cfg.md §4).
-- Levels (canonical, most general → most specific): PLATFORM, PLAN, TENANT, BRAND, BRANCH, CHANNEL, DEVICE.
-- =============================================================================

create schema if not exists cfg;
comment on schema cfg is 'CFG Configuration: typed setting registry, per-level values with locks, config versions, enablement draining, dependency validation, business and document templates. [FR-CFG-001..011, FR-CFG-013, FR-CFG-014, ADR-013]';

-- ---------------------------------------------------------------------------
-- Setting registry (code-defined, seeded by migrations: 900_seed.sql)
-- ---------------------------------------------------------------------------
create table cfg.setting_definition (
  id                      uuid        not null,
  key                     text        not null,
  owner_context           text        not null,
  name                    core.i18n_text not null,
  description             text,
  value_type              text        not null check (value_type in
                            ('BOOLEAN','INTEGER','DECIMAL','PERCENT','MONEY','DURATION','TIME','ENUM','STRING','JSON','ROLE_MAP')),
  value_schema            jsonb       not null default '{}'::jsonb check (jsonb_typeof(value_schema) = 'object'),
  default_value           jsonb       not null,
  allowed_levels          text[]      not null,
  lockable_levels         text[]      not null default '{}'::text[],
  requires_feature_code   text,
  dependency_rules        text[]      not null default '{}'::text[],
  sensitivity             text        not null default 'NORMAL' check (sensitivity in ('NORMAL','FINANCIAL','SECURITY')),
  is_offline_relevant     boolean     not null default false,
  applies_to              text[]      not null default '{SERVER}'::text[],
  effective_timing        text        not null default 'IMMEDIATE' check (effective_timing in ('IMMEDIATE','NEXT_BUSINESS_DAY','SCHEDULED')),
  fr_refs                 text[]      not null,
  introduced_in           text        not null default 'R1',
  deprecated_at           timestamptz,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  constraint pk_setting_definition primary key (id),
  constraint uq_setting_definition_key unique (key),
  constraint fk_setting_definition_feature foreign key (requires_feature_code) references plt.feature (code),
  constraint chk_setting_definition_key check (key ~ '^[a-z][a-z0-9_]*(\.[a-z0-9_]+)+$'),
  constraint chk_setting_definition_levels check (
    cardinality(allowed_levels) > 0
    and allowed_levels <@ array['PLATFORM','PLAN','TENANT','BRAND','BRANCH','CHANNEL','DEVICE']::text[]),
  constraint chk_setting_definition_lockable check (lockable_levels <@ (allowed_levels || 'PLATFORM'::text)),
  constraint chk_setting_definition_applies_to check (
    applies_to <@ array['SERVER','ADMIN','POS','WAITER','KDS','EXPO','ORDER_DISPLAY','KIOSK','QR','ONLINE','EDGE_AGENT']::text[]),
  constraint chk_setting_definition_fr_refs check (cardinality(fr_refs) > 0)
);
comment on table cfg.setting_definition is '[FR-CFG-001, FR-CFG-002, FR-CFG-008, BR-CFG-001, BR-CFG-003, ADR-013] PLATFORM-GLOBAL: the code-defined setting registry is identical for every tenant (key, type and schema, platform default, allowed and lockable levels, entitlement, dependencies, sensitivity, offline relevance, effective timing). Seeded by migrations; app_runtime reads only. Every key cites the requirement that needs it (ADR-013 sprawl control).';
comment on column cfg.setting_definition.key is 'Dotted snake_case key, e.g. ordering.acceptance_mode, channel.qr.enabled, payment.timing.kiosk. Names from FR-CFG-008 are authoritative; channel codes inside keys are lower-case (seed.md §3).';
comment on column cfg.setting_definition.owner_context is 'Context whose behaviour the key parameterises (permission prefix, e.g. ordering, cash, offline); that context reads the resolved value.';
comment on column cfg.setting_definition.value_schema is 'JSON Schema (2020-12 subset) of the value: enum, minimum/maximum, items. Values are validated against it on save and again by the resolver (FR-CFG-001 AC-3).';
comment on column cfg.setting_definition.default_value is 'Platform default (level PLATFORM), returned when no level sets a value (FR-CFG-001 AC-2). MONEY values are integer minor units (poisha).';
comment on column cfg.setting_definition.allowed_levels is 'Levels where a value may be written (BR-CFG-003); others get LEVEL_NOT_ALLOWED (FR-CFG-002 AC-2).';
comment on column cfg.setting_definition.lockable_levels is 'Levels at which a value may be locked so that lower levels cannot override it (FR-CFG-002). PLATFORM = compliance lock by the platform.';
comment on column cfg.setting_definition.requires_feature_code is 'Entitlement needed to set or use the key (plt.feature.code). Not entitled ⇒ the resolver returns the disabled value with source ENTITLEMENT (ADR-013 §3, BR-CFG-005).';
comment on column cfg.setting_definition.dependency_rules is 'Codes of the code-defined dependency rules (FR-CFG-006) evaluated when the key is saved, e.g. QR_ORDER_REQUIRES_TABLES. Results are logged in cfg.dependency_check.';
comment on column cfg.setting_definition.sensitivity is 'NORMAL | FINANCIAL | SECURITY. FINANCIAL and SECURITY changes are applied on devices only at safe points (new order / new check) and always audited with before/after.';
comment on column cfg.setting_definition.is_offline_relevant is 'TRUE ⇒ included in the device and edge-agent config snapshot (FR-SYN-001, FR-SYN-010).';
comment on column cfg.setting_definition.effective_timing is 'IMMEDIATE | NEXT_BUSINESS_DAY (applied from the next business-day open of the branch) | SCHEDULED (effective_from required).';
create trigger trg_setting_definition_touch before update on cfg.setting_definition for each row execute function core.touch_updated_at();

-- ---------------------------------------------------------------------------
-- Platform- and plan-level values (platform data, written by the platform console)
-- ---------------------------------------------------------------------------
create table cfg.platform_setting_value (
  id                            uuid        not null,
  setting_key                   text        not null,
  level                         text        not null check (level in ('PLATFORM','PLAN')),
  plan_version_id               uuid,
  revision_no                   integer     not null check (revision_no >= 1),
  change_kind                   text        not null default 'SET' check (change_kind in ('SET','CLEAR','ROLLBACK')),
  value                         jsonb,
  is_locked                     boolean     not null default false,
  effective_from                timestamptz not null default now(),
  reason                        text        not null check (length(trim(reason)) > 0),
  changed_by_platform_user_id   uuid        not null,
  created_at                    timestamptz not null default now(),
  constraint pk_platform_setting_value primary key (id),
  constraint fk_platform_setting_value_definition foreign key (setting_key) references cfg.setting_definition (key),
  constraint fk_platform_setting_value_plan_version foreign key (plan_version_id) references plt.plan_version (id),
  constraint fk_platform_setting_value_changed_by foreign key (changed_by_platform_user_id) references plt.platform_user (id),
  constraint chk_platform_setting_value_scope check ((level = 'PLAN') = (plan_version_id is not null)),
  constraint chk_platform_setting_value_clear check ((change_kind = 'CLEAR') = (value is null)),
  constraint chk_platform_setting_value_lock check (not (change_kind = 'CLEAR' and is_locked))
);
comment on table cfg.platform_setting_value is '[FR-CFG-001, FR-CFG-002, FR-CFG-007, ADR-013] PLATFORM-GLOBAL: append-only revisions of platform-level overrides of a default (incl. compliance locks) and plan-level values (plan defaults per plt.plan_version). Platform data shared by all tenants; written only by app_platform, audited in aud.platform_audit_entry. The current value per (key, level, plan version) is the latest revision whose effective_from ≤ now(); CLEAR removes the override.';
comment on column cfg.platform_setting_value.is_locked is 'Compliance lock: no tenant level may override the key (FR-CFG-002 "Platform can lock keys for compliance").';
create unique index uq_platform_setting_value_revision on cfg.platform_setting_value
  (setting_key, level, coalesce(plan_version_id, '00000000-0000-0000-0000-000000000000'::uuid), revision_no);
create trigger trg_platform_setting_value_append_only before update or delete on cfg.platform_setting_value
  for each row execute function core.forbid_update_delete();

-- ---------------------------------------------------------------------------
-- Config version per tenant (cursor for device / agent config deltas, FR-SYN-010)
-- ---------------------------------------------------------------------------
create table cfg.config_version (
  tenant_id         uuid        not null,
  current_version   bigint      not null default 0 check (current_version >= 0),
  updated_at        timestamptz not null default now(),
  constraint pk_config_version primary key (tenant_id),
  constraint fk_config_version_tenant foreign key (tenant_id) references plt.tenant (id)
);
comment on table cfg.config_version is '[FR-CFG-007, FR-SYN-010, BR-SYN-015] Monotonic configuration version of a tenant. Every configuration change (setting value, document template, template application, enablement drain completion) increments it in the same transaction (UPDATE … RETURNING under the row lock) and stamps the new number on the changed rows; the outbox event config.settings.changed (name fixed in D-04) carries it. Devices and the edge agent keep it as their CONFIG cursor (syn.sync_cursor) and pull the delta of rows with a higher number.';
create trigger trg_config_version_touch before update on cfg.config_version for each row execute function core.touch_updated_at();
alter table cfg.config_version enable row level security;
alter table cfg.config_version force row level security;
create policy tenant_isolation on cfg.config_version
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Tenant setting values: append-only revisions per (key, level, scope)
-- ---------------------------------------------------------------------------
create table cfg.setting_value (
  id                            uuid        not null,
  tenant_id                     uuid        not null,
  setting_key                   text        not null,
  level                         text        not null check (level in ('TENANT','BRAND','BRANCH','CHANNEL','DEVICE')),
  brand_id                      uuid,
  branch_id                     uuid,
  channel                       core.channel,
  device_id                     uuid,
  revision_no                   integer     not null check (revision_no >= 1),
  change_kind                   text        not null default 'SET'
                                check (change_kind in ('SET','CLEAR','ROLLBACK','TEMPLATE_APPLY')),
  value                         jsonb,
  is_locked                     boolean     not null default false,
  effective_from                timestamptz not null default now(),
  config_version_no             bigint      not null check (config_version_no >= 1),
  rolled_back_to_revision_id    uuid,
  template_application_id       uuid,
  reason                        text,
  changed_by_user_id            uuid,
  changed_by_platform_user_id   uuid,
  support_grant_id              uuid,
  created_at                    timestamptz not null default now(),
  constraint pk_setting_value primary key (id),
  constraint uq_setting_value_tenant_id unique (tenant_id, id),
  constraint fk_setting_value_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_setting_value_definition foreign key (setting_key) references cfg.setting_definition (key),
  constraint fk_setting_value_brand foreign key (tenant_id, brand_id) references org.brand (tenant_id, id),
  constraint fk_setting_value_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_setting_value_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id),
  constraint fk_setting_value_rollback foreign key (tenant_id, rolled_back_to_revision_id) references cfg.setting_value (tenant_id, id),
  constraint fk_setting_value_changed_by foreign key (tenant_id, changed_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_setting_value_changed_by_platform foreign key (changed_by_platform_user_id) references plt.platform_user (id),
  constraint fk_setting_value_support_grant foreign key (tenant_id, support_grant_id) references plt.support_access_grant (tenant_id, id),
  constraint chk_setting_value_scope check (
    (level = 'TENANT'  and brand_id is null     and branch_id is null     and channel is null     and device_id is null) or
    (level = 'BRAND'   and brand_id is not null and branch_id is null     and channel is null     and device_id is null) or
    (level = 'BRANCH'  and brand_id is null     and branch_id is not null and channel is null     and device_id is null) or
    (level = 'CHANNEL' and brand_id is null     and branch_id is not null and channel is not null and device_id is null) or
    (level = 'DEVICE'  and brand_id is null     and branch_id is not null and channel is null     and device_id is not null)),
  constraint chk_setting_value_clear check ((change_kind = 'CLEAR') = (value is null)),
  constraint chk_setting_value_lock check (not (change_kind = 'CLEAR' and is_locked)),
  constraint chk_setting_value_rollback check ((change_kind = 'ROLLBACK') = (rolled_back_to_revision_id is not null)),
  constraint chk_setting_value_actor check (changed_by_user_id is not null or changed_by_platform_user_id is not null),
  constraint chk_setting_value_support check (changed_by_platform_user_id is null or support_grant_id is not null)
);
comment on table cfg.setting_value is '[FR-CFG-001, FR-CFG-002, FR-CFG-004, FR-CFG-005, FR-CFG-007, FR-CFG-008, BR-CFG-002, BR-CFG-003, BR-CFG-008, ADR-013] Append-only revisions of a tenant''s setting values at TENANT, BRAND, BRANCH, CHANNEL (per branch) or DEVICE level. The value of a (key, level, scope) is its latest revision with effective_from ≤ now(); CLEAR removes the override, ROLLBACK restores an earlier value as a new revision (FR-CFG-007 AC-3). Resolution walks platform → plan → tenant → brand → branch → channel → device and stops at a locked value (BR-CFG-002). Before/after values are also written to aud.audit_entry in the same transaction (BR-CFG-008).';
comment on column cfg.setting_value.channel is 'CHANNEL level: the channel within branch_id (channel settings are per branch, e.g. ordering.acceptance_mode for QR in branch B, FR-CFG-001 AC-1).';
comment on column cfg.setting_value.device_id is 'DEVICE level: device of branch_id (composite FK keeps device and branch consistent).';
comment on column cfg.setting_value.value is 'Typed JSON value, validated against setting_definition.value_schema; NULL only for CLEAR. MONEY = integer poisha; ROLE_MAP = {"<role code>": number | null (unlimited)}.';
comment on column cfg.setting_value.is_locked is 'Locks the key for all lower levels (FR-CFG-002); allowed only at the definition''s lockable_levels and with config.setting.lock.';
comment on column cfg.setting_value.effective_from is 'Scheduled activation (FR-CFG-007 AC-1); default now(). Scheduled revisions are shipped to devices with the delta and resolved by time on the device (same pure resolver as the server).';
comment on column cfg.setting_value.config_version_no is 'cfg.config_version.current_version after this change; devices pull revisions above their cursor.';
comment on column cfg.setting_value.template_application_id is 'Set when written by applying a business template (cfg.template_application). The FK is DEFERRABLE INITIALLY DEFERRED so the application row, whose result lists what was applied, may be inserted after its values in the same transaction.';
comment on column cfg.setting_value.changed_by_platform_user_id is 'Platform support writing under an approved READ_WRITE grant (support_grant_id required, FR-PLT-011).';
create unique index uq_setting_value_revision on cfg.setting_value (
  tenant_id, setting_key, level,
  coalesce(brand_id, '00000000-0000-0000-0000-000000000000'::uuid),
  coalesce(branch_id, '00000000-0000-0000-0000-000000000000'::uuid),
  coalesce(channel, ''),
  coalesce(device_id, '00000000-0000-0000-0000-000000000000'::uuid),
  revision_no);
create index ix_setting_value_config_version on cfg.setting_value (tenant_id, config_version_no);
create index ix_setting_value_branch on cfg.setting_value (tenant_id, branch_id, setting_key) where branch_id is not null;
create trigger trg_setting_value_append_only before update or delete on cfg.setting_value
  for each row execute function core.forbid_update_delete();
alter table cfg.setting_value enable row level security;
alter table cfg.setting_value force row level security;
create policy tenant_isolation on cfg.setting_value
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Enablement draining (FR-CFG-014, BR-CFG-014, BR-PLT-009)
-- ---------------------------------------------------------------------------
create table cfg.drain_operation (
  id                       uuid        not null,
  tenant_id                uuid        not null,
  branch_id                uuid,
  setting_key              text        not null,
  cause                    text        not null check (cause in ('ADMIN_DISABLED','ENTITLEMENT_EXPIRED','TENANT_SUSPENDED')),
  status                   text        not null default 'DRAINING' check (status in ('DRAINING','DISABLED','CANCELLED')),
  completion               text        check (completion in ('AUTO_EMPTY','ADMIN_CONFIRMED','REENABLED')),
  in_flight_at_start       jsonb       not null default '{}'::jsonb check (jsonb_typeof(in_flight_at_start) = 'object'),
  in_flight_remaining      jsonb       not null default '{}'::jsonb check (jsonb_typeof(in_flight_remaining) = 'object'),
  started_at               timestamptz not null default now(),
  started_by_user_id       uuid,
  ended_at                 timestamptz,
  ended_by_user_id         uuid,
  config_version_no        bigint      not null check (config_version_no >= 1),
  version                  integer     not null default 1,
  created_at               timestamptz not null default now(),
  updated_at               timestamptz not null default now(),
  constraint pk_drain_operation primary key (id),
  constraint uq_drain_operation_tenant_id unique (tenant_id, id),
  constraint fk_drain_operation_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_drain_operation_definition foreign key (setting_key) references cfg.setting_definition (key),
  constraint fk_drain_operation_started_by foreign key (tenant_id, started_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_drain_operation_ended_by foreign key (tenant_id, ended_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_drain_operation_key check (setting_key ~ '^(channel|module|fulfillment)\.[a-z0-9_]+\.enabled$'),
  constraint chk_drain_operation_started_by check (cause <> 'ADMIN_DISABLED' or started_by_user_id is not null),
  constraint chk_drain_operation_end check (
    (status = 'DRAINING' and ended_at is null and completion is null)
    or (status = 'DISABLED' and ended_at is not null and completion in ('AUTO_EMPTY','ADMIN_CONFIRMED'))
    or (status = 'CANCELLED' and ended_at is not null and completion = 'REENABLED'))
);
comment on table cfg.drain_operation is '[FR-CFG-014, BR-CFG-014, FR-PLT-007, BR-PLT-009] Disabling a channel, module or fulfillment type (its *.enabled key set to false at branch or tenant level) starts a drain: new intake is rejected at once (CHANNEL_DISABLED / MODULE_NOT_ENABLED), in-flight orders, sessions and payments finish their lifecycle. DRAINING → DISABLED when nothing remains (AUTO_EMPTY) or an admin confirms (ADMIN_CONFIRMED), audited; re-enabling cancels it. Subscription expiry starts drains at the next business-day close (cause ENTITLEMENT_EXPIRED, system actor).';
comment on column cfg.drain_operation.branch_id is 'Branch being drained; NULL = tenant-wide disable.';
comment on column cfg.drain_operation.in_flight_at_start is 'Drain report counts when the drain started, e.g. {"orders": 3, "sessions": 2, "pending_payments": 0} (ADR-013 §7 drain report).';
create unique index uq_drain_operation_active on cfg.drain_operation
  (tenant_id, coalesce(branch_id, '00000000-0000-0000-0000-000000000000'::uuid), setting_key) where status = 'DRAINING';
create trigger trg_drain_operation_touch before update on cfg.drain_operation for each row execute function core.touch_updated_at();
alter table cfg.drain_operation enable row level security;
alter table cfg.drain_operation force row level security;
create policy tenant_isolation on cfg.drain_operation
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Dependency-check log (FR-CFG-006 AC-2) — also the go-live checklist evaluation (FR-PLT-016)
-- ---------------------------------------------------------------------------
create table cfg.dependency_check (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  branch_id               uuid,
  trigger_kind            text        not null check (trigger_kind in
                            ('SETTING_SAVE','CATALOG_PUBLISH','BRANCH_PUBLISH','TEMPLATE_APPLY','GO_LIVE_CHECKLIST','PERIODIC')),
  setting_key             text,
  proposed_value          jsonb,
  result                  text        not null check (result in ('PASS','FAIL')),
  items                   jsonb       not null check (jsonb_typeof(items) = 'array'),
  rules_version           text        not null,
  evaluated_at            timestamptz not null default now(),
  evaluated_by_user_id    uuid,
  created_at              timestamptz not null default now(),
  constraint pk_dependency_check primary key (id),
  constraint uq_dependency_check_tenant_id unique (tenant_id, id),
  constraint fk_dependency_check_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_dependency_check_definition foreign key (setting_key) references cfg.setting_definition (key),
  constraint fk_dependency_check_user foreign key (tenant_id, evaluated_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_dependency_check_setting check (trigger_kind <> 'SETTING_SAVE' or setting_key is not null),
  constraint chk_dependency_check_go_live check (trigger_kind <> 'GO_LIVE_CHECKLIST' or branch_id is not null)
);
comment on table cfg.dependency_check is '[FR-CFG-006, BR-CFG-007, FR-PLT-012, FR-PLT-016, BR-PLT-014] Append-only log of dependency validations: on save of a setting with dependency rules, on catalog/branch publish, on template application, and of the go-live checklist (GO_LIVE_CHECKLIST, nine items). ORG''s go-live command switches org.branch.operating_mode only after a PASS row for that branch in the same transaction; CFG stores no mode itself.';
comment on column cfg.dependency_check.items is 'One element per rule or checklist item: {"code": "QR_ORDER_REQUIRES_TABLES" | "GO_LIVE_5_PRINTERS_TESTED", "status": "PASS|FAIL|WARN", "message": {"en","bn"}, "fix_link": "/admin/…", "evidence": {…}}. FAIL items name what is missing (DEPENDENCY_MISSING: tables).';
comment on column cfg.dependency_check.rules_version is 'Version of the code-defined rule set (packages/domain/config) that produced the result.';
create index ix_dependency_check_branch on cfg.dependency_check (tenant_id, branch_id, trigger_kind, evaluated_at desc);
create trigger trg_dependency_check_append_only before update or delete on cfg.dependency_check
  for each row execute function core.forbid_update_delete();
alter table cfg.dependency_check enable row level security;
alter table cfg.dependency_check force row level security;
create policy tenant_isolation on cfg.dependency_check
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Business templates (FR-CFG-010, FR-PLT-012)
-- ---------------------------------------------------------------------------
create table cfg.business_template (
  id             uuid        not null,
  code           text        not null check (code ~ '^[A-Z][A-Z0-9_]{1,31}$'),
  version_no     integer     not null check (version_no >= 1),
  status         text        not null default 'DRAFT' check (status in ('DRAFT','PUBLISHED','RETIRED')),
  name           core.i18n_text not null,
  release        text        not null,
  content        jsonb       not null check (jsonb_typeof(content) = 'object'),
  published_at   timestamptz,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  constraint pk_business_template primary key (id),
  constraint uq_business_template_version unique (code, version_no),
  constraint chk_business_template_published check (status = 'DRAFT' or published_at is not null)
);
comment on table cfg.business_template is '[FR-CFG-010, FR-PLT-012, BR-CFG-010, ADR-013 §8] PLATFORM-GLOBAL: platform-defined preset bundles per business type (CASUAL_DINING pilot; QSR, CAFE, CLOUD_KITCHEN later; FINE_DINING R3), versioned and shared by all tenants. Content: setting values, role template codes, sample stations and categories, document template defaults, reason codes. Applying one is a starting point, not a live link.';
comment on column cfg.business_template.content is '{"settings": [{"key", "level": "TENANT", "value"}], "role_templates": ["OWNER", …], "sample_station_types": [{"code", "name"}], "sample_categories": [{"en","bn"}], "document_templates": [{"kind", "paper_width_mm", "language_mode"}], "reason_codes": [{"action_type", "code", "label", "requires_note"}]}. Keys must exist in cfg.setting_definition (service-checked).';
create unique index uq_business_template_published on cfg.business_template (code) where status = 'PUBLISHED';
create trigger trg_business_template_touch before update on cfg.business_template for each row execute function core.touch_updated_at();

create table cfg.template_application (
  id                            uuid        not null,
  tenant_id                     uuid        not null,
  business_template_id          uuid        not null,
  level                         text        not null default 'TENANT' check (level in ('TENANT','BRAND')),
  brand_id                      uuid,
  is_overwrite                  boolean     not null default false,
  result                        jsonb       not null check (jsonb_typeof(result) = 'object'),
  config_version_no             bigint      not null check (config_version_no >= 1),
  applied_at                    timestamptz not null default now(),
  applied_by_user_id            uuid,
  applied_by_platform_user_id   uuid,
  support_grant_id              uuid,
  constraint pk_template_application primary key (id),
  constraint uq_template_application_tenant_id unique (tenant_id, id),
  constraint fk_template_application_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_template_application_template foreign key (business_template_id) references cfg.business_template (id),
  constraint fk_template_application_brand foreign key (tenant_id, brand_id) references org.brand (tenant_id, id),
  constraint fk_template_application_user foreign key (tenant_id, applied_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_template_application_platform_user foreign key (applied_by_platform_user_id) references plt.platform_user (id),
  constraint fk_template_application_support_grant foreign key (tenant_id, support_grant_id) references plt.support_access_grant (tenant_id, id),
  constraint chk_template_application_level check ((level = 'BRAND') = (brand_id is not null)),
  constraint chk_template_application_actor check (applied_by_user_id is not null or applied_by_platform_user_id is not null)
);
comment on table cfg.template_application is '[FR-CFG-010, BR-CFG-010, FR-PLT-012] Append-only record of applying a business template to a tenant (or brand): existing values are kept unless is_overwrite; non-entitled parts are skipped and reported (FR-CFG-010 AC-2). Platform support may apply templates during onboarding under a grant.';
comment on column cfg.template_application.result is 'Report: {"applied": [keys/items], "kept_existing": […], "skipped_not_entitled": […], "roles_created": […]}.';
create trigger trg_template_application_append_only before update or delete on cfg.template_application
  for each row execute function core.forbid_update_delete();
alter table cfg.template_application enable row level security;
alter table cfg.template_application force row level security;
create policy tenant_isolation on cfg.template_application
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

alter table cfg.setting_value add constraint fk_setting_value_template_application
  foreign key (tenant_id, template_application_id) references cfg.template_application (tenant_id, id) deferrable initially deferred;

-- ---------------------------------------------------------------------------
-- Document templates: receipt, pre-bill, VAT invoice, KOT, reports, token (FR-CFG-009)
-- ---------------------------------------------------------------------------
create table cfg.document_template (
  id                  uuid        not null,
  tenant_id           uuid        not null,
  branch_id           uuid,
  kind                text        not null check (kind in
                        ('RECEIPT','PRE_BILL','VAT_INVOICE','CREDIT_NOTE','KOT','CHANGE_KOT','X_REPORT','Z_REPORT','TOKEN','TEST')),
  paper_width_mm      smallint    not null default 80 check (paper_width_mm in (58, 80)),
  language_mode       text        not null default 'BILINGUAL' check (language_mode in ('EN','BN','BILINGUAL')),
  header_text         core.i18n_text,
  footer_text         core.i18n_text,
  logo_url            text,
  options             jsonb       not null default '{}'::jsonb check (jsonb_typeof(options) = 'object'),
  locked_fields       text[]      not null default '{}'::text[],
  layout_version      text        not null,
  is_active           boolean     not null default true,
  config_version_no   bigint      not null check (config_version_no >= 1),
  archived_at         timestamptz,
  updated_by_user_id  uuid,
  version             integer     not null default 1,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  constraint pk_document_template primary key (id),
  constraint uq_document_template_tenant_id unique (tenant_id, id),
  constraint fk_document_template_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_document_template_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_document_template_user foreign key (tenant_id, updated_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_document_template_vat_locked check (
    kind <> 'VAT_INVOICE' or locked_fields @> array['seller_bin','invoice_number','issued_at','vat_amount','total']::text[])
);
comment on table cfg.document_template is '[FR-CFG-009, BR-CFG-009, FR-BIL-005, FR-INT-001, FR-PLT-016] Editable parts of a printed document per tenant (branch_id NULL) or branch: header/footer text (EN/BN), logo, option toggles, paper width and language. The layout itself is code (layout_version, rendered by the edge agent, Bangla as raster). Mandatory legal fields of the VAT invoice (Mushak 6.3, [Verify] G-TAX) are listed in locked_fields and cannot be removed (FR-CFG-009 AC-2). Training receipts get the TRAINING marker from the renderer, not from the template.';
comment on column cfg.document_template.options is 'Field toggles, e.g. {"show_table": true, "show_waiter": true, "show_qr_feedback": false, "show_customer_name": true}; toggles for locked fields are ignored.';
comment on column cfg.document_template.locked_fields is 'Fields that must always print. The VAT_INVOICE CHECK guarantees the minimum set; the full legal list is fixed at G-TAX ([Verify]).';
create unique index uq_document_template_active on cfg.document_template
  (tenant_id, coalesce(branch_id, '00000000-0000-0000-0000-000000000000'::uuid), kind) where is_active and archived_at is null;
create trigger trg_document_template_touch before update on cfg.document_template for each row execute function core.touch_updated_at();
alter table cfg.document_template enable row level security;
alter table cfg.document_template force row level security;
create policy tenant_isolation on cfg.document_template
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Grants (platform catalogs read-only for tenants; revisions append-only)
-- ---------------------------------------------------------------------------
grant usage on schema cfg to app_runtime, app_platform, app_readonly;
grant select on all tables in schema cfg to app_runtime, app_readonly;
grant insert on cfg.setting_value, cfg.dependency_check, cfg.template_application to app_runtime;   -- append-only
grant insert, update on cfg.config_version, cfg.drain_operation, cfg.document_template to app_runtime;
-- cfg.setting_definition, cfg.platform_setting_value, cfg.business_template: written only by app_platform (migrations / platform console).
grant all on all tables in schema cfg to app_platform;
