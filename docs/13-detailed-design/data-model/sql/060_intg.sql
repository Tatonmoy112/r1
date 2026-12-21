-- =============================================================================
-- 060_intg.sql — INT Integrations (schema intg)
-- Phase 2 / D-02 · Conventions: ../../design-conventions.md · Doc: ../intg.md
-- Owns: integration accounts (secret *references* only), inbound webhook inbox (dedupe),
--       fiscal-device port configuration (present, disabled in R1).
-- Printers are org.printer; print jobs are kit (KIT/TKW). Gateways, SMS and email adapters are R2:
-- their accounts use the same table, which R1 creates so the conventions are fixed now.
-- =============================================================================

create schema if not exists intg;
comment on schema intg is 'INT Integrations: per-tenant integration accounts with secret-manager references, deduplicated inbound webhook inbox, fiscal-device port. [FR-INT-001, FR-INT-013, BR-INT-002, BR-INT-003]';

-- ---------------------------------------------------------------------------
-- Integration accounts (BR-INT-002: credentials only as secret-manager references)
-- ---------------------------------------------------------------------------
create table intg.integration_account (
  id                    uuid        not null,
  tenant_id             uuid        not null,
  branch_id             uuid,
  kind                  text        not null check (kind in ('PAYMENT_GATEWAY','SMS','EMAIL','FISCAL_DEVICE','MAPS','ACCOUNTING','AGGREGATOR')),
  provider              text        not null check (provider ~ '^[A-Z][A-Z0-9_]{1,31}$'),
  mode                  text        not null default 'SANDBOX' check (mode in ('SANDBOX','LIVE')),
  status                text        not null default 'DRAFT' check (status in ('DRAFT','ACTIVE','DISABLED','ERROR')),
  display_name          text        not null check (length(trim(display_name)) > 0),
  merchant_ref          text,
  secret_ref            text,
  public_config         jsonb       not null default '{}'::jsonb check (jsonb_typeof(public_config) = 'object'),
  last_verified_at      timestamptz,
  last_error            text,
  created_by_user_id    uuid,
  version               integer     not null default 1,
  archived_at           timestamptz,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  constraint pk_integration_account primary key (id),
  constraint uq_integration_account_tenant_id unique (tenant_id, id),
  constraint fk_integration_account_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_integration_account_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_integration_account_created_by foreign key (tenant_id, created_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_integration_account_secret_ref check (secret_ref is null or secret_ref ~ '^secret://[a-z0-9][a-z0-9/_.-]{2,200}$'),
  constraint chk_integration_account_active check (status <> 'ACTIVE' or secret_ref is not null or kind = 'FISCAL_DEVICE')
);
comment on table intg.integration_account is '[FR-INT-013, BR-INT-002, FR-INT-004, FR-INT-005, FR-INT-006, FR-INT-007, Q-223] A tenant''s (optionally branch-specific) account with an external provider. Credentials live only in the secret manager; this row holds a secret_ref, never a secret, and no API ever returns secret material. In R1 only the fiscal-device account kind is used (disabled); payment gateways, SMS and email arrive in R2. Managed with integrations.account.manage (sensitive, audited).';
comment on column intg.integration_account.provider is 'Provider code, e.g. SSLCOMMERZ, BKASH, NAGAD, SMS provider code ([Open Q-222]), FISCAL_EFD. Vendor API facts are [Verify].';
comment on column intg.integration_account.merchant_ref is 'Provider-side merchant / store identifier (not secret). Used to route inbound callbacks to the tenant before a tenant context exists (intg.resolve_integration_account).';
comment on column intg.integration_account.secret_ref is 'Reference to the secret in the secret manager, e.g. secret://tenants/<tenant-id>/bkash/live. The CHECK rejects anything that is not a reference URI.';
comment on column intg.integration_account.public_config is 'Non-secret adapter settings (endpoints, timeouts, circuit-breaker thresholds, sender ID). Never keys, passwords or tokens.';
create unique index uq_integration_account_merchant on intg.integration_account (provider, mode, merchant_ref)
  where merchant_ref is not null and archived_at is null;
create trigger trg_integration_account_touch before update on intg.integration_account for each row execute function core.touch_updated_at();
alter table intg.integration_account enable row level security;
alter table intg.integration_account force row level security;
create policy tenant_isolation on intg.integration_account
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Inbound webhook inbox (BR-INT-003: verified and deduplicated before any domain effect)
-- ---------------------------------------------------------------------------
create table intg.webhook_inbox (
  id                       uuid        not null,
  tenant_id                uuid        not null,
  integration_account_id   uuid        not null,
  provider                 text        not null,
  provider_event_id        text        not null check (length(provider_event_id) between 1 and 200),
  event_kind               text        not null,
  payload_sha256           bytea       not null check (length(payload_sha256) = 32),
  payload                  jsonb       not null,
  is_signature_valid       boolean     not null,
  status                   text        not null default 'RECEIVED' check (status in ('RECEIVED','PROCESSED','IGNORED','FAILED')),
  attempts                 integer     not null default 0 check (attempts >= 0),
  last_error               text,
  received_at              timestamptz not null default now(),
  processed_at             timestamptz,
  version                  integer     not null default 1,
  updated_at               timestamptz not null default now(),
  constraint pk_webhook_inbox primary key (id),
  constraint uq_webhook_inbox_tenant_id unique (tenant_id, id),
  constraint uq_webhook_inbox_dedupe unique (tenant_id, integration_account_id, provider_event_id),
  constraint fk_webhook_inbox_account foreign key (tenant_id, integration_account_id) references intg.integration_account (tenant_id, id),
  constraint chk_webhook_inbox_valid check (is_signature_valid or status = 'IGNORED'),
  constraint chk_webhook_inbox_processed check ((status in ('PROCESSED','IGNORED')) = (processed_at is not null))
);
comment on table intg.webhook_inbox is '[FR-INT-013, BR-INT-003, FR-PAY-006, FR-NTF-006] Inbound provider callbacks (payment IPN, SMS delivery receipts — R2). The receiver resolves the tenant from the merchant reference (intg.resolve_integration_account), verifies the signature or validates server-side, and inserts once per provider event id (unique key = dedupe); only then does the owning context act, idempotently. Invalid signatures are stored as IGNORED for forensics and never processed.';
comment on column intg.webhook_inbox.provider_event_id is 'Provider transaction / event id used for deduplication (e.g. gateway val_id or trxID).';
comment on column intg.webhook_inbox.payload is 'Callback body with card data, secrets and full phone numbers redacted before storage (FR-INT-013 AC-2).';
create index ix_webhook_inbox_pending on intg.webhook_inbox (tenant_id, received_at) where status in ('RECEIVED','FAILED');
create trigger trg_webhook_inbox_touch before update on intg.webhook_inbox for each row execute function core.touch_updated_at();
alter table intg.webhook_inbox enable row level security;
alter table intg.webhook_inbox force row level security;
create policy tenant_isolation on intg.webhook_inbox
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Fiscal-device port (EFD/SDC): present, adapter disabled in R1 (Q-317 / Q-008 · G-TAX)
-- ---------------------------------------------------------------------------
create table intg.fiscal_device_port (
  id                       uuid        not null,
  tenant_id                uuid        not null,
  branch_id                uuid        not null,
  integration_account_id   uuid,
  device_kind              text        not null default 'NONE' check (device_kind in ('NONE','EFD','SDC')),
  is_enabled               boolean     not null default false,
  device_serial            text,
  host_device_id           uuid,
  notes                    text,
  version                  integer     not null default 1,
  created_at               timestamptz not null default now(),
  updated_at               timestamptz not null default now(),
  constraint pk_fiscal_device_port primary key (id),
  constraint uq_fiscal_device_port_tenant_id unique (tenant_id, id),
  constraint uq_fiscal_device_port_branch unique (tenant_id, branch_id),
  constraint fk_fiscal_device_port_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_fiscal_device_port_account foreign key (tenant_id, integration_account_id) references intg.integration_account (tenant_id, id),
  constraint fk_fiscal_device_port_host foreign key (tenant_id, branch_id, host_device_id) references org.device (tenant_id, branch_id, id),
  constraint chk_fiscal_device_port_r1_disabled check (not is_enabled)
);
comment on table intg.fiscal_device_port is '[FR-INT-013, FR-BIL-011, Q-317, Q-008] Per-branch configuration of the FiscalPort (EFD/SDC). R1 ships the port with the adapter disabled: the CHECK chk_fiscal_device_port_r1_disabled keeps is_enabled false until the R2 migration (device integration, G-TAX) drops it. When enabled, the fiscal device''s number governs the invoice number (offline-and-sync §9.1).';
comment on column intg.fiscal_device_port.host_device_id is 'Device the fiscal unit is attached to (normally the edge agent host), same branch.';
create trigger trg_fiscal_device_port_touch before update on intg.fiscal_device_port for each row execute function core.touch_updated_at();
alter table intg.fiscal_device_port enable row level security;
alter table intg.fiscal_device_port force row level security;
create policy tenant_isolation on intg.fiscal_device_port
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Pre-tenant resolver for inbound callbacks. SECURITY DEFINER, owned by app_platform.
-- ---------------------------------------------------------------------------
create or replace function intg.resolve_integration_account(p_provider text, p_mode text, p_merchant_ref text)
  returns table (tenant_id uuid, integration_account_id uuid, status text)
  language sql stable security definer
  set search_path = pg_catalog, intg
as $$
  select a.tenant_id, a.id, a.status
  from intg.integration_account a
  where a.provider = p_provider and a.mode = p_mode and a.merchant_ref = p_merchant_ref and a.archived_at is null
$$;
comment on function intg.resolve_integration_account(text, text, text) is 'Maps a provider callback''s merchant reference to tenant and integration account before any tenant context exists (BR-INT-003). Returns only ids and status; the caller then sets app.tenant_id, verifies the signature and inserts into intg.webhook_inbox. SECURITY DEFINER owned by app_platform.';
alter function intg.resolve_integration_account(text, text, text) owner to app_platform;
revoke all on function intg.resolve_integration_account(text, text, text) from public;

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
grant usage on schema intg to app_runtime, app_platform, app_readonly;
grant select, insert, update on all tables in schema intg to app_runtime;
grant select on intg.integration_account, intg.fiscal_device_port to app_readonly;   -- webhook payloads: runtime only
grant all on all tables in schema intg to app_platform;
grant execute on function intg.resolve_integration_account(text, text, text) to app_runtime;
