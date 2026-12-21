-- =============================================================================
-- 130_kit.sql — KIT + TKW Kitchen, print jobs and pickup (schema kit)
-- Phase 2 / D-02 · Conventions: ../../design-conventions.md · Doc: ../kit.md
-- Owns: kitchen tickets (one per order × fire event × station), ticket items (with display and
--       routing snapshot, change/void markers), ticket status events (append-only), print jobs
--       (KOT, change KOT, receipts, pre-bills, invoices, tokens, reports; spooled by the edge agent)
--       and pickup tasks (takeaway token handover).
-- The kitchen reacts to ordering events; it never writes ord. Cross-context (soft refs, no FK):
--       ord.order, ord.order_item, ord.dining_session, csh.business_day, bil/csh print sources.
-- Delivery (DLV, R2/R3) is not modelled yet.
-- =============================================================================

create schema if not exists kit;
comment on schema kit is 'KIT + TKW Kitchen & fulfillment: kitchen tickets and items, ticket status events, print jobs and pickup tasks. Channel-agnostic: the kitchen shows channel, table or token only as context. [FR-KIT-001..007, 009..012, 015, FR-TKW-001..006, FR-SYN-005]';

create or replace function kit.allowed_transition(p_machine text, p_from text, p_to text) returns boolean
  language sql immutable parallel safe
as $$
  select p_from = p_to or (p_machine, p_from, p_to) in (
    ('ticket','NEW','IN_PROGRESS'), ('ticket','NEW','DONE'), ('ticket','NEW','CANCELLED'),
    ('ticket','IN_PROGRESS','DONE'), ('ticket','IN_PROGRESS','CANCELLED'),
    ('ticket','DONE','RECALLED'), ('ticket','RECALLED','IN_PROGRESS'),
    ('ticket_item','FIRED','PREPARING'), ('ticket_item','FIRED','READY'), ('ticket_item','FIRED','VOIDED'),
    ('ticket_item','PREPARING','READY'), ('ticket_item','PREPARING','VOIDED'),
    ('ticket_item','READY','PREPARING'), ('ticket_item','READY','SERVED'), ('ticket_item','READY','VOIDED'),
    ('print','QUEUED','SENT'), ('print','QUEUED','CANCELLED'), ('print','QUEUED','FAILED'),
    ('print','SENT','PRINTED'), ('print','SENT','FAILED'), ('print','FAILED','QUEUED'), ('print','FAILED','CANCELLED'),
    ('pickup','PENDING','READY'), ('pickup','READY','PENDING'), ('pickup','READY','COLLECTED'),
    ('pickup','PENDING','COLLECTED'), ('pickup','READY','WRITTEN_OFF'), ('pickup','PENDING','CANCELLED'),
    ('pickup','READY','CANCELLED')
  )
$$;
comment on function kit.allowed_transition(text, text, text) is 'Allowed status transitions of the kit machines: ticket (state-machines.md Kitchen ticket), ticket_item (mirror of the order item preparation states the kitchen owns), print (job spool) and pickup. Database backstop for the service.';

-- ---------------------------------------------------------------------------
-- Kitchen ticket
-- ---------------------------------------------------------------------------
create table kit.kitchen_ticket (
  id                   uuid        not null,
  tenant_id            uuid        not null,
  branch_id            uuid        not null,
  business_day_id      uuid        not null,
  order_id             uuid        not null,
  fire_no              smallint    not null check (fire_no >= 1),
  station_id           uuid        not null,
  station_type_id      uuid        not null,
  dining_session_id    uuid,
  order_no             text        not null,
  pickup_token         text,
  table_label          text,
  channel              core.channel not null,
  fulfillment_type     core.fulfillment_type not null,
  course_code          text,
  guest_count          smallint    check (guest_count between 1 and 99),
  promised_at          timestamptz,
  priority             text        not null default 'NORMAL' check (priority in ('NORMAL','RUSH')),
  status               text        not null default 'NEW' check (status in ('NEW','IN_PROGRESS','DONE','RECALLED','CANCELLED')),
  created_via          text        not null default 'CLOUD' check (created_via in ('CLOUD','EDGE')),
  source_event_id      uuid,
  fired_at             timestamptz not null,
  started_at           timestamptz,
  done_at              timestamptz,
  recalled_at          timestamptz,
  recall_count         smallint    not null default 0 check (recall_count >= 0),
  cancelled_at         timestamptz,
  is_training          boolean     not null default false,
  version              integer     not null default 1,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  constraint pk_kitchen_ticket primary key (id),
  constraint uq_kitchen_ticket_tenant_id unique (tenant_id, id),
  constraint uq_kitchen_ticket_branch_id unique (tenant_id, branch_id, id),
  constraint uq_kitchen_ticket_fire_key unique (tenant_id, order_id, fire_no, station_id),
  constraint fk_kitchen_ticket_station foreign key (tenant_id, branch_id, station_id) references org.station (tenant_id, branch_id, id),
  constraint fk_kitchen_ticket_station_type foreign key (tenant_id, station_type_id) references org.station_type (tenant_id, id),
  constraint chk_kitchen_ticket_done check (status not in ('DONE','RECALLED') or done_at is not null),
  constraint chk_kitchen_ticket_cancelled check ((status = 'CANCELLED') = (cancelled_at is not null)),
  constraint chk_kitchen_ticket_recalled check (status <> 'RECALLED' or recalled_at is not null)
);
comment on table kit.kitchen_ticket is '[FR-KIT-001, FR-KIT-002, FR-KIT-003, FR-KIT-004, FR-KIT-007, FR-KIT-011, FR-KIT-015, BR-KIT-004, BR-KIT-010, BR-KIT-012] One preparation ticket per (order, fire event, station): fire_key unique (tenant, order, fire_no, station), so a duplicate ItemsFired delivery or an offline replay returns the existing ticket. Created by the cloud from ordering.item.fired or by the edge agent while LAN_ONLY (same identity, reconciled on reconnect). NEW → IN_PROGRESS → DONE → RECALLED → IN_PROGRESS, or CANCELLED when all items are voided. Header fields are display snapshots (order number, token, table, channel, fulfillment, course, guest count); table_label is updated on a session transfer (FR-DIN-004). No prices or payment data (BR-KIT-003).';
comment on column kit.kitchen_ticket.order_id is 'ref ord.order (cross-context, no FK).';
comment on column kit.kitchen_ticket.fire_no is 'ord.order_item.fire_no of the fired items: the "round_no" of FR-KIT-011 (fire event within the order, e.g. starters 1, mains 2).';
comment on column kit.kitchen_ticket.business_day_id is 'ref csh.business_day (cross-context, no FK).';
comment on column kit.kitchen_ticket.dining_session_id is 'ref ord.dining_session (cross-context, no FK); used to retitle tickets on a table transfer.';
comment on column kit.kitchen_ticket.source_event_id is 'eventId of the ordering.item.fired event (or offline commandId) that created the ticket; consumers are idempotent on it (FR-KIT-011 AC-3).';
comment on column kit.kitchen_ticket.created_via is 'CLOUD, or EDGE when the edge agent built the ticket during LAN_ONLY operation (FR-KIT-015).';
comment on column kit.kitchen_ticket.recall_count is 'Number of recalls; recalled tickets are reported separately (FR-KIT-014 AC-2).';
create index ix_kitchen_ticket_queue on kit.kitchen_ticket (tenant_id, station_id, priority, fired_at) where status in ('NEW','IN_PROGRESS','RECALLED');
create index ix_kitchen_ticket_recent_done on kit.kitchen_ticket (tenant_id, station_id, done_at) where status = 'DONE';
create index ix_kitchen_ticket_order on kit.kitchen_ticket (tenant_id, order_id);
create index ix_kitchen_ticket_session on kit.kitchen_ticket (tenant_id, dining_session_id) where dining_session_id is not null and status <> 'CANCELLED';

create or replace function kit.guard_kitchen_ticket() returns trigger
  language plpgsql
as $$
begin
  if new.tenant_id <> old.tenant_id or new.branch_id <> old.branch_id or new.order_id <> old.order_id
     or new.fire_no <> old.fire_no or new.station_id <> old.station_id or new.fired_at <> old.fired_at
     or new.business_day_id <> old.business_day_id or new.created_at <> old.created_at then
    raise exception 'TICKET_IMMUTABLE_FIELD: ticket identity (order, fire, station) never changes (BR-KIT-012)' using errcode = 'P0001';
  end if;
  if old.status = 'CANCELLED' and new.status <> old.status then
    raise exception 'INVALID_TRANSITION: a cancelled ticket is final' using errcode = 'P0001';
  end if;
  if not kit.allowed_transition('ticket', old.status, new.status) then
    raise exception 'INVALID_TRANSITION: ticket % -> %', old.status, new.status using errcode = 'P0001';
  end if;
  new.updated_at := now();
  return new;
end $$;
comment on function kit.guard_kitchen_ticket() is 'BEFORE UPDATE guard on kit.kitchen_ticket: identity immutable, transitions per state-machines.md. Maintains updated_at.';
create trigger trg_kitchen_ticket_guard before update on kit.kitchen_ticket for each row execute function kit.guard_kitchen_ticket();
alter table kit.kitchen_ticket enable row level security;
alter table kit.kitchen_ticket force row level security;
create policy tenant_isolation on kit.kitchen_ticket
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table kit.ticket_item (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  ticket_id               uuid        not null,
  order_item_id           uuid        not null,
  component_key           text        not null default '',
  quantity                integer     not null check (quantity between 1 and 999),
  display_snapshot        jsonb       not null check (jsonb_typeof(display_snapshot) = 'object'),
  routing_source          text        not null check (routing_source in ('PRODUCT_OVERRIDE','CATEGORY_OVERRIDE','PRODUCT_DEFAULT','BRANCH_DEFAULT','COMPONENT','FALLBACK_STATION')),
  status                  text        not null default 'FIRED' check (status in ('FIRED','PREPARING','READY','SERVED','VOIDED')),
  is_change               boolean     not null default false,
  change_kind             text        check (change_kind in ('VOID','CHANGE')),
  change_of_ticket_item_id uuid,
  is_remake               boolean     not null default false,
  requires_ack            boolean     not null default false,
  acknowledged_at         timestamptz,
  acknowledged_by_user_id uuid,
  started_at              timestamptz,
  ready_at                timestamptz,
  served_at               timestamptz,
  voided_at               timestamptz,
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  constraint pk_ticket_item primary key (id),
  constraint uq_ticket_item_tenant_id unique (tenant_id, id),
  constraint uq_ticket_item_branch_id unique (tenant_id, branch_id, id),
  constraint fk_ticket_item_ticket foreign key (tenant_id, branch_id, ticket_id) references kit.kitchen_ticket (tenant_id, branch_id, id),
  constraint fk_ticket_item_change_of foreign key (tenant_id, branch_id, change_of_ticket_item_id) references kit.ticket_item (tenant_id, branch_id, id),
  constraint fk_ticket_item_ack_by foreign key (tenant_id, acknowledged_by_user_id) references iam.app_user (tenant_id, id),
  constraint chk_ticket_item_change check (
    (is_change = (change_kind is not null)) and (is_change = (change_of_ticket_item_id is not null))),
  constraint chk_ticket_item_ack check (acknowledged_at is null or requires_ack),
  constraint chk_ticket_item_voided check ((status = 'VOIDED') = (voided_at is not null))
);
comment on table kit.ticket_item is '[FR-KIT-001, FR-KIT-002, FR-KIT-003, FR-KIT-005, FR-ORD-026, BR-KIT-002, BR-KIT-003, BR-KIT-005, BR-KIT-007] One order item (or one component of it) on a ticket, with the display snapshot (kitchen name, variant, modifiers incl. "NO …", note, seat, allergy/allergen flags, course; never prices) and the routing decision taken at fire time. Status FIRED → PREPARING → READY (→ SERVED mirrored from ordering) or VOIDED. A void or modification of a fired item appends a change row (is_change, VOID/CHANGE) that must be acknowledged on the KDS and prints a change KOT; the original row is struck through, never rewritten. Remakes are flagged REMAKE.';
comment on column kit.ticket_item.order_item_id is 'ref ord.order_item (cross-context, no FK).';
comment on column kit.ticket_item.component_key is 'Station-type id of a routed component (cat.product_component_route), or empty for the whole item; one non-change row per (ticket, order item, component).';
comment on column kit.ticket_item.display_snapshot is 'KDS/KOT rendering snapshot: {"name": {"en","bn"}, "variant", "modifiers": [{"name", "qty", "isRemoval"}], "note", "seat", "isAllergy", "allergens": [], "course"}. No prices (BR-KIT-003).';
create unique index uq_ticket_item_line on kit.ticket_item (tenant_id, ticket_id, order_item_id, component_key) where not is_change;
create index ix_ticket_item_order_item on kit.ticket_item (tenant_id, order_item_id);
create index ix_ticket_item_unacked on kit.ticket_item (tenant_id, ticket_id) where requires_ack and acknowledged_at is null;

create or replace function kit.guard_ticket_item() returns trigger
  language plpgsql
as $$
begin
  if new.tenant_id <> old.tenant_id or new.branch_id <> old.branch_id or new.ticket_id <> old.ticket_id
     or new.order_item_id <> old.order_item_id or new.component_key <> old.component_key
     or new.quantity <> old.quantity or new.display_snapshot <> old.display_snapshot
     or new.routing_source <> old.routing_source or new.is_change <> old.is_change
     or new.change_kind is distinct from old.change_kind or new.created_at <> old.created_at then
    raise exception 'TICKET_ITEM_IMMUTABLE: content and routing are snapshotted at fire time; changes are appended as change rows (BR-KIT-002, FR-KIT-005)' using errcode = 'P0001';
  end if;
  if old.status in ('SERVED','VOIDED') and new.status <> old.status then
    raise exception 'INVALID_TRANSITION: ticket item % is final', old.status using errcode = 'P0001';
  end if;
  if not kit.allowed_transition('ticket_item', old.status, new.status) then
    raise exception 'INVALID_TRANSITION: ticket item % -> %', old.status, new.status using errcode = 'P0001';
  end if;
  new.updated_at := now();
  return new;
end $$;
comment on function kit.guard_ticket_item() is 'BEFORE UPDATE guard on kit.ticket_item: snapshot and routing immutable (BR-KIT-002), status transitions per the item preparation machine. Maintains updated_at.';
create trigger trg_ticket_item_guard before update on kit.ticket_item for each row execute function kit.guard_ticket_item();
alter table kit.ticket_item enable row level security;
alter table kit.ticket_item force row level security;
create policy tenant_isolation on kit.ticket_item
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

create table kit.ticket_event (
  id                 uuid        not null,
  tenant_id          uuid        not null,
  branch_id          uuid        not null,
  ticket_id          uuid        not null,
  ticket_item_id     uuid,
  event_type         text        not null check (event_type ~ '^[a-z_]+\.[a-z_]+\.[a-z_]+$'),
  from_status        text,
  to_status          text,
  actor_user_id      uuid,
  device_id          uuid,
  command_id         uuid,
  is_offline         boolean     not null default false,
  occurred_at        timestamptz not null,
  is_training        boolean     not null default false,
  created_at         timestamptz not null default now(),
  constraint pk_ticket_event primary key (id),
  constraint fk_ticket_event_ticket foreign key (tenant_id, branch_id, ticket_id) references kit.kitchen_ticket (tenant_id, branch_id, id),
  constraint fk_ticket_event_item foreign key (tenant_id, branch_id, ticket_item_id) references kit.ticket_item (tenant_id, branch_id, id),
  constraint fk_ticket_event_actor foreign key (tenant_id, actor_user_id) references iam.app_user (tenant_id, id),
  constraint fk_ticket_event_device foreign key (tenant_id, branch_id, device_id) references org.device (tenant_id, branch_id, id)
);
comment on table kit.ticket_event is '[FR-KIT-003, FR-KIT-004, FR-KIT-005, FR-KIT-014, BR-KIT-005] Append-only history of ticket and ticket-item status changes, bumps, recalls, priority changes, change acknowledgements and reprint requests, with actor, device, device time (occurred_at) and offline flag. Idempotent bumps write no event (BR-KIT-005). Feeds prep-time and late-ticket metrics (FR-KIT-014) and offline/online reconciliation.';
comment on column kit.ticket_event.event_type is 'Kitchen event name: kitchen.ticket.created/started/bumped/recalled/cancelled/prioritized, kitchen.item.started/readied/acknowledged.';
create index ix_ticket_event_ticket on kit.ticket_event (tenant_id, ticket_id, created_at);
create trigger trg_ticket_event_append_only before update or delete on kit.ticket_event
  for each row execute function core.forbid_update_delete();
alter table kit.ticket_event enable row level security;
alter table kit.ticket_event force row level security;
create policy tenant_isolation on kit.ticket_event
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Print jobs (spooled by the edge agent, FR-SYN-005)
-- ---------------------------------------------------------------------------
create table kit.print_job (
  id                      uuid        not null,
  tenant_id               uuid        not null,
  branch_id               uuid        not null,
  business_day_id         uuid,
  printer_id              uuid        not null,
  kind                    text        not null check (kind in ('KOT','CHANGE_KOT','RECEIPT','PRE_BILL','VAT_INVOICE','CREDIT_NOTE','TOKEN','X_REPORT','Z_REPORT','TEST','DRAWER_KICK')),
  source_type             text        not null check (source_type in ('KITCHEN_TICKET','TICKET_ITEM','CHECK','INVOICE','CREDIT_NOTE','PAYMENT','SHIFT','PICKUP_TASK','PRINTER')),
  source_id               uuid        not null,
  source_version          integer     not null default 1 check (source_version >= 1),
  dedupe_key              text        not null,
  is_reprint              boolean     not null default false,
  reprint_no              smallint    not null default 0 check (reprint_no >= 0),
  reprint_of_job_id       uuid,
  template_id             uuid,
  template_version        integer     check (template_version >= 1),
  language                text        not null default 'en' check (language in ('en','bn')),
  payload                 jsonb       not null check (jsonb_typeof(payload) = 'object'),
  status                  text        not null default 'QUEUED' check (status in ('QUEUED','SENT','PRINTED','FAILED','CANCELLED')),
  attempts                smallint    not null default 0 check (attempts >= 0),
  last_error              text,
  last_attempt_at         timestamptz,
  printed_at              timestamptz,
  cancelled_at            timestamptz,
  cancelled_by_user_id    uuid,
  spooled_by_agent_id     uuid,
  requested_by_user_id    uuid,
  requested_by_device_id  uuid,
  is_training             boolean     not null default false,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  constraint pk_print_job primary key (id),
  constraint uq_print_job_tenant_id unique (tenant_id, id),
  constraint uq_print_job_branch_id unique (tenant_id, branch_id, id),
  constraint uq_print_job_dedupe unique (tenant_id, dedupe_key),
  constraint fk_print_job_printer foreign key (tenant_id, branch_id, printer_id) references org.printer (tenant_id, branch_id, id),
  constraint fk_print_job_reprint_of foreign key (tenant_id, branch_id, reprint_of_job_id) references kit.print_job (tenant_id, branch_id, id),
  constraint fk_print_job_cancelled_by foreign key (tenant_id, cancelled_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_print_job_agent foreign key (tenant_id, spooled_by_agent_id) references org.edge_agent (tenant_id, id),
  constraint fk_print_job_requested_by foreign key (tenant_id, requested_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_print_job_requested_device foreign key (tenant_id, branch_id, requested_by_device_id) references org.device (tenant_id, branch_id, id),
  constraint chk_print_job_reprint check (
    (is_reprint = (reprint_of_job_id is not null)) and (is_reprint = (reprint_no > 0)) and (not is_reprint or requested_by_user_id is not null)),
  constraint chk_print_job_printed check ((status = 'PRINTED') = (printed_at is not null)),
  constraint chk_print_job_cancelled check ((status = 'CANCELLED') = (cancelled_at is not null))
);
comment on table kit.print_job is '[FR-KIT-006, FR-SYN-005, FR-POS-007, FR-BIL-004, FR-CFG-009, BR-KIT-008, BR-KIT-009, Q-201] Spooled print document for an ESC/POS printer of the branch: KOT, change KOT, receipt, pre-bill, VAT invoice, credit note, token, X/Z report, test page. The dedupe_key is deterministic (kind:source_id:source_version[:reprint n]), so automatic retries never print twice; a manual reprint is a new job labelled REPRINT, linked to the original and audited. The edge agent pulls QUEUED jobs, renders Bangla as raster images (org.printer.bangla_render_mode) and reports SENT/PRINTED/FAILED; failed jobs retry until printed or cancelled. Training jobs print with a TRAINING watermark. Legal copy numbering of pre-bills, invoices, credit notes and payment slips is bil.receipt_print_log (copy_no); this table is the technical spool.';
comment on column kit.print_job.source_id is 'Printed object: kit.kitchen_ticket / ticket_item, or (cross-context, no FK) bil check/invoice/credit note, pay payment, csh shift, kit.pickup_task, org.printer (test).';
comment on column kit.print_job.payload is 'Rendered document model (lines, totals, QR codes) produced from the CFG template; contains no secrets and only the minimal customer snapshot.';
comment on column kit.print_job.template_id is 'ref cfg.document_template used to render the payload (cross-context, no FK); NULL for TEST pages.';
comment on column kit.print_job.dedupe_key is 'Deterministic job identity (BR-KIT-008), e.g. "KOT:<ticket id>:<ticket version>" or "VAT_INVOICE:<invoice id>:1:reprint:2".';
create index ix_print_job_queue on kit.print_job (tenant_id, branch_id, created_at) where status in ('QUEUED','SENT','FAILED');
create index ix_print_job_source on kit.print_job (tenant_id, source_type, source_id);

create or replace function kit.guard_print_job() returns trigger
  language plpgsql
as $$
begin
  if new.tenant_id <> old.tenant_id or new.branch_id <> old.branch_id or new.kind <> old.kind
     or new.source_type <> old.source_type or new.source_id <> old.source_id or new.source_version <> old.source_version
     or new.dedupe_key <> old.dedupe_key or new.payload <> old.payload or new.created_at <> old.created_at then
    raise exception 'PRINT_JOB_IMMUTABLE: the document of a print job never changes; reprint creates a new job' using errcode = 'P0001';
  end if;
  if old.status in ('PRINTED','CANCELLED') and new.status <> old.status then
    raise exception 'INVALID_TRANSITION: print job % is final', old.status using errcode = 'P0001';
  end if;
  if not kit.allowed_transition('print', old.status, new.status) then
    raise exception 'INVALID_TRANSITION: print job % -> %', old.status, new.status using errcode = 'P0001';
  end if;
  new.updated_at := now();
  return new;
end $$;
comment on function kit.guard_print_job() is 'BEFORE UPDATE guard on kit.print_job: document immutable (BR-KIT-008/009), spool transitions only. Maintains updated_at.';
create trigger trg_print_job_guard before update on kit.print_job for each row execute function kit.guard_print_job();
alter table kit.print_job enable row level security;
alter table kit.print_job force row level security;
create policy tenant_isolation on kit.print_job
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Pickup task (TKW)
-- ---------------------------------------------------------------------------
create table kit.pickup_task (
  id                       uuid        not null,
  tenant_id                uuid        not null,
  branch_id                uuid        not null,
  business_day_id          uuid        not null,
  order_id                 uuid        not null,
  order_no                 text        not null,
  pickup_token             text        not null,
  channel                  core.channel not null,
  fulfillment_type         core.fulfillment_type not null check (fulfillment_type in ('TAKEAWAY','SCHEDULED_PICKUP')),
  customer_display_name    text        check (length(customer_display_name) between 1 and 40),
  promised_at              timestamptz,
  packing_note             text        check (length(packing_note) <= 300),
  status                   text        not null default 'PENDING' check (status in ('PENDING','READY','COLLECTED','WRITTEN_OFF','CANCELLED')),
  ready_at                 timestamptz,
  collected_at             timestamptz,
  collected_by_user_id     uuid,
  collected_device_id      uuid,
  verification_method      text        check (verification_method in ('TOKEN','PHONE','ORDER_NO','NAME')),
  is_early_handover        boolean     not null default false,
  early_handover_reason_code text,
  written_off_at           timestamptz,
  written_off_approval_id  uuid,
  is_training              boolean     not null default false,
  version                  integer     not null default 1,
  created_at               timestamptz not null default now(),
  updated_at               timestamptz not null default now(),
  constraint pk_pickup_task primary key (id),
  constraint uq_pickup_task_tenant_id unique (tenant_id, id),
  constraint uq_pickup_task_order unique (tenant_id, order_id),
  constraint fk_pickup_task_branch foreign key (tenant_id, branch_id) references org.branch (tenant_id, id),
  constraint fk_pickup_task_collected_by foreign key (tenant_id, collected_by_user_id) references iam.app_user (tenant_id, id),
  constraint fk_pickup_task_device foreign key (tenant_id, branch_id, collected_device_id) references org.device (tenant_id, branch_id, id),
  constraint fk_pickup_task_write_off_approval foreign key (tenant_id, written_off_approval_id) references iam.approval (tenant_id, id),
  constraint chk_pickup_task_collected check (
    (status = 'COLLECTED') = (collected_at is not null)
    and (collected_at is null or (collected_by_user_id is not null and verification_method is not null))),
  constraint chk_pickup_task_early check (not is_early_handover or early_handover_reason_code is not null),
  constraint chk_pickup_task_written_off check ((status = 'WRITTEN_OFF') = (written_off_at is not null) and (written_off_at is null or written_off_approval_id is not null))
);
comment on table kit.pickup_task is '[FR-TKW-001, FR-TKW-002, FR-TKW-003, FR-TKW-006, FR-TKW-007, FR-KIT-013, BR-TKW-002, BR-TKW-003, BR-TKW-005] Handover of a takeaway / scheduled-pickup order: token, optional first name (customer display shows only token and first name, BR-KIT-014), promised time, packing note, ready and collection facts. COLLECTED is set once (a second collect is rejected showing who and when); early handover before READY needs confirmation, a reason and is audited; WRITTEN_OFF (R2) needs a manager approval. The order''s fulfillment status (ord) remains the source of truth; collection emits kitchen.pickup.collected, which ordering applies.';
comment on column kit.pickup_task.order_id is 'ref ord.order (cross-context, no FK); one task per order.';
comment on column kit.pickup_task.business_day_id is 'ref csh.business_day (cross-context, no FK).';
comment on column kit.pickup_task.pickup_token is 'Snapshot of ord.order.pickup_token (unique per branch per business day, BR-TKW-002).';
create unique index uq_pickup_task_token on kit.pickup_task (tenant_id, branch_id, business_day_id, pickup_token);
create index ix_pickup_task_queue on kit.pickup_task (tenant_id, branch_id, status, promised_at) where status in ('PENDING','READY');

create or replace function kit.guard_pickup_task() returns trigger
  language plpgsql
as $$
begin
  if new.tenant_id <> old.tenant_id or new.branch_id <> old.branch_id or new.order_id <> old.order_id
     or new.pickup_token <> old.pickup_token or new.business_day_id <> old.business_day_id or new.created_at <> old.created_at then
    raise exception 'PICKUP_IMMUTABLE_FIELD: order, token and business day never change' using errcode = 'P0001';
  end if;
  if old.status in ('COLLECTED','WRITTEN_OFF','CANCELLED') and (new.status <> old.status
       or new.collected_at is distinct from old.collected_at or new.collected_by_user_id is distinct from old.collected_by_user_id) then
    raise exception 'ALREADY_COLLECTED: pickup task is % (BR-TKW-003)', old.status using errcode = 'P0001';
  end if;
  if not kit.allowed_transition('pickup', old.status, new.status) then
    raise exception 'INVALID_TRANSITION: pickup % -> %', old.status, new.status using errcode = 'P0001';
  end if;
  new.updated_at := now();
  return new;
end $$;
comment on function kit.guard_pickup_task() is 'BEFORE UPDATE guard on kit.pickup_task: identity immutable; COLLECTED/WRITTEN_OFF/CANCELLED final (BR-TKW-003); transitions per the pickup machine. Maintains updated_at.';
create trigger trg_pickup_task_guard before update on kit.pickup_task for each row execute function kit.guard_pickup_task();
alter table kit.pickup_task enable row level security;
alter table kit.pickup_task force row level security;
create policy tenant_isolation on kit.pickup_task
  using (tenant_id = core.current_tenant()) with check (tenant_id = core.current_tenant());

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
grant usage on schema kit to app_runtime, app_platform, app_readonly;
grant select, insert, update on all tables in schema kit to app_runtime;
revoke update on kit.ticket_event from app_runtime;                      -- append-only
grant select on all tables in schema kit to app_readonly;
grant all on all tables in schema kit to app_platform;
