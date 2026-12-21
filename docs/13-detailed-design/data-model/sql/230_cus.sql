-- =============================================================================
-- 230_cus.sql — CUS Customers (schema cus) — R1 scope only
-- Phase 2 / D-02 · Conventions: ../../design-conventions.md · Doc: ../cus.md
-- Owns (R1): customer profile (minimal PII, tenant-scoped), marketing consent (append-only),
--            data-subject requests (erasure / export).
-- Not in R1: addresses (R2 online), feedback (R2), loyalty (R3), complaints (R3), segments (R4).
-- Data minimization (Q-219/Q-351, NFR-PRIV-003): QR guests stay anonymous; a profile exists only when
-- staff record a phone (takeaway, regulars). Classification tags are in the column comments.
-- =============================================================================

create schema if not exists cus;
comment on schema cus is 'CUS Customers (R1): tenant-scoped customer profiles, marketing consent, data-subject requests. [FR-CUS-001, FR-CUS-002, FR-CUS-008, NFR-PRIV-001..003]';

create table cus.customer_profile (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  phone_e164              text        check (phone_e164 ~ '^\+[1-9][0-9]{6,14}$'),
  display_name            text        check (length(display_name) <= 120),
  email                   text        check (email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  preferred_locale        text        check (preferred_locale in ('en','bn')),
  notes                   text        check (length(notes) <= 1000),
  status                  text        not null default 'ACTIVE' check (status in ('ACTIVE','ANONYMIZED')),
  first_seen_branch_id    uuid,
  source_channel          core.channel,
  created_by_user_id      uuid,
  anonymized_at           timestamptz,
  version                 integer     not null default 1,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  constraint pk_customer_profile primary key (id),
  constraint uq_customer_profile_tenant_id unique (tenant_id, id),
  constraint fk_customer_profile_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_customer_profile_branch foreign key (tenant_id, first_seen_branch_id) references org.branch (tenant_id, id),
  constraint fk_customer_profile_created_by foreign key (tenant_id, created_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_customer_profile_active check (status <> 'ACTIVE' or phone_e164 is not null),
  constraint chk_customer_profile_anonymized check (
    (status = 'ANONYMIZED') = (anonymized_at is not null)
    and (status <> 'ANONYMIZED' or (phone_e164 is null and display_name is null and email is null and notes is null)))
);
comment on table cus.customer_profile is '[FR-CUS-001, FR-CUS-002, FR-CUS-008, BR-CUS-001, BR-CUS-003, NFR-PRIV-002, NFR-PRIV-003, Q-219] A customer known to ONE tenant (the same phone at two tenants = two profiles). Phone normalized to E.164 and unique per tenant among active profiles. R1 keeps the minimum: phone, optional name, e-mail, language and notes (e.g. allergies; visible only with permission). Orders reference the profile (ord, cross-context). Erasure anonymizes the row in place (status ANONYMIZED, personal fields NULL); financial records keep only legally required buyer fields (BR-CUS-003). Customer authentication (OTP accounts) is IAM and R2.';
comment on column cus.customer_profile.phone_e164 is 'PII (classification: personal-contact). E.164, e.g. +8801712345678; "01712-345678" normalizes to the same value (FR-CUS-001 AC-1).';
comment on column cus.customer_profile.display_name is 'PII (personal-contact). Optional.';
comment on column cus.customer_profile.email is 'PII (personal-contact). Optional.';
comment on column cus.customer_profile.notes is 'PII (personal-sensitive: may contain allergies/health notes). Readable only with customers.profile.edit/view_history; never exported without customers.data.export.';
create unique index uq_customer_profile_phone on cus.customer_profile (tenant_id, phone_e164) where status = 'ACTIVE';
create trigger trg_customer_profile_touch before update on cus.customer_profile for each row execute function core.touch_updated_at();
alter table cus.customer_profile enable row level security;
alter table cus.customer_profile force row level security;
create policy tenant_isolation on cus.customer_profile
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table cus.consent (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  customer_id             uuid        not null,
  purpose                 text        not null check (purpose in ('MARKETING_SMS','MARKETING_EMAIL','RECEIPT_SMS')),
  is_granted              boolean     not null,
  source_channel          text        not null check (source_channel in ('POS','WAITER','QR','KIOSK','ONLINE','PHONE','ADMIN_WEB','IMPORT')),
  wording_version         text        not null,
  recorded_by_user_id     uuid,
  device_id               uuid,
  occurred_at             timestamptz not null,
  created_at              timestamptz not null default now(),
  constraint pk_consent primary key (id),
  constraint fk_consent_customer foreign key (tenant_id, customer_id) references cus.customer_profile (tenant_id, id),
  constraint fk_consent_user foreign key (tenant_id, recorded_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_consent_device foreign key (tenant_id, device_id) references org.device (tenant_id, id)
);
comment on table cus.consent is '[FR-CUS-008, BR-CUS-002, NFR-PRIV-001] Append-only consent history per purpose: granted or withdrawn, when, through which channel, and the version of the wording shown. Current consent = latest row per (customer, purpose); no row = not consented. Operational messages (OTP, order ready) need no marketing consent ([Verify] BD law). Consent changes are also audited (aud). Contains no personal data itself, so it survives anonymization.';
comment on column cus.consent.purpose is 'MARKETING_SMS, MARKETING_EMAIL (R1 capture; campaigns R4), RECEIPT_SMS (digital receipt, R2).';
create index ix_consent_customer on cus.consent (tenant_id, customer_id, purpose, occurred_at desc);
create trigger trg_consent_append_only before update or delete on cus.consent
  for each row execute function core.forbid_update_delete();
alter table cus.consent enable row level security;
alter table cus.consent force row level security;
create policy tenant_isolation on cus.consent
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table cus.data_subject_request (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  customer_id             uuid,
  request_type            text        not null check (request_type in ('ERASURE','EXPORT')),
  status                  text        not null default 'RECEIVED'
                          check (status in ('RECEIVED','VERIFIED','IN_PROGRESS','COMPLETED','REJECTED')),
  requester_phone_e164    text        check (requester_phone_e164 ~ '^\+[1-9][0-9]{6,14}$'),
  received_via            text        not null check (received_via in ('IN_PERSON','PHONE','EMAIL','ADMIN_WEB')),
  received_at             timestamptz not null,
  due_at                  timestamptz not null,
  recorded_by_user_id     uuid        not null,
  verified_by_user_id     uuid,
  verified_at             timestamptz,
  completed_by_user_id    uuid,
  completed_at            timestamptz,
  rejection_reason        text,
  result                  jsonb,
  export_object_key       text,
  version                 integer     not null default 1,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  constraint pk_data_subject_request primary key (id),
  constraint fk_data_subject_request_customer foreign key (tenant_id, customer_id) references cus.customer_profile (tenant_id, id),
  constraint fk_data_subject_request_recorded_by foreign key (tenant_id, recorded_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_data_subject_request_verified_by foreign key (tenant_id, verified_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_data_subject_request_completed_by foreign key (tenant_id, completed_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_data_subject_request_due check (due_at > received_at),
  constraint chk_data_subject_request_verified check (status in ('RECEIVED','REJECTED') or (verified_at is not null and verified_by_user_id is not null and customer_id is not null)),
  constraint chk_data_subject_request_completed check ((status = 'COMPLETED') = (completed_at is not null)
                                                       and (status <> 'COMPLETED' or (completed_by_user_id is not null and requester_phone_e164 is null))),
  constraint chk_data_subject_request_rejected check (status <> 'REJECTED' or rejection_reason is not null),
  constraint chk_data_subject_request_result check (result is null or jsonb_typeof(result) = 'object')
);
comment on table cus.data_subject_request is '[FR-CUS-008, BR-CUS-003, NFR-PRIV-002, FR-AUD-001] A customer''s erasure or export request, handled within the SLA (due_at, NFR-PRIV-002) by OWNER/ORG_ADMIN (customers.data.erase / customers.data.export, audited). ERASURE anonymizes the profile and asks every context holding the customer reference (ord takeaway name/phone, bil buyer fields where not legally required, ntf) to anonymize; financial records keep non-personal data. RECEIVED → VERIFIED → IN_PROGRESS → COMPLETED, or REJECTED.';
comment on column cus.data_subject_request.requester_phone_e164 is 'PII (personal-contact): contact of the requester while the request is open; cleared on completion (chk_data_subject_request_completed).';
comment on column cus.data_subject_request.result is 'Per-context outcome {"ord": "ANONYMIZED", "bil": "RETAINED_LEGAL", …}; no personal data.';
comment on column cus.data_subject_request.export_object_key is 'Object-store key of the export file (encrypted, short-lived link); EXPORT only.';
create index ix_data_subject_request_open on cus.data_subject_request (tenant_id, due_at) where status not in ('COMPLETED','REJECTED');
create trigger trg_data_subject_request_touch before update on cus.data_subject_request for each row execute function core.touch_updated_at();
alter table cus.data_subject_request enable row level security;
alter table cus.data_subject_request force row level security;
create policy tenant_isolation on cus.data_subject_request
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
grant usage on schema cus to app_runtime, app_platform, app_readonly;
grant select, insert, update on all tables in schema cus to app_runtime;
revoke update on cus.consent from app_runtime;                                             -- append-only
grant select on all tables in schema cus to app_readonly;
revoke select on cus.data_subject_request from app_readonly;                              -- requester contact
grant all on all tables in schema cus to app_platform;
