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
_No events yet._
<!-- END GENERATED: event-index -->

## 6. Renames from the baseline
Baseline documents used some event names that break the rule in §2. Each schema that renames one sets `x-replaces`; the baseline prose is corrected through the CR listed here.

| Baseline name | Catalog name | Why | CR |
|---|---|---|---|
| `billing.payment.*`, `billing.refund.*` | `payments.payment.*`, `payments.refund.*` | Owning context is PAY | CR-C09 |
