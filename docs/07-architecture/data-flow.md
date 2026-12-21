# Data Flow

> Status: Baseline v1.1 · Lifecycle stage: 2 — Document · Related: [architecture-overview](architecture-overview.md), [realtime](realtime.md), [offline-and-sync](offline-and-sync.md), [state-machines](../06-domain-model/state-machines.md), [ADR-008](../11-adr/ADR-008-uuidv7-idempotency.md), [ADR-010](../11-adr/ADR-010-outbox-domain-events.md), [workflows](../05-workflows/README.md)

All content is **[Proposed]**.

## 1. Command pipeline (every mutating request)

```mermaid
flowchart LR
  A["1 Transport: TLS, size limit, rate limit"] --> B["2 Authenticate: session / device token / customer or QR token"]
  B --> C["3 Tenant context: tenant, branch, actor, device from credentials"]
  C --> D["4 Entitlement + enablement: module and channel active for tenant and branch"]
  D --> E["5 Authorize: permission + scope + conditions"]
  E --> F["6 Idempotency check: key seen? return stored response"]
  F --> G["7 Validate: schema (zod) then business validation"]
  G --> H["8 Domain: load aggregate, check version, apply state transition"]
  H --> I["9 One DB transaction: state + outbox rows + audit entry + idempotency record"]
  I --> J["10 Respond: envelope with new version"]
  I -. "async" .-> K["11 Outbox relay (worker) publishes to BullMQ"]
  K --> L["12 Consumers: kitchen, realtime, notifications, projections, inventory"]
```

| Step | Failure response | Notes |
|---|---|---|
| 2 Authenticate | 401 | Device tokens are bound to device ID + branch ([security-architecture](security-architecture.md)) |
| 3 Tenant context | 401 / 404 | `SET LOCAL app.tenant_id` happens inside the transaction at step 9 ([multi-tenancy-and-config](multi-tenancy-and-config.md)) |
| 4 Entitlement/enablement | 403 `MODULE_NOT_ENABLED` / `CHANNEL_DISABLED` | Resolved from cached effective config (FR-CFG-004, FR-CFG-005, FR-PLT-005) |
| 5 Authorize | 403 `PERMISSION_DENIED` or 403 `APPROVAL_REQUIRED` | `APPROVAL_REQUIRED` tells the client to collect a manager override (FR-IAM-006) |
| 6 Idempotency | Stored response replayed (same status/body) | Key + hash of (route, body); in-flight duplicate returns 409 `REQUEST_IN_PROGRESS` and the client retries |
| 7 Validate | 400 / 422 | Availability, modifier rules, channel/fulfillment restrictions (FR-ORD-003) |
| 8 Domain | 409 `VERSION_CONFLICT` / 409 `INVALID_TRANSITION` / 422 rule violation | State machines in [state-machines](../06-domain-model/state-machines.md) |
| 9 Transaction | 503 on DB failure (client retries with the same key) | Outbox row written atomically with state (NFR-REL-001) |
| 11–12 Async | Retries with backoff; dead-letter queue + alert | Consumers are idempotent by `eventId` |

**Queries** use steps 1–5 and then read from the owning context. Reporting reads from projections (optionally on a read replica).

## 2. Order intake and kitchen routing

```mermaid
sequenceDiagram
  autonumber
  participant D as Channel app (POS / Waiter / QR)
  participant API as API - Ordering
  participant CAT as Catalog (public svc)
  participant PRC as Pricing (public svc)
  participant DB as PostgreSQL
  participant W as Worker - outbox relay
  participant KIT as Kitchen consumer
  participant RT as Realtime gateway
  participant KDS as KDS / KOT printer

  D->>API: POST /orders (orderId UUIDv7, Idempotency-Key, items, channel, fulfillment)
  API->>API: auth, tenant, entitlement, permission, idempotency
  API->>CAT: validateSelection(items, branch, channel, fulfillment)
  CAT-->>API: ok / unavailable items
  API->>PRC: calculate(lines, price list, tax, charges)
  PRC-->>API: priced lines + tax snapshot
  API->>DB: TX begin, insert order + items + snapshot, outbox ordering.order.submitted, audit, idempotency, commit
  API-->>D: 201 order (version, number, status)
  W->>DB: poll / notify outbox
  W->>KIT: ordering.order.submitted (or ordering.item.fired)
  KIT->>KIT: route items by station (FR-KIT-001)
  KIT->>DB: TX upsert tickets keyed (orderId, fireNo, stationId) + outbox kitchen.ticket.created, commit
  W->>RT: kitchen.ticket.created
  RT-->>KDS: push to room station
  W->>KDS: print job via edge agent if KOT enabled (FR-KIT-006)
```

Key points:
- If acceptance is required (FR-ORD-005), items stay `PENDING` until `ordering.order.accepted`. Kitchen routing reacts to `ordering.item.fired`, not to submission. Held courses (`HELD`) produce no ticket until fired (FR-KIT-007).
- Ticket creation is idempotent per `(orderId, fireNo, stationId)` (FR-KIT-011).
- In LAN_ONLY mode the same flow runs through the edge agent, which creates provisional tickets locally ([offline-and-sync](offline-and-sync.md)).

## 3. Payment via gateway (IPN/webhook + reconciliation)

```mermaid
sequenceDiagram
  autonumber
  participant C as Customer (QR / online / kiosk)
  participant API as API - Billing & Payments
  participant DB as PostgreSQL
  participant GW as Gateway (SSLCommerz / bKash / Nagad)
  participant WK as Worker

  C->>API: POST /checks/{id}/payment-intents (Idempotency-Key, method)
  API->>DB: insert Payment INITIATED (amount, checkId, intentId)
  API->>GW: create session (amount, intentId as merchant ref)
  GW-->>API: redirect URL / token
  API->>DB: Payment PENDING
  API-->>C: redirect to hosted page
  C->>GW: authorize payment
  GW->>API: IPN / callback (signed)
  API->>DB: insert webhook_inbox (provider, providerTxnId) ON CONFLICT DO NOTHING
  API-->>GW: 200 ack
  WK->>GW: validate transaction (server-to-server) [Verify per provider]
  WK->>DB: TX Payment PENDING to CAPTURED (guarded), check balance, outbox payments.payment.captured, commit
  GW-->>C: redirect back to success URL
  C->>API: GET /payment-intents/{id} (shows CAPTURED or still PENDING)
  Note over WK,GW: Reconciliation job FR-PAY-009 - every N min query PENDING older than T, resolve to CAPTURED or FAILED, else alert
```

Rules:
- The **redirect back is never proof of payment**. Only a verified IPN or a server-side validation call changes the state (NFR-REL-003).
- The `CAPTURED` transition is guarded. A second callback finds the payment already `CAPTURED` and is a no-op.
- Amount and currency are checked against the intent. A mismatch is held for review with an alert.
- A paid check emits `billing.check.paid`. Ordering derives the payment status, and if the policy is "prepay before kitchen" (FR-PAY-013), it fires the items.

## 4. QR round → KDS → waiter "ready" notification

```mermaid
sequenceDiagram
  autonumber
  participant G as Guest (QR page)
  participant API as API
  participant RT as Realtime
  participant WTR as Waiter app
  participant KDS as KDS (grill + bar)

  G->>API: POST /qr/sessions/{sid}/orders (session token, Idempotency-Key)
  API-->>G: 201 SUBMITTED (approval required by branch config)
  API-)RT: ordering.order.submitted to rooms branch + session
  RT-->>WTR: "Table 05: new QR round awaiting approval"
  WTR->>API: POST /orders/{id}:accept (If-Match)
  API-)RT: ordering.order.accepted, ordering.item.fired
  RT-->>G: status ACCEPTED
  RT-->>KDS: tickets per station
  KDS->>API: POST /tickets/{id}/items/{itemId}:ready
  API-)RT: kitchen.item.readied, ordering.item.status-changed
  RT-->>WTR: "Table 05: 2 x Chicken Burger ready"
  RT-->>G: item READY
  WTR->>API: POST /orders/{id}/items:serve
  API-)RT: ordering.item.served
```

## 5. Reporting projection flow

```mermaid
flowchart LR
  ev["Domain events from outbox"] --> q["BullMQ queue: projections"]
  q --> p1["Sales projection: per business day, branch, channel, fulfillment, product"]
  q --> p2["Payments projection: per method, shift"]
  q --> p3["Kitchen projection: prep times per station"]
  q --> p4["Owner dashboard counters (Redis + table)"]
  p1 --> rp[("reporting.* tables (read replica optional)")]
  p2 --> rp
  p3 --> rp
  rp --> api["Report APIs + exports (FR-RPT-*)"]
  p4 --> api
```

- Projections are **rebuildable** from source tables (orders, checks, payments, shifts). The event stream is not the source of truth.
- Each projection records the last processed `eventId` per partition, so replays are idempotent.
- Metric definitions (gross, net, collected) are fixed in FR-RPT-014 and implemented once in the projection layer.
- Financial reports cross-check projections against source tables nightly. Any mismatch raises an alert (NFR-OBS-002).

## 6. Domain event catalog (initial)

Naming: `<context>.<aggregate>.<past-verb>`. All events share the envelope in [realtime](realtime.md#3-event-envelope). The **ordering key** decides queue partitioning, so events for one key are processed in order.

| Event | Producer | Consumers | Payload summary | Ordering key |
|---|---|---|---|---|
| `ordering.order.submitted` | Ordering | Realtime, Notifications, Reporting | orderId, number, channel, fulfillment, sessionId, items (snapshot), totals | orderId |
| `ordering.order.accepted` | Ordering | Kitchen, Realtime | orderId, acceptedBy | orderId |
| `ordering.order.rejected` | Ordering | Realtime, Notifications | orderId, reason | orderId |
| `ordering.item.fired` | Ordering | Kitchen, Inventory (R3) | orderId, fireNo, itemIds, course | orderId |
| `ordering.item.voided` | Ordering | Kitchen, Billing, Reporting, Inventory (R3), Audit | orderId, itemId, reason, approvedBy, wasPrepared | orderId |
| `ordering.item.status-changed` | Ordering | Realtime | orderId, itemId, status | orderId |
| `ordering.item.served` | Ordering | Realtime, Reporting | orderId, itemIds | orderId |
| `ordering.order.fulfilled` | Ordering | Notifications, Reporting | orderId, fulfillmentStatus | orderId |
| `ordering.order.cancelled` | Ordering | Kitchen, Billing, Reporting, Inventory | orderId, reason, stage | orderId |
| `ordering.order.closed` | Ordering | Reporting, Customers | orderId | orderId |
| `dining.session.opened` / `.bill-requested` / `.closed` | Ordering (DIN) | Realtime, Reporting | sessionId, tableIds, guests, waiterId | sessionId |
| `ordering.service-request.created` / `.resolved` | Ordering (DIN) | Realtime, Notifications | requestId, type, tableId | sessionId |
| `kitchen.ticket.created` | Kitchen | Realtime, Integrations (print) | ticketId, stationId, items | stationId |
| `kitchen.item.readied` | Kitchen | Ordering, Realtime, Notifications | ticketId, orderId, itemId | orderId |
| `kitchen.ticket.recalled` | Kitchen | Realtime | ticketId | stationId |
| `billing.check.opened` / `.split` / `.voided` | Billing | Realtime, Reporting | checkId, sessionId, lines | checkId |
| `payments.payment.captured` | Billing | Ordering, Cash (if cash), Reporting, Notifications | paymentId, checkId, method, amount | checkId |
| `payments.payment.failed` / `.voided` | Billing | Realtime, Reporting, Cash | paymentId, reason | checkId |
| `billing.check.paid` | Billing | Ordering, Realtime | checkId, orderIds | checkId |
| `billing.invoice.issued` | Billing | Reporting, Integrations (EFD/SDC adapter, disabled in R1 [Confirmed Q-317 · G-TAX]) | invoiceId, number (per-register series, [Confirmed Q-116 · G-TAX]), registerId, totals, tax breakdown | branchId |
| `payments.refund.completed` | Billing | Cash, Reporting, Inventory | refundId, paymentId, amount, items | checkId |
| `cash.shift.opened` / `.closed` | Cash | Reporting, Audit | shiftId, registerId, float/expected/counted | registerId |
| `cash.movement.recorded` | Cash | Reporting | movementId, type, amount, reason | registerId |
| `catalog.version.published` | Catalog | Sync, Realtime, Storefront cache | catalogVersion, branchIds | tenantId |
| `catalog.item.availability-changed` | Catalog | Realtime, Sync, Storefront cache | productId, branchId, available, until | branchId |
| `config.settings.changed` | Configuration | Sync, Realtime, caches | level, scopeId, keys, version | tenantId |
| `platform.tenant.suspended` / `.reactivated` | Platform | all caches, Realtime (disconnect) | tenantId, mode | tenantId |
| `sync.conflict.raised` | Sync | Realtime (manager), Notifications | conflictId, type, aggregate | branchId |

The full contract (fields, versions, JSON schema) lives in `packages/domain/events` (stage 4). New event types require an update to this table.

## 7. Data classification

| Class | Examples | Where stored | Protection |
|---|---|---|---|
| **Customer PII** | Phone, name, email, delivery addresses, order history linkage | `customers.*`, contact snapshot on orders | Minimized; encrypted at rest (storage-level); field-level encryption for phone/email **[Proposed]**; masked in logs; access logged; deletion/anonymization (FR-CUS-008, NFR-PRIV-002) |
| **Staff PII** | Name, phone, email, PIN hash, employee code | `iam.*` | PIN/password hashes (argon2id [Verify params]); not in logs |
| **Credentials & secrets** | Gateway keys, SMS keys, device tokens, session secrets | Secrets manager; DB holds only hashes of device tokens | Never in code or logs; rotated |
| **Financial records** | Checks, payments, refunds, invoices, cash movements, shifts | `billing.*`, `cash.*` | Append-only; reversal entries; audited; retention per NFR-AUD-001 [Verify BD period] |
| **Payment instrument data** | Card numbers | **Not stored.** Hosted gateway pages and external terminals only. | Keeps PCI DSS scope minimal [Verify with gateway] |
| **Operational** | Orders, tickets, sessions, tables, catalog, config | Owning context schemas | Tenant RLS; normal backups |
| **Audit** | Sensitive actions, support access | `audit.*` (append-only; hash chain R2) | Write-only role; long retention |
| **Telemetry** | Logs, traces, metrics | Observability stack | PII scrubbing; shorter retention (e.g. 30–90 days) **[Assumption R-301]** |
| **Device-local** | Cached catalog, open orders, outbox, PIN verifiers | IndexedDB on device; edge agent local store | Scoped to one branch; wiped on revoke; encrypted where feasible ([offline-and-sync](offline-and-sync.md#10-security-of-offline-data)) |

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C09/C18 event names aligned to the event catalog; CR-C17 `fireNo` | CR-003 / APR-007 |
