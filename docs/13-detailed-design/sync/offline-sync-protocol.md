# Offline Sync Protocol (D-05)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · Baseline: [offline-and-sync](../../07-architecture/offline-and-sync.md), [ADR-007](../../11-adr/ADR-007-offline-edge-agent.md), [ADR-008](../../11-adr/ADR-008-uuidv7-idempotency.md), [ADR-011](../../11-adr/ADR-011-realtime-websocket.md), [ADR-012](../../11-adr/ADR-012-authentication-devices-pin.md), [FR-SYN](../../04-requirements/functional/FR-SYN.md), [workflow 09](../../05-workflows/09-offline-and-resync.md) · Contracts: [command-envelope.schema.json](command-envelope.schema.json), [edge-agent.asyncapi.yaml](edge-agent.asyncapi.yaml), `paths/syn.yaml` in the [API](../api/api-guide.md), [sync events](../events/event-catalog.md) · Data: [syn](../data-model/syn.md), [bil](../data-model/bil.md), [csh](../data-model/csh.md), [kit](../data-model/kit.md), [ord](../data-model/ord.md)

This document turns the baseline offline design into a build-ready protocol. **It does not change the baseline.** Where design had to choose, the choice is marked **[Design]**. Gaps are listed as CR candidates in §13.

**Scope.** POS, waiter and KDS devices, plus the branch edge agent. QR, kiosk and online ordering need the cloud; they show "temporarily unavailable" when it is unreachable (D3). R1 runs one agent per branch. A standby agent is R2 (Q-162, FR-SYN-013).

## 1. Connectivity modes

| Mode | Device reaches | Data path | What works |
|---|---|---|---|
| `ONLINE` | cloud | Device ↔ cloud REST + `/staff` socket. The agent spools print jobs and keeps a warm mirror. | Everything enabled for the branch |
| `LAN_ONLY` | agent only | Device ↔ agent: the same REST paths for the offline subset (§9.1), plus the agent's Socket.IO with the same rooms and envelope | Capability table in §1.2 |
| `DEVICE_ONLY` | neither | Device local store and outbox only | POS: orders, cash, final invoices from its own series. Waiter and KDS are degraded (BR-SYN-018). No printing. |

### 1.1 Detection and transitions (FR-SYN-002, BR-SYN-003)

- Every 10 s each device probes `GET /api/v1/health` (cloud, `core_getHealth`) and `GET https://<agent-id>.edge.<platform-domain>/health` (agent). It also watches request failures and browser online/offline events.
- One failure only triggers an immediate re-probe. **Three consecutive failures** or **one 15 s timeout** switch the mode, so the switch happens within 30 s (AC-1).
- Going back to `ONLINE` needs the cloud healthy for **30 s** (hysteresis against flapping) **and** the start of replay (§4).
- Every switch is logged locally with the time. It opens or closes a connectivity episode on the device, reported later through `syn_reportSyncStatus` into `syn.connectivity_episode`.
- The agent announces its own mode on the LAN (`agent.mode` message). A device that reaches the agent but not the cloud therefore knows whether the **agent** still has the cloud:
  - if the agent is `ONLINE`, the device's own path to the cloud is broken; the device stays `LAN_ONLY` and the agent forwards its commands upstream immediately;
  - if the agent is `LAN_ONLY`, the whole branch is offline.
- The status bar always shows the mode, the time since the last cloud sync and the pending outbox count. After reconnect it reads "Syncing (n pending)" until the outbox is empty (AC-3).
- Actions not allowed in the current mode are disabled with a reason (§7).

```mermaid
sequenceDiagram
  autonumber
  participant D as POS device
  participant A as Edge agent
  participant C as Cloud API
  loop every 10 s
    D->>C: GET /api/v1/health
    D->>A: GET /health on the agent host
  end
  Note over D,C: Internet drops
  D-xC: health fails 3 times (or one 15 s timeout)
  D->>A: health OK and agent.mode = LAN_ONLY
  D->>D: switch to LAN_ONLY, open connectivity episode, banner shows LAN_ONLY
  Note over D,A: Commands now go to the agent (same REST paths)
  Note over D,C: Internet returns
  D->>C: health OK for 30 s
  A->>C: replay agent upstream queue first (section 4)
  D->>C: flush own outbox, then report status with the closed episode
  D->>D: banner "Syncing (n pending)" until 0, then ONLINE
```

### 1.2 Capability by mode — where the flag lives

The baseline capability table ([offline-and-sync §3](../../07-architecture/offline-and-sync.md)) and FR-SYN-007 define *what* works offline. **The authoritative per-operation flag is `x-offline` in the OpenAPI contract** ([design-conventions §2](../design-conventions.md); generated operation index in [api-guide §8](../api/api-guide.md)). Each context owns its own operations:

| `x-offline` | Meaning | Who accepts the request |
|---|---|---|
| `online-only` | Needs the cloud. The device disables the action offline, with a reason. | Cloud only |
| `lan` | Also allowed in LAN_ONLY | Cloud, or the edge agent, which applies it with `packages/domain` and queues it upstream |
| `device` | Also allowed in DEVICE_ONLY | Cloud, agent, or the device itself (queued in its outbox) |

Capabilities and the flags their operations are expected to carry follow. The operationIds are from the contract ([api-guide §8](../api/api-guide.md#8-operation-index)), which is authoritative; QA fails if a name here does not exist there.

| Capability (baseline) | Expected flag | Example operationIds |
|---|---|---|
| Create, edit and submit dine-in/takeaway orders; open sessions; fire; void unsent items | `device` (waiter and KDS coordination only with the agent) | `ord_submitOrder`, `ord_addItems`, `ord_fireItems`, `ord_voidItem` |
| Void items in preparation with a cached manager PIN | `device` | `ord_voidItem` + `iam_createApproval` |
| Cash payment; card on an external terminal and MFS with a reference, both flagged for verification | `device` | `pay_recordPayment` |
| Issue the final invoice (Mushak 6.3) from the register's series | `device` | `pay_recordPayment` (issues the invoice when the check becomes fully paid) |
| Waiter capture that settles a check (only if enabled, FR-WTR-010) | ONLINE or LAN_ONLY only, never DEVICE_ONLY | `pay_recordPayment`; the invoice is numbered from the branch's default register series by the cloud or the agent (§5.2, CR-C31, pending G-TAX) |
| KDS: bump tickets and items | `device` (DEVICE_ONLY: only tickets already cached; new tickets need the agent) | `kit_bumpTicket`, `kit_bumpTicketItem` |
| KDS: receive and recall tickets | `lan` | `kit_recallTicket` |
| Sold-out toggle | `lan` (DEVICE_ONLY: local only) | `cat_setSoldOut` |
| Shift open; provisional shift close | open `device`; close `lan` | `csh_openShift`, `csh_closeShift` |
| Manual discount up to `offline.max_discount_percent` | `device` (limit checked locally and again on replay) | `ord_applyItemDiscount`, `bil_applyCheckDiscount` |
| Refund **request** (queued; approved and executed online, Q-160) | `lan` | `pay_requestRefund` |
| Refund approval/completion, payment voids, gateway/QR payments, catalog and price edits, business-day close, conflict resolution, sub-series start | `online-only` | `pay_approveRefund`, `pay_voidPayment`, `csh_closeBusinessDay`, `syn_resolveConflictCase` |
| Offline extension | `device` | `syn_extendOfflineWindow` |

**Consistency rule.** A write operation flagged `lan` or `device` must be **replay-safe**:
- it creates its aggregate with a client UUIDv7, or carries `baseVersion` (If-Match);
- its effects can be accepted as facts (BR-SYN-012).

## 2. Local stores

### 2.1 Device (IndexedDB, `packages/offline`; FR-SYN-001, BR-SYN-001/002)

| Store | Contents | Sync stream / source | Retention on device |
|---|---|---|---|
| `catalog` | Published catalog version of the branch, with availability, prices, tax rules and calculator version | `CATALOG`, `AVAILABILITY` | Latest version only |
| `config` | Effective configuration snapshot + `config_version` | `CONFIG` | Latest |
| `staff` | Staff allowed on this device: id, display name, permissions and limits, **PIN verifiers** (salted slow hash, wrapped with a non-extractable WebCrypto key) | `STAFF` | Expires at the offline deadline (§7). Revoked users are removed on the next sync. |
| `floor`, `orders` | Floors, tables, open sessions, open orders, checks and tickets; today's closed ones for reprint | `OPEN_ORDERS` + realtime | Current and previous business day; closed rows purged after sync |
| `outbox` | Command envelopes (§3) | — | Until acknowledged (`highestAppliedSeq`) |
| `numberLeases` | Order-number leases held (§5.1) | `syn_allocateNumberLease` | Released at day close |
| `invoiceCounter` | POS only: this register's active series (`invoiceSeriesId`, prefix, sub-series) and last issued seq | `syn_getInvoiceCounterState` | Never decremented |
| `printQueue` | DEVICE_ONLY "receipt owed" documents | — | Until printed through the agent |
| `meta` | Device id, sync cursors per stream, last-online time, app version, open connectivity episode, offline deadline (`maxUntil`) | — | — |

There is no card data, and no customer PII beyond what open orders show (Q-159). Managed devices must use OS disk encryption (Android FBE, BitLocker).

### 2.2 Edge agent (embedded SQLite on the appliance)

| Store | Contents |
|---|---|
| Mirror | Catalog, config, staff verifiers, floor and open orders/sessions/checks/tickets of the branch. Kept warm while ONLINE from the `/edge` events and from `syn_pullChanges`. |
| Upstream queue | Commands accepted in LAN_ONLY (own and relayed), in arrival order, with `agentAppliedAt` |
| Event log | Events the agent produced in LAN_ONLY (agent `eventId`s, provisional versions), for devices that reconnect to it |
| Leases | The agent's parent lease per business day and its sub-leases to devices |
| Invoice-counter mirror | Last issued seq per register series, as reported by each POS |
| Print spool | Jobs by `dedupeKey` with status and attempts (§9.3) |
| Credentials | Device token, TLS key pair and certificate (OS-protected files) |

## 3. Command envelope and outbox (FR-SYN-003, BR-SYN-004/005)

1. **Single code path.** Every mutating action, online or offline, is first written to the outbox as a command envelope ([command-envelope.schema.json](command-envelope.schema.json)). The UI confirms only after the write is durable (EC-008).

   | Field | Rule |
   |---|---|
   | `commandId` | UUIDv7 = the HTTP `Idempotency-Key` |
   | `type` | The OpenAPI operationId |
   | `payload` | The request body of that operation |
   | `seq` | Gap-free and monotonic per device, starting at 1 at pairing |
   | `baseVersion` | The aggregate version the device saw (null for creates) |
   | `aggregate` | The main aggregate (client UUIDv7 for creates) |
   | `dependsOn` | Causal predecessors, e.g. pay after settle |
   | `userId`, `deviceUserSessionId` | The PIN session at creation |
   | `approvalId` | The manager override |
   | `businessDayId` | Assigned by the device or agent at day open; never derived from the clock (EC-058) |
   | `deviceTotals` | The printed snapshot |
   | `connectivityMode`, `appVersion` | — |
   | `signature` | Optional |
2. **ONLINE.** The outbox drains at once: each command is sent as its plain HTTP request with `Idempotency-Key = commandId`, and the response is stored. Commands leave the outbox only after a final answer: a 2xx response, or an outcome from the replay endpoint.
3. **LAN_ONLY.** The device sends the same HTTP request to the agent. The agent:
   1. checks the device token (only active devices of its branch, BR-SYN-006);
   2. applies the command with the same `packages/domain` version as the cloud (BR-SYN-007): pricing, state transitions, routing;
   3. assigns an offline order number if needed (§5.1);
   4. stores the command in its upstream queue with `relayedByAgentId` and `agentAppliedAt`;
   5. answers the device;
   6. pushes events to the LAN rooms.

   The device marks the command as *relayed* but keeps it until the cloud has acknowledged it, which the device sees after reconnect through `highestAppliedSeq`.
4. **DEVICE_ONLY.** The device applies the command to its local store with `packages/domain` and queues it.
5. **Device returns from DEVICE_ONLY to LAN_ONLY.** The device uploads its queued commands to the agent (`syn_uploadCommands`, `x-offline: lan`). The agent applies the ones that coordinate the branch (tickets, table states) and queues them upstream.

```mermaid
sequenceDiagram
  autonumber
  participant W as Waiter tablet
  participant A as Edge agent
  participant K as Grill KDS
  participant P as KOT printer
  participant C as Cloud API
  Note over A,C: LAN_ONLY - cloud unreachable
  W->>W: write command to outbox (commandId, seq 412)
  W->>A: POST /api/v1/orders/{id}:submit with Idempotency-Key = commandId
  A->>A: validate device token, apply packages/domain, number A-5023 from lease
  A->>A: append to upstream queue (VIA_AGENT, agentAppliedAt)
  A-->>W: 201 order (provisional versions)
  A->>K: event kitchen.ticket.created in room t:b:st (provisional)
  A->>P: ESC/POS KOT, job dedupeKey KOT:ticket:1
  P-->>A: printed
  A->>W: print.job.status PRINTED in room t:b
  Note over A,C: Internet returns
  A->>C: POST /api/v1/sync/commands:upload (agent queue, batches of 100)
  C-->>A: outcomes per command
  W->>C: POST /api/v1/sync/commands:upload (own outbox)
  C-->>W: DUPLICATE for seq 412, highestAppliedSeq 412
  W->>W: drop commands up to 412 from outbox
```

## 4. Replay (FR-SYN-008, BR-SYN-012/013/020/021)

### 4.1 Order

1. **The agent replays first.** On reconnect the agent uploads its upstream queue before devices flush anything. Agent-applied commands therefore reach the cloud before device-only commands for the same aggregate. Devices delay their own flush until the agent reports `replayStatus = IDLE` or 60 s have passed, whichever comes first.
2. **Batches.** ≤ 100 commands per `syn_uploadCommands` request, ordered by `(deviceId, seq)`. A batch may mix devices only when the agent sends it.
3. **Per device in `seq` order.** The cloud processes commands per device strictly in `seq` order. Different devices are processed in parallel, except that commands on the **same aggregate** are serialised by `received order`, then `createdAt`, then `commandId`.
4. **Gaps.** If `seq` n is missing, every later command of that device is answered `DEFERRED` with `missingFrom = n` (409 `SYNC_SEQUENCE_GAP` only if *all* of them are deferred). The device re-sends from n. A gap older than 30 min raises `sync.replay.stalled`. If a manager declares the commands lost (device destroyed), the gap is closed with a `REJECTED_COMMAND` case.
5. **`dependsOn`** is honoured inside the same device's sequence: a dependency missing on the cloud defers the command.

### 4.2 Processing one command

```mermaid
sequenceDiagram
  autonumber
  participant U as Uploader (agent or device)
  participant S as Sync intake
  participant L as syn.device_command_log
  participant H as Command handler (ord, bil, pay, csh, kit)
  participant Q as syn.conflict_case
  U->>S: command (commandId, seq, type, payload)
  S->>L: lookup commandId
  alt already logged with same payload hash
    L-->>S: stored outcome
    S-->>U: DUPLICATE with the stored response
  else same commandId, different payload hash
    S-->>U: REJECTED IDEMPOTENCY_KEY_REUSED and REJECTED_COMMAND case
  else new
    S->>S: device revoked before createdAt or createdAt after the offline deadline?
    alt yes
      S->>Q: REJECTED_COMMAND (REVIEW)
      S->>L: log REJECTED
      S-->>U: REJECTED
    else no
      S->>H: run operation type with replayed=true, actor permissions as of createdAt
      H->>H: recompute prices with the rules version used, keep the device snapshot
      H-->>S: result and discrepancies
      S->>Q: one case per discrepancy (PRICE_MISMATCH, LIMIT_EXCEEDED, REVOKED_ACTOR, ...)
      S->>L: log APPLIED or APPLIED_WITH_CONFLICT (same transaction as the effects)
      S-->>U: outcome, stored response, conflictCaseIds
    end
  end
```

- **Exactly once.** The command's effects, its `syn.device_command_log` row, the outbox events and the idempotency record commit in **one transaction** (SI-SYN-01). A retry of the same commandId returns the stored outcome and response (EC-059, FR-SYN-008 AC-3).
- **Facts are accepted** (BR-SYN-012): orders taken, items fired, cash collected and invoices issued are never rejected for business reasons on replay. Discrepancies become conflict cases (§6). `REJECTED` is reserved for:
  - a malformed command;
  - a device that was already revoked when the command was created;
  - a command created after the offline deadline;
  - a command that is impossible (e.g. one that targets an aggregate that never existed).
- **Authorization as of `createdAt`** (BR-SYN-020): permissions and limits are taken from the role assignment history at `createdAt`. `createdAt` is bounded by the episode start and the offline deadline. Actors revoked since then are accepted and flagged with REVOKED_ACTOR, one case per command (BR-SYN-021).
- **Pricing** (Q-305, FR-SYN-008 AC-5): the server recomputes the totals with the pricing snapshot the device used (`deviceTotals.rulesVersion`) and with the snapshot effective at `createdAt`.
  - A difference beyond the rounding tolerance keeps the **device snapshot**, records the pricing variance on the order, and opens `PRICE_MISMATCH` with `variance` = device − server.
- **Times** (BR-SYN-013): `client_created_at` and `received_at` are both stored, and the domain rows carry `occurred_at` = device time. Business-day assignment uses the envelope's `businessDayId`.
- **Results.** The outcomes are `APPLIED`, `DUPLICATE`, `APPLIED_WITH_CONFLICT`, `REJECTED` and `DEFERRED`. Any `REJECTED` notifies the manager (`sync.command.rejected`).

### 4.3 Retries, backoff, poison commands

| Situation | Uploader behaviour |
|---|---|
| Network error, 429, 5xx | Retry the **same batch** with the same `Idempotency-Key`. Exponential backoff 1 s → 2 → 4 … capped at 60 s, with ±20 % jitter. 409 `REQUEST_IN_PROGRESS`: wait `Retry-After`. |
| 426 `UPGRADE_REQUIRED` | Stop uploading and update the app at the next safe point. The queue is kept, and the next release must accept N-1 envelopes (NFR-UPG-002). |
| Per-command `REJECTED` | Drop it from the outbox. The case is in the review queue, and the device shows it to the user who created it. |
| Per-command `DEFERRED` | Re-send from `missingFrom` |
| Same command fails with an unexpected server error 3 times | The server converts it to `REJECTED` (`SYNC_POISON_COMMAND` result code, REJECTED_COMMAND case), so one bad command never blocks a device's whole queue. The commands after it on the same aggregate are deferred until a manager resolves the case. Other aggregates continue. |
| Outbox oldest > 30 min after reconnect | `sync.replay.stalled` → SYNC_STUCK notification and platform alert |

Target: 1,000 queued commands of a branch are applied or turned into conflicts within NFR-OFF-002 (FR-SYN-008 AC-1). When a backlog reaches zero, `sync.replay.completed` lets reporting refresh the affected business days (AC-4).

## 5. Numbering

### 5.1 Order numbers: leases (FR-SYN-006, FR-ORD-016, BR-SYN-009, BR-ORD-023/024)

- **ONLINE.** The cloud counter per (branch, business day) issues order numbers, and leased ranges are skipped. No lease is used.
- **At business-day open** (and whenever a lease falls below 20 % left) the cloud allocates:
  - **agent lease**: 1,000 numbers, e.g. 5000–5999;
  - **POS reserve** for DEVICE_ONLY: 200 numbers per POS.
  All go through `syn_allocateNumberLease` and emit `sync.number_lease.allocated`, which ORD consumes.
- **In LAN_ONLY** the agent hands out numbers from its lease for orders it applies. For devices that may fall back to DEVICE_ONLY it sub-leases blocks of 50 inside its own lease (`parentLeaseId`). Sub-leases are replayed like commands.
- **Display.** The display number is prefixed so the offline origin is visible, e.g. `A-5023` (`displayPrefix`).
- **Exhausted lease** (EC-061): the device uses the device-prefixed fallback `P1-0001`, which is unique by construction, warns the user and logs the event. Staff see a warning at 10 % left.
- **Unused numbers** are released at day close. Gaps are expected and explained in reports.
- **Order numbers are never renumbered on replay** (AC-3) and are never invoice numbers.

```mermaid
sequenceDiagram
  autonumber
  participant C as Cloud
  participant A as Edge agent
  participant P as POS-1
  C->>A: day open - lease 5000-5999 (syn_allocateNumberLease)
  C->>P: day open - DEVICE_ONLY reserve 6000-6199
  Note over A,P: LAN_ONLY
  A->>A: orders via agent get A-5000, A-5001, A-5002
  P->>A: request sub-lease of 50
  A-->>P: sub-lease 5100-5149 (parentLeaseId = agent lease)
  Note over P: DEVICE_ONLY - uses 5100.. then the reserve 6000..
  P->>P: reserve exhausted - fallback P1-0001 and warning
  Note over C,P: Reconnect
  A->>C: replay orders and the sub-lease
  P->>C: replay orders with their numbers (no renumbering)
  C->>C: day close releases unused numbers
```

### 5.2 Invoice numbers: per-register series (FR-SYN-006 AC-4–6, BR-BIL-012, Q-116 · G-TAX)

- **Issue.** The **paying register** issues the final number at the moment of issue, online or offline, from its own series `<branch>-<register>-<seq>` (e.g. `DHK1-R2-000418`).
  - **Online**: the API takes the next number under a row lock on `bil.invoice_series`.
  - **Offline**: the POS takes it from its persisted `invoiceCounter`.
  - Either way the guest gets a **final** Mushak 6.3, with no provisional numbers and no renumbering.
- **Mirror.** After every offline issue the POS calls `syn_reportInvoiceCounters` (queued in DEVICE_ONLY). In LAN_ONLY the agent keeps the mirror and forwards it later. `syn.invoice_counter_mirror` only moves forward.
- **Resume after reset or re-pair** (AC-5). The POS calls `syn_getInvoiceCounterState`; numbering resumes at `max(cloudSeq, agentSeq, deviceSeq) + 1`. In LAN_ONLY the agent answers from its mirror.
- **Sync.** Invoices arrive as facts with their numbers. The cloud raises `last_issued_seq` to the maximum, then:
  - a hole opens a `GAP` exception, which auto-resolves when the missing invoice arrives;
  - a number the cloud already holds (e.g. a device restored from a backup) is stored with `is_number_conflict`, opens a `DUPLICATE` exception in `bil.invoice_number_exception` and a `NUMBER_COLLISION` REVIEW case. That blocks Z close and day close.
- **Lost counter** (AC-6). If cloud, agent and device cannot establish the counter (state `COUNTER_LOST_BLOCKED`), the register cannot issue. A manager closes the series as `COUNTER_LOST` and starts a new sub-series, online and audited (BIL operation, `online-only`).
  - The prefix gains `-S<n>` (e.g. `DHK1-R2-S2-000001`); the exact format is confirmed at G-TAX (CR-C10).
  - Meanwhile the guest pays at another register.
- **Settlement without a paying register** **[Pending G-TAX — CR-005, CR-C31]**. A waiter device has no register and no invoice counter. A waiter capture is therefore accepted only in ONLINE or LAN_ONLY, never in DEVICE_ONLY. When it makes the check PAID, the invoice takes the next number of the **branch's default register series**: the active POS register with the lowest code (e.g. `DHK1-R1-…`), numbered by the cloud under the row lock (ONLINE) or by the agent from its counter mirror (LAN_ONLY), and reported to the register's POS like any mirror update. A write-off that settles a check (`bil_writeOffCheck`, online-only) uses the same series. After a lost counter that series continues as the sub-series `<branch>-<register>-S<n>-<seq>` (e.g. `DHK1-R1-S2-000001`), as for any register. Confirmed at G-TAX together with CR-C10.
- **Fallback** if G-TAX rejects per-register series (R-502): the agent becomes the single branch issuer (`issuer_kind = EDGE_AGENT`). Devices then request the number from the agent, and DEVICE_ONLY cannot issue invoices. The protocol is otherwise unchanged.

```mermaid
sequenceDiagram
  autonumber
  participant P as POS-2
  participant A as Edge agent
  participant C as Cloud
  Note over P: offline, last issued DHK1-R2-000417
  P->>P: settle check, issue DHK1-R2-000418, print final Mushak 6.3
  P->>A: syn_reportInvoiceCounters (418)
  A->>A: mirror 418
  Note over P: device reset and re-pair
  P->>C: syn_getInvoiceCounterState
  C->>C: max(cloud 418, agent 420, device none) = 420
  C-->>P: nextSeq 421
  alt no source can be trusted
    C-->>P: COUNTER_LOST_BLOCKED
    P->>P: block issuing, show "start new sub-series (manager)"
  end
```

## 6. Conflict matrix (FR-SYN-009, BR-SYN-019, CR-C14)

**Severity rules.**
- `INFO` cases can be bulk-acknowledged (`syn_acknowledgeConflictCases`).
- `REVIEW` cases need `syn_resolveConflictCase` with a note.
- Any case with money involved is REVIEW.
- **Every OPEN case blocks business-day close**, including INFO cases until they are acknowledged (BR-SYN-019, Q-404).
- Each resolution is audited, and corrective actions are normal commands of the owning context linked as `resolutionCommandId`.

| # | Situation | Source | Detected on replay by | Outcome | Case (severity) | Resolved by |
|---|---|---|---|---|---|---|
| 1 | Same command delivered twice (agent and device, or a retried batch) | EC-059, EC-001, FR-SYN-008 AC-3 | `commandId` in the command log | DUPLICATE, stored response returned | — | Automatic |
| 2 | Kitchen ticket created by the agent and again on replay, or by two devices | EC-006 | `uq_kitchen_ticket_fire_key` (order, fire_no, station); print `dedupe_key` | Upsert, no second ticket or KOT | — | Automatic |
| 3 | Cash payment taken offline | EC-007, BR-SYN-012 | — | Accepted fact; enters shift expected cash | — | Automatic (reconciled at shift close) |
| 4 | Card (external terminal) or MFS recorded offline with a reference | FR-SYN-007 AC-4/5, Q-209 | `is_verification_required` | Accepted; listed in "Payments to verify" | UNVERIFIED_PAYMENT (REVIEW, money) | Cashier/manager verifies against the slip or MFS statement (`pay.payment_verification`); a dispute → CORRECTED |
| 5 | Power loss mid-order or mid-payment | EC-008 | Same `commandId` re-sent after restart | APPLIED or DUPLICATE | — | Automatic |
| 6 | Price changed in the cloud while offline | EC-060, FR-SYN-008 AC-5, Q-305 | Server recomputation ≠ `deviceTotals` | Device snapshot kept; variance recorded | PRICE_MISMATCH (REVIEW, money) | Branch manager: ACCEPTED (normal) or ESCALATED |
| 7 | Item sold out in the cloud, sold on the LAN | FR-SYN-008 AC-2 | Availability at `createdAt` | Accepted (the food was made) | AVAILABILITY_MISMATCH (INFO) | Manager bulk-acknowledges |
| 8 | Same order edited offline and online, commutative (add/void different items) | EC-062 | `baseVersion` < current, disjoint items | Applied in seq/time order | — | Automatic |
| 9 | Same order item edited offline and online, not commutative (e.g. void vs. serve) | EC-062 | `baseVersion` mismatch on the same item | Last valid transition per state machine wins; the losing command is recorded | CONCURRENT_EDIT (REVIEW; money if a voided item was paid) | Manager: ACCEPTED or CORRECTED (corrective void/re-add) |
| 10 | Same table opened as two sessions (two devices in DEVICE_ONLY, or offline vs. online) | EC-062, offline-and-sync §7 | Two OPEN sessions on one table | Both kept; the table shows two sessions | SESSION_CONFLICT (REVIEW) | Manager merges or moves one (FR-DIN-005) → MERGED |
| 11 | Discount above the offline limit, or above the actor's limit at `createdAt` | FR-SYN-009 AC-1/AC-4 | Limit check as of `createdAt` | Accepted fact | LIMIT_EXCEEDED (REVIEW, money) | Manager approves (ACCEPTED) or CORRECTED |
| 12 | Actor's role or user revoked during the outage | FR-SYN-009 AC-3, BR-SYN-021, CAND-17 | Role history at `createdAt` vs. now | Accepted, `is_actor_revoked` | REVOKED_ACTOR (REVIEW), one per command, names the user | Owner or manager |
| 13 | Device revoked **before** the command was created; lost device | EC-021, FR-ORG-009 | Device status history | REJECTED (quarantined) | REJECTED_COMMAND (REVIEW) | Manager decides whether to re-enter the facts |
| 14 | Command impossible in the cloud (e.g. session already closed and settled) | FR-SYN-009 | Handler state check | REJECTED with the handler's code (e.g. `SESSION_CLOSED`) | REJECTED_COMMAND (REVIEW) | Manager re-enters on another check, or discards |
| 15 | Two orders for the same table with identical items within 1 min | FR-SYN-009 | Post-replay heuristic | Both accepted | DUPLICATE_SUSPECT (REVIEW) | Manager voids one (CORRECTED) or keeps both (ACCEPTED) |
| 16 | Invoice number already held, or a hole in a register's series | FR-SYN-006, BR-BIL-012 | `bil` series check | Stored unchanged (`is_number_conflict`), GAP/DUPLICATE exception | NUMBER_COLLISION (REVIEW, money) | Manager explains, after tax-advisor guidance (G-TAX); blocks Z and day close |
| 17 | Order number collision (misconfigured lease reuse) | offline-and-sync §7 | `uq_order_no` (branch, day, number) | Accepted; ORD assigns a suffixed display number; the printed number stays on the ticket | NUMBER_COLLISION (INFO) | Manager acknowledges |
| 18 | Shift closed offline; the server recomputation differs from the provisional Z | csh SI-CSH-06, offline-and-sync §7 | Expected cash recomputed on sync | Shift → `PENDING_APPROVAL` | SHIFT_RECONCILIATION (REVIEW, money) | Manager approves the variance |
| 19 | Device clock skewed by hours | EC-058 | `clockOffsetMs`; `createdAt` outside the episode | Ordering by `seq`, business day from `businessDayId`; for the deadline check, an implausible `createdAt` is replaced by the episode-bounded time | — (device warning on the dashboard) | Admin fixes the clock |
| 20 | Commands created after the offline deadline (tampered or skewed) | EC-063, BR-SYN-011 | `createdAt` > `max_until` + extensions | REJECTED (`SYNC_COMMAND_TOO_OLD`) | REJECTED_COMMAND (REVIEW) | Manager |
| 21 | Branch offline for hours, full LAN operation | EC-024, NFR-OFF-001/002 | — | Ordered replay (§4) | Cases as above | — |
| 22 | KDS crashes or loses power | EC-038 | — | KDS reloads its station queue from the agent (`syn_pullChanges` OPEN_ORDERS); the station falls back to KOT printing | — | Automatic |
| 23 | Printer fails after payment; paper out mid-ticket | EC-005, EC-040, FR-SYN-005 | Print job FAILED | The sale is complete; the job retries, is printed in full with a "REPRINT" marker when output was partial, and alerts after the threshold | — | Staff fix the printer; the queue drains |
| 24 | Agent down, cloud up | EC-056 (R2 test), offline-and-sync §6 | Agent heartbeat missing | Devices stay ONLINE; printing pauses; receipts owed; KDS still gets tickets from the cloud | — | Alert to manager and platform; spare appliance |
| 25 | Cloud and agent both down | EC-057 (R2 test) | — | DEVICE_ONLY within guardrails; no printing in R1 | Cases on replay as above | — |
| 26 | Order-number lease exhausted | EC-061 | — | Device-prefixed fallback, warning | — | Automatic |

26 rows. They cover 11 conflict kinds and 17 ECs: 001, 005, 006, 007, 008, 021, 024, 038, 040, 056, 057, 058, 059, 060, 061, 062, 063. All 13 offline-tagged ECs are included.

```mermaid
sequenceDiagram
  autonumber
  participant S as Sync intake
  participant Q as Review queue
  participant N as Notifications
  participant M as Branch manager
  participant X as Cash (day close)
  S->>Q: conflict case OPEN (sync.conflict.raised)
  Q->>N: CONFLICT_RAISED to manager role
  M->>X: try business-day close
  X->>Q: any OPEN case for the day?
  Q-->>X: yes
  X-->>M: blocked - link to the review queue
  M->>Q: bulk-acknowledge INFO cases
  M->>Q: resolve REVIEW cases with notes (corrections as normal commands)
  Q->>X: sync.conflict.resolved (remainingOpen 0)
  M->>X: close business day - allowed
```

## 7. Offline guardrails (FR-SYN-007, BR-SYN-010/011, EC-063)

| Setting ([seed](../data-model/seed.md)) | Default | Enforced |
|---|---|---|
| `offline.max_hours` | 12 | Device and agent: after the deadline, new orders are blocked unless a manager extends it. Cloud: commands created later are REJECTED (§6 row 20). |
| `offline.max_discount_percent` | 10 | Device and agent block anything above it, even with a manager PIN (AC-2). The cloud re-checks it (LIMIT_EXCEEDED). |
| `offline.allowed_payment_methods` | CASH, CARD_EXTERNAL_MANUAL, MFS_MANUAL | Other methods are disabled with "Not available offline" |
| `payments.mfs_manual_offline_allowed` | true | MFS needs a TrxID (AC-5) and is flagged for verification |
| `offline.max_open_orders_per_device` | 200 | Protects the local store |
| `offline.require_agent_for_kitchen` | true | The waiter warns when firing in DEVICE_ONLY: "Kitchen not reachable, tell the kitchen manually" |
| — | — | Refunds, payment voids, gateway/QR payments, catalog/price edits and day close are always `online-only` (BR-SYN-010). A refund *request* is accepted in LAN mode (`pay_requestRefund`, `lan`) and queued; approval and completion run online (Q-160). |

**Deadline.** `maxUntil` = episode start + `offline.max_hours` + extensions. The device keeps it in `meta`. At 80 % of the window the agent and the devices raise `OFFLINE_LIMIT_APPROACHING`. Staff PIN verifiers also expire at `maxUntil`, which bounds how stale credentials can get.

**Extension.** A manager enters a PIN on the device; it is verified locally against the cached verifier (role must hold `sync.offline.extend`). This produces an approval and an `syn_extendOfflineWindow` command (`x-offline: device`, ≤ 24 h per extension, audited). The command is replayed idempotently by `extensionId`, and on sync the cloud emits `sync.offline.extended`.

```mermaid
sequenceDiagram
  autonumber
  participant P as POS
  participant M as Manager
  participant C as Cloud
  P->>P: 80 percent of offline window - OFFLINE_LIMIT_APPROACHING banner
  P->>P: deadline reached - new orders blocked
  M->>P: PIN (verified against cached verifier, permission sync.offline.extend)
  P->>P: approval + command syn_extendOfflineWindow (+6 h), new maxUntil
  Note over P,C: later, on reconnect
  P->>C: replay extension (idempotent by extensionId)
  C->>C: syn.offline_extension row, audit entry, sync.offline.extended
```

> **Note (D05-1, resolved by CR-003).** EC-063 says core ordering and cash *keep working* past the maximum duration (only discounts, refunds and non-cash are blocked). FR-SYN-007 AC-3 and BR-SYN-011 block new orders unless a manager extends. This protocol follows FR-SYN-007 (the requirement); EC-063 was aligned by CR-003.

## 8. Catch-up pull (FR-SYN-010, BR-SYN-015)

- **Streams:**
  - `CATALOG` (published catalog version per branch);
  - `CONFIG` (= `cfg.config_version`);
  - `AVAILABILITY` (high-frequency sold-out stream);
  - `STAFF` (verifiers and permissions);
  - `OPEN_ORDERS`;
  - `NOTIFICATIONS`.
  Versions are monotonic per branch.
- **Triggers:** realtime hints (`catalog.version.published`, `config.settings.changed`, `agent.directive PULL_STREAM`), every reconnect, and every 5 min.
- **Pull:** `syn_pullChanges(stream, since = cursor)` in pages until `hasMore = false`. The device applies the changes in one local transaction, then reports the new cursor through `syn_reportSyncStatus`.
- **Snapshot:** if `since` is older than the retained history (default 2 days), the answer is 410 `SYNC_SNAPSHOT_REQUIRED`. The device then calls `syn_getSnapshot`, checks the `sha256`, replaces the store and resets the cursor with `isFullSnapshot` (AC-2).
- **Cursors never go backwards** (`syn.guard_cursor_forward`). A device never applies an older version over a newer one.
- **Realtime gaps:** an event whose `aggregate.version` is greater than local + 1 marks the entity stale, and the device refetches it (realtime §4). In LAN_ONLY, the agent's provisional versions are replaced after reconciliation: the agent emits the cloud versions, and devices refetch the affected entities.
- **The agent caches every stream.** In LAN_ONLY it serves `syn_pullChanges` and `syn_getSnapshot` from its mirror, so a sold-out set on the POS reaches the waiter and the KDS through the agent (AC-3).

```mermaid
sequenceDiagram
  autonumber
  participant D as Device
  participant C as Cloud
  C-->>D: realtime catalog.version.published (version 18)
  D->>C: GET /api/v1/sync/streams/CATALOG/changes?since=17
  alt history available
    C-->>D: changes 17 to 18, hasMore false
    D->>D: apply in one local transaction
  else cursor too old (offline 2 days)
    C-->>D: 410 SYNC_SNAPSHOT_REQUIRED
    D->>C: GET /api/v1/sync/streams/CATALOG/snapshot
    C-->>D: snapshot version 18 with sha256
    D->>D: verify digest, replace store
  end
  D->>C: POST /api/v1/sync/status:report (CATALOG applied 18)
```

## 9. Edge agent

### 9.1 LAN API subset (FR-SYN-004)

- The agent serves, under the same paths and contract:
  - every operation flagged `x-offline: lan` or `device`;
  - the reads devices need offline (open orders, sessions, checks, tickets, floor);
  - `syn_pullChanges` and `syn_getSnapshot` from its mirror;
  - `syn_uploadCommands`, `syn_allocateNumberLease` (sub-leases), `syn_reportInvoiceCounters` and `syn_getInvoiceCounterState`.
- Anything else returns 503 `SERVICE_UNAVAILABLE` with the reason "needs the cloud".
- Only active, paired devices of the agent's branch are accepted: the device token is checked against the mirrored device list, and revoked devices are refused immediately (AC-3).
- While the agent is **ONLINE** it does not apply commands. It forwards anything it receives to the cloud, spools print jobs and keeps the mirror warm.

### 9.2 Local realtime fan-out
The agent serves Socket.IO namespace `/staff` with the cloud's rooms (`t:b`, `t:b:st`, `t:b:tbl`, `t:b:user`) and the same envelope ([edge-agent.asyncapi.yaml](edge-agent.asyncapi.yaml)).
- Devices keep a **standby connection** to the agent while ONLINE, so failover is instant.
- Events produced in LAN_ONLY carry agent `eventId`s and provisional versions. They are kept in the agent's event log so reconnecting devices can catch up.
- Commands never travel over the socket (realtime §1).

### 9.3 Print-job protocol (FR-SYN-005, BR-SYN-008, BR-KIT-008/009)

| Step | Rule |
|---|---|
| Create | Print jobs are `kit.print_job` rows, created by the cloud (ONLINE) or by the agent (LAN_ONLY, `spooled_by_agent_id`). Identity is the deterministic `dedupeKey` = `kind:source_id:source_version[:reprint:n]`. |
| Deliver | ONLINE: the cloud pushes `print.job.queued` on `/edge`. On reconnect the agent also pulls pending jobs (KIT operation, example `kit_listPrintJobs`). A job whose `dedupeKey` is already in the spool is ignored. |
| Print | Render the template (Bangla as raster per `org.printer.bangla_render_mode`) → ESC/POS → TCP 9100 or USB. States: QUEUED → SENT → PRINTED, or FAILED → QUEUED (retry). |
| Retry | Backoff 2 s, 5 s, 10 s, then every 30 s. After **3** failures (≈ 20 s) `alert = true` goes to POS and KDS ("Kitchen printer not responding", AC-1) and `kitchen.print_job.failed` is raised. If a backup printer is configured, the job is rerouted after the alert. A KOT failure never blocks the order. |
| Partial output | If the printer faulted mid-job (paper out), the retry prints the full document with a **"REPRINT"** marker (EC-040). It is the same job, so it is not counted as a manual reprint. |
| Manual reprint | A new job with `isReprint`, `reprintNo` and the requesting user, printed "REPRINT n" and audited (AC-3, FR-BIL-009). Legal copy numbering is `bil.receipt_print_log`. |
| Status | The agent publishes `print.job.status` to `t:b` and reports the status to the cloud (KIT operation, example `kit_reportPrintJob`; queued while LAN_ONLY) |
| Drawer | Drawer kick goes through the receipt printer, on authorized commands only (FR-INT-002) |
| Training | Training jobs carry a TRAINING watermark |

```mermaid
sequenceDiagram
  autonumber
  participant C as Cloud
  participant A as Edge agent
  participant P as Kitchen printer
  participant D as POS and KDS
  C->>A: print.job.queued (dedupeKey KOT:ticket:1)
  A->>A: spool unless dedupeKey already known
  A->>P: ESC/POS over TCP 9100
  P--xA: no response (paper out)
  A->>A: retry 2 s, 5 s, 10 s
  A->>D: print.job.status FAILED alert true
  A->>C: report status FAILED, kitchen.print_job.failed
  Note over P: staff reload paper
  A->>P: full KOT with REPRINT marker
  P-->>A: OK
  A->>D: print.job.status PRINTED
  A->>C: report status PRINTED
```

### 9.4 Pairing, certificate and Local Network Access (FR-SYN-012, NFR-SEC-007, Q-357)

```mermaid
sequenceDiagram
  autonumber
  participant S as Platform support
  participant C as Cloud
  participant A as Agent appliance
  participant R as Public DNS
  participant L as ACME CA
  participant D as POS browser
  S->>C: create EDGE_AGENT device slot, one-time pairing code (ORG)
  A->>C: exchange pairing code + device key, receive device token (ORG pairing)
  A->>A: generate TLS key pair locally
  A->>C: syn_requestAgentCertificate (CSR for agent-id.edge.platform-domain)
  A->>C: syn_reportAgentTelemetry (LAN IP)
  C->>R: A record agent-id.edge -> LAN IP
  C->>L: ACME order, DNS-01 challenge
  C->>R: TXT _acme-challenge.agent-id.edge
  L-->>C: certificate chain
  C-->>A: agent.directive CERTIFICATE_READY
  A->>C: syn_getAgentCertificate
  A->>A: install, serve wss://agent-id.edge.platform-domain
  A->>C: syn_getSnapshot for every stream (AC-1)
  D->>D: at device pairing, Chrome Local Network Access prompt granted for the agent host
  D->>A: wss handshake with device token (standby connection)
```

- **Key and certificate.** The private key never leaves the agent. The cloud renews the certificate when fewer than 30 days remain (`certificateRenewalDue` in the telemetry acknowledgement), and the agent hot-reloads TLS.
- **DNS rebinding check.** The site survey checks that the router does not block public DNS answers containing private IPs (security-architecture §transport). If it does, the documented local-DNS override applies.
- **LNA.** The LNA permission state per device is reported in `org.device_status.lna_permission_state`. A DENIED state blocks LAN mode and appears on the go-live checklist.

### 9.5 Agent updates (FR-SYN-012, BR-SYN-017)

- **Staged rollout.** Releases (`syn.agent_release`) are signed and roll out in stages (CANARY → PILOT → STABLE). A release is offered through the telemetry acknowledgement (`updateOffered`) or `agent.directive UPDATE_OFFERED`. The agent fetches it with `syn_getAgentUpdateOffer`.
- **Verification.** The agent checks `artifactSha256` and the signature against a **platform key pinned in its image**. An unknown key or a bad signature → `REFUSED` (AC-2).
- **Install conditions.** The update installs only when the upstream queue and the print spool are empty, outside peak hours, and after `scheduledAfter`.
- **Install.** The agent installs side by side and runs a health check: API, sockets, spooler, DB migration, cloud reachability, within 60 s. If the check fails it rolls back to the previous version (`ROLLED_BACK`, AC-3).
- **Reporting.** Every state is reported with `syn_reportAgentUpdateStatus`. A failure emits `sync.agent_update.failed`.
- **Manual schedule.** Support can schedule an update manually with `syn_scheduleAgentUpdate`.

### 9.6 Agent down or replaced

| Failure | Behaviour |
|---|---|
| Agent down, cloud up | Devices stay ONLINE; KDS gets tickets from the cloud. Printing pauses, receipts are owed and KOTs queue in the cloud (`kit.print_job` QUEUED). Alert after 2 min without a heartbeat. The queue drains when the agent returns, deduped by `dedupeKey`. |
| Agent and cloud down | DEVICE_ONLY (§1). The kitchen works from handwritten tickets per the branch SOP (R-306). |
| Agent host reboot | SQLite queues and the spool survive; devices reconnect automatically |
| Agent replaced by the spare appliance | Pair the spare as a new EDGE_AGENT and revoke the old one. The new agent pulls snapshots and counter mirrors. Commands still queued on the old agent are lost only if its disk is unreadable, in which case they are recovered from the device outboxes: devices keep commands until the **cloud** acknowledges them (§3). |

### 9.7 Local console: status page and PIN sign-in (FR-SYN-011, FR-SYN-012; CR-005, CR-C28)

The agent serves its own status page (SCR-EDG-001..003) at `https://<agent-id>.edge.<platform-domain>/` with the same certificate as its LAN API. The contract is the `/console` namespace in [edge-agent.asyncapi.yaml](edge-agent.asyncapi.yaml) (server `agentConsole`).
- **Sign-in (`localSignIn`).** The user types their staff code and PIN. The agent checks it against the cached PIN verifiers of the branch's staff (the same verifiers devices use offline), so sign-in works in LAN_ONLY. The user must hold `sync.status.view` on the agent's branch; platform support needs `sync.edge_agent.manage`. Five wrong PINs lock that user on this agent for 15 minutes. The result is an HttpOnly console cookie, valid 15 minutes idle. Each sign-in is spooled as an audit entry and uploaded on reconnect.
- **Status (`readLocalStatus`, `publishLocalStatus`).** A request/reply read of the agent's own state (mode, upstream queue, LAN clients, printers, appliance health, certificate expiry, version and release stage) and a push of the same snapshot on every change while the page is open. No cloud call is needed.
- **Actions.** The page shows the release stage (CANARY → PILOT → STABLE) assigned by the platform; it is not a per-agent "update channel" choice (CR-C35). Pairing, certificate and update scheduling stay the cloud operations of §9.4–9.5 and say "Needs the internet" in LAN_ONLY.

## 10. Security (FR-SYN-001, NFR-SEC-003/007)

| Threat | Control in this protocol |
|---|---|
| Rogue device on the LAN | The agent accepts only device tokens of active devices of its branch. WSS/HTTPS only, with a publicly trusted certificate, so devices also authenticate the agent. |
| Stolen or lost device | Revoke (FR-ORG-009). The agent refuses the device at once (`DEVICE_REVOKED` directive). On its next contact the device may upload its final outbox; those commands are accepted only if created before revocation (row 13). Then it **wipes its local store** and returns to PENDING_PAIRING (AC-2, BR-ORG-011 per CR-C02). |
| Offline PIN guessing | Slow salted verifiers, non-extractable WebCrypto wrapping key, local lockout after N attempts (`iam.device_pin_lockout` semantics). Verifiers expire at the offline deadline, and revoked users' verifiers are removed on the next sync (BR-SYN-002). |
| Local store tampering | The server recomputes all money on replay (device snapshot kept, but every difference flagged). Optional command signatures (`signature`, ES256 device key registered at pairing) are verified when present. `seq` gaps are visible. |
| Replay of old commands | Command log plus idempotency store; command age limit = offline deadline (row 20); payload-hash check (IDEMPOTENCY_KEY_REUSED) |
| Agent compromise | Least-privilege service user; OS-protected credential files; branch-scoped data; signed updates with a pinned key; token rotation every 30 days |
| Data in the agent mirror | Branch-scoped; no card data; minimal PII; disk encryption on the appliance (D-09) |

## 11. Observability (FR-SYN-011)

| Signal | Source | Shown in | Alert |
|---|---|---|---|
| Mode per device and agent | `syn_reportSyncStatus`, `syn_reportAgentTelemetry`, `sync.agent.mode_changed` | POS status bar, branch sync dashboard (`syn_getBranchSyncStatus`), platform dashboard | LAN_ONLY > 15 min → manager (BRANCH_OFFLINE); > 2 h → platform support |
| Outbox and upstream depth, oldest command | Same | Device, dashboard | Oldest > 30 min after reconnect → `sync.replay.stalled` (SYNC_STUCK) |
| Replay results | `syn.device_command_log` outcomes | Admin sync view | Any REJECTED → manager (`sync.command.rejected`) |
| Open conflict cases | `syn.conflict_case` | POS manager screen, admin | Blocks day close; CONFLICT_RAISED notification |
| Offline deadline | Episode `maxUntil` | Device banner | 80 % → OFFLINE_LIMIT_APPROACHING |
| Agent health: version, printers, disk, queue, certificate expiry | Telemetry | Admin, platform | Heartbeat missing 2 min while devices are ONLINE; disk < 15 %; certificate < 14 days; PRINTER_FAILED |
| Device app version | Status report | Dashboard | Older than N-1 → "Update required" (BR-SYN-016) |
| Clock skew | `clockOffsetMs` | Dashboard | > 2 min → device warning |

**Metrics** (OpenTelemetry, D-09):
- `sync_commands_total{outcome}`;
- `sync_replay_duration_seconds`;
- `sync_outbox_depth`, `sync_upstream_queue_depth`;
- `sync_conflicts_open{kind}`;
- `print_jobs_total{status}`, `print_job_attempts`;
- `agent_mode{mode}`;
- `lease_numbers_remaining`.

## 12. Traceability

| FR | Where |
|---|---|
| FR-SYN-001 | §2.1, §10; `syn_pullChanges`, `syn_getSnapshot` |
| FR-SYN-002 | §1.1, §11; `syn_reportSyncStatus`; `sync.agent.mode_changed`, `sync.replay.completed` |
| FR-SYN-003 | §3; command envelope; `syn_uploadCommands` |
| FR-SYN-004 | §3, §9.1–9.2; AsyncAPI; `syn_uploadCommands`, `syn_reportAgentTelemetry` |
| FR-SYN-005 | §9.3; AsyncAPI `print.job.queued` / `print.job.status` (print job operations are KIT's) |
| FR-SYN-006 | §5; `syn_allocateNumberLease`, `syn_releaseNumberLease`, `syn_reportInvoiceCounters`, `syn_getInvoiceCounterState`; `sync.number_lease.allocated` |
| FR-SYN-007 | §7; `syn_extendOfflineWindow`; `sync.offline.extended` |
| FR-SYN-008 | §4; `syn_uploadCommands`; `sync.replay.completed`, `sync.replay.stalled`, `sync.command.rejected` |
| FR-SYN-009 | §6; `syn_listConflictCases`, `syn_getConflictCase`, `syn_resolveConflictCase`, `syn_acknowledgeConflictCases`; `sync.conflict.raised`, `sync.conflict.resolved` |
| FR-SYN-010 | §8; `syn_pullChanges`, `syn_getSnapshot`, `syn_reportSyncStatus` |
| FR-SYN-011 | §11, §9.7; `syn_getBranchSyncStatus`, `syn_reportSyncStatus`, `syn_reportAgentTelemetry`; AsyncAPI `readLocalStatus`, `publishLocalStatus` |
| FR-SYN-012 | §9.4–9.5, §9.7 (AsyncAPI `localSignIn`); `syn_requestAgentCertificate`, `syn_getAgentCertificate`, `syn_getAgentUpdateOffer`, `syn_reportAgentUpdateStatus`, `syn_scheduleAgentUpdate`; `sync.agent_update.failed` |
| FR-SYN-013 (R2) | §9.6 describes the R1 behaviour; no R2 design |

## 13. Design decisions and CR candidates

**Decisions [Design]:**
1. Agent replay goes first, and devices wait up to 60 s for it.
2. Retries use backoff with jitter, capped at 60 s.
3. A command failing 3 times becomes a poison command (`SYNC_POISON_COMMAND`).
4. Lease sizes: 1,000 for the agent, 200 for the POS reserve, 50 per sub-lease; top-up at 20 % left.
5. Snapshot history is retained for 2 days.
6. The print alert fires after 3 failures.
7. The offline-limit warning fires at 80 % of the window.
8. The agent's TLS key is generated on the agent and only the CSR is sent.
9. The agent is the receiver of cloud print jobs over `/edge`.

**CR candidates** (accepted with APR-007 and applied to the baseline as CR-003: D05-1, D05-3, D05-4, D05-5 → CR-C22; D05-6 → CR-C23; D05-2 resolved in design by `ord.order.printed_order_no`):

| # | Finding | Proposal |
|---|---|---|
| D05-1 | EC-063 (ordering keeps working past the maximum offline duration) contradicts FR-SYN-007 AC-3 and BR-SYN-011 (new orders blocked unless extended) | Align EC-063 with FR-SYN-007 |
| D05-2 | offline-and-sync §7 keeps a collided order number as `offlineNumber`, but `ord.order` has no column for it | ORD adds `offline_order_no` (or the printed number is kept in the order timeline). Until then, the suffixed display number is stored and the original stays in the command log. |
| D05-3 | EC-040 asks for a "REPRINT" marker after a paper fault, while FR-SYN-005 / BR-SYN-008 count reprints as explicit actions | State that an automatic retry after partial output prints "REPRINT" but is not a counted reprint |
| D05-4 | FR-SYN-002 says "one failure triggers a check, three switch"; offline-and-sync §2 adds "or a 15 s timeout" and a 30 s return hysteresis | Add the timeout and hysteresis to FR-SYN-002 |
| D05-5 | No requirement covers agent TLS key custody | NFR-SEC-007 states that the agent key is generated on the appliance and never leaves it |
| D05-6 | The realtime baseline envelope (`entity`, `data`, `traceId`) differs from the design envelope (`aggregate`, `payload`, correlation) | Align realtime §3 with events/envelope.schema.json |
| — | The conflict kinds REVOKED_ACTOR, SESSION_CONFLICT, NUMBER_COLLISION and SHIFT_RECONCILIATION are already CR-C14; the setting-key renames are CR-C13; the sub-series format is CR-C10 | — |
