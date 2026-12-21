-- =============================================================================
-- 080_ntf.sql — NTF Notifications (schema ntf)
-- Phase 2 / D-02 · Conventions: ../../design-conventions.md · Doc: ../ntf.md
-- Owns (R1): notification type catalog with default EN/BN text, staff in-app notifications and
--            their per-recipient inbox state (delivery, acknowledgement, escalation).
-- R2+: tenant templates (FR-NTF-004), SMS/email messages and delivery attempts (FR-NTF-002/003/006).
-- =============================================================================

create schema if not exists ntf;
comment on schema ntf is 'NTF Notifications: staff in-app notification catalog, notifications and per-recipient inbox state. SMS, email and tenant templates are R2. [FR-NTF-001, BR-NTF-001, BR-NTF-002]';

-- ---------------------------------------------------------------------------
-- Notification type catalog (code-defined, platform default texts)
-- ---------------------------------------------------------------------------
create table ntf.notification_type (
  id                          uuid        not null,
  code                        text        not null check (code ~ '^[A-Z][A-Z0-9_]{2,47}$'),
  producer_context            text        not null,
  default_priority            text        not null default 'NORMAL' check (default_priority in ('LOW','NORMAL','HIGH','CRITICAL')),
  default_target_kind         text        not null check (default_target_kind in ('USER','ROLE_IN_BRANCH','DEVICE','STATION')),
  title_template              core.i18n_text not null,
  body_template               core.i18n_text not null,
  requires_ack                boolean     not null default false,
  escalation_setting_key      text,
  is_lan_capable              boolean     not null default false,
  ttl_minutes                 integer     not null default 720 check (ttl_minutes between 1 and 10080),
  fr_refs                     text[]      not null check (cardinality(fr_refs) > 0),
  introduced_in               text        not null default 'R1',
  deprecated_at               timestamptz,
  created_at                  timestamptz not null default now(),
  constraint pk_notification_type primary key (id),
  constraint uq_notification_type_code unique (code)
);
comment on table ntf.notification_type is '[FR-NTF-001, FR-NTF-004, FR-KIT-012, FR-ORD-004, FR-DIN-007] PLATFORM-GLOBAL: code-defined catalog of staff notification types shared by all tenants, with platform default EN/BN texts ({placeholders}), default priority and target, acknowledgement and escalation policy, and whether the edge agent can raise it on the LAN while offline. Seeded by migrations; tenant overrides of texts are R2 (FR-NTF-004).';
comment on column ntf.notification_type.escalation_setting_key is 'ref cfg.setting_definition.key (cross-context, no FK). Setting that holds the escalation delay (e.g. qr.approval_escalation, dining.service_request_escalation_seconds, kitchen.ready_escalation_minutes); NULL = no escalation.';
comment on column ntf.notification_type.is_lan_capable is 'TRUE for types the edge agent can produce in LAN_ONLY (item ready, staff service request; FR-NTF-001).';

-- ---------------------------------------------------------------------------
-- Notifications (one per intent) and recipients (inbox entries)
-- ---------------------------------------------------------------------------
create table ntf.notification (
  id                    uuid        not null,
  tenant_id             uuid        not null,
  branch_id             uuid,
  notification_type_code text       not null,
  priority              text        not null check (priority in ('LOW','NORMAL','HIGH','CRITICAL')),
  target_kind           text        not null check (target_kind in ('USER','ROLE_IN_BRANCH','DEVICE','STATION')),
  target_user_id        uuid,
  target_role_code      text,
  target_device_id      uuid,
  target_station_id     uuid,
  title                 core.i18n_text not null,
  body                  core.i18n_text not null,
  subject_type          text,
  subject_id            uuid,
  data                  jsonb       not null default '{}'::jsonb check (jsonb_typeof(data) = 'object'),
  dedupe_key            text        not null,
  source_event_id       uuid,
  escalation_level      smallint    not null default 0 check (escalation_level between 0 and 3),
  escalates_at          timestamptz,
  escalated_from_id     uuid,
  expires_at            timestamptz not null,
  is_training           boolean     not null default false,
  version               integer     not null default 1,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  constraint pk_notification primary key (id),
  constraint uq_notification_tenant_id unique (tenant_id, id),
  constraint uq_notification_dedupe unique (tenant_id, dedupe_key),
  constraint fk_notification_type foreign key (notification_type_code) references ntf.notification_type (code),
  constraint fk_notification_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_notification_target_user foreign key (tenant_id, target_user_id) references iam.app_user (tenant_id, id),
  constraint fk_notification_target_role foreign key (tenant_id, target_role_code) references iam.role (tenant_id, code),
  constraint fk_notification_target_device foreign key (tenant_id, branch_id, target_device_id) references org.device (tenant_id, branch_id, id),
  constraint fk_notification_target_station foreign key (tenant_id, branch_id, target_station_id) references org.station (tenant_id, branch_id, id),
  constraint fk_notification_escalated_from foreign key (tenant_id, escalated_from_id) references ntf.notification (tenant_id, id),
  constraint chk_notification_target check (
    (target_kind = 'USER'           and target_user_id is not null) or
    (target_kind = 'ROLE_IN_BRANCH' and target_role_code is not null and branch_id is not null) or
    (target_kind = 'DEVICE'         and target_device_id is not null and branch_id is not null) or
    (target_kind = 'STATION'        and target_station_id is not null and branch_id is not null)),
  constraint chk_notification_expiry check (expires_at > created_at),
  constraint chk_notification_escalation check (escalates_at is null or escalates_at < expires_at)
);
comment on table ntf.notification is '[FR-NTF-001, BR-NTF-001, BR-NTF-002, FR-KIT-012, BR-KIT-013] A staff notification intent published by a producer context (QR order to accept, item ready, service request, printer failure, conflict raised, support access requested, …), scoped to the tenant and branch and resolved to recipients at creation (ntf.notification_recipient). Delivered over the realtime channel (or the edge agent LAN when offline for LAN-capable types). Idempotent per (type, subject, recipient) via dedupe_key (BR-NTF-002). Unacknowledged high-priority notifications escalate by creating a linked notification at the next level (escalated_from_id).';
comment on column ntf.notification.target_role_code is 'ROLE_IN_BRANCH: tenant role code (iam.role.code) whose holders in branch_id receive it; recipients are filtered by permission and branch scope (BR-NTF-001).';
comment on column ntf.notification.subject_id is 'Entity the notification is about (cross-context ref, no FK), e.g. ord.order, kit.kitchen_ticket, syn.conflict_case.';
comment on column ntf.notification.data is 'Small display/navigation payload (ids, table label, order number). No PII beyond what the recipient may already see; no secrets.';
comment on column ntf.notification.dedupe_key is '"<type>:<subject_id>:<target>" (BR-NTF-002); a repeated intent returns the existing notification.';
comment on column ntf.notification.source_event_id is 'Outbox event that produced the intent (core.outbox_event.id), for tracing.';
create index ix_notification_escalation on ntf.notification (escalates_at) where escalates_at is not null;
create index ix_notification_branch_time on ntf.notification (tenant_id, branch_id, created_at desc);
create trigger trg_notification_touch before update on ntf.notification for each row execute function core.touch_updated_at();
alter table ntf.notification enable row level security;
alter table ntf.notification force row level security;
create policy tenant_isolation on ntf.notification
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table ntf.notification_recipient (
  id                        uuid        not null,
  tenant_id                 uuid        not null,
  notification_id           uuid        not null,
  recipient_user_id         uuid,
  recipient_device_id       uuid,
  state                     text        not null default 'PENDING' check (state in ('PENDING','DELIVERED','ACKNOWLEDGED','DISMISSED','EXPIRED')),
  delivered_at              timestamptz,
  acknowledged_at           timestamptz,
  acknowledged_device_id    uuid,
  inbox_version             bigint      not null check (inbox_version >= 1),
  version                   integer     not null default 1,
  created_at                timestamptz not null default now(),
  updated_at                timestamptz not null default now(),
  constraint pk_notification_recipient primary key (id),
  constraint uq_notification_recipient_tenant_id unique (tenant_id, id),
  constraint fk_notification_recipient_notification foreign key (tenant_id, notification_id) references ntf.notification (tenant_id, id),
  constraint fk_notification_recipient_user foreign key (tenant_id, recipient_user_id) references iam.app_user (tenant_id, id),
  constraint fk_notification_recipient_device foreign key (tenant_id, recipient_device_id) references org.device (tenant_id, id),
  constraint fk_notification_recipient_ack_device foreign key (tenant_id, acknowledged_device_id) references org.device (tenant_id, id),
  constraint chk_notification_recipient_target check ((recipient_user_id is null) <> (recipient_device_id is null)),
  constraint chk_notification_recipient_ack check ((state = 'ACKNOWLEDGED') = (acknowledged_at is not null)),
  constraint chk_notification_recipient_delivered check (state = 'PENDING' or state = 'EXPIRED' or delivered_at is not null)
);
comment on table ntf.notification_recipient is '[FR-NTF-001, BR-NTF-001] Inbox entry of one recipient (a user on all their active devices, or one device/station screen): PENDING → DELIVERED → ACKNOWLEDGED | DISMISSED, or EXPIRED. Acknowledging on one device marks it acknowledged everywhere (AC-2). inbox_version orders changes per tenant so a reconnecting device fetches what it missed since its NOTIFICATIONS cursor (AC-3, syn.sync_cursor).';
comment on column ntf.notification_recipient.inbox_version is 'Tenant-wide monotonic change number (from a sequence in the service) set on insert and on every state change; devices resync by version.';
create unique index uq_notification_recipient_user on ntf.notification_recipient (tenant_id, notification_id, recipient_user_id) where recipient_user_id is not null;
create unique index uq_notification_recipient_device on ntf.notification_recipient (tenant_id, notification_id, recipient_device_id) where recipient_device_id is not null;
create index ix_notification_recipient_inbox on ntf.notification_recipient (tenant_id, recipient_user_id, state) where state in ('PENDING','DELIVERED');
create index ix_notification_recipient_version on ntf.notification_recipient (tenant_id, inbox_version);
create trigger trg_notification_recipient_touch before update on ntf.notification_recipient for each row execute function core.touch_updated_at();
alter table ntf.notification_recipient enable row level security;
alter table ntf.notification_recipient force row level security;
create policy tenant_isolation on ntf.notification_recipient
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
grant usage on schema ntf to app_runtime, app_platform, app_readonly;
grant select, insert, update on all tables in schema ntf to app_runtime;
revoke insert, update on ntf.notification_type from app_runtime;   -- platform catalog
grant select on all tables in schema ntf to app_readonly;
grant all on all tables in schema ntf to app_platform;
