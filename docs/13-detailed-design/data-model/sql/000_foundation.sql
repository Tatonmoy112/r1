-- =============================================================================
-- 000_foundation.sql — shared database foundation (schema core)
-- Phase 2 / D-02 · Conventions: ../../design-conventions.md
-- Target: PostgreSQL 18 (validated on PGlite). Loaded first; no FKs to later files.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- Roles (NOLOGIN in the design; deployment creates LOGIN users as members)
-- ---------------------------------------------------------------------------
do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'app_runtime') then
    create role app_runtime nologin;          -- API + worker, subject to RLS
  end if;
  if not exists (select 1 from pg_roles where rolname = 'app_platform') then
    create role app_platform nologin bypassrls; -- platform console, outbox relay, QR token resolver (audited)
  end if;
  if not exists (select 1 from pg_roles where rolname = 'app_readonly') then
    create role app_readonly nologin;         -- reporting replica reads, subject to RLS
  end if;
  if not exists (select 1 from pg_roles where rolname = 'app_migrator') then
    create role app_migrator nologin;         -- migration job: owns the schemas and tables, NO BYPASSRLS (CR-007);
  end if;                                     -- FORCE ROW LEVEL SECURITY applies to it, so backfills set app.tenant_id
end $$;

create schema if not exists core;
comment on schema core is 'Shared infrastructure used by every bounded context: tenant context, domains, triggers, transactional outbox, idempotency store. [ADR-003, ADR-008, ADR-010]';

-- ---------------------------------------------------------------------------
-- Tenant context (ADR-003). Fail-closed: unset => NULL => no rows visible.
-- ---------------------------------------------------------------------------
create or replace function core.current_tenant() returns uuid
  language sql stable parallel safe
as $$ select nullif(current_setting('app.tenant_id', true), '')::uuid $$;
comment on function core.current_tenant() is 'Tenant of the current transaction, from SET LOCAL app.tenant_id. Returns NULL when unset, so RLS policies match no rows (fail-closed). [NFR-SEC-001, ADR-003]';

create or replace function core.current_branch() returns uuid
  language sql stable parallel safe
as $$ select nullif(current_setting('app.branch_id', true), '')::uuid $$;
comment on function core.current_branch() is 'Branch context of the current request (device binding or selected branch). Used for defaults and checks in the application; RLS is tenant-level in R1 (Q-302).';

-- ---------------------------------------------------------------------------
-- Domains
-- ---------------------------------------------------------------------------
create domain core.i18n_text as jsonb
  check (jsonb_typeof(value) = 'object' and value ? 'en' and jsonb_typeof(value -> 'en') = 'string');
comment on domain core.i18n_text is 'Localized text: {"en": "...", "bn": "..."}; "en" required, other locales optional. [NFR-L10N-001, FR-CAT-003]';

create domain core.money_minor as bigint;
comment on domain core.money_minor is 'Money in integer minor units (poisha for BDT). Never float/numeric. [ADR-009, FR-PRC-011]';

create domain core.currency_code as char(3) check (value ~ '^[A-Z]{3}$');
comment on domain core.currency_code is 'ISO 4217 currency code; BDT in R1. [D1]';

create domain core.percent as numeric(6,3) check (value >= 0 and value <= 100);
comment on domain core.percent is 'Percentage rate, e.g. 5.000 = 5%. [FR-PRC-003]';

create domain core.channel as text
  check (value in ('QR','KIOSK','POS','WAITER','ONLINE','PHONE','AGGREGATOR'));
comment on domain core.channel is 'Ordering channel (canonical enumeration). [FR-ORD-001]';

create domain core.fulfillment_type as text
  check (value in ('DINE_IN','TAKEAWAY','SCHEDULED_PICKUP','DELIVERY','CURBSIDE','ROOM_SERVICE'));
comment on domain core.fulfillment_type is 'Fulfillment type (canonical); CURBSIDE and ROOM_SERVICE reserved for R4. [FR-ORD-022]';

-- ---------------------------------------------------------------------------
-- Trigger functions
-- ---------------------------------------------------------------------------
create or replace function core.touch_updated_at() returns trigger
  language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end $$;
comment on function core.touch_updated_at() is 'BEFORE UPDATE trigger: maintains updated_at on mutable tables.';

create or replace function core.forbid_update_delete() returns trigger
  language plpgsql
as $$
begin
  -- The only exception: a retention or training-data purge run by app_platform with the purge flag set
  -- (retention-and-partitioning.md). Business corrections are always reversing records.
  if tg_op = 'DELETE'
     and current_setting('app.retention_purge', true) = 'on'
     and pg_has_role(current_user, 'app_platform', 'MEMBER') then
    return old;
  end if;
  raise exception 'APPEND_ONLY: % on %.% is not allowed; write a reversing record instead', tg_op, tg_table_schema, tg_table_name
    using errcode = 'P0001';
end $$;
comment on function core.forbid_update_delete() is 'BEFORE UPDATE OR DELETE trigger for append-only financial and audit tables. UPDATE is always rejected; DELETE only by app_platform with SET LOCAL app.retention_purge = on (retention jobs after the retention period, training-data purge FR-PLT-016). [ADR-009, FR-BIL-006, FR-AUD-001, BR-AUD-001, BR-AUD-007]';

-- ---------------------------------------------------------------------------
-- Transactional outbox (ADR-010). Written in the same transaction as the state change.
-- ---------------------------------------------------------------------------
create table core.outbox_event (
  id                uuid        not null,
  tenant_id         uuid,                                   -- NULL only for platform-level events
  branch_id         uuid,
  event_type        text        not null check (event_type ~ '^[a-z_]+\.[a-z_]+\.[a-z_]+$'),
  event_version     integer     not null default 1 check (event_version >= 1),
  aggregate_type    text        not null,
  aggregate_id      uuid        not null,
  aggregate_version integer     not null check (aggregate_version >= 1),
  occurred_at       timestamptz not null,
  correlation_id    uuid,
  causation_id      uuid,
  payload           jsonb       not null,
  created_at        timestamptz not null default now(),
  published_at      timestamptz,
  publish_attempts  integer     not null default 0,
  last_error        text,
  constraint pk_outbox_event primary key (id)
);
comment on table core.outbox_event is '[NFR-REL-001, ADR-010, FR-PLT-010] Transactional outbox: domain events written atomically with state changes and relayed to BullMQ/realtime by the worker (app_platform). Envelope = events/envelope.schema.json.';
comment on column core.outbox_event.tenant_id is 'Owning tenant; ref plt.tenant (no FK: core loads first). NULL only for platform-level events.';
comment on column core.outbox_event.aggregate_version is 'Version of the aggregate after the change; consumers use it to drop duplicates and detect gaps (ADR-011).';
comment on column core.outbox_event.published_at is 'Set by the relay after successful publish; NULL = pending.';
create index ix_outbox_event_pending on core.outbox_event (created_at) where published_at is null;
create index ix_outbox_event_aggregate on core.outbox_event (aggregate_type, aggregate_id, aggregate_version);

alter table core.outbox_event enable row level security;
alter table core.outbox_event force row level security;
create policy tenant_isolation on core.outbox_event
  using (tenant_id = core.current_tenant())
  with check (tenant_id = core.current_tenant());

-- Dead-letter record for events that exhausted retries (CAND-10: DLQ view + replay, FR-PLT-010)
create table core.outbox_dead_letter (
  id               uuid        not null,
  outbox_event_id  uuid        not null,
  tenant_id        uuid,
  consumer         text        not null,
  failed_at        timestamptz not null default now(),
  error            text        not null,
  replayed_at      timestamptz,
  replayed_by_user_id uuid,
  constraint pk_outbox_dead_letter primary key (id),
  constraint fk_outbox_dead_letter_event foreign key (outbox_event_id) references core.outbox_event (id)
);
comment on table core.outbox_dead_letter is '[FR-PLT-010, CAND-10] Events a consumer could not process after retries; platform operators view and replay them (permission platform.event.replay, audited). Platform-only (app_platform).';
alter table core.outbox_dead_letter enable row level security;
alter table core.outbox_dead_letter force row level security;
create policy tenant_isolation on core.outbox_dead_letter
  using (tenant_id = core.current_tenant())
  with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Idempotency store (ADR-008, NFR-REL-002): same key + same body => same response, for >= 72 h.
-- ---------------------------------------------------------------------------
create table core.idempotency_record (
  tenant_id         uuid        not null,
  principal_id      uuid        not null,                 -- user, device or guest-session principal
  idempotency_key   uuid        not null,
  operation_id      text        not null,                 -- OpenAPI operationId
  request_hash      bytea       not null,                 -- SHA-256 of canonical request body
  status            text        not null default 'IN_PROGRESS' check (status in ('IN_PROGRESS','COMPLETED')),
  response_status   integer,
  response_body     jsonb,
  created_at        timestamptz not null default now(),
  completed_at      timestamptz,
  expires_at        timestamptz not null default now() + interval '72 hours',
  constraint pk_idempotency_record primary key (tenant_id, principal_id, idempotency_key),
  constraint chk_idempotency_record_completed check (status = 'IN_PROGRESS' or (response_status is not null and completed_at is not null)),
  constraint chk_idempotency_record_retention check (expires_at >= created_at + interval '72 hours')
);
comment on table core.idempotency_record is '[FR-ORD-002, NFR-REL-002, ADR-008, CAND-18] Stored outcome per Idempotency-Key. Same key + different request_hash => 422 IDEMPOTENCY_KEY_REUSED; IN_PROGRESS => 409 REQUEST_IN_PROGRESS. Retained >= 72 h, then purged by a retention job (app_platform).';
comment on column core.idempotency_record.idempotency_key is 'Client-supplied Idempotency-Key (= commandId for offline commands, sync/command-envelope.schema.json).';
create index ix_idempotency_record_expires on core.idempotency_record (expires_at);

alter table core.idempotency_record enable row level security;
alter table core.idempotency_record force row level security;
create policy tenant_isolation on core.idempotency_record
  using (tenant_id = core.current_tenant())
  with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Consumer inbox (ADR-010, ADR-011): at-least-once delivery => idempotent consumers.
-- ---------------------------------------------------------------------------
create table core.consumer_inbox (
  tenant_id     uuid        not null,
  consumer      text        not null check (consumer ~ '^[a-z][a-z0-9_.-]+$'),
  event_id      uuid        not null,
  event_type    text        not null,
  processed_at  timestamptz not null default now(),
  constraint pk_consumer_inbox primary key (tenant_id, consumer, event_id)
);
comment on table core.consumer_inbox is '[NFR-REL-001, ADR-010, ADR-011] Inbox for idempotent event consumers (kitchen routing, notifications, sync fan-out, …). A consumer inserts (consumer, event_id) in the same transaction as its effect; a redelivered event hits the primary key and is skipped. Reporting projections use rpt.processed_event instead. Retention class E: 30 days, purged by app_platform.';
comment on column core.consumer_inbox.consumer is 'Stable consumer name, e.g. kitchen.ticket-router, notifications.dispatcher.';
create index ix_consumer_inbox_processed on core.consumer_inbox (processed_at);

alter table core.consumer_inbox enable row level security;
alter table core.consumer_inbox force row level security;
create policy tenant_isolation on core.consumer_inbox
  using (tenant_id = core.current_tenant())
  with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
grant usage on schema core to app_runtime, app_platform, app_readonly;
grant execute on all functions in schema core to app_runtime, app_platform, app_readonly;
grant select, insert on core.outbox_event to app_runtime;
grant select, insert, update on core.idempotency_record to app_runtime;
grant select, insert on core.consumer_inbox to app_runtime;
grant select on all tables in schema core to app_readonly;
grant all on all tables in schema core to app_platform;
