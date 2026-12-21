# ADR-011 — Realtime via WebSocket (Socket.IO + Valkey adapter), versioned events

> Status: Baseline v1.3 · Lifecycle stage: 2 — Document · Related: [ADR index](README.md) · [realtime](../07-architecture/realtime.md) · [ADR-010](ADR-010-outbox-domain-events.md)

| Field | Value |
|---|---|
| Status | **Accepted** (Baseline v1.0, 2026-12-21, APR-002) |
| Date | 2026-12-21 |
| Deciders | Tech lead — accepted by the product owner via APR-002; the appointed tech lead re-confirms at Phase 2 kickoff |

## Context
Several flows need near-instant pushes to devices: new tickets on KDS (FR-KIT-002), food-ready alerts for waiters (FR-KIT-012, FR-WTR-005), QR orders awaiting approval (FR-WTR-006), service requests (FR-DIN-008), live floor status (FR-DIN-001), sold-out changes (FR-CAT-010), and order status for guests (FR-QR-009). Devices reconnect often on restaurant Wi-Fi and mobile data, so missed messages must be recoverable. The same protocol must work against the edge agent on the LAN ([ADR-007](ADR-007-offline-edge-agent.md)).

## Decision drivers
NFR-PERF-003 · FR-NTF-001 · FR-DIN-001 · FR-QR-009 · FR-SYN-004 · NFR-SCAL-001.

## Considered options
| Option | Pros | Cons |
|---|---|---|
| **A. Socket.IO server in `api`, Valkey/Redis adapter, rooms, versioned events + resync endpoint** | Rooms, acks, auto-reconnect and fallback transports built in; the same client works against the cloud and the edge agent; multi-instance via adapter | Socket.IO protocol (not plain WS); sticky sessions or a WS-only transport needed behind the LB |
| B. Plain WebSocket (`ws`) | Lighter, standard | Rooms, reconnection, acks and multi-node fan-out all hand-built |
| C. Server-Sent Events | Simple, HTTP-friendly | One-way; still needs a fan-out backplane; weaker on some proxies |
| D. Managed pub/sub (Ably, Pusher) | No ops | Per-message cost; data leaves our boundary; no LAN mode |
| E. Polling | Trivial | Latency and load; fails NFR-PERF-003 |

## Decision
**A.**

1. **Auth on connect:** staff devices present a device token + staff session ([ADR-012](ADR-012-authentication-devices-pin.md)), QR guests present a dining-session token, and storefront customers present an order-tracking token. The server derives the allowed rooms; clients cannot join arbitrary rooms.
2. **Room scheme:** `t:{tenant}:b:{branch}` (branch-wide staff), `…:station:{station}` (KDS), `…:section:{section}` (waiters), `…:table:{table}` / `…:session:{session}` (QR guests, read-only order and bill status), `…:order:{order}` (takeaway/online tracking), `…:device:{device}` (direct). The tenant prefix is mandatory, which gives isolation at room level as well as RLS.
3. **Event envelope:** `{ eventId, type, tenantId, branchId, entity, entityId, version, occurredAt, payload }`. **Events are notifications with enough payload to update the UI**, but the source of truth is the API.
4. **Gap detection:** each client tracks the last `version` per entity, or a per-room monotonic `seq`. On reconnect or a version gap, it calls a **resync endpoint** (`GET /sync/changes?since=cursor`) and does not rely on replayed socket messages.
5. **Emission:** only from outbox consumers ([ADR-010](ADR-010-outbox-domain-events.md)), never inline in request handlers. This guarantees no event for uncommitted data.
6. **Scaling:** the Valkey adapter fans out across `api` replicas. **Decided (CR-007):** clients use WebSocket-only transport (no long-polling), so the load balancer needs **no sticky sessions** ([network-and-runtime](../13-detailed-design/infra/network-and-runtime.md)).
7. **LAN mode:** the edge agent hosts a compatible Socket.IO server with the same event envelope. Devices switch endpoint on cloud loss (FR-SYN-004).
8. **Guest connections** are rate-limited and room-restricted (FR-QR-014, NFR-SEC-006).

## Consequences
- **Positive:** low-latency UX; robust reconnection; one protocol for cloud and LAN.
- **Negative:** stateful connections to manage at scale; a resync endpoint is needed for every realtime view.
- **Risks:** thundering-herd reconnects after a deploy (mitigated by jittered back-off); room leakage bugs (mitigated by server-derived rooms and tests).

## Verification / fitness functions
- **Latency test:** submit → KDS render p95 ≤ NFR-PERF-003 target with 50 devices per branch and 200 branches simulated (k6 + socket client).
- **Isolation test:** a client of tenant A cannot join or receive any `t:{B}` room event, including via forged room names.
- **Gap test:** drop 10% of messages randomly. Clients converge to the server state via resync within 5 s.
- **Deploy test:** rolling restart with 1,000 connected clients. All reconnect within 60 s without a manual reload.

## Related
[ADR-007](ADR-007-offline-edge-agent.md) · [ADR-010](ADR-010-outbox-domain-events.md) · [ADR-012](ADR-012-authentication-devices-pin.md) · [realtime](../07-architecture/realtime.md)

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.3 | 2026-12-21 | CR-C46 WebSocket-only transport, no sticky sessions | CR-007 / APR-009 |
