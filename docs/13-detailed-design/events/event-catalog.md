# Event Catalog (D-04)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · Rules: [design-conventions §3](../design-conventions.md) · Envelope: [envelope.schema.json](envelope.schema.json) · Transport: [ADR-010 outbox](../../11-adr/ADR-010-outbox-domain-events.md), [realtime](../../07-architecture/realtime.md) · The index in §5 is **generated** from [schemas/](schemas/) by `tools/doc-qa/validate-schemas.mjs`

## 1. How events flow

1. A command changes state and writes its event(s) to `core.outbox_event` **in the same transaction**. If the transaction rolls back, there is no event.
2. The worker relay (`app_platform`) publishes pending rows to BullMQ queues, one per consumer. It also pushes to the Socket.IO rooms listed for the event.
3. Each consumer records `(consumer, eventId)` in `core.consumer_inbox` (`rpt.processed_event` for projections) in the same transaction as its effect. A redelivered event is skipped. Delivery is **at least once**, and the effects happen **exactly once**.
4. After the retries are exhausted, the event goes to `core.outbox_dead_letter`. Platform operators can view and replay it (FR-PLT-010, CAND-10).
5. In LAN mode the edge agent produces the same envelopes for the events it owns (kitchen tickets, print jobs, order status in the branch) and uploads them on reconnect ([offline-sync-protocol](../sync/offline-sync-protocol.md)).

## 2. Rules

| Topic | Rule |
|---|---|
| Name | `<context>.<aggregate>.<pastTense>`, lower snake_case segments. Context prefixes: `platform`, `org`, `iam`, `config`, `catalog`, `pricing`, `ordering`, `dining`, `kitchen`, `fulfillment`, `billing`, `payments`, `cash`, `customers`, `notifications`, `audit`, `integrations`, `sync`, `reporting` |
| File | `schemas/<context>/<name>.v<N>.json`, JSON Schema 2020-12, `allOf` with the envelope, `properties.type.const` = name, `properties.version.const` = N |
| Required extensions | `x-fr-ids`, `x-producer` (module), `x-consumers` (≥ 1, from §3), `x-aggregate` (aggregate type; the ordering key), `x-realtime-rooms` (from §4, or `["none"]`). Optional: `x-release` (default R1), `x-replaces` (baseline name it renames) |
| Examples | ≥ 1 complete envelope in `examples`; every example is validated |
| Ordering | Per aggregate only: `aggregate.version` increases by 1 per change. A consumer that sees a gap refetches the aggregate (ADR-011). No order is promised across aggregates. |
| Versioning | Additive fields keep the version. Removing, renaming or changing the meaning of a field creates `v(N+1)`; producers publish both for one deprecation window (two device-app releases, NFR-UPG-002). |
| Content | IDs, the new state and what consumers need (snapshot-style for kitchen and receipts). Money uses `{amount, currency}`. **No secrets**, and no PII beyond the minimal customer snapshot. Guest-room events exclude staff names, internal notes and costs. |
| Training | Events from TRAINING branches carry `payload.isTraining: true`; reporting and integrations drop them. |

## 3. Consumers

| Consumer | What it does with events |
|---|---|
| `ordering` | Order and session state reacting to kitchen, billing and payments (e.g. item ready → fulfillment, check paid → session settled) |
| `kitchen` | Creates and updates tickets, routes to stations, spools print jobs |
| `billing` | Keeps checks in step with orders (lines, voids, transfers) |
| `payments` | Reacts to check changes (e.g. reversal on void) |
| `cash` | Shift and business-day totals, cash movements from payments/refunds |
| `reporting` | `rpt` projections |
| `notifications` | Staff notifications and escalations |
| `audit` | Audit entries for events that are themselves audit-relevant (most audit rows are written by the command, not by events) |
| `sync` | Device and edge-agent fan-out, sync cursors, conflict cases |
| `realtime` | Pushes the envelope to the Socket.IO rooms in `x-realtime-rooms` |
| `integrations` | Outbound webhooks and fiscal device (R2+) |
| `platform` | Usage counters and entitlements |
| `catalog` | Resets sold-out state at business-day close (FR-CAT-010) |
| `customers` | Customer history and consent bookkeeping from orders and payments |
| `config` | Re-checks dependencies and caps settings when entitlements change |
| `iam` | Ends sessions on device revocation or tenant suspension |

## 4. Realtime rooms
Codes used in `x-realtime-rooms`; the full room names are in [realtime §2.1](../../07-architecture/realtime.md).

| Code | Room | Members |
|---|---|---|
| `t` | `t:{tenant}` | Tenant admin sessions |
| `t:b` | `t:{tenant}:b:{branch}` | All staff devices and branch admin views |
| `t:b:st` | `t:{tenant}:b:{branch}:st:{station}` | KDS / expo of the station |
| `t:b:tbl` | `t:{tenant}:b:{branch}:tbl:{table}` | Waiters of the table, floor views |
| `t:b:sess` | `t:{tenant}:b:{branch}:sess:{session}` | QR guests of the session + assigned waiter (guest-safe payload) |
| `t:b:display` | `t:{tenant}:b:{branch}:display` | Order-ready display (R2) |
| `t:b:user` | `t:{tenant}:b:{branch}:user:{user}` | One staff user's sockets |
| `t:ord` | `t:{tenant}:ord:{orderId}` | Online customer tracking (R2) |
| `none` | — | Not pushed; queue consumers only |

## 5. Event index

<!-- BEGIN GENERATED: event-index -->
Events: **156** (18 contexts).

| Event | v | Producer | Consumers | Aggregate (ordering key) | Realtime rooms | Release | FRs | Summary |
|---|---|---|---|---|---|---|---|---|
| [`audit.export.completed`](schemas/audit/audit.export.completed.v1.json) | 1 | audit | notifications | audit_export | `none` | R1 | FR-AUD-002, FR-AUD-005 | Audit export finished |
| [`audit.partition.default_not_empty`](schemas/audit/audit.partition.default_not_empty.v1.json) | 1 | audit | platform | audit_partition | `none` | R1 | FR-AUD-005, FR-AUD-001 | Audit default partition has rows |
| [`audit.reason_code.changed`](schemas/audit/audit.reason_code.changed.v1.json) | 1 | audit | sync | reason_code | `none` | R1 | FR-AUD-003, FR-PRC-008 | Reason code changed |
| [`billing.check.merged`](schemas/billing/billing.check.merged.v1.json) | 1 | billing | ordering, reporting, sync, realtime | check | `t:b` `t:b:tbl` | R1 | FR-BIL-003 | Checks merged |
| [`billing.check.opened`](schemas/billing/billing.check.opened.v1.json) | 1 | billing | ordering, reporting, sync, realtime | check | `t:b` `t:b:tbl` | R1 | FR-BIL-001 | Check opened |
| [`billing.check.paid`](schemas/billing/billing.check.paid.v1.json) | 1 | billing | ordering, reporting, sync, realtime, kitchen, payments | check | `t:b` `t:b:tbl` `t:b:sess` | R1 | FR-BIL-012, FR-BIL-005 | Check paid |
| [`billing.check.partially_paid`](schemas/billing/billing.check.partially_paid.v1.json) | 1 | billing | ordering, reporting, sync, realtime, notifications | check | `t:b` `t:b:tbl` `t:b:sess` | R1 | FR-BIL-012, FR-PAY-005 | Check partially paid |
| [`billing.check.split`](schemas/billing/billing.check.split.v1.json) | 1 | billing | ordering, reporting, sync, realtime | check | `t:b` `t:b:tbl` | R1 | FR-BIL-002 | Check split |
| [`billing.check.updated`](schemas/billing/billing.check.updated.v1.json) | 1 | billing | ordering, reporting, sync, realtime | check | `t:b` `t:b:tbl` | R1 | FR-BIL-001, FR-BIL-010, FR-POS-005, FR-PRC-005 | Check updated |
| [`billing.check.voided`](schemas/billing/billing.check.voided.v1.json) | 1 | billing | ordering, reporting, sync, realtime, audit | check | `t:b` `t:b:tbl` | R1 | FR-BIL-001, FR-BIL-003, FR-RPT-005 | Check voided |
| [`billing.check.written_off`](schemas/billing/billing.check.written_off.v1.json) | 1 | billing | ordering, reporting, sync, realtime, audit, notifications | check | `t:b` `t:b:tbl` | R1 | FR-BIL-012, FR-DIN-007, FR-PAY-005, FR-RPT-005 | Check balance written off |
| [`billing.credit_note.issued`](schemas/billing/billing.credit_note.issued.v1.json) | 1 | billing | reporting, integrations, sync | credit_note | `none` | R1 | FR-BIL-006, FR-BIL-008, FR-RPT-005, FR-RPT-006 | Credit note issued |
| [`billing.invoice_number.exception_raised`](schemas/billing/billing.invoice_number.exception_raised.v1.json) | 1 | billing | notifications, sync, audit, realtime | invoice_number_exception | `t:b` | R1 | FR-BIL-005 | Invoice-number exception raised |
| [`billing.invoice_number.exception_resolved`](schemas/billing/billing.invoice_number.exception_resolved.v1.json) | 1 | billing | notifications, sync, realtime | invoice_number_exception | `t:b` | R1 | FR-BIL-005 | Invoice-number exception resolved |
| [`billing.invoice.issued`](schemas/billing/billing.invoice.issued.v1.json) | 1 | billing | reporting, sync, integrations | invoice | `none` | R1 | FR-BIL-005, FR-BIL-008, FR-RPT-001, FR-RPT-002, FR-RPT-003, FR-RPT-006 | Invoice issued |
| [`billing.receipt.printed`](schemas/billing/billing.receipt.printed.v1.json) | 1 | billing | audit, reporting | check | `none` | R1 | FR-BIL-009, FR-BIL-004 | Receipt reprinted |
| [`cash.business_day.close_aborted`](schemas/cash/cash.business_day.close_aborted.v1.json) | 1 | cash | realtime, notifications | business_day | `t:b` | R1 | FR-CSH-008 | Business day close aborted |
| [`cash.business_day.closed`](schemas/cash/cash.business_day.closed.v1.json) | 1 | cash | reporting, ordering, sync, notifications, realtime, catalog | business_day | `t:b` | R1 | FR-CSH-008, FR-RPT-001 | Business day closed |
| [`cash.business_day.closing`](schemas/cash/cash.business_day.closing.v1.json) | 1 | cash | notifications, realtime | business_day | `t:b` | R1 | FR-CSH-008 | Business day close started |
| [`cash.business_day.opened`](schemas/cash/cash.business_day.opened.v1.json) | 1 | cash | ordering, reporting, sync, realtime | business_day | `t:b` | R1 | FR-CSH-008, FR-CSH-002 | Business day opened |
| [`cash.movement.recorded`](schemas/cash/cash.movement.recorded.v1.json) | 1 | cash | reporting, audit, sync | shift | `none` | R1 | FR-CSH-003, FR-CSH-004, FR-RPT-005, FR-RPT-007 | Cash movement recorded |
| [`cash.register.bound`](schemas/cash/cash.register.bound.v1.json) | 1 | cash | sync, audit, realtime | register | `t:b` | R1 | FR-CSH-001 | Register bound to a device |
| [`cash.register.unbound`](schemas/cash/cash.register.unbound.v1.json) | 1 | cash | sync, audit, realtime | register | `t:b` | R1 | FR-CSH-001 | Register unbound from its device |
| [`cash.shift.close_cancelled`](schemas/cash/cash.shift.close_cancelled.v1.json) | 1 | cash | realtime, sync | shift | `t:b` | R1 | FR-CSH-005 | Shift close cancelled |
| [`cash.shift.closed`](schemas/cash/cash.shift.closed.v1.json) | 1 | cash | reporting, notifications, sync, realtime | shift | `t:b` | R1 | FR-CSH-005, FR-CSH-006, FR-CSH-007, FR-RPT-007 | Shift closed |
| [`cash.shift.closing`](schemas/cash/cash.shift.closing.v1.json) | 1 | cash | realtime, sync | shift | `t:b` | R1 | FR-CSH-005 | Shift close started |
| [`cash.shift.opened`](schemas/cash/cash.shift.opened.v1.json) | 1 | cash | reporting, sync, realtime | shift | `t:b` | R1 | FR-CSH-002 | Shift opened |
| [`cash.shift.variance_approved`](schemas/cash/cash.shift.variance_approved.v1.json) | 1 | cash | reporting, notifications, realtime | shift | `t:b` | R1 | FR-CSH-005, FR-RPT-007 | Shift variance approved |
| [`catalog.availability.changed`](schemas/catalog/catalog.availability.changed.v1.json) | 1 | catalog | realtime, sync, ordering, reporting | sold_out_state | `t:b` `t:b:sess` | R1 | FR-CAT-010 | Sold-out state changed |
| [`catalog.publication.failed`](schemas/catalog/catalog.publication.failed.v1.json) | 1 | catalog | notifications, realtime | catalog_publication | `t` | R1 | FR-CAT-012 | Catalog publication failed validation |
| [`catalog.version.published`](schemas/catalog/catalog.version.published.v1.json) | 1 | catalog | sync, realtime, kitchen, ordering, reporting | catalog_version | `t` `t:b` | R1 | FR-CAT-012, FR-CAT-001, FR-CAT-009, FR-KIT-001 | Catalog version published to a branch |
| [`config.document_template.changed`](schemas/config/config.document_template.changed.v1.json) | 1 | config | sync, kitchen | document_template | `none` | R1 | FR-CFG-009 | Document template changed |
| [`config.enablement.disabled`](schemas/config/config.enablement.disabled.v1.json) | 1 | config | ordering, sync, realtime, reporting | drain_operation | `t:b` | R1 | FR-CFG-014, FR-CFG-004, FR-CFG-005 | Channel/module disabled |
| [`config.enablement.draining`](schemas/config/config.enablement.draining.v1.json) | 1 | config | ordering, sync, realtime, notifications | drain_operation | `t:b` | R1 | FR-CFG-014, FR-CFG-004, FR-CFG-005 | Channel/module draining |
| [`config.enablement.enabled`](schemas/config/config.enablement.enabled.v1.json) | 1 | config | ordering, sync, realtime | branch_enablement | `t:b` | R1 | FR-CFG-004, FR-CFG-005, FR-CFG-006 | Channel/module enabled |
| [`config.settings.changed`](schemas/config/config.settings.changed.v1.json) | 1 | config | sync, realtime, ordering, kitchen, billing | config_version | `t` `t:b` | R1 | FR-CFG-001, FR-CFG-002, FR-CFG-007 | Settings changed |
| [`config.template.applied`](schemas/config/config.template.applied.v1.json) | 1 | config | notifications, reporting | template_application | `t` | R1 | FR-CFG-010, FR-PLT-012 | Business template applied |
| [`customers.consent.changed`](schemas/customers/customers.consent.changed.v1.json) | 1 | customers | audit, notifications | customer | `none` | R1 | FR-CUS-008 | Consent changed |
| [`customers.data_request.completed`](schemas/customers/customers.data_request.completed.v1.json) | 1 | customers | notifications, audit | data_subject_request | `none` | R1 | FR-CUS-008 | Personal-data request completed |
| [`customers.data_request.received`](schemas/customers/customers.data_request.received.v1.json) | 1 | customers | notifications, audit | data_subject_request | `none` | R1 | FR-CUS-008 | Personal-data request received |
| [`customers.profile.anonymized`](schemas/customers/customers.profile.anonymized.v1.json) | 1 | customers | ordering, notifications, reporting, audit | customer | `none` | R1 | FR-CUS-008 | Customer anonymized |
| [`customers.profile.created`](schemas/customers/customers.profile.created.v1.json) | 1 | customers | reporting | customer | `none` | R1 | FR-CUS-001, FR-POS-008 | Customer profile created |
| [`customers.profile.updated`](schemas/customers/customers.profile.updated.v1.json) | 1 | customers | reporting | customer | `none` | R1 | FR-CUS-001 | Customer profile updated |
| [`dining.guest_token.revoked`](schemas/dining/dining.guest_token.revoked.v1.json) | 1 | ordering | realtime, notifications | dining_session | `t:b` `t:b:sess` | R1 | FR-QR-005, FR-DIN-004 | QR guest access revoked |
| [`dining.service_request.acknowledged`](schemas/dining/dining.service_request.acknowledged.v1.json) | 1 | ordering | notifications, realtime, reporting | service_request | `t:b` `t:b:sess` | R1 | FR-DIN-009 | Service request acknowledged |
| [`dining.service_request.cancelled`](schemas/dining/dining.service_request.cancelled.v1.json) | 1 | ordering | notifications, realtime, reporting | service_request | `t:b` `t:b:sess` | R1 | FR-DIN-009 | Service request cancelled |
| [`dining.service_request.escalated`](schemas/dining/dining.service_request.escalated.v1.json) | 1 | ordering | notifications, realtime | service_request | `t:b` | R1 | FR-DIN-008 | Service request escalated |
| [`dining.service_request.raised`](schemas/dining/dining.service_request.raised.v1.json) | 1 | ordering | notifications, realtime, reporting | service_request | `t:b` `t:b:user` `t:b:sess` | R1 | FR-DIN-008, FR-QR-010, FR-WTR-005, FR-QR-004 | Service request raised |
| [`dining.service_request.resolved`](schemas/dining/dining.service_request.resolved.v1.json) | 1 | ordering | notifications, realtime, reporting | service_request | `t:b` `t:b:sess` | R1 | FR-DIN-009 | Service request resolved |
| [`dining.session.bill_requested`](schemas/dining/dining.session.bill_requested.v1.json) | 1 | ordering | notifications, billing, realtime | dining_session | `t:b` `t:b:tbl` `t:b:sess` | R1 | FR-QR-011, FR-WTR-009, FR-DIN-001 | Bill requested |
| [`dining.session.cancelled`](schemas/dining/dining.session.cancelled.v1.json) | 1 | ordering | realtime, reporting, sync | dining_session | `t:b` `t:b:sess` | R1 | FR-DIN-007 | Session cancelled (no orders) |
| [`dining.session.closed`](schemas/dining/dining.session.closed.v1.json) | 1 | ordering | realtime, reporting, sync | dining_session | `t:b` `t:b:tbl` `t:b:sess` | R1 | FR-DIN-007, FR-QR-005 | Session closed |
| [`dining.session.opened`](schemas/dining/dining.session.opened.v1.json) | 1 | ordering | notifications, realtime, sync, reporting | dining_session | `t:b` `t:b:tbl` | R1 | FR-DIN-002, FR-QR-004, FR-WTR-002 | Dining session opened |
| [`dining.session.reopened`](schemas/dining/dining.session.reopened.v1.json) | 1 | ordering | billing, realtime | dining_session | `t:b` `t:b:sess` | R1 | FR-DIN-003, FR-ORD-006 | Settled session reopened by a new round |
| [`dining.session.settled`](schemas/dining/dining.session.settled.v1.json) | 1 | ordering | realtime, reporting, sync | dining_session | `t:b` `t:b:sess` | R1 | FR-DIN-007 | Session settled (all checks paid) |
| [`dining.session.tables_changed`](schemas/dining/dining.session.tables_changed.v1.json) | 1 | ordering | kitchen, realtime, sync | dining_session | `t:b` `t:b:tbl` | R1 | FR-DIN-005, FR-WTR-008 | Tables combined into or released from a session |
| [`dining.session.transferred`](schemas/dining/dining.session.transferred.v1.json) | 1 | ordering | kitchen, billing, realtime, sync | dining_session | `t:b` `t:b:tbl` `t:b:sess` | R1 | FR-DIN-004, FR-WTR-008 | Session moved to another table |
| [`dining.session.updated`](schemas/dining/dining.session.updated.v1.json) | 1 | ordering | realtime, sync | dining_session | `t:b` `t:b:tbl` | R1 | FR-DIN-002, FR-QR-005 | Session guest count or PIN changed |
| [`dining.session.waiter_reassigned`](schemas/dining/dining.session.waiter_reassigned.v1.json) | 1 | ordering | notifications, realtime, sync | dining_session | `t:b` `t:b:user` | R1 | FR-DIN-006 | Session waiter reassigned |
| [`dining.table.qr_regenerated`](schemas/dining/dining.table.qr_regenerated.v1.json) | 1 | ordering | sync, realtime | dining_table | `t:b:sess` | R1 | FR-QR-001 | Table QR code regenerated |
| [`dining.table.state_changed`](schemas/dining/dining.table.state_changed.v1.json) | 1 | ordering | realtime, sync | dining_table | `t:b` | R1 | FR-DIN-001, FR-DIN-007 | Table display state changed |
| [`fulfillment.pickup.collected`](schemas/fulfillment/fulfillment.pickup.collected.v1.json) | 1 | kitchen | ordering, realtime, sync, reporting, audit | pickup_task | `t:b` | R1 | FR-TKW-006, FR-TKW-008, FR-KIT-015 | Order collected by the customer |
| [`fulfillment.pickup.created`](schemas/fulfillment/fulfillment.pickup.created.v1.json) | 1 | kitchen | realtime, sync | pickup_task | `t:b` | R1 | FR-TKW-001, FR-TKW-002, FR-TKW-003, FR-TKW-004 | Pickup task created |
| [`fulfillment.pickup.readied`](schemas/fulfillment/fulfillment.pickup.readied.v1.json) | 1 | kitchen | notifications, realtime, sync | pickup_task | `t:b` | R1 | FR-TKW-006, FR-KIT-012 | Pickup ready for collection |
| [`iam.approval.recorded`](schemas/iam/iam.approval.recorded.v1.json) | 1 | iam | reporting, notifications, billing, cash | approval | `none` | R1 | FR-IAM-006 | Manager approval recorded |
| [`iam.device_pin.locked_out`](schemas/iam/iam.device_pin.locked_out.v1.json) | 1 | iam | notifications, audit | app_user | `none` | R1 | FR-IAM-002 | User locked on a device after wrong PINs |
| [`iam.role_assignment.changed`](schemas/iam/iam.role_assignment.changed.v1.json) | 1 | iam | sync, realtime | role_assignment | `t` | R1 | FR-IAM-004 | Role assignment granted, changed or revoked |
| [`iam.role.changed`](schemas/iam/iam.role.changed.v1.json) | 1 | iam | sync, realtime | role | `t` | R1 | FR-IAM-003, FR-IAM-005 | Role created, changed or archived |
| [`iam.session.revoked`](schemas/iam/iam.session.revoked.v1.json) | 1 | iam | realtime, sync | app_user | `t` | R1 | FR-IAM-008, FR-IAM-007 | Sessions revoked |
| [`iam.user.changed`](schemas/iam/iam.user.changed.v1.json) | 1 | iam | sync | app_user | `none` | R1 | FR-IAM-013 | Staff user changed |
| [`iam.user.created`](schemas/iam/iam.user.created.v1.json) | 1 | iam | platform, sync | app_user | `none` | R1 | FR-IAM-013, FR-PLT-006 | Staff user created |
| [`iam.user.deactivated`](schemas/iam/iam.user.deactivated.v1.json) | 1 | iam | sync, realtime | app_user | `t` | R1 | FR-IAM-008, FR-IAM-013 | Staff user deactivated |
| [`iam.user.mfa_changed`](schemas/iam/iam.user.mfa_changed.v1.json) | 1 | iam | notifications, audit | app_user | `none` | R1 | FR-IAM-009 | Staff user MFA enrolled, reset or recovery codes changed |
| [`iam.user.pin_changed`](schemas/iam/iam.user.pin_changed.v1.json) | 1 | iam | sync | app_user | `none` | R1 | FR-IAM-002 | PIN changed or reset |
| [`kitchen.item.readied`](schemas/kitchen/kitchen.item.readied.v1.json) | 1 | kitchen | ordering, notifications, realtime, sync, reporting | kitchen_ticket | `t:b:st` `t:b` `t:b:sess` | R1 | FR-KIT-003, FR-KIT-009, FR-KIT-012, FR-KIT-015 | Ticket item ready |
| [`kitchen.item.started`](schemas/kitchen/kitchen.item.started.v1.json) | 1 | kitchen | ordering, realtime, sync, reporting | kitchen_ticket | `t:b:st` `t:b` | R1 | FR-KIT-003, FR-KIT-015 | Ticket item started (preparing) |
| [`kitchen.order.readied`](schemas/kitchen/kitchen.order.readied.v1.json) | 1 | kitchen | ordering, notifications, realtime, sync, reporting | order | `t:b` `t:b:sess` | R1 | FR-KIT-009, FR-KIT-012, FR-TKW-006 | All kitchen items of an order ready |
| [`kitchen.print_job.failed`](schemas/kitchen/kitchen.print_job.failed.v1.json) | 1 | kitchen | notifications, realtime, sync | print_job | `t:b` | R1 | FR-KIT-006 | Print job failed |
| [`kitchen.ticket.bumped`](schemas/kitchen/kitchen.ticket.bumped.v1.json) | 1 | kitchen | ordering, realtime, sync, reporting | kitchen_ticket | `t:b:st` `t:b` | R1 | FR-KIT-003, FR-KIT-015 | Kitchen ticket bumped (done) |
| [`kitchen.ticket.cancelled`](schemas/kitchen/kitchen.ticket.cancelled.v1.json) | 1 | kitchen | realtime, sync, reporting | kitchen_ticket | `t:b:st` `t:b` | R1 | FR-KIT-005 | Kitchen ticket cancelled |
| [`kitchen.ticket.change_acknowledged`](schemas/kitchen/kitchen.ticket.change_acknowledged.v1.json) | 1 | kitchen | realtime, sync, audit | kitchen_ticket | `t:b:st` | R1 | FR-KIT-005 | Kitchen acknowledged a change or void |
| [`kitchen.ticket.changed`](schemas/kitchen/kitchen.ticket.changed.v1.json) | 1 | kitchen | realtime, sync, reporting | kitchen_ticket | `t:b:st` `t:b` | R1 | FR-KIT-005, FR-KIT-015 | Change or void added to a kitchen ticket |
| [`kitchen.ticket.created`](schemas/kitchen/kitchen.ticket.created.v1.json) | 1 | kitchen | realtime, sync, reporting | kitchen_ticket | `t:b:st` `t:b` | R1 | FR-KIT-001, FR-KIT-002, FR-KIT-006, FR-KIT-007, FR-KIT-011, FR-KIT-015 | Kitchen ticket created at a station |
| [`kitchen.ticket.recalled`](schemas/kitchen/kitchen.ticket.recalled.v1.json) | 1 | kitchen | ordering, realtime, sync, reporting | kitchen_ticket | `t:b:st` `t:b` | R1 | FR-KIT-004, FR-KIT-015 | Kitchen ticket recalled |
| [`kitchen.ticket.started`](schemas/kitchen/kitchen.ticket.started.v1.json) | 1 | kitchen | ordering, realtime, sync, reporting | kitchen_ticket | `t:b:st` `t:b` | R1 | FR-KIT-003 | Kitchen ticket started |
| [`notifications.notification.acknowledged`](schemas/notifications/notifications.notification.acknowledged.v1.json) | 1 | notifications | realtime, reporting | notification | `t:b:user` `t:b` | R1 | FR-NTF-001 | Staff notification acknowledged |
| [`notifications.notification.created`](schemas/notifications/notifications.notification.created.v1.json) | 1 | notifications | realtime, sync | notification | `t:b:user` `t:b:st` `t:b` | R1 | FR-NTF-001 | Staff notification created |
| [`notifications.notification.escalated`](schemas/notifications/notifications.notification.escalated.v1.json) | 1 | notifications | realtime, reporting | notification | `t:b:user` `t:b` | R1 | FR-NTF-001 | Staff notification escalated |
| [`ordering.item.added`](schemas/ordering/ordering.item.added.v1.json) | 1 | ordering | billing, realtime, sync | order | `t:b` | R1 | FR-ORD-006, FR-ORD-008 | Lines added to an open order |
| [`ordering.item.comped`](schemas/ordering/ordering.item.comped.v1.json) | 1 | ordering | billing, reporting, realtime | order | `t:b` | R1 | FR-ORD-026 | Item comped (100% discount) |
| [`ordering.item.discounted`](schemas/ordering/ordering.item.discounted.v1.json) | 1 | ordering | billing, reporting, realtime | order | `t:b` | R1 | FR-POS-005, FR-PRC-008 | Manual item discount applied or removed |
| [`ordering.item.fired`](schemas/ordering/ordering.item.fired.v1.json) | 1 | ordering | kitchen, realtime, sync, reporting, billing | order | `t:b` `t:b:sess` | R1 | FR-ORD-007, FR-WTR-004, FR-WTR-011, FR-ORD-026 | Items fired to the kitchen |
| [`ordering.item.held`](schemas/ordering/ordering.item.held.v1.json) | 1 | ordering | realtime, sync | order | `t:b` | R1 | FR-ORD-007, FR-WTR-004 | Items held |
| [`ordering.item.remade`](schemas/ordering/ordering.item.remade.v1.json) | 1 | ordering | billing, reporting, realtime | order | `t:b` | R1 | FR-ORD-026 | Item remade at ৳0 |
| [`ordering.item.removed`](schemas/ordering/ordering.item.removed.v1.json) | 1 | ordering | billing, realtime, sync | order | `t:b` `t:b:sess` | R1 | FR-ORD-008 | Unsent item removed |
| [`ordering.item.served`](schemas/ordering/ordering.item.served.v1.json) | 1 | ordering | kitchen, realtime, reporting | order | `t:b` `t:b:sess` | R1 | FR-WTR-007, FR-ORD-022 | Items served |
| [`ordering.item.transferred`](schemas/ordering/ordering.item.transferred.v1.json) | 1 | ordering | billing, kitchen, reporting, realtime | order | `t:b` | R1 | FR-ORD-013, FR-ORD-021, FR-WTR-008 | Items transferred between orders |
| [`ordering.item.updated`](schemas/ordering/ordering.item.updated.v1.json) | 1 | ordering | billing, kitchen, realtime, sync | order | `t:b` `t:b:sess` | R1 | FR-ORD-008, FR-ORD-011, FR-ORD-012 | Item edited |
| [`ordering.item.voided`](schemas/ordering/ordering.item.voided.v1.json) | 1 | ordering | kitchen, billing, reporting, realtime, sync | order | `t:b` `t:b:sess` | R1 | FR-ORD-009, FR-POS-013 | Item voided |
| [`ordering.order.accepted`](schemas/ordering/ordering.order.accepted.v1.json) | 1 | ordering | notifications, realtime, sync, kitchen | order | `t:b` `t:b:sess` | R1 | FR-ORD-005, FR-WTR-006, FR-QR-008 | Order accepted |
| [`ordering.order.cancelled`](schemas/ordering/ordering.order.cancelled.v1.json) | 1 | ordering | billing, kitchen, reporting, notifications, realtime, sync | order | `t:b` `t:b:sess` | R1 | FR-ORD-010, FR-ORD-014 | Order cancelled |
| [`ordering.order.closed`](schemas/ordering/ordering.order.closed.v1.json) | 1 | ordering | reporting, sync, realtime | order | `t:b` | R1 | FR-ORD-004 | Order closed (fulfilled and paid) |
| [`ordering.order.drafted`](schemas/ordering/ordering.order.drafted.v1.json) | 1 | ordering | sync, realtime | order | `t:b` | R1 | FR-POS-003, FR-ORD-001 | Order parked as DRAFT |
| [`ordering.order.escalated`](schemas/ordering/ordering.order.escalated.v1.json) | 1 | ordering | notifications, realtime | order | `t:b` `t:b:sess` | R1 | FR-QR-017, FR-WTR-005 | Order acceptance escalated |
| [`ordering.order.fulfilled`](schemas/ordering/ordering.order.fulfilled.v1.json) | 1 | ordering | realtime, reporting | order | `t:b` | R1 | FR-ORD-004, FR-ORD-022 | Order fulfilled |
| [`ordering.order.rejected`](schemas/ordering/ordering.order.rejected.v1.json) | 1 | ordering | billing, notifications, reporting, realtime | order | `t:b` `t:b:sess` | R1 | FR-ORD-005, FR-QR-008, FR-WTR-006 | Order rejected |
| [`ordering.order.served`](schemas/ordering/ordering.order.served.v1.json) | 1 | ordering | realtime, reporting | order | `t:b` `t:b:tbl` `t:b:sess` | R1 | FR-ORD-022, FR-WTR-007 | All items of the order served (fulfillment SERVED) |
| [`ordering.order.split`](schemas/ordering/ordering.order.split.v1.json) | 1 | ordering | billing, kitchen, reporting, realtime | order | `t:b` | R1 | FR-ORD-014 | Lines split into a new order |
| [`ordering.order.started`](schemas/ordering/ordering.order.started.v1.json) | 1 | ordering | realtime, reporting | order | `t:b` `t:b:sess` | R1 | FR-ORD-004 | Order in progress (first item fired) |
| [`ordering.order.submitted`](schemas/ordering/ordering.order.submitted.v1.json) | 1 | ordering | billing, notifications, reporting, sync, realtime | order | `t:b` `t:b:tbl` `t:b:sess` | R1 | FR-ORD-001, FR-ORD-005, FR-ORD-006, FR-ORD-016, FR-DIN-003, FR-QR-008, FR-WTR-005 | Order (round) submitted |
| [`ordering.order.updated`](schemas/ordering/ordering.order.updated.v1.json) | 1 | ordering | billing, realtime, sync | order | `t:b` | R1 | FR-ORD-011, FR-POS-008 | Order details changed |
| [`org.branch.changed`](schemas/org/org.branch.changed.v1.json) | 1 | org | sync, realtime, ordering | branch | `t:b` | R1 | FR-ORG-002 | Branch data changed |
| [`org.branch.created`](schemas/org/org.branch.created.v1.json) | 1 | org | platform, reporting, sync | branch | `t` | R1 | FR-ORG-002, FR-PLT-006 | Branch created |
| [`org.branch.returned_to_training`](schemas/org/org.branch.returned_to_training.v1.json) | 1 | org | sync, realtime, reporting | branch | `t:b` | R1 | FR-PLT-016 | Branch returned to training |
| [`org.branch.went_live`](schemas/org/org.branch.went_live.v1.json) | 1 | org | sync, realtime, reporting, notifications | branch | `t:b` | R1 | FR-PLT-016 | Branch went live |
| [`org.brand.changed`](schemas/org/org.brand.changed.v1.json) | 1 | org | sync, realtime | brand | `t` | R1 | FR-ORG-001, FR-CFG-011 | Brand created or changed |
| [`org.channel.closed`](schemas/org/org.channel.closed.v1.json) | 1 | org | ordering, realtime, sync | branch | `t:b` | R1 | FR-ORG-003 | Branch or channel temporarily closed |
| [`org.channel.reopened`](schemas/org/org.channel.reopened.v1.json) | 1 | org | ordering, realtime, sync | branch | `t:b` | R1 | FR-ORG-003 | Temporary closure ended |
| [`org.device.changed`](schemas/org/org.device.changed.v1.json) | 1 | org | sync, realtime | device | `t:b` | R1 | FR-ORG-008 | Device profile changed |
| [`org.device.paired`](schemas/org/org.device.paired.v1.json) | 1 | org | platform, sync, realtime | device | `t:b` | R1 | FR-ORG-007, FR-PLT-006 | Device paired |
| [`org.device.revoked`](schemas/org/org.device.revoked.v1.json) | 1 | org | realtime, sync, notifications, iam, cash | device | `t:b` | R1 | FR-ORG-009 | Device revoked |
| [`org.device.suspended`](schemas/org/org.device.suspended.v1.json) | 1 | org | realtime, sync | device | `t:b` | R1 | FR-ORG-009 | Device suspended |
| [`org.device.went_offline`](schemas/org/org.device.went_offline.v1.json) | 1 | org | notifications, realtime | device | `t:b` | R1 | FR-ORG-009 | Device went offline |
| [`org.floor.changed`](schemas/org/org.floor.changed.v1.json) | 1 | org | sync, realtime | floor | `t:b` | R1 | FR-ORG-004 | Floor or zone changed |
| [`org.printer.changed`](schemas/org/org.printer.changed.v1.json) | 1 | org | kitchen, sync | printer | `none` | R1 | FR-ORG-010, FR-INT-001 | Printer changed |
| [`org.station.changed`](schemas/org/org.station.changed.v1.json) | 1 | org | kitchen, sync, realtime | station | `t:b` | R1 | FR-ORG-006, FR-ORG-008 | Station changed |
| [`org.table.changed`](schemas/org/org.table.changed.v1.json) | 1 | org | sync, realtime, ordering | dining_table | `t:b` | R1 | FR-ORG-005 | Table changed |
| [`payments.payment.captured`](schemas/payments/payments.payment.captured.v1.json) | 1 | payments | billing, cash, reporting, sync, realtime | payment | `t:b` `t:b:tbl` | R1 | FR-PAY-002, FR-PAY-003, FR-PAY-004, FR-PAY-007, FR-PAY-008, FR-RPT-004 | Payment captured |
| [`payments.payment.disputed`](schemas/payments/payments.payment.disputed.v1.json) | 1 | payments | sync, notifications, reporting, realtime | payment | `t:b` | R1 | FR-PAY-003, FR-PAY-007 | Payment disputed |
| [`payments.payment.verified`](schemas/payments/payments.payment.verified.v1.json) | 1 | payments | reporting, realtime | payment | `t:b` | R1 | FR-PAY-003, FR-PAY-007, FR-RPT-004 | Payment verified |
| [`payments.payment.voided`](schemas/payments/payments.payment.voided.v1.json) | 1 | payments | billing, cash, reporting, audit, sync, realtime | payment | `t:b` `t:b:tbl` | R1 | FR-PAY-011, FR-RPT-004, FR-RPT-005 | Payment voided |
| [`payments.refund.approved`](schemas/payments/payments.refund.approved.v1.json) | 1 | payments | notifications, reporting, realtime | refund | `t:b` | R1 | FR-PAY-010, FR-RPT-005 | Refund approved |
| [`payments.refund.completed`](schemas/payments/payments.refund.completed.v1.json) | 1 | payments | cash, reporting, sync, notifications, audit, billing | refund | `none` | R1 | FR-PAY-010, FR-BIL-006, FR-RPT-004, FR-RPT-005 | Refund completed |
| [`payments.refund.rejected`](schemas/payments/payments.refund.rejected.v1.json) | 1 | payments | notifications, reporting | refund | `none` | R1 | FR-PAY-010 | Refund rejected |
| [`payments.refund.requested`](schemas/payments/payments.refund.requested.v1.json) | 1 | payments | notifications, reporting, realtime | refund | `t:b` | R1 | FR-PAY-010 | Refund requested |
| [`platform.entitlements.changed`](schemas/platform/platform.entitlements.changed.v1.json) | 1 | platform | sync, realtime, platform, config | entitlement_snapshot | `t` | R1 | FR-PLT-005, FR-PLT-006, FR-CFG-014 | Effective entitlements changed |
| [`platform.subscription.changed`](schemas/platform/platform.subscription.changed.v1.json) | 1 | platform | platform, notifications | subscription | `t` | R1 | FR-PLT-004, FR-PLT-007 | Subscription changed |
| [`platform.support_access.approved`](schemas/platform/platform.support_access.approved.v1.json) | 1 | platform | notifications, realtime, platform | support_access_grant | `t` | R1 | FR-PLT-011, FR-AUD-006 | Support access approved |
| [`platform.support_access.rejected`](schemas/platform/platform.support_access.rejected.v1.json) | 1 | platform | notifications, platform | support_access_grant | `t` | R1 | FR-PLT-011, FR-AUD-006 | Support access rejected |
| [`platform.support_access.requested`](schemas/platform/platform.support_access.requested.v1.json) | 1 | platform | notifications, realtime | support_access_grant | `t` | R1 | FR-PLT-011, FR-AUD-006 | Support access requested |
| [`platform.support_access.revoked`](schemas/platform/platform.support_access.revoked.v1.json) | 1 | platform | realtime, platform, notifications | support_access_grant | `t` | R1 | FR-PLT-011, FR-AUD-006 | Support access revoked or expired |
| [`platform.tenant.created`](schemas/platform/platform.tenant.created.v1.json) | 1 | platform | platform, reporting, notifications | tenant | `none` | R1 | FR-PLT-001, FR-PLT-012 | Tenant created |
| [`platform.tenant.reactivated`](schemas/platform/platform.tenant.reactivated.v1.json) | 1 | platform | realtime, sync, ordering | tenant | `t` | R1 | FR-PLT-002 | Tenant reactivated |
| [`platform.tenant.suspended`](schemas/platform/platform.tenant.suspended.v1.json) | 1 | platform | realtime, sync, ordering, notifications, iam | tenant | `t` | R1 | FR-PLT-002 | Tenant suspended |
| [`pricing.snapshot.published`](schemas/pricing/pricing.snapshot.published.v1.json) | 1 | pricing | sync, realtime, ordering | pricing_snapshot | `t:b` | R1 | FR-PRC-012, FR-PRC-001, FR-PRC-003, FR-PRC-014 | Pricing snapshot published for a branch |
| [`reporting.export.completed`](schemas/reporting/reporting.export.completed.v1.json) | 1 | reporting | notifications, audit | export_job | `none` | R1 | FR-RPT-013 | Report export completed |
| [`reporting.export.failed`](schemas/reporting/reporting.export.failed.v1.json) | 1 | reporting | notifications | export_job | `none` | R1 | FR-RPT-013 | Report export failed |
| [`sync.agent_update.failed`](schemas/sync/sync.agent_update.failed.v1.json) | 1 | sync | notifications, platform | agent_update | `t` | R1 | FR-SYN-012, BR-SYN-017 | Edge-agent update refused or rolled back |
| [`sync.agent.mode_changed`](schemas/sync/sync.agent.mode_changed.v1.json) | 1 | sync | notifications, platform, realtime | edge_agent | `t:b` | R1 | FR-SYN-002, FR-SYN-004, FR-SYN-011 | Edge agent changed connectivity mode |
| [`sync.command.rejected`](schemas/sync/sync.command.rejected.v1.json) | 1 | sync | notifications, realtime | device_command | `t:b` | R1 | FR-SYN-008, FR-SYN-009, BR-SYN-012 | A replayed command could not be applied |
| [`sync.conflict.raised`](schemas/sync/sync.conflict.raised.v1.json) | 1 | sync | notifications, realtime, cash | conflict_case | `t:b` | R1 | FR-SYN-008, FR-SYN-009, BR-SYN-012, BR-SYN-019, BR-SYN-021 | Offline conflict case raised for manager review |
| [`sync.conflict.resolved`](schemas/sync/sync.conflict.resolved.v1.json) | 1 | sync | notifications, realtime, cash | conflict_case | `t:b` | R1 | FR-SYN-009, BR-SYN-019, FR-AUD-001 | Offline conflict case resolved or acknowledged |
| [`sync.number_lease.allocated`](schemas/sync/sync.number_lease.allocated.v1.json) | 1 | sync | ordering | number_lease | `none` | R1 | FR-SYN-006, FR-ORD-016, BR-SYN-009 | Offline order-number block leased |
| [`sync.offline.extended`](schemas/sync/sync.offline.extended.v1.json) | 1 | sync | notifications, audit, realtime | offline_extension | `t:b` | R1 | FR-SYN-007, BR-SYN-011 | Maximum offline duration extended by a manager |
| [`sync.replay.completed`](schemas/sync/sync.replay.completed.v1.json) | 1 | sync | reporting, notifications, realtime | device | `t:b` | R1 | FR-SYN-008, FR-SYN-002, FR-SYN-011 | Offline backlog of a device or the edge agent fully replayed |
| [`sync.replay.stalled`](schemas/sync/sync.replay.stalled.v1.json) | 1 | sync | notifications, platform, realtime | device | `t:b` | R1 | FR-SYN-008, FR-SYN-011, BR-SYN-005 | Replay of an offline backlog is not progressing |
<!-- END GENERATED: event-index -->

## 6. Renames from the baseline
Baseline documents used some event names that break the rule in §2 (mostly the owning-context prefix). Each schema that renames one sets `x-replaces`; this table is **generated** from those. The baseline prose was corrected by CR-003 (CR-C09 payments, CR-C18 other renames), approved with APR-007.

<!-- BEGIN GENERATED: renames -->
| Baseline name | Catalog name |
|---|---|
| `billing.payment.captured` | `payments.payment.captured` |
| `billing.payment.voided` | `payments.payment.voided` |
| `billing.refund.completed` | `payments.refund.completed` |
| `billing.refund.rejected` | `payments.refund.rejected` |
| `billing.refund.requested` | `payments.refund.requested` |
| `kitchen.item.ready` | `kitchen.item.readied` |
| `kitchen.pickup.collected` | `fulfillment.pickup.collected` |
| `ordering.service_request.acknowledged` | `dining.service_request.acknowledged` |
| `ordering.service_request.cancelled` | `dining.service_request.cancelled` |
| `ordering.service_request.raised` | `dining.service_request.raised` |
| `ordering.service_request.resolved` | `dining.service_request.resolved` |
| `ordering.session.bill_requested` | `dining.session.bill_requested` |
| `ordering.session.cancelled` | `dining.session.cancelled` |
| `ordering.session.closed` | `dining.session.closed` |
| `ordering.session.opened` | `dining.session.opened` |
| `ordering.session.reopened` | `dining.session.reopened` |
| `ordering.session.settled` | `dining.session.settled` |
| `ordering.session.transferred` | `dining.session.transferred` |
| `ordering.table.state_changed` | `dining.table.state_changed` |
| `TenantCreated` | `platform.tenant.created` |
<!-- END GENERATED: renames -->
