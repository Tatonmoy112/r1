-- =============================================================================
-- 250_rpt.sql — RPT Reporting read models (schema rpt)
-- Phase 2 / D-02 · Conventions: ../../design-conventions.md · Doc: ../rpt.md
-- Projections built by the worker from outbox events (ADR-010); reports never join other contexts'
-- transactional tables. Rows are upserted idempotently (rpt.processed_event) and can be rebuilt from
-- events by app_platform (delete the projection rows + replay; TRUNCATE is revoked by 990_hardening). Training events (is_training) are never projected
-- (FR-PLT-016), so projection rows carry no training flag.
-- Metric definitions (FR-RPT-014, Q-221) are platform-global and versioned.
-- Money: bigint minor units; every projection row carries its currency.
-- =============================================================================

create schema if not exists rpt;
comment on schema rpt is 'RPT Reporting: event-fed projections for R1 reports (sales, products, payments, VAT, shifts, value reductions, self-approval exceptions), metric definitions and export jobs. [FR-RPT-001..007, FR-RPT-011, FR-RPT-013, FR-RPT-014]';

-- ---------------------------------------------------------------------------
-- Metric definitions (platform-global, versioned) — FR-RPT-014
-- ---------------------------------------------------------------------------
create table rpt.metric_definition (
  id                      uuid        not null,
  code                    text        not null check (code ~ '^[a-z][a-z0-9_]{1,47}$'),
  version                 integer     not null check (version >= 1),
  name                    core.i18n_text not null,
  definition              core.i18n_text not null,
  effective_from          date        not null,
  change_ref              text,
  created_at              timestamptz not null default now(),
  constraint pk_metric_definition primary key (id),
  constraint uq_metric_definition_version unique (code, version)
);
comment on table rpt.metric_definition is 'PLATFORM-GLOBAL: identical published definitions for every tenant, changed only through change control. [FR-RPT-014, Q-221] Versioned definition of every report figure (gross_sales, discounts, net_sales, service_charge, vat, sd, total_billed, refunds, collected, tips, voids, cancellations, order_count, guest_count, aov, revenue_day). A changed definition gets a new version with its effective date; report columns link to it.';
comment on column rpt.metric_definition.change_ref is 'Change request or decision that introduced this version (e.g. CR-001 / Q-221, later G-ACCT changes).';
create unique index uq_metric_definition_effective on rpt.metric_definition (code, effective_from);

-- ---------------------------------------------------------------------------
-- Infrastructure: idempotent consumption and freshness
-- ---------------------------------------------------------------------------
create table rpt.processed_event (
  tenant_id               uuid        not null,
  projection              text        not null check (projection ~ '^[a-z_]+$'),
  event_id                uuid        not null,
  event_type              text        not null,
  processed_at            timestamptz not null default now(),
  constraint pk_processed_event primary key (tenant_id, projection, event_id)
);
comment on table rpt.processed_event is '[NFR-REL-001, ADR-010, ADR-011] Inbox of events already applied to a projection: consumers are idempotent on eventId (at-least-once delivery). Inserted in the same transaction as the projection change. Purged after 30 days (longer than any redelivery window).';
alter table rpt.processed_event enable row level security;
alter table rpt.processed_event force row level security;
create policy tenant_isolation on rpt.processed_event
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table rpt.projection_freshness (
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  projection              text        not null check (projection ~ '^[a-z_]+$'),
  last_event_occurred_at  timestamptz,
  last_processed_at       timestamptz not null,
  branch_last_synced_at   timestamptz,
  constraint pk_projection_freshness primary key (tenant_id, branch_id, projection),
  constraint fk_projection_freshness_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id)
);
comment on table rpt.projection_freshness is '[FR-RPT-011, FR-SYN-011] Freshest data per branch and projection, shown on every dashboard tile ("as of …"); offline branches show "last synced at" from branch_last_synced_at.';
alter table rpt.projection_freshness enable row level security;
alter table rpt.projection_freshness force row level security;
create policy tenant_isolation on rpt.projection_freshness
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table rpt.business_day (
  tenant_id               uuid        not null,
  business_day_id         uuid        not null,
  branch_id               uuid        not null,
  business_date           date        not null,
  status                  text        not null check (status in ('OPEN','CLOSING','CLOSED')),
  opened_at               timestamptz not null,
  closed_at               timestamptz,
  updated_at              timestamptz not null default now(),
  constraint pk_rpt_business_day primary key (tenant_id, business_day_id),
  constraint fk_rpt_business_day_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id)
);
comment on table rpt.business_day is '[FR-ORD-017, FR-CSH-008, BR-RPT-002] Projection of csh.business_day (cash.business_day.* events): maps business_day_id to branch and date for grouping, and marks CLOSED days whose figures are final (later corrections land on the correction day with a reference).';
create index ix_rpt_business_day_date on rpt.business_day (tenant_id, branch_id, business_date);
alter table rpt.business_day enable row level security;
alter table rpt.business_day force row level security;
create policy tenant_isolation on rpt.business_day
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Sales — FR-RPT-001, FR-RPT-002, FR-RPT-011
-- ---------------------------------------------------------------------------
create table rpt.sales_summary (
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  business_day_id         uuid        not null,
  hour_local              smallint    not null check (hour_local between 0 and 23),
  channel                 core.channel not null,
  fulfillment_type        core.fulfillment_type not null,
  currency                core.currency_code not null default 'BDT',
  gross_sales_minor       bigint      not null default 0,
  discounts_minor         bigint      not null default 0,
  post_fire_voids_minor   bigint      not null default 0,
  net_sales_minor         bigint      not null default 0,
  service_charge_minor    bigint      not null default 0,
  packaging_minor         bigint      not null default 0,
  delivery_fee_minor      bigint      not null default 0,
  vat_minor               bigint      not null default 0,
  sd_minor                bigint      not null default 0,
  rounding_minor          bigint      not null default 0,
  total_billed_minor      bigint      not null default 0,
  refunds_minor           bigint      not null default 0,
  order_count             integer     not null default 0,
  guest_count             integer     not null default 0,
  cancelled_order_count   integer     not null default 0,
  cancelled_value_minor   bigint      not null default 0,
  updated_at              timestamptz not null default now(),
  constraint pk_sales_summary primary key (tenant_id, branch_id, business_day_id, hour_local, channel, fulfillment_type),
  constraint fk_sales_summary_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint chk_sales_summary_net check (net_sales_minor = gross_sales_minor - discounts_minor - post_fire_voids_minor)
);
comment on table rpt.sales_summary is '[FR-RPT-001, FR-RPT-002, FR-RPT-011, FR-RPT-014, BR-RPT-001, Q-221] Sales facts per branch, business day, local hour, channel (per item source, FR-ORD-021) and fulfillment type, using the published definitions: gross (before discounts/charges/tax, incl. post-fire voids), discounts, post-fire voids, net (= gross − discounts − post-fire voids; excl. VAT, SD, charges, tips), charges, VAT, SD, rounding, total billed (= Σ invoice totals), refunds (credit notes, on the day issued), orders, guests, cancellations. Revenue falls on the business day the check is settled (invoice day), incl. carried-over checks. Daily figures = Σ over hours; reconcile with Σ Z reports and Σ invoices − credit notes (FR-RPT-001 AC-2).';
comment on column rpt.sales_summary.hour_local is 'Hour of the invoice issue time (or of the void/cancel/refund event) in the branch time zone.';
create index ix_sales_summary_day on rpt.sales_summary (tenant_id, business_day_id);
alter table rpt.sales_summary enable row level security;
alter table rpt.sales_summary force row level security;
create policy tenant_isolation on rpt.sales_summary
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table rpt.product_sales (
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  business_day_id         uuid        not null,
  product_id              uuid        not null,
  variant_id              uuid        not null,
  channel                 core.channel not null,
  category_id             uuid,
  product_name            core.i18n_text not null,
  variant_name            core.i18n_text,
  category_name           core.i18n_text,
  currency                core.currency_code not null default 'BDT',
  quantity                integer     not null default 0,
  gross_sales_minor       bigint      not null default 0,
  discounts_minor         bigint      not null default 0,
  net_sales_minor         bigint      not null default 0,
  void_quantity           integer     not null default 0,
  updated_at              timestamptz not null default now(),
  constraint pk_product_sales primary key (tenant_id, branch_id, business_day_id, product_id, variant_id, channel),
  constraint fk_product_sales_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id)
);
comment on table rpt.product_sales is '[FR-RPT-003, BR-RPT-001] Quantity and net sales per product, variant and channel per business day, grouped by product id with the snapshot names at sale time (latest snapshot of the day kept for display).';
comment on column rpt.product_sales.product_id is 'ref cat product (cross-context, no FK; ids are stable, names are snapshots).';
comment on column rpt.product_sales.variant_id is 'ref cat variant; products without variants use the product''s default variant id.';
alter table rpt.product_sales enable row level security;
alter table rpt.product_sales force row level security;
create policy tenant_isolation on rpt.product_sales
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table rpt.modifier_sales (
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  business_day_id         uuid        not null,
  modifier_option_id      uuid        not null,
  modifier_name           core.i18n_text not null,
  currency                core.currency_code not null default 'BDT',
  quantity                integer     not null default 0,
  net_sales_minor         bigint      not null default 0,
  updated_at              timestamptz not null default now(),
  constraint pk_modifier_sales primary key (tenant_id, branch_id, business_day_id, modifier_option_id),
  constraint fk_modifier_sales_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id)
);
comment on table rpt.modifier_sales is '[FR-RPT-003] Modifier usage per business day: count and net price deltas, snapshot names.';
comment on column rpt.modifier_sales.modifier_option_id is 'ref cat modifier option (cross-context, no FK).';
alter table rpt.modifier_sales enable row level security;
alter table rpt.modifier_sales force row level security;
create policy tenant_isolation on rpt.modifier_sales
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Payments and reconciliation — FR-RPT-004
-- ---------------------------------------------------------------------------
create table rpt.payment_summary (
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  business_day_id         uuid        not null,
  method_type             text        not null check (method_type in ('CASH','CARD_EXTERNAL','MFS_MANUAL','GATEWAY','OTHER')),
  provider                text        not null default '',
  currency                core.currency_code not null default 'BDT',
  captured_count          integer     not null default 0,
  captured_minor          bigint      not null default 0,
  voided_count            integer     not null default 0,
  voided_minor            bigint      not null default 0,
  collected_minor         bigint      not null default 0,
  refunded_minor          bigint      not null default 0,
  unverified_count        integer     not null default 0,
  unverified_minor        bigint      not null default 0,
  tips_minor              bigint      not null default 0,
  updated_at              timestamptz not null default now(),
  constraint pk_payment_summary primary key (tenant_id, branch_id, business_day_id, method_type, provider),
  constraint fk_payment_summary_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint chk_payment_summary_collected check (collected_minor = captured_minor - voided_minor)
);
comment on table rpt.payment_summary is '[FR-RPT-004, FR-PAY-007, Q-221] Collections per business day, method and provider: captured, voided, collected (= captured − voided, excl. tips), refunded, still-unverified (MFS and offline card) and tips. Drill-down to individual payments goes through the PAY API.';
comment on column rpt.payment_summary.provider is 'MFS/gateway provider code; empty string for methods without a provider (part of the key).';
alter table rpt.payment_summary enable row level security;
alter table rpt.payment_summary force row level security;
create policy tenant_isolation on rpt.payment_summary
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- VAT — FR-RPT-006 (Mushak 9.1-ready monthly summary + invoice / credit-note register)
-- ---------------------------------------------------------------------------
create table rpt.tax_summary (
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  business_day_id         uuid        not null,
  tax_period              char(7)     not null check (tax_period ~ '^[0-9]{4}-[0-9]{2}$'),
  tax_component           text        not null check (tax_component in ('VAT','SD')),
  tax_category_code       text        not null,
  rate_percent            core.percent not null,
  currency                core.currency_code not null default 'BDT',
  taxable_base_minor      bigint      not null default 0,
  tax_minor               bigint      not null default 0,
  invoice_count           integer     not null default 0,
  credit_base_minor       bigint      not null default 0,
  credit_tax_minor        bigint      not null default 0,
  credit_note_count       integer     not null default 0,
  updated_at              timestamptz not null default now(),
  constraint pk_tax_summary primary key (tenant_id, branch_id, business_day_id, tax_component, tax_category_code, rate_percent),
  constraint fk_tax_summary_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id)
);
comment on table rpt.tax_summary is '[FR-RPT-006, Q-221, Q-112] VAT and SD per business day, tax period (month of the invoice/credit-note date) and tax category/rate, from invoice and credit-note tax lines. Summed by tax_period it gives the Mushak 9.1-ready monthly summary by tax profile ([Verify] at G-ACCT).';
create index ix_tax_summary_period on rpt.tax_summary (tenant_id, tax_period);
alter table rpt.tax_summary enable row level security;
alter table rpt.tax_summary force row level security;
create policy tenant_isolation on rpt.tax_summary
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table rpt.tax_document (
  tenant_id               uuid        not null,
  document_id             uuid        not null,
  document_type           text        not null check (document_type in ('INVOICE','CREDIT_NOTE')),
  branch_id               uuid        not null,
  business_day_id         uuid        not null,
  tax_period              char(7)     not null check (tax_period ~ '^[0-9]{4}-[0-9]{2}$'),
  series_prefix           text        not null,
  document_no             text        not null,
  seq                     bigint      not null,
  issued_at               timestamptz not null,
  related_invoice_no      text,
  has_buyer_bin           boolean     not null default false,
  currency                core.currency_code not null default 'BDT',
  value_excl_vat_minor    bigint      not null,
  vat_minor               bigint      not null,
  sd_minor                bigint      not null,
  total_incl_vat_minor    bigint      not null,
  is_number_conflict      boolean     not null default false,
  updated_at              timestamptz not null default now(),
  constraint pk_tax_document primary key (tenant_id, document_id),
  constraint fk_tax_document_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id)
);
comment on table rpt.tax_document is '[FR-RPT-006, FR-BIL-005, FR-BIL-006, Q-221] Sales register: one row per issued invoice (Mushak 6.3) or credit note (Mushak 6.7) with number, series, date/time and amounts, listed per register series and tax period for the VAT return. No buyer personal data (only whether a buyer BIN was given).';
create index ix_tax_document_series on rpt.tax_document (tenant_id, series_prefix, seq);
create index ix_tax_document_period on rpt.tax_document (tenant_id, tax_period, document_type);
alter table rpt.tax_document enable row level security;
alter table rpt.tax_document force row level security;
create policy tenant_isolation on rpt.tax_document
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Shifts — FR-RPT-007 (same figures as X/Z)
-- ---------------------------------------------------------------------------
create table rpt.shift_summary (
  tenant_id               uuid        not null,
  shift_id                uuid        not null,
  branch_id               uuid        not null,
  business_day_id         uuid        not null,
  register_id             uuid        not null,
  register_code           text        not null,
  cashier_user_id         uuid        not null,
  cashier_name            text        not null,
  status                  text        not null check (status in ('OPEN','CLOSING','PENDING_APPROVAL','CLOSED')),
  opened_at               timestamptz not null,
  closed_at               timestamptz,
  z_no                    integer,
  currency                core.currency_code not null default 'BDT',
  gross_sales_minor       bigint      not null default 0,
  discounts_minor         bigint      not null default 0,
  post_fire_voids_minor   bigint      not null default 0,
  net_sales_minor         bigint      not null default 0,
  service_charge_minor    bigint      not null default 0,
  vat_minor               bigint      not null default 0,
  refunds_minor           bigint      not null default 0,
  cash_collected_minor    bigint      not null default 0,
  card_collected_minor    bigint      not null default 0,
  mfs_collected_minor     bigint      not null default 0,
  other_collected_minor   bigint      not null default 0,
  opening_float_minor     bigint      not null default 0,
  paid_in_minor           bigint      not null default 0,
  paid_out_minor          bigint      not null default 0,
  drops_minor             bigint      not null default 0,
  no_sale_count           integer     not null default 0,
  expected_cash_minor     bigint,
  counted_cash_minor      bigint,
  cash_variance_minor     bigint,
  card_variance_minor     bigint,
  variance_approver_user_id uuid,
  variance_approver_name  text,
  is_variance_self_approved boolean   not null default false,
  order_count             integer     not null default 0,
  guest_count             integer     not null default 0,
  updated_at              timestamptz not null default now(),
  constraint pk_shift_summary primary key (tenant_id, shift_id),
  constraint fk_shift_summary_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id)
);
comment on table rpt.shift_summary is '[FR-RPT-007, FR-CSH-007, FR-RPT-004] Per-shift accountability figures (same definitions as the X/Z report) across shifts and dates: sales, refunds, collections by method, float, paid-ins/outs, drops, no-sales, expected vs counted cash, cash and card variance and who approved it. Snapshot names for cashier and approver.';
comment on column rpt.shift_summary.register_id is 'ref csh.register (cross-context, no FK).';
create index ix_shift_summary_day on rpt.shift_summary (tenant_id, business_day_id);
create index ix_shift_summary_cashier on rpt.shift_summary (tenant_id, cashier_user_id, opened_at);
alter table rpt.shift_summary enable row level security;
alter table rpt.shift_summary force row level security;
create policy tenant_isolation on rpt.shift_summary
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Value reductions and self-approval exceptions — FR-RPT-005
-- ---------------------------------------------------------------------------
create table rpt.value_reduction_entry (
  tenant_id               uuid        not null,
  id                      uuid        not null,
  branch_id               uuid        not null,
  business_day_id         uuid        not null,
  kind                    text        not null check (kind in ('DISCOUNT','ITEM_VOID','COMP','ORDER_CANCELLATION','CHECK_VOID',
                                                               'PAYMENT_VOID','REFUND','PAID_OUT','NO_SALE')),
  currency                core.currency_code not null default 'BDT',
  amount_minor            bigint      not null default 0 check (amount_minor >= 0),
  reason_code             text,
  actor_user_id           uuid,
  actor_name              text,
  approver_user_id        uuid,
  approver_name           text,
  is_self_approved        boolean     not null default false,
  device_id               uuid,
  order_id                uuid,
  check_id                uuid,
  source_id               uuid        not null,
  occurred_at             timestamptz not null,
  updated_at              timestamptz not null default now(),
  constraint pk_value_reduction_entry primary key (tenant_id, id),
  constraint fk_value_reduction_entry_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id)
);
comment on table rpt.value_reduction_entry is '[FR-RPT-005, FR-AUD-003, Q-104, Q-227] One row per value-reducing action — discount, post-fire item void, comp/remake, order cancellation, check void, payment void, refund, paid-out, no-sale — with actor, approver, reason, amount, time, device and order/check link; filterable by user and reason.';
comment on column rpt.value_reduction_entry.id is 'Event id that produced the row (idempotent upsert).';
comment on column rpt.value_reduction_entry.source_id is 'Id of the source record (order item, check discount, payment, refund, cash movement…), cross-context, no FK.';
create index ix_value_reduction_entry_day on rpt.value_reduction_entry (tenant_id, business_day_id, kind);
create index ix_value_reduction_entry_actor on rpt.value_reduction_entry (tenant_id, actor_user_id, occurred_at);
alter table rpt.value_reduction_entry enable row level security;
alter table rpt.value_reduction_entry force row level security;
create policy tenant_isolation on rpt.value_reduction_entry
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table rpt.self_approval_exception (
  tenant_id               uuid        not null,
  approval_id             uuid        not null,
  branch_id               uuid,
  business_day_id         uuid,
  business_date           date        not null,
  permission_code         text        not null,
  command_type            text        not null,
  target_type             text,
  target_id               uuid,
  approver_user_id        uuid        not null,
  approver_name           text        not null,
  currency                core.currency_code not null default 'BDT',
  amount_minor            bigint,
  reason                  text        not null,
  occurred_at             timestamptz not null,
  updated_at              timestamptz not null default now(),
  constraint pk_self_approval_exception primary key (tenant_id, approval_id),
  constraint fk_self_approval_exception_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id)
);
comment on table rpt.self_approval_exception is '[FR-RPT-005, BR-PAY-012, BR-CSH-004, Q-104] Daily exceptions report: every approval flagged is_self_approved (OWNER or BRANCH_MANAGER approving their own action), with actor, action (permission and command), amount and reason. Fed by iam approval events.';
comment on column rpt.self_approval_exception.approval_id is 'ref iam.approval (anchor context; no FK so the projection can be rebuilt independently).';
create index ix_self_approval_exception_date on rpt.self_approval_exception (tenant_id, business_date);
alter table rpt.self_approval_exception enable row level security;
alter table rpt.self_approval_exception force row level security;
create policy tenant_isolation on rpt.self_approval_exception
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Export jobs — FR-RPT-013
-- ---------------------------------------------------------------------------
create table rpt.export_job (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  requested_by_user_id    uuid        not null,
  report_code             text        not null check (report_code ~ '^[a-z][a-z0-9_]{1,47}$'),
  parameters              jsonb       not null default '{}'::jsonb check (jsonb_typeof(parameters) = 'object'),
  format                  text        not null check (format in ('CSV','XLSX','PDF')),
  includes_personal_data  boolean     not null default false,
  status                  text        not null default 'QUEUED' check (status in ('QUEUED','RUNNING','COMPLETED','FAILED','EXPIRED')),
  object_key              text,
  row_count               integer     check (row_count >= 0),
  error                   text,
  requested_at            timestamptz not null default now(),
  started_at              timestamptz,
  completed_at            timestamptz,
  expires_at              timestamptz,
  version                 integer     not null default 1,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  constraint pk_export_job primary key (id),
  constraint fk_export_job_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint fk_export_job_user foreign key (tenant_id, requested_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_export_job_completed check (status <> 'COMPLETED' or (object_key is not null and completed_at is not null and expires_at is not null)),
  constraint chk_export_job_failed check (status <> 'FAILED' or error is not null)
);
comment on table rpt.export_job is '[FR-RPT-013, FR-AUD-001] Background export (CSV/XLSX/PDF) of a report with its parameters; notifies on completion; the file is in the object store behind a short-lived link and expires. Personal-data columns only with customers.data.export (includes_personal_data). Every export is audited (reports.export).';
create index ix_export_job_user on rpt.export_job (tenant_id, requested_by_user_id, requested_at desc);
create trigger trg_export_job_touch before update on rpt.export_job for each row execute function core.touch_updated_at();
alter table rpt.export_job enable row level security;
alter table rpt.export_job force row level security;
create policy tenant_isolation on rpt.export_job
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Grants (projections are written by the worker as app_runtime; rebuilds/purges by app_platform)
-- ---------------------------------------------------------------------------
grant usage on schema rpt to app_runtime, app_platform, app_readonly;
grant select, insert, update on all tables in schema rpt to app_runtime;
revoke insert, update on rpt.metric_definition from app_runtime;                     -- platform catalog
grant select on all tables in schema rpt to app_readonly;
grant all on all tables in schema rpt to app_platform;
