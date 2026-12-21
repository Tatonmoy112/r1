-- =============================================================================
-- 210_bil.sql — BIL Billing (schema bil)
-- Phase 2 / D-02 · Conventions: ../../design-conventions.md · Doc: ../bil.md
-- Owns: check (bill), check lines (whole-unit allocations of order items), check charges and
--       check-level discounts, invoice series (per register), invoices (Mushak 6.3 superset) with
--       lines and tax lines, credit notes (Mushak 6.7) with lines, invoice-number exceptions,
--       receipt print log.
-- FKs: inside bil, and to org / iam / plt only. References to ord (order, order item, dining session),
-- prc, csh (register, business day) and pay (payment, refund) are plain uuid + comment.
-- Invoices, credit notes and their lines are append-only (ADR-009, BR-BIL-009).
-- =============================================================================

create schema if not exists bil;
comment on schema bil is 'BIL Billing: checks, splits, invoice series, VAT invoices (Mushak 6.3), credit notes (Mushak 6.7), receipt print log. [FR-BIL-001..012, BR-BIL-001..012]';

-- ---------------------------------------------------------------------------
-- Check (bill) — FR-BIL-001/002/003/012
-- ---------------------------------------------------------------------------
create table bil."check" (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  business_day_id         uuid        not null,
  dining_session_id       uuid,
  order_id                uuid,
  status                  text        not null default 'OPEN' check (status in ('OPEN','PARTIALLY_PAID','PAID','VOIDED')),
  seat_no                 smallint    check (seat_no > 0),
  currency                core.currency_code not null default 'BDT',
  subtotal_minor          bigint      not null default 0 check (subtotal_minor >= 0),
  discount_minor          bigint      not null default 0 check (discount_minor >= 0),
  charges_minor           bigint      not null default 0 check (charges_minor >= 0),
  taxable_base_minor      bigint      not null default 0 check (taxable_base_minor >= 0),
  vat_minor               bigint      not null default 0 check (vat_minor >= 0),
  sd_minor                bigint      not null default 0 check (sd_minor >= 0),
  tax_minor               bigint      not null default 0,
  total_minor             bigint      not null default 0,
  rounding_minor          bigint      not null default 0,
  payable_minor           bigint      not null generated always as (total_minor + rounding_minor) stored,
  paid_minor              bigint      not null default 0 check (paid_minor >= 0),
  written_off_minor       bigint      not null default 0 check (written_off_minor >= 0),
  pricing_rule_version    text,
  calculated_at           timestamptz,
  buyer_name              text,
  buyer_address           text,
  buyer_bin               text        check (buyer_bin ~ '^[0-9]{13}$'),
  split_from_check_id     uuid,
  merged_into_check_id    uuid,
  paid_at                 timestamptz,
  paying_register_id      uuid,
  voided_at               timestamptz,
  void_reason             text,
  voided_by_user_id       uuid,
  void_approval_id        uuid,
  service_charge_waived_at timestamptz,
  service_charge_waive_reason_code text,
  service_charge_waived_by_user_id uuid,
  service_charge_waive_approval_id uuid,
  written_off_at          timestamptz,
  write_off_reason_code   text,
  written_off_by_user_id  uuid,
  write_off_approval_id   uuid,
  opened_by_user_id       uuid,
  device_id               uuid,
  channel                 core.channel,
  is_training             boolean     not null default false,
  version                 integer     not null default 1,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  constraint pk_check primary key (id),
  constraint uq_check_tenant_id unique (tenant_id, id),
  constraint uq_check_branch_id unique (tenant_id, branch_id, id),
  constraint fk_check_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_check_split_from foreign key (tenant_id, branch_id, split_from_check_id) references bil."check" (tenant_id, branch_id, id),
  constraint fk_check_merged_into foreign key (tenant_id, branch_id, merged_into_check_id) references bil."check" (tenant_id, branch_id, id),
  constraint fk_check_voided_by foreign key (tenant_id, voided_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_check_void_approval foreign key (tenant_id, void_approval_id) references iam.approval (tenant_id, id),
  constraint fk_check_sc_waived_by foreign key (tenant_id, service_charge_waived_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_check_sc_waive_approval foreign key (tenant_id, service_charge_waive_approval_id) references iam.approval (tenant_id, id),
  constraint chk_check_sc_waiver check ((service_charge_waived_at is null)
    or (service_charge_waive_reason_code is not null and length(trim(service_charge_waive_reason_code)) > 0 and service_charge_waived_by_user_id is not null)),
  constraint fk_check_written_off_by foreign key (tenant_id, written_off_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_check_write_off_approval foreign key (tenant_id, write_off_approval_id) references iam.approval (tenant_id, id),
  constraint fk_check_opened_by foreign key (tenant_id, opened_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_check_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id),
  constraint chk_check_source check (dining_session_id is not null or order_id is not null),
  constraint chk_check_tax check (tax_minor = vat_minor + sd_minor),
  constraint chk_check_total check (total_minor = subtotal_minor - discount_minor + charges_minor + tax_minor),
  constraint chk_check_discount check (discount_minor <= subtotal_minor),
  constraint chk_check_paid check (paid_minor + written_off_minor <= total_minor + rounding_minor),
  constraint chk_check_write_off check ((written_off_minor = 0) = (written_off_at is null)
    and (written_off_at is null or (write_off_reason_code is not null and length(trim(write_off_reason_code)) > 0
                                    and written_off_by_user_id is not null and write_off_approval_id is not null))),
  constraint chk_check_status check (
       (status = 'OPEN'           and paid_minor = 0 and written_off_minor = 0 and paid_at is null and voided_at is null)
    or (status = 'PARTIALLY_PAID' and paid_minor > 0 and written_off_minor = 0 and paid_minor < total_minor + rounding_minor and paid_at is null and voided_at is null)
    or (status = 'PAID'           and paid_minor + written_off_minor = total_minor + rounding_minor and paid_at is not null and voided_at is null)
    or (status = 'VOIDED'         and paid_minor = 0 and written_off_minor = 0 and paid_at is null and voided_at is not null
                                  and void_reason is not null and length(trim(void_reason)) > 0)),
  constraint chk_check_merged check (merged_into_check_id is null or status = 'VOIDED'),
  constraint chk_check_paying_register check (status <> 'PAID' or paying_register_id is not null)
);
comment on table bil."check" is '[FR-BIL-001, FR-BIL-002, FR-BIL-003, FR-BIL-012, BR-BIL-002, BR-BIL-005, BR-BIL-008, BR-BIL-011, BR-PAY-005, Q-251, Q-262] A bill, separate from orders: one dining session can produce many checks, an order can be split across checks (whole units only) and a check can cover several orders. OPEN → PARTIALLY_PAID → PAID, or OPEN → VOIDED (zero captured payments). Totals are always computed by the server-side calculator from order snapshots (clients never submit totals). Equal and custom-amount splits are split tender on ONE check (no new checks), so a PAID check yields exactly one invoice. Refunds after PAID do not reopen the check; they produce credit notes. Mutable aggregate (version); no edits once PAID.';
comment on column bil."check".business_day_id is 'ref csh.business_day (cross-context, no FK). Business day the check was opened on; revenue falls on the business day the check is settled (Q-221), taken from the invoice.';
comment on column bil."check".dining_session_id is 'ref ord.dining_session (cross-context, no FK). Set for dine-in checks.';
comment on column bil."check".order_id is 'ref ord.order (cross-context, no FK). Set for a check of a single order without a session (takeaway, counter).';
comment on column bil."check".seat_no is 'Seat whose items this check holds after a split by seat (FR-BIL-002); NULL = whole table or the "shared" check.';
comment on column bil."check".subtotal_minor is 'Σ active line gross amounts (unit price incl. modifiers × whole quantity), tax-exclusive, before discounts.';
comment on column bil."check".discount_minor is 'Σ active line discounts (item discounts and order/check discounts allocated pro-rata to lines, ADR-009).';
comment on column bil."check".charges_minor is 'Σ active charges except cash rounding (service charge, packaging, delivery fee) — bil.check_charge.';
comment on column bil."check".taxable_base_minor is 'VAT base = discounted subtotal + charges that are in the VAT base (service charge, Q-113).';
comment on column bil."check".total_minor is 'Exact total incl. VAT and SD, before cash rounding: subtotal − discount + charges + tax (chk_check_total). Equals the invoice total.';
comment on column bil."check".rounding_minor is 'Cash rounding adjustment applied at payment (FR-PRC-011), outside the VAT base; shown as a separate "Rounding" line after the invoice total (Q-155). = Σ active ROUNDING_ADJUSTMENT charges.';
comment on column bil."check".payable_minor is 'Amount the payments must cover = total_minor + rounding_minor (generated).';
comment on column bil."check".paid_minor is 'Σ CAPTURED, not VOIDED payments allocated to the check (cache maintained in the payment transaction; truth = pay.payment + pay.payment_status_event). Refunds do not reduce it.';
comment on column bil."check".buyer_bin is 'Buyer BIN for the invoice on request (FR-BIL-008): 13 digits (checksum [Verify] G-TAX). Buyer details are mandatory above the configured threshold (billing.buyer_details_threshold).';
comment on column bil."check".paying_register_id is 'ref csh.register (cross-context, no FK). Register whose payment made the check PAID; its series numbers the invoice (BR-BIL-012).';
comment on column bil."check".void_approval_id is 'Approval for VoidCheck (billing.check.void, reason required).';
comment on column bil."check".service_charge_waived_at is '[FR-PRC-005 AC-3, CR-C28] The service charge is waived for this check (pricing.service_charge.waive, or an approval). The calculator then omits SERVICE_CHARGE rows on every recalculation, also after splits.';
comment on column bil."check".written_off_minor is '[EC-017, FR-BIL-012, CR-C28] Unpaid balance written off by a manager (walk-out): reason code of action type WRITE_OFF and an approval for billing.check.write_off. The check becomes PAID (settled), the invoice is issued for the full total (the supply happened) from the branch default register series, and the amount is reported as a loss, never as a payment or a discount.';
create index ix_check_session on bil."check" (tenant_id, dining_session_id) where dining_session_id is not null;
create index ix_check_order on bil."check" (tenant_id, order_id) where order_id is not null;
create index ix_check_open on bil."check" (tenant_id, branch_id, status) where status in ('OPEN','PARTIALLY_PAID');
create index ix_check_business_day on bil."check" (tenant_id, business_day_id);
create trigger trg_check_touch before update on bil."check" for each row execute function core.touch_updated_at();
alter table bil."check" enable row level security;
alter table bil."check" force row level security;
create policy tenant_isolation on bil."check"
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Check lines: whole-unit allocations of order items (BR-BIL-001)
-- ---------------------------------------------------------------------------
create table bil.check_line (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  check_id                uuid        not null,
  order_id                uuid        not null,
  order_item_id           uuid        not null,
  alloc_qty               integer     not null check (alloc_qty > 0),
  seat_no                 smallint    check (seat_no > 0),
  item_channel            core.channel not null,
  description             core.i18n_text not null,
  modifiers_snapshot      jsonb       not null default '[]'::jsonb check (jsonb_typeof(modifiers_snapshot) = 'array'),
  tax_category_code       text        not null,
  unit_price_minor        bigint      not null check (unit_price_minor >= 0),
  gross_minor             bigint      not null check (gross_minor >= 0),
  discount_minor          bigint      not null default 0 check (discount_minor >= 0),
  net_minor               bigint      not null check (net_minor >= 0),
  vat_rate_percent        core.percent not null default 0,
  vat_minor               bigint      not null default 0 check (vat_minor >= 0),
  sd_rate_percent         core.percent not null default 0,
  sd_minor                bigint      not null default 0 check (sd_minor >= 0),
  line_total_minor        bigint      not null,
  released_at             timestamptz,
  release_reason          text        check (release_reason in ('MOVED','MERGED','CHECK_VOIDED','ITEM_VOIDED','REALLOCATED')),
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  constraint pk_check_line primary key (id),
  constraint uq_check_line_tenant_id unique (tenant_id, id),
  constraint fk_check_line_check foreign key (tenant_id, check_id) references bil."check" (tenant_id, id),
  constraint chk_check_line_gross check (gross_minor = unit_price_minor * alloc_qty),
  constraint chk_check_line_net check (net_minor = gross_minor - discount_minor),
  constraint chk_check_line_total check (line_total_minor = net_minor + vat_minor + sd_minor),
  constraint chk_check_line_release check ((released_at is null) = (release_reason is null))
);
comment on table bil.check_line is '[FR-BIL-001, FR-BIL-002, BR-BIL-001, BR-BIL-003, Q-251, FR-PRC-013] Allocation of a whole number of units of one order item to a check, with the price/tax snapshot copied from the order item (never from the current catalog). Lines are inserted and released, never edited: moving 1 of 3 burgers releases the qty-3 line and inserts qty-2 and qty-1 lines on the two checks. Across all active lines of an order item Σ alloc_qty ≤ the item quantity, and voided items are never billable (service-enforced against ord, SI-BIL-01/02).';
comment on column bil.check_line.order_id is 'ref ord.order (cross-context, no FK).';
comment on column bil.check_line.order_item_id is 'ref ord.order_item (cross-context, no FK). At most one active line per item per check (uq_check_line_item_active).';
comment on column bil.check_line.item_channel is 'Channel that created the order item (FR-ORD-021); drives sales-by-channel attribution (FR-RPT-002).';
comment on column bil.check_line.tax_category_code is 'ref prc tax category code (cross-context, no FK), snapshot.';
comment on column bil.check_line.discount_minor is 'Item discount plus the pro-rata share of order/check discounts (ADR-009).';
comment on column bil.check_line.released_at is 'Set when the allocation stops being active (moved, merged, check voided, item voided before payment, reallocated). Released lines are history; totals use active lines only.';
create unique index uq_check_line_item_active on bil.check_line (tenant_id, check_id, order_item_id) where released_at is null;
create index ix_check_line_check on bil.check_line (tenant_id, check_id) where released_at is null;
create index ix_check_line_order_item on bil.check_line (tenant_id, order_item_id) where released_at is null;
create trigger trg_check_line_touch before update on bil.check_line for each row execute function core.touch_updated_at();
alter table bil.check_line enable row level security;
alter table bil.check_line force row level security;
create policy tenant_isolation on bil.check_line
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table bil.check_charge (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  check_id                uuid        not null,
  kind                    text        not null check (kind in ('SERVICE_CHARGE','PACKAGING','DELIVERY_FEE','ROUNDING_ADJUSTMENT')),
  description             core.i18n_text not null,
  rate_percent            core.percent,
  base_minor              bigint      check (base_minor >= 0),
  amount_minor            bigint      not null,
  is_in_vat_base          boolean     not null,
  vat_rate_percent        core.percent not null default 0,
  vat_minor               bigint      not null default 0 check (vat_minor >= 0),
  sd_minor                bigint      not null default 0 check (sd_minor >= 0),
  charge_rule_id          uuid,
  payment_id              uuid,
  released_at             timestamptz,
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  constraint pk_check_charge primary key (id),
  constraint uq_check_charge_tenant_id unique (tenant_id, id),
  constraint fk_check_charge_check foreign key (tenant_id, check_id) references bil."check" (tenant_id, id),
  constraint chk_check_charge_amount check (kind = 'ROUNDING_ADJUSTMENT' or amount_minor >= 0),
  constraint chk_check_charge_rounding check (kind <> 'ROUNDING_ADJUSTMENT'
                                              or (not is_in_vat_base and vat_minor = 0 and sd_minor = 0 and payment_id is not null)),
  constraint chk_check_charge_vat check (is_in_vat_base or vat_minor = 0)
);
comment on table bil.check_charge is '[FR-BIL-001, FR-PRC-005, FR-PRC-006, FR-PRC-011, Q-113, Q-155] Check-level charges computed by the calculator: service charge on the discounted subtotal (in the VAT base, pilot default 0%), packaging, delivery fee (R2), and the cash ROUNDING_ADJUSTMENT recorded with the payment that applied it (outside the VAT base, never taxed). Recomputed per check after splits and merges; superseded rows are released, not edited.';
comment on column bil.check_charge.charge_rule_id is 'ref prc charge rule (cross-context, no FK) that produced the charge.';
comment on column bil.check_charge.payment_id is 'ref pay.payment (cross-context, no FK): the cash payment that applied the rounding (ROUNDING_ADJUSTMENT only).';
create index ix_check_charge_check on bil.check_charge (tenant_id, check_id) where released_at is null;
create trigger trg_check_charge_touch before update on bil.check_charge for each row execute function core.touch_updated_at();
alter table bil.check_charge enable row level security;
alter table bil.check_charge force row level security;
create policy tenant_isolation on bil.check_charge
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table bil.check_discount (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  check_id                uuid        not null,
  check_line_id           uuid,
  discount_type           text        not null check (discount_type in ('PERCENT','FIXED','PROMOTION')),
  rate_percent            core.percent,
  amount_minor            bigint      not null check (amount_minor >= 0),
  promotion_id            uuid,
  reason_code             text,
  applied_by_user_id      uuid        not null,
  approval_id             uuid,
  device_id               uuid,
  occurred_at             timestamptz not null,
  released_at             timestamptz,
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  constraint pk_check_discount primary key (id),
  constraint fk_check_discount_check foreign key (tenant_id, check_id) references bil."check" (tenant_id, id),
  constraint fk_check_discount_line foreign key (tenant_id, check_line_id) references bil.check_line (tenant_id, id),
  constraint fk_check_discount_user foreign key (tenant_id, applied_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_check_discount_approval foreign key (tenant_id, approval_id) references iam.approval (tenant_id, id),
  constraint fk_check_discount_device foreign key (tenant_id, device_id) references org.device (tenant_id, id),
  constraint chk_check_discount_rate check ((discount_type = 'PERCENT') = (rate_percent is not null)),
  constraint chk_check_discount_promotion check ((discount_type = 'PROMOTION') = (promotion_id is not null)),
  constraint chk_check_discount_reason check (discount_type = 'PROMOTION' or (reason_code is not null and length(trim(reason_code)) > 0))
);
comment on table bil.check_discount is '[FR-BIL-001, FR-PRC-007, FR-PRC-008, FR-RPT-005, Q-227] A discount applied at billing time to the whole check (check_line_id NULL, allocated pro-rata to lines by the calculator) or to one line. Who applied it, the reason and the approval (above the role limit, e.g. CASHIER ≤ 10%) are kept for the value-reduction report. Discounts given while ordering live on the ord order items and arrive in the line snapshot.';
comment on column bil.check_discount.promotion_id is 'ref prc promotion (cross-context, no FK).';
create index ix_check_discount_check on bil.check_discount (tenant_id, check_id) where released_at is null;
create trigger trg_check_discount_touch before update on bil.check_discount for each row execute function core.touch_updated_at();
alter table bil.check_discount enable row level security;
alter table bil.check_discount force row level security;
create policy tenant_isolation on bil.check_discount
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Invoice series (per register) — FR-BIL-005, BR-BIL-007, BR-BIL-012, FR-SYN-006
-- ---------------------------------------------------------------------------
create table bil.invoice_series (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  document_type           text        not null check (document_type in ('INVOICE','CREDIT_NOTE')),
  issuer_kind             text        not null check (issuer_kind in ('REGISTER','EDGE_AGENT','CLOUD','FISCAL_DEVICE')),
  register_id             uuid,
  edge_agent_id           uuid,
  prefix                  text        not null check (prefix ~ '^[A-Z0-9][A-Z0-9-]{0,30}$'),
  sub_series              integer     not null default 1 check (sub_series >= 1),
  period_label            text        check (period_label ~ '^[0-9]{4}-[0-9]{2}$'),
  number_width            smallint    not null default 6 check (number_width between 4 and 10),
  status                  text        not null default 'ACTIVE' check (status in ('ACTIVE','CLOSED')),
  last_issued_seq         bigint      not null default 0 check (last_issued_seq >= 0),
  last_issued_at          timestamptz,
  mirrored_seq            bigint      check (mirrored_seq >= 0),
  mirrored_at             timestamptz,
  started_reason          text,
  started_by_user_id      uuid,
  start_approval_id       uuid,
  closed_at               timestamptz,
  closed_reason           text        check (closed_reason in ('COUNTER_LOST','FISCAL_YEAR_RESET','REGISTER_RETIRED','ISSUER_CHANGED')),
  version                 integer     not null default 1,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  constraint pk_invoice_series primary key (id),
  constraint uq_invoice_series_tenant_id unique (tenant_id, id),
  constraint uq_invoice_series_branch_id unique (tenant_id, branch_id, id),
  constraint fk_invoice_series_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_invoice_series_edge_agent foreign key (tenant_id, edge_agent_id) references org.edge_agent (tenant_id, id),
  constraint fk_invoice_series_started_by foreign key (tenant_id, started_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_invoice_series_approval foreign key (tenant_id, start_approval_id) references iam.approval (tenant_id, id),
  constraint chk_invoice_series_issuer check (
       (issuer_kind = 'REGISTER'      and register_id is not null and edge_agent_id is null)
    or (issuer_kind = 'EDGE_AGENT'    and register_id is null and edge_agent_id is not null and document_type = 'INVOICE')
    or (issuer_kind = 'CLOUD'         and register_id is null and edge_agent_id is null and document_type = 'CREDIT_NOTE')
    or (issuer_kind = 'FISCAL_DEVICE' and register_id is null and edge_agent_id is null)),
  constraint chk_invoice_series_sub_series check (sub_series = 1
                                                  or (started_reason is not null and started_by_user_id is not null)),
  constraint chk_invoice_series_closed check ((status = 'CLOSED') = (closed_at is not null)
                                              and (status <> 'CLOSED' or closed_reason is not null))
);
comment on table bil.invoice_series is '[FR-BIL-005, FR-BIL-006, FR-SYN-006, BR-BIL-007, BR-BIL-012, Q-116, Q-206, R-502] A gap-free numbering series. Invoices: one ACTIVE series per POS register, prefix <branch code>-<register code>; the paying register issues the next number at the moment of issue, online or offline, and the counter is persisted on the device and mirrored to the edge agent. On re-pair numbering resumes from max(cloud last_issued_seq, mirrored_seq, device); a lost counter closes the series (COUNTER_LOST) and a manager starts the next sub-series (audited approval). Fallbacks: EDGE_AGENT single branch series if G-TAX rejects per-register series (R-502); FISCAL_DEVICE when an EFD/SDC governs numbering (R2). Credit notes (Mushak 6.7, own sequence, Q-206) use one CLOUD series per branch because refunds complete online only (Q-160). Training never uses a series (FR-PLT-016). Configuration, not operational data: no training flag.';
comment on column bil.invoice_series.register_id is 'ref csh.register (cross-context, no FK). One ACTIVE invoice series per register (uq_invoice_series_register_active).';
comment on column bil.invoice_series.prefix is 'Printed prefix: <branch code>-<register code> for sub-series 1 (e.g. DHK1-R2); later sub-series append -S<n> (DHK1-R2-S2); a fiscal-year reset (config, 1 July) appends the period (DHK1-R2-2627). Credit notes: <branch code>-CN. Number = prefix-<zero-padded seq>. Format [Verify] G-TAX.';
comment on column bil.invoice_series.period_label is 'Fiscal year (e.g. 2026-27) when the optional yearly reset on 1 July is configured; NULL = no reset (default, Q-206).';
comment on column bil.invoice_series.last_issued_seq is 'Highest sequence the cloud has accepted. Online issue takes the next number under a row lock; offline-issued numbers are accepted unchanged on sync and raise the max; gaps and duplicates go to bil.invoice_number_exception.';
comment on column bil.invoice_series.mirrored_seq is 'Last sequence the edge agent reported in its mirror of the register counter (FR-SYN-006).';
create unique index uq_invoice_series_number_space on bil.invoice_series (tenant_id, prefix, sub_series, coalesce(period_label, ''));
create unique index uq_invoice_series_register_active on bil.invoice_series (tenant_id, register_id, document_type)
  where status = 'ACTIVE' and register_id is not null;
create unique index uq_invoice_series_branch_active on bil.invoice_series (tenant_id, branch_id, document_type, issuer_kind)
  where status = 'ACTIVE' and register_id is null;
create trigger trg_invoice_series_touch before update on bil.invoice_series for each row execute function core.touch_updated_at();
alter table bil.invoice_series enable row level security;
alter table bil.invoice_series force row level security;
create policy tenant_isolation on bil.invoice_series
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Invoice (Mushak 6.3 superset) — append-only
-- ---------------------------------------------------------------------------
create table bil.invoice (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  check_id                uuid        not null,
  business_day_id         uuid        not null,
  reissue_no              smallint    not null default 0 check (reissue_no >= 0),
  replaces_invoice_id     uuid,
  series_id               uuid,
  register_id             uuid,
  seq                     bigint      check (seq > 0),
  invoice_no              text,
  is_number_conflict      boolean     not null default false,
  document_form           text        not null check (document_form in ('MUSHAK_6_3','TRAINING_RECEIPT')),
  issued_at               timestamptz not null,
  issued_by_user_id       uuid        not null,
  issued_device_id        uuid        not null,
  connectivity_mode       text        not null check (connectivity_mode in ('ONLINE','LAN_ONLY','DEVICE_ONLY')),
  template_code           text        not null,
  template_version        integer     not null check (template_version >= 1),
  supplier_legal_name     text        not null,
  supplier_trade_name     text,
  supplier_bin            text,
  supplier_address        text        not null,
  buyer_name              text,
  buyer_address           text,
  buyer_bin               text        check (buyer_bin ~ '^[0-9]{13}$'),
  currency                core.currency_code not null default 'BDT',
  gross_minor             bigint      not null check (gross_minor >= 0),
  discount_minor          bigint      not null check (discount_minor >= 0),
  value_excl_vat_minor    bigint      not null check (value_excl_vat_minor >= 0),
  vat_minor               bigint      not null check (vat_minor >= 0),
  sd_minor                bigint      not null check (sd_minor >= 0),
  total_incl_vat_minor    bigint      not null,
  rounding_minor          bigint      not null default 0,
  payable_minor           bigint      not null,
  payments_snapshot       jsonb       not null default '[]'::jsonb check (jsonb_typeof(payments_snapshot) = 'array'),
  fiscal_ref              text,
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  constraint pk_invoice primary key (id),
  constraint uq_invoice_tenant_id unique (tenant_id, id),
  constraint uq_invoice_check_reissue unique (tenant_id, check_id, reissue_no),
  constraint fk_invoice_check foreign key (tenant_id, branch_id, check_id) references bil."check" (tenant_id, branch_id, id),
  constraint fk_invoice_replaces foreign key (tenant_id, replaces_invoice_id) references bil.invoice (tenant_id, id),
  constraint fk_invoice_series foreign key (tenant_id, branch_id, series_id) references bil.invoice_series (tenant_id, branch_id, id),
  constraint fk_invoice_issued_by foreign key (tenant_id, issued_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_invoice_device foreign key (tenant_id, branch_id, issued_device_id) references org.device (tenant_id, branch_id, id),
  constraint chk_invoice_reissue check ((reissue_no = 0) = (replaces_invoice_id is null)),
  constraint chk_invoice_training check (
       (is_training and document_form = 'TRAINING_RECEIPT' and series_id is null and seq is null and invoice_no is null and not is_number_conflict)
    or (not is_training and document_form = 'MUSHAK_6_3' and series_id is not null and seq is not null and invoice_no is not null and register_id is not null)),
  constraint chk_invoice_value check (value_excl_vat_minor >= gross_minor - discount_minor),
  constraint chk_invoice_total check (total_incl_vat_minor = value_excl_vat_minor + vat_minor + sd_minor),
  constraint chk_invoice_payable check (payable_minor = total_incl_vat_minor + rounding_minor)
);
comment on table bil.invoice is '[FR-BIL-005, FR-BIL-006, FR-BIL-008, FR-PAY-004, BR-BIL-007, BR-BIL-008, BR-BIL-009, BR-BIL-012, Q-115, Q-116, Q-155, Q-262, FR-PLT-016] Immutable VAT invoice (superset Mushak 6.3), issued exactly once when a check becomes PAID, numbered from the paying register''s series at the moment of issue, online or offline — always final, never provisional. Snapshot of supplier (legal name, address, BIN), optional buyer (name, address, BIN; mandatory above the configured threshold), issue date AND time, totals (value excl. VAT, VAT, SD, total incl. VAT) and the cash rounding as a separate line after the total, outside the VAT base. A buyer-details correction issues a full Mushak 6.7 credit note and a re-issue (reissue_no + 1, replaces_invoice_id) with the next number (FR-BIL-008 AC-3). Training checks get an unnumbered TRAINING_RECEIPT row ("TRAINING — NOT A TAX INVOICE"). Corrections are credit notes; no UPDATE/DELETE.';
comment on column bil.invoice.business_day_id is 'ref csh.business_day (cross-context, no FK). Business day of issue = settlement day: revenue falls here (Q-221).';
comment on column bil.invoice.register_id is 'ref csh.register (cross-context, no FK). Paying register whose series numbered the invoice.';
comment on column bil.invoice.seq is 'Sequence in the series; gap-free per series (gaps and duplicates detected on sync go to bil.invoice_number_exception).';
comment on column bil.invoice.invoice_no is 'Printed number = series prefix-<zero-padded seq>, e.g. DHK1-R2-000123.';
comment on column bil.invoice.is_number_conflict is 'TRUE only when an offline-issued invoice arrives with a number the cloud already holds: the fact is accepted unchanged (the guest has the paper), excluded from the uniqueness index and a DUPLICATE exception is opened for review (FR-BIL-005 AC-4). Set at insert; never set online.';
comment on column bil.invoice.issued_at is 'Date and time of issue as printed (device clock at the moment of supply; FR-SYN-008 occurred_at semantics). created_at is when the cloud received it.';
comment on column bil.invoice.connectivity_mode is 'Mode of the issuing device at issue (ONLINE, LAN_ONLY, DEVICE_ONLY), for review of offline-issued numbers.';
comment on column bil.invoice.supplier_bin is 'Snapshot of org.branch.vat_bin, else org.legal_entity.vat_bin. NULL only for a NOT_REGISTERED legal entity (different template, [Verify] G-TAX).';
comment on column bil.invoice.buyer_name is 'Buyer details: personal data kept as legally required on invoices even after a customer erasure (BR-CUS-003).';
comment on column bil.invoice.rounding_minor is 'Cash rounding printed as a separate "Rounding" line after the invoice total, outside the VAT base (Q-155).';
comment on column bil.invoice.payments_snapshot is 'Payments that settled the check, each listed separately on the invoice (FR-PAY-004 AC-2): [{"paymentId","method","amountMinor","reference"}]. Snapshot document; payments themselves live in pay.';
comment on column bil.invoice.fiscal_ref is 'Fiscal device reference/QR when an EFD/SDC is enabled (FR-BIL-011, R2); NULL in R1 (adapter disabled). Submission tracking lives in intg.';
create unique index uq_invoice_series_seq on bil.invoice (tenant_id, series_id, seq) where seq is not null and not is_number_conflict;
create unique index uq_invoice_no on bil.invoice (tenant_id, invoice_no) where invoice_no is not null and not is_number_conflict;
create unique index uq_invoice_replaces on bil.invoice (tenant_id, replaces_invoice_id) where replaces_invoice_id is not null;
create index ix_invoice_business_day on bil.invoice (tenant_id, business_day_id) where not is_training;
create index ix_invoice_branch_issued on bil.invoice (tenant_id, branch_id, issued_at);
create trigger trg_invoice_append_only before update or delete on bil.invoice
  for each row execute function core.forbid_update_delete();
alter table bil.invoice enable row level security;
alter table bil.invoice force row level security;
create policy tenant_isolation on bil.invoice
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table bil.invoice_line (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  invoice_id              uuid        not null,
  line_no                 smallint    not null check (line_no >= 1),
  line_kind               text        not null check (line_kind in ('ITEM','CHARGE')),
  check_line_id           uuid,
  check_charge_id         uuid,
  order_item_id           uuid,
  description             core.i18n_text not null,
  quantity                integer     not null check (quantity > 0),
  unit_price_minor        bigint      not null check (unit_price_minor >= 0),
  discount_minor          bigint      not null default 0 check (discount_minor >= 0),
  value_excl_vat_minor    bigint      not null check (value_excl_vat_minor >= 0),
  tax_category_code       text,
  vat_rate_percent        core.percent not null default 0,
  vat_minor               bigint      not null default 0 check (vat_minor >= 0),
  sd_rate_percent         core.percent not null default 0,
  sd_minor                bigint      not null default 0 check (sd_minor >= 0),
  total_incl_vat_minor    bigint      not null,
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  constraint pk_invoice_line primary key (id),
  constraint uq_invoice_line_tenant_id unique (tenant_id, id),
  constraint uq_invoice_line_no unique (tenant_id, invoice_id, line_no),
  constraint fk_invoice_line_invoice foreign key (tenant_id, invoice_id) references bil.invoice (tenant_id, id),
  constraint fk_invoice_line_check_line foreign key (tenant_id, check_line_id) references bil.check_line (tenant_id, id),
  constraint fk_invoice_line_check_charge foreign key (tenant_id, check_charge_id) references bil.check_charge (tenant_id, id),
  constraint chk_invoice_line_kind check ((line_kind = 'ITEM' and check_line_id is not null and check_charge_id is null)
                                          or (line_kind = 'CHARGE' and check_charge_id is not null and check_line_id is null)),
  constraint chk_invoice_line_value check (value_excl_vat_minor = unit_price_minor * quantity - discount_minor),
  constraint chk_invoice_line_total check (total_incl_vat_minor = value_excl_vat_minor + vat_minor + sd_minor)
);
comment on table bil.invoice_line is '[FR-BIL-005, Q-115, BR-RPT-001] Immutable Mushak 6.3 line snapshot: description (EN/BN), quantity, unit price, value excl. VAT, VAT rate and amount, SD amount. ITEM lines come from check lines; CHARGE lines from VAT-base charges (service charge, packaging). Cash rounding is not a line (invoice.rounding_minor, printed after the total).';
comment on column bil.invoice_line.order_item_id is 'ref ord.order_item (cross-context, no FK), for item-based refunds and product reports.';
create trigger trg_invoice_line_append_only before update or delete on bil.invoice_line
  for each row execute function core.forbid_update_delete();
alter table bil.invoice_line enable row level security;
alter table bil.invoice_line force row level security;
create policy tenant_isolation on bil.invoice_line
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table bil.invoice_tax_line (
  tenant_id               uuid        not null,
  invoice_id              uuid        not null,
  tax_component           text        not null check (tax_component in ('VAT','SD')),
  tax_category_code       text        not null,
  rate_percent            core.percent not null,
  taxable_base_minor      bigint      not null check (taxable_base_minor >= 0),
  tax_minor               bigint      not null check (tax_minor >= 0),
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  constraint pk_invoice_tax_line primary key (tenant_id, invoice_id, tax_component, tax_category_code, rate_percent),
  constraint fk_invoice_tax_line_invoice foreign key (tenant_id, invoice_id) references bil.invoice (tenant_id, id)
);
comment on table bil.invoice_tax_line is '[FR-BIL-005, FR-RPT-006, Q-112, Q-221] Immutable tax breakdown of an invoice per component (VAT, SD) and tax category/rate: taxable base and tax. Σ tax_minor per component = invoice.vat_minor / sd_minor (SI-BIL-08). Source of the Mushak 9.1-ready VAT summary.';
create trigger trg_invoice_tax_line_append_only before update or delete on bil.invoice_tax_line
  for each row execute function core.forbid_update_delete();
alter table bil.invoice_tax_line enable row level security;
alter table bil.invoice_tax_line force row level security;
create policy tenant_isolation on bil.invoice_tax_line
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Credit note (Mushak 6.7) — append-only, FR-BIL-006
-- ---------------------------------------------------------------------------
create table bil.credit_note (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  invoice_id              uuid        not null,
  business_day_id         uuid        not null,
  series_id               uuid,
  seq                     bigint      check (seq > 0),
  credit_note_no          text,
  document_form           text        not null check (document_form in ('MUSHAK_6_7','TRAINING_CREDIT_NOTE')),
  reason_kind             text        not null check (reason_kind in ('REFUND','BUYER_CORRECTION','OTHER_CORRECTION')),
  reason_code             text        not null check (length(trim(reason_code)) > 0),
  reason_text             text,
  refund_id               uuid,
  replacement_invoice_id  uuid,
  issued_at               timestamptz not null,
  issued_by_user_id       uuid        not null,
  approval_id             uuid,
  device_id               uuid,
  template_code           text        not null,
  template_version        integer     not null check (template_version >= 1),
  currency                core.currency_code not null default 'BDT',
  value_excl_vat_minor    bigint      not null check (value_excl_vat_minor >= 0),
  vat_minor               bigint      not null check (vat_minor >= 0),
  sd_minor                bigint      not null default 0 check (sd_minor >= 0),
  total_incl_vat_minor    bigint      not null check (total_incl_vat_minor > 0),
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  constraint pk_credit_note primary key (id),
  constraint uq_credit_note_tenant_id unique (tenant_id, id),
  constraint fk_credit_note_invoice foreign key (tenant_id, invoice_id) references bil.invoice (tenant_id, id),
  constraint fk_credit_note_series foreign key (tenant_id, branch_id, series_id) references bil.invoice_series (tenant_id, branch_id, id),
  constraint fk_credit_note_replacement foreign key (tenant_id, replacement_invoice_id) references bil.invoice (tenant_id, id),
  constraint fk_credit_note_issued_by foreign key (tenant_id, issued_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_credit_note_approval foreign key (tenant_id, approval_id) references iam.approval (tenant_id, id),
  constraint fk_credit_note_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id),
  constraint chk_credit_note_training check (
       (is_training and document_form = 'TRAINING_CREDIT_NOTE' and series_id is null and seq is null and credit_note_no is null)
    or (not is_training and document_form = 'MUSHAK_6_7' and series_id is not null and seq is not null and credit_note_no is not null)),
  constraint chk_credit_note_refund check ((reason_kind = 'REFUND') = (refund_id is not null)),
  constraint chk_credit_note_replacement check ((reason_kind = 'BUYER_CORRECTION') = (replacement_invoice_id is not null)),
  constraint chk_credit_note_total check (total_incl_vat_minor = value_excl_vat_minor + vat_minor + sd_minor)
);
comment on table bil.credit_note is '[FR-BIL-006, FR-BIL-008, FR-PAY-010, BR-BIL-009, BR-PAY-013, Q-206, Q-160] Immutable Mushak 6.7 credit note referencing the original invoice, with its own gap-free sequence (CLOUD series per branch). Issued when a refund COMPLETES (amount incl. proportional VAT, computed by the calculator) or for a buyer-details correction (full amount, paired with the replacement invoice). Refunds complete online only, so credit notes are always numbered by the cloud. Σ credit notes of an invoice ≤ its total (SI-BIL-10).';
comment on column bil.credit_note.business_day_id is 'ref csh.business_day (cross-context, no FK). Day the credit note is issued: refunds reduce figures on that day (Q-221).';
comment on column bil.credit_note.refund_id is 'ref pay.refund (cross-context, no FK). One credit note per refund (uq_credit_note_refund).';
create unique index uq_credit_note_series_seq on bil.credit_note (tenant_id, series_id, seq) where seq is not null;
create unique index uq_credit_note_no on bil.credit_note (tenant_id, credit_note_no) where credit_note_no is not null;
create unique index uq_credit_note_refund on bil.credit_note (tenant_id, refund_id) where refund_id is not null;
create index ix_credit_note_invoice on bil.credit_note (tenant_id, invoice_id);
create index ix_credit_note_business_day on bil.credit_note (tenant_id, business_day_id) where not is_training;
create trigger trg_credit_note_append_only before update or delete on bil.credit_note
  for each row execute function core.forbid_update_delete();
alter table bil.credit_note enable row level security;
alter table bil.credit_note force row level security;
create policy tenant_isolation on bil.credit_note
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table bil.credit_note_line (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  credit_note_id          uuid        not null,
  line_no                 smallint    not null check (line_no >= 1),
  invoice_line_id         uuid,
  description             core.i18n_text not null,
  quantity                integer     not null check (quantity > 0),
  value_excl_vat_minor    bigint      not null check (value_excl_vat_minor >= 0),
  tax_category_code       text,
  vat_rate_percent        core.percent not null default 0,
  vat_minor               bigint      not null default 0 check (vat_minor >= 0),
  sd_rate_percent         core.percent not null default 0,
  sd_minor                bigint      not null default 0 check (sd_minor >= 0),
  total_incl_vat_minor    bigint      not null,
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  constraint pk_credit_note_line primary key (id),
  constraint uq_credit_note_line_no unique (tenant_id, credit_note_id, line_no),
  constraint fk_credit_note_line_note foreign key (tenant_id, credit_note_id) references bil.credit_note (tenant_id, id),
  constraint fk_credit_note_line_invoice_line foreign key (tenant_id, invoice_line_id) references bil.invoice_line (tenant_id, id),
  constraint chk_credit_note_line_total check (total_incl_vat_minor = value_excl_vat_minor + vat_minor + sd_minor)
);
comment on table bil.credit_note_line is '[FR-BIL-006, FR-PAY-010, Q-206] Immutable Mushak 6.7 line: what is credited against which invoice line (item-based refunds) or a single proportional line (amount refunds). Σ lines = credit_note totals (SI-BIL-09).';
create trigger trg_credit_note_line_append_only before update or delete on bil.credit_note_line
  for each row execute function core.forbid_update_delete();
alter table bil.credit_note_line enable row level security;
alter table bil.credit_note_line force row level security;
create policy tenant_isolation on bil.credit_note_line
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Invoice-number exceptions (gaps, duplicates, lost counters) — FR-BIL-005 AC-3/AC-4/AC-5
-- ---------------------------------------------------------------------------
create table bil.invoice_number_exception (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  series_id               uuid        not null,
  kind                    text        not null check (kind in ('GAP','DUPLICATE','COUNTER_LOST')),
  seq_from                bigint      check (seq_from > 0),
  seq_to                  bigint,
  invoice_id              uuid,
  detected_at             timestamptz not null,
  status                  text        not null default 'OPEN' check (status in ('OPEN','EXPLAINED','AUTO_RESOLVED')),
  explanation             text,
  resolved_by_user_id     uuid,
  resolved_at             timestamptz,
  conflict_case_id        uuid,
  version                 integer     not null default 1,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  constraint pk_invoice_number_exception primary key (id),
  constraint fk_invoice_number_exception_series foreign key (tenant_id, branch_id, series_id) references bil.invoice_series (tenant_id, branch_id, id),
  constraint fk_invoice_number_exception_invoice foreign key (tenant_id, invoice_id) references bil.invoice (tenant_id, id),
  constraint fk_invoice_number_exception_resolved_by foreign key (tenant_id, resolved_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_invoice_number_exception_range check (seq_to is null or seq_to >= seq_from),
  constraint chk_invoice_number_exception_kind check ((kind = 'DUPLICATE') = (invoice_id is not null)
                                                      and (kind = 'COUNTER_LOST' or seq_from is not null)),
  constraint chk_invoice_number_exception_explained check (status <> 'EXPLAINED'
                                                           or (explanation is not null and resolved_by_user_id is not null and resolved_at is not null))
);
comment on table bil.invoice_number_exception is '[FR-BIL-005, BR-BIL-007, BR-BIL-012, FR-SYN-009, NFR-AUD-001] Review queue for invoice-numbering anomalies: GAP (missing seq range, e.g. a crash; AUTO_RESOLVED if the missing invoices arrive later by sync), DUPLICATE (an offline invoice re-used a number; the invoice is stored with is_number_conflict), COUNTER_LOST (a register counter could not be recovered and a new sub-series was started). Every exception raises an alert; explanation is mandatory to close it and is also written to the audit log.';
comment on column bil.invoice_number_exception.conflict_case_id is 'ref syn conflict case (cross-context, no FK) when the anomaly came from an offline replay; open cases block day close (BR-SYN-019).';
create index ix_invoice_number_exception_open on bil.invoice_number_exception (tenant_id, branch_id) where status = 'OPEN';
create trigger trg_invoice_number_exception_touch before update on bil.invoice_number_exception for each row execute function core.touch_updated_at();
alter table bil.invoice_number_exception enable row level security;
alter table bil.invoice_number_exception force row level security;
create policy tenant_isolation on bil.invoice_number_exception
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Receipt print log (pre-bill, invoice, credit note, payment slip) — FR-BIL-004, FR-BIL-009
-- ---------------------------------------------------------------------------
create table bil.receipt_print_log (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  document_type           text        not null check (document_type in ('PRE_BILL','INVOICE','CREDIT_NOTE','PAYMENT_SLIP')),
  check_id                uuid,
  invoice_id              uuid,
  credit_note_id          uuid,
  payment_id              uuid,
  copy_no                 integer     not null check (copy_no >= 0),
  language                text        not null default 'en' check (language in ('en','bn')),
  printed_by_user_id      uuid        not null,
  device_id               uuid        not null,
  printer_id              uuid,
  printed_at              timestamptz not null,
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  constraint pk_receipt_print_log primary key (id),
  constraint fk_receipt_print_log_check foreign key (tenant_id, check_id) references bil."check" (tenant_id, id),
  constraint fk_receipt_print_log_invoice foreign key (tenant_id, invoice_id) references bil.invoice (tenant_id, id),
  constraint fk_receipt_print_log_credit_note foreign key (tenant_id, credit_note_id) references bil.credit_note (tenant_id, id),
  constraint fk_receipt_print_log_user foreign key (tenant_id, printed_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_receipt_print_log_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id),
  constraint fk_receipt_print_log_printer foreign key (tenant_id, branch_id, printer_id) references org.printer (tenant_id, branch_id, id),
  constraint chk_receipt_print_log_document check (
       (document_type = 'PRE_BILL'     and check_id is not null and invoice_id is null and credit_note_id is null and payment_id is null)
    or (document_type = 'INVOICE'      and invoice_id is not null and credit_note_id is null and payment_id is null)
    or (document_type = 'CREDIT_NOTE'  and credit_note_id is not null and invoice_id is null and payment_id is null)
    or (document_type = 'PAYMENT_SLIP' and payment_id is not null and invoice_id is null and credit_note_id is null))
);
comment on table bil.receipt_print_log is '[FR-BIL-004, FR-BIL-009, BR-BIL-010, Q-115] Append-only log of every print of a guest check (pre-bill, "not a tax invoice"), invoice, credit note or payment slip (partial payer, FR-BIL-002). copy_no 0 = original; ≥ 1 = reprint, printed "COPY / প্রতিলিপি" with the count, requires billing.receipt.reprint and is also audited (aud).';
comment on column bil.receipt_print_log.payment_id is 'ref pay.payment (cross-context, no FK) for PAYMENT_SLIP.';
create unique index uq_receipt_print_log_copy on bil.receipt_print_log
  (tenant_id, document_type, coalesce(invoice_id, credit_note_id, payment_id, check_id), copy_no);
create trigger trg_receipt_print_log_append_only before update or delete on bil.receipt_print_log
  for each row execute function core.forbid_update_delete();
alter table bil.receipt_print_log enable row level security;
alter table bil.receipt_print_log force row level security;
create policy tenant_isolation on bil.receipt_print_log
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
grant usage on schema bil to app_runtime, app_platform, app_readonly;
grant select, insert, update on all tables in schema bil to app_runtime;
revoke update on bil.invoice, bil.invoice_line, bil.invoice_tax_line, bil.credit_note,
                 bil.credit_note_line, bil.receipt_print_log from app_runtime;      -- append-only
grant select on all tables in schema bil to app_readonly;
grant all on all tables in schema bil to app_platform;
