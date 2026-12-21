-- =============================================================================
-- 050_aud.sql — AUD Audit (schema aud)
-- Phase 2 / D-02 · Conventions: ../../design-conventions.md · Doc: ../aud.md
-- Owns: tenant audit trail (append-only, partitioned by month), platform-only audit trail,
--       tenant reason-code lists, audit export jobs.
-- Hash chain (FR-AUD-004) is R2: its columns are reserved here and stay NULL in R1.
-- =============================================================================

create schema if not exists aud;
comment on schema aud is 'AUD Audit: append-only security, configuration and financial audit trail, reason codes, audit exports. [FR-AUD-001..006, BR-AUD-001..008]';

-- ---------------------------------------------------------------------------
-- Tenant audit trail — declarative range partitioning by occurred_at (one partition per month)
-- ---------------------------------------------------------------------------
create table aud.audit_entry (
  id                       uuid        not null,
  tenant_id                uuid        not null,
  branch_id                uuid,
  occurred_at              timestamptz not null default now(),
  client_time              timestamptz,
  is_offline               boolean     not null default false,
  actor_kind               text        not null check (actor_kind in ('USER','DEVICE','PLATFORM_USER','SYSTEM','INTEGRATION','GUEST')),
  actor_user_id            uuid,
  actor_platform_user_id   uuid,
  actor_label              text,
  device_id                uuid,
  device_user_session_id   uuid,
  approver_user_id         uuid,
  approval_id              uuid,
  is_self_approved         boolean     not null default false,
  support_grant_id         uuid,
  action                   text        not null check (action ~ '^[a-z_]+(\.[a-z_]+){1,3}$'),
  outcome                  text        not null default 'SUCCESS' check (outcome in ('SUCCESS','DENIED','FAILED')),
  resource_type            text,
  resource_id              uuid,
  resource_ref             text,
  before                   jsonb,
  after                    jsonb,
  reason_code_id           uuid,
  reason_code              text,
  note                     text        check (note is null or length(note) <= 500),
  correlation_id           uuid,
  command_id               uuid,
  ip                       inet,
  is_sensitive_read        boolean     not null default false,
  is_training              boolean     not null default false,
  chain_seq                bigint,
  prev_hash                bytea,
  entry_hash               bytea,
  created_at               timestamptz not null default now(),
  constraint pk_audit_entry primary key (id, occurred_at),
  constraint fk_audit_entry_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_audit_entry_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_audit_entry_actor_user foreign key (tenant_id, actor_user_id) references iam.app_user (tenant_id, id),
  constraint fk_audit_entry_actor_platform_user foreign key (actor_platform_user_id) references plt.platform_user (id),
  constraint fk_audit_entry_device foreign key (tenant_id, device_id) references org.device (tenant_id, id),
  constraint fk_audit_entry_device_user_session foreign key (tenant_id, device_user_session_id) references iam.device_user_session (tenant_id, id),
  constraint fk_audit_entry_approver foreign key (tenant_id, approver_user_id) references iam.app_user (tenant_id, id),
  constraint fk_audit_entry_approval foreign key (tenant_id, approval_id) references iam.approval (tenant_id, id),
  constraint fk_audit_entry_support_grant foreign key (tenant_id, support_grant_id) references plt.support_access_grant (tenant_id, id),
  constraint chk_audit_entry_actor check (
    (actor_kind = 'USER'          and actor_user_id is not null and actor_platform_user_id is null) or
    (actor_kind = 'DEVICE'        and device_id is not null     and actor_user_id is null and actor_platform_user_id is null) or
    (actor_kind = 'PLATFORM_USER' and actor_platform_user_id is not null and actor_user_id is null) or
    (actor_kind in ('SYSTEM','INTEGRATION','GUEST') and actor_label is not null and actor_user_id is null and actor_platform_user_id is null)),
  constraint chk_audit_entry_support check (actor_kind <> 'PLATFORM_USER' or support_grant_id is not null or actor_label = 'PLATFORM_CONSOLE'),
  constraint chk_audit_entry_self_approved check (
    not is_self_approved or (approver_user_id is not null and approver_user_id = actor_user_id)),
  constraint chk_audit_entry_reason check (reason_code_id is null or reason_code is not null),
  constraint chk_audit_entry_before_after check (
    (before is null or jsonb_typeof(before) = 'object') and (after is null or jsonb_typeof(after) = 'object')),
  constraint chk_audit_entry_chain_r1 check ((chain_seq is null) = (entry_hash is null))
) partition by range (occurred_at);
comment on table aud.audit_entry is '[FR-AUD-001, FR-AUD-002, FR-AUD-003, FR-AUD-006, BR-AUD-001, BR-AUD-002, BR-AUD-003, BR-AUD-004, BR-AUD-008, FR-PLT-011] Append-only tenant audit trail: who (actor, approver, support grant), what (action context.resource.action, resource, masked before/after field diff), when (server occurred_at, device client_time), where (branch, device, IP), why (reason code + note). Financial entries are inserted in the same transaction as the change (BR-AUD-002). Platform actions that concern one tenant (suspension, support access, DLQ replay of its events) are written here too, so the owner sees them. Partitioned by month on occurred_at; partitions are created ahead by aud.ensure_audit_partitions(). No UPDATE/DELETE/TRUNCATE for application roles.';
comment on column aud.audit_entry.occurred_at is 'Server time of the action (partition key). For replayed offline commands it is the replay time; client_time holds the device time (BR-SYN-013).';
comment on column aud.audit_entry.actor_kind is 'USER (tenant staff) | DEVICE (device acting without a user, e.g. kiosk) | PLATFORM_USER (platform staff, under a support grant or from the console) | SYSTEM (scheduled job; actor_label = job name) | INTEGRATION (provider callback; actor_label = provider) | GUEST (QR guest session; actor_label = session ref).';
comment on column aud.audit_entry.is_self_approved is 'Copied from iam.approval: actor = approver (OWNER / BRANCH_MANAGER exception, Q-104); listed in the daily exceptions report (FR-RPT-005).';
comment on column aud.audit_entry.support_grant_id is 'Set on every entry written under a support grant (FR-AUD-006); the "Support access" filter uses it. Entries of support reads set is_sensitive_read.';
comment on column aud.audit_entry.before is 'Field diff before the change, sensitive values masked. Never contains secrets, passwords, PINs, tokens or card data (BR-AUD-003).';
comment on column aud.audit_entry.reason_code is 'Snapshot of the reason code chosen (aud.reason_code.code); OTHER requires a note (BR-AUD-005, service-enforced).';
comment on column aud.audit_entry.command_id is 'Idempotency-Key / offline commandId of the command that caused the entry (cross-context ref syn.device_command_log, no FK).';
comment on column aud.audit_entry.is_training is 'Action taken while the branch was in TRAINING (FR-PLT-016). Training audit entries are kept (audit is never purged with training data) but filtered out of exception reports.';
comment on column aud.audit_entry.chain_seq is 'R2 hash chain (FR-AUD-004, BR-AUD-006): position in the tenant chain. NULL in R1.';
comment on column aud.audit_entry.entry_hash is 'R2: H(prev_hash ‖ canonical(entry)). NULL in R1; checkpoints will be stored outside the primary database.';
create index ix_audit_entry_tenant_time on aud.audit_entry (tenant_id, occurred_at desc);
create index ix_audit_entry_branch_time on aud.audit_entry (tenant_id, branch_id, occurred_at desc);
create index ix_audit_entry_actor on aud.audit_entry (tenant_id, actor_user_id, occurred_at desc) where actor_user_id is not null;
create index ix_audit_entry_resource on aud.audit_entry (tenant_id, resource_type, resource_id) where resource_id is not null;
create index ix_audit_entry_action on aud.audit_entry (tenant_id, action, occurred_at desc);
create index ix_audit_entry_support on aud.audit_entry (tenant_id, support_grant_id, occurred_at desc) where support_grant_id is not null;
create trigger trg_audit_entry_append_only before update or delete on aud.audit_entry
  for each row execute function core.forbid_update_delete();
alter table aud.audit_entry enable row level security;
alter table aud.audit_entry force row level security;
create policy tenant_isolation on aud.audit_entry
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- Partition maintenance. SECURITY DEFINER, owned by the migration owner, so new partitions are never
-- owned by an application role. Each partition gets comment, RLS (+ FORCE + policy), the append-only
-- triggers and no direct grants: application roles reach rows only through the parent table.
create or replace function aud.ensure_audit_partitions(p_from date, p_months integer)
  returns integer
  language plpgsql security definer
  set search_path = pg_catalog, aud
as $$
declare
  m      date;
  part   text;
  made   integer := 0;
begin
  if p_months is null or p_months < 1 or p_months > 24 then
    raise exception 'p_months must be between 1 and 24';
  end if;
  for i in 0 .. p_months - 1 loop
    m := (date_trunc('month', p_from) + make_interval(months => i))::date;
    part := format('audit_entry_y%sm%s', to_char(m, 'YYYY'), to_char(m, 'MM'));
    if to_regclass(format('aud.%I', part)) is null then
      execute format('create table aud.%I partition of aud.audit_entry for values from (%L) to (%L)',
                     part, m::timestamptz, (m + interval '1 month')::timestamptz);
      execute format('comment on table aud.%I is %L', part,
                     format('[FR-AUD-001, FR-AUD-005, BR-AUD-007] Monthly partition of aud.audit_entry for %s. Reached only through the parent table; detached (never deleted) after the retention period, from R3 at the earliest.', to_char(m, 'YYYY-MM')));
      execute format('alter table aud.%I enable row level security', part);
      execute format('alter table aud.%I force row level security', part);
      execute format('create policy tenant_isolation on aud.%I using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant())', part);
      -- core.forbid_truncate() is created by 990_hardening.sql; partitions made at migration time get it there.
      if to_regprocedure('core.forbid_truncate()') is not null then
        execute format('create trigger trg_%s_truncate_guard before truncate on aud.%I for each statement execute function core.forbid_truncate()', part, part);
      end if;
      execute format('revoke all on aud.%I from app_runtime, app_platform, app_readonly', part);
      made := made + 1;
    end if;
  end loop;
  return made;
end $$;
comment on function aud.ensure_audit_partitions(date, integer) is 'Creates the monthly partitions of aud.audit_entry from the month of p_from for p_months months, if missing, with comment, RLS, policy and TRUNCATE guard. Run by the maintenance job (app_platform) on the 1st of each month for 3 months ahead; the DEFAULT partition must stay empty (alert if not). [FR-AUD-005, retention-and-partitioning]';
revoke all on function aud.ensure_audit_partitions(date, integer) from public;

create table aud.audit_entry_default partition of aud.audit_entry default;
comment on table aud.audit_entry_default is '[FR-AUD-001] Safety net partition of aud.audit_entry for rows outside every monthly partition (the maintenance job lagged). Must stay empty; a non-empty default partition raises an operations alert and blocks creating the overlapping monthly partition until its rows are moved.';
alter table aud.audit_entry_default enable row level security;
alter table aud.audit_entry_default force row level security;
create policy tenant_isolation on aud.audit_entry_default
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Platform-only audit trail (actions that concern no single tenant)
-- ---------------------------------------------------------------------------
create table aud.platform_audit_entry (
  id                       uuid        not null,
  occurred_at              timestamptz not null default now(),
  actor_kind               text        not null check (actor_kind in ('PLATFORM_USER','SYSTEM')),
  actor_platform_user_id   uuid,
  actor_label              text,
  action                   text        not null check (action ~ '^[a-z_]+(\.[a-z_]+){1,3}$'),
  outcome                  text        not null default 'SUCCESS' check (outcome in ('SUCCESS','DENIED','FAILED')),
  resource_type            text,
  resource_id              uuid,
  resource_ref             text,
  before                   jsonb       check (before is null or jsonb_typeof(before) = 'object'),
  after                    jsonb       check (after is null or jsonb_typeof(after) = 'object'),
  reason                   text,
  correlation_id           uuid,
  ip                       inet,
  created_at               timestamptz not null default now(),
  constraint pk_platform_audit_entry primary key (id),
  constraint fk_platform_audit_entry_actor foreign key (actor_platform_user_id) references plt.platform_user (id),
  constraint chk_platform_audit_entry_actor check (
    (actor_kind = 'PLATFORM_USER' and actor_platform_user_id is not null)
    or (actor_kind = 'SYSTEM' and actor_label is not null and actor_platform_user_id is null))
);
comment on table aud.platform_audit_entry is '[FR-AUD-001, FR-IAM-012, FR-PLT-003, BR-AUD-001] PLATFORM-GLOBAL: append-only audit of platform actions that concern no single tenant (platform user login and MFA events, plan and feature catalog edits, platform setting values, business templates, agent releases). Actions on one tenant go to aud.audit_entry of that tenant instead. app_platform only.';
create index ix_platform_audit_entry_time on aud.platform_audit_entry (occurred_at desc);
create index ix_platform_audit_entry_actor on aud.platform_audit_entry (actor_platform_user_id, occurred_at desc);
create trigger trg_platform_audit_entry_append_only before update or delete on aud.platform_audit_entry
  for each row execute function core.forbid_update_delete();

-- ---------------------------------------------------------------------------
-- Reason codes (tenant-configurable lists per action type, FR-AUD-003)
-- ---------------------------------------------------------------------------
create table aud.reason_code (
  id               uuid        not null,
  tenant_id        uuid        not null,
  action_type      text        not null check (action_type in (
                     'VOID_ITEM','VOID_ITEM_PREPARED','CANCEL_ORDER','REJECT_ORDER','REMAKE_COMP','DISCOUNT','SERVICE_CHARGE_WAIVE',
                     'PRICE_OVERRIDE','SCHEDULE_OVERRIDE','REFUND','PAYMENT_VOID','CHECK_VOID','NO_SALE','PAID_IN','PAID_OUT',
                     'SHIFT_VARIANCE','EARLY_HANDOVER','CHANNEL_CLOSURE','DEVICE_REVOKE','OFFLINE_EXTENSION','CONFLICT_RESOLUTION',
                     'SESSION_CANCEL','REPRINT','WRITE_OFF')),
  code             text        not null check (code ~ '^[A-Z][A-Z0-9_]{1,31}$'),
  label            core.i18n_text not null,
  requires_note    boolean     not null default false,
  is_system        boolean     not null default false,
  customer_message core.i18n_text,                        -- REJECT_ORDER: shown to the guest (BR-ORD-011)
  is_waste         boolean     not null default false,    -- VOID_ITEM_PREPARED / REMAKE_COMP / WRITE_OFF: counts as waste
  is_comp          boolean     not null default false,    -- DISCOUNT: 100% item discount reported as comped value
  applies_to       text        check (applies_to in ('ITEM','ORDER','BOTH')),  -- DISCOUNT only
  sort_order       integer     not null default 0,
  archived_at      timestamptz,
  version          integer     not null default 1,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  constraint pk_reason_code primary key (id),
  constraint uq_reason_code_tenant_id unique (tenant_id, id),
  constraint uq_reason_code_code unique (tenant_id, action_type, code),
  constraint fk_reason_code_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint chk_reason_code_other check (code <> 'OTHER' or (requires_note and is_system)),
  constraint chk_reason_code_discount_attrs check ((action_type = 'DISCOUNT') = (applies_to is not null) and (not is_comp or action_type = 'DISCOUNT')),
  constraint chk_reason_code_message check (customer_message is null or action_type = 'REJECT_ORDER')
);
comment on table aud.reason_code is '[FR-AUD-003, BR-AUD-005, FR-ORD-009, FR-PRC-008, FR-PAY-010, FR-CSH-004] Tenant-configurable reason lists per sensitive action type, seeded from the business template at onboarding. Every list has the system code OTHER, which requires a note. Codes are archived, never deleted, so old audit entries stay readable. This is the single reason list of the system (no per-context copies): orders, items, discounts, cash, payments and pickup store the chosen code as a snapshot. Discount reasons are managed with pricing.discount_reason.manage, all other lists with audit.reason_code.manage.';
comment on column aud.reason_code.is_system is 'Platform-required code (OTHER); cannot be archived or renamed.';
create trigger trg_reason_code_touch before update on aud.reason_code for each row execute function core.touch_updated_at();
alter table aud.reason_code enable row level security;
alter table aud.reason_code force row level security;
create policy tenant_isolation on aud.reason_code
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

alter table aud.audit_entry add constraint fk_audit_entry_reason_code
  foreign key (tenant_id, reason_code_id) references aud.reason_code (tenant_id, id);

-- ---------------------------------------------------------------------------
-- Audit exports (FR-AUD-002: the export itself is audited)
-- ---------------------------------------------------------------------------
create table aud.audit_export (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  requested_by_user_id    uuid,
  requested_by_platform_user_id uuid,
  support_grant_id        uuid,
  filters                 jsonb       not null check (jsonb_typeof(filters) = 'object'),
  scope_branch_ids        uuid[],
  format                  text        not null default 'CSV' check (format in ('CSV')),
  status                  text        not null default 'REQUESTED' check (status in ('REQUESTED','RUNNING','COMPLETED','FAILED','EXPIRED')),
  row_count               integer     check (row_count >= 0),
  file_ref                text,
  file_sha256             bytea,
  download_expires_at     timestamptz,
  error                   text,
  requested_at            timestamptz not null default now(),
  completed_at            timestamptz,
  version                 integer     not null default 1,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  constraint pk_audit_export primary key (id),
  constraint uq_audit_export_tenant_id unique (tenant_id, id),
  constraint fk_audit_export_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_audit_export_user foreign key (tenant_id, requested_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_audit_export_platform_user foreign key (requested_by_platform_user_id) references plt.platform_user (id),
  constraint fk_audit_export_support_grant foreign key (tenant_id, support_grant_id) references plt.support_access_grant (tenant_id, id),
  constraint chk_audit_export_requester check (
    (requested_by_user_id is not null) <> (requested_by_platform_user_id is not null)
    and (requested_by_platform_user_id is null or support_grant_id is not null)),
  constraint chk_audit_export_completed check (
    status <> 'COMPLETED' or (completed_at is not null and row_count is not null and file_ref is not null and download_expires_at is not null)),
  constraint chk_audit_export_link check (download_expires_at is null or download_expires_at <= completed_at + interval '24 hours')
);
comment on table aud.audit_export is '[FR-AUD-002, BR-AUD-004, BR-PLT-015] Audit-log export job (CSV) with the filters and branch scope used. Visibility follows the requester''s role scope (scope_branch_ids NULL = whole tenant). The file is stored in object storage (file_ref) behind a signed link that expires after ≤ 24 h. Requesting and downloading an export each write an audit entry (audit.log.export).';
comment on column aud.audit_export.file_ref is 'Object-storage key of the generated file (never a public URL).';
create index ix_audit_export_tenant on aud.audit_export (tenant_id, requested_at desc);
create trigger trg_audit_export_touch before update on aud.audit_export for each row execute function core.touch_updated_at();
alter table aud.audit_export enable row level security;
alter table aud.audit_export force row level security;
create policy tenant_isolation on aud.audit_export
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- Monthly partitions are not created here (the DDL stays date-independent, so generated docs are stable).
-- The deploy pipeline calls aud.ensure_audit_partitions(current_date, 3) right after migrating, before
-- traffic, and the maintenance job repeats it on the 1st of every month.

-- ---------------------------------------------------------------------------
-- Grants (explicit per table: partitions get no direct grants)
-- ---------------------------------------------------------------------------
grant usage on schema aud to app_runtime, app_platform, app_readonly;
grant select, insert on aud.audit_entry to app_runtime;                         -- insert-only (BR-AUD-001)
grant select on aud.audit_entry to app_readonly;
grant select, insert, update on aud.reason_code, aud.audit_export to app_runtime;
grant select on aud.reason_code, aud.audit_export to app_readonly;
grant select, insert, delete on aud.audit_entry, aud.platform_audit_entry to app_platform;  -- delete only via the purge flag (trigger)
grant select, insert, update on aud.reason_code, aud.audit_export to app_platform;
grant execute on function aud.ensure_audit_partitions(date, integer) to app_platform;
-- aud.platform_audit_entry: app_platform only (no runtime/readonly access).
