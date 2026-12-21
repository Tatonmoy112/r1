# ADR-008 — Client-generated UUIDv7 IDs and idempotency keys on all commands

> Status: Baseline v1.1 · Lifecycle stage: 2 — Document · Related: [ADR index](README.md) · [data-flow](../07-architecture/data-flow.md) · [offline-and-sync](../07-architecture/offline-and-sync.md)

| Field | Value |
|---|---|
| Status | **Accepted** (Baseline v1.0, 2026-12-21, APR-002) |
| Date | 2026-12-21 |
| Deciders | Tech lead, Backend lead — accepted by the product owner via APR-002; the appointed tech lead re-confirms at Phase 2 kickoff |

## Context
Duplicates are the most common restaurant-software failure. Examples: a customer double-taps "Place order", a POS retries after a timeout (the reference api-client retries POSTs on timeout **without** any idempotency key), a gateway callback arrives twice, or an offline outbox is replayed. Offline devices must also create orders, items and payments **before** the server knows about them, so IDs cannot come from a server sequence.

## Decision drivers
FR-ORD-002 · FR-PAY-008 · FR-KIT-011 · FR-SYN-003/008 · NFR-REL-001/002/003.

## Considered options
| Option | Pros | Cons |
|---|---|---|
| **A. Client-generated UUIDv7 entity IDs + per-command idempotency key with stored response replay** | Works offline; natural dedupe; time-ordered IDs keep B-tree locality; retries are safe | Clients must persist keys until acknowledged; needs a key store |
| B. Server sequences + "check for similar order" heuristics | Familiar | Breaks offline; heuristics produce false positives and negatives |
| C. UUIDv4 client IDs, no idempotency store | Simple | Random IDs fragment indexes; a retried *command* (e.g. "add payment") without an entity-level unique key can still double-apply |

## Decision
**A.**

1. **Entity IDs:** every aggregate and child (order, order item, dining session, check, payment, refund, cash movement, service request) gets a **UUIDv7** generated where it is created: client, edge agent or server. The server uses PostgreSQL 18's native `uuidv7()` when it creates entities itself [Verify]. IDs never carry business meaning and are never used for business ordering. Ordering uses server `recorded_at` plus a client `occurred_at`.
2. **Idempotency key:** every state-changing request carries an `Idempotency-Key` header (UUIDv7) generated **once per user intent** and persisted in the device outbox until acknowledged. Retries reuse the key.
3. **Server handling** (Nest interceptor + `idempotency_keys` table, scoped by `tenant_id`):
   - Lookup `(tenant_id, key)`.
   - **Not found:** insert with status `IN_PROGRESS` and a request hash, run the command in the same DB transaction, then store the status code and response body as `COMPLETED`.
   - **Found + COMPLETED + same request hash:** return the stored response (**replay**) with header `Idempotent-Replayed: true`.
   - **Found + different request hash:** `422 IDEMPOTENCY_KEY_REUSED`.
   - **Found + IN_PROGRESS:** `409 REQUEST_IN_PROGRESS`. The client retries after a back-off.
4. **Retention:** keys are kept **7 days** online [Proposed]. Keys arriving from offline replay are honoured as long as NFR-OFF-001 allows (offline max duration + 72 h margin). Entity-level unique constraints (primary keys on client IDs; `(tenant_id, provider, provider_txn_id)` on payments) remain the **permanent** second line of defence after keys expire.
5. **External callbacks** (gateway webhooks): dedupe on the provider's event or transaction ID in a `webhook_inbox` table ([ADR-010](ADR-010-outbox-domain-events.md)), not on our header.
6. **Kitchen tickets:** deterministic key `(order_id, fire_no, station_id)` makes ticket creation idempotent (FR-KIT-011).
7. **Clients:** the api-client wrapper refuses to send a mutating request without a key. Automatic retry is allowed **only** with the same key, which fixes the reference client's behaviour.

## Consequences
- **Positive:** retries are safe everywhere; offline replay is safe; IDs are known before submission (optimistic UI, local relations).
- **Negative:** extra write per command; the key table must be partitioned or pruned.
- **Risks:** a client that regenerates keys on retry defeats the scheme. Mitigated by api-client enforcement and tests.

## Verification / fitness functions
- Contract test: every mutating endpoint rejects requests without `Idempotency-Key` (`400 IDEMPOTENCY_KEY_REQUIRED`).
- Concurrency test: 20 parallel identical submissions produce exactly one order and 19 replays/409s (NFR-REL-002).
- Replay test: duplicate gateway webhooks produce one payment capture (NFR-REL-003).
- Offline replay test: the same outbox replayed twice gives an identical end state.
- Production metric: count of `Idempotent-Replayed` responses. A spike means retry storms and raises an alert.

## Related
[ADR-007](ADR-007-offline-edge-agent.md) · [ADR-009](ADR-009-money-snapshots-append-only.md) · [ADR-010](ADR-010-outbox-domain-events.md) · [FR-ORD](../04-requirements/functional/FR-ORD.md)

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C17 ticket key `fire_no`; CR-C20 422 for a reused key | CR-003 / APR-007 |
