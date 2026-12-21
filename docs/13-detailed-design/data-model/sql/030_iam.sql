-- =============================================================================
-- 030_iam.sql — IAM + EMP Identity, access and staff (schema iam)
-- Phase 2 / D-02 · Conventions: ../../design-conventions.md · Doc: ../iam.md
-- Owns: tenant users, credentials (password, PIN, MFA factor and recovery codes, CR-007), staff profile and branch assignment,
--       permission catalog, role templates, tenant roles, scoped role assignments,
--       web and device sessions, PIN lockouts, action tokens, approvals (append-only).
-- Platform users live in plt (separate realm, BR-IAM-016).
-- At the end: deferred FKs from plt/org user columns to iam.app_user (load order).
-- =============================================================================

create schema if not exists iam;
comment on schema iam is 'IAM + EMP Identity, access and staff: tenant users, credentials, roles, scoped assignments, sessions, approvals. Anchor context: other contexts may FK to iam.app_user. [FR-IAM-001..008, FR-IAM-012, FR-IAM-013]';

-- ---------------------------------------------------------------------------
-- Users and credentials
-- ---------------------------------------------------------------------------
create table iam.app_user (
  id                    uuid        not null,
  tenant_id             uuid        not null,
  email                 text        check (email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  phone                 text        check (phone ~ '^\+[1-9][0-9]{6,14}$'),
  preferred_locale      text        check (preferred_locale in ('en','bn')),
  status                text        not null default 'ACTIVE' check (status in ('INVITED','ACTIVE','DEACTIVATED')),
  is_tenant_owner       boolean     not null default false,
  failed_login_count    integer     not null default 0 check (failed_login_count >= 0),
  locked_until          timestamptz,
  last_login_at         timestamptz,
  deactivated_at        timestamptz,
  deactivation_reason   text,
  version               integer     not null default 1,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  constraint pk_app_user primary key (id),
  constraint uq_app_user_tenant_id unique (tenant_id, id),
  constraint fk_app_user_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint chk_app_user_deactivated check ((status = 'DEACTIVATED') = (deactivated_at is not null)),
  constraint chk_app_user_owner_active check (not is_tenant_owner or status <> 'DEACTIVATED')
);
comment on table iam.app_user is '[FR-IAM-001, FR-IAM-007, FR-IAM-013, BR-PLT-001, BR-IAM-011, BR-IAM-012, BR-IAM-017] A tenant staff identity. Login identifier is email or phone (E.164), each unique within the tenant; PIN-only users have neither. Users are deactivated, never deleted, once referenced (BR-IAM-017); deactivation revokes all sessions. Exactly one OWNER per tenant (is_tenant_owner; ownership transfer needs the platform). Credentials live in separate tables so that app_readonly never sees secrets. Counted against limit.users (FR-PLT-006).';
comment on column iam.app_user.email is 'Login e-mail, unique per tenant (case-insensitive). The same e-mail may exist in other tenants (identities are per tenant, Q-167).';
comment on column iam.app_user.locked_until is 'Web-login lockout: 5 failures → 15 min with exponential backoff (FR-IAM-007). PIN lockouts are per device: iam.device_pin_lockout.';
comment on column iam.app_user.is_tenant_owner is 'TRUE for the single OWNER account (BR-PLT-001); at most one per tenant by index, at least one by the service.';
create unique index uq_app_user_email on iam.app_user (tenant_id, lower(email)) where email is not null;
create unique index uq_app_user_phone on iam.app_user (tenant_id, phone) where phone is not null;
create unique index uq_app_user_owner on iam.app_user (tenant_id) where is_tenant_owner;
create trigger trg_app_user_touch before update on iam.app_user for each row execute function core.touch_updated_at();
alter table iam.app_user enable row level security;
alter table iam.app_user force row level security;
create policy tenant_isolation on iam.app_user
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table iam.password_credential (
  tenant_id        uuid        not null,
  user_id          uuid        not null,
  password_hash    text        not null check (password_hash like '$argon2id$%'),
  changed_at       timestamptz not null default now(),
  must_change      boolean     not null default false,
  constraint pk_password_credential primary key (tenant_id, user_id),
  constraint fk_password_credential_user foreign key (tenant_id, user_id) references iam.app_user (tenant_id, id)
);
comment on table iam.password_credential is '[FR-IAM-001, FR-IAM-007, BR-IAM-011] Password verifier of a web user (argon2id PHC string). Length ≥ 10 and blocklist are checked by the service before hashing; no forced rotation (NIST-aligned). Not readable by app_readonly.';
alter table iam.password_credential enable row level security;
alter table iam.password_credential force row level security;
create policy tenant_isolation on iam.password_credential
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table iam.pin_credential (
  tenant_id        uuid        not null,
  user_id          uuid        not null,
  pin_hash         text        not null check (pin_hash like '$argon2id$%'),
  set_at           timestamptz not null default now(),
  set_by_user_id   uuid,
  must_change      boolean     not null default false,
  constraint pk_pin_credential primary key (tenant_id, user_id),
  constraint fk_pin_credential_user foreign key (tenant_id, user_id) references iam.app_user (tenant_id, id),
  constraint fk_pin_credential_set_by foreign key (tenant_id, set_by_user_id) references iam.app_user (tenant_id, id)
);
comment on table iam.pin_credential is '[FR-IAM-002, BR-IAM-003, BR-IAM-004, FR-SYN-001] Device PIN verifier (4–6 digits) as a slow salted argon2id hash. The verifier (never the PIN) is cached on ACTIVE devices of the user''s branches for offline sign-in. PIN uniqueness across users is not enforced (Q-170 open; salted hashes cannot be compared). Revoking a device sets must_change for every user whose verifier was cached on it and their old PIN is refused (BR-IAM-018); approvers need ≥ 6 digits (BR-IAM-019, service-checked). Not readable by app_readonly.';
alter table iam.pin_credential enable row level security;
alter table iam.pin_credential force row level security;
create policy tenant_isolation on iam.pin_credential
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table iam.device_pin_lockout (
  tenant_id        uuid        not null,
  user_id          uuid        not null,
  device_id        uuid        not null,
  failed_count     integer     not null default 0 check (failed_count >= 0),
  last_failed_at   timestamptz,
  locked_until     timestamptz,
  updated_at       timestamptz not null default now(),
  constraint pk_device_pin_lockout primary key (tenant_id, user_id, device_id),
  constraint fk_device_pin_lockout_user foreign key (tenant_id, user_id) references iam.app_user (tenant_id, id),
  constraint fk_device_pin_lockout_device foreign key (tenant_id, device_id) references org.device (tenant_id, id)
);
comment on table iam.device_pin_lockout is '[FR-IAM-002, BR-IAM-004] Failed PIN attempts of one user on one device: 5 failures lock that user on that device for 5 minutes and alert the manager. Offline failures are enforced on the device and reported on sync.';
create trigger trg_device_pin_lockout_touch before update on iam.device_pin_lockout for each row execute function core.touch_updated_at();
alter table iam.device_pin_lockout enable row level security;
alter table iam.device_pin_lockout force row level security;
create policy tenant_isolation on iam.device_pin_lockout
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table iam.user_action_token (
  id                 uuid        not null,
  tenant_id          uuid        not null,
  user_id            uuid        not null,
  purpose            text        not null check (purpose in ('INVITE','PASSWORD_RESET')),
  token_hash         bytea       not null,
  delivery_channel   text        not null check (delivery_channel in ('EMAIL','SMS','MANUAL_LINK')),
  created_at         timestamptz not null default now(),
  expires_at         timestamptz not null,
  used_at            timestamptz,
  constraint pk_user_action_token primary key (id),
  constraint uq_user_action_token_hash unique (token_hash),
  constraint fk_user_action_token_user foreign key (tenant_id, user_id) references iam.app_user (tenant_id, id),
  constraint chk_user_action_token_ttl check (
    expires_at > created_at
    and ((purpose = 'PASSWORD_RESET' and expires_at <= created_at + interval '30 minutes')
         or (purpose = 'INVITE' and expires_at <= created_at + interval '7 days')))
);
comment on table iam.user_action_token is '[FR-IAM-007, FR-PLT-001, FR-NTF-003] Single-use invitation and password-reset tokens (only the SHA-256 stored). Reset links are valid 30 minutes; a successful reset revokes all sessions. Invitations (manual link in R1) are valid ≤ 7 days. The link carries the tenant subdomain, so lookup runs in the tenant context.';
alter table iam.user_action_token enable row level security;
alter table iam.user_action_token force row level security;
create policy tenant_isolation on iam.user_action_token
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table iam.mfa_factor (
  id                 uuid        not null,
  tenant_id          uuid        not null,
  user_id            uuid        not null,
  kind               text        not null default 'TOTP' check (kind in ('TOTP')),
  status             text        not null default 'PENDING' check (status in ('PENDING','ACTIVE','REVOKED')),
  totp_secret_enc    bytea       not null,
  last_used_step     bigint,
  created_at         timestamptz not null default now(),
  confirmed_at       timestamptz,
  revoked_at         timestamptz,
  revoke_reason      text        check (revoke_reason in ('RESET_BY_OWNER','RESET_BY_SUPPORT','RE_ENROLLED','ENROLMENT_EXPIRED','USER_DEACTIVATED')),
  constraint pk_mfa_factor primary key (id),
  constraint uq_mfa_factor_tenant_id unique (tenant_id, id),
  constraint fk_mfa_factor_user foreign key (tenant_id, user_id) references iam.app_user (tenant_id, id),
  constraint chk_mfa_factor_active check ((status = 'ACTIVE') = (confirmed_at is not null and revoked_at is null)),
  constraint chk_mfa_factor_revoked check ((status = 'REVOKED') = (revoked_at is not null) and (revoked_at is null) = (revoke_reason is null))
);
comment on table iam.mfa_factor is '[FR-IAM-009, BR-IAM-013, BR-IAM-020] TOTP factor of a tenant admin-web user (CR-007): mandatory for OWNER and ORG_ADMIN from R1, optional for others. PENDING until the first code is confirmed (enrolment expires after 15 min); at most one ACTIVE factor per user. last_used_step blocks replay of a code within its 30 s step. Not readable by app_readonly.';
comment on column iam.mfa_factor.totp_secret_enc is 'TOTP seed encrypted with a KMS data key (envelope encryption, as plt.platform_mfa_factor); the plaintext seed is shown once at enrolment and never stored.';
create unique index uq_mfa_factor_active on iam.mfa_factor (tenant_id, user_id) where status = 'ACTIVE';
alter table iam.mfa_factor enable row level security;
alter table iam.mfa_factor force row level security;
create policy tenant_isolation on iam.mfa_factor
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table iam.mfa_recovery_code (
  id                 uuid        not null,
  tenant_id          uuid        not null,
  user_id            uuid        not null,
  factor_id          uuid        not null,
  code_hash          text        not null check (code_hash like '$argon2id$%'),
  created_at         timestamptz not null default now(),
  used_at            timestamptz,
  revoked_at         timestamptz,
  constraint pk_mfa_recovery_code primary key (id),
  constraint fk_mfa_recovery_code_user foreign key (tenant_id, user_id) references iam.app_user (tenant_id, id),
  constraint fk_mfa_recovery_code_factor foreign key (tenant_id, factor_id) references iam.mfa_factor (tenant_id, id),
  constraint chk_mfa_recovery_code_once check (used_at is null or revoked_at is null)
);
comment on table iam.mfa_recovery_code is '[FR-IAM-009, BR-IAM-020] Ten single-use recovery codes per enrolment, stored as argon2id hashes (the codes are shown once). Regenerating or resetting MFA revokes every unused code of the user. Not readable by app_readonly.';
create index ix_mfa_recovery_code_user on iam.mfa_recovery_code (tenant_id, user_id) where used_at is null and revoked_at is null;
alter table iam.mfa_recovery_code enable row level security;
alter table iam.mfa_recovery_code force row level security;
create policy tenant_isolation on iam.mfa_recovery_code
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table iam.login_challenge (
  id                 uuid        not null,
  tenant_id          uuid        not null,
  user_id            uuid        not null,
  created_at         timestamptz not null default now(),
  expires_at         timestamptz not null,
  failed_count       integer     not null default 0 check (failed_count between 0 and 5),
  completed_at       timestamptz,
  constraint pk_login_challenge primary key (id),
  constraint fk_login_challenge_user foreign key (tenant_id, user_id) references iam.app_user (tenant_id, id),
  constraint chk_login_challenge_ttl check (expires_at > created_at and expires_at <= created_at + interval '5 minutes')
);
comment on table iam.login_challenge is '[FR-IAM-009, FR-IAM-007] Second login step after a correct password for a user with ACTIVE MFA: valid 5 minutes, void after 5 wrong codes (each also counts towards the FR-IAM-007 lockout). Single use. Retention: deleted 24 h after expiry.';
alter table iam.login_challenge enable row level security;
alter table iam.login_challenge force row level security;
create policy tenant_isolation on iam.login_challenge
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Staff profile (EMP) and branch assignment
-- ---------------------------------------------------------------------------
create table iam.staff_profile (
  id               uuid        not null,
  tenant_id        uuid        not null,
  user_id          uuid        not null,
  full_name        text        not null check (length(trim(full_name)) > 0),
  display_name     text        not null check (length(trim(display_name)) between 1 and 24),
  employee_code    text,
  photo_url        text,
  job_title        text,
  version          integer     not null default 1,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  constraint pk_staff_profile primary key (id),
  constraint uq_staff_profile_tenant_id unique (tenant_id, id),
  constraint uq_staff_profile_user unique (tenant_id, user_id),
  constraint uq_staff_profile_employee_code unique (tenant_id, employee_code),
  constraint fk_staff_profile_user foreign key (tenant_id, user_id) references iam.app_user (tenant_id, id)
);
comment on table iam.staff_profile is '[FR-IAM-013, BR-IAM-017] Staff details for a user: full name, short display name (KDS, receipts, audit views), employee code (unique per tenant), photo. Active status lives on iam.app_user. Attendance and HR fields are EMP R2+.';
create trigger trg_staff_profile_touch before update on iam.staff_profile for each row execute function core.touch_updated_at();
alter table iam.staff_profile enable row level security;
alter table iam.staff_profile force row level security;
create policy tenant_isolation on iam.staff_profile
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table iam.staff_branch_assignment (
  tenant_id      uuid        not null,
  user_id        uuid        not null,
  branch_id      uuid        not null,
  created_at     timestamptz not null default now(),
  removed_at   timestamptz,
  constraint pk_staff_branch_assignment primary key (tenant_id, user_id, branch_id),
  constraint fk_staff_branch_assignment_user foreign key (tenant_id, user_id) references iam.app_user (tenant_id, id),
  constraint fk_staff_branch_assignment_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id)
);
comment on column iam.staff_branch_assignment.removed_at is 'Set when the link is removed (app_runtime has no DELETE). NULL = active. Re-adding the same link clears it (upsert on the primary key); the change history is in aud.audit_entry.';
comment on table iam.staff_branch_assignment is '[FR-IAM-013, BR-IAM-003] Branches a staff member works at. PIN sign-in is accepted only on ACTIVE devices of these branches, and PIN verifiers are cached only on those devices. Separate from role-assignment scope (what they may do).';
create index ix_staff_branch_assignment_branch on iam.staff_branch_assignment (tenant_id, branch_id);
alter table iam.staff_branch_assignment enable row level security;
alter table iam.staff_branch_assignment force row level security;
create policy tenant_isolation on iam.staff_branch_assignment
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Permission catalog and role templates (platform-global, seeded by migrations)
-- ---------------------------------------------------------------------------
create table iam.permission (
  id                 uuid        not null,
  code               text        not null,
  context            text        not null,
  description        core.i18n_text not null,
  realm              text        not null default 'TENANT' check (realm in ('TENANT','PLATFORM')),
  introduced_in      text        not null,
  deprecated_at      timestamptz,
  created_at         timestamptz not null default now(),
  constraint pk_permission primary key (id),
  constraint uq_permission_code unique (code),
  constraint chk_permission_code check (code ~ '^[a-z_]+(\.[a-z_]+){1,3}$'),
  constraint chk_permission_context check (code like context || '.%')
);
comment on table iam.permission is '[FR-IAM-003, FR-IAM-005, BR-IAM-008] PLATFORM-GLOBAL: the code-defined, versioned permission catalog (permissions-matrix) is identical for every tenant and is seeded by migrations. Tenant roles reference it by code. PLATFORM-realm permissions (platform.*) can never be granted to tenant roles.';
comment on column iam.permission.introduced_in is 'Application release that introduced the permission; new permissions default to OFF for custom roles (FR-IAM-003).';

create table iam.role_template (
  id            uuid        not null,
  code          text        not null check (code ~ '^[A-Z][A-Z_]{1,31}$'),
  name          core.i18n_text not null,
  description   text,
  is_owner      boolean     not null default false,
  sort_order    integer     not null default 0,
  created_at    timestamptz not null default now(),
  constraint pk_role_template primary key (id),
  constraint uq_role_template_code unique (code)
);
comment on table iam.role_template is '[FR-IAM-003] PLATFORM-GLOBAL: platform-maintained role templates (OWNER, ORG_ADMIN, BRANCH_MANAGER, SUPERVISOR, CASHIER, WAITER, HOST, KITCHEN_MANAGER, KITCHEN_STAFF, BARTENDER, EXPO, PACKER, …) shared by all tenants; tenants copy them into iam.role.';
create unique index uq_role_template_owner on iam.role_template (is_owner) where is_owner;

create table iam.role_template_permission (
  role_template_id   uuid   not null,
  permission_code    text   not null,
  constraint pk_role_template_permission primary key (role_template_id, permission_code),
  constraint fk_role_template_permission_template foreign key (role_template_id) references iam.role_template (id),
  constraint fk_role_template_permission_permission foreign key (permission_code) references iam.permission (code)
);
comment on table iam.role_template_permission is '[FR-IAM-003] PLATFORM-GLOBAL: default permissions of each platform role template (the permissions-matrix defaults), shared by all tenants.';

-- ---------------------------------------------------------------------------
-- Tenant roles and scoped assignments
-- ---------------------------------------------------------------------------
create table iam.role (
  id                    uuid        not null,
  tenant_id             uuid        not null,
  code                  text        not null check (code ~ '^[A-Z][A-Z0-9_]{1,31}$'),
  name                  core.i18n_text not null,
  source_template_id    uuid,
  is_owner_role         boolean     not null default false,
  archived_at           timestamptz,
  version               integer     not null default 1,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  constraint pk_role primary key (id),
  constraint uq_role_tenant_id unique (tenant_id, id),
  constraint uq_role_code unique (tenant_id, code),
  constraint fk_role_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_role_template foreign key (source_template_id) references iam.role_template (id),
  constraint chk_role_owner_not_archived check (not is_owner_role or archived_at is null)
);
comment on table iam.role is '[FR-IAM-003, BR-IAM-005, BR-IAM-006] A tenant role: a copy of a platform template or a custom role. The OWNER role cannot be archived or edited away (BR-PLT-001). Users may hold several roles; effective permissions are the union.';
create unique index uq_role_owner on iam.role (tenant_id) where is_owner_role;
create trigger trg_role_touch before update on iam.role for each row execute function core.touch_updated_at();
alter table iam.role enable row level security;
alter table iam.role force row level security;
create policy tenant_isolation on iam.role
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table iam.role_permission (
  tenant_id         uuid        not null,
  role_id           uuid        not null,
  permission_code   text        not null,
  created_at        timestamptz not null default now(),
  removed_at   timestamptz,
  constraint pk_role_permission primary key (tenant_id, role_id, permission_code),
  constraint fk_role_permission_role foreign key (tenant_id, role_id) references iam.role (tenant_id, id),
  constraint fk_role_permission_permission foreign key (permission_code) references iam.permission (code)
);
comment on column iam.role_permission.removed_at is 'Set when the link is removed (app_runtime has no DELETE). NULL = active. Re-adding the same link clears it (upsert on the primary key); the change history is in aud.audit_entry.';
comment on table iam.role_permission is '[FR-IAM-003, BR-IAM-006] Permissions granted to a tenant role. A user cannot grant a permission they do not hold; PLATFORM-realm permissions are rejected (service-enforced).';
alter table iam.role_permission enable row level security;
alter table iam.role_permission force row level security;
create policy tenant_isolation on iam.role_permission
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table iam.role_assignment (
  id                    uuid        not null,
  tenant_id             uuid        not null,
  user_id               uuid        not null,
  role_id               uuid        not null,
  scope_type            text        not null check (scope_type in ('TENANT','BRAND','BRANCHES')),
  brand_id              uuid,
  granted_by_user_id    uuid,
  granted_at            timestamptz not null default now(),
  revoked_at            timestamptz,
  revoked_by_user_id    uuid,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  constraint pk_role_assignment primary key (id),
  constraint uq_role_assignment_tenant_id unique (tenant_id, id),
  constraint fk_role_assignment_user foreign key (tenant_id, user_id) references iam.app_user (tenant_id, id),
  constraint fk_role_assignment_role foreign key (tenant_id, role_id) references iam.role (tenant_id, id),
  constraint fk_role_assignment_brand foreign key (tenant_id, brand_id) references org.brand (tenant_id, id),
  constraint fk_role_assignment_granted_by foreign key (tenant_id, granted_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_role_assignment_revoked_by foreign key (tenant_id, revoked_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_role_assignment_brand check ((scope_type = 'BRAND') = (brand_id is not null))
);
comment on table iam.role_assignment is '[FR-IAM-004, BR-IAM-005, BR-IAM-006, BR-IAM-007] A role held by a user within a scope: whole TENANT, one BRAND, or listed BRANCHES (iam.role_assignment_branch). Authorization = permission ∧ scope; queries are filtered to the scope in the application, RLS adds tenant isolation. Revoked, never deleted.';
create unique index uq_role_assignment_live on iam.role_assignment
  (tenant_id, user_id, role_id, scope_type, coalesce(brand_id, '00000000-0000-0000-0000-000000000000'::uuid))
  where revoked_at is null;
create index ix_role_assignment_user on iam.role_assignment (tenant_id, user_id) where revoked_at is null;
create trigger trg_role_assignment_touch before update on iam.role_assignment for each row execute function core.touch_updated_at();
alter table iam.role_assignment enable row level security;
alter table iam.role_assignment force row level security;
create policy tenant_isolation on iam.role_assignment
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table iam.role_assignment_branch (
  tenant_id            uuid        not null,
  role_assignment_id   uuid        not null,
  branch_id            uuid        not null,
  created_at           timestamptz not null default now(),
  removed_at   timestamptz,
  constraint pk_role_assignment_branch primary key (tenant_id, role_assignment_id, branch_id),
  constraint fk_role_assignment_branch_assignment foreign key (tenant_id, role_assignment_id) references iam.role_assignment (tenant_id, id),
  constraint fk_role_assignment_branch_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id)
);
comment on column iam.role_assignment_branch.removed_at is 'Set when the link is removed (app_runtime has no DELETE). NULL = active. Re-adding the same link clears it (upsert on the primary key); the change history is in aud.audit_entry.';
comment on table iam.role_assignment_branch is '[FR-IAM-004, BR-ORG-014] Branches of a BRANCHES-scoped role assignment (only for scope_type = BRANCHES, service-enforced). Branch groups (R4) will resolve to these concrete branch IDs.';
alter table iam.role_assignment_branch enable row level security;
alter table iam.role_assignment_branch force row level security;
create policy tenant_isolation on iam.role_assignment_branch
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Sessions
-- ---------------------------------------------------------------------------
create table iam.staff_session (
  id                    uuid        not null,
  tenant_id             uuid        not null,
  user_id               uuid        not null,
  token_hash            bytea       not null,
  created_at            timestamptz not null default now(),
  last_seen_at          timestamptz not null default now(),
  idle_expires_at       timestamptz not null,
  absolute_expires_at   timestamptz not null,
  revoked_at            timestamptz,
  revoke_reason         text        check (revoke_reason in ('LOGOUT','SIGN_OUT_EVERYWHERE','USER_DEACTIVATED','PASSWORD_RESET','ADMIN_REVOKED','MFA_RESET')),
  mfa_verified_at       timestamptz,
  enrolment_only        boolean     not null default false,
  ip                    inet,
  user_agent            text,
  constraint pk_staff_session primary key (id),
  constraint uq_staff_session_token unique (token_hash),
  constraint fk_staff_session_user foreign key (tenant_id, user_id) references iam.app_user (tenant_id, id),
  constraint chk_staff_session_expiry check (
    absolute_expires_at > created_at and absolute_expires_at <= created_at + interval '24 hours'
    and idle_expires_at <= absolute_expires_at),
  constraint chk_staff_session_revoked check ((revoked_at is null) = (revoke_reason is null))
);
comment on table iam.staff_session is '[FR-IAM-001, FR-IAM-008, BR-IAM-002, BR-IAM-012] Admin-web session behind an HttpOnly, Secure, SameSite cookie (only the SHA-256 of the token stored). Idle timeout 30 min, absolute 12 h by default (configurable within bounds, hard cap 24 h). The cookie is scoped to the tenant subdomain, so lookup runs in the tenant context. Permissions are resolved server-side per request, never stored in the client. mfa_verified_at is set when the login passed the MFA step (FR-IAM-009); enrolment_only = true limits a mandatory-MFA user without a factor to the enrolment operations (MFA_ENROLMENT_REQUIRED elsewhere).';
create index ix_staff_session_user on iam.staff_session (tenant_id, user_id) where revoked_at is null;
alter table iam.staff_session enable row level security;
alter table iam.staff_session force row level security;
create policy tenant_isolation on iam.staff_session
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table iam.device_user_session (
  id                    uuid        not null,
  tenant_id             uuid        not null,
  branch_id             uuid        not null,
  device_id             uuid        not null,
  user_id               uuid        not null,
  started_at            timestamptz not null,
  started_connectivity  text        not null default 'ONLINE' check (started_connectivity in ('ONLINE','LAN_ONLY','DEVICE_ONLY')),
  last_activity_at      timestamptz not null,
  ended_at              timestamptz,
  end_reason            text        check (end_reason in ('SIGN_OUT','SWITCH_USER','AUTO_LOCK','USER_DEACTIVATED','DEVICE_REVOKED','SIGN_OUT_EVERYWHERE')),
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  constraint pk_device_user_session primary key (id),
  constraint uq_device_user_session_tenant_id unique (tenant_id, id),
  constraint fk_device_user_session_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id),
  constraint fk_device_user_session_user foreign key (tenant_id, user_id) references iam.app_user (tenant_id, id),
  constraint chk_device_user_session_end check ((ended_at is null) = (end_reason is null) and (ended_at is null or ended_at >= started_at))
);
comment on table iam.device_user_session is '[FR-IAM-002, FR-IAM-008, BR-IAM-003, FR-ORD-021] A PIN sign-in of one user on one registered device (device credential + PIN = two factors). The id is a client UUIDv7, so sessions started offline sync without collision; started_at is the device time (design-conventions §1.4 occurred_at). Requests carry the device credential plus this session id; operational records attribute user_id and device_id from it. Auto-lock after device.auto_lock_minutes ends or locks the session on the device.';
create index ix_device_user_session_open on iam.device_user_session (tenant_id, device_id) where ended_at is null;
create index ix_device_user_session_user on iam.device_user_session (tenant_id, user_id) where ended_at is null;
create trigger trg_device_user_session_touch before update on iam.device_user_session for each row execute function core.touch_updated_at();
alter table iam.device_user_session enable row level security;
alter table iam.device_user_session force row level security;
create policy tenant_isolation on iam.device_user_session
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Approvals (manager override) — append-only, single-use, bound to the command
-- ---------------------------------------------------------------------------
create table iam.approval (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  branch_id               uuid,
  requested_by_user_id    uuid        not null,
  approver_user_id        uuid        not null,
  permission_code         text        not null,
  command_id              uuid        not null,
  command_type            text        not null check (command_type ~ '^[a-z]+_[a-zA-Z]+$'),
  command_hash            bytea       not null check (length(command_hash) = 32),
  target_type             text,
  target_id               uuid,
  reason                  text        not null check (length(trim(reason)) > 0),
  verification_method     text        not null check (verification_method in ('PIN','PASSWORD')),
  device_id               uuid,
  is_self_approved        boolean     not null,
  occurred_at             timestamptz not null,
  created_at              timestamptz not null default now(),
  constraint pk_approval primary key (id),
  constraint uq_approval_tenant_id unique (tenant_id, id),
  constraint uq_approval_command unique (tenant_id, command_id),
  constraint fk_approval_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_approval_requested_by foreign key (tenant_id, requested_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_approval_approver foreign key (tenant_id, approver_user_id) references iam.app_user (tenant_id, id),
  constraint fk_approval_permission foreign key (permission_code) references iam.permission (code),
  constraint fk_approval_device foreign key (tenant_id, device_id) references org.device (tenant_id, id),
  constraint chk_approval_self check (is_self_approved = (approver_user_id = requested_by_user_id)),
  constraint chk_approval_method check (verification_method <> 'PIN' or device_id is not null)
);
comment on table iam.approval is '[FR-IAM-006, BR-IAM-009, BR-IAM-010, Q-104] Append-only record of a manager override: who approved which permission for which exact command (command_id = Idempotency-Key, command_hash = SHA-256 of the canonical request) and why. Written in the same transaction as the approved command, so it is single-use by construction (unique tenant_id + command_id). Self-approval (OWNER/BRANCH_MANAGER, approvals.self_approval_allowed) is flagged is_self_approved and listed in the exceptions report. Failed approval attempts go to the audit log only.';
comment on column iam.approval.command_type is 'OpenAPI operationId of the approved command (e.g. ord_voidItem).';
comment on column iam.approval.target_id is 'Aggregate the command acts on (cross-context ref, no FK), e.g. ord.order_item, bil.check.';
create index ix_approval_approver on iam.approval (tenant_id, approver_user_id, occurred_at);
create index ix_approval_self on iam.approval (tenant_id, occurred_at) where is_self_approved;
create trigger trg_approval_append_only before update or delete on iam.approval
  for each row execute function core.forbid_update_delete();
alter table iam.approval enable row level security;
alter table iam.approval force row level security;
create policy tenant_isolation on iam.approval
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Deferred user FKs from plt and org (iam loads after them). All tenant-composite.
-- ---------------------------------------------------------------------------
alter table plt.support_access_grant
  add constraint fk_support_access_grant_approved_by foreign key (tenant_id, approved_by_user_id) references iam.app_user (tenant_id, id),
  add constraint fk_support_access_grant_revoked_by foreign key (tenant_id, revoked_by_user_id) references iam.app_user (tenant_id, id);
alter table org.branch
  add constraint fk_branch_went_live_by foreign key (tenant_id, went_live_by_user_id) references iam.app_user (tenant_id, id);
alter table org.channel_closure
  add constraint fk_channel_closure_created_by foreign key (tenant_id, created_by_user_id) references iam.app_user (tenant_id, id),
  add constraint fk_channel_closure_ended_by foreign key (tenant_id, ended_by_user_id) references iam.app_user (tenant_id, id);
alter table org.zone
  add constraint fk_zone_default_waiter foreign key (tenant_id, default_waiter_user_id) references iam.app_user (tenant_id, id);
alter table org.device
  add constraint fk_device_revoked_by foreign key (tenant_id, revoked_by_user_id) references iam.app_user (tenant_id, id);
alter table org.device_pairing_code
  add constraint fk_device_pairing_code_created_by foreign key (tenant_id, created_by_user_id) references iam.app_user (tenant_id, id);

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
grant usage on schema iam to app_runtime, app_platform, app_readonly;
grant select, insert, update on all tables in schema iam to app_runtime;
revoke insert, update on iam.permission, iam.role_template, iam.role_template_permission from app_runtime;  -- platform catalogs
revoke update on iam.approval from app_runtime;                                                            -- append-only
grant select on all tables in schema iam to app_readonly;
revoke select on iam.password_credential, iam.pin_credential, iam.user_action_token, iam.staff_session,
  iam.mfa_factor, iam.mfa_recovery_code, iam.login_challenge from app_readonly;  -- secrets
grant all on all tables in schema iam to app_platform;
