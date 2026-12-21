-- =============================================================================
-- 200_csh.sql — CSH Cash & Shifts (schema csh)
-- Phase 2 / D-02 · Conventions: ../../design-conventions.md · Doc: ../csh.md
-- Owns: register (cash drawer bound to one POS device), business day (with carry-over list),
--       shift (+ shared-drawer members), cash counts by denomination, cash movements (append-only),
--       Z reports (append-only).
-- FKs: inside csh, and to the anchors org / iam / plt only. References to pay, bil and ord are plain
-- uuid columns with a "ref … (cross-context, no FK)" comment (design-conventions §1.2).
-- Money: bigint minor units (poisha); currency on header rows.
-- =============================================================================

create schema if not exists csh;
comment on schema csh is 'CSH Cash & Shifts: registers, business days, shifts, cash counts, cash movements, Z reports. [FR-CSH-001..010, FR-ORD-017]';

-- ---------------------------------------------------------------------------
-- Register (cash drawer) — FR-CSH-001
-- ---------------------------------------------------------------------------
create table csh.register (
  id                    uuid        not null,
  tenant_id             uuid        not null,
  branch_id             uuid        not null,
  code                  text        not null check (code ~ '^[A-Z0-9]{1,6}$'),
  name                  text        not null check (length(trim(name)) > 0),
  device_id             uuid,
  bound_at              timestamptz,
  drawer_printer_id     uuid,
  is_active             boolean     not null default true,
  archived_at           timestamptz,
  version               integer     not null default 1,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  constraint pk_register primary key (id),
  constraint uq_register_tenant_id unique (tenant_id, id),
  constraint uq_register_branch_id unique (tenant_id, branch_id, id),
  constraint uq_register_code unique (tenant_id, branch_id, code),
  constraint fk_register_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_register_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id),
  constraint fk_register_drawer_printer foreign key (tenant_id, branch_id, drawer_printer_id) references org.printer (tenant_id, branch_id, id),
  constraint chk_register_binding check ((device_id is null) = (bound_at is null)),
  constraint chk_register_archived check (archived_at is null or (device_id is null and not is_active))
);
comment on table csh.register is '[FR-CSH-001, FR-BIL-005, BR-BIL-012, BR-PAY-002] A cash drawer of a branch, bound to at most one POS device at a time. The register code is part of the invoice-series prefix <branch code>-<register code> (bil.invoice_series), so it never changes once an invoice was issued (service-enforced). A device without a register can take orders but not cash. Master data: no training flag.';
comment on column csh.register.code is 'Short register code, unique per branch (e.g. R1, R2). Immutable after the first invoice of its series (SI-CSH-02).';
comment on column csh.register.device_id is 'Currently bound POS device (role mode POS, same branch by composite FK). One active binding per device (uq_register_device); rebinding requires unbinding first (FR-CSH-001 AC-1). Binding changes are audited.';
comment on column csh.register.drawer_printer_id is 'Receipt printer that kicks this drawer (FR-INT-002, Q-312: drawer via receipt printer); same branch.';
create unique index uq_register_device on csh.register (tenant_id, device_id) where device_id is not null;
create trigger trg_register_touch before update on csh.register for each row execute function core.touch_updated_at();
alter table csh.register enable row level security;
alter table csh.register force row level security;
create policy tenant_isolation on csh.register
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Business day — FR-ORD-017, FR-CSH-008
-- ---------------------------------------------------------------------------
create table csh.business_day (
  id                        uuid        not null,
  tenant_id                 uuid        not null,
  branch_id                 uuid        not null,
  business_date             date        not null,
  status                    text        not null default 'OPEN' check (status in ('OPEN','CLOSING','CLOSED')),
  cutover_time              time        not null default '04:00',
  opened_at                 timestamptz not null,
  opened_by_user_id         uuid,
  is_auto_opened            boolean     not null default false,
  closing_started_at        timestamptz,
  closing_started_by_user_id uuid,
  closed_at                 timestamptz,
  closed_by_user_id         uuid,
  is_auto_closed            boolean     not null default false,
  close_summary             jsonb,
  is_training               boolean     not null default false,
  version                   integer     not null default 1,
  created_at                timestamptz not null default now(),
  updated_at                timestamptz not null default now(),
  constraint pk_business_day primary key (id),
  constraint uq_business_day_tenant_id unique (tenant_id, id),
  constraint uq_business_day_branch_id unique (tenant_id, branch_id, id),
  constraint fk_business_day_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_business_day_opened_by foreign key (tenant_id, opened_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_business_day_closing_by foreign key (tenant_id, closing_started_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_business_day_closed_by foreign key (tenant_id, closed_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_business_day_opened check (is_auto_opened or opened_by_user_id is not null),
  constraint chk_business_day_closing check (status = 'OPEN' or closing_started_at is not null),
  constraint chk_business_day_closed check ((status = 'CLOSED') = (closed_at is not null)
                                            and (status <> 'CLOSED' or ((is_auto_closed or closed_by_user_id is not null) and close_summary is not null))),
  constraint chk_business_day_summary check (close_summary is null or jsonb_typeof(close_summary) = 'object')
);
comment on table csh.business_day is '[FR-ORD-017, FR-CSH-008, BR-CSH-007, BR-SYN-019, BR-RPT-002, Q-404] Trading day of a branch, independent of calendar midnight. OPEN → CLOSING → CLOSED (CLOSING → OPEN on abort). At most one non-CLOSED day per branch (uq_business_day_current), so orders created while the previous day is still OPEN belong to it. Every order, check, payment, shift and movement is stamped with business_day_id. Close is blocked until all shifts are CLOSED, no payment is PENDING, every order is settled, voided or carried over (csh.business_day_carry_over), takeaway is resolved, and no sync conflict case is open (checked by the service across contexts). Figures of a CLOSED day are final.';
comment on column csh.business_day.business_date is 'Calendar date the trading day is named after (branch time zone). Unique per branch for LIVE days.';
comment on column csh.business_day.cutover_time is 'Snapshot of business_day.cutover_time (default 04:00 local) used to auto-select or auto-open the day and to carry over dine-in sessions that cross it (Q-404).';
comment on column csh.business_day.close_summary is 'Day-close summary snapshot (printable/exportable, FR-CSH-008 AC-3): shift list, carried-over orders, acknowledged sync backlog, totals. Settings-style document, not queried relationally.';
comment on column csh.business_day.is_training is 'Copied from org.branch.operating_mode = TRAINING (FR-PLT-016). The branch must have no non-CLOSED training day when it goes LIVE (purged or closed first).';
create unique index uq_business_day_current on csh.business_day (tenant_id, branch_id) where status <> 'CLOSED';
create unique index uq_business_day_date on csh.business_day (tenant_id, branch_id, business_date) where not is_training;
create index ix_business_day_branch_date on csh.business_day (tenant_id, branch_id, business_date desc);
create trigger trg_business_day_touch before update on csh.business_day for each row execute function core.touch_updated_at();
alter table csh.business_day enable row level security;
alter table csh.business_day force row level security;
create policy tenant_isolation on csh.business_day
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table csh.business_day_carry_over (
  id                    uuid        not null,
  tenant_id             uuid        not null,
  branch_id             uuid        not null,
  business_day_id       uuid        not null,
  order_id              uuid        not null,
  dining_session_id     uuid,
  kind                  text        not null check (kind in ('AUTO_DINE_IN_SESSION','MANUAL_TAKEAWAY','MANUAL_OTHER')),
  reason                text,
  decided_by_user_id    uuid,
  approval_id           uuid,
  occurred_at           timestamptz not null,
  is_training           boolean     not null default false,
  created_at            timestamptz not null default now(),
  constraint pk_business_day_carry_over primary key (id),
  constraint uq_business_day_carry_over_order unique (tenant_id, business_day_id, order_id),
  constraint fk_business_day_carry_over_day foreign key (tenant_id, branch_id, business_day_id) references csh.business_day (tenant_id, branch_id, id),
  constraint fk_business_day_carry_over_user foreign key (tenant_id, decided_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_business_day_carry_over_approval foreign key (tenant_id, approval_id) references iam.approval (tenant_id, id),
  constraint chk_business_day_carry_over_manual check (kind = 'AUTO_DINE_IN_SESSION'
                                                       or (reason is not null and length(trim(reason)) > 0 and decided_by_user_id is not null))
);
comment on table csh.business_day_carry_over is '[FR-CSH-008, Q-404, Q-221] Append-only list of orders carried over at day close: dine-in sessions that cross the cutoff carry over automatically; unpaid takeaway or other open orders only with a manager reason. The order keeps its original business_day_id; its revenue falls on the business day its check is settled (Q-221). Listed on the day-close summary.';
comment on column csh.business_day_carry_over.business_day_id is 'The day being closed (the day the order is carried over FROM).';
comment on column csh.business_day_carry_over.order_id is 'ref ord.order (cross-context, no FK).';
comment on column csh.business_day_carry_over.dining_session_id is 'ref ord.dining_session (cross-context, no FK); set for AUTO_DINE_IN_SESSION.';
create trigger trg_business_day_carry_over_append_only before update or delete on csh.business_day_carry_over
  for each row execute function core.forbid_update_delete();
alter table csh.business_day_carry_over enable row level security;
alter table csh.business_day_carry_over force row level security;
create policy tenant_isolation on csh.business_day_carry_over
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Shift — FR-CSH-002, FR-CSH-005, FR-CSH-006
-- ---------------------------------------------------------------------------
create table csh.shift (
  id                          uuid        not null,
  tenant_id                   uuid        not null,
  branch_id                   uuid        not null,
  register_id                 uuid        not null,
  business_day_id             uuid        not null,
  cashier_user_id             uuid        not null,
  shift_mode                  text        not null default 'SINGLE_CASHIER' check (shift_mode in ('SINGLE_CASHIER','SHARED_DRAWER')),
  status                      text        not null default 'OPEN' check (status in ('OPEN','CLOSING','PENDING_APPROVAL','CLOSED')),
  currency                    core.currency_code not null default 'BDT',
  opened_at                   timestamptz not null,
  opened_device_id            uuid        not null,
  opening_count_id            uuid,
  opening_float_minor         bigint      not null check (opening_float_minor >= 0),
  previous_left_in_drawer_minor bigint    check (previous_left_in_drawer_minor >= 0),
  opening_variance_minor      bigint,
  closing_started_at          timestamptz,
  closing_count_id            uuid,
  expected_cash_minor         bigint,
  counted_cash_minor          bigint      check (counted_cash_minor >= 0),
  cash_variance_minor         bigint,
  expected_card_minor         bigint      check (expected_card_minor >= 0),
  card_slip_total_minor       bigint      check (card_slip_total_minor >= 0),
  card_variance_minor         bigint,
  left_in_drawer_minor        bigint      check (left_in_drawer_minor >= 0),
  variance_threshold_minor    bigint      not null default 10000 check (variance_threshold_minor >= 0),
  variance_note               text,
  variance_approval_id        uuid,
  is_blind_close              boolean     not null default false,
  closed_at                   timestamptz,
  closed_by_user_id           uuid,
  closed_device_id            uuid,
  is_closed_offline           boolean     not null default false,
  is_training                 boolean     not null default false,
  version                     integer     not null default 1,
  created_at                  timestamptz not null default now(),
  updated_at                  timestamptz not null default now(),
  constraint pk_shift primary key (id),
  constraint uq_shift_tenant_id unique (tenant_id, id),
  constraint uq_shift_branch_id unique (tenant_id, branch_id, id),
  constraint fk_shift_register foreign key (tenant_id, branch_id, register_id) references csh.register (tenant_id, branch_id, id),
  constraint fk_shift_business_day foreign key (tenant_id, branch_id, business_day_id) references csh.business_day (tenant_id, branch_id, id),
  constraint fk_shift_cashier foreign key (tenant_id, cashier_user_id) references iam.app_user (tenant_id, id),
  constraint fk_shift_opened_device foreign key (tenant_id, branch_id, opened_device_id) references org.device (tenant_id, branch_id, id),
  constraint fk_shift_closed_device foreign key (tenant_id, branch_id, closed_device_id) references org.device (tenant_id, branch_id, id),
  constraint fk_shift_closed_by foreign key (tenant_id, closed_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_shift_variance_approval foreign key (tenant_id, variance_approval_id) references iam.approval (tenant_id, id),
  constraint chk_shift_opening_variance check (opening_variance_minor is null
                                               or opening_variance_minor = opening_float_minor - previous_left_in_drawer_minor),
  constraint chk_shift_closing check (status = 'OPEN' or closing_started_at is not null),
  constraint chk_shift_counted check (status in ('OPEN','CLOSING')
                                      or (closing_count_id is not null and expected_cash_minor is not null and counted_cash_minor is not null)),
  constraint chk_shift_cash_variance check (cash_variance_minor is null
                                            or cash_variance_minor = counted_cash_minor - expected_cash_minor),
  constraint chk_shift_card_variance check (card_variance_minor is null
                                            or card_variance_minor = card_slip_total_minor - expected_card_minor),
  constraint chk_shift_closed check ((status = 'CLOSED') = (closed_at is not null)
                                     and (status <> 'CLOSED' or closed_by_user_id is not null)),
  constraint chk_shift_variance_approved check (
    status <> 'CLOSED'
    or variance_approval_id is not null
    or (abs(coalesce(cash_variance_minor, 0)) <= variance_threshold_minor
        and abs(coalesce(card_variance_minor, 0)) <= variance_threshold_minor)),
  constraint chk_shift_variance_note check (
    status not in ('PENDING_APPROVAL','CLOSED')
    or coalesce(cash_variance_minor, 0) = 0
    or (variance_note is not null and length(trim(variance_note)) > 0))
);
comment on table csh.shift is '[FR-CSH-002, FR-CSH-005, FR-CSH-006, BR-CSH-001, BR-CSH-004, BR-CSH-005, Q-210, Q-227, Q-006] One cashier''s accountability period on one register: OPEN → CLOSING → CLOSED, or CLOSING → PENDING_APPROVAL → CLOSED when a variance exceeds the threshold (CLOSING → OPEN on cancel). At most one non-CLOSED shift per register (uq_shift_register_open). Default mode SINGLE_CASHIER: one drawer, one cashier; handover = count + close, then the next cashier opens a new shift. Expected cash = Σ csh.cash_movement.amount_minor of the shift (opening float included). Closed offline: the server recomputes the variance on sync and raises a conflict case on any difference (FR-CSH-005 AC-4).';
comment on column csh.shift.register_id is 'Register (same branch). Cash payments require an OPEN shift on the capturing device''s register (BR-PAY-002).';
comment on column csh.shift.cashier_user_id is 'Accountable cashier. In SHARED_DRAWER mode (config cash.shift_mode, default off) further cashiers are listed in csh.shift_member.';
comment on column csh.shift.shift_mode is 'Snapshot of cash.shift_mode at open (Q-210: SINGLE_CASHIER default).';
comment on column csh.shift.previous_left_in_drawer_minor is 'Amount the previous shift of this register left in the drawer; differences to the opening count are recorded as opening_variance_minor (FR-CSH-002).';
comment on column csh.shift.expected_cash_minor is 'Server-computed expected cash at count time = Σ cash_movement.amount_minor (float + cash sales − voids − cash refunds + paid-ins − paid-outs − drops). Hidden from the cashier until submitted when is_blind_close (FR-CSH-010, R2).';
comment on column csh.shift.expected_card_minor is 'Σ CARD_EXTERNAL payments captured in this shift (not voided); compared with card_slip_total_minor from the terminal settlement slip (Q-006, FR-CSH-005 AC-5).';
comment on column csh.shift.variance_threshold_minor is 'Snapshot of the variance threshold applied (pilot default ±৳100 = 10000 poisha, Q-227). |variance| above it needs variance_approval_id (cash.shift.approve_variance; approver ≠ cashier unless self-approval allowed, flagged in iam.approval).';
comment on column csh.shift.variance_approval_id is 'iam.approval of the manager who approved the variance (PENDING_APPROVAL → CLOSED, event cash.shift.variance_approved).';
create unique index uq_shift_register_open on csh.shift (tenant_id, register_id) where status <> 'CLOSED';
create index ix_shift_business_day on csh.shift (tenant_id, business_day_id, status);
create index ix_shift_cashier on csh.shift (tenant_id, cashier_user_id, opened_at desc);
create trigger trg_shift_touch before update on csh.shift for each row execute function core.touch_updated_at();
alter table csh.shift enable row level security;
alter table csh.shift force row level security;
create policy tenant_isolation on csh.shift
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table csh.shift_member (
  tenant_id     uuid        not null,
  shift_id      uuid        not null,
  user_id       uuid        not null,
  joined_at     timestamptz not null,
  left_at       timestamptz,
  is_training   boolean     not null default false,
  created_at    timestamptz not null default now(),
  constraint pk_shift_member primary key (tenant_id, shift_id, user_id),
  constraint fk_shift_member_shift foreign key (tenant_id, shift_id) references csh.shift (tenant_id, id),
  constraint fk_shift_member_user foreign key (tenant_id, user_id) references iam.app_user (tenant_id, id),
  constraint chk_shift_member_period check (left_at is null or left_at >= joined_at)
);
comment on table csh.shift_member is '[FR-CSH-002, Q-210] Additional cashiers of a SHARED_DRAWER shift (mode off by default). Empty in SINGLE_CASHIER mode (service-enforced).';
alter table csh.shift_member enable row level security;
alter table csh.shift_member force row level security;
create policy tenant_isolation on csh.shift_member
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Cash counts (by denomination or total) — FR-CSH-002 AC-3, FR-CSH-005
-- ---------------------------------------------------------------------------
create table csh.cash_count (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  shift_id                uuid        not null,
  count_kind              text        not null check (count_kind in ('OPENING','CLOSING','RECOUNT')),
  count_method            text        not null check (count_method in ('DENOMINATION','TOTAL')),
  currency                core.currency_code not null default 'BDT',
  cash_total_minor        bigint      not null check (cash_total_minor >= 0),
  card_slip_total_minor   bigint      check (card_slip_total_minor >= 0),
  mfs_total_minor         bigint      check (mfs_total_minor >= 0),
  left_in_drawer_minor    bigint      check (left_in_drawer_minor >= 0),
  counted_by_user_id      uuid        not null,
  device_id               uuid        not null,
  note                    text,
  occurred_at             timestamptz not null,
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  constraint pk_cash_count primary key (id),
  constraint uq_cash_count_tenant_id unique (tenant_id, id),
  constraint fk_cash_count_shift foreign key (tenant_id, branch_id, shift_id) references csh.shift (tenant_id, branch_id, id),
  constraint fk_cash_count_user foreign key (tenant_id, counted_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_cash_count_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id),
  constraint chk_cash_count_opening check (count_kind <> 'OPENING' or (card_slip_total_minor is null and mfs_total_minor is null))
);
comment on table csh.cash_count is '[FR-CSH-002, FR-CSH-005, Q-006] Append-only drawer count: opening float, closing count, or a recount after a cancelled close. A recount is a new row; csh.shift.opening_count_id / closing_count_id point at the count that was used. Closing counts also carry the card terminal settlement-slip total and the MFS total for non-cash variance.';
comment on column csh.cash_count.count_method is 'DENOMINATION (lines in csh.denomination_count, which must sum to cash_total_minor) or TOTAL, per configuration (FR-CSH-002 AC-3).';
comment on column csh.cash_count.card_slip_total_minor is 'Total printed on the standalone terminal''s settlement slip (Q-006).';
comment on column csh.cash_count.left_in_drawer_minor is 'Cash left in the drawer for the next shift (becomes its previous_left_in_drawer_minor).';
create index ix_cash_count_shift on csh.cash_count (tenant_id, shift_id, occurred_at);
create trigger trg_cash_count_append_only before update or delete on csh.cash_count
  for each row execute function core.forbid_update_delete();
alter table csh.cash_count enable row level security;
alter table csh.cash_count force row level security;
create policy tenant_isolation on csh.cash_count
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

alter table csh.shift
  add constraint fk_shift_opening_count foreign key (tenant_id, opening_count_id) references csh.cash_count (tenant_id, id),
  add constraint fk_shift_closing_count foreign key (tenant_id, closing_count_id) references csh.cash_count (tenant_id, id);

create table csh.denomination_count (
  tenant_id           uuid        not null,
  cash_count_id       uuid        not null,
  denomination_minor  bigint      not null check (denomination_minor > 0),
  kind                text        not null check (kind in ('NOTE','COIN')),
  quantity            integer     not null check (quantity >= 0),
  amount_minor        bigint      not null generated always as (denomination_minor * quantity) stored,
  is_training         boolean     not null default false,
  created_at          timestamptz not null default now(),
  constraint pk_denomination_count primary key (tenant_id, cash_count_id, denomination_minor, kind),
  constraint fk_denomination_count_count foreign key (tenant_id, cash_count_id) references csh.cash_count (tenant_id, id)
);
comment on table csh.denomination_count is '[FR-CSH-002, FR-CSH-005] Append-only lines of a DENOMINATION count: BDT notes 2, 5, 10, 20, 50, 100, 200, 500, 1000 and coins 1, 2, 5 ([Verify] current legal tender; the list is configuration, not schema). Σ amount_minor = csh.cash_count.cash_total_minor (SI-CSH-05).';
comment on column csh.denomination_count.denomination_minor is 'Face value in poisha (৳500 note = 50000).';
create trigger trg_denomination_count_append_only before update or delete on csh.denomination_count
  for each row execute function core.forbid_update_delete();
alter table csh.denomination_count enable row level security;
alter table csh.denomination_count force row level security;
create policy tenant_isolation on csh.denomination_count
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Cash movements (append-only, signed amounts) — FR-CSH-003, 004, 009
-- ---------------------------------------------------------------------------
create table csh.cash_movement (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  shift_id                uuid        not null,
  register_id             uuid        not null,
  business_day_id         uuid        not null,
  kind                    text        not null check (kind in ('OPENING_FLOAT','CASH_SALE','CASH_SALE_VOID','CASH_REFUND',
                                                               'PAID_IN','PAID_OUT','DROP','NO_SALE','CORRECTION')),
  amount_minor            bigint      not null,
  currency                core.currency_code not null default 'BDT',
  reason_code             text,
  note                    text,
  payment_id              uuid,
  refund_id               uuid,
  reverses_movement_id    uuid,
  approval_id             uuid,
  witness_user_id         uuid,
  created_by_user_id      uuid        not null,
  device_id               uuid        not null,
  occurred_at             timestamptz not null,
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  constraint pk_cash_movement primary key (id),
  constraint uq_cash_movement_tenant_id unique (tenant_id, id),
  constraint fk_cash_movement_shift foreign key (tenant_id, branch_id, shift_id) references csh.shift (tenant_id, branch_id, id),
  constraint fk_cash_movement_register foreign key (tenant_id, branch_id, register_id) references csh.register (tenant_id, branch_id, id),
  constraint fk_cash_movement_business_day foreign key (tenant_id, branch_id, business_day_id) references csh.business_day (tenant_id, branch_id, id),
  constraint fk_cash_movement_reverses foreign key (tenant_id, reverses_movement_id) references csh.cash_movement (tenant_id, id),
  constraint fk_cash_movement_approval foreign key (tenant_id, approval_id) references iam.approval (tenant_id, id),
  constraint fk_cash_movement_witness foreign key (tenant_id, witness_user_id) references iam.app_user (tenant_id, id),
  constraint fk_cash_movement_created_by foreign key (tenant_id, created_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_cash_movement_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id),
  constraint chk_cash_movement_sign check (
       (kind in ('OPENING_FLOAT') and amount_minor >= 0)
    or (kind in ('CASH_SALE','PAID_IN') and amount_minor > 0)
    or (kind in ('CASH_SALE_VOID','CASH_REFUND','PAID_OUT','DROP') and amount_minor < 0)
    or (kind = 'NO_SALE' and amount_minor = 0)
    or (kind = 'CORRECTION' and amount_minor <> 0)),
  constraint chk_cash_movement_payment check ((kind in ('CASH_SALE','CASH_SALE_VOID')) = (payment_id is not null)),
  constraint chk_cash_movement_refund check ((kind = 'CASH_REFUND') = (refund_id is not null)),
  constraint chk_cash_movement_reason check (kind in ('OPENING_FLOAT','CASH_SALE','CASH_REFUND')
                                             or (reason_code is not null and length(trim(reason_code)) > 0)),
  constraint chk_cash_movement_correction check ((kind = 'CORRECTION') = (reverses_movement_id is not null)),
  constraint chk_cash_movement_drop check (kind <> 'DROP' or witness_user_id is not null)
);
comment on table csh.cash_movement is '[FR-CSH-003, FR-CSH-004, FR-CSH-009, FR-PAY-002, FR-PAY-010, FR-PAY-011, BR-CSH-002, BR-CSH-003, ADR-009] Append-only, signed record of every cash change in a drawer: opening float, cash sale (the applied amount, never the change), cash-sale void, cash refund, paid-in, paid-out, drop to safe, no-sale drawer open (amount 0) and corrections (opposite movement with a reason). Expected cash of a shift = Σ amount_minor. Mistakes are never edited: a CORRECTION references the movement it reverses.';
comment on column csh.cash_movement.amount_minor is 'Signed poisha: positive = into the drawer, negative = out of it; 0 only for NO_SALE (chk_cash_movement_sign).';
comment on column csh.cash_movement.reason_code is 'Configurable reason list (FR-CSH-003 AC-1, FR-AUD-003); required for paid-in/out, drop, no-sale, void and correction.';
comment on column csh.cash_movement.payment_id is 'ref pay.payment (cross-context, no FK). One CASH_SALE and at most one CASH_SALE_VOID per payment (uq_cash_movement_payment).';
comment on column csh.cash_movement.refund_id is 'ref pay.refund (cross-context, no FK). Cash refunds need an OPEN shift and are executed online only (Q-160).';
comment on column csh.cash_movement.approval_id is 'Manager override, e.g. paid-out above the threshold (pilot default ৳500 per entry for CASHIER, Q-227) or no-sale by a role without cash.drawer.no_sale.';
comment on column csh.cash_movement.witness_user_id is 'Second user witnessing a drop to safe (FR-CSH-009, R2).';
create unique index uq_cash_movement_payment on csh.cash_movement (tenant_id, payment_id, kind) where payment_id is not null;
create unique index uq_cash_movement_refund on csh.cash_movement (tenant_id, refund_id) where refund_id is not null;
create unique index uq_cash_movement_reverses on csh.cash_movement (tenant_id, reverses_movement_id) where reverses_movement_id is not null;
create index ix_cash_movement_shift on csh.cash_movement (tenant_id, shift_id, occurred_at);
create index ix_cash_movement_day_kind on csh.cash_movement (tenant_id, business_day_id, kind);
create trigger trg_cash_movement_append_only before update or delete on csh.cash_movement
  for each row execute function core.forbid_update_delete();
alter table csh.cash_movement enable row level security;
alter table csh.cash_movement force row level security;
create policy tenant_isolation on csh.cash_movement
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Z report (append-only, numbered per register) — FR-CSH-007
-- ---------------------------------------------------------------------------
create table csh.z_report (
  id                    uuid        not null,
  tenant_id             uuid        not null,
  branch_id             uuid        not null,
  register_id           uuid        not null,
  shift_id              uuid        not null,
  business_day_id       uuid        not null,
  z_no                  integer     check (z_no > 0),
  currency              core.currency_code not null default 'BDT',
  totals                jsonb       not null check (jsonb_typeof(totals) = 'object'),
  metric_definitions_version text   not null,
  generated_at          timestamptz not null,
  generated_by_user_id  uuid        not null,
  device_id             uuid        not null,
  is_training           boolean     not null default false,
  created_at            timestamptz not null default now(),
  constraint pk_z_report primary key (id),
  constraint uq_z_report_shift unique (tenant_id, shift_id),
  constraint fk_z_report_register foreign key (tenant_id, branch_id, register_id) references csh.register (tenant_id, branch_id, id),
  constraint fk_z_report_shift foreign key (tenant_id, branch_id, shift_id) references csh.shift (tenant_id, branch_id, id),
  constraint fk_z_report_business_day foreign key (tenant_id, branch_id, business_day_id) references csh.business_day (tenant_id, branch_id, id),
  constraint fk_z_report_user foreign key (tenant_id, generated_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_z_report_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id),
  constraint chk_z_report_number check (is_training = (z_no is null))
);
comment on table csh.z_report is '[FR-CSH-007, FR-RPT-007, FR-RPT-014] Append-only Z report produced when a shift closes: gross/net sales, discounts, voids, refunds, VAT, service charge, payments by method, expected/counted cash and variance, paid-ins/outs, no-sale count, orders and guests, using the published metric definitions (FR-RPT-014). Numbered sequentially per register (training reports are unnumbered). X reports are computed on demand and not stored. Reprints are marked COPY and audited (aud), not stored here.';
comment on column csh.z_report.totals is 'Snapshot of the Z figures (keys = metric codes of rpt.metric_definition). Must equal the sum of the shift''s payments and movements (FR-CSH-007 AC-1, SI-CSH-09).';
create unique index uq_z_report_no on csh.z_report (tenant_id, register_id, z_no) where z_no is not null;
create trigger trg_z_report_append_only before update or delete on csh.z_report
  for each row execute function core.forbid_update_delete();
alter table csh.z_report enable row level security;
alter table csh.z_report force row level security;
create policy tenant_isolation on csh.z_report
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
grant usage on schema csh to app_runtime, app_platform, app_readonly;
grant select, insert, update on all tables in schema csh to app_runtime;
revoke update on csh.business_day_carry_over, csh.cash_count, csh.denomination_count,
                 csh.cash_movement, csh.z_report from app_runtime;                    -- append-only
grant select on all tables in schema csh to app_readonly;
grant all on all tables in schema csh to app_platform;
