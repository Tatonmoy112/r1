# ADR-007 — Offline strategy: device-local outbox + Branch Edge Agent

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [ADR index](README.md) · [offline-and-sync](../07-architecture/offline-and-sync.md) · [integrations-and-hardware](../07-architecture/integrations-and-hardware.md) · [FR-SYN](../04-requirements/functional/FR-SYN.md)

| Field | Value |
|---|---|
| Status | **Accepted** (Baseline v1.0, 2026-12-21; connectivity decision D3 is **[Confirmed]**) |
| Date | 2026-12-21 |
| Deciders | Product owner (APR-002), Tech lead |

## Context
**D3 [Confirmed]:** the platform is cloud-first SaaS, but POS, waiter and KDS must keep working when a branch loses internet, and sync later. Internet interruptions are a real operational risk for restaurants in Bangladesh [Assumption R-360]. Two technical facts shape the design:
1. **Browsers cannot talk to each other on a LAN** without a relay, so a waiter tablet cannot send a ticket to a KDS screen if the cloud is unreachable.
2. **Browsers cannot open raw TCP sockets**, so they cannot drive ESC/POS network printers (port 9100) or a cash drawer directly. Printing (FR-INT-001/002, FR-KIT-006) needs a local helper even when online.

## Decision drivers
D3 · FR-SYN-001…013 · FR-POS-010 · FR-WTR-011 · FR-KIT-015 · FR-INT-001/002 · NFR-OFF-001/002 · NFR-REL-001/002 · support cost.

## Considered options
| Option | Pros | Cons |
|---|---|---|
| A. Online-only (paper fallback) | Simplest | Violates D3; the dining room stops during outages; printing still needs a helper |
| **B. Device-local outbox + lightweight Branch Edge Agent** | Meets D3; one small service per branch also solves printing; cloud stays the only system of record; agent holds only the branch's working set | One more component to install and update; conflict handling still needed |
| C. Full local branch server (local DB as branch source of truth, two-way replication) | Most resilient | Hardware and support per branch; complex bidirectional replication; two sources of truth for money; contradicts cloud-first D3 |
| D. Per-device offline only (no agent) | No extra component | KDS gets nothing while offline; no printing from browsers; devices diverge |

## Decision
**B.**

**Device layer (ops app, `packages/offline`):**
- Dexie/IndexedDB holds the published catalog version, effective config, open orders and sessions for the branch, and a **command outbox** (FR-SYN-001/003).
- Every command carries client-generated UUIDv7 entity IDs and an **idempotency key** ([ADR-008](ADR-008-uuidv7-idempotency.md)).
- Connection order: **cloud first**. If the cloud is unreachable, use the **edge agent on the LAN**. If both are down, queue locally (FR-SYN-013 degraded mode).

**Branch Edge Agent (`apps/edge-agent`)** runs on a **dedicated fanless mini-PC with Ubuntu Server LTS**, supplied and managed by the platform as an appliance, on UPS. It does not run on the POS PC, which staff restart and which takes Windows updates. A pre-imaged spare appliance per city/cluster allows a fast swap. Network: one flat staff subnet, client isolation off on the staff SSID, separate isolated guest Wi-Fi, DHCP reservations for the agent and printers [Confirmed Q-353 · G-SITE]. Devices reach it at `wss://<agent-id>.edge.<platform-domain>` with a publicly trusted certificate obtained by the cloud via ACME DNS-01 ([ADR-006](ADR-006-nextjs-frontends-static-pwa.md)) [Confirmed Q-357]. Scope is deliberately small:
| In scope | Out of scope |
|---|---|
| LAN relay: Socket.IO hub between POS, waiter, KDS and expo devices while the cloud is unreachable (FR-SYN-004) | Being a system of record (the cloud remains authoritative) |
| Durable SQLite queue of commands received while offline, replayed to the cloud in order (FR-SYN-008) | Reporting, admin, catalog editing |
| Print spooler for ESC/POS receipt/KOT printers and cash-drawer kick, **online and offline** (FR-SYN-005, FR-INT-001/002) | Card or MFS payment processing |
| Allocating offline order-number ranges leased from the cloud, and mirroring each POS register's invoice counter (FR-SYN-006) | Customer-facing channels (QR, kiosk, online need the cloud) |
| Keeping a recovery copy of the ops static bundle (devices normally start from the service-worker cache of the cloud origin, [ADR-006](ADR-006-nextjs-frontends-static-pwa.md)) | Multi-branch data |
| Health/heartbeat to the cloud; signed auto-update (FR-SYN-012) | |

**Offline guardrails** (FR-SYN-007; values set via [ADR-013](ADR-013-configuration-entitlements.md) configuration):
- Only cash and manually recorded card/MFS payments are allowed. Manual MFS needs the TrxID and goes onto the "Payments to verify" list (default on, per-tenant config) [Confirmed Q-209]. Refunds are not executed offline; they are queued as requests [Confirmed Q-160].
- Discounts are capped at the device role's offline limit, and manager overrides use cached PIN verifiers.
- There is a maximum offline duration: `offline.max_hours`, default 12 h (FR-SYN-007, FR-CFG-008); NFR-OFF-001 requires at least 8 h of operation. After that, new orders are blocked until resync.
- **Invoice numbering: per-register series** `<branch code>-<register code>-<sequence>`, sequential and gap-free per register. The paying POS register issues the number at the moment of issue, online or offline, so every guest receives a **final** Mushak 6.3. There are no provisional receipts and no number assigned at sync. The counter is persisted on the device and mirrored to the agent; on re-pair it resumes from max(cloud, agent, device); a lost counter starts a new sub-series (manager action, audited). Fallback if G-TAX rejects per-register series (R-502): the agent becomes the single branch-series issuer. If an EFD/SDC applies, the fiscal device's number governs [Confirmed Q-358 · G-TAX] (BR-BIL-012, [offline-and-sync §9.1](../07-architecture/offline-and-sync.md#91-invoice-numbering-per-register-series-fr-syn-006-fr-bil-005-br-bil-012)).

**Resync** (FR-SYN-008/009):
- The edge agent and devices replay commands in causal order.
- The server dedupes by idempotency key, revalidates, and recalculates prices with the snapshot rule ([ADR-009](ADR-009-money-snapshots-append-only.md)): **the device snapshot always wins, paid or unpaid**, and differences beyond the rounding tolerance raise a `PRICE_MISMATCH` review case with a recorded pricing variance [Confirmed Q-305].
- Conflicts go to a **manager review queue** and are never silently overwritten. Examples: an item 86'd in the cloud during the outage, a table changed on two sides, a shift already closed.

**When the cloud is reachable**, the agent passes events through (cloud → agent → devices only for printing), and devices talk to the cloud directly.

## Consequences
- **Positive:** meets D3 with one small component; printing solved uniformly; money stays single-source in the cloud.
- **Negative:** install and update burden per branch; LAN network requirements (same subnet, no client isolation); offline-specific UI states everywhere.
- **Risks:** edge agent hardware failure (FR-SYN-013 degraded mode: devices keep local outboxes; printing stops; waiters may fall back to the POS). **No direct printing from devices in R1** [Confirmed Q-201]; mitigations are UPS, watchdog/auto-restart and the pre-imaged spare appliance; KOT printing pauses and the print queue drains on recovery. Duplicate effects on replay (mitigated by ADR-008); router DNS-rebinding protection and Local Network Access prompts (R-504, R-505); support load (R-356).

## Verification / fitness functions
- **Chaos E2E (Playwright + network control):** cut the WAN mid-service. Waiter order → KDS ticket in ≤ 1 s p95 over the LAN (NFR-PERF-003), KOT prints, cash payment is recorded. Restore the WAN: everything syncs with **zero duplicates and zero losses** (NFR-REL-001/002), within NFR-OFF-002.
- **Kill test:** power-cycle the agent during replay. The queue resumes and the server sees no duplicates.
- **Soak test:** 8 h offline at pilot volume (NFR-OFF-001).
- **Conflict suite:** every scenario in [edge-cases](../10-quality/edge-cases.md) tagged offline produces a review-queue entry or a defined automatic resolution.
- **Pilot metric:** the sync backlog drains to zero within 5 minutes of reconnect, monitored on the FR-SYN-011 dashboard.

## Related
[ADR-006](ADR-006-nextjs-frontends-static-pwa.md) · [ADR-008](ADR-008-uuidv7-idempotency.md) · [ADR-011](ADR-011-realtime-websocket.md) · [09-offline-and-resync](../05-workflows/09-offline-and-resync.md)
