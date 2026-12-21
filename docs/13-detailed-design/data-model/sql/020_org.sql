-- =============================================================================
-- 020_org.sql — ORG Organization (schema org)
-- Phase 2 / D-02 · Conventions: ../../design-conventions.md · Doc: ../org.md
-- Owns: legal entity, brand, branch (incl. lifecycle + training/live mode), hours, holidays,
--       channel closures, floor, zone, dining table (incl. QR token version), station type,
--       station, printer, device, device status, pairing codes, device credentials, edge agent identity.
-- Branch-scoped children use the composite FK (tenant_id, branch_id, x_id) → (tenant_id, branch_id, id)
-- so a row can never point at another branch's floor/printer/device.
-- FKs to iam.app_user are added in 030_iam.sql (load order).
-- =============================================================================

create schema if not exists org;
comment on schema org is 'ORG Organization: legal entities, brands, branches, floors, tables, stations, printers, devices and edge agents. Anchor context: other contexts may FK to it. [FR-ORG-001..010, FR-PLT-016]';

-- ---------------------------------------------------------------------------
-- Legal entity and brand
-- ---------------------------------------------------------------------------
create table org.legal_entity (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  legal_name              text        not null check (length(trim(legal_name)) > 0),
  trade_name              text,
  vat_bin                 text,
  vat_registration_kind   text        not null default 'VAT' check (vat_registration_kind in ('VAT','TURNOVER_TAX','NOT_REGISTERED')),
  registered_address      jsonb       not null default '{}'::jsonb check (jsonb_typeof(registered_address) = 'object'),
  archived_at             timestamptz,
  version                 integer     not null default 1,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  constraint pk_legal_entity primary key (id),
  constraint uq_legal_entity_tenant_id unique (tenant_id, id),
  constraint fk_legal_entity_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint chk_legal_entity_bin check (vat_registration_kind = 'NOT_REGISTERED' or vat_bin is not null)
);
comment on table org.legal_entity is '[FR-ORG-002, FR-BIL-005, FR-PLT-001] The registered business (VAT payer) that issues invoices for one or more branches. Holds the central VAT BIN; a branch may carry its own unit BIN (org.branch.vat_bin). Registration kind and BIN format rules are [Verify] under gate G-TAX.';
comment on column org.legal_entity.vat_bin is 'Business Identification Number (NBR). Format validated by the service ([Verify] G-TAX); snapshotted onto every invoice by BIL.';
comment on column org.legal_entity.vat_registration_kind is 'VAT | TURNOVER_TAX | NOT_REGISTERED; drives which invoice template applies ([Verify] G-TAX).';
create trigger trg_legal_entity_touch before update on org.legal_entity for each row execute function core.touch_updated_at();
alter table org.legal_entity enable row level security;
alter table org.legal_entity force row level security;
create policy tenant_isolation on org.legal_entity
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table org.brand (
  id             uuid        not null,
  tenant_id      uuid        not null,
  code           text        not null check (code ~ '^[A-Z0-9][A-Z0-9_-]{0,15}$'),
  name           core.i18n_text not null,
  logo_url       text,
  theme          jsonb       not null default '{}'::jsonb check (jsonb_typeof(theme) = 'object'),
  contact_phone  text        check (contact_phone ~ '^\+[1-9][0-9]{6,14}$'),
  contact_email  text,
  archived_at    timestamptz,
  version        integer     not null default 1,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  constraint pk_brand primary key (id),
  constraint uq_brand_tenant_id unique (tenant_id, id),
  constraint uq_brand_code unique (tenant_id, code),
  constraint fk_brand_tenant foreign key (tenant_id) references plt.tenant (id)
);
comment on table org.brand is '[FR-ORG-001, BR-ORG-001] Customer-facing brand (EN/BN name, logo, theme, contact). A tenant has ≥ 1 active brand; a brand with active branches cannot be archived (service-enforced).';
comment on column org.brand.theme is 'Theme reference for customer channels and receipts: {"primary": "#…", "accent": "#…", "font": "…"} (design-system tokens, D-07). Settings value, not queried relationally.';
create trigger trg_brand_touch before update on org.brand for each row execute function core.touch_updated_at();
alter table org.brand enable row level security;
alter table org.brand force row level security;
create policy tenant_isolation on org.brand
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Branch (lifecycle status + TRAINING/LIVE operating mode, FR-PLT-016)
-- ---------------------------------------------------------------------------
create table org.branch (
  id                        uuid        not null,
  tenant_id                 uuid        not null,
  legal_entity_id           uuid,
  code                      text        not null check (code ~ '^[A-Z0-9][A-Z0-9-]{0,11}$'),
  name                      core.i18n_text not null,
  address                   jsonb       not null default '{}'::jsonb check (jsonb_typeof(address) = 'object'),
  geo_lat                   numeric(9,6) check (geo_lat between -90 and 90),
  geo_lng                   numeric(9,6) check (geo_lng between -180 and 180),
  phone                     text        check (phone ~ '^\+[1-9][0-9]{6,14}$'),
  email                     text,
  vat_bin                   text,
  time_zone                 text        not null default 'Asia/Dhaka',
  currency                  core.currency_code not null default 'BDT',
  status                    text        not null default 'SETUP'
                            check (status in ('SETUP','LIVE','TEMPORARILY_CLOSED','INACTIVE')),
  operating_mode            text        not null default 'TRAINING' check (operating_mode in ('TRAINING','LIVE')),
  went_live_at              timestamptz,
  went_live_by_user_id      uuid,
  site_survey_completed_at  timestamptz,
  site_survey_ref           text,
  version                   integer     not null default 1,
  created_at                timestamptz not null default now(),
  updated_at                timestamptz not null default now(),
  constraint pk_branch primary key (id),
  constraint uq_branch_tenant_id unique (tenant_id, id),
  constraint uq_branch_code unique (tenant_id, code),
  constraint fk_branch_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_branch_legal_entity foreign key (tenant_id, legal_entity_id) references org.legal_entity (tenant_id, id),
  constraint chk_branch_geo check ((geo_lat is null) = (geo_lng is null)),
  constraint chk_branch_setup_is_training check (status <> 'SETUP' or operating_mode = 'TRAINING'),
  constraint chk_branch_live check (operating_mode <> 'LIVE' or (went_live_at is not null and went_live_by_user_id is not null))
);
comment on table org.branch is '[FR-ORG-002, FR-PLT-016, BR-ORG-002, BR-PLT-014, BR-PLT-018] A restaurant location. status = lifecycle SETUP → LIVE → TEMPORARILY_CLOSED → INACTIVE (SETUP is invisible to customer channels). operating_mode = TRAINING | LIVE (new branches start in TRAINING; records created in TRAINING carry training = true and never consume legal invoice numbers). Branch count is limited by entitlement (limit.branches, FR-PLT-006).';
comment on column org.branch.code is 'Short branch code, unique per tenant; used in device names, register and invoice-series prefixes.';
comment on column org.branch.address is 'Display address {"line1","line2","area","city","district","postcode"} (+ optional "bn" variants). Not queried relationally.';
comment on column org.branch.vat_bin is 'Branch (unit) BIN when the branch is registered separately; else the legal entity BIN applies. Required before VAT invoices are issued (FR-ORG-002, go-live checklist item 3). Format [Verify] G-TAX.';
comment on column org.branch.time_zone is 'IANA zone; default Asia/Dhaka. Business-day and operating-hour calculations use it (design-conventions §1.5).';
comment on column org.branch.operating_mode is 'TRAINING | LIVE (FR-PLT-016). Switched by the ORG go-live command (permissions config.branch.go_live, config.training_mode.manage) after CFG dependency validation passes; LIVE → TRAINING needs OWNER approval and no OPEN shift. Every operational context stamps training = true on records created while TRAINING.';
comment on column org.branch.site_survey_completed_at is 'Go-live checklist item 9: site survey recorded for pilot branches (gate G-SITE, templates/site-survey-checklist.md).';
create trigger trg_branch_touch before update on org.branch for each row execute function core.touch_updated_at();
alter table org.branch enable row level security;
alter table org.branch force row level security;
create policy tenant_isolation on org.branch
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table org.branch_brand (
  tenant_id    uuid        not null,
  branch_id    uuid        not null,
  brand_id     uuid        not null,
  is_primary   boolean     not null default false,
  created_at   timestamptz not null default now(),
  removed_at   timestamptz,
  constraint pk_branch_brand primary key (tenant_id, branch_id, brand_id),
  constraint fk_branch_brand_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_branch_brand_brand foreign key (tenant_id, brand_id) references org.brand (tenant_id, id)
);
comment on column org.branch_brand.removed_at is 'Set when the link is removed (app_runtime has no DELETE). NULL = active. Re-adding the same link clears it (upsert on the primary key); the change history is in aud.audit_entry.';
comment on table org.branch_brand is '[FR-ORG-002, FR-ORG-011] Brands served by a branch; exactly one primary brand (receipts, QR pages). Several brands per branch (shared kitchen) is R3 (FR-ORG-011); R1 has one row per branch.';
create unique index uq_branch_brand_primary on org.branch_brand (tenant_id, branch_id) where is_primary and removed_at is null;
alter table org.branch_brand enable row level security;
alter table org.branch_brand force row level security;
create policy tenant_isolation on org.branch_brand
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table org.branch_operating_hours (
  id            uuid        not null,
  tenant_id     uuid        not null,
  branch_id     uuid        not null,
  day_of_week   smallint    not null check (day_of_week between 1 and 7),
  opens_at      time        not null,
  closes_at     time        not null,
  created_at    timestamptz not null default now(),
  removed_at   timestamptz,
  constraint pk_branch_operating_hours primary key (id),
  constraint fk_branch_operating_hours_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint chk_branch_operating_hours_range check (opens_at <> closes_at)
);
comment on column org.branch_operating_hours.removed_at is 'Set when the link is removed (app_runtime has no DELETE). NULL = active. Re-adding the same link clears it (upsert on the primary key); the change history is in aud.audit_entry.';
comment on table org.branch_operating_hours is '[FR-ORG-002, BR-ORG-003] Weekly opening ranges; several ranges per day allowed. A range whose closes_at ≤ opens_at crosses midnight and belongs to the day it starts. Overlap between ranges of the same day is rejected by the service.';
comment on column org.branch_operating_hours.day_of_week is 'ISO day of week: 1 = Monday … 7 = Sunday (Friday = 5), in the branch time zone.';
create index ix_branch_operating_hours_branch on org.branch_operating_hours (tenant_id, branch_id, day_of_week);
alter table org.branch_operating_hours enable row level security;
alter table org.branch_operating_hours force row level security;
create policy tenant_isolation on org.branch_operating_hours
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table org.branch_holiday (
  id            uuid        not null,
  tenant_id     uuid        not null,
  branch_id     uuid        not null,
  holiday_on    date        not null,
  name          core.i18n_text not null,
  is_closed     boolean     not null default true,
  opens_at      time,
  closes_at     time,
  created_at    timestamptz not null default now(),
  removed_at   timestamptz,
  constraint pk_branch_holiday primary key (id),
  constraint uq_branch_holiday_day unique (tenant_id, branch_id, holiday_on),
  constraint fk_branch_holiday_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint chk_branch_holiday_hours check (
    (is_closed and opens_at is null and closes_at is null) or (not is_closed and opens_at is not null and closes_at is not null))
);
comment on column org.branch_holiday.removed_at is 'Set when the link is removed (app_runtime has no DELETE). NULL = active. Re-adding the same link clears it (upsert on the primary key); the change history is in aud.audit_entry.';
comment on table org.branch_holiday is '[FR-ORG-002] Holiday calendar per branch: closed all day, or special hours that replace the weekly hours for that date (e.g. Eid).';
alter table org.branch_holiday enable row level security;
alter table org.branch_holiday force row level security;
create policy tenant_isolation on org.branch_holiday
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table org.channel_closure (
  id                   uuid        not null,
  tenant_id            uuid        not null,
  branch_id            uuid        not null,
  channel              core.channel,
  reason               text        not null check (length(trim(reason)) > 0),
  starts_at            timestamptz not null default now(),
  reopens_at           timestamptz,
  ended_at             timestamptz,
  created_by_user_id   uuid        not null,
  ended_by_user_id     uuid,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  constraint pk_channel_closure primary key (id),
  constraint fk_channel_closure_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint chk_channel_closure_window check (reopens_at is null or reopens_at > starts_at),
  constraint chk_channel_closure_ended check (ended_at is null or ended_at >= starts_at)
);
comment on table org.channel_closure is '[FR-ORG-003, BR-ORG-004] Temporary pause of a whole branch (channel NULL) or one channel, with reason and optional automatic reopen time. New orders on a closed channel get CHANNEL_PAUSED; in-flight orders continue. A closure is active when starts_at ≤ now() and neither ended_at nor reopens_at has passed. Audited.';
comment on column org.channel_closure.channel is 'Closed channel; NULL = the whole branch.';
create index ix_channel_closure_open on org.channel_closure (tenant_id, branch_id) where ended_at is null;
create trigger trg_channel_closure_touch before update on org.channel_closure for each row execute function core.touch_updated_at();
alter table org.channel_closure enable row level security;
alter table org.channel_closure force row level security;
create policy tenant_isolation on org.channel_closure
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Floor plan: floor, zone, dining table
-- ---------------------------------------------------------------------------
create table org.floor (
  id                     uuid        not null,
  tenant_id              uuid        not null,
  branch_id              uuid        not null,
  name                   core.i18n_text not null,
  sort_order             integer     not null default 0,
  background_image_url   text,
  canvas_width           integer     not null default 1200 check (canvas_width > 0),
  canvas_height          integer     not null default 800 check (canvas_height > 0),
  archived_at            timestamptz,
  version                integer     not null default 1,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  constraint pk_floor primary key (id),
  constraint uq_floor_tenant_id unique (tenant_id, id),
  constraint uq_floor_branch_id unique (tenant_id, branch_id, id),
  constraint fk_floor_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id)
);
comment on table org.floor is '[FR-ORG-004, BR-ORG-005] A floor/room of a branch with its floor-plan canvas. Archived, never deleted, once used (BR-ORG-005).';
create trigger trg_floor_touch before update on org.floor for each row execute function core.touch_updated_at();
alter table org.floor enable row level security;
alter table org.floor force row level security;
create policy tenant_isolation on org.floor
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table org.zone (
  id                       uuid        not null,
  tenant_id                uuid        not null,
  branch_id                uuid        not null,
  floor_id                 uuid        not null,
  name                     core.i18n_text not null,
  default_waiter_user_id   uuid,
  sort_order               integer     not null default 0,
  archived_at              timestamptz,
  version                  integer     not null default 1,
  created_at               timestamptz not null default now(),
  updated_at               timestamptz not null default now(),
  constraint pk_zone primary key (id),
  constraint uq_zone_tenant_id unique (tenant_id, id),
  constraint uq_zone_branch_id unique (tenant_id, branch_id, id),
  constraint uq_zone_floor_id unique (tenant_id, floor_id, id),
  constraint fk_zone_floor foreign key (tenant_id, branch_id, floor_id) references org.floor (tenant_id, branch_id, id)
);
comment on table org.zone is '[FR-ORG-004, FR-WTR-001] A section of a floor (e.g. "Terrace") with an optional default waiter used for table assignment.';
comment on column org.zone.default_waiter_user_id is 'Default waiter for tables in the zone; composite FK to iam.app_user added in 030_iam.sql.';
create trigger trg_zone_touch before update on org.zone for each row execute function core.touch_updated_at();
alter table org.zone enable row level security;
alter table org.zone force row level security;
create policy tenant_isolation on org.zone
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table org.dining_table (
  id                     uuid        not null,
  tenant_id              uuid        not null,
  branch_id              uuid        not null,
  floor_id               uuid        not null,
  zone_id                uuid,
  label                  text        not null check (label ~ '^[A-Za-z0-9][A-Za-z0-9 _/-]{0,15}$'),
  capacity               smallint    not null check (capacity between 1 and 99),
  shape                  text        not null default 'SQUARE' check (shape in ('SQUARE','ROUND','RECT')),
  pos_x                  numeric(8,2) not null default 0,
  pos_y                  numeric(8,2) not null default 0,
  width                  numeric(8,2) not null default 80 check (width > 0),
  height                 numeric(8,2) not null default 80 check (height > 0),
  rotation_deg           smallint    not null default 0 check (rotation_deg between 0 and 359),
  is_combinable          boolean     not null default true,
  is_active              boolean     not null default true,
  is_out_of_service      boolean     not null default false,
  out_of_service_reason  text,
  cleaning_since         timestamptz,
  qr_token_version       integer     not null default 1 check (qr_token_version >= 1),
  qr_token_rotated_at    timestamptz,
  archived_at            timestamptz,
  version                integer     not null default 1,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  constraint pk_dining_table primary key (id),
  constraint uq_dining_table_tenant_id unique (tenant_id, id),
  constraint uq_dining_table_branch_id unique (tenant_id, branch_id, id),
  constraint fk_dining_table_floor foreign key (tenant_id, branch_id, floor_id) references org.floor (tenant_id, branch_id, id),
  constraint fk_dining_table_zone foreign key (tenant_id, floor_id, zone_id) references org.zone (tenant_id, floor_id, id),
  constraint chk_dining_table_oos check (not is_out_of_service or out_of_service_reason is not null)
);
comment on column org.dining_table.cleaning_since is 'CLEANING flag (state-machines §Table): set when a session on the table closes or moves away, cleared by MarkTableClean (ord_setTableState, FR-DIN-007 AC-3). The display state is computed (OUT_OF_SERVICE > OCCUPIED > CLEANING > AVAILABLE). The dining module sets this flag and is_out_of_service through the ORG module''s table-status service.';
comment on table org.dining_table is '[FR-ORG-005, FR-QR-001, BR-ORG-005, BR-ORG-006] A physical table: label (unique per branch among non-archived tables), capacity, zone, floor-plan geometry, combinable/active/out-of-service flags and the current QR token version. Deactivation with an OPEN dining session is rejected (TABLE_IN_USE, checked by the service against ord). The derived display status is computed, never stored.';
comment on column org.dining_table.zone_id is 'Optional zone; must be on the same floor as the table (composite FK on floor_id), hence in the same branch.';
comment on column org.dining_table.qr_token_version is 'Version embedded in the signed QR table token (tenant, branch, table, version; HMAC key in the secrets store, FR-QR-001). Regenerate increments it, so older printed codes resolve to "no longer valid". The token itself is not stored.';
create unique index uq_dining_table_label on org.dining_table (tenant_id, branch_id, lower(label)) where archived_at is null;
create index ix_dining_table_floor on org.dining_table (tenant_id, floor_id) where archived_at is null;
create trigger trg_dining_table_touch before update on org.dining_table for each row execute function core.touch_updated_at();
alter table org.dining_table enable row level security;
alter table org.dining_table force row level security;
create policy tenant_isolation on org.dining_table
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Devices (created before printers/stations: printers may be hosted by a device)
-- ---------------------------------------------------------------------------
create table org.device (
  id                     uuid        not null,
  tenant_id              uuid        not null,
  branch_id              uuid        not null,
  name                   text        not null check (length(trim(name)) > 0),
  role_mode              text        not null check (role_mode in ('POS','WAITER','KDS','EXPO','ORDER_DISPLAY','KIOSK','EDGE_AGENT')),
  status                 text        not null default 'PENDING_PAIRING'
                         check (status in ('PENDING_PAIRING','ACTIVE','SUSPENDED','REVOKED')),
  receipt_printer_id     uuid,
  fingerprint            text,
  app_version            text,
  os_platform            text,
  paired_at              timestamptz,
  suspended_at           timestamptz,
  suspend_reason         text,
  revoked_at             timestamptz,
  revoke_reason          text,
  revoked_by_user_id     uuid,
  wiped_at               timestamptz,
  version                integer     not null default 1,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  constraint pk_device primary key (id),
  constraint uq_device_tenant_id unique (tenant_id, id),
  constraint uq_device_branch_id unique (tenant_id, branch_id, id),
  constraint fk_device_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint chk_device_active check (status not in ('ACTIVE','SUSPENDED') or paired_at is not null),
  constraint chk_device_suspended check ((status = 'SUSPENDED') = (suspended_at is not null)),
  constraint chk_device_revoked check ((status = 'REVOKED') = (revoked_at is not null)
                                       and (revoked_at is null or (revoke_reason is not null and length(trim(revoke_reason)) > 0)))
);
comment on table org.device is '[FR-ORG-007, FR-ORG-008, FR-ORG-009, BR-ORG-009, BR-ORG-011] A registered device slot bound to exactly one branch and one role mode (POS, WAITER, KDS, EXPO, ORDER_DISPLAY, KIOSK, EDGE_AGENT). PENDING_PAIRING → ACTIVE ⇄ SUSPENDED → REVOKED (terminal). Device profile settings (language, auto-lock, …) are CFG values at DEVICE scope (BR-ORG-010). Count limited per role mode by entitlement (FR-PLT-006).';
comment on column org.device.receipt_printer_id is 'Default receipt printer of a POS device (FR-ORG-008); same branch (composite FK).';
comment on column org.device.fingerprint is 'Device/browser fingerprint recorded at pairing (FR-ORG-007), used for anomaly detection only.';
comment on column org.device.wiped_at is 'Set when the device confirms the local wipe after uploading its unsynced outbox (BR-ORG-011).';
create trigger trg_device_touch before update on org.device for each row execute function core.touch_updated_at();
alter table org.device enable row level security;
alter table org.device force row level security;
create policy tenant_isolation on org.device
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table org.device_status (
  tenant_id              uuid        not null,
  device_id              uuid        not null,
  last_heartbeat_at      timestamptz not null,
  app_version            text,
  connectivity_mode      text        check (connectivity_mode in ('ONLINE','LAN_ONLY','DEVICE_ONLY')),
  outbox_size            integer     check (outbox_size >= 0),
  outbox_oldest_at       timestamptz,
  battery_percent        smallint    check (battery_percent between 0 and 100),
  lna_permission_state   text        not null default 'UNKNOWN' check (lna_permission_state in ('UNKNOWN','PROMPT','GRANTED','DENIED')),
  printer_status         jsonb       check (printer_status is null or jsonb_typeof(printer_status) = 'object'),
  updated_at             timestamptz not null default now(),
  constraint pk_device_status primary key (tenant_id, device_id),
  constraint fk_device_status_device foreign key (tenant_id, device_id) references org.device (tenant_id, id)
) with (fillfactor = 70);
comment on table org.device_status is '[FR-ORG-009, FR-SYN-001, FR-PLT-010] Latest heartbeat per device (one row, upserted). Heartbeats arrive every 30 s; the API writes this row at most once a minute or on change (HOT updates, fillfactor 70). ONLINE / STALE (> 2 min) / OFFLINE (> 10 min) is computed from last_heartbeat_at, never stored.';
comment on column org.device_status.lna_permission_state is 'Chrome Local Network Access permission for the edge agent host as last reported by the device (granted at pairing, Q-357). DENIED blocks LAN mode and shows in the go-live checklist.';
comment on column org.device_status.printer_status is 'Per-printer status reported via the agent: {"<printer_id>": "OK|ERROR|OFFLINE|PAPER_OUT"}.';
alter table org.device_status enable row level security;
alter table org.device_status force row level security;
create policy tenant_isolation on org.device_status
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table org.device_pairing_code (
  id                   uuid        not null,
  tenant_id            uuid        not null,
  branch_id            uuid        not null,
  device_id            uuid        not null,
  code_hash            bytea       not null,
  expires_at           timestamptz not null,
  used_at              timestamptz,
  failed_attempts      integer     not null default 0 check (failed_attempts >= 0),
  invalidated_at       timestamptz,
  created_by_user_id   uuid        not null,
  created_at           timestamptz not null default now(),
  constraint pk_device_pairing_code primary key (id),
  constraint fk_device_pairing_code_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id),
  constraint chk_device_pairing_code_ttl check (expires_at > created_at and expires_at <= created_at + interval '15 minutes')
);
comment on table org.device_pairing_code is '[FR-ORG-007, BR-ORG-008] One-time pairing code for a device slot: 8 characters, valid ≤ 15 minutes, single use. Only the SHA-256 of the normalised code is stored. Exchanged (via org.resolve_pairing_code) for an org.device_credential. Per-IP rate limiting (5 failures) is done in the API gateway.';
comment on column org.device_pairing_code.invalidated_at is 'Set when a newer code is generated for the same device or the slot is revoked.';
create unique index uq_device_pairing_code_live on org.device_pairing_code (code_hash) where used_at is null and invalidated_at is null;
alter table org.device_pairing_code enable row level security;
alter table org.device_pairing_code force row level security;
create policy tenant_isolation on org.device_pairing_code
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table org.device_credential (
  id                   uuid        not null,
  tenant_id            uuid        not null,
  branch_id            uuid        not null,
  device_id            uuid        not null,
  token_hash           bytea       not null,
  public_key           bytea       not null,
  issued_at            timestamptz not null default now(),
  rotate_after         timestamptz not null,
  revoked_at           timestamptz,
  revoke_reason        text        check (revoke_reason in ('ROTATED','DEVICE_REVOKED','DEVICE_REPAIRED','COMPROMISED')),
  constraint pk_device_credential primary key (id),
  constraint uq_device_credential_token unique (token_hash),
  constraint fk_device_credential_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id),
  constraint chk_device_credential_rotate check (rotate_after > issued_at and rotate_after <= issued_at + interval '30 days'),
  constraint chk_device_credential_revoked check ((revoked_at is null) = (revoke_reason is null))
);
comment on table org.device_credential is '[FR-ORG-007, FR-ORG-009, FR-IAM-008, ADR-012, BR-ORG-011] Device credential issued at pairing: opaque bearer token (only its SHA-256 stored) bound to device, branch and tenant, plus the device public key used to verify signed commands. Rotated every 30 days; a revoked credential is never accepted again. Resolved before any tenant context by org.resolve_device_credential().';
create unique index uq_device_credential_live on org.device_credential (tenant_id, device_id) where revoked_at is null;
alter table org.device_credential enable row level security;
alter table org.device_credential force row level security;
create policy tenant_isolation on org.device_credential
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table org.edge_agent (
  id                          uuid        not null,
  tenant_id                   uuid        not null,
  branch_id                   uuid        not null,
  device_id                   uuid        not null,
  hostname_label              text        not null check (hostname_label ~ '^[a-z0-9]{8,32}$'),
  lan_ip                      inet,
  lan_ip_reported_at          timestamptz,
  dns_status                  text        not null default 'PENDING' check (dns_status in ('PENDING','ACTIVE','ERROR')),
  certificate_serial          text,
  certificate_sha256          bytea,
  certificate_not_before      timestamptz,
  certificate_not_after       timestamptz,
  image_version               text,
  retired_at                  timestamptz,
  version                     integer     not null default 1,
  created_at                  timestamptz not null default now(),
  updated_at                  timestamptz not null default now(),
  constraint pk_edge_agent primary key (id),
  constraint uq_edge_agent_tenant_id unique (tenant_id, id),
  constraint uq_edge_agent_device unique (tenant_id, device_id),
  constraint uq_edge_agent_hostname unique (hostname_label),
  constraint fk_edge_agent_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id),
  constraint chk_edge_agent_cert check (certificate_not_after is null or certificate_not_after > certificate_not_before)
);
comment on table org.edge_agent is '[FR-SYN-001, FR-ORG-007, NFR-SEC-007, ADR-007] Identity of a branch edge agent (a device with role mode EDGE_AGENT): DNS label for wss://<hostname_label>.edge.<platform-domain>, reported LAN IP, DNS record status and certificate metadata (ACME DNS-01, publicly trusted, Q-357). The private key is never stored in the database. Sync state (cursors, command log, leases) belongs to syn. One active agent per branch in R1.';
comment on column org.edge_agent.hostname_label is 'Random DNS label (globally unique) of the agent host; never derived from tenant or branch names.';
comment on column org.edge_agent.certificate_not_after is 'Certificate expiry; renewal starts 30 days before, monitored by the platform ops view.';
create unique index uq_edge_agent_branch_active on org.edge_agent (tenant_id, branch_id) where retired_at is null;
create trigger trg_edge_agent_touch before update on org.edge_agent for each row execute function core.touch_updated_at();
alter table org.edge_agent enable row level security;
alter table org.edge_agent force row level security;
create policy tenant_isolation on org.edge_agent
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Printers and stations
-- ---------------------------------------------------------------------------
create table org.printer (
  id                    uuid        not null,
  tenant_id             uuid        not null,
  branch_id             uuid        not null,
  name                  text        not null check (length(trim(name)) > 0),
  connection_type       text        not null default 'NETWORK' check (connection_type in ('NETWORK','USB','BLUETOOTH')),
  network_host          text,
  network_port          integer     check (network_port between 1 and 65535),
  host_device_id        uuid,
  protocol              text        not null default 'ESC_POS' check (protocol in ('ESC_POS')),
  paper_width_mm        smallint    not null default 80 check (paper_width_mm in (58, 80)),
  bangla_render_mode    text        not null default 'RASTER' check (bangla_render_mode in ('RASTER','PRINTER_FONT')),
  role_kinds            text[]      not null default '{}'::text[]
                        check (role_kinds <@ array['RECEIPT','KOT','LABEL','REPORT']::text[]),
  is_active             boolean     not null default true,
  last_test_print_at    timestamptz,
  last_test_print_ok    boolean,
  archived_at           timestamptz,
  version               integer     not null default 1,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  constraint pk_printer primary key (id),
  constraint uq_printer_tenant_id unique (tenant_id, id),
  constraint uq_printer_branch_id unique (tenant_id, branch_id, id),
  constraint fk_printer_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_printer_host_device foreign key (tenant_id, branch_id, host_device_id) references org.device (tenant_id, branch_id, id),
  constraint chk_printer_connection check (
    (connection_type = 'NETWORK' and network_host is not null)
    or (connection_type in ('USB','BLUETOOTH') and host_device_id is not null)),
  constraint chk_printer_test check ((last_test_print_at is null) = (last_test_print_ok is null))
);
comment on table org.printer is '[FR-ORG-010, FR-INT-001, BR-ORG-012] Printer registry: connection (NETWORK ip:port; USB on the agent host; BLUETOOTH reserved R3), ESC/POS, 58/80 mm paper, roles. Bangla is rendered as raster images by the edge agent by default (Q-169, gate G-SITE). Live status comes from org.device_status.printer_status.';
comment on column org.printer.bangla_render_mode is 'RASTER (default: agent prints Bangla as GS v 0 raster images, printer fonts irrelevant, Q-169) | PRINTER_FONT (only for printers verified on site).';
comment on column org.printer.last_test_print_at is 'Last test print (EN + BN) through the agent; go-live checklist item 5 needs a successful test on every active printer (FR-PLT-016).';
comment on column org.printer.host_device_id is 'Device the printer is attached to (USB on the edge agent host or a POS); same branch.';
create trigger trg_printer_touch before update on org.printer for each row execute function core.touch_updated_at();
alter table org.printer enable row level security;
alter table org.printer force row level security;
create policy tenant_isolation on org.printer
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

alter table org.device add constraint fk_device_receipt_printer
  foreign key (tenant_id, branch_id, receipt_printer_id) references org.printer (tenant_id, branch_id, id);

create table org.station_type (
  id            uuid        not null,
  tenant_id     uuid        not null,
  code          text        not null check (code ~ '^[A-Z][A-Z0-9_]{0,23}$'),
  name          core.i18n_text not null,
  is_expo       boolean     not null default false,
  sort_order    integer     not null default 0,
  archived_at   timestamptz,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  constraint pk_station_type primary key (id),
  constraint uq_station_type_tenant_id unique (tenant_id, id),
  constraint uq_station_type_code unique (tenant_id, code),
  constraint fk_station_type_tenant foreign key (tenant_id) references plt.tenant (id)
);
comment on table org.station_type is '[FR-ORG-006, FR-KIT-001, BR-ORG-007] Tenant-wide list of preparation station types (e.g. GRILL, BAR, DESSERT, EXPO). Catalog products route to a station type; each branch maps each type to one active station.';
create trigger trg_station_type_touch before update on org.station_type for each row execute function core.touch_updated_at();
alter table org.station_type enable row level security;
alter table org.station_type force row level security;
create policy tenant_isolation on org.station_type
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table org.station (
  id                    uuid        not null,
  tenant_id             uuid        not null,
  branch_id             uuid        not null,
  station_type_id       uuid        not null,
  name                  core.i18n_text not null,
  output_mode           text        not null default 'KDS_AND_PRINT' check (output_mode in ('KDS_ONLY','PRINT_ONLY','KDS_AND_PRINT')),
  kot_printer_id        uuid,
  backup_printer_id     uuid,
  fallback_station_id   uuid,
  is_active             boolean     not null default true,
  sort_order            integer     not null default 0,
  archived_at           timestamptz,
  version               integer     not null default 1,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  constraint pk_station primary key (id),
  constraint uq_station_tenant_id unique (tenant_id, id),
  constraint uq_station_branch_id unique (tenant_id, branch_id, id),
  constraint fk_station_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_station_type foreign key (tenant_id, station_type_id) references org.station_type (tenant_id, id),
  constraint fk_station_kot_printer foreign key (tenant_id, branch_id, kot_printer_id) references org.printer (tenant_id, branch_id, id),
  constraint fk_station_backup_printer foreign key (tenant_id, branch_id, backup_printer_id) references org.printer (tenant_id, branch_id, id),
  constraint fk_station_fallback foreign key (tenant_id, branch_id, fallback_station_id) references org.station (tenant_id, branch_id, id),
  constraint chk_station_backup check (backup_printer_id is null or backup_printer_id <> kot_printer_id),
  constraint chk_station_fallback check (fallback_station_id is null or fallback_station_id <> id)
);
comment on column org.station.output_mode is 'How the station receives tickets (FR-KIT-006): KDS screen, printed KOT, or both. PRINT_ONLY and KDS_AND_PRINT need kot_printer_id (service-enforced, so a station can be created before its printer).';
comment on table org.station is '[FR-ORG-006, FR-KIT-001, BR-ORG-007, BR-ORG-012] A preparation station of a branch: its type, KOT printer, backup printer and fallback station (used for new items when deactivated, else NO_ROUTE). KDS devices bind via org.station_device. Each station needs a KDS or a KOT printer (dependency validation, FR-CFG-006). Several stations may share a printer (warning only).';
create unique index uq_station_type_per_branch on org.station (tenant_id, branch_id, station_type_id) where is_active and archived_at is null;
create trigger trg_station_touch before update on org.station for each row execute function core.touch_updated_at();
alter table org.station enable row level security;
alter table org.station force row level security;
create policy tenant_isolation on org.station
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table org.station_device (
  tenant_id    uuid        not null,
  branch_id    uuid        not null,
  station_id   uuid        not null,
  device_id    uuid        not null,
  created_at   timestamptz not null default now(),
  removed_at   timestamptz,
  constraint pk_station_device primary key (tenant_id, station_id, device_id),
  constraint fk_station_device_station foreign key (tenant_id, branch_id, station_id) references org.station (tenant_id, branch_id, id),
  constraint fk_station_device_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id)
);
comment on column org.station_device.removed_at is 'Set when the link is removed (app_runtime has no DELETE). NULL = active. Re-adding the same link clears it (upsert on the primary key); the change history is in aud.audit_entry.';
comment on table org.station_device is '[FR-ORG-006, FR-ORG-008, FR-KIT-002] Binding of KDS/EXPO devices to the stations they display (a KDS may show several stations in a small kitchen). Role mode must be KDS or EXPO (service-enforced).';
create index ix_station_device_device on org.station_device (tenant_id, device_id);
alter table org.station_device enable row level security;
alter table org.station_device force row level security;
create policy tenant_isolation on org.station_device
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Pre-tenant resolvers for device authentication. SECURITY DEFINER, owned by app_platform.
-- ---------------------------------------------------------------------------
create or replace function org.resolve_device_credential(p_token_hash bytea)
  returns table (tenant_id uuid, branch_id uuid, device_id uuid, role_mode text, device_status text,
                 credential_id uuid, rotate_after timestamptz, wiped_at timestamptz)
  language sql stable security definer
  set search_path = pg_catalog, org
as $$
  select c.tenant_id, c.branch_id, c.device_id, d.role_mode, d.status, c.id, c.rotate_after, d.wiped_at
  from org.device_credential c
  join org.device d on d.tenant_id = c.tenant_id and d.id = c.device_id
  where c.token_hash = p_token_hash
    and (c.revoked_at is null or (c.revoke_reason = 'DEVICE_REVOKED' and d.wiped_at is null))
$$;
comment on function org.resolve_device_credential(bytea) is 'Maps the SHA-256 of a presented device token to tenant, branch, device, role mode and status before any tenant context exists (ADR-012). Unknown, rotated or compromised credentials return no row (401). A credential revoked with the device (device_status = REVOKED, not yet wiped) still resolves so the API can answer DEVICE_REVOKED to everything except the final outbox upload and the wipe acknowledgement (BR-ORG-011); after wiped_at it never resolves again. SECURITY DEFINER owned by app_platform.';
alter function org.resolve_device_credential(bytea) owner to app_platform;
revoke all on function org.resolve_device_credential(bytea) from public;

create or replace function org.resolve_pairing_code(p_code_hash bytea)
  returns table (tenant_id uuid, branch_id uuid, device_id uuid, pairing_code_id uuid, expires_at timestamptz)
  language sql stable security definer
  set search_path = pg_catalog, org
as $$
  select p.tenant_id, p.branch_id, p.device_id, p.id, p.expires_at
  from org.device_pairing_code p
  where p.code_hash = p_code_hash and p.used_at is null and p.invalidated_at is null and p.expires_at > now()
$$;
comment on function org.resolve_pairing_code(bytea) is 'Maps the SHA-256 of an entered pairing code to its device slot before any tenant context exists (FR-ORG-007). Only live codes (unused, not invalidated, not expired) resolve; everything else is PAIRING_CODE_INVALID. The exchange itself then runs in the tenant context. SECURITY DEFINER owned by app_platform.';
alter function org.resolve_pairing_code(bytea) owner to app_platform;
revoke all on function org.resolve_pairing_code(bytea) from public;

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
grant usage on schema org to app_runtime, app_platform, app_readonly;
grant select, insert, update on all tables in schema org to app_runtime;
grant select on all tables in schema org to app_readonly;
revoke select on org.device_pairing_code, org.device_credential from app_readonly;  -- credential hashes: runtime only
grant all on all tables in schema org to app_platform;
grant execute on function org.resolve_device_credential(bytea), org.resolve_pairing_code(bytea) to app_runtime;
