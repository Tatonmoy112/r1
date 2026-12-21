-- =============================================================================
-- 120_ord.sql — ORD + DIN Ordering and dining sessions (schema ord)
-- Phase 2 / D-02 · Conventions: ../../design-conventions.md · Doc: ../ord.md
-- Owns: reason codes, dining sessions, session tables, QR guest-session tokens, orders (rounds),
--       order items with full price/tax/catalog snapshot, item modifiers/taxes/discounts,
--       order timeline (append-only), service requests, order-number counters (offline number blocks are syn.number_lease).
-- State machines (state-machines.md) are enforced by the service; ord.allowed_transition() plus
--       BEFORE UPDATE guards are a database backstop (ADR-009 §5 "narrowly-scoped status column").
-- Cross-context (soft refs, no FK): csh.business_day, cat.* (product, variant, modifier, course,
--       catalog_version), prc.* (price_list, tax_rule, tax_category, pricing_snapshot),
--       aud.reason_code, cus.customer, bil.* (check discounts). Checks/payments live in bil/pay;
--       the order payment status is derived there, never stored here.
-- =============================================================================

create schema if not exists ord;
comment on schema ord is 'ORD + DIN Ordering: dining sessions, QR guest tokens, orders (rounds), snapshotted order items, timeline, service requests and order numbering. Every channel creates and changes orders only through this context. [FR-ORD-001..026, FR-DIN-001..009, FR-QR-004..011, FR-QR-017]';

-- ---------------------------------------------------------------------------
-- State-machine backstop
-- ---------------------------------------------------------------------------
create or replace function ord.allowed_transition(p_machine text, p_from text, p_to text) returns boolean
  language sql immutable parallel safe
as $$
  select p_from = p_to or (p_machine, p_from, p_to) in (
    ('order','DRAFT','SUBMITTED'), ('order','DRAFT','CANCELLED'),
    ('order','SUBMITTED','ACCEPTED'), ('order','SUBMITTED','REJECTED'), ('order','SUBMITTED','CANCELLED'),
    ('order','ACCEPTED','IN_PROGRESS'), ('order','ACCEPTED','CANCELLED'),
    ('order','IN_PROGRESS','FULFILLED'), ('order','IN_PROGRESS','CANCELLED'),
    ('order','FULFILLED','CLOSED'), ('order','FULFILLED','IN_PROGRESS'),
    ('item','PENDING','HELD'), ('item','PENDING','FIRED'), ('item','PENDING','VOIDED'),
    ('item','HELD','FIRED'), ('item','HELD','VOIDED'),
    ('item','FIRED','PREPARING'), ('item','FIRED','READY'), ('item','FIRED','VOIDED'),
    ('item','PREPARING','READY'), ('item','PREPARING','VOIDED'),
    ('item','READY','PREPARING'), ('item','READY','SERVED'), ('item','READY','VOIDED'),
    ('fulfillment','PENDING','READY'), ('fulfillment','READY','PENDING'),
    ('fulfillment','READY','SERVED'), ('fulfillment','READY','COLLECTED'), ('fulfillment','PENDING','COLLECTED'),
    ('fulfillment','READY','OUT_FOR_DELIVERY'), ('fulfillment','OUT_FOR_DELIVERY','DELIVERED'),
    ('fulfillment','OUT_FOR_DELIVERY','DELIVERY_FAILED'), ('fulfillment','DELIVERY_FAILED','OUT_FOR_DELIVERY'),
    ('session','OPEN','BILL_REQUESTED'), ('session','BILL_REQUESTED','OPEN'),
    ('session','OPEN','SETTLED'), ('session','BILL_REQUESTED','SETTLED'),
    ('session','SETTLED','OPEN'), ('session','SETTLED','CLOSED'), ('session','OPEN','CANCELLED'),
    ('service_request','OPEN','ACKNOWLEDGED'), ('service_request','OPEN','RESOLVED'),
    ('service_request','ACKNOWLEDGED','RESOLVED'), ('service_request','OPEN','CANCELLED'),
    ('service_request','ACKNOWLEDGED','CANCELLED')
  )
$$;
comment on function ord.allowed_transition(text, text, text) is 'Allowed status transitions of the ord state machines (state-machines.md): order, item (preparation), fulfillment, session, service_request. Used by the BEFORE UPDATE guards as a backstop; guards, permissions and approvals stay in the service. Deviations from state-machines.md are listed in ord.md §4 (fulfillment READY → PENDING on a new round or recall; PENDING → COLLECTED for audited early handover; ACKNOWLEDGED → CANCELLED on session close).';

-- Reason codes (void, cancel, reject, remake, session cancel, early handover, write-off, discount) are rows of
-- aud.reason_code, the single reason list; ord stores the chosen code as a snapshot (no FK, cross-context).

-- ---------------------------------------------------------------------------
-- Dining session (DIN)
-- ---------------------------------------------------------------------------
create table ord.dining_session (
  id                           uuid        not null,
  tenant_id                    uuid        not null,
  branch_id                    uuid        not null,
  business_day_id              uuid        not null,
  status                       text        not null default 'OPEN'
                               check (status in ('OPEN','BILL_REQUESTED','SETTLED','CLOSED','CANCELLED')),
  share_label                  text        check (share_label ~ '^[A-Z]$'),
  guest_count                  smallint    not null check (guest_count between 1 and 99),
  waiter_user_id               uuid,
  opened_via                   text        not null check (opened_via in ('STAFF','QR_AUTO','RESERVATION')),
  opened_at                    timestamptz not null,
  opened_by_user_id            uuid,
  opened_by_device_id          uuid,
  reservation_id               uuid,
  first_qr_round_accepted_at   timestamptz,
  pin_sha256                   bytea       check (pin_sha256 is null or length(pin_sha256) = 32),
  bill_requested_at            timestamptz,
  settled_at                   timestamptz,
  closed_at                    timestamptz,
  closed_by_user_id            uuid,
  close_kind                   text        check (close_kind in ('STAFF','AUTO')),
  cancelled_at                 timestamptz,
  cancel_reason_code           text,
  last_activity_at             timestamptz not null default now(),
  is_training                  boolean     not null default false,
  version                      integer     not null default 1,
  created_at                   timestamptz not null default now(),
  updated_at                   timestamptz not null default now(),
  constraint pk_dining_session primary key (id),
  constraint uq_dining_session_tenant_id unique (tenant_id, id),
  constraint uq_dining_session_branch_id unique (tenant_id, branch_id, id),
  constraint fk_dining_session_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_dining_session_waiter foreign key (tenant_id, waiter_user_id) references iam.app_user (tenant_id, id),
  constraint fk_dining_session_opened_by foreign key (tenant_id, opened_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_dining_session_opened_device foreign key (tenant_id, branch_id, opened_by_device_id) references org.device (tenant_id, branch_id, id),
  constraint fk_dining_session_closed_by foreign key (tenant_id, closed_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_dining_session_staff_open check (opened_via <> 'STAFF' or opened_by_user_id is not null),
  constraint chk_dining_session_closed check ((status = 'CLOSED') = (closed_at is not null) and (closed_at is null or close_kind is not null)),
  constraint chk_dining_session_cancelled check ((status = 'CANCELLED') = (cancelled_at is not null) and (cancelled_at is null or cancel_reason_code is not null)),
  constraint chk_dining_session_bill check (status <> 'BILL_REQUESTED' or bill_requested_at is not null),
  constraint chk_dining_session_settled check (status not in ('SETTLED','CLOSED') or settled_at is not null)
);
comment on table ord.dining_session is '[FR-DIN-002, FR-DIN-003, FR-DIN-007, FR-QR-004, BR-DIN-002, BR-DIN-003, BR-DIN-009, BR-DIN-017, Q-213] One party''s visit: parent of its rounds (orders), service requests, guest tokens and (in bil) checks. OPEN → BILL_REQUESTED ⇄ OPEN → SETTLED (derived: every live item allocated and all checks PAID) → CLOSED; OPEN → CANCELLED when it has no live orders. Opened by staff or auto-opened by the first QR scan (dining.qr_auto_open_session, default true); the first QR round always needs staff acceptance. Sessions still open at business-day close carry over automatically; carry-over decisions are recorded by csh.business_day_carry_over (Q-254).';
comment on column ord.dining_session.business_day_id is 'ref csh.business_day in which the session opened (cross-context, no FK). Revenue falls on the day the check is settled (BR-DIN-017).';
comment on column ord.dining_session.share_label is 'Suffix when several sessions share one table (5-A, 5-B; FR-DIN-005); NULL for an unshared table.';
comment on column ord.dining_session.first_qr_round_accepted_at is 'Set when staff accept the first QR round (BR-QR-005): confirms a guest is physically present; later QR rounds follow ordering.acceptance_mode.';
comment on column ord.dining_session.pin_sha256 is 'Optional session PIN (qr.session_pin_enabled, default off): SHA-256 of tenant-salted PIN; checked by the guest-token flow (5 failures lock the browser).';
comment on column ord.dining_session.reservation_id is 'ref ord reservation (R3, FR-DIN-010); not modelled in R1.';
comment on column ord.dining_session.last_activity_at is 'Last order, request or token activity; feeds idle warnings (FR-DIN-012, R2) and auto-close.';
create index ix_dining_session_live on ord.dining_session (tenant_id, branch_id, status) where status in ('OPEN','BILL_REQUESTED','SETTLED');
create index ix_dining_session_day on ord.dining_session (tenant_id, branch_id, business_day_id);
create index ix_dining_session_waiter on ord.dining_session (tenant_id, waiter_user_id) where status in ('OPEN','BILL_REQUESTED','SETTLED');

create or replace function ord.guard_dining_session() returns trigger
  language plpgsql
as $$
begin
  if new.tenant_id <> old.tenant_id or new.branch_id <> old.branch_id or new.business_day_id <> old.business_day_id
     or new.opened_at <> old.opened_at or new.opened_via <> old.opened_via or new.created_at <> old.created_at then
    raise exception 'SESSION_IMMUTABLE_FIELD: identity, business day and opening facts never change' using errcode = 'P0001';
  end if;
  if old.status in ('CLOSED','CANCELLED') then
    raise exception 'SESSION_CLOSED: a % dining session is final', old.status using errcode = 'P0001';
  end if;
  if not ord.allowed_transition('session', old.status, new.status) then
    raise exception 'INVALID_TRANSITION: dining session % -> %', old.status, new.status using errcode = 'P0001';
  end if;
  new.updated_at := now();
  return new;
end $$;
comment on function ord.guard_dining_session() is 'BEFORE UPDATE guard on ord.dining_session: immutable identity/opening facts, terminal states final, transitions per state-machines.md. Also maintains updated_at.';
create trigger trg_dining_session_guard before update on ord.dining_session for each row execute function ord.guard_dining_session();
alter table ord.dining_session enable row level security;
alter table ord.dining_session force row level security;
create policy tenant_isolation on ord.dining_session
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table ord.session_table (
  id                  uuid        not null,
  tenant_id           uuid        not null,
  branch_id           uuid        not null,
  dining_session_id   uuid        not null,
  table_id            uuid        not null,
  is_primary          boolean     not null default false,
  joined_at           timestamptz not null,
  left_at             timestamptz,
  left_reason         text        check (left_reason in ('TRANSFERRED','UNCOMBINED','SESSION_ENDED')),
  is_training         boolean     not null default false,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  constraint pk_session_table primary key (id),
  constraint fk_session_table_session foreign key (tenant_id, branch_id, dining_session_id) references ord.dining_session (tenant_id, branch_id, id),
  constraint fk_session_table_table foreign key (tenant_id, branch_id, table_id) references org.dining_table (tenant_id, branch_id, id),
  constraint chk_session_table_left check ((left_at is null) = (left_reason is null) and (left_at is null or left_at >= joined_at))
);
comment on table ord.session_table is '[FR-DIN-002, FR-DIN-004, FR-DIN-005, BR-DIN-002, BR-DIN-005, BR-DIN-006, BR-DIN-007] Tables occupied by a session over time (combined tables = several active rows; transfer = close the old row, open a new one). Same-branch by composite FK. Active rows (left_at NULL) drive the derived table display state; the per-table session limit (dining.max_sessions_per_table) is service-enforced.';
create unique index uq_session_table_active on ord.session_table (tenant_id, dining_session_id, table_id) where left_at is null;
create unique index uq_session_table_primary on ord.session_table (tenant_id, dining_session_id) where is_primary and left_at is null;
create index ix_session_table_table_active on ord.session_table (tenant_id, table_id) where left_at is null;
create trigger trg_session_table_touch before update on ord.session_table for each row execute function core.touch_updated_at();
alter table ord.session_table enable row level security;
alter table ord.session_table force row level security;
create policy tenant_isolation on ord.session_table
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table ord.session_guest_token (
  id                          uuid        not null,
  tenant_id                   uuid        not null,
  branch_id                   uuid        not null,
  dining_session_id           uuid        not null,
  token_sha256                bytea       not null check (length(token_sha256) = 32),
  table_id                    uuid        not null,
  qr_token_version            integer     not null check (qr_token_version >= 1),
  browser_fingerprint_sha256  bytea       check (browser_fingerprint_sha256 is null or length(browser_fingerprint_sha256) = 32),
  guest_label                 text        not null check (guest_label ~ '^Guest [0-9]{1,3}$'),
  display_name                text        check (length(display_name) between 1 and 40),
  issued_at                   timestamptz not null,
  last_seen_at                timestamptz not null,
  idle_expires_at             timestamptz not null,
  pin_failed_attempts         smallint    not null default 0 check (pin_failed_attempts between 0 and 5),
  pin_verified_at             timestamptz,
  revoked_at                  timestamptz,
  revoke_reason               text        check (revoke_reason in ('SESSION_CLOSED','SESSION_CANCELLED','SESSION_TRANSFERRED','QR_REGENERATED','PIN_LOCKOUT','STAFF_REVOKED')),
  is_training                 boolean     not null default false,
  created_at                  timestamptz not null default now(),
  updated_at                  timestamptz not null default now(),
  constraint pk_session_guest_token primary key (id),
  constraint uq_session_guest_token_tenant_id unique (tenant_id, id),
  constraint uq_session_guest_token_hash unique (token_sha256),
  constraint fk_session_guest_token_session foreign key (tenant_id, branch_id, dining_session_id) references ord.dining_session (tenant_id, branch_id, id),
  constraint fk_session_guest_token_table foreign key (tenant_id, branch_id, table_id) references org.dining_table (tenant_id, branch_id, id),
  constraint chk_session_guest_token_revoked check ((revoked_at is null) = (revoke_reason is null)),
  constraint chk_session_guest_token_idle check (idle_expires_at > issued_at),
  constraint chk_session_guest_token_lockout check (pin_failed_attempts < 5 or revoke_reason = 'PIN_LOCKOUT')
);
comment on table ord.session_guest_token is '[FR-QR-004, FR-QR-005, FR-QR-006, BR-QR-002, BR-QR-003, BR-DIN-010, ADR-012] Dining-session token of one guest browser: an opaque random value in an HttpOnly cookie, stored only as SHA-256. Issued after a valid signed table-token scan (org.dining_table.qr_token_version) when the table has an OPEN session (or one is auto-opened). Sliding idle expiry; revoked at once when the session closes or is cancelled, when the QR is regenerated, or after 5 wrong PINs. Resolved before any tenant context by ord.resolve_guest_token().';
comment on column ord.session_guest_token.guest_label is '"Guest 1", "Guest 2"… shown to the table on submitted rounds (FR-QR-006).';
comment on column ord.session_guest_token.idle_expires_at is 'Sliding expiry: last_seen_at + idle timeout (30 min per FR-QR-005, ADR-012 and security-architecture, CR-003). Extended at most once a minute.';
comment on column ord.session_guest_token.qr_token_version is 'Table QR version of the scan; a regenerated QR revokes tokens with an older version (QR_REGENERATED).';
create index ix_session_guest_token_session on ord.session_guest_token (tenant_id, dining_session_id) where revoked_at is null;
create trigger trg_session_guest_token_touch before update on ord.session_guest_token for each row execute function core.touch_updated_at();
alter table ord.session_guest_token enable row level security;
alter table ord.session_guest_token force row level security;
create policy tenant_isolation on ord.session_guest_token
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create or replace function ord.resolve_guest_token(p_token_sha256 bytea)
  returns table (tenant_id uuid, branch_id uuid, dining_session_id uuid, guest_token_id uuid, table_id uuid,
                 session_status text, token_revoked boolean, idle_expires_at timestamptz)
  language sql stable security definer
  set search_path = pg_catalog, ord
as $$
  select t.tenant_id, t.branch_id, t.dining_session_id, t.id, t.table_id,
         s.status, t.revoked_at is not null, t.idle_expires_at
  from ord.session_guest_token t
  join ord.dining_session s on s.tenant_id = t.tenant_id and s.id = t.dining_session_id
  where t.token_sha256 = p_token_sha256
$$;
comment on function ord.resolve_guest_token(bytea) is 'Maps the SHA-256 of a guest cookie token to tenant, branch, session, token and table before any tenant context exists (ADR-012). Returns status facts only, so the API can answer 401 (unknown or expired), 410 SESSION_CLOSED (closed/cancelled session) or proceed; the request then runs in the tenant context. SECURITY DEFINER owned by app_platform.';
alter function ord.resolve_guest_token(bytea) owner to app_platform;
revoke all on function ord.resolve_guest_token(bytea) from public;

-- ---------------------------------------------------------------------------
-- Order (a dine-in round or a standalone order)
-- ---------------------------------------------------------------------------
create table ord.order (
  id                           uuid        not null,
  tenant_id                    uuid        not null,
  branch_id                    uuid        not null,
  business_day_id              uuid        not null,
  dining_session_id            uuid,
  session_round_no             smallint    check (session_round_no >= 1),
  order_no                     text        check (order_no ~ '^[A-Z0-9][A-Z0-9-]{0,15}$'),
  printed_order_no             text,
  order_seq                    integer     check (order_seq >= 0),
  number_source                text        check (number_source in ('CLOUD','LEASE','DEVICE_PREFIX')),
  number_lease_id              uuid,
  pickup_token                 text        check (pickup_token ~ '^[A-Z0-9][A-Z0-9-]{0,11}$'),
  channel                      core.channel not null,
  fulfillment_type             core.fulfillment_type not null,
  status                       text        not null
                               check (status in ('DRAFT','SUBMITTED','ACCEPTED','IN_PROGRESS','FULFILLED','CLOSED','REJECTED','CANCELLED')),
  fulfillment_status           text        not null default 'PENDING'
                               check (fulfillment_status in ('PENDING','READY','SERVED','COLLECTED','OUT_FOR_DELIVERY','DELIVERED','DELIVERY_FAILED')),
  acceptance_required          boolean     not null default false,
  acceptance_reason            text        check (acceptance_reason in ('FIRST_QR_ROUND','ACCEPTANCE_MODE_MANUAL','VALUE_CAP','QUANTITY_CAP')),
  escalation_level             smallint    not null default 0 check (escalation_level between 0 and 3),
  last_escalated_at            timestamptz,
  source_table_id              uuid,
  table_tent_no                text        check (table_tent_no ~ '^[A-Za-z0-9-]{1,8}$'),
  customer_id                  uuid,
  customer_snapshot            jsonb       check (customer_snapshot is null or jsonb_typeof(customer_snapshot) = 'object'),
  note                         text        check (length(note) <= 300),
  packing_note                 text        check (length(packing_note) <= 300),
  promised_at                  timestamptz,
  currency                     core.currency_code not null default 'BDT',
  price_mode                   text        not null check (price_mode in ('TAX_EXCLUSIVE','TAX_INCLUSIVE')),
  catalog_version_id           uuid,
  pricing_snapshot_id          uuid,
  calculator_version           text        check (calculator_version ~ '^[0-9]+\.[0-9]+\.[0-9]+$'),
  client_quote_sha256          bytea       check (client_quote_sha256 is null or length(client_quote_sha256) = 32),
  price_changed                boolean     not null default false,
  items_gross_minor            bigint      not null default 0 check (items_gross_minor >= 0),
  discount_minor               bigint      not null default 0 check (discount_minor >= 0),
  net_minor                    bigint      not null default 0 check (net_minor >= 0),
  tax_minor                    bigint      not null default 0 check (tax_minor >= 0),
  total_minor                  bigint      not null default 0 check (total_minor >= 0),
  submitted_at                 timestamptz,
  accepted_at                  timestamptz,
  accepted_by_user_id          uuid,
  rejected_at                  timestamptz,
  rejected_by_user_id          uuid,
  reject_reason_code           text,
  reject_note                  text        check (length(reject_note) <= 300),
  started_at                   timestamptz,
  ready_at                     timestamptz,
  fulfilled_at                 timestamptz,
  closed_at                    timestamptz,
  cancelled_at                 timestamptz,
  cancelled_by_user_id         uuid,
  cancel_reason_code           text,
  cancel_note                  text        check (length(cancel_note) <= 300),
  cancel_approval_id           uuid,
  merged_into_order_id         uuid,
  created_by_user_id           uuid,
  created_by_guest_token_id    uuid,
  source_device_id             uuid,
  connectivity_mode            text        not null default 'ONLINE' check (connectivity_mode in ('ONLINE','LAN_ONLY','DEVICE_ONLY')),
  occurred_at                  timestamptz not null,
  external_source              text        check (external_source ~ '^[a-z][a-z0-9_]{1,31}$'),
  external_order_ref           text,
  is_training                  boolean     not null default false,
  version                      integer     not null default 1,
  created_at                   timestamptz not null default now(),
  updated_at                   timestamptz not null default now(),
  constraint pk_order primary key (id),
  constraint uq_order_tenant_id unique (tenant_id, id),
  constraint uq_order_branch_id unique (tenant_id, branch_id, id),
  constraint fk_order_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_order_session foreign key (tenant_id, branch_id, dining_session_id) references ord.dining_session (tenant_id, branch_id, id),
  constraint fk_order_source_table foreign key (tenant_id, branch_id, source_table_id) references org.dining_table (tenant_id, branch_id, id),
  constraint fk_order_device foreign key (tenant_id, branch_id, source_device_id) references org.device (tenant_id, branch_id, id),
  constraint fk_order_created_by foreign key (tenant_id, created_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_order_guest_token foreign key (tenant_id, created_by_guest_token_id) references ord.session_guest_token (tenant_id, id),
  constraint fk_order_accepted_by foreign key (tenant_id, accepted_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_order_rejected_by foreign key (tenant_id, rejected_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_order_cancelled_by foreign key (tenant_id, cancelled_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_order_cancel_approval foreign key (tenant_id, cancel_approval_id) references iam.approval (tenant_id, id),
  constraint fk_order_merged_into foreign key (tenant_id, branch_id, merged_into_order_id) references ord.order (tenant_id, branch_id, id),
  constraint chk_order_qr check (channel <> 'QR' or (fulfillment_type = 'DINE_IN' and dining_session_id is not null and created_by_guest_token_id is not null)),
  constraint chk_order_session_dine_in check (dining_session_id is null or (fulfillment_type = 'DINE_IN' and session_round_no is not null)),
  constraint chk_order_printed_no check (printed_order_no is null or printed_order_no <> order_no),
  constraint chk_order_number check (status = 'DRAFT' or (order_no is not null and number_source is not null and submitted_at is not null)),
  constraint chk_order_number_lease check ((number_source = 'LEASE') = (number_lease_id is not null)),
  constraint chk_order_actor check (num_nonnulls(created_by_user_id, created_by_guest_token_id, source_device_id) >= 1 or external_source is not null),
  constraint chk_order_net check (net_minor = items_gross_minor - discount_minor),
  constraint chk_order_total check (
    (price_mode = 'TAX_EXCLUSIVE' and total_minor = net_minor + tax_minor)
    or (price_mode = 'TAX_INCLUSIVE' and total_minor = net_minor and tax_minor <= net_minor)),
  constraint chk_order_acceptance check (not acceptance_required or acceptance_reason is not null),
  constraint chk_order_rejected check ((status = 'REJECTED') = (rejected_at is not null) and (rejected_at is null or reject_reason_code is not null)),
  constraint chk_order_cancelled check ((status = 'CANCELLED') = (cancelled_at is not null) and (cancelled_at is null or cancel_reason_code is not null)),
  constraint chk_order_closed check ((status = 'CLOSED') = (closed_at is not null)),
  constraint chk_order_merged check (merged_into_order_id is null or (status = 'CANCELLED' and merged_into_order_id <> id)),
  constraint chk_order_external check ((external_source is null) = (external_order_ref is null))
);
comment on table ord.order is '[FR-ORD-001, FR-ORD-004, FR-ORD-005, FR-ORD-006, FR-ORD-016, FR-ORD-017, FR-ORD-019, FR-ORD-022, FR-PRC-012, FR-PRC-014, BR-ORD-001, BR-ORD-002, BR-ORD-009, BR-ORD-012, BR-ORD-025, BR-ORD-030, BR-QR-005] One order: a dine-in round under a dining session (every QR/waiter/POS submission is its own round) or a standalone takeaway/phone/kiosk/online order. Exactly one channel and fulfillment type, fixed after submission. Commercial status and fulfillment status are separate machines; kitchen status and payment status are derived (never stored). Holds the pricing context (price mode, catalog version, pricing snapshot, calculator version) and the item-level totals snapshot; check-level charges (service, packaging), order-level discounts and rounding live in bil.';
comment on column ord.order.business_day_id is 'ref csh.business_day (cross-context, no FK): the branch''s OPEN business day at creation (BR-ORD-025); never changes. Carried-over orders keep it; carry-over is recorded in csh.business_day_carry_over (Q-254).';
comment on column ord.order.session_round_no is 'Round number within the dining session (1, 2, …), allocated at submission; unique per session.';
comment on column ord.order.printed_order_no is 'Set only when an offline order number collided on replay (misconfigured lease reuse): the number printed on the ticket and receipt, while order_no carries the suffixed number assigned by the cloud (sync protocol §6 row 17, NUMBER_COLLISION INFO case). NULL otherwise.';
comment on column ord.order.order_no is 'Display number per branch per business day (FR-ORD-016): cloud sequence ("42"), offline lease from syn.number_lease ("A-5001") or device-prefixed fallback ("P1-0001"). NULL while DRAFT; never reused within the day (BR-ORD-023).';
comment on column ord.order.number_lease_id is 'ref syn.number_lease that supplied an offline number (cross-context, no FK); NULL for cloud and device-prefixed numbers.';
comment on column ord.order.pickup_token is 'Takeaway/pickup token (FR-TKW-002): the order number or a separate token series when ordering.token_sequence is enabled (Q-203); unique per branch per business day.';
comment on column ord.order.acceptance_reason is 'Why staff acceptance is needed: FIRST_QR_ROUND (BR-QR-005, always), ACCEPTANCE_MODE_MANUAL (ordering.acceptance_mode), VALUE_CAP / QUANTITY_CAP (BR-QR-004).';
comment on column ord.order.escalation_level is 'QR approval escalation step reached (FR-QR-017): 0 none, 1 waiter re-alert (2 min), 2 supervisor/POS (4 min), 3 guest message (5 min). Each step also writes an order_event.';
comment on column ord.order.source_table_id is 'Table the round was ordered from (QR scan or staff selection), for KDS headers and attribution; the session''s current tables are in ord.session_table.';
comment on column ord.order.table_tent_no is 'Table-tent number entered on a kiosk dine-in order without a session (FR-KSK-006, R2).';
comment on column ord.order.customer_id is 'ref cus.customer (cross-context, no FK). Phone orders require a customer phone (BR-ORD-032); phone search resolves via cus.';
comment on column ord.order.customer_snapshot is 'Minimal customer snapshot {"displayName": "…", "phoneMasked": "+8801•••••678"}; no other PII (conceptual-erd §1, NFR-PRIV-002).';
comment on column ord.order.promised_at is 'Promised pickup time (FR-TKW-003, same business day in R1) or scheduled time (FR-ORD-018, R2).';
comment on column ord.order.price_mode is 'Tenant price mode in force at submission (prc.price_mode_period).';
comment on column ord.order.catalog_version_id is 'ref cat.catalog_version the order was validated against (FR-CAT-012, BR-ORD-007; cross-context, no FK).';
comment on column ord.order.pricing_snapshot_id is 'ref prc.pricing_snapshot used for the calculation (cross-context, no FK).';
comment on column ord.order.calculator_version is 'packages/domain calculator version that priced the order (BR-PRC-019).';
comment on column ord.order.client_quote_sha256 is 'Hash of the quote the client confirmed (customer channels resubmit with it after PRICE_CHANGED, FR-PRC-014 AC-3).';
comment on column ord.order.price_changed is 'Staff channel: the server price differed from the client quote and was auto-applied (FR-PRC-014). Offline replay keeps the device snapshot and raises PRICE_MISMATCH in syn instead.';
comment on column ord.order.items_gross_minor is 'Σ order_item.gross_minor of live (non-VOIDED) items.';
comment on column ord.order.discount_minor is 'Σ live item discounts (item-level manual, comp and allocations of order-level discounts).';
comment on column ord.order.tax_minor is 'Σ live item tax lines (exclusive: added on top; inclusive: contained in net).';
comment on column ord.order.total_minor is 'Item total of the order: net + tax (exclusive) or net (inclusive). Check-level charges, their tax and cash rounding are added in bil.';
comment on column ord.order.cancel_approval_id is 'Manager override for cancelling an IN_PROGRESS order (FR-ORD-010).';
comment on column ord.order.merged_into_order_id is 'Merge target (FR-ORD-014); the source order is CANCELLED with reason MERGED.';
comment on column ord.order.connectivity_mode is 'Mode in which the order was created (offline orders replay with their device snapshot, FR-SYN-008).';
comment on column ord.order.occurred_at is 'Creation time on the originating device (differs from created_at for offline replays).';
comment on column ord.order.external_order_ref is 'Aggregator order id (FR-ORD-025, R3); idempotent per source (BR-ORD-033).';
create unique index uq_order_no on ord.order (tenant_id, branch_id, business_day_id, order_no) where order_no is not null;
create unique index uq_order_pickup_token on ord.order (tenant_id, branch_id, business_day_id, pickup_token) where pickup_token is not null;
create unique index uq_order_session_round on ord.order (tenant_id, dining_session_id, session_round_no) where dining_session_id is not null;
create unique index uq_order_external on ord.order (tenant_id, external_source, external_order_ref) where external_source is not null;
create index ix_order_day_status on ord.order (tenant_id, branch_id, business_day_id, status);
create index ix_order_session on ord.order (tenant_id, dining_session_id) where dining_session_id is not null;
create index ix_order_awaiting_acceptance on ord.order (tenant_id, branch_id, submitted_at) where status = 'SUBMITTED';
create index ix_order_pickup_queue on ord.order (tenant_id, branch_id, promised_at)
  where fulfillment_type in ('TAKEAWAY','SCHEDULED_PICKUP') and status in ('ACCEPTED','IN_PROGRESS','FULFILLED') and fulfillment_status in ('PENDING','READY');
create index ix_order_customer on ord.order (tenant_id, customer_id, created_at) where customer_id is not null;

create or replace function ord.guard_order() returns trigger
  language plpgsql
as $$
begin
  if new.tenant_id <> old.tenant_id or new.branch_id <> old.branch_id or new.created_at <> old.created_at
     or new.occurred_at <> old.occurred_at then
    raise exception 'ORDER_IMMUTABLE_FIELD: tenant, branch and creation time never change' using errcode = 'P0001';
  end if;
  if old.status <> 'DRAFT' and (new.channel <> old.channel or new.fulfillment_type <> old.fulfillment_type
       or new.business_day_id <> old.business_day_id or new.dining_session_id is distinct from old.dining_session_id
       or new.session_round_no is distinct from old.session_round_no or new.price_mode <> old.price_mode
       or new.created_by_user_id is distinct from old.created_by_user_id
       or new.created_by_guest_token_id is distinct from old.created_by_guest_token_id
       or new.source_device_id is distinct from old.source_device_id) then
    raise exception 'ORDER_IMMUTABLE_FIELD: channel, fulfillment type, business day, session and attribution are fixed after submission (BR-ORD-001)' using errcode = 'P0001';
  end if;
  if old.order_no is not null and new.order_no is distinct from old.order_no then
    raise exception 'ORDER_IMMUTABLE_FIELD: an order number is never changed or reused (BR-ORD-023)' using errcode = 'P0001';
  end if;
  if old.status in ('CLOSED','REJECTED','CANCELLED') then
    raise exception 'ORDER_FINAL: a % order is immutable (BR-ORD-009)', old.status using errcode = 'P0001';
  end if;
  if not ord.allowed_transition('order', old.status, new.status) then
    raise exception 'INVALID_TRANSITION: order % -> %', old.status, new.status using errcode = 'P0001';
  end if;
  if not ord.allowed_transition('fulfillment', old.fulfillment_status, new.fulfillment_status) then
    raise exception 'INVALID_TRANSITION: fulfillment % -> %', old.fulfillment_status, new.fulfillment_status using errcode = 'P0001';
  end if;
  new.updated_at := now();
  return new;
end $$;
comment on function ord.guard_order() is 'BEFORE UPDATE guard on ord.order: immutable identity; channel/fulfillment/business day/session/attribution fixed after submission (BR-ORD-001, BR-ORD-029); order number never changes; CLOSED/REJECTED/CANCELLED final (BR-ORD-009); status and fulfillment transitions per state-machines.md. Maintains updated_at.';
create trigger trg_order_guard before update on ord.order for each row execute function ord.guard_order();
alter table ord.order enable row level security;
alter table ord.order force row level security;
create policy tenant_isolation on ord.order
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Order item (snapshot line) and its modifiers, taxes, discounts
-- ---------------------------------------------------------------------------
create table ord.order_item (
  id                          uuid        not null,
  tenant_id                   uuid        not null,
  branch_id                   uuid        not null,
  order_id                    uuid        not null,
  line_no                     smallint    not null check (line_no >= 1),
  product_id                  uuid        not null,
  variant_id                  uuid,
  category_id                 uuid,
  sku_snapshot                text        not null,
  name_snapshot               core.i18n_text not null,
  variant_name_snapshot       core.i18n_text,
  kitchen_name_snapshot       core.i18n_text,
  quantity                    integer     not null check (quantity between 1 and 999),
  unit_price_minor            bigint      not null check (unit_price_minor >= 0),
  modifiers_unit_minor        bigint      not null default 0,
  gross_minor                 bigint      not null check (gross_minor >= 0),
  discount_minor              bigint      not null default 0 check (discount_minor >= 0),
  net_minor                   bigint      not null check (net_minor >= 0),
  tax_minor                   bigint      not null default 0 check (tax_minor >= 0),
  total_minor                 bigint      not null check (total_minor >= 0),
  price_source                text        not null check (price_source in ('BASE','PRICE_LIST','EXTERNAL','REMAKE')),
  price_list_id               uuid,
  tax_category_id             uuid,
  tax_category_code           text,
  course_id                   uuid,
  course_code                 text,
  course_fire_order           smallint,
  seat_no                     smallint    not null default 0 check (seat_no between 0 and 99),
  note                        text        check (length(note) <= 200),
  is_allergy                  boolean     not null default false,
  is_hold                     boolean     not null default false,
  prep_status                 text        not null default 'PENDING'
                              check (prep_status in ('PENDING','HELD','FIRED','PREPARING','READY','SERVED','VOIDED')),
  fire_no                     smallint    check (fire_no >= 1),
  routing_snapshot            jsonb       not null check (jsonb_typeof(routing_snapshot) = 'array' and jsonb_array_length(routing_snapshot) >= 1),
  source_channel              core.channel not null,
  source_device_id            uuid,
  created_by_user_id          uuid,
  created_by_guest_token_id   uuid,
  occurred_at                 timestamptz not null,
  is_remake                   boolean     not null default false,
  remake_of_item_id           uuid,
  remake_reason_code          text,
  remake_approval_id          uuid,
  is_waste_candidate          boolean     not null default false,
  held_at                     timestamptz,
  fired_at                    timestamptz,
  preparing_at                timestamptz,
  ready_at                    timestamptz,
  served_at                   timestamptz,
  served_by_user_id           uuid,
  voided_at                   timestamptz,
  voided_by_user_id           uuid,
  voided_from_status          text        check (voided_from_status in ('PENDING','HELD','FIRED','PREPARING','READY')),
  void_reason_code            text,
  void_note                   text        check (length(void_note) <= 200),
  void_approval_id            uuid,
  transferred_from_order_id   uuid,
  transferred_at              timestamptz,
  is_training                 boolean     not null default false,
  created_at                  timestamptz not null default now(),
  updated_at                  timestamptz not null default now(),
  constraint pk_order_item primary key (id),
  constraint uq_order_item_tenant_id unique (tenant_id, id),
  constraint uq_order_item_branch_id unique (tenant_id, branch_id, id),
  constraint fk_order_item_order foreign key (tenant_id, branch_id, order_id) references ord.order (tenant_id, branch_id, id),
  constraint fk_order_item_device foreign key (tenant_id, branch_id, source_device_id) references org.device (tenant_id, branch_id, id),
  constraint fk_order_item_created_by foreign key (tenant_id, created_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_order_item_guest_token foreign key (tenant_id, created_by_guest_token_id) references ord.session_guest_token (tenant_id, id),
  constraint fk_order_item_remake_of foreign key (tenant_id, branch_id, remake_of_item_id) references ord.order_item (tenant_id, branch_id, id),
  constraint fk_order_item_remake_approval foreign key (tenant_id, remake_approval_id) references iam.approval (tenant_id, id),
  constraint fk_order_item_served_by foreign key (tenant_id, served_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_order_item_voided_by foreign key (tenant_id, voided_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_order_item_void_approval foreign key (tenant_id, void_approval_id) references iam.approval (tenant_id, id),
  constraint fk_order_item_transferred_from foreign key (tenant_id, branch_id, transferred_from_order_id) references ord.order (tenant_id, branch_id, id),
  constraint chk_order_item_gross check (gross_minor = (unit_price_minor + modifiers_unit_minor) * quantity),
  constraint chk_order_item_net check (net_minor = gross_minor - discount_minor),
  constraint chk_order_item_total check (total_minor in (net_minor, net_minor + tax_minor)),
  constraint chk_order_item_actor check (num_nonnulls(created_by_user_id, created_by_guest_token_id, source_device_id) >= 1 or source_channel = 'AGGREGATOR'),
  constraint chk_order_item_fired check (prep_status in ('PENDING','HELD') or (prep_status = 'VOIDED' and voided_from_status in ('PENDING','HELD')) or (fired_at is not null and fire_no is not null)),
  constraint chk_order_item_served check ((prep_status = 'SERVED') = (served_at is not null)),
  constraint chk_order_item_voided check (
    (prep_status = 'VOIDED') = (voided_at is not null)
    and (voided_at is null or (void_reason_code is not null and voided_from_status is not null))),
  constraint chk_order_item_void_approval check (voided_from_status not in ('PREPARING','READY') or void_approval_id is not null),
  constraint chk_order_item_remake check (
    (is_remake = (remake_of_item_id is not null))
    and (not is_remake or (price_source = 'REMAKE' and gross_minor = 0 and remake_reason_code is not null and remake_approval_id is not null))),
  constraint chk_order_item_remake_self check (remake_of_item_id is null or remake_of_item_id <> id)
);
comment on table ord.order_item is '[FR-ORD-001, FR-ORD-007, FR-ORD-008, FR-ORD-009, FR-ORD-011, FR-ORD-012, FR-ORD-013, FR-ORD-021, FR-ORD-026, FR-PRC-013, BR-ORD-013, BR-ORD-014, BR-ORD-015, BR-ORD-016, BR-ORD-019, BR-ORD-029, BR-ORD-035, BR-PRC-020, ADR-009] One order line with its full snapshot at submission: product/variant/category/SKU, EN/BN and kitchen names, unit price and modifier deltas, price source and list, tax category, course, seat, note/allergy flag, routing, and source attribution (channel, device, user or guest). Preparation status PENDING → HELD → FIRED → PREPARING → READY → SERVED, or VOIDED (kept for audit, excluded from totals and bills). Snapshot columns are frozen once fired (trigger ord.guard_order_item); a change after fire is void + re-add. Remakes are new ৳0 lines linked to the original; comps are 100% item discounts.';
comment on column ord.order_item.product_id is 'ref cat.product (cross-context, no FK); reports group by product id (FR-PRC-013 AC-2).';
comment on column ord.order_item.variant_id is 'ref cat.variant (cross-context, no FK); required when the product has variants (VARIANT_REQUIRED).';
comment on column ord.order_item.category_id is 'ref cat.category at submission (cross-context, no FK), for category reports.';
comment on column ord.order_item.modifiers_unit_minor is 'Σ selected modifier deltas × modifier quantity, per unit of the line (may be negative, BR-CAT-007).';
comment on column ord.order_item.gross_minor is '(unit_price_minor + modifiers_unit_minor) × quantity, poisha.';
comment on column ord.order_item.total_minor is 'net + tax (TAX_EXCLUSIVE) or net (TAX_INCLUSIVE, tax contained) per the order price mode.';
comment on column ord.order_item.price_list_id is 'ref prc.price_list that supplied the price (cross-context, no FK); NULL = catalog base price (FR-PRC-001).';
comment on column ord.order_item.tax_category_id is 'ref prc.tax_category (cross-context, no FK); code snapshotted in tax_category_code.';
comment on column ord.order_item.course_id is 'ref cat.course (cross-context, no FK); code and fire order snapshotted (FR-CAT-016).';
comment on column ord.order_item.seat_no is '0 = shared; 1..guest count of the session (BR-ORD-019, service-enforced against the session).';
comment on column ord.order_item.is_hold is 'Item held on acceptance (explicit hold or held course); moves to HELD instead of FIRED (FR-ORD-007).';
comment on column ord.order_item.fire_no is 'Fire event of the order that sent this item to the kitchen (1, 2, … per order). With the station it is the kitchen ticket identity (FR-KIT-011 "round_no"); firing is once per item (BR-ORD-013).';
comment on column ord.order_item.routing_snapshot is 'Resolved routing at submission: [{"stationTypeId", "stationId", "component": {"en": …} | null, "source": "PRODUCT_OVERRIDE|CATEGORY_OVERRIDE|PRODUCT_DEFAULT|BRANCH_DEFAULT"}] (FR-KIT-001, BR-KIT-002). The kitchen copies it onto ticket items.';
comment on column ord.order_item.source_channel is 'Channel that added the item (FR-ORD-021); kept through transfers and merges.';
comment on column ord.order_item.is_waste_candidate is 'Prepared food not sold: voided from PREPARING/READY, or the original of a remake (BR-ORD-016, BR-ORD-035; used by INV in R3).';
comment on column ord.order_item.void_approval_id is 'Manager override for a void (always for PREPARING/READY; for FIRED when ordering.void_fired_requires_approval, default true).';
comment on column ord.order_item.transferred_from_order_id is 'Last source order of a transfer/merge/split (FR-ORD-013/014); the full path is in ord.order_event.';
create index ix_order_item_order on ord.order_item (tenant_id, order_id, line_no);
create index ix_order_item_kitchen on ord.order_item (tenant_id, branch_id, prep_status) where prep_status in ('FIRED','PREPARING','READY');
create index ix_order_item_remake_of on ord.order_item (tenant_id, remake_of_item_id) where remake_of_item_id is not null;
create index ix_order_item_product on ord.order_item (tenant_id, product_id, created_at);

create or replace function ord.guard_order_item() returns trigger
  language plpgsql
as $$
begin
  if new.tenant_id <> old.tenant_id or new.branch_id <> old.branch_id or new.created_at <> old.created_at
     or new.occurred_at <> old.occurred_at or new.source_channel <> old.source_channel
     or new.source_device_id is distinct from old.source_device_id
     or new.created_by_user_id is distinct from old.created_by_user_id
     or new.created_by_guest_token_id is distinct from old.created_by_guest_token_id
     or new.is_remake <> old.is_remake or new.remake_of_item_id is distinct from old.remake_of_item_id then
    raise exception 'ITEM_IMMUTABLE_FIELD: identity and source attribution never change (BR-ORD-029)' using errcode = 'P0001';
  end if;
  if old.prep_status not in ('PENDING','HELD') and (
       new.product_id <> old.product_id or new.variant_id is distinct from old.variant_id
       or new.sku_snapshot <> old.sku_snapshot or new.name_snapshot <> old.name_snapshot
       or new.variant_name_snapshot is distinct from old.variant_name_snapshot
       or new.quantity <> old.quantity or new.unit_price_minor <> old.unit_price_minor
       or new.modifiers_unit_minor <> old.modifiers_unit_minor or new.gross_minor <> old.gross_minor
       or new.tax_category_id is distinct from old.tax_category_id or new.course_code is distinct from old.course_code
       or new.price_list_id is distinct from old.price_list_id or new.fire_no is distinct from old.fire_no
       or new.routing_snapshot <> old.routing_snapshot) then
    raise exception 'ITEM_ALREADY_SENT: a fired item is never edited in place; void and re-add (BR-ORD-014, BR-PRC-020)' using errcode = 'P0001';
  end if;
  if old.prep_status in ('SERVED','VOIDED') and new.prep_status <> old.prep_status then
    raise exception 'INVALID_TRANSITION: item % is final', old.prep_status using errcode = 'P0001';
  end if;
  if not ord.allowed_transition('item', old.prep_status, new.prep_status) then
    raise exception 'INVALID_TRANSITION: item % -> %', old.prep_status, new.prep_status using errcode = 'P0001';
  end if;
  new.updated_at := now();
  return new;
end $$;
comment on function ord.guard_order_item() is 'BEFORE UPDATE guard on ord.order_item: attribution immutable (BR-ORD-029); price/catalog snapshot frozen once the item left PENDING/HELD (BR-ORD-014, BR-PRC-020) — discounts/comps, seat, notes and status may still change; preparation transitions per state-machines.md. Maintains updated_at.';
create trigger trg_order_item_guard before update on ord.order_item for each row execute function ord.guard_order_item();
alter table ord.order_item enable row level security;
alter table ord.order_item force row level security;
create policy tenant_isolation on ord.order_item
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table ord.order_item_modifier (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  order_item_id           uuid        not null,
  modifier_id             uuid        not null,
  modifier_group_id       uuid        not null,
  group_name_snapshot     core.i18n_text not null,
  name_snapshot           core.i18n_text not null,
  kitchen_name_snapshot   core.i18n_text,
  quantity                smallint    not null default 1 check (quantity between 1 and 20),
  price_delta_minor       bigint      not null,
  is_default              boolean     not null default false,
  is_removal              boolean     not null default false,
  sort_order              smallint    not null default 0,
  removed_at              timestamptz,
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  constraint pk_order_item_modifier primary key (id),
  constraint fk_order_item_modifier_item foreign key (tenant_id, branch_id, order_item_id) references ord.order_item (tenant_id, branch_id, id)
);
comment on table ord.order_item_modifier is '[FR-CAT-005, FR-PRC-013, FR-KIT-002] Modifier selections of an order line, snapshotted (group and option names EN/BN, kitchen name, delta per unit, quantity, default/removal flags). Selections change only while the item is PENDING/HELD (service-enforced): a removed selection gets removed_at (app_runtime has no DELETE); active rows are those with removed_at NULL.';
comment on column ord.order_item_modifier.modifier_id is 'ref cat.modifier (cross-context, no FK).';
comment on column ord.order_item_modifier.modifier_group_id is 'ref cat.modifier_group (cross-context, no FK).';
create index ix_order_item_modifier_item on ord.order_item_modifier (tenant_id, order_item_id) where removed_at is null;
alter table ord.order_item_modifier enable row level security;
alter table ord.order_item_modifier force row level security;
create policy tenant_isolation on ord.order_item_modifier
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table ord.order_item_tax (
  id                   uuid        not null,
  tenant_id            uuid        not null,
  branch_id            uuid        not null,
  order_item_id        uuid        not null,
  tax_type             text        not null check (tax_type in ('VAT','SD')),
  tax_rule_id          uuid,
  rate_percent         core.percent not null,
  is_inclusive         boolean     not null,
  taxable_base_minor   bigint      not null check (taxable_base_minor >= 0),
  amount_minor         bigint      not null check (amount_minor >= 0),
  calc_order           smallint    not null default 1,
  is_training          boolean     not null default false,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  constraint pk_order_item_tax primary key (id),
  constraint uq_order_item_tax_type unique (tenant_id, order_item_id, tax_type),
  constraint fk_order_item_tax_item foreign key (tenant_id, branch_id, order_item_id) references ord.order_item (tenant_id, branch_id, id)
);
comment on table ord.order_item_tax is '[FR-PRC-003, FR-PRC-011, FR-PRC-013, BR-PRC-017, ADR-009] Tax lines of an order line, one per component (VAT, SD): rate, taxable base and amount rounded half-up to poisha. Recomputed only when discounts/comps change the line net; the rate and rule never change after submission.';
comment on column ord.order_item_tax.tax_rule_id is 'ref prc.tax_rule applied (cross-context, no FK).';
create trigger trg_order_item_tax_touch before update on ord.order_item_tax for each row execute function core.touch_updated_at();
alter table ord.order_item_tax enable row level security;
alter table ord.order_item_tax force row level security;
create policy tenant_isolation on ord.order_item_tax
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table ord.order_item_discount (
  id                     uuid        not null,
  tenant_id              uuid        not null,
  branch_id              uuid        not null,
  order_item_id          uuid        not null,
  kind                   text        not null check (kind in ('MANUAL','COMP','ORDER_ALLOCATION','PROMOTION')),
  calc_method            text        not null check (calc_method in ('PERCENT','FIXED')),
  rate_percent           core.percent,
  amount_minor           bigint      not null check (amount_minor > 0),
  reason_code            text,
  reason_name_snapshot   core.i18n_text,
  source_discount_id     uuid,
  applied_by_user_id     uuid,
  approval_id            uuid,
  applied_at             timestamptz not null,
  is_offline             boolean     not null default false,
  removed_at             timestamptz,
  removed_by_user_id     uuid,
  is_training            boolean     not null default false,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  constraint pk_order_item_discount primary key (id),
  constraint fk_order_item_discount_item foreign key (tenant_id, branch_id, order_item_id) references ord.order_item (tenant_id, branch_id, id),
  constraint fk_order_item_discount_applied_by foreign key (tenant_id, applied_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_order_item_discount_approval foreign key (tenant_id, approval_id) references iam.approval (tenant_id, id),
  constraint fk_order_item_discount_removed_by foreign key (tenant_id, removed_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_order_item_discount_method check ((calc_method = 'PERCENT') = (rate_percent is not null)),
  constraint chk_order_item_discount_reason check (kind not in ('MANUAL','COMP') or (reason_code is not null and applied_by_user_id is not null)),
  constraint chk_order_item_discount_comp check (kind <> 'COMP' or (calc_method = 'PERCENT' and rate_percent = 100 and approval_id is not null)),
  constraint chk_order_item_discount_allocation check (kind <> 'ORDER_ALLOCATION' or source_discount_id is not null),
  constraint chk_order_item_discount_removed check ((removed_at is null) = (removed_by_user_id is null))
);
comment on table ord.order_item_discount is '[FR-PRC-008, FR-PRC-013, FR-ORD-026, BR-PRC-008, BR-PRC-013, BR-PRC-014, BR-ORD-035] Discounts on an order line: MANUAL item discount (reason code; approval above the role limit), COMP (100% with comp reason and manager approval), ORDER_ALLOCATION (pro-rata share of an order/check-level discount, remainder poisha to the largest line) and PROMOTION (R3). Removal sets removed_at (audited); active rows sum to order_item.discount_minor, which never exceeds the gross (no negative line).';
comment on column ord.order_item_discount.source_discount_id is 'For ORDER_ALLOCATION: the order/check-level discount allocated (ref bil check discount, cross-context, no FK).';
comment on column ord.order_item_discount.reason_code is 'aud.reason_code code with action_type DISCOUNT (snapshot; cross-context, no FK).';
create index ix_order_item_discount_item on ord.order_item_discount (tenant_id, order_item_id) where removed_at is null;
create trigger trg_order_item_discount_touch before update on ord.order_item_discount for each row execute function core.touch_updated_at();
alter table ord.order_item_discount enable row level security;
alter table ord.order_item_discount force row level security;
create policy tenant_isolation on ord.order_item_discount
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Order timeline (append-only)
-- ---------------------------------------------------------------------------
create table ord.order_event (
  id                     uuid        not null,
  tenant_id              uuid        not null,
  branch_id              uuid        not null,
  order_id               uuid,
  dining_session_id      uuid,
  order_item_ids         uuid[],
  event_type             text        not null check (event_type ~ '^[a-z_]+\.[a-z_]+\.[a-z_]+$'),
  from_status            text,
  to_status              text,
  actor_kind             text        not null check (actor_kind in ('USER','GUEST','DEVICE','SYSTEM','INTEGRATION')),
  actor_user_id          uuid,
  actor_guest_token_id   uuid,
  approver_user_id       uuid,
  approval_id            uuid,
  device_id              uuid,
  channel                core.channel,
  command_id             uuid,
  correlation_id         uuid,
  reason_code            text,
  note                   text        check (length(note) <= 300),
  payload                jsonb       not null default '{}'::jsonb check (jsonb_typeof(payload) = 'object'),
  is_offline             boolean     not null default false,
  connectivity_mode      text        check (connectivity_mode in ('ONLINE','LAN_ONLY','DEVICE_ONLY')),
  occurred_at            timestamptz not null,
  is_training            boolean     not null default false,
  created_at             timestamptz not null default now(),
  constraint pk_order_event primary key (id),
  constraint fk_order_event_order foreign key (tenant_id, branch_id, order_id) references ord.order (tenant_id, branch_id, id),
  constraint fk_order_event_session foreign key (tenant_id, branch_id, dining_session_id) references ord.dining_session (tenant_id, branch_id, id),
  constraint fk_order_event_actor foreign key (tenant_id, actor_user_id) references iam.app_user (tenant_id, id),
  constraint fk_order_event_guest foreign key (tenant_id, actor_guest_token_id) references ord.session_guest_token (tenant_id, id),
  constraint fk_order_event_approver foreign key (tenant_id, approver_user_id) references iam.app_user (tenant_id, id),
  constraint fk_order_event_approval foreign key (tenant_id, approval_id) references iam.approval (tenant_id, id),
  constraint fk_order_event_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id),
  constraint chk_order_event_subject check (num_nonnulls(order_id, dining_session_id) >= 1),
  constraint chk_order_event_actor check (
    (actor_kind = 'USER' and actor_user_id is not null)
    or (actor_kind = 'GUEST' and actor_guest_token_id is not null)
    or (actor_kind = 'DEVICE' and device_id is not null)
    or actor_kind in ('SYSTEM','INTEGRATION'))
);
comment on table ord.order_event is '[FR-ORD-015, FR-ORD-004, FR-ORD-013, FR-QR-017, FR-DIN-004, BR-ORD-022] Append-only timeline of orders and dining sessions: every command (created, submitted, accepted/rejected, items added/edited/voided/transferred, fired, served, state changes, notes, discounts, escalation steps, session transfer/combine/close, references from BIL/PAY events) with actor, approver, device, channel, client time (occurred_at), server time (created_at), offline flag and reason. Never updated or deleted (core.forbid_update_delete); sensitive actions are also written to aud.';
comment on column ord.order_event.event_type is 'Timeline entry type, using the domain event name where one exists (ordering.order.accepted, ordering.item.voided, ordering.session.transferred) and ordering.<aggregate>.<verb> otherwise (ordering.order.escalated, ordering.order.note_changed, ordering.item.discounted).';
comment on column ord.order_event.command_id is 'Idempotency-Key / offline commandId of the command that caused the entry.';
create index ix_order_event_order on ord.order_event (tenant_id, order_id, created_at) where order_id is not null;
create index ix_order_event_session on ord.order_event (tenant_id, dining_session_id, created_at) where dining_session_id is not null;
create trigger trg_order_event_append_only before update or delete on ord.order_event
  for each row execute function core.forbid_update_delete();
alter table ord.order_event enable row level security;
alter table ord.order_event force row level security;
create policy tenant_isolation on ord.order_event
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Service requests (DIN)
-- ---------------------------------------------------------------------------
create table ord.service_request (
  id                        uuid        not null,
  tenant_id                 uuid        not null,
  branch_id                 uuid        not null,
  dining_session_id         uuid,
  table_id                  uuid        not null,
  request_type              text        not null check (request_type ~ '^[A-Z][A-Z0-9_]{0,31}$'),
  note                      text        check (length(note) <= 100),
  status                    text        not null default 'OPEN' check (status in ('OPEN','ACKNOWLEDGED','RESOLVED','CANCELLED')),
  raised_by_guest_token_id  uuid,
  raised_by_user_id         uuid,
  raised_at                 timestamptz not null,
  assigned_user_id          uuid,
  escalation_level          smallint    not null default 0 check (escalation_level between 0 and 2),
  escalated_at              timestamptz,
  acknowledged_at           timestamptz,
  acknowledged_by_user_id   uuid,
  resolved_at               timestamptz,
  resolved_by_user_id       uuid,
  cancelled_at              timestamptz,
  cancel_source             text        check (cancel_source in ('GUEST','STAFF','SESSION_CLOSED')),
  is_training               boolean     not null default false,
  version                   integer     not null default 1,
  created_at                timestamptz not null default now(),
  updated_at                timestamptz not null default now(),
  constraint pk_service_request primary key (id),
  constraint fk_service_request_session foreign key (tenant_id, branch_id, dining_session_id) references ord.dining_session (tenant_id, branch_id, id),
  constraint fk_service_request_table foreign key (tenant_id, branch_id, table_id) references org.dining_table (tenant_id, branch_id, id),
  constraint fk_service_request_guest foreign key (tenant_id, raised_by_guest_token_id) references ord.session_guest_token (tenant_id, id),
  constraint fk_service_request_raised_by foreign key (tenant_id, raised_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_service_request_assigned foreign key (tenant_id, assigned_user_id) references iam.app_user (tenant_id, id),
  constraint fk_service_request_ack_by foreign key (tenant_id, acknowledged_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_service_request_resolved_by foreign key (tenant_id, resolved_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_service_request_raiser check (num_nonnulls(raised_by_guest_token_id, raised_by_user_id) = 1
                                              or (dining_session_id is null and raised_by_guest_token_id is null and raised_by_user_id is null
                                                  and request_type = 'CALL_WAITER')),
  constraint chk_service_request_ack check (status <> 'ACKNOWLEDGED' or acknowledged_at is not null),
  constraint chk_service_request_resolved check ((status = 'RESOLVED') = (resolved_at is not null)),
  constraint chk_service_request_cancelled check ((status = 'CANCELLED') = (cancelled_at is not null) and (cancelled_at is null or cancel_source is not null))
);
comment on table ord.service_request is '[FR-DIN-008, FR-DIN-009, FR-QR-010, BR-DIN-011, BR-DIN-012, BR-DIN-013] Guest or waiter request (types configurable; defaults CALL_WAITER, WATER, CUTLERY, BILL, OTHER with note ≤ 100). OPEN → ACKNOWLEDGED → RESOLVED, or CANCELLED. Routed to the assigned waiter, then the section, then all floor staff (escalation_level). At most one active (OPEN/ACKNOWLEDGED) request per type per session. Timestamps are immutable once recorded and feed response-time reports (FR-RPT-010). CR-C32: before a session exists (STAFF_OPENS), a guest holding only the table-token cookie may raise CALL_WAITER; such a row has no session and no raiser (one active per table) and is attached to the session when staff open it.';
comment on column ord.service_request.dining_session_id is 'NULL only for a CALL_WAITER raised with the table-token cookie before a session opened (CR-C32); set once when the session opens, never changed after.';
comment on column ord.service_request.request_type is 'Request type code from the branch list (setting); BILL also triggers the bill request (FR-BIL-010).';
create unique index uq_service_request_active_type on ord.service_request (tenant_id, dining_session_id, request_type) where status in ('OPEN','ACKNOWLEDGED');
create unique index uq_service_request_active_presession on ord.service_request (tenant_id, table_id, request_type) where dining_session_id is null and status in ('OPEN','ACKNOWLEDGED');
create index ix_service_request_open on ord.service_request (tenant_id, branch_id, raised_at) where status in ('OPEN','ACKNOWLEDGED');

create or replace function ord.guard_service_request() returns trigger
  language plpgsql
as $$
begin
  if new.tenant_id <> old.tenant_id or new.branch_id <> old.branch_id
     or (old.dining_session_id is not null and new.dining_session_id is distinct from old.dining_session_id)
     or new.request_type <> old.request_type or new.raised_at <> old.raised_at or new.created_at <> old.created_at
     or (old.acknowledged_at is not null and new.acknowledged_at is distinct from old.acknowledged_at)
     or (old.resolved_at is not null and new.resolved_at is distinct from old.resolved_at)
     or (old.cancelled_at is not null and new.cancelled_at is distinct from old.cancelled_at) then
    raise exception 'SERVICE_REQUEST_IMMUTABLE: recorded timestamps never change (BR-DIN-013)' using errcode = 'P0001';
  end if;
  if old.status in ('RESOLVED','CANCELLED') and new.status <> old.status then
    raise exception 'INVALID_TRANSITION: service request % is final', old.status using errcode = 'P0001';
  end if;
  if not ord.allowed_transition('service_request', old.status, new.status) then
    raise exception 'INVALID_TRANSITION: service request % -> %', old.status, new.status using errcode = 'P0001';
  end if;
  new.updated_at := now();
  return new;
end $$;
comment on function ord.guard_service_request() is 'BEFORE UPDATE guard on ord.service_request: recorded timestamps immutable (BR-DIN-013), transitions per state-machines.md (plus ACKNOWLEDGED → CANCELLED on session close). Maintains updated_at.';
create trigger trg_service_request_guard before update on ord.service_request for each row execute function ord.guard_service_request();
alter table ord.service_request enable row level security;
alter table ord.service_request force row level security;
create policy tenant_isolation on ord.service_request
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Order numbering: cloud counters (offline blocks are syn.number_lease) (FR-ORD-016, FR-SYN-006)
-- ---------------------------------------------------------------------------
create table ord.order_number_counter (
  tenant_id         uuid        not null,
  branch_id         uuid        not null,
  business_day_id   uuid        not null,
  sequence_kind     text        not null check (sequence_kind in ('ORDER','TOKEN')),
  next_value        integer     not null check (next_value >= 0),
  updated_at        timestamptz not null default now(),
  constraint pk_order_number_counter primary key (tenant_id, branch_id, business_day_id, sequence_kind),
  constraint fk_order_number_counter_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id)
);
comment on table ord.order_number_counter is '[FR-ORD-016, FR-TKW-002, BR-ORD-023] Cloud display-number sequence per branch, business day and kind (ORDER; TOKEN when ordering.token_sequence is on). Starts at ordering.number_start (default 1) and restarts with each business day. Incremented under a row lock (SELECT … FOR UPDATE) at submission; DRAFTs never take a number. Offline blocks are leased by syn.number_lease (FR-SYN-006); the counter skips any number inside a lease of the same branch and day, so cloud and offline numbers never collide.';
comment on column ord.order_number_counter.business_day_id is 'ref csh.business_day (cross-context, no FK).';
create trigger trg_order_number_counter_touch before update on ord.order_number_counter for each row execute function core.touch_updated_at();
alter table ord.order_number_counter enable row level security;
alter table ord.order_number_counter force row level security;
create policy tenant_isolation on ord.order_number_counter
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
grant usage on schema ord to app_runtime, app_platform, app_readonly;
grant select, insert, update on all tables in schema ord to app_runtime;
revoke update on ord.order_event from app_runtime;                       -- append-only
grant select on all tables in schema ord to app_readonly;
revoke select on ord.session_guest_token from app_readonly;              -- token hashes: runtime only
grant all on all tables in schema ord to app_platform;
grant execute on function ord.resolve_guest_token(bytea) to app_runtime;
