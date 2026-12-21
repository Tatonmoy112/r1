# RPT — Reporting read models (schema `rpt`)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · DDL: [sql/250_rpt.sql](sql/250_rpt.sql) · Related: [FR-RPT](../../04-requirements/functional/FR-RPT.md) (metric definitions §1), [FR-CSH-007](../../04-requirements/functional/FR-CSH.md), [data-flow](../../07-architecture/data-flow.md), [ADR-010](../../11-adr/ADR-010-outbox-domain-events.md), [design-conventions](../design-conventions.md)

`rpt` holds the **projections** that R1 reports read. The worker builds them from outbox events.

Reports never join the transactional tables of other contexts (FR-RPT §1 principle). Each projection row is keyed by its business grain and upserted idempotently. Any projection can be rebuilt by replaying events. **Training events are never projected** (FR-PLT-016), so the tables have no training flag.

## 1. ERD

```mermaid
erDiagram
  BUSINESS_DAY ||--o{ SALES_SUMMARY : groups
  BUSINESS_DAY ||--o{ PRODUCT_SALES : groups
  BUSINESS_DAY ||--o{ MODIFIER_SALES : groups
  BUSINESS_DAY ||--o{ PAYMENT_SUMMARY : groups
  BUSINESS_DAY ||--o{ TAX_SUMMARY : groups
  BUSINESS_DAY ||--o{ TAX_DOCUMENT : lists
  BUSINESS_DAY ||--o{ SHIFT_SUMMARY : groups
  BUSINESS_DAY ||--o{ VALUE_REDUCTION_ENTRY : lists
  METRIC_DEFINITION ||--o{ SALES_SUMMARY : "defines columns of"
  PROCESSED_EVENT }o--|| PROJECTION_FRESHNESS : "advances"
```

The diagram shows logical relations only. Every projection has a composite FK to `org.branch` (anchor) and no other FKs, so each one can be emptied and rebuilt on its own (by `app_platform` with DELETE; TRUNCATE is revoked by 990_hardening).

## 2. Tables

| Table | Grain (key) | Feeds | Source events |
|---|---|---|---|
| `rpt.metric_definition` | `code`, `version` | Tooltips and definition links on every report column (FR-RPT-014) | seeded; change control |
| `rpt.processed_event` | `projection`, `event_id` | Idempotency of consumers | — |
| `rpt.projection_freshness` | branch × projection | "As of …" on dashboard tiles, "last synced at" for offline branches (FR-RPT-011) | all; sync heartbeat |
| `rpt.business_day` | `business_day_id` | Day → date mapping, CLOSED = final (BR-RPT-002) | `cash.business_day.*` |
| `rpt.sales_summary` | branch × business day × local hour × channel × fulfillment type | Sales summary by day/hour/branch (FR-RPT-001), by channel (FR-RPT-002), owner dashboard (FR-RPT-011) | `billing.invoice.issued`, `billing.credit_note.issued`, `ordering.item.voided` (post-fire), `ordering.order.cancelled`, `ordering.session.closed` (guests) |
| `rpt.product_sales` | branch × business day × product × variant × channel | Product/category sales (FR-RPT-003) | `billing.invoice.issued` (lines), `ordering.item.voided` |
| `rpt.modifier_sales` | branch × business day × modifier option | Modifier usage (FR-RPT-003) | `billing.invoice.issued` (line modifier snapshots) |
| `rpt.payment_summary` | branch × business day × method × provider | Payments by method, unverified MFS, voids (FR-RPT-004) | `payments.payment.*`, `payments.refund.completed` |
| `rpt.tax_summary` | branch × business day × component × category × rate (+ `tax_period`) | VAT report, Mushak 9.1-ready monthly summary (FR-RPT-006) | `billing.invoice.issued`, `billing.credit_note.issued` |
| `rpt.tax_document` | document | Invoice and Mushak 6.7 listings per register series (FR-RPT-006 AC-2) | same |
| `rpt.shift_summary` | shift | Shift/cashier reports (FR-RPT-007) | `cash.shift.*`, `cash.movement.recorded`, `payments.payment.*` |
| `rpt.value_reduction_entry` | source event | Discounts, voids, refunds, cancellations with actor/approver (FR-RPT-005 AC-1/2) | discount, void, comp, cancel, refund, paid-out and no-sale events |
| `rpt.self_approval_exception` | approval | Daily exceptions report (FR-RPT-005 AC-3, Q-104) | `iam.approval.recorded` (flagged `is_self_approved`) |
| `rpt.export_job` | job | Background CSV/XLSX/PDF exports (FR-RPT-013) | API command |

All tables are tenant-scoped with RLS, except `rpt.metric_definition`, which is **PLATFORM-GLOBAL**: one published, versioned set for every tenant (Q-221).

## 3. Mapping from the conceptual model (FR-RPT §4)

| FR-RPT data touched | Physical |
|---|---|
| SalesFact (per item line) | Aggregated directly into `sales_summary` and `product_sales`. A per-line fact table is not stored in R1: the invoice lines in `bil` are the line-level record, read through the BIL API for drill-down. |
| DiscountFact | `value_reduction_entry` (kind DISCOUNT) + `sales_summary.discounts_minor` |
| PaymentFact, RefundFact | `payment_summary` (+ drill-down via the PAY API), `value_reduction_entry` (REFUND, PAYMENT_VOID) |
| ShiftFact | `shift_summary` |
| TicketFact, SessionFact | R2 (kitchen performance FR-RPT-009, table turnover FR-RPT-010) |
| MetricDefinition | `metric_definition` |
| ExportJob | `export_job` |

## 4. Design notes

- **Metric definitions (Q-221) applied by the projector.**
  - *Gross* = invoice line gross + post-fire voided items. Items voided before firing never enter it.
  - *Net* = gross − discounts − post-fire voids (`chk_sales_summary_net`). It excludes VAT, SD, charges and tips.
  - *Total billed* = Σ invoice totals.
  - *Refunds* = credit notes on the day they are **issued**.
  - *Collected* = captured − voided (`chk_payment_summary_collected`).
- **Revenue day.**
  - Sales are attributed to the `business_day_id` of the **invoice**, i.e. the settlement day. Carried-over orders therefore count when settled (Q-404/Q-221).
  - Post-fire voids and cancellations use the day of the event.
  - The hour is the local hour of the event in the branch time zone.
- **Channel attribution.** This is per item source (`bil.check_line.item_channel`, carried on the invoice line event), so a session with QR and waiter rounds splits correctly (FR-RPT-002).
- **Closed days are final** (BR-RPT-002). A correction after close carries its own (current) business day and a reference to the original, which is visible in `value_reduction_entry` / `tax_document`.
- **Reconciliation checks** (FR-RPT-001 AC-2) run in tests and on demand:
  - Σ `sales_summary.total_billed_minor` = Σ `tax_document` invoice totals;
  - the day's figures = Σ the day's Z reports.
- **Idempotency.** Each projection inserts `(projection, event_id)` into `processed_event` in the same transaction as the upsert. A redelivered event is then a no-op (ADR-011). Out-of-order delivery is safe because every update is additive per grain.
- **Branch scope (BR-RPT-003)** is applied in the API from the user's role scope. RLS is tenant-level (Q-302).
- **Personal data.** Projections hold no customer PII. Staff names are snapshots for display. `tax_document` records only *whether* a buyer BIN was given.

## 5. Service-enforced invariants

| # | Invariant | Rule |
|---|---|---|
| SI-RPT-01 | Events with `is_training = true` are ignored by every projector | FR-PLT-016 |
| SI-RPT-02 | Every projection write and its `processed_event` row commit together | ADR-010, ADR-011 |
| SI-RPT-03 | Figures use snapshot values from events, never current catalog names or prices | BR-RPT-001 |
| SI-RPT-04 | Every report column links to a `metric_definition` version effective on the report date | FR-RPT-014 |
| SI-RPT-05 | Exports exclude personal-data columns unless the requester holds `customers.data.export`; every export is audited | FR-RPT-013 |
| SI-RPT-06 | Users see only branches in their role scope | BR-RPT-003 |
| SI-RPT-07 | Σ sales per day reconciles with Σ Z reports and Σ invoices − credit notes; a mismatch raises an alert | FR-RPT-001 AC-2 |

## 6. Indexes, retention and partitioning

| Table | Indexes beyond PK | Retention | Partitioning |
|---|---|---|---|
| `processed_event` | — | 30 days (purge job) | Candidate for daily partitions (drop) at scale |
| `sales_summary`, `product_sales`, `modifier_sales`, `payment_summary`, `tax_summary` | `ix_sales_summary_day`, `ix_tax_summary_period` | Rebuildable; kept ≥ 6 years in line with the source records | none |
| `tax_document` | `ix_tax_document_series`, `ix_tax_document_period` | ≥ 6 years | none |
| `shift_summary` | `ix_shift_summary_day`, `ix_shift_summary_cashier` | ≥ 6 years | none |
| `value_reduction_entry`, `self_approval_exception` | `ix_value_reduction_entry_day`, `ix_value_reduction_entry_actor`, `ix_self_approval_exception_date` | ≥ 6 years | none |
| `export_job` | `ix_export_job_user` | 90 days; files expire at `expires_at` | none |

## 7. Events (input to D-04)

| Event | When |
|---|---|
| `reporting.export.completed` / `.failed` | Export job finished (notifies the requester, FR-RPT-013 AC-1) |

`rpt` consumes far more than it emits. Each consumed event must be listed with `rpt` in its `x-consumers`. The list is in §2.
