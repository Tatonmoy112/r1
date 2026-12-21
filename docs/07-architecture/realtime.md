# Realtime Communication

> Status: Baseline v1.1 · Lifecycle stage: 2 — Document · Related: [ADR-011](../11-adr/ADR-011-realtime-websocket.md), [data-flow](data-flow.md), [offline-and-sync](offline-and-sync.md), [security-architecture](security-architecture.md), [FR-KIT](../04-requirements/functional/FR-KIT.md), [FR-NTF](../04-requirements/functional/FR-NTF.md)

All content is **[Proposed]**.

## 1. Purpose and scope

Realtime pushes state changes to devices and customer pages. Examples: a new ticket on the KDS, "food ready" for a waiter, QR order status, floor-view table states, sold-out toggles, config changes.

- Realtime is a **notification channel, not the system of record**. Every pushed event can be recovered by a REST fetch.
- Commands **never** travel over the socket in R1. All mutations go through REST with idempotency keys, which gives one validation and authorization path. **[Proposed]**
- Targets: NFR-PERF-003 (ticket on KDS), FR-NTF-001 (staff notifications), FR-QR-009 (guest status tracking).

## 2. Gateway and connection lifecycle

| Aspect | Design |
|---|---|
| Technology | NestJS WebSocket gateway using **Socket.IO** with the Redis adapter for multi-replica fan-out ([ADR-011](../11-adr/ADR-011-realtime-websocket.md)) [Verify versions] |
| Transport | WebSocket, with Socket.IO's long-polling fallback allowed for customer browsers on restrictive networks |
| Namespaces | `/staff` (devices + admin), `/guest` (QR/online customers), `/edge` (edge agents) |
| Handshake auth | `/staff`: device token (+ current staff PIN session ID), or admin session cookie. `/guest`: QR session token or customer session. `/edge`: agent credential. All validated by the same auth service as REST. |
| Room join | **Server-side only.** The server computes allowed rooms from the principal (tenant, branch, station binding, session). Clients may *request* optional rooms (e.g. a waiter's tables); the server authorizes each one. |
| Heartbeat | Socket.IO ping/pong. A device-level heartbeat every 30 s also updates device status (FR-ORG-009). |
| Token expiry | The server disconnects with reason `AUTH_EXPIRED`. The client refreshes its credentials and reconnects. |
| Tenant suspension / device revoke | The server force-disconnects affected sockets (`platform.tenant.suspended`, device `REVOKED`). |

## 2.1 Room naming

| Room | Members | Typical events |
|---|---|---|
| `t:{tenant}` | Admin sessions of the tenant (rarely used) | `config.settings.changed`, `platform.tenant.suspended` |
| `t:{tenant}:b:{branch}` | All staff devices and branch admin views | Floor/table state, service requests, availability changes, sync conflicts |
| `t:{tenant}:b:{branch}:st:{station}` | KDS/expo devices bound to a station | `kitchen.ticket.created`, `kitchen.ticket.recalled`, item voids |
| `t:{tenant}:b:{branch}:tbl:{table}` | Waiters assigned to the table, floor views | Table-scoped order and request events |
| `t:{tenant}:b:{branch}:sess:{session}` | QR guests holding a valid session token (`/guest`) + assigned waiter | Round status, item status, bill ready, session closed |
| `t:{tenant}:b:{branch}:display` | Order-ready displays (R2) | Token preparing/ready |
| `t:{tenant}:b:{branch}:user:{user}` | All sockets of a staff user in that branch | Personal notifications (assigned requests, approvals) |
| `t:{tenant}:ord:{orderId}` | Online customer tracking an order (R2) | Order status |

Guests can join only their own `sess:` or `ord:` room, so a guest never receives another table's data.

## 3. Event envelope

```json
{
  "eventId": "0190f6c2-…",            // UUIDv7, unique; client dedupe key
  "type": "kitchen.item.readied",     // <context>.<aggregate>.<pastTense>
  "version": 1,                       // schema version of this event type
  "tenantId": "…",
  "branchId": "…",
  "aggregate": { "type": "order", "id": "…", "version": 17 },
  "occurredAt": "2026-12-21T09:41:12.345Z",
  "publishedAt": "2026-12-21T09:41:12.401Z",
  "correlationId": "…",               // replaces the earlier traceId
  "causationId": "…",                 // command or event that caused it
  "actor": { "kind": "USER", "userId": "…", "deviceId": "…", "channel": "WAITER" },
  "payload": { "itemId": "…", "status": "READY" }   // minimal, non-sensitive projection
}
```

- The envelope is the [event envelope schema](../13-detailed-design/events/envelope.schema.json) (CR-003; earlier drafts used `entity`/`data`/`traceId`).
- `aggregate.version` is the aggregate version **after** the change.
- Payloads stay small and contain only what the room is allowed to see. Guest-room payloads exclude staff names, internal notes and costs.
- The same envelope is used for edge-agent LAN distribution and outbox events (consistency across [data-flow](data-flow.md#6-domain-event-catalog-initial)).

## 4. Delivery semantics and missed-event recovery

| Property | Guarantee |
|---|---|
| Delivery | **At-least-once while connected, best effort across disconnects.** Events can be duplicated or missed. |
| Ordering | In order per entity within one gateway connection; not guaranteed across entities |
| Client duty | Dedupe by `eventId` (keep a recent-ID ring buffer); apply only if `version` > local version |
| Gap detection | If `version` > local version + 1, or the client has been disconnected, mark the entity *stale* and refetch it via REST |
| Reconnect | On reconnect, the client calls a **resync endpoint** with its last-seen cursor per subscription (e.g. `GET /api/v1/sync/changes?since=<cursor>&scope=branch`), which returns changed entities. Server-side change feeds are driven from the outbox table. |
| Periodic safety net | KDS and floor views do a light refresh every 60 s while visible (configurable) |

This is how "no ticket silently lost" (NFR-REL-001) holds even when a push is dropped. The ticket exists in the database and the next resync shows it.

## 5. Scaling

```mermaid
flowchart LR
  w["Worker: outbox relay"] --> rp["Redis pub/sub (Socket.IO adapter)"]
  api1["API/gateway replica 1"] <--> rp
  api2["API/gateway replica 2"] <--> rp
  d1["Devices"] <--> api1
  d2["Devices"] <--> api2
```

- The worker publishes through the adapter's emitter, and every replica forwards to its locally connected sockets in the target room.
- The load balancer must support WebSocket upgrades. Sticky sessions are needed only if the long-polling fallback is enabled [Verify Socket.IO + LB behaviour].
- Capacity estimate: ~10 connected sockets per branch in R1 (POS ×2, waiter ×4, KDS ×3, admin ×1) plus guests. 2,000 branches → ~20k staff sockets plus guests **[Assumption R-304]**. This needs a load test before R2 (NFR-SCAL-001).

## 6. LAN mode through the edge agent

In `LAN_ONLY` mode ([offline-and-sync](offline-and-sync.md#2-connectivity-modes)) devices connect to the **edge agent's local Socket.IO endpoint** using the **same protocol, namespaces, rooms and envelope**:

- Devices connect to the agent at `wss://<agent-id>.edge.<platform-domain>` (publicly trusted certificate via ACME DNS-01; DNS record → agent LAN IP; Local Network Access permission granted at pairing) and keep a standby connection to it while online [Confirmed Q-357]. Switching modes is therefore just a change of the active source.
- The agent emits locally produced events (e.g. a provisional ticket created from an offline order) with `eventId`s it generates and **provisional versions** (agent-local sequence). After cloud reconciliation the cloud versions take over, and devices refetch the affected entities.
- When online, the agent also subscribes to the cloud for its branch, so it can mirror state into its cache and serve LAN devices quickly.

## 7. Security notes

- Socket authentication is repeated per connection. Room authorization uses the same permission model as REST ([security-architecture](security-architecture.md)).
- There are per-socket limits on subscribe requests and message rate. Guests cannot emit anything except ping and room-join requests for their own session.
- Origin checks apply for browser clients. Customer pages never receive internal identifiers they could not already see.

## 8. Open items

- **Q-304 — Answered 2026-12-21:** waiter devices are Android 12+ phones running the PWA. "Food ready" and approval alerts are in-app, with the Screen Wake Lock API keeping the screen on during shifts; web push is best-effort; a native wrapper is re-evaluated in R3 (Q-009) [Confirmed Q-304].

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C23 realtime envelope = event envelope; CR-C18 event name | CR-003 / APR-007 |
