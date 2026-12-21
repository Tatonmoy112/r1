-- =============================================================================
-- 070_syn.sql — SYN Offline & sync (schema syn)
-- Phase 2 / D-02 · Conventions: ../../design-conventions.md · Doc: ../syn.md
-- Owns: edge-agent sync state, device command log (offline command intake), sync cursors,
--       conflict cases (manager review queue), order-number leases, invoice-counter mirror,
--       offline extensions, connectivity episodes, edge-agent releases and updates.
-- Not here: edge-agent identity / DNS / certificate (org.edge_agent), heartbeats (org.device_status),
--           idempotency outcomes (core.idempotency_record), print jobs (kit), invoice series (bil).
-- =============================================================================

create schema if not exists syn;
comment on schema syn is 'SYN Offline & sync: command intake log, per-device cursors, conflict review queue, offline number leases, invoice-counter mirror, offline guardrail extensions, edge-agent sync state and updates. [FR-SYN-001..012, BR-SYN-001..021, ADR-007]';

-- ---------------------------------------------------------------------------
-- Edge-agent sync state (one row per agent; identity lives in org.edge_agent)
-- ---------------------------------------------------------------------------
create table syn.edge_agent_sync_state (
  tenant_id                  uuid        not null,
  edge_agent_id              uuid        not null,
  branch_id                  uuid        not null,
  connectivity_mode          text        not null default 'ONLINE' check (connectivity_mode in ('ONLINE','LAN_ONLY','DEVICE_ONLY')),
  upstream_queue_depth       integer     not null default 0 check (upstream_queue_depth >= 0),
  upstream_oldest_at         timestamptz,
  replay_status              text        not null default 'IDLE' check (replay_status in ('IDLE','REPLAYING','STUCK')),
  replay_started_at          timestamptz,
  replay_completed_at        timestamptz,
  last_upload_at             timestamptz,
  catalog_version_applied    bigint,
  config_version_applied     bigint,
  print_queue_depth          integer     not null default 0 check (print_queue_depth >= 0),
  disk_free_percent          smallint    check (disk_free_percent between 0 and 100),
  updated_at                 timestamptz not null default now(),
  constraint pk_edge_agent_sync_state primary key (tenant_id, edge_agent_id),
  constraint fk_edge_agent_sync_state_agent foreign key (tenant_id, edge_agent_id) references org.edge_agent (tenant_id, id),
  constraint fk_edge_agent_sync_state_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint chk_edge_agent_sync_state_queue check ((upstream_queue_depth = 0) = (upstream_oldest_at is null))
);
comment on table syn.edge_agent_sync_state is '[FR-SYN-004, FR-SYN-008, FR-SYN-011, FR-SYN-012, BR-SYN-017] Sync-side state of a branch edge agent, upserted from its telemetry: upstream (LAN_ONLY) queue depth and oldest command, replay progress, applied catalog/config versions, print queue. Heartbeat time and app version are on org.device_status, not repeated here. Drives the sync dashboard and alerts (replay stuck > 30 min after reconnect, offline-and-sync §11). Agent updates are applied only with an empty upstream queue (BR-SYN-017).';
comment on column syn.edge_agent_sync_state.replay_status is 'IDLE | REPLAYING | STUCK (oldest command not acknowledged 30 min after reconnect → alert).';
create trigger trg_edge_agent_sync_state_touch before update on syn.edge_agent_sync_state for each row execute function core.touch_updated_at();
alter table syn.edge_agent_sync_state enable row level security;
alter table syn.edge_agent_sync_state force row level security;
create policy tenant_isolation on syn.edge_agent_sync_state
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Device command log: one row per command envelope received (online, replayed or relayed)
-- ---------------------------------------------------------------------------
create table syn.device_command_log (
  id                        uuid        not null,
  tenant_id                 uuid        not null,
  branch_id                 uuid        not null,
  device_id                 uuid        not null,
  user_id                   uuid,
  device_user_session_id    uuid,
  seq                       bigint      not null check (seq >= 1),
  command_type              text        not null check (command_type ~ '^[a-z]+_[a-zA-Z]+$'),
  aggregate_type            text,
  aggregate_id              uuid,
  base_version              integer,
  depends_on                uuid[],
  connectivity_mode         text        not null check (connectivity_mode in ('ONLINE','LAN_ONLY','DEVICE_ONLY')),
  path                      text        not null check (path in ('DIRECT','VIA_AGENT')),
  relayed_by_edge_agent_id  uuid,
  agent_applied_at          timestamptz,
  app_version               text,
  approval_id               uuid,
  client_created_at         timestamptz not null,
  received_at               timestamptz not null default now(),
  business_day_id           uuid,
  outcome                   text        not null check (outcome in ('APPLIED','APPLIED_WITH_CONFLICT','REJECTED')),
  result_code               text,
  response_status           integer     check (response_status between 100 and 599),
  payload_sha256            bytea       not null check (length(payload_sha256) = 32),
  payload                   jsonb,
  is_actor_revoked          boolean     not null default false,
  is_training               boolean     not null default false,
  created_at                timestamptz not null default now(),
  constraint pk_device_command_log primary key (id),
  constraint uq_device_command_log_tenant_id unique (tenant_id, id),
  constraint uq_device_command_log_seq unique (tenant_id, device_id, seq),
  constraint fk_device_command_log_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id),
  constraint fk_device_command_log_user foreign key (tenant_id, user_id) references iam.app_user (tenant_id, id),
  constraint fk_device_command_log_session foreign key (tenant_id, device_user_session_id) references iam.device_user_session (tenant_id, id),
  constraint fk_device_command_log_agent foreign key (tenant_id, relayed_by_edge_agent_id) references org.edge_agent (tenant_id, id),
  constraint fk_device_command_log_approval foreign key (tenant_id, approval_id) references iam.approval (tenant_id, id),
  constraint chk_device_command_log_path check ((path = 'VIA_AGENT') = (relayed_by_edge_agent_id is not null)),
  constraint chk_device_command_log_agent_applied check (agent_applied_at is null or path = 'VIA_AGENT'),
  constraint chk_device_command_log_rejected check (outcome <> 'REJECTED' or result_code is not null)
);
comment on table syn.device_command_log is '[FR-SYN-003, FR-SYN-004, FR-SYN-008, BR-SYN-004, BR-SYN-005, BR-SYN-012, BR-SYN-013, BR-SYN-020, BR-SYN-021, ADR-008] Append-only intake log of device command envelopes (sync/command-envelope.schema.json): id = commandId = Idempotency-Key (unique per tenant), per-device seq (unique, applied in order), operationId, both device time and server receive time, path (direct or relayed by the agent) and the outcome. Written once, in its final state: in the command''s own transaction when applied, in a separate transaction when rejected. A duplicate envelope finds the existing row and core.idempotency_record and changes nothing (FR-SYN-008 AC-3). Kept 90 days, then purged by the retention job.';
comment on column syn.device_command_log.id is '= commandId of the envelope (= Idempotency-Key, UUIDv7 from the device).';
comment on column syn.device_command_log.seq is 'Monotonic per-device sequence (envelope seq). The cloud applies a device''s commands in seq order; a gap holds later commands until the missing one arrives or the device reports it lost (syn.sync_cursor stream COMMAND_SEQ).';
comment on column syn.device_command_log.command_type is 'OpenAPI operationId of the command (e.g. ord_submitOrder); the same business contract online and offline (design-conventions §4).';
comment on column syn.device_command_log.client_created_at is 'Device clock at creation (envelope createdAt). Authorization of replayed commands uses the actor''s permissions as of this time (BR-SYN-020).';
comment on column syn.device_command_log.business_day_id is 'Business day assigned on the device/agent (ref csh.business_day, cross-context, no FK); used instead of raw timestamps for day assignment (offline-and-sync §5.2).';
comment on column syn.device_command_log.outcome is 'APPLIED | APPLIED_WITH_CONFLICT (a syn.conflict_case was raised) | REJECTED (malformed or impossible; also raises a REJECTED_COMMAND conflict case, never dropped silently).';
comment on column syn.device_command_log.payload is 'Command payload kept for conflict review (both versions). Customer PII is masked; purged with the row after 90 days.';
comment on column syn.device_command_log.is_actor_revoked is 'TRUE when the user was revoked or deactivated after client_created_at: the command is accepted as fact and flagged for review (BR-SYN-021, CAND-17).';
create index ix_device_command_log_device_seq on syn.device_command_log (tenant_id, device_id, seq desc);
create index ix_device_command_log_aggregate on syn.device_command_log (tenant_id, aggregate_type, aggregate_id) where aggregate_id is not null;
create index ix_device_command_log_received on syn.device_command_log (received_at);
create trigger trg_device_command_log_append_only before update or delete on syn.device_command_log
  for each row execute function core.forbid_update_delete();
alter table syn.device_command_log enable row level security;
alter table syn.device_command_log force row level security;
create policy tenant_isolation on syn.device_command_log
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Sync cursors per device and stream
-- ---------------------------------------------------------------------------
create table syn.sync_cursor (
  tenant_id            uuid        not null,
  device_id            uuid        not null,
  stream               text        not null check (stream in
                         ('CATALOG','CONFIG','AVAILABILITY','STAFF','OPEN_ORDERS','NOTIFICATIONS','COMMAND_SEQ')),
  applied_version      bigint      not null default 0 check (applied_version >= 0),
  applied_at           timestamptz,
  full_snapshot_at     timestamptz,
  gap_detected_at      timestamptz,
  updated_at           timestamptz not null default now(),
  constraint pk_sync_cursor primary key (tenant_id, device_id, stream),
  constraint fk_sync_cursor_device foreign key (tenant_id, device_id) references org.device (tenant_id, id)
);
comment on table syn.sync_cursor is '[FR-SYN-010, FR-SYN-011, FR-NTF-001, BR-SYN-005, BR-SYN-015] Position of one device (or edge agent) in each sync stream: the catalog version (CAT), config version (cfg.config_version), sold-out stream, staff/PIN-verifier set, open orders, notifications, and COMMAND_SEQ = highest contiguous command seq applied from the device. Cursors only move forward (BR-SYN-015, trigger guard); a device too far behind gets a full snapshot and its cursor reset with full_snapshot_at (FR-SYN-010 AC-2).';
comment on column syn.sync_cursor.gap_detected_at is 'COMMAND_SEQ only: set while a seq gap holds later commands (alert after 30 min).';

create or replace function syn.guard_cursor_forward() returns trigger
  language plpgsql
as $$
begin
  if new.applied_version < old.applied_version and new.full_snapshot_at is not distinct from old.full_snapshot_at then
    raise exception 'SYNC_CURSOR_BACKWARDS: % % cannot move from % to % without a full snapshot',
      new.device_id, new.stream, old.applied_version, new.applied_version using errcode = 'P0001';
  end if;
  new.updated_at := now();
  return new;
end $$;
comment on function syn.guard_cursor_forward() is 'BEFORE UPDATE trigger on syn.sync_cursor: a cursor never moves backwards except together with a new full snapshot (BR-SYN-015).';
create trigger trg_sync_cursor_forward before update on syn.sync_cursor for each row execute function syn.guard_cursor_forward();
alter table syn.sync_cursor enable row level security;
alter table syn.sync_cursor force row level security;
create policy tenant_isolation on syn.sync_cursor
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Conflict cases (manager review queue, FR-SYN-009)
-- ---------------------------------------------------------------------------
create table syn.conflict_case (
  id                        uuid        not null,
  tenant_id                 uuid        not null,
  branch_id                 uuid        not null,
  business_day_id           uuid,
  kind                      text        not null check (kind in (
                              'AVAILABILITY_MISMATCH','PRICE_MISMATCH','CONCURRENT_EDIT','LIMIT_EXCEEDED','UNVERIFIED_PAYMENT',
                              'DUPLICATE_SUSPECT','REJECTED_COMMAND','REVOKED_ACTOR','SESSION_CONFLICT','NUMBER_COLLISION',
                              'SHIFT_RECONCILIATION')),
  severity                  text        not null check (severity in ('INFO','REVIEW')),
  is_money_involved         boolean     not null default false,
  status                    text        not null default 'OPEN' check (status in ('OPEN','RESOLVED')),
  command_id                uuid,
  device_id                 uuid,
  actor_user_id             uuid,
  aggregate_type            text,
  aggregate_id              uuid,
  details                   jsonb       not null default '{}'::jsonb check (jsonb_typeof(details) = 'object'),
  variance_minor            bigint,
  currency                  core.currency_code,
  suggested_action          text,
  resolution                text        check (resolution in ('ACCEPTED','ACKNOWLEDGED','CORRECTED','MERGED','ESCALATED')),
  resolution_note           text,
  resolution_command_id     uuid,
  resolved_by_user_id       uuid,
  resolved_at               timestamptz,
  is_training               boolean     not null default false,
  version                   integer     not null default 1,
  created_at                timestamptz not null default now(),
  updated_at                timestamptz not null default now(),
  constraint pk_conflict_case primary key (id),
  constraint uq_conflict_case_tenant_id unique (tenant_id, id),
  constraint fk_conflict_case_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_conflict_case_device foreign key (tenant_id, device_id) references org.device (tenant_id, id),
  constraint fk_conflict_case_actor foreign key (tenant_id, actor_user_id) references iam.app_user (tenant_id, id),
  constraint fk_conflict_case_resolved_by foreign key (tenant_id, resolved_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_conflict_case_resolved check (
    (status = 'OPEN' and resolved_at is null and resolution is null and resolved_by_user_id is null)
    or (status = 'RESOLVED' and resolved_at is not null and resolution is not null and resolved_by_user_id is not null)),
  constraint chk_conflict_case_ack check (resolution <> 'ACKNOWLEDGED' or severity = 'INFO'),
  constraint chk_conflict_case_variance check ((variance_minor is null) = (currency is null)),
  constraint chk_conflict_case_price check (kind <> 'PRICE_MISMATCH' or variance_minor is not null),
  constraint chk_conflict_case_note check (resolution is null or resolution = 'ACKNOWLEDGED' or length(trim(coalesce(resolution_note, ''))) > 0)
);
comment on table syn.conflict_case is '[FR-SYN-008, FR-SYN-009, BR-SYN-012, BR-SYN-014, BR-SYN-019, BR-SYN-021, FR-CSH-008, Q-305, Q-404, CAND-04, CAND-17] Manager review queue entry for a discrepancy found when offline work is replayed: OPEN → RESOLVED with resolution, user and note (audited). Any OPEN case of the branch blocks business-day close (BR-SYN-019); INFO cases (e.g. AVAILABILITY_MISMATCH) may be bulk-acknowledged. PRICE_MISMATCH keeps the device snapshot price and records the pricing variance (variance_minor, device − server, CAND-04).';
comment on column syn.conflict_case.kind is 'FR-SYN-009 classes plus the offline-and-sync §7 cases: REVOKED_ACTOR (BR-SYN-021), SESSION_CONFLICT (two sessions on one table), NUMBER_COLLISION (display number reassigned, original kept as offline number), SHIFT_RECONCILIATION (provisional Z changed after sync).';
comment on column syn.conflict_case.severity is 'INFO = informational, may be bulk-acknowledged (resolution ACKNOWLEDGED); REVIEW = needs a decision with a note.';
comment on column syn.conflict_case.is_money_involved is 'TRUE when resolution affects money (price, payment, cash): requires SUPERVISOR or above (SoD-6) and sync.conflict.resolve.';
comment on column syn.conflict_case.command_id is 'Command that raised the case (syn.device_command_log.id). No FK: the command log is purged after 90 days, the case is kept with the business day; the facts needed for review are copied into details.';
comment on column syn.conflict_case.business_day_id is 'Business day the case blocks (ref csh.business_day, cross-context, no FK).';
comment on column syn.conflict_case.aggregate_id is 'Affected aggregate (cross-context ref, no FK), e.g. ord.order, pay.payment, csh.shift.';
comment on column syn.conflict_case.details is 'Both versions and context: {"device": {…}, "cloud": {…}, "rules_version": "…", "actor_revoked_at": "…"}.';
comment on column syn.conflict_case.variance_minor is 'PRICE_MISMATCH: device total − server recomputation in poisha (e.g. −3000 for ৳350 vs ৳380); feeds the pricing variance report.';
comment on column syn.conflict_case.resolution_command_id is 'Correcting command issued by the resolver (Idempotency-Key), if any (resolution CORRECTED / MERGED).';
create index ix_conflict_case_open on syn.conflict_case (tenant_id, branch_id, business_day_id) where status = 'OPEN';
create index ix_conflict_case_branch_time on syn.conflict_case (tenant_id, branch_id, created_at desc);
create trigger trg_conflict_case_touch before update on syn.conflict_case for each row execute function core.touch_updated_at();
alter table syn.conflict_case enable row level security;
alter table syn.conflict_case force row level security;
create policy tenant_isolation on syn.conflict_case
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Offline order-number leases (FR-SYN-006, FR-ORD-016)
-- ---------------------------------------------------------------------------
create table syn.number_lease (
  id                  uuid        not null,
  tenant_id           uuid        not null,
  branch_id           uuid        not null,
  business_day_id     uuid        not null,
  holder_device_id    uuid        not null,
  parent_lease_id     uuid,
  range_start         integer     not null check (range_start >= 1),
  range_end           integer     not null,
  display_prefix      text        not null default 'A' check (display_prefix ~ '^[A-Z0-9]{1,3}$'),
  status              text        not null default 'ACTIVE' check (status in ('ACTIVE','EXHAUSTED','RELEASED')),
  last_used_number    integer,
  allocated_at        timestamptz not null default now(),
  released_at         timestamptz,
  version             integer     not null default 1,
  updated_at          timestamptz not null default now(),
  constraint pk_number_lease primary key (id),
  constraint uq_number_lease_tenant_id unique (tenant_id, id),
  constraint fk_number_lease_device foreign key (tenant_id, branch_id, holder_device_id) references org.device (tenant_id, branch_id, id),
  constraint fk_number_lease_parent foreign key (tenant_id, parent_lease_id) references syn.number_lease (tenant_id, id),
  constraint chk_number_lease_range check (range_end >= range_start),
  constraint chk_number_lease_used check (last_used_number is null or last_used_number between range_start and range_end),
  constraint chk_number_lease_released check ((status = 'RELEASED') = (released_at is not null))
);
comment on table syn.number_lease is '[FR-SYN-006, FR-ORD-016, BR-SYN-009, BR-ORD-023, BR-ORD-024] Block of offline display/kitchen order numbers leased per business day to the edge agent (e.g. 5000–5999) or sub-leased by the agent to a POS device for DEVICE_ONLY (parent_lease_id). Not used while ONLINE; unused numbers are released at day close (gaps expected). When a lease is exhausted the device falls back to a device-prefixed number. Order numbers are never invoice numbers.';
comment on column syn.number_lease.holder_device_id is 'Holder: the edge agent''s device (role EDGE_AGENT) or a POS device; same branch.';
comment on column syn.number_lease.business_day_id is 'Business day the lease belongs to (ref csh.business_day, cross-context, no FK).';
comment on column syn.number_lease.display_prefix is 'Prefix that makes the offline origin visible, e.g. A-5023 (offline-and-sync §9).';
create index ix_number_lease_active on syn.number_lease (tenant_id, branch_id, business_day_id) where status = 'ACTIVE';
create trigger trg_number_lease_touch before update on syn.number_lease for each row execute function core.touch_updated_at();
alter table syn.number_lease enable row level security;
alter table syn.number_lease force row level security;
create policy tenant_isolation on syn.number_lease
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Invoice-counter mirror per register series (Q-116 · G-TAX, FR-SYN-006 AC-4..6)
-- ---------------------------------------------------------------------------
create table syn.invoice_counter_mirror (
  tenant_id             uuid        not null,
  branch_id             uuid        not null,
  invoice_series_id     uuid        not null,
  register_id           uuid        not null,
  reporter_kind         text        not null check (reporter_kind in ('DEVICE','AGENT')),
  reporter_device_id    uuid        not null,
  last_issued_seq       bigint      not null check (last_issued_seq >= 0),
  last_issued_at        timestamptz,
  reported_at           timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  constraint pk_invoice_counter_mirror primary key (tenant_id, invoice_series_id, reporter_device_id),
  constraint fk_invoice_counter_mirror_device foreign key (tenant_id, branch_id, reporter_device_id) references org.device (tenant_id, branch_id, id)
);
comment on table syn.invoice_counter_mirror is '[FR-SYN-006, BR-BIL-012, Q-116, R-502] Last invoice sequence of a register''s invoice series as reported by the issuing POS device (DEVICE) and by the edge agent''s mirror (AGENT). The cloud value is the highest issued invoice in bil. On re-pair the next number is max(cloud, agent, device) + 1 (FR-SYN-006 AC-5); if none can be recovered, issuing is blocked until a manager opens a new sub-series in bil (AC-6). Values only move forward (trigger guard). Training invoices never consume a number, so never appear here.';
comment on column syn.invoice_counter_mirror.invoice_series_id is 'ref bil.invoice_series (cross-context, no FK).';
comment on column syn.invoice_counter_mirror.register_id is 'ref csh.register (cross-context, no FK).';

create or replace function syn.guard_counter_forward() returns trigger
  language plpgsql
as $$
begin
  if new.last_issued_seq < old.last_issued_seq then
    raise exception 'INVOICE_COUNTER_BACKWARDS: series % reporter % cannot go from % to %',
      new.invoice_series_id, new.reporter_device_id, old.last_issued_seq, new.last_issued_seq using errcode = 'P0001';
  end if;
  new.updated_at := now();
  return new;
end $$;
comment on function syn.guard_counter_forward() is 'BEFORE UPDATE trigger on syn.invoice_counter_mirror: a mirrored invoice counter never decreases (gap-free series, BR-BIL-012).';
create trigger trg_invoice_counter_mirror_forward before update on syn.invoice_counter_mirror
  for each row execute function syn.guard_counter_forward();
alter table syn.invoice_counter_mirror enable row level security;
alter table syn.invoice_counter_mirror force row level security;
create policy tenant_isolation on syn.invoice_counter_mirror
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Offline guardrails: connectivity episodes and manager extensions (FR-SYN-007, BR-SYN-011)
-- ---------------------------------------------------------------------------
create table syn.connectivity_episode (
  id                    uuid        not null,
  tenant_id             uuid        not null,
  branch_id             uuid        not null,
  device_id             uuid        not null,
  mode                  text        not null check (mode in ('LAN_ONLY','DEVICE_ONLY')),
  started_at            timestamptz not null,
  ended_at              timestamptz,
  last_cloud_sync_at    timestamptz,
  max_until             timestamptz not null,
  commands_queued       integer     not null default 0 check (commands_queued >= 0),
  reported_at           timestamptz not null default now(),
  version               integer     not null default 1,
  updated_at            timestamptz not null default now(),
  constraint pk_connectivity_episode primary key (id),
  constraint uq_connectivity_episode_tenant_id unique (tenant_id, id),
  constraint fk_connectivity_episode_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id),
  constraint chk_connectivity_episode_end check (ended_at is null or ended_at >= started_at),
  constraint chk_connectivity_episode_max check (max_until > started_at)
);
comment on table syn.connectivity_episode is '[FR-SYN-002, FR-SYN-007, FR-SYN-011, BR-SYN-011] A period during which a device (or the agent) was not ONLINE, as reported on reconnect or by the agent: mode, start/end, and the offline deadline max_until = last cloud sync + offline.max_hours (+ extensions). Feeds the sync dashboard and the "branch in LAN_ONLY > 15 min / > 2 h" alerts. The device enforces the deadline locally; the cloud checks replayed commands against it.';
create index ix_connectivity_episode_open on syn.connectivity_episode (tenant_id, branch_id) where ended_at is null;
create trigger trg_connectivity_episode_touch before update on syn.connectivity_episode for each row execute function core.touch_updated_at();
alter table syn.connectivity_episode enable row level security;
alter table syn.connectivity_episode force row level security;
create policy tenant_isolation on syn.connectivity_episode
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table syn.offline_extension (
  id                     uuid        not null,
  tenant_id              uuid        not null,
  branch_id              uuid        not null,
  device_id              uuid,
  connectivity_episode_id uuid,
  extended_by_user_id    uuid        not null,
  approval_id            uuid,
  previous_max_until     timestamptz not null,
  new_max_until          timestamptz not null,
  reason_code            text        not null,
  note                   text,
  command_id             uuid        not null,
  occurred_at            timestamptz not null,
  is_offline             boolean     not null default true,
  created_at             timestamptz not null default now(),
  constraint pk_offline_extension primary key (id),
  constraint uq_offline_extension_tenant_id unique (tenant_id, id),
  constraint uq_offline_extension_command unique (tenant_id, command_id),
  constraint fk_offline_extension_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_offline_extension_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id),
  constraint fk_offline_extension_episode foreign key (tenant_id, connectivity_episode_id) references syn.connectivity_episode (tenant_id, id),
  constraint fk_offline_extension_user foreign key (tenant_id, extended_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_offline_extension_approval foreign key (tenant_id, approval_id) references iam.approval (tenant_id, id),
  constraint chk_offline_extension_window check (new_max_until > previous_max_until and new_max_until <= previous_max_until + interval '24 hours')
);
comment on table syn.offline_extension is '[FR-SYN-007, BR-SYN-011, FR-AUD-001] Append-only record of a manager extending the maximum offline duration (sync.offline.extend), usually taken offline with the cached manager PIN and replayed later: who, for which device (NULL = whole branch), from which deadline to which, reason. Also audited. One extension adds at most 24 h.';
comment on column syn.offline_extension.command_id is 'Idempotency-Key of the extension command (unique: replays never extend twice).';
create trigger trg_offline_extension_append_only before update or delete on syn.offline_extension
  for each row execute function core.forbid_update_delete();
alter table syn.offline_extension enable row level security;
alter table syn.offline_extension force row level security;
create policy tenant_isolation on syn.offline_extension
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Edge-agent releases (platform) and per-agent updates (FR-SYN-012, BR-SYN-017)
-- ---------------------------------------------------------------------------
create table syn.agent_release (
  id                    uuid        not null,
  version               text        not null check (version ~ '^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$'),
  channel               text        not null default 'STABLE' check (channel in ('CANARY','PILOT','STABLE')),
  artifact_sha256       bytea       not null check (length(artifact_sha256) = 32),
  signature             bytea       not null,
  signing_key_id        text        not null,
  min_device_app_version text,
  status                text        not null default 'DRAFT' check (status in ('DRAFT','ROLLING_OUT','RELEASED','WITHDRAWN')),
  rollout_percent       smallint    not null default 0 check (rollout_percent between 0 and 100),
  released_at           timestamptz,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  constraint pk_agent_release primary key (id),
  constraint uq_agent_release_version unique (version)
);
comment on table syn.agent_release is '[FR-SYN-012, BR-SYN-017, NFR-UPG-002] PLATFORM-GLOBAL: signed edge-agent releases offered to all tenants'' agents through staged rollout (CANARY → PILOT → STABLE, rollout_percent). The agent refuses an artifact whose signature does not verify (FR-SYN-012 AC-2). Written by the platform (app_platform); agents read it.';
create trigger trg_agent_release_touch before update on syn.agent_release for each row execute function core.touch_updated_at();

create table syn.agent_update (
  id                  uuid        not null,
  tenant_id           uuid        not null,
  edge_agent_id       uuid        not null,
  agent_release_id    uuid        not null,
  from_version        text,
  status              text        not null default 'PENDING' check (status in ('PENDING','DOWNLOADING','APPLYING','SUCCEEDED','ROLLED_BACK','REFUSED')),
  failure_reason      text,
  scheduled_after     timestamptz,
  started_at          timestamptz,
  finished_at         timestamptz,
  version             integer     not null default 1,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  constraint pk_agent_update primary key (id),
  constraint uq_agent_update_tenant_id unique (tenant_id, id),
  constraint fk_agent_update_agent foreign key (tenant_id, edge_agent_id) references org.edge_agent (tenant_id, id),
  constraint fk_agent_update_release foreign key (agent_release_id) references syn.agent_release (id),
  constraint chk_agent_update_failure check (status not in ('ROLLED_BACK','REFUSED') or failure_reason is not null),
  constraint chk_agent_update_finished check ((status in ('SUCCEEDED','ROLLED_BACK','REFUSED')) = (finished_at is not null))
);
comment on table syn.agent_update is '[FR-SYN-012, BR-SYN-017] One update attempt of a branch edge agent to a release: applied only when the upstream queue is empty and outside peak hours (scheduled_after); a failed health check rolls back and reports (FR-SYN-012 AC-3); a bad signature is REFUSED (AC-2).';
create unique index uq_agent_update_live on syn.agent_update (tenant_id, edge_agent_id) where status in ('PENDING','DOWNLOADING','APPLYING');
create trigger trg_agent_update_touch before update on syn.agent_update for each row execute function core.touch_updated_at();
alter table syn.agent_update enable row level security;
alter table syn.agent_update force row level security;
create policy tenant_isolation on syn.agent_update
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
grant usage on schema syn to app_runtime, app_platform, app_readonly;
grant select, insert, update on all tables in schema syn to app_runtime;
revoke insert, update on syn.agent_release from app_runtime;                           -- platform catalog
revoke update on syn.device_command_log, syn.offline_extension from app_runtime;      -- append-only
grant select on all tables in schema syn to app_readonly;
revoke select on syn.device_command_log from app_readonly;                             -- command payloads: runtime only
grant all on all tables in schema syn to app_platform;
