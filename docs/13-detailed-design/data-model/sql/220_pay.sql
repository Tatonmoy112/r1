-- =============================================================================
-- 220_pay.sql — PAY Payments (schema pay)
-- Phase 2 / D-02 · Conventions: ../../design-conventions.md · Doc: ../pay.md
-- Owns: payment methods (per tenant, enabled per branch), payments (append-only) with status
--       events and verification records, refunds (append-only) with allocations, items and
--       status events.
-- Status pattern (design-conventions §1.8): payment and refund rows are immutable facts; every
-- state transition is a new row in *_status_event (current status = highest seq). Verification of
-- offline card / MFS payments is a separate append-only record (pay.payment_verification).
-- FKs: inside pay, and to org / iam / plt only. References to bil (check, invoice, credit note),
-- csh (shift, register, business day, cash movement), ord, intg and syn are plain uuid + comment.
-- PaymentIntent (gateway checkout) is R2 and not part of this file (see ../pay.md §4).
-- =============================================================================

create schema if not exists pay;
comment on schema pay is 'PAY Payments: payment methods, payments, payment status events and verification, refunds. [FR-PAY-001..011, BR-PAY-001..015]';

-- ---------------------------------------------------------------------------
-- Payment methods — FR-PAY-001
-- ---------------------------------------------------------------------------
create table pay.payment_method (
  id                    uuid        not null,
  tenant_id             uuid        not null,
  code                  text        not null check (code ~ '^[A-Z0-9][A-Z0-9_]{0,23}$'),
  method_type           text        not null check (method_type in ('CASH','CARD_EXTERNAL','MFS_MANUAL','GATEWAY','OTHER')),
  provider              text        check (provider ~ '^[A-Z0-9_]{2,24}$'),
  display_name          core.i18n_text not null,
  enabled_channels      text[]      not null default array['POS']::text[]
                        check (enabled_channels <@ array['QR','KIOSK','POS','WAITER','ONLINE','PHONE','AGGREGATOR']::text[]),
  is_reference_required boolean     not null default false,
  is_allowed_offline    boolean     not null default false,
  opens_drawer          boolean     not null default false,
  sort_order            integer     not null default 0,
  is_active             boolean     not null default true,
  archived_at           timestamptz,
  version               integer     not null default 1,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  constraint pk_payment_method primary key (id),
  constraint uq_payment_method_tenant_id unique (tenant_id, id),
  constraint uq_payment_method_code unique (tenant_id, code),
  constraint fk_payment_method_tenant foreign key (tenant_id) references plt.tenant (id),
  constraint chk_payment_method_provider check (method_type not in ('MFS_MANUAL','GATEWAY') or provider is not null),
  constraint chk_payment_method_mfs check (method_type <> 'MFS_MANUAL' or is_reference_required),
  constraint chk_payment_method_gateway_offline check (method_type <> 'GATEWAY' or not is_allowed_offline)
);
comment on table pay.payment_method is '[FR-PAY-001, BR-PAY-001, BR-PAY-015, Q-209] A payment method a tenant accepts: type (CASH, CARD_EXTERNAL, MFS_MANUAL, GATEWAY (R2), OTHER), provider (BKASH, NAGAD, ROCKET, … for MFS; gateway name for GATEWAY), EN/BN display name, enabled channels, whether a reference is required, whether it is allowed offline, whether it opens the drawer, and sort order. Offered and accepted only if also enabled for the branch (pay.payment_method_branch), entitled (FR-CFG-004) and, offline, on the offline allow-list (CASH, CARD_EXTERNAL, MFS_MANUAL per payments.mfs_manual_offline_allowed). The server re-validates on every payment.';
comment on column pay.payment_method.provider is 'MFS provider or gateway code (e.g. BKASH, NAGAD, ROCKET, SSLCOMMERZ). TrxID patterns per provider are [Verify] (FR-PAY-007 AC-2) and live in configuration.';
comment on column pay.payment_method.is_allowed_offline is 'Offline allow-list flag (FR-SYN-007): never for GATEWAY; MFS_MANUAL follows payments.mfs_manual_offline_allowed (default on, Q-209).';
create trigger trg_payment_method_touch before update on pay.payment_method for each row execute function core.touch_updated_at();
alter table pay.payment_method enable row level security;
alter table pay.payment_method force row level security;
create policy tenant_isolation on pay.payment_method
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table pay.payment_method_branch (
  tenant_id             uuid        not null,
  payment_method_id     uuid        not null,
  branch_id             uuid        not null,
  is_enabled            boolean     not null default true,
  enabled_channels      text[]      check (enabled_channels <@ array['QR','KIOSK','POS','WAITER','ONLINE','PHONE','AGGREGATOR']::text[]),
  version               integer     not null default 1,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  constraint pk_payment_method_branch primary key (tenant_id, payment_method_id, branch_id),
  constraint fk_payment_method_branch_method foreign key (tenant_id, payment_method_id) references pay.payment_method (tenant_id, id),
  constraint fk_payment_method_branch_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id)
);
comment on table pay.payment_method_branch is '[FR-PAY-001, BR-PAY-001] Methods enabled per branch, optionally narrowing the channels (NULL = the method''s channels).';
create trigger trg_payment_method_branch_touch before update on pay.payment_method_branch for each row execute function core.touch_updated_at();
alter table pay.payment_method_branch enable row level security;
alter table pay.payment_method_branch force row level security;
create policy tenant_isolation on pay.payment_method_branch
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Payment (append-only fact) — FR-PAY-002/003/004/005/007/008
-- ---------------------------------------------------------------------------
create table pay.payment (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  business_day_id         uuid        not null,
  check_id                uuid        not null,
  command_id              uuid        not null,
  payment_method_id       uuid        not null,
  method_type             text        not null check (method_type in ('CASH','CARD_EXTERNAL','MFS_MANUAL','GATEWAY','OTHER')),
  provider                text        check (provider ~ '^[A-Z0-9_]{2,24}$'),
  currency                core.currency_code not null default 'BDT',
  amount_minor            bigint      not null check (amount_minor > 0),
  tendered_minor          bigint      check (tendered_minor > 0),
  change_minor            bigint      check (change_minor >= 0),
  rounding_minor          bigint      not null default 0,
  tip_minor               bigint      not null default 0 check (tip_minor >= 0),
  split_portion_no        smallint    check (split_portion_no >= 1),
  split_portion_count     smallint    check (split_portion_count >= 2),
  card_type               text        check (card_type in ('VISA','MASTERCARD','AMEX','UNIONPAY','JCB','DINERS','OTHER')),
  card_last4              text        check (card_last4 ~ '^[0-9]{4}$'),
  approval_code           text        check (approval_code ~ '^[A-Za-z0-9-]{1,16}$' and approval_code !~ '[0-9]{12,}'),
  terminal_ref            text        check (length(terminal_ref) <= 64),
  provider_txn_id         text        check (provider_txn_id ~ '^[A-Za-z0-9-]{4,40}$'),
  payer_hint              text        check (payer_hint ~ '^[0-9]{2,4}$'),
  shift_id                uuid,
  register_id             uuid,
  device_id               uuid        not null,
  captured_by_user_id     uuid        not null,
  channel                 core.channel not null default 'POS',
  connectivity_mode       text        not null check (connectivity_mode in ('ONLINE','LAN_ONLY','DEVICE_ONLY')),
  is_verification_required boolean    not null default false,
  occurred_at             timestamptz not null,
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  constraint pk_payment primary key (id),
  constraint uq_payment_tenant_id unique (tenant_id, id),
  constraint uq_payment_command unique (tenant_id, command_id),
  constraint fk_payment_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_payment_method foreign key (tenant_id, payment_method_id) references pay.payment_method (tenant_id, id),
  constraint fk_payment_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id),
  constraint fk_payment_captured_by foreign key (tenant_id, captured_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_payment_cash check (
       (method_type = 'CASH' and shift_id is not null and register_id is not null and tendered_minor is not null
        and tendered_minor >= amount_minor and change_minor = tendered_minor - amount_minor)
    or (method_type <> 'CASH' and tendered_minor is null and change_minor is null)),
  constraint chk_payment_card check (method_type = 'CARD_EXTERNAL'
                                     or (card_type is null and card_last4 is null and approval_code is null and terminal_ref is null)),
  constraint chk_payment_mfs check (method_type <> 'MFS_MANUAL'
                                    or (provider is not null and provider_txn_id is not null and is_verification_required)),
  constraint chk_payment_card_offline check (method_type <> 'CARD_EXTERNAL' or connectivity_mode = 'ONLINE' or is_verification_required),
  constraint chk_payment_gateway check (method_type <> 'GATEWAY' or (provider is not null and connectivity_mode = 'ONLINE')),
  constraint chk_payment_split check ((split_portion_no is null) = (split_portion_count is null)
                                      and (split_portion_no is null or split_portion_no <= split_portion_count))
);
comment on table pay.payment is '[FR-PAY-002, FR-PAY-003, FR-PAY-004, FR-PAY-005, FR-PAY-007, FR-PAY-008, BR-PAY-002, BR-PAY-003, BR-PAY-004, BR-PAY-005, BR-PAY-008, BR-PAY-009, BR-PAY-015, ADR-009] Immutable fact of one tender against one check (split tender = several payments on one check). id is the client-generated payment id (UUIDv7) and command_id the Idempotency-Key, so retries and offline replays create exactly one payment. Status lives in pay.payment_status_event (current = highest seq): synchronous methods (cash, external card, manual MFS) are created with a single CAPTURED event; gateway payments (R2) start INITIATED. Never updated or deleted; a void is a VOIDED status event plus, for cash, a CASH_SALE_VOID movement. No card number is ever stored (BR-PAY-004).';
comment on column pay.payment.business_day_id is 'ref csh.business_day (cross-context, no FK).';
comment on column pay.payment.check_id is 'ref bil.check (cross-context, no FK). R1: one payment pays one check; order prepayment allocations (kiosk/online) are R2 (pay.md §4).';
comment on column pay.payment.amount_minor is 'Amount applied to the check (≤ its balance, BR-PAY-005); for cash min(tendered, balance) — the excess is change, never stored as overpayment (BR-PAY-003).';
comment on column pay.payment.rounding_minor is 'Cash rounding applied with this payment (FR-PRC-011), outside the VAT base; mirrored as a bil.check_charge ROUNDING_ADJUSTMENT. amount_minor already includes it.';
comment on column pay.payment.tip_minor is 'Tip recorded with the payment, outside sales and VAT (FR-PAY-012, R2); 0 in R1.';
comment on column pay.payment.split_portion_no is 'Portion k of an equal split in N (FR-BIL-002): the balance is divided on one check; the remainder poisha go to portion 1 (BR-BIL-004).';
comment on column pay.payment.card_last4 is 'At most the last 4 digits; never a PAN (BR-PAY-004).';
comment on column pay.payment.approval_code is 'Terminal approval/reference code (required when the method says so). The CHECK rejects any run of ≥ 12 digits so a card number cannot be stored by mistake.';
comment on column pay.payment.provider_txn_id is 'MFS TrxID (FR-PAY-007) or gateway transaction id (R2). Unique per provider within the tenant (uq_payment_provider_txn, BR-PAY-008).';
comment on column pay.payment.payer_hint is 'Optional last digits of the sender''s MFS number.';
comment on column pay.payment.shift_id is 'ref csh.shift (cross-context, no FK). Required for CASH: the OPEN shift of the capturing device''s register (BR-PAY-002); also stamped on non-cash payments so the shift close can reconcile card totals.';
comment on column pay.payment.register_id is 'ref csh.register (cross-context, no FK). Register of the capturing device; if this payment makes the check PAID, its series numbers the invoice.';
comment on column pay.payment.connectivity_mode is 'Device mode at capture. Card and MFS payments recorded while not ONLINE must be verified (Payments to verify, CAND-14).';
comment on column pay.payment.is_verification_required is 'TRUE for every MFS_MANUAL payment (reconciled against the merchant statement) and for CARD_EXTERNAL captured offline. Open until a VERIFIED row exists in pay.payment_verification.';
create unique index uq_payment_provider_txn on pay.payment (tenant_id, provider, provider_txn_id)
  where provider_txn_id is not null and not is_training;
create index ix_payment_check on pay.payment (tenant_id, check_id);
create index ix_payment_shift on pay.payment (tenant_id, shift_id) where shift_id is not null;
create index ix_payment_business_day on pay.payment (tenant_id, business_day_id, method_type);
create index ix_payment_to_verify on pay.payment (tenant_id, branch_id, occurred_at) where is_verification_required;
create trigger trg_payment_append_only before update or delete on pay.payment
  for each row execute function core.forbid_update_delete();
alter table pay.payment enable row level security;
alter table pay.payment force row level security;
create policy tenant_isolation on pay.payment
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table pay.payment_status_event (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  payment_id              uuid        not null,
  seq                     smallint    not null check (seq >= 1),
  from_status             text        check (from_status in ('INITIATED','PENDING','CAPTURED','FAILED','CANCELLED','VOIDED')),
  to_status               text        not null check (to_status in ('INITIATED','PENDING','CAPTURED','FAILED','CANCELLED','VOIDED')),
  source                  text        not null check (source in ('DEVICE','SERVER','GATEWAY_CALLBACK','RECONCILIATION','SYSTEM')),
  reason_code             text,
  note                    text,
  approval_id             uuid,
  actor_user_id           uuid,
  device_id               uuid,
  shift_id                uuid,
  callback_inbox_id       uuid,
  connectivity_mode       text        not null default 'ONLINE' check (connectivity_mode in ('ONLINE','LAN_ONLY','DEVICE_ONLY')),
  occurred_at             timestamptz not null,
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  constraint pk_payment_status_event primary key (id),
  constraint uq_payment_status_event_seq unique (tenant_id, payment_id, seq),
  constraint uq_payment_status_event_status unique (tenant_id, payment_id, to_status),
  constraint fk_payment_status_event_payment foreign key (tenant_id, payment_id) references pay.payment (tenant_id, id),
  constraint fk_payment_status_event_approval foreign key (tenant_id, approval_id) references iam.approval (tenant_id, id),
  constraint fk_payment_status_event_actor foreign key (tenant_id, actor_user_id) references iam.app_user (tenant_id, id),
  constraint fk_payment_status_event_device foreign key (tenant_id, device_id) references org.device (tenant_id, id),
  constraint chk_payment_status_event_first check ((seq = 1) = (from_status is null)),
  constraint chk_payment_status_event_transition check (
       (from_status is null        and to_status in ('INITIATED','CAPTURED'))
    or (from_status = 'INITIATED'  and to_status in ('PENDING','CAPTURED','CANCELLED'))
    or (from_status = 'PENDING'    and to_status in ('CAPTURED','FAILED','CANCELLED'))
    or (from_status = 'CAPTURED'   and to_status = 'VOIDED')
    or (from_status = 'FAILED'     and to_status = 'CAPTURED' and source = 'RECONCILIATION' and approval_id is not null)),
  constraint chk_payment_status_event_void check (to_status <> 'VOIDED'
                                                  or (reason_code is not null and actor_user_id is not null and shift_id is not null))
);
comment on table pay.payment_status_event is '[FR-PAY-006, FR-PAY-008, FR-PAY-009, FR-PAY-011, BR-PAY-006, BR-PAY-014, ADR-009, design-conventions §1.8] Append-only state transitions of a payment (state machine: INITIATED → PENDING → CAPTURED | FAILED | CANCELLED; CAPTURED → VOIDED). Current status = row with the highest seq. Each status is reached at most once; a late gateway capture after FAILED is accepted only through a supervisor-reviewed reconciliation case (RECONCILIATION + approval). A void needs a reason, the current OPEN shift and the payment not yet invoiced (service-enforced, BR-PAY-014); above the limit an approval.';
comment on column pay.payment_status_event.shift_id is 'ref csh.shift (cross-context, no FK): for VOIDED, the still-OPEN shift in which the void happens (BR-CSH-005).';
comment on column pay.payment_status_event.callback_inbox_id is 'ref intg webhook inbox row (cross-context, no FK) that carried a verified gateway callback (R2, NFR-REL-003).';
create index ix_payment_status_event_payment on pay.payment_status_event (tenant_id, payment_id, seq desc);
create trigger trg_payment_status_event_append_only before update or delete on pay.payment_status_event
  for each row execute function core.forbid_update_delete();
alter table pay.payment_status_event enable row level security;
alter table pay.payment_status_event force row level security;
create policy tenant_isolation on pay.payment_status_event
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table pay.payment_verification (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  payment_id              uuid        not null,
  outcome                 text        not null check (outcome in ('VERIFIED','DISPUTED')),
  evidence                text        not null check (evidence in ('TERMINAL_SLIP','MFS_STATEMENT','MERCHANT_APP','OTHER')),
  note                    text,
  verified_by_user_id     uuid        not null,
  conflict_case_id        uuid,
  occurred_at             timestamptz not null,
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  constraint pk_payment_verification primary key (id),
  constraint fk_payment_verification_payment foreign key (tenant_id, payment_id) references pay.payment (tenant_id, id),
  constraint fk_payment_verification_user foreign key (tenant_id, verified_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_payment_verification_disputed check (outcome <> 'DISPUTED'
                                                      or (conflict_case_id is not null and note is not null and length(trim(note)) > 0))
);
comment on table pay.payment_verification is '[FR-PAY-003, FR-PAY-007, FR-RPT-004, BR-PAY-015, Q-209, CAND-14] Append-only verification of a payment that requires it (pay.payment.is_verification_required): VERIFIED against the terminal slip or MFS statement (payments.payment.verify or payments.mfs.verify), or DISPUTED, which raises a sync conflict case (FR-SYN-009). A disputed payment can later be VERIFIED or resolved by refund. "Payments to verify" = required, not VERIFIED, captured offline; the reconciliation report also lists every unverified MFS payment.';
comment on column pay.payment_verification.conflict_case_id is 'ref syn conflict case (cross-context, no FK) raised for a DISPUTED payment; open cases block day close (BR-SYN-019).';
create unique index uq_payment_verification_verified on pay.payment_verification (tenant_id, payment_id) where outcome = 'VERIFIED';
create index ix_payment_verification_payment on pay.payment_verification (tenant_id, payment_id);
create trigger trg_payment_verification_append_only before update or delete on pay.payment_verification
  for each row execute function core.forbid_update_delete();
alter table pay.payment_verification enable row level security;
alter table pay.payment_verification force row level security;
create policy tenant_isolation on pay.payment_verification
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Refund (append-only) — FR-PAY-010
-- ---------------------------------------------------------------------------
create table pay.refund (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  business_day_id         uuid        not null,
  check_id                uuid        not null,
  invoice_id              uuid        not null,
  command_id              uuid        not null,
  refund_kind             text        not null check (refund_kind in ('FULL','PARTIAL','ITEM')),
  destination             text        not null check (destination in ('ORIGINAL_METHOD','CASH')),
  currency                core.currency_code not null default 'BDT',
  amount_minor            bigint      not null check (amount_minor > 0),
  reason_code             text        not null check (length(trim(reason_code)) > 0),
  reason_text             text,
  requested_by_user_id    uuid        not null,
  device_id               uuid,
  connectivity_mode       text        not null check (connectivity_mode in ('ONLINE','LAN_ONLY','DEVICE_ONLY')),
  occurred_at             timestamptz not null,
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  constraint pk_refund primary key (id),
  constraint uq_refund_tenant_id unique (tenant_id, id),
  constraint uq_refund_command unique (tenant_id, command_id),
  constraint fk_refund_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_refund_requested_by foreign key (tenant_id, requested_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_refund_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id)
);
comment on table pay.refund is '[FR-PAY-010, FR-BIL-006, BR-PAY-011, BR-PAY-012, BR-PAY-013, BR-PAY-015, Q-160, Q-227] Immutable refund request: full, partial or item-based, against an invoiced check, with a mandatory reason code. Status lives in pay.refund_status_event: REQUESTED → APPROVED → COMPLETED | FAILED (FAILED → APPROVED on retry), or REJECTED. Refunds requested offline arrive as REQUESTED only; approval and completion happen online (Q-160). Allocated to the original payments (pay.refund_allocation); cumulative refunds never exceed what was captured (BR-PAY-011, service-enforced). Completion issues a Mushak 6.7 credit note.';
comment on column pay.refund.business_day_id is 'ref csh.business_day (cross-context, no FK): day the refund was requested. Reports use the credit note''s day (Q-221).';
comment on column pay.refund.check_id is 'ref bil.check (cross-context, no FK).';
comment on column pay.refund.invoice_id is 'ref bil.invoice (cross-context, no FK). Refunds always follow an issued invoice; before issue a payment is voided instead (BR-PAY-014).';
comment on column pay.refund.amount_minor is 'Refund amount incl. proportional VAT and charges (item refunds computed by the calculator). = Σ pay.refund_allocation.amount_minor (SI-PAY-08).';
comment on column pay.refund.destination is 'ORIGINAL_METHOD (gateway refund API in R2; MFS_MANUAL / CARD_EXTERNAL completed manually with a reference) or CASH from the current OPEN shift.';
create index ix_refund_check on pay.refund (tenant_id, check_id);
create index ix_refund_invoice on pay.refund (tenant_id, invoice_id);
create trigger trg_refund_append_only before update or delete on pay.refund
  for each row execute function core.forbid_update_delete();
alter table pay.refund enable row level security;
alter table pay.refund force row level security;
create policy tenant_isolation on pay.refund
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table pay.refund_allocation (
  tenant_id               uuid        not null,
  refund_id               uuid        not null,
  payment_id              uuid        not null,
  amount_minor            bigint      not null check (amount_minor > 0),
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  constraint pk_refund_allocation primary key (tenant_id, refund_id, payment_id),
  constraint fk_refund_allocation_refund foreign key (tenant_id, refund_id) references pay.refund (tenant_id, id),
  constraint fk_refund_allocation_payment foreign key (tenant_id, payment_id) references pay.payment (tenant_id, id)
);
comment on table pay.refund_allocation is '[FR-PAY-010, BR-PAY-011] Append-only split of a refund over the original payments it reverses. For every payment Σ allocations of non-REJECTED refunds ≤ its captured amount (service-enforced under a lock on the check).';
create index ix_refund_allocation_payment on pay.refund_allocation (tenant_id, payment_id);
create trigger trg_refund_allocation_append_only before update or delete on pay.refund_allocation
  for each row execute function core.forbid_update_delete();
alter table pay.refund_allocation enable row level security;
alter table pay.refund_allocation force row level security;
create policy tenant_isolation on pay.refund_allocation
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table pay.refund_item (
  tenant_id               uuid        not null,
  refund_id               uuid        not null,
  line_no                 smallint    not null check (line_no >= 1),
  invoice_line_id         uuid        not null,
  order_item_id           uuid,
  quantity                integer     not null check (quantity > 0),
  amount_minor            bigint      not null check (amount_minor > 0),
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  constraint pk_refund_item primary key (tenant_id, refund_id, line_no),
  constraint fk_refund_item_refund foreign key (tenant_id, refund_id) references pay.refund (tenant_id, id)
);
comment on table pay.refund_item is '[FR-PAY-010] Append-only items of an ITEM refund: which invoice line and how many whole units, with the amount incl. proportional VAT and charges from the calculator. The credit-note lines are built from these.';
comment on column pay.refund_item.invoice_line_id is 'ref bil.invoice_line (cross-context, no FK).';
comment on column pay.refund_item.order_item_id is 'ref ord.order_item (cross-context, no FK); inventory effect (waste vs return) is R3.';
create trigger trg_refund_item_append_only before update or delete on pay.refund_item
  for each row execute function core.forbid_update_delete();
alter table pay.refund_item enable row level security;
alter table pay.refund_item force row level security;
create policy tenant_isolation on pay.refund_item
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table pay.refund_status_event (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  refund_id               uuid        not null,
  seq                     smallint    not null check (seq >= 1),
  from_status             text        check (from_status in ('REQUESTED','APPROVED','COMPLETED','FAILED','REJECTED')),
  to_status               text        not null check (to_status in ('REQUESTED','APPROVED','COMPLETED','FAILED','REJECTED')),
  is_auto_approved        boolean     not null default false,
  approval_id             uuid,
  actor_user_id           uuid,
  reason_code             text,
  completion_method       text        check (completion_method in ('CASH_FROM_DRAWER','MANUAL_REFERENCE','GATEWAY_API')),
  completion_ref          text,
  shift_id                uuid,
  cash_movement_id        uuid,
  credit_note_id          uuid,
  connectivity_mode       text        not null default 'ONLINE' check (connectivity_mode in ('ONLINE','LAN_ONLY','DEVICE_ONLY')),
  occurred_at             timestamptz not null,
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  constraint pk_refund_status_event primary key (id),
  constraint uq_refund_status_event_seq unique (tenant_id, refund_id, seq),
  constraint fk_refund_status_event_refund foreign key (tenant_id, refund_id) references pay.refund (tenant_id, id),
  constraint fk_refund_status_event_approval foreign key (tenant_id, approval_id) references iam.approval (tenant_id, id),
  constraint fk_refund_status_event_actor foreign key (tenant_id, actor_user_id) references iam.app_user (tenant_id, id),
  constraint chk_refund_status_event_first check ((seq = 1) = (from_status is null)),
  constraint chk_refund_status_event_transition check (
       (from_status is null        and to_status = 'REQUESTED')
    or (from_status = 'REQUESTED'  and to_status in ('APPROVED','REJECTED'))
    or (from_status = 'APPROVED'   and to_status in ('COMPLETED','FAILED'))
    or (from_status = 'FAILED'     and to_status = 'APPROVED')),
  constraint chk_refund_status_event_online check (to_status = 'REQUESTED' or connectivity_mode = 'ONLINE'),
  constraint chk_refund_status_event_approved check (to_status <> 'APPROVED' or approval_id is not null or is_auto_approved),
  constraint chk_refund_status_event_rejected check (to_status not in ('REJECTED','FAILED') or reason_code is not null),
  constraint chk_refund_status_event_completed check (
    to_status <> 'COMPLETED'
    or (credit_note_id is not null and completion_method is not null
        and (completion_method <> 'CASH_FROM_DRAWER' or (shift_id is not null and cash_movement_id is not null))
        and (completion_method <> 'MANUAL_REFERENCE' or completion_ref is not null)))
);
comment on table pay.refund_status_event is '[FR-PAY-010, BR-PAY-012, BR-PAY-013, Q-160, Q-227, Q-104] Append-only refund transitions (current status = highest seq). APPROVED needs an iam.approval (payments.refund.approve within the approver''s limit: BRANCH_MANAGER ≤ ৳5,000, above → OWNER; requester ≠ approver unless self-approval is allowed, flagged is_self_approved) or a configured auto-approval below a threshold. Every transition after REQUESTED is ONLINE only (no refunds executed offline). COMPLETED carries the credit note issued in the same transaction and, for cash, the shift and the CASH_REFUND movement.';
comment on column pay.refund_status_event.shift_id is 'ref csh.shift (cross-context, no FK): OPEN shift paying out a cash refund.';
comment on column pay.refund_status_event.cash_movement_id is 'ref csh.cash_movement (cross-context, no FK): the CASH_REFUND movement.';
comment on column pay.refund_status_event.credit_note_id is 'ref bil.credit_note (cross-context, no FK): Mushak 6.7 credit note issued on COMPLETED (BR-PAY-013).';
comment on column pay.refund_status_event.completion_ref is 'Manual reference for refunds completed outside the system (MFS transfer id, terminal refund slip) or the gateway refund id (R2).';
create unique index uq_refund_status_event_completed on pay.refund_status_event (tenant_id, refund_id) where to_status = 'COMPLETED';
create index ix_refund_status_event_refund on pay.refund_status_event (tenant_id, refund_id, seq desc);
create trigger trg_refund_status_event_append_only before update or delete on pay.refund_status_event
  for each row execute function core.forbid_update_delete();
alter table pay.refund_status_event enable row level security;
alter table pay.refund_status_event force row level security;
create policy tenant_isolation on pay.refund_status_event
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
grant usage on schema pay to app_runtime, app_platform, app_readonly;
grant select, insert, update on all tables in schema pay to app_runtime;
revoke update on pay.payment, pay.payment_status_event, pay.payment_verification, pay.refund,
                 pay.refund_allocation, pay.refund_item, pay.refund_status_event from app_runtime;  -- append-only
grant select on all tables in schema pay to app_readonly;
grant all on all tables in schema pay to app_platform;
