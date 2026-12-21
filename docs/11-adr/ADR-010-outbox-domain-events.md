# ADR-010 — Transactional outbox, domain events, BullMQ on Valkey/Redis

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [ADR index](README.md) · [data-flow](../07-architecture/data-flow.md) · [bounded-contexts](../06-domain-model/bounded-contexts.md)

| Field | Value |
|---|---|
| Status | **Accepted** (Baseline v1.0, 2026-12-21, APR-002) |
| Date | 2026-12-21 |
| Deciders | Tech lead, Backend lead — accepted by the product owner via APR-002; the appointed tech lead re-confirms at Phase 2 kickoff |

## Context
Once an order is committed, several things must happen reliably: kitchen tickets are created and pushed to KDS, waiters are notified, reports update and, later, stock is consumed. If the order commits and the process crashes before publishing, the kitchen never sees the food (violates NFR-REL-001). If we publish before commit, and the commit fails, the kitchen cooks a phantom order. Context boundaries ([ADR-001](ADR-001-modular-monolith.md)) also require side effects to go through events.

## Decision drivers
NFR-REL-001/003 · FR-KIT-001/011 · FR-NTF-001 · FR-RPT-* · NFR-MAINT-002 · NFR-OBS-001.

## Considered options
| Option | Pros | Cons |
|---|---|---|
| **A. Transactional outbox in PostgreSQL + relay → BullMQ queues + idempotent consumers** | Atomic with the business write; at-least-once delivery; no distributed transaction; uses components we already run | Latency of the relay poll or notify; consumers must be idempotent |
| B. Publish directly to a broker after commit | Simple | Lost events on crash between commit and publish |
| C. Kafka / RabbitMQ as event backbone | Powerful streaming, replay | New infrastructure to operate; overkill for R1 volumes (NFR-SCAL-002) |
| D. Logical decoding (CDC, e.g. Debezium) | No outbox writes in code | Operational complexity; events become table-shaped instead of domain-shaped |

## Decision
**A.**

1. **Outbox table** (per DB, partitioned monthly): `id uuidv7, tenant_id, branch_id, aggregate_type, aggregate_id, aggregate_version, event_type, event_version, payload jsonb, occurred_at, recorded_at, correlation_id, causation_id, published_at null`.
2. **Write path:** the domain service writes state changes **and** outbox rows in the **same transaction** (inside `withTenantTx`, [ADR-004](ADR-004-orm-drizzle.md)).
3. **Relay** (worker): `LISTEN/NOTIFY` wake-up plus a polling fallback (e.g. every 500 ms). Selects unpublished rows `FOR UPDATE SKIP LOCKED` in batches, enqueues them to BullMQ topic queues, and sets `published_at`. This is safe with multiple worker replicas.
4. **Ordering:** per-aggregate ordering is preserved by routing events of the same `aggregate_id` to the same BullMQ group or partition key, and by consumers checking `aggregate_version`. There is no global ordering guarantee and none is required.
5. **Consumers are idempotent:** each consumer records `(consumer_name, event_id)` in `processed_events` within its own transaction, and skips duplicates. Delivery is **at-least-once**, the business effect is **exactly-once** (NFR-REL-003).
6. **Retries & DLQ:** exponential back-off, max attempts per consumer, then a dead-letter queue. DLQ depth raises an alert (NFR-OBS-002), and an admin replay tool is provided.
7. **Event contracts:** versioned schemas in `packages/domain/events` (e.g. `ordering.OrderSubmitted.v1`, `ordering.ItemsFired.v1`, `kitchen.TicketItemReady.v1`, `billing.PaymentCaptured.v1`, `cash.ShiftClosed.v1`). Breaking changes need a new version, and both versions are consumed during the transition.
8. **Inbound webhooks** use the mirror pattern: a `webhook_inbox` table with a unique `(provider, provider_event_id)`. The HTTP handler only verifies the signature, stores the payload and returns 2xx. A worker processes it ([ADR-008](ADR-008-uuidv7-idempotency.md)).
9. **Realtime fan-out** to devices is itself an outbox consumer ([ADR-011](ADR-011-realtime-websocket.md)).
10. **Retention:** published outbox rows kept 30 days [Proposed], then dropped by partition.

## Consequences
- **Positive:** no lost or phantom events; context decoupling; one place to trace causality (correlation/causation IDs).
- **Negative:** extra writes; eventual consistency for downstream views, so the UI must handle "ticket appears in < 2 s" rather than instantly.
- **Risks:** relay lag under load (monitor `now() - min(unpublished.recorded_at)`); Valkey/Redis outage stalls fan-out, but the outbox keeps events safely, and they drain on recovery.

## Verification / fitness functions
- **Crash test:** kill the api process right after commit. The kitchen ticket still appears after recovery (NFR-REL-001).
- **Duplicate delivery test:** deliver every event twice. The end state is unchanged.
- **Metric SLOs:** outbox lag p95 < 500 ms and p99 < 2 s in normal operation [Proposed], which supports NFR-PERF-003. DLQ depth is 0 in steady state.
- **Architecture test:** no context calls another context's write methods for side effects that should be events (lint plus review checklist).

## Related
[ADR-001](ADR-001-modular-monolith.md) · [ADR-008](ADR-008-uuidv7-idempotency.md) · [ADR-011](ADR-011-realtime-websocket.md) · [data-flow](../07-architecture/data-flow.md)
