# 09 — Offline Operation & Resync

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [offline-and-sync](../07-architecture/offline-and-sync.md), [ADR-007](../11-adr/ADR-007-offline-edge-agent.md), [ADR-008](../11-adr/ADR-008-uuidv7-idempotency.md), [FR-SYN](../04-requirements/functional/FR-SYN.md)

## Purpose
Keep a branch trading (POS, waiter, KDS, printing, cash) when its internet connection fails, then reconcile with the cloud **without loss or duplication** (D3 **[Confirmed]**). This workflow is the operational view. Protocol details are in [offline-and-sync](../07-architecture/offline-and-sync.md).

## Actors
CASHIER · WAITER · KITCHEN_STAFF · BRANCH_MANAGER · Edge Agent · Cloud (API, Sync context).

## Connectivity modes (per device)

| Mode | Cloud | Edge agent (LAN) | What works |
|---|---|---|---|
| **ONLINE** | reachable | reachable or not | Everything that is enabled. Printing goes through the edge agent. |
| **LAN_ONLY** | unreachable | reachable | POS, waiter and KDS through the edge relay; KOT/receipt printing; cash and manually recorded card/MFS payments; sold-out toggles; shift operations. Not available: QR ordering, kiosk, online, gateway payments, refunds, catalog edits. |
| **DEVICE_ONLY** | unreachable | unreachable | That device alone: POS takes orders and cash and still issues final invoice numbers from its own series; no printing in R1, receipts are queued as owed [Confirmed Q-266]; KDS gets nothing new (fall back to paper/verbal) |

The mode indicator is always visible on staff screens (FR-SYN-002).

## Main flow — outage and recovery

```mermaid
sequenceDiagram
  autonumber
  participant POS as POS (device store)
  participant WTR as Waiter app
  participant EDGE as Edge Agent (LAN)
  participant KDS
  participant CLOUD as Cloud API / Sync
  participant MGR as Manager

  Note over POS,CLOUD: ONLINE - commands go to cloud, edge prints
  CLOUD--xPOS: internet down (heartbeat fails)
  POS->>POS: mode LAN_ONLY, banner shown
  WTR->>EDGE: SubmitOrder(cmd uuid, idemKey, offline no. W2-0007)
  EDGE->>EDGE: append to branch journal, validate vs cached catalog
  EDGE-->>KDS: ticket via LAN
  EDGE->>EDGE: print KOT
  POS->>EDGE: TakePayment(cash) for check
  POS->>POS: issue invoice B01-R1-000418 from register series
  EDGE-->>POS: accepted locally, final Mushak 6.3 printed
  Note over EDGE: queue grows, guardrails enforced
  CLOUD-->>EDGE: internet restored
  EDGE->>CLOUD: replay journal in order (batch, idem keys)
  CLOUD->>CLOUD: dedupe, revalidate, reprice, persist, emit events
  CLOUD-->>EDGE: per-command result (applied / duplicate / conflict)
  CLOUD-->>MGR: conflict cases for review
  EDGE->>POS: mode ONLINE, sync cursor advanced
```

### Steps
1. **Detect:** devices and the edge agent heartbeat the cloud. After N failed heartbeats, the mode switches to LAN_ONLY and staff see a banner (FR-SYN-002).
2. **Local data:** each device and the edge agent already hold the last **published catalog**, the effective config, the branch's open orders and sessions, and device order-number ranges (FR-SYN-001, 006, 010).
3. **Commands offline:** every command is created on the device with a UUIDv7 command ID, entity IDs and an idempotency key, and appended to the **local outbox** (FR-SYN-003). It is sent to the edge agent, which appends it to the **branch journal** and relays the resulting events to other devices on the LAN. Examples: KDS tickets, waiter ready notifications, floor status (FR-SYN-004, FR-KIT-015).
4. **Order numbers:** taken from pre-allocated offline ranges (e.g. `W2-0007` for waiter device 2), so numbers never collide with the cloud's sequence (FR-SYN-006, FR-ORD-016).
5. **Printing:** the edge agent spools KOTs and receipts to network ESC/POS printers (FR-SYN-005, FR-INT-001).
6. **Guardrails** (FR-SYN-007), [Proposed] defaults:
   - Payment methods: cash and manually recorded card/MFS only. MFS needs a TrxID and goes onto the "Payments to verify" list [Confirmed Q-209].
   - Discounts: within the user's own limit; overrides with a manager PIN validated against the cached PIN hash.
   - Not allowed: refunds or payment voids; refunds are queued as requests [Confirmed Q-160].
   - Maximum offline duration 12 h, after which new orders need manager acknowledgement.
   - Invoices are **final** at issue: the paying POS register issues the next number from its own series `<branch>-<register>-<seq>`, online or offline, so there are no provisional receipts (FR-SYN-006, BR-BIL-012) [Confirmed Q-267 · G-TAX].
7. **Reconnect:** the edge agent (and devices with their own outbox) **replay commands in their original order** in batches (FR-SYN-008). The cloud handles each command as follows:
   - Dedupes by idempotency key and command ID (a replay after a partial upload is harmless).
   - Revalidates against the authoritative state and the catalog version used offline. Prices are recomputed but **the device snapshot always wins, paid or unpaid**, and any difference raises a `PRICE_MISMATCH` case and is recorded as a pricing variance [Confirmed Q-305].
   - Persists the result and emits the normal domain events.
8. **Results** per command: `applied`, `duplicate` (already applied) or `conflict` (FR-SYN-009). Conflicts become **ConflictCases** in a manager review queue. Examples: an item voided offline on a table that was transferred online, or a shift closed offline with later payments.
9. **Catch-up:** the edge agent and devices pull catalog/config deltas and events missed while offline (sync cursor), and the mode returns to ONLINE. The sync status dashboard shows the backlog reaching zero (FR-SYN-011).

## Alternative flows

| ID | Condition | Behavior |
|---|---|---|
| A1 | Edge agent down but internet up | Devices talk to the cloud directly; KDS keeps working; KOT and receipt printing pause and the print queue drains on recovery (no direct printing in R1 [Confirmed Q-266]); alert to the manager; swap in the spare appliance if the agent does not restart |
| A2 | Both down | DEVICE_ONLY: POS continues standalone with its own outbox; KDS shows "offline - use printed/verbal"; data merges on recovery |
| A3 | Catalog published in the cloud during the outage | Devices keep using the cached version; offline orders carry `catalog_version`; the new version applies after sync |
| A4 | Outage spans business-day close | Day close is blocked until sync completes and every conflict case is resolved (BR-SYN-019, [Confirmed Q-404]); see [workflow 08](08-shift-and-business-day-close.md) |
| A5 | POS register reset or replaced during/after the outage | On re-pair, the invoice series resumes from max(cloud, agent mirror, device); if no counter is recoverable, a manager starts a new sub-series (audited) (FR-SYN-006 AC-5/AC-6) |

## Failure points & recovery

| Point | Failure | Recovery |
|---|---|---|
| Replay | Partial upload, then the connection drops again | Resume from the last acknowledged command; duplicates are harmless (idempotency) |
| Replay | Same order edited online (e.g. by QR before the outage) and offline | Optimistic version conflict → ConflictCase with both versions shown; the manager chooses (FR-ORD-019) |
| Data loss | POS device dies with un-synced commands | Commands relayed to the edge agent are safe in the branch journal; commands only on the dead device are lost, which is why LAN relay is preferred over DEVICE_ONLY |
| Security | Lost device with offline data | Minimal device data, OS disk encryption required on managed devices, WebCrypto keys for PIN verifiers, wipe on next connection [Confirmed Q-159]; device revocation blocks replay of commands signed after the revocation time (FR-ORG-009) |
| Clock skew | Device clock is wrong | Server records both `client_time` and `received_at`; ordering uses per-device sequence numbers, not clocks |

## Postconditions
Every offline command is applied exactly once or is in a ConflictCase. Order numbers are unique. Cash totals reconcile with shift records. The branch backlog is zero.

## Requirements covered
FR-SYN-001…FR-SYN-013, FR-POS-010, FR-WTR-011, FR-KIT-015, FR-ORD-016, FR-ORD-019, FR-INT-001, FR-ORG-009, NFR-OFF-001, NFR-OFF-002, NFR-REL-001, NFR-REL-002.

## Resolved points (2026-12-21)
- **Q-266 — Answered:** no direct printing from POS devices in R1 when the agent is down or in DEVICE_ONLY; receipts are queued as owed and KOTs print on recovery [Confirmed Q-266].
- **Q-267 — Answered:** no provisional invoice numbers; per-register invoice series issued at the moment of issue, online or offline. Fallback if G-TAX rejects: the edge agent becomes the single branch-series issuer (R-502) [Confirmed Q-267 · G-TAX].
