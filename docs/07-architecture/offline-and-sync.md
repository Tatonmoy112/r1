# Offline Operation & Synchronization

> Status: Baseline v1.1 · Lifecycle stage: 2 — Document · Related: [ADR-007](../11-adr/ADR-007-offline-edge-agent.md), [ADR-008](../11-adr/ADR-008-uuidv7-idempotency.md), [FR-SYN](../04-requirements/functional/FR-SYN.md), [realtime](realtime.md), [data-flow](data-flow.md), [integrations-and-hardware](integrations-and-hardware.md), [workflow 09](../05-workflows/09-offline-and-resync.md)

Decision D3 **[Confirmed]**: cloud-first SaaS, with POS, waiter and KDS continuing to work offline on the branch LAN and syncing later. Everything else here is **[Proposed]**.

## 1. Scope and principles

1. **The cloud is the source of truth.** Offline work is a temporary, bounded divergence that is reconciled on reconnect.
2. **Offline means "branch keeps serving guests", not "full feature parity".** Only essential workflows run offline (section 3).
3. **Every offline write is a command with a client-generated UUIDv7 ID and an idempotency key**, so replay can never duplicate (NFR-REL-002).
4. **Financial facts are append-only** ([ADR-009](../11-adr/ADR-009-money-snapshots-append-only.md)), which turns most conflicts into "accept both facts".
5. **Bounded risk.** Guardrails limit what can happen offline: allowed payment methods, discount limits, maximum duration (FR-SYN-007).
6. **Visible state.** Every staff screen shows the current mode and the size of the pending queue (FR-SYN-002).

## 2. Connectivity modes

| Mode | Meaning | Data path |
|---|---|---|
| `ONLINE` | Device reaches the cloud API | Device ↔ cloud (REST + realtime); the edge agent mirrors branch state and handles printing |
| `LAN_ONLY` | Cloud unreachable; edge agent reachable on the LAN | Device ↔ edge agent (same REST subset + realtime protocol). The agent queues upstream. |
| `DEVICE_ONLY` | Neither cloud nor agent reachable | Device works from local store; commands queue in the device outbox; no cross-device coordination; printing only if the device itself can print (generally **not** for browsers) |

```mermaid
stateDiagram-v2
  [*] --> ONLINE
  ONLINE --> LAN_ONLY: cloud health check fails x3 and agent OK
  ONLINE --> DEVICE_ONLY: cloud and agent both fail
  LAN_ONLY --> ONLINE: cloud health OK for 30s and replay started
  LAN_ONLY --> DEVICE_ONLY: agent unreachable
  DEVICE_ONLY --> LAN_ONLY: agent reachable
  DEVICE_ONLY --> ONLINE: cloud reachable
```

**Detection:** devices probe `GET /api/v1/health` (cloud) and `GET https://<agent-id>.edge.<platform-domain>/health` (LAN) every 10 s, and also watch request failures and the browser's online/offline events. A single failure does not switch mode; three consecutive failures or a 15 s request timeout do **[Proposed thresholds]**. Mode changes are logged and shown in the status bar.

## 3. Capability by channel and mode

| Capability | ONLINE | LAN_ONLY | DEVICE_ONLY |
|---|---|---|---|
| POS: create/edit dine-in & takeaway orders | ✓ | ✓ | ✓ (device-local; other devices see it after resync) |
| POS: cash payment, change, receipt | ✓ | ✓ (print via agent) | ✓ record only; print later ("receipt owed") |
| POS: card on external terminal (manual reference) | ✓ | ✓ if `CARD_EXTERNAL` is in `offline.allowed_payment_methods` | ✓ same |
| POS/QR: MFS or gateway payment | ✓ | Gateway ✗. Manual MFS (TrxID) ✓ when `payments.mfs_manual_offline_allowed` (default on) → "Payments to verify" list [Confirmed Q-209] | Manual MFS ✓ same |
| Waiter: open session, take order, fire course | ✓ | ✓ | ✓ local only; kitchen does **not** receive it until LAN/online, and the device warns the user |
| KDS: receive tickets, bump, recall | ✓ | ✓ (agent routes) | ✗ new tickets; can bump locally cached ones |
| KOT printing | ✓ via agent | ✓ via agent | ✗ |
| Floor view / table states | ✓ | ✓ (agent state) | Local view only |
| Discounts | Per role limits | Reduced limit `offline.max_discount_percent`; manager PIN verified locally | Same |
| Refunds / payment voids | ✓ | ✗ (queued as request, executed online) [Confirmed Q-160] | ✗ |
| Shift open/close | ✓ | Open ✓; close ✓ provisional (final Z after sync) | Open ✓; close blocked |
| Invoice issue (Mushak 6.3) | ✓ | ✓ final number from the register's series (section 9.1) | ✓ same |
| Catalog / price changes in admin | ✓ | ✗ (admin needs cloud) | ✗ |
| Sold-out toggle | ✓ | ✓ (LAN broadcast, replayed) | Local only |
| QR ordering, online ordering, kiosk | ✓ | ✗ → "temporarily unavailable" page / kiosk out of service | ✗ |
| Reports | ✓ | Last synced + local branch counters | Last synced |

The QR channel is not available offline: customer phones reach the platform over the internet, not the branch LAN. Waiters take orders instead.

## 4. Device local store (IndexedDB)

`packages/offline` provides a typed store per device. It is scoped to one tenant + branch.

| Store | Contents | Refresh |
|---|---|---|
| `catalog` | Published catalog version for the branch (products, variants, modifiers, availability, prices, tax rules, images as cached URLs) | On `catalog.version.published` and periodic check |
| `config` | Effective config snapshot (+ `config_version`) | On `config.settings.changed` |
| `staff` | Staff allowed on this device: IDs, names, roles/permissions, **PIN verifiers** (salted, slow hash) | On change; expires after max offline duration |
| `floor` | Floors, tables, sessions (open), table states | Realtime + resync |
| `orders` | Open orders/sessions/checks of the branch (+ today's closed, for reprint) | Realtime + resync |
| `outbox` | Pending commands (section 5) | Until acknowledged |
| `numberRanges` | Allocated offline order-number blocks | On allocation |
| `invoiceCounter` | POS registers only: this register's invoice series and last issued number (section 9.1), mirrored to the agent | On every invoice issue |
| `printQueue` | Print jobs not yet acknowledged (DEVICE_ONLY "receipt owed") | Until printed |
| `meta` | Device ID, sync cursors, last-online timestamp, app version | — |

Size target: < 50 MB per device for a typical casual-dining menu (images cached separately) **[Assumption R-305]**.

## 5. Command outbox and replay protocol

### 5.1 Envelope

```json
{
  "commandId": "0190f6d1-…",        // UUIDv7, generated on device
  "idempotencyKey": "0190f6d1-…",   // = commandId unless retry semantics differ
  "type": "ordering.order.submit",
  "tenantId": "…", "branchId": "…",
  "deviceId": "…",
  "actor": { "userId": "…", "authMethod": "PIN", "overrideBy": null },
  "aggregate": { "type": "order", "id": "…" },
  "baseVersion": 3,                  // version the device saw; null for creates
  "createdAt": "2026-12-21T10:02:03.120Z",  // device clock
  "monotonicSeq": 1842,              // per-device sequence (detects gaps & ordering)
  "mode": "LAN_ONLY",
  "payload": { … }
}
```

### 5.2 Replay rules

1. **Order of replay:** per device, in `monotonicSeq` order. Commands for the **same aggregate** are never reordered. Independent aggregates may replay in parallel.
2. **Path:** device → agent (LAN_ONLY) → cloud. When the cloud returns, the agent replays its queue first, then devices flush anything not already acknowledged by the agent. The cloud dedupes by `idempotencyKey`, so double delivery is harmless (FR-SYN-008).
3. **Server revalidation:** each command runs the normal pipeline ([data-flow](data-flow.md#1-command-pipeline-every-mutating-request)) with flag `replayed=true`:
   - Authorization uses the actor's permissions **as of `createdAt`** (a role revoked during the outage is flagged, not silently accepted).
   - **Re-pricing check:** the server recomputes prices with the configuration effective at `createdAt`. If the device total differs from the server total by more than the rounding tolerance, the command is **accepted with the device's snapshot**, and a `PRICE_MISMATCH` conflict case plus a recorded pricing variance are raised for review. **The device snapshot always wins, paid or unpaid**, consistent with the line-snapshot rule (price at each round's submission, Q-405, [ADR-009](../11-adr/ADR-009-money-snapshots-append-only.md)) [Confirmed Q-305].
   - Availability is **not** re-checked for already fired/served items (the food exists).
4. **Results:** `ACCEPTED`, `ACCEPTED_WITH_CONFLICT` (conflict case created), or `REJECTED` (e.g. malformed). A rejection is never silently dropped. It becomes a conflict case that requires a manager action.
5. **Clock skew:** the server records both device `createdAt` and server receipt time. Business-day assignment uses the device's business-day ID (allocated by the agent/device at day open), not raw timestamps.

## 6. Branch Edge Agent

A small Node.js service from the monorepo (`apps/edge-agent`), one per branch ([ADR-007](../11-adr/ADR-007-offline-edge-agent.md)).

| Responsibility | Detail |
|---|---|
| LAN relay & local fan-out | Accepts the REST subset needed offline (orders, items, sessions, checks, cash payments, shifts, sold-out) and the realtime protocol ([realtime](realtime.md#6-lan-mode-through-the-edge-agent)). Routes provisional kitchen tickets to KDS rooms using the cached routing rules (FR-SYN-004, FR-KIT-015). |
| Print spooler | Renders receipts/KOTs from templates and sends ESC/POS to network/USB printers. Persistent queue, retry, status, reprint (FR-SYN-005, FR-INT-001). **Used in ONLINE mode too**, because browsers cannot open raw TCP sockets to printers. |
| Cash drawer | Drawer kick via the receipt printer (FR-INT-002) on authorized commands only |
| Local cache | Mirror of branch catalog, config, staff verifiers, open orders/sessions/checks (embedded store, e.g. SQLite [Proposed]) |
| Upstream queue | Durable queue of commands accepted in LAN_ONLY; replays on reconnect |
| Number ranges | Holds blocks of offline order numbers and hands sub-blocks to devices (section 9). Mirrors each POS register's invoice counter (section 9.1) |
| Static bundles | **Recovery path only.** Devices load the PWAs from the cloud HTTPS origin and start offline from the service-worker app-shell cache, so IndexedDB and the outbox stay in one origin. The agent keeps a copy of the bundles for re-provisioning a wiped device during an outage ([ADR-006](../11-adr/ADR-006-nextjs-frontends-static-pwa.md)) [Confirmed Q-357] |
| Health & telemetry | Heartbeat to cloud; reports queue depth, printer status and version (FR-SYN-011) |

**Deployment:**
- Runs on a **dedicated fanless mini-PC with Ubuntu Server LTS**, supplied and managed by the platform as an appliance, on UPS. It does **not** run on the POS PC, which staff restart and which takes Windows updates. A pre-imaged spare appliance per city/cluster allows a fast swap [Confirmed Q-353 · G-SITE].
- Network: one flat staff subnet; client isolation **off** on the staff SSID; a separate isolated guest Wi-Fi; DHCP reservations for the agent and printers [Confirmed Q-353 · G-SITE].
- LAN endpoint: `wss://<agent-id>.edge.<platform-domain>`. A public DNS record points to the agent's LAN IP, and the cloud obtains a publicly trusted certificate via ACME DNS-01 and delivers it to the agent (no local CA). Device pairing grants Chrome's Local Network Access permission. See [security-architecture](security-architecture.md) [Confirmed Q-357].
- Paired like a device (type `EDGE_AGENT`) with a pairing code (FR-SYN-012). Signed auto-updates come from a release channel ([deployment-and-infrastructure](deployment-and-infrastructure.md#7-edge-agent-distribution-and-updates)).
- Site prerequisite: router, switch, staff access point, edge agent, ≥ 1 POS and the KOT printers on UPS for ≥ 60 min; wired Ethernet to the router and printers; mobile-data backup router recommended [Confirmed Q-003 · G-SITE].

**Failure and failover:**

| Failure | Behaviour |
|---|---|
| Agent down, cloud up | Devices work ONLINE. Printing is unavailable → POS shows "printer service offline", receipts are queued as owed, KOT printing pauses and the print queue drains on recovery; the kitchen relies on KDS. Alert to manager and platform (NFR-OBS-002). **No direct printing from devices in R1**; mitigations are UPS, watchdog/auto-restart and the spare appliance [Confirmed Q-201]. |
| Agent and cloud down | DEVICE_ONLY (degraded). Kitchen tickets do not flow → staff fall back to handwritten tickets per the branch SOP **[Assumption R-306]** |
| Agent host reboots | Persistent queues survive; devices reconnect automatically |
| Second agent (standby) | R2 option (FR-SYN-013); R1 runs a single agent |

## 7. Conflict classes and resolution

| Class | Example | Policy | Resolution |
|---|---|---|---|
| Duplicate submission | Same command replayed via agent and device | Dedupe by idempotency key | Automatic |
| Financial facts | Cash payment recorded offline | Append-only → accept | Automatic. Reconciled at shift close. |
| Concurrent order edits | Waiter (LAN) adds items while POS (device-only) voids an item | Operations on order items are commutative where possible (add/void distinct items) and accepted. Same-item conflicts → last valid transition per state machine; losing command → conflict case | Auto + review |
| Session/table conflicts | Two devices open a session on the same table during DEVICE_ONLY | Both sessions are kept. The table shows two sessions; a manager merges or moves one (FR-DIN-005) | Review queue |
| Catalog changed during outage | Price or availability changed in admin while the branch was offline | Offline orders keep device snapshot prices; mismatches are flagged (section 5.2) | Review queue |
| Sold-out vs offline orders | Item 86'd in cloud while LAN still sold it | Accept (food was made); report it | Informational |
| Permission revoked during outage | Fired staff member used PIN offline | Accept financial facts; flag every command; alert owner | Review queue |
| Number range collision | Misconfigured range reuse | Uniqueness by (branch, business day, number) fails → server reassigns the display number and keeps the original as `offlineNumber`; receipts are already printed with the original | Auto + flag |
| Shift closed offline | Provisional Z report differs after sync | Shift moves to `PENDING_APPROVAL` if the variance changes | Manager approval |

**Manager review queue** (FR-SYN-009): a list of `ConflictCase` records (type, affected entities, both versions, suggested action), resolved in POS or admin with an audit entry. An unresolved queue blocks the business-day close (BR-SYN-019). Replayed commands are authorized as of their creation time (BR-SYN-020), and commands of staff revoked since creation are accepted but flagged (BR-SYN-021).

## 8. Offline guardrails (FR-SYN-007)

| Setting (CFG key) | Default | Purpose |
|---|---|---|
| `offline.max_hours` | 12 | After this, devices block new orders until they sync (bounds risk and staff-credential staleness) |
| `offline.allowed_payment_methods` | `[CASH, CARD_EXTERNAL, MFS_MANUAL]` | Gateway payments are impossible offline |
| `payments.mfs_manual_offline_allowed` | `true` | MFS is recorded with a mandatory TrxID and goes onto the "Payments to verify" list. The merchant's bKash/Nagad phone still receives the confirmation over mobile data [Confirmed Q-209] |
| `offline.max_discount_percent` | 10 | Lower discount ceiling without the cloud |
| — (not a setting) | — | Refunds are never executed offline; they are queued as requests (FR-SYN-007, Q-160) |
| `offline.max_open_orders_per_device` | 200 | Protects the local store |
| `offline.require_agent_for_kitchen` | `true` | Waiter warns when firing in DEVICE_ONLY |

## 9. Order number ranges (FR-SYN-006, FR-ORD-016)

- Online numbers come from the cloud sequence per (branch, business day), e.g. `1001…`.
- For offline use, the cloud pre-allocates **blocks** per business day to the edge agent (e.g. `5000–5999`), and the agent sub-allocates blocks to devices (e.g. 50 at a time). Devices always hold a small reserve for DEVICE_ONLY.
- The display format makes the offline origin visible, e.g. `A-5023` (prefix configurable) **[Proposed]**.
- Unused blocks are released at business-day close. Gaps in sequences are expected and explained in reports.
- Order numbers are **display and kitchen numbers only**. They are separate from legal invoice numbers (section 9.1).

### 9.1 Invoice numbering: per-register series (FR-SYN-006, FR-BIL-005, BR-BIL-012)

**[Confirmed Q-116 · G-TAX]** (also answers Q-307):
- Each POS register has its own invoice series `<branch code>-<register code>-<sequence>`, sequential and gap-free per register.
- The paying register issues the number **at the moment of issue, online or offline**, so every guest receives a **final** Mushak 6.3. There are no provisional receipts and no number assigned at sync.
- The counter is persisted on the device (`invoiceCounter` store) and mirrored to the edge agent. On re-pair, numbering resumes from the highest of cloud, agent and device. A lost counter starts a new sub-series (manager action, audited).
- One invoice per check [Confirmed Q-262 · G-TAX].
- Fallback if G-TAX rejects per-register series (R-502): the edge agent becomes the single branch-series issuer. If an EFD/SDC applies, the fiscal device's number governs.

## 10. Security of offline data

| Threat | Control |
|---|---|
| Stolen/lost device with cached data | Branch-scoped cache only; no other branches; minimal customer PII (phone masked except on open orders); remote revoke wipes the cache on next contact (FR-ORG-009) |
| Offline PIN brute force | PIN verifiers use a slow salted hash; lockout after N attempts locally; verifiers expire with max offline duration |
| Tampering with local store | Commands are signed with a device key (non-extractable WebCrypto key where supported) [Verify browser support]; server verifies; financial totals are revalidated on replay |
| Encryption at rest | No native shell in R1. Protection rests on: minimal data on devices (no card data, no customer PII beyond open orders, closed orders purged after sync); **OS disk encryption required** on managed devices (Android FBE default, BitLocker on Windows POS); remote revocation and wipe on next connection; WebCrypto non-extractable keys for sensitive fields (PIN verifiers) as defence in depth [Confirmed Q-159] |
| Edge agent compromise | Runs as a least-privilege service; credential stored in OS keychain/protected file; LAN API requires device tokens; **TLS on the LAN is mandatory**: WSS with a publicly trusted certificate obtained via ACME DNS-01 (NFR-SEC-007) [Confirmed Q-308] |
| Replay of old commands | Idempotency store; `monotonicSeq` gap detection; command age limit equal to max offline duration + margin |

## 11. Sync monitoring (FR-SYN-011)

| Signal | Where shown | Alert |
|---|---|---|
| Mode per device | POS status bar; admin branch view; platform dashboard (FR-PLT-010) | Branch in LAN_ONLY > 15 min → notify manager; > 2 h → notify platform support |
| Outbox depth & oldest command age | Device + admin | Oldest > 30 min after reconnect → alert (replay stuck) |
| Replay results | Admin sync view | Any `REJECTED` → manager notification |
| Open conflict cases | POS manager screen; admin | Blocks day close |
| Agent health (version, printers, disk, queue) | Admin + platform | Agent heartbeat missing 2 min while devices online → alert |

## 12. Known limitations (explicit)

1. **Browsers cannot reach raw TCP (ESC/POS port 9100) printers.** Without the edge agent, there is no silent receipt or KOT printing. This is why the agent is required for D3 and for printing generally.
2. Without the agent (DEVICE_ONLY), **devices cannot coordinate**. The kitchen gets nothing until connectivity returns.
3. Gateway/MFS payments cannot be verified offline, so cash and manual card only by default.
4. Customer-facing channels (QR, online, kiosk) are unavailable during an internet outage.
5. iOS/Safari PWA storage may be evicted under pressure. Staff devices are recommended to be Android/Windows with Chromium-based browsers ([deployment-and-infrastructure](deployment-and-infrastructure.md)) [Verify — NFR-COMP-001].

## 13. Resolved decisions (2026-12-21)

- **Q-305 — Answered:** the device snapshot always wins on replay, paid or unpaid; differences raise `PRICE_MISMATCH` and a recorded pricing variance (section 5.2).
- **Q-306 — Answered:** dedicated fanless mini-PC with Ubuntu Server LTS, supplied and managed by the platform (section 6) [Confirmed Q-353 · G-SITE].
- **Q-307 — Answered:** per-register invoice series; final numbers issued at the moment of issue, online or offline (section 9.1) [Confirmed Q-116 · G-TAX].
- **Q-308 — Answered:** TLS on the LAN is mandatory in R1, with a publicly trusted certificate via ACME DNS-01 (section 10, NFR-SEC-007) [Confirmed Q-357].

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C13 setting keys renamed to the registry names | CR-003 / APR-007 |
