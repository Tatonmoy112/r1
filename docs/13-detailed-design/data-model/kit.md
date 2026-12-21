# KIT — Kitchen, printing and pickup (schema `kit`)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · DDL: [sql/130_kit.sql](sql/130_kit.sql) · Related: [FR-KIT](../../04-requirements/functional/FR-KIT.md), [FR-TKW](../../04-requirements/functional/FR-TKW.md), [business-rules](../../04-requirements/business-rules.md) (BR-KIT, BR-TKW), [state-machines](../../06-domain-model/state-machines.md), [conceptual-erd §4.5](../../06-domain-model/conceptual-erd.md), [ADR-007](../../11-adr/ADR-007-offline-edge-agent.md), [ord](ord.md), [cat](cat.md), [design-conventions](../design-conventions.md)

`kit` turns fired order items into station work and physical output:
- **kitchen tickets** per order, fire event and station, with their ticket items, including change rows for voids and modifications;
- the append-only ticket history;
- the **print spool** for every ESC/POS document of a branch (KOT, change KOT, receipt, pre-bill, VAT invoice, credit note, token, X/Z report, test page);
- **pickup tasks** for takeaway and scheduled-pickup handover.

**Model decisions.**
- **Ticket identity = (order, fire_no, station).** `uq_kitchen_ticket_fire_key` makes ticket creation idempotent: a duplicate `ordering.item.fired` delivery, or the edge agent creating the same ticket while LAN_ONLY, returns the existing row (BR-KIT-010, ADR-007).
- **No prices in the kitchen (BR-KIT-003).** Tickets and ticket items carry display snapshots only.
- **`kit` is decoupled from `ord` in the database.** `order_id` and `order_item_id` are soft references with no FK, even though both schemas are in this wave. The edge agent creates tickets offline, and kitchen rows must load during reconciliation in any order. Ordering stays the source of truth for item and fulfillment status; `kit` emits events that ordering applies.
- **Fulfillment truth stays in `ord`.** `pickup_task` is the handover work item. `fulfillment.pickup.collected` updates `ord.order.fulfillment_status`.

## 1. ERD

```mermaid
erDiagram
  STATION ||--o{ KITCHEN_TICKET : "works on"
  STATION_TYPE ||--o{ KITCHEN_TICKET : "type of"
  KITCHEN_TICKET ||--|{ TICKET_ITEM : contains
  TICKET_ITEM |o--o{ TICKET_ITEM : "change of"
  KITCHEN_TICKET ||--o{ TICKET_EVENT : history
  TICKET_ITEM |o--o{ TICKET_EVENT : history
  PRINTER ||--o{ PRINT_JOB : prints
  EDGE_AGENT |o--o{ PRINT_JOB : spools
  PRINT_JOB |o--o{ PRINT_JOB : "reprint of"
  BRANCH ||--o{ PICKUP_TASK : hands_over
  APPROVAL |o--o{ PICKUP_TASK : "write-off approval"
```

`KITCHEN_TICKET.order_id`, `TICKET_ITEM.order_item_id`, `PICKUP_TASK.order_id`, `PRINT_JOB.source_id` / `template_id` and every `business_day_id` are soft references with no FK.

## 2. Tables

All 5 tables are tenant-scoped, with RLS ENABLE + FORCE and policy `tenant_isolation`. None is platform-global.

| Table | Key columns | Purpose |
|---|---|---|
| `kit.kitchen_ticket` | (`order_id`, `fire_no`, `station_id`) unique; `station_type_id`; header snapshots (`order_no`, `pickup_token`, `table_label`, `channel`, `fulfillment_type`, `course_code`, `guest_count`, `promised_at`); `priority` (NORMAL/RUSH); `status`; `created_via` (CLOUD/EDGE); `recall_count` | One station ticket per fire event (FR-KIT-001/011) |
| `kit.ticket_item` | `order_item_id`, `component_key`, `quantity`, `display_snapshot`, `routing_source`, `status`, `is_change`, `change_kind` (VOID/CHANGE), `change_of_ticket_item_id`, `is_remake`, `requires_ack`, `acknowledged_at` | One item, or one component of it, on a ticket (FR-KIT-002/005) |
| `kit.ticket_event` | `ticket_id`, `ticket_item_id`, `event_type`, `from/to_status`, `actor_user_id`, `device_id`, `command_id`, `is_offline`, `occurred_at` | **Append-only** history (FR-KIT-014) |
| `kit.print_job` | `printer_id`, `kind`, `source_type`, `source_id`, `source_version`, `dedupe_key` (unique), `is_reprint`, `reprint_no`, `reprint_of_job_id`, `template_id`, `template_version`, `language`, `payload`, `status`, `attempts`, `spooled_by_agent_id` | Print spool (FR-KIT-006, FR-SYN-005) |
| `kit.pickup_task` | `order_id` (unique), `pickup_token` (unique per branch-day), `customer_display_name`, `promised_at`, `status`, `collected_*`, `verification_method`, `is_early_handover`, `written_off_*` | Takeaway handover (FR-TKW-001..007) |

## 3. Mapping from the conceptual model

| Conceptual (§4.5) | Physical | Note |
|---|---|---|
| KITCHEN_TICKET | `kit.kitchen_ticket` | FR-KIT's "round_no" is `fire_no`: the fire event of the order, not the session round (a held course fires later in the same round) |
| TICKET_ITEM | `kit.ticket_item` | Component rows (`component_key`) for split routing; change rows for voids and modifications |
| ROUTING_RULE (result) | `ticket_item.routing_source` + `ord.order_item.routing_snapshot` | Rules live in `cat` |
| (KDS bump history) | `kit.ticket_event` | Append-only |
| PRINT_JOB | `kit.print_job` | Legal copy numbering is `bil.receipt_print_log` (G3); this is the technical spool |
| PICKUP / HANDOVER | `kit.pickup_task` | |
| Kitchen status of an order | not stored | Derived from ticket items (state-machines.md) |

## 4. Design notes

- **State machines.** `kit.allowed_transition(machine, from, to)` covers `ticket`, `ticket_item`, `print` and `pickup`. It is used by the guards `kit.guard_kitchen_ticket()`, `kit.guard_ticket_item()`, `kit.guard_print_job()` and `kit.guard_pickup_task()`.
  - Ticket: NEW → IN_PROGRESS → DONE → RECALLED → IN_PROGRESS; NEW → DONE (single bump); NEW/IN_PROGRESS → CANCELLED when all its items are voided.
  - Ticket item: FIRED → PREPARING → READY → SERVED (mirrored from ordering), or VOIDED.
  - Print job: QUEUED → SENT → PRINTED; QUEUED/SENT → FAILED → QUEUED (retry); QUEUED/FAILED → CANCELLED.
  - Pickup task: PENDING → READY → COLLECTED; READY → PENDING (recall); PENDING → COLLECTED (early handover); READY → WRITTEN_OFF (R2); PENDING/READY → CANCELLED.
- **Change rows (BR-KIT-007).** A void or modification of a fired item never rewrites the original row. A new row is appended with `is_change`, `change_kind` and `change_of_ticket_item_id`; it needs a KDS acknowledgement (`requires_ack`) and prints a CHANGE_KOT. `guard_ticket_item()` freezes the snapshot columns of every row.
- **Idempotent bumps (BR-KIT-005).** Bumping an item that is already in the target status changes nothing and writes no event.
- **Offline (ADR-007).** While LAN_ONLY, the edge agent creates tickets (`created_via = EDGE`) using the same fire key and its own UUIDv7 ids, and spools print jobs (`spooled_by_agent_id`). On reconnect, rows are upserted by `uq_kitchen_ticket_fire_key` and `uq_print_job_dedupe`, and ticket events replay by `command_id`.
- **Print dedupe (BR-KIT-008/009).** `dedupe_key = kind:source_id:source_version[:reprint n]`, so automatic retries never print twice. A manual reprint is a new job with `is_reprint`, `reprint_no` and the requesting user (CHECK), and it is printed with a REPRINT label. Bangla is rendered as a raster image according to `org.printer.bangla_render_mode`. Training jobs carry a TRAINING watermark.
- **Templates.** `template_id` is a soft reference to `cfg.document_template` (G4). That table does not yet have the kinds CREDIT_NOTE and TEST (CR candidate). Until then, those jobs use the built-in default template (`template_id` NULL).
- **Pickup.** COLLECTED is set once: a second collect is rejected, showing who collected and when. An early handover (before READY) needs a reason (CHECK) and is audited. A write-off needs an approval (CHECK). The customer display shows only the token and first name (BR-KIT-014).
- **Deletes.** None: tickets are cancelled, items voided, jobs cancelled. `ticket_event` is append-only, with the forbid trigger and UPDATE revoked from `app_runtime`.
- **RLS.** Every table uses the standard `tenant_isolation` policy. KDS and printer devices run in their device's tenant context; the API limits them to their branch, and to their station for KDS.

## 5. Service-enforced invariants

| # | Invariant | Rule |
|---|---|---|
| SI-KIT-01 | Tickets are created only from `ordering.item.fired` (cloud) or the edge fire path, one per (order, fire_no, station); every fired item lands on at least one ticket | FR-KIT-001, BR-KIT-010 |
| SI-KIT-02 | `ticket_item.order_item_id` and `kitchen_ticket.order_id` exist in `ord` (soft references, checked on reconciliation) | FR-KIT-001 |
| SI-KIT-03 | A ticket is DONE only when all its non-voided items are READY or SERVED; it is CANCELLED only when all are VOIDED | FR-KIT-003 |
| SI-KIT-04 | Ticket-item status changes are mirrored to `ord.order_item.prep_status` through events (PREPARING, READY), and SERVED and VOIDED from ordering back to the ticket | state-machines.md |
| SI-KIT-05 | A change row is acknowledged on the KDS before the ticket can be bumped DONE | BR-KIT-007 |
| SI-KIT-06 | A recall moves a DONE ticket to RECALLED, increments `recall_count`, and makes the order's fulfillment READY → PENDING | FR-KIT-004 |
| SI-KIT-07 | Ticket and ticket-item snapshots contain no prices or payment data | BR-KIT-003 |
| SI-KIT-08 | A reprint requires `kitchen.ticket.reprint` (and an approval for VAT invoices, BIL rule); every reprint is audited | BR-KIT-009, FR-BIL-004 |
| SI-KIT-09 | Failed print jobs retry with backoff until PRINTED or CANCELLED; a failure after N attempts raises `kitchen.print_job.failed` to POS | FR-SYN-005 |
| SI-KIT-10 | A pickup is verified (token, phone, order number or name) before COLLECTED; a second collect is rejected | BR-TKW-002/003 |
| SI-KIT-11 | `kitchen_ticket.table_label` is updated when the session moves tables | FR-DIN-004 |
| SI-KIT-12 | Late-ticket thresholds and prep-time metrics use `ticket_event.occurred_at` (device time) | FR-KIT-014 |

## 6. Indexes, retention and partitioning

| Table | Indexes beyond PK/unique | Retention | Partitioning |
|---|---|---|---|
| `kitchen_ticket` | `ix_kitchen_ticket_queue`, `_recent_done` (partial), `_order`, `_session` (partial) | 2 years (operational; prep-time reports) | none in R1 |
| `ticket_item` | `uq_ticket_item_line` (partial), `ix_ticket_item_order_item`, `_unacked` (partial) | 2 years | none in R1 |
| `ticket_event` | `ix_ticket_event_ticket` | 2 years | none in R1 (append-only, unpartitioned); plan: monthly range on `created_at` when volume requires |
| `print_job` | `ix_print_job_queue` (partial), `ix_print_job_source` | 90 days; `payload` may be nulled-out sooner by a CR. Legal copy facts live in `bil.receipt_print_log` (≥ 6 years). | none |
| `pickup_task` | `uq_pickup_task_token`, `ix_pickup_task_queue` (partial) | 2 years | none |
