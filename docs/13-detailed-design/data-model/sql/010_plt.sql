-- =============================================================================
-- 010_plt.sql — PLT Platform & subscription (schema plt)
-- Phase 2 / D-02 · Conventions: ../../design-conventions.md · Doc: ../plt.md
-- Owns: tenant registry, plan catalog, subscriptions, entitlements, usage counters,
--       support access grants, platform users (separate realm, BR-IAM-016).
-- Loads after 000; FKs to org/iam users are added in 030_iam.sql (load order).
-- =============================================================================

create schema if not exists plt;
comment on schema plt is 'PLT Platform & subscription: tenants, plans, subscriptions, entitlements, support access, platform users. [FR-PLT-001..007, FR-PLT-011, FR-IAM-012]';

-- ---------------------------------------------------------------------------
-- Tenant registry (root of tenancy). id IS the tenant id used everywhere.
-- ---------------------------------------------------------------------------
create table plt.tenant (
  id                         uuid        not null,
  slug                       text        not null,
  legal_name                 text        not null check (length(trim(legal_name)) > 0),
  trade_name                 text        not null check (length(trim(trade_name)) > 0),
  country_code               char(2)     not null default 'BD' check (country_code ~ '^[A-Z]{2}$'),
  currency                   core.currency_code not null default 'BDT',
  time_zone                  text        not null default 'Asia/Dhaka',
  default_locale             text        not null default 'bn' check (default_locale in ('en','bn')),
  vat_bin                    text,
  status                     text        not null default 'ACTIVE'
                             check (status in ('TRIAL','ACTIVE','SUSPENDED','OFFBOARDING','OFFBOARDED')),
  status_before_suspension   text        check (status_before_suspension in ('TRIAL','ACTIVE')),
  suspended_at               timestamptz,
  suspension_reason          text,
  slug_locked_at             timestamptz,
  version                    integer     not null default 1,
  created_at                 timestamptz not null default now(),
  updated_at                 timestamptz not null default now(),
  constraint pk_tenant primary key (id),
  constraint uq_tenant_slug unique (slug),
  constraint chk_tenant_slug check (slug ~ '^[a-z0-9][a-z0-9-]{1,30}[a-z0-9]$'),
  constraint chk_tenant_suspension check (
    (status = 'SUSPENDED') = (suspended_at is not null)
    and (status <> 'SUSPENDED' or (suspension_reason is not null and length(trim(suspension_reason)) > 0
                                   and status_before_suspension is not null)))
);
comment on table plt.tenant is '[FR-PLT-001, FR-PLT-002, BR-PLT-001, BR-PLT-002, BR-PLT-003] PLATFORM-GLOBAL: the tenant registry is the root of tenancy, so it has no tenant_id column (id IS the tenant id). It still has RLS (policy tenant_self: a runtime session sees only its own tenant row); create/suspend/reactivate run as app_platform from the platform console. Tenant lookup by slug before a tenant context exists goes through plt.resolve_tenant_by_slug().';
comment on column plt.tenant.slug is 'Subdomain/tenant code used for tenant resolution at login (FR-IAM-001). Unique; immutable once slug_locked_at is set (BR-PLT-002, trigger plt.guard_tenant_slug). Reserved words (www, api, admin, edge, …) are rejected by the service.';
comment on column plt.tenant.vat_bin is 'Optional tenant-level VAT BIN (FR-PLT-001). The BIN printed on invoices comes from org.legal_entity / org.branch (FR-ORG-002); format rules [Verify] G-TAX.';
comment on column plt.tenant.status is 'TRIAL | ACTIVE | SUSPENDED (restricted mode, FR-PLT-002) | OFFBOARDING | OFFBOARDED (reserved, FR-PLT-014 R3). Subscription expiry restricted mode is derived from plt.subscription, not stored here.';
comment on column plt.tenant.status_before_suspension is 'State restored by reactivation (FR-PLT-002 "Reactivate restores the previous state").';
comment on column plt.tenant.slug_locked_at is 'Set when the first branch goes LIVE (FR-PLT-016); after that the slug cannot change (BR-PLT-002).';
create trigger trg_tenant_touch before update on plt.tenant for each row execute function core.touch_updated_at();

create or replace function plt.guard_tenant_slug() returns trigger
  language plpgsql
as $$
begin
  if old.slug_locked_at is not null and (new.slug is distinct from old.slug or new.slug_locked_at is null) then
    raise exception 'SLUG_IMMUTABLE: tenant slug cannot change after go-live' using errcode = 'P0001';
  end if;
  return new;
end $$;
comment on function plt.guard_tenant_slug() is 'BEFORE UPDATE trigger on plt.tenant: the slug is immutable once locked (BR-PLT-002).';
create trigger trg_tenant_guard_slug before update on plt.tenant for each row execute function plt.guard_tenant_slug();

alter table plt.tenant enable row level security;
alter table plt.tenant force row level security;
create policy tenant_self on plt.tenant
  using (id = core.current_tenant())
  with check (id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Feature catalog (modules, channels, limit keys) — code-defined, seeded by migrations
-- ---------------------------------------------------------------------------
create table plt.feature (
  id                       uuid        not null,
  code                     text        not null,
  kind                     text        not null check (kind in ('MODULE','CHANNEL','LIMIT')),
  name                     core.i18n_text not null,
  description              text,
  available_when_expired   boolean     not null default false,
  deprecated_at            timestamptz,
  created_at               timestamptz not null default now(),
  constraint pk_feature primary key (id),
  constraint uq_feature_code unique (code),
  constraint chk_feature_code check (code ~ '^[a-z][a-z0-9_]*(\.[a-z0-9_]+)*$')
);
comment on table plt.feature is '[FR-PLT-003, FR-PLT-005, FR-PLT-006] PLATFORM-GLOBAL: code-defined catalog of entitlement keys shared by all tenants (modules e.g. kds, channels e.g. channel.qr, limits e.g. limit.branches, limit.devices.pos, limit.users). Seeded by migrations; module dependency rules live in CFG (FR-CFG-006).';
comment on column plt.feature.available_when_expired is 'TRUE for the read-only modules that stay available when the subscription is EXPIRED or the tenant SUSPENDED (reports, exports; FR-PLT-005, FR-PLT-007).';

-- ---------------------------------------------------------------------------
-- Plans (versioned, BR-PLT-005)
-- ---------------------------------------------------------------------------
create table plt.plan (
  id           uuid        not null,
  code         text        not null check (code ~ '^[A-Z][A-Z0-9_]{1,31}$'),
  name         core.i18n_text not null,
  description  text,
  archived_at  timestamptz,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  constraint pk_plan primary key (id),
  constraint uq_plan_code unique (code)
);
comment on table plt.plan is '[FR-PLT-003] PLATFORM-GLOBAL: the package catalog is defined by the platform and shared by all tenants. Content (features, limits, price) lives in plt.plan_version.';
create trigger trg_plan_touch before update on plt.plan for each row execute function core.touch_updated_at();

create table plt.plan_version (
  id                    uuid        not null,
  plan_id               uuid        not null,
  version_no            integer     not null check (version_no >= 1),
  status                text        not null default 'DRAFT' check (status in ('DRAFT','PUBLISHED','RETIRED')),
  trial_days            integer     not null default 0 check (trial_days between 0 and 90),
  currency              core.currency_code not null default 'BDT',
  monthly_price_minor   bigint      check (monthly_price_minor >= 0),
  annual_price_minor    bigint      check (annual_price_minor >= 0),
  published_at          timestamptz,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  constraint pk_plan_version primary key (id),
  constraint uq_plan_version_no unique (plan_id, version_no),
  constraint fk_plan_version_plan foreign key (plan_id) references plt.plan (id),
  constraint chk_plan_version_published check (status = 'DRAFT' or published_at is not null)
);
comment on table plt.plan_version is '[FR-PLT-003, BR-PLT-005] PLATFORM-GLOBAL: immutable versions of a platform plan, shared by all tenants. Editing a published plan creates a new version; subscriptions keep their version until migrated. RETIRED = no longer sold, still valid for existing subscriptions.';
comment on column plt.plan_version.monthly_price_minor is 'List price, informational in R1 (platform billing is R2, FR-PLT-009). Billing basis per branch/terminal is [Open Q-168].';
create unique index uq_plan_version_one_published on plt.plan_version (plan_id) where status = 'PUBLISHED';
create trigger trg_plan_version_touch before update on plt.plan_version for each row execute function core.touch_updated_at();

create table plt.plan_version_feature (
  plan_version_id  uuid    not null,
  feature_code     text    not null,
  limit_value      integer check (limit_value >= 0),
  constraint pk_plan_version_feature primary key (plan_version_id, feature_code),
  constraint fk_plan_version_feature_version foreign key (plan_version_id) references plt.plan_version (id),
  constraint fk_plan_version_feature_feature foreign key (feature_code) references plt.feature (code)
);
comment on table plt.plan_version_feature is '[FR-PLT-003, FR-PLT-005] PLATFORM-GLOBAL: modules, channels and limits included in a plan version (platform catalog data, no tenant data).';
comment on column plt.plan_version_feature.limit_value is 'For LIMIT features: the maximum count (NULL = unlimited). NULL for MODULE/CHANNEL features (presence = included).';

-- ---------------------------------------------------------------------------
-- Subscription (one live subscription per tenant)
-- ---------------------------------------------------------------------------
create table plt.subscription (
  id                       uuid        not null,
  tenant_id                uuid        not null,
  plan_version_id          uuid        not null,
  term                     text        not null check (term in ('MONTHLY','ANNUAL')),
  status                   text        not null check (status in ('TRIAL','ACTIVE','PAST_DUE','GRACE','EXPIRED','CANCELLED')),
  billing_basis            text        check (billing_basis in ('FLAT','PER_BRANCH','PER_TERMINAL')),
  starts_at                timestamptz not null,
  trial_ends_at            timestamptz,
  current_period_ends_at   timestamptz not null,
  grace_ends_at            timestamptz,
  is_auto_renew            boolean     not null default true,
  cancelled_at             timestamptz,
  version                  integer     not null default 1,
  created_at               timestamptz not null default now(),
  updated_at               timestamptz not null default now(),
  constraint pk_subscription primary key (id),
  constraint uq_subscription_tenant_id unique (tenant_id, id),
  constraint fk_subscription_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_subscription_plan_version foreign key (plan_version_id) references plt.plan_version (id),
  constraint chk_subscription_period check (current_period_ends_at > starts_at),
  constraint chk_subscription_trial check (status <> 'TRIAL' or trial_ends_at is not null),
  constraint chk_subscription_grace check (status <> 'GRACE' or grace_ends_at is not null),
  constraint chk_subscription_cancelled check ((status = 'CANCELLED') = (cancelled_at is not null))
);
comment on table plt.subscription is '[FR-PLT-004, FR-PLT-007, BR-PLT-006, BR-PLT-009] A tenant''s subscription to a plan version. States TRIAL → ACTIVE → PAST_DUE → GRACE (platform.grace_days, default 7) → EXPIRED; CANCELLED. Written by the platform console (app_platform); tenants read it. Every state change recomputes entitlements (new plt.entitlement_snapshot) and emits the EntitlementsChanged event (name fixed in D-04).';
comment on column plt.subscription.billing_basis is 'FLAT | PER_BRANCH | PER_TERMINAL; NULL until Q-168 (pricing basis) is decided. Informational in R1.';
comment on column plt.subscription.grace_ends_at is 'End of grace; EXPIRED channel closure then waits for the next business-day close (BR-PLT-009), done by the CFG draining job.';
create unique index uq_subscription_live on plt.subscription (tenant_id) where status in ('TRIAL','ACTIVE','PAST_DUE','GRACE');
create trigger trg_subscription_touch before update on plt.subscription for each row execute function core.touch_updated_at();
alter table plt.subscription enable row level security;
alter table plt.subscription force row level security;
create policy tenant_isolation on plt.subscription
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Platform users (separate realm, BR-IAM-016). Defined before overrides/grants that reference them.
-- ---------------------------------------------------------------------------
create table plt.platform_user (
  id                   uuid        not null,
  email                text        not null check (email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  display_name         text        not null,
  role                 text        not null check (role in ('PLATFORM_SUPER_ADMIN','PLATFORM_SUPPORT','PLATFORM_FINANCE')),
  status               text        not null default 'INVITED' check (status in ('INVITED','ACTIVE','DEACTIVATED')),
  password_hash        text,
  mfa_enrolled_at      timestamptz,
  failed_login_count   integer     not null default 0 check (failed_login_count >= 0),
  locked_until         timestamptz,
  last_login_at        timestamptz,
  deactivated_at       timestamptz,
  version              integer     not null default 1,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  constraint pk_platform_user primary key (id),
  constraint chk_platform_user_password check (password_hash is null or password_hash like '$argon2id$%'),
  constraint chk_platform_user_active check (status <> 'ACTIVE' or (password_hash is not null and mfa_enrolled_at is not null)),
  constraint chk_platform_user_deactivated check ((status = 'DEACTIVATED') = (deactivated_at is not null))
);
comment on table plt.platform_user is '[FR-IAM-012, BR-IAM-016, BR-IAM-011, FR-PLT-011] PLATFORM-GLOBAL: platform staff (super admin, support, finance) belong to no tenant; they are a separate identity realm with their own login domain. No access for app_runtime/app_readonly. ACTIVE requires MFA enrolment (MFA mandatory for platform users from R1).';
comment on column plt.platform_user.password_hash is 'argon2id PHC string; never returned by any API. NULL until the invitation is accepted.';
create unique index uq_platform_user_email on plt.platform_user (lower(email));
create trigger trg_platform_user_touch before update on plt.platform_user for each row execute function core.touch_updated_at();

create table plt.platform_mfa_factor (
  id                  uuid        not null,
  platform_user_id    uuid        not null,
  kind                text        not null check (kind in ('TOTP','WEBAUTHN')),
  label               text,
  totp_secret_enc     bytea,
  webauthn_credential_id bytea,
  webauthn_public_key bytea,
  created_at          timestamptz not null default now(),
  last_used_at        timestamptz,
  revoked_at          timestamptz,
  constraint pk_platform_mfa_factor primary key (id),
  constraint fk_platform_mfa_factor_user foreign key (platform_user_id) references plt.platform_user (id),
  constraint chk_platform_mfa_factor_material check (
    (kind = 'TOTP' and totp_secret_enc is not null)
    or (kind = 'WEBAUTHN' and webauthn_credential_id is not null and webauthn_public_key is not null))
);
comment on table plt.platform_mfa_factor is '[FR-IAM-012, BR-IAM-013] PLATFORM-GLOBAL: MFA factors of platform users (platform realm, no tenant). Tenant-user MFA (OWNER and ORG_ADMIN from R1, FR-IAM-009, CR-007) is iam.mfa_factor.';
comment on column plt.platform_mfa_factor.totp_secret_enc is 'TOTP seed encrypted with a KMS data key (envelope encryption); the plaintext seed is never stored.';

create table plt.platform_session (
  id                    uuid        not null,
  platform_user_id      uuid        not null,
  token_hash            bytea       not null,
  mfa_verified_at       timestamptz,
  created_at            timestamptz not null default now(),
  last_seen_at          timestamptz not null default now(),
  idle_expires_at       timestamptz not null,
  absolute_expires_at   timestamptz not null,
  revoked_at            timestamptz,
  revoke_reason         text,
  ip                    inet,
  user_agent            text,
  constraint pk_platform_session primary key (id),
  constraint uq_platform_session_token unique (token_hash),
  constraint fk_platform_session_user foreign key (platform_user_id) references plt.platform_user (id),
  constraint chk_platform_session_expiry check (absolute_expires_at > created_at and idle_expires_at <= absolute_expires_at)
);
comment on table plt.platform_session is '[FR-IAM-012, FR-IAM-008, BR-IAM-002] PLATFORM-GLOBAL: platform-console sessions of platform users (platform realm, no tenant). Only the SHA-256 of the opaque cookie token is stored.';
create index ix_platform_session_user on plt.platform_session (platform_user_id) where revoked_at is null;

-- ---------------------------------------------------------------------------
-- Entitlements (BR-PLT-007): plan version ∪ add-ons (R2) ∪ overrides, filtered by subscription state
-- ---------------------------------------------------------------------------
create table plt.entitlement_override (
  id                           uuid        not null,
  tenant_id                    uuid        not null,
  feature_code                 text        not null,
  is_enabled                   boolean,
  limit_delta                  integer,
  reason                       text        not null check (length(trim(reason)) > 0),
  starts_at                    timestamptz not null default now(),
  expires_at                   timestamptz,
  created_by_platform_user_id  uuid        not null,
  revoked_at                   timestamptz,
  revoked_by_platform_user_id  uuid,
  created_at                   timestamptz not null default now(),
  updated_at                   timestamptz not null default now(),
  constraint pk_entitlement_override primary key (id),
  constraint uq_entitlement_override_tenant_id unique (tenant_id, id),
  constraint fk_entitlement_override_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_entitlement_override_feature foreign key (feature_code) references plt.feature (code),
  constraint fk_entitlement_override_created_by foreign key (created_by_platform_user_id) references plt.platform_user (id),
  constraint fk_entitlement_override_revoked_by foreign key (revoked_by_platform_user_id) references plt.platform_user (id),
  constraint chk_entitlement_override_effect check (is_enabled is not null or limit_delta is not null),
  constraint chk_entitlement_override_window check (expires_at is null or expires_at > starts_at),
  constraint chk_entitlement_override_revoked check ((revoked_at is null) = (revoked_by_platform_user_id is null))
);
comment on table plt.entitlement_override is '[FR-PLT-005, BR-PLT-007] Platform-granted per-tenant override of one feature (enable/disable a module or channel, or add to a limit, e.g. "+2 devices until 2027-03-01"), with reason and optional expiry. Written by the platform console (app_platform), audited.';
create index ix_entitlement_override_active on plt.entitlement_override (tenant_id, feature_code) where revoked_at is null;
create trigger trg_entitlement_override_touch before update on plt.entitlement_override for each row execute function core.touch_updated_at();
alter table plt.entitlement_override enable row level security;
alter table plt.entitlement_override force row level security;
create policy tenant_isolation on plt.entitlement_override
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table plt.entitlement_snapshot (
  id                    uuid        not null,
  tenant_id             uuid        not null,
  snapshot_version      integer     not null check (snapshot_version >= 1),
  subscription_id       uuid,
  subscription_status   text        check (subscription_status in ('TRIAL','ACTIVE','PAST_DUE','GRACE','EXPIRED','CANCELLED')),
  features              jsonb       not null check (jsonb_typeof(features) = 'object'),
  valid_until           timestamptz,
  cause                 text        not null check (cause in ('TENANT_CREATED','SUBSCRIPTION_CHANGED','PLAN_MIGRATED','OVERRIDE_CHANGED','OVERRIDE_EXPIRED','TENANT_SUSPENDED','TENANT_REACTIVATED')),
  computed_at           timestamptz not null default now(),
  constraint pk_entitlement_snapshot primary key (id),
  constraint uq_entitlement_snapshot_tenant_id unique (tenant_id, id),
  constraint uq_entitlement_snapshot_version unique (tenant_id, snapshot_version),
  constraint fk_entitlement_snapshot_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_entitlement_snapshot_subscription foreign key (tenant_id, subscription_id) references plt.subscription (tenant_id, id)
);
comment on table plt.entitlement_snapshot is '[FR-PLT-005, BR-PLT-006, BR-PLT-007] Append-only, versioned resolution of a tenant''s effective entitlements. The current snapshot is the highest snapshot_version. Consumers (isEntitled/limit) read it through a cache invalidated by the EntitlementsChanged event (≤ 60 s, FR-PLT-005 AC-3).';
comment on column plt.entitlement_snapshot.features is 'Resolved map {"<feature_code>": {"enabled": bool, "limit": int|null}} after plan ∪ add-ons (R2) ∪ overrides and subscription-state filtering.';
comment on column plt.entitlement_snapshot.valid_until is 'Earliest override expiry or subscription boundary; the worker recomputes at that time.';
create trigger trg_entitlement_snapshot_append_only before update or delete on plt.entitlement_snapshot
  for each row execute function core.forbid_update_delete();
alter table plt.entitlement_snapshot enable row level security;
alter table plt.entitlement_snapshot force row level security;
create policy tenant_isolation on plt.entitlement_snapshot
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table plt.tenant_usage_counter (
  tenant_id      uuid        not null,
  feature_code   text        not null,
  used_count     integer     not null default 0 check (used_count >= 0),
  updated_at     timestamptz not null default now(),
  constraint pk_tenant_usage_counter primary key (tenant_id, feature_code),
  constraint fk_tenant_usage_counter_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_tenant_usage_counter_feature foreign key (feature_code) references plt.feature (code)
);
comment on table plt.tenant_usage_counter is '[FR-PLT-006, BR-PLT-008] Count of active (non-deactivated) branches, devices per role mode and users per tenant, one row per LIMIT feature. Creation commands lock the row (SELECT … FOR UPDATE) in the same transaction as the insert, so two requests for the last slot cannot both succeed (FR-PLT-006 AC-2).';
create trigger trg_tenant_usage_counter_touch before update on plt.tenant_usage_counter for each row execute function core.touch_updated_at();
alter table plt.tenant_usage_counter enable row level security;
alter table plt.tenant_usage_counter force row level security;
create policy tenant_isolation on plt.tenant_usage_counter
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Support access grants (FR-PLT-011, BR-PLT-012, BR-PLT-013)
-- ---------------------------------------------------------------------------
create table plt.support_access_grant (
  id                                uuid        not null,
  tenant_id                         uuid        not null,
  requested_by_platform_user_id     uuid        not null,
  access_level                      text        not null check (access_level in ('READ_ONLY','READ_WRITE')),
  branch_ids                        uuid[],
  reason                            text        not null check (length(trim(reason)) > 0),
  ticket_ref                        text        not null check (length(trim(ticket_ref)) > 0),
  requested_duration_minutes        integer     not null check (requested_duration_minutes between 1 and 1440),
  status                            text        not null default 'REQUESTED'
                                    check (status in ('REQUESTED','APPROVED','REJECTED','REVOKED','EXPIRED')),
  is_emergency                      boolean     not null default false,
  approved_by_user_id               uuid,
  emergency_approver_platform_user_id uuid,
  decided_at                        timestamptz,
  starts_at                         timestamptz,
  expires_at                        timestamptz,
  owner_notified_at                 timestamptz,
  revoked_at                        timestamptz,
  revoked_by_user_id                uuid,
  revoked_by_platform_user_id       uuid,
  version                           integer     not null default 1,
  created_at                        timestamptz not null default now(),
  updated_at                        timestamptz not null default now(),
  constraint pk_support_access_grant primary key (id),
  constraint uq_support_access_grant_tenant_id unique (tenant_id, id),
  constraint fk_support_access_grant_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_support_access_grant_requested_by foreign key (requested_by_platform_user_id) references plt.platform_user (id),
  constraint fk_support_access_grant_emergency_approver foreign key (emergency_approver_platform_user_id) references plt.platform_user (id),
  constraint fk_support_access_grant_revoked_by_platform foreign key (revoked_by_platform_user_id) references plt.platform_user (id),
  constraint chk_support_access_grant_window check (
    expires_at is null or (starts_at is not null and expires_at > starts_at and expires_at <= starts_at + interval '24 hours')),
  constraint chk_support_access_grant_approved check (
    status not in ('APPROVED','REVOKED','EXPIRED')
    or (starts_at is not null and expires_at is not null and decided_at is not null
        and (approved_by_user_id is not null or (is_emergency and emergency_approver_platform_user_id is not null)))),
  constraint chk_support_access_grant_emergency check (
    not is_emergency or emergency_approver_platform_user_id is distinct from requested_by_platform_user_id),
  constraint chk_support_access_grant_revoked check ((status = 'REVOKED') = (revoked_at is not null))
);
comment on table plt.support_access_grant is '[FR-PLT-011, BR-PLT-012, BR-PLT-013, FR-AUD-006] Tenant-approved, time-boxed (≤ 24 h) access of platform support to one tenant. Requested in the platform console; approved/rejected/revoked by the tenant OWNER or ORG_ADMIN (tenant.support_access.approve) or, in an emergency, by a second platform approver (owner notified immediately). Every request made under a grant carries supportGrantId and is audited.';
comment on column plt.support_access_grant.branch_ids is 'Branches in scope; NULL = all branches. ref org.branch (array, no FK); the service validates them against the tenant.';
comment on column plt.support_access_grant.approved_by_user_id is 'Tenant approver (OWNER/ORG_ADMIN); FK to iam.app_user added in 030_iam.sql.';
comment on column plt.support_access_grant.emergency_approver_platform_user_id is 'Second platform approver for an emergency grant (BR-PLT-013); must differ from the requester.';
comment on column plt.support_access_grant.expires_at is 'Grant ends here; the API rejects requests after it (FR-PLT-011 AC-3) and a job sets status EXPIRED.';
create index ix_support_access_grant_active on plt.support_access_grant (tenant_id, expires_at) where status = 'APPROVED';
create trigger trg_support_access_grant_touch before update on plt.support_access_grant for each row execute function core.touch_updated_at();
alter table plt.support_access_grant enable row level security;
alter table plt.support_access_grant force row level security;
create policy tenant_isolation on plt.support_access_grant
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Pre-tenant resolver (login by subdomain / tenant code). SECURITY DEFINER, owned by app_platform.
-- ---------------------------------------------------------------------------
create or replace function plt.resolve_tenant_by_slug(p_slug text)
  returns table (tenant_id uuid, status text)
  language sql stable security definer
  set search_path = pg_catalog, plt
as $$ select t.id, t.status from plt.tenant t where t.slug = lower(p_slug) $$;
comment on function plt.resolve_tenant_by_slug(text) is 'Resolves a tenant slug (admin subdomain or login tenant code, FR-IAM-001) to its id and status before any tenant context exists. Returns only these two columns. SECURITY DEFINER owned by app_platform (BYPASSRLS).';
alter function plt.resolve_tenant_by_slug(text) owner to app_platform;
revoke all on function plt.resolve_tenant_by_slug(text) from public;

-- ---------------------------------------------------------------------------
-- Grants (least privilege: tenants never write platform catalogs, subscriptions or overrides)
-- ---------------------------------------------------------------------------
grant usage on schema plt to app_runtime, app_platform, app_readonly;
grant select on plt.tenant, plt.feature, plt.plan, plt.plan_version, plt.plan_version_feature,
                plt.subscription, plt.entitlement_override, plt.entitlement_snapshot,
                plt.tenant_usage_counter, plt.support_access_grant to app_runtime, app_readonly;
-- Tenant profile edits (onboarding step 1): profile columns only; status, slug and suspension stay platform-only.
grant update (legal_name, trade_name, default_locale, vat_bin, time_zone, version) on plt.tenant to app_runtime;
-- Atomic limit checks (FR-PLT-006) run inside the tenant's own command transaction.
grant insert, update on plt.tenant_usage_counter to app_runtime;
-- Tenant decision on a support grant: approve / reject / revoke columns only.
grant update (status, approved_by_user_id, decided_at, starts_at, expires_at,
              revoked_at, revoked_by_user_id, version) on plt.support_access_grant to app_runtime;
-- Entitlement snapshots, subscriptions and overrides are written only by app_platform (a tenant session must not forge entitlements).
grant all on all tables in schema plt to app_platform;
grant execute on function plt.resolve_tenant_by_slug(text) to app_runtime;
-- plt.platform_user, plt.platform_mfa_factor, plt.platform_session: app_platform only.
