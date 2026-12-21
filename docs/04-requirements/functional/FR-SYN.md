# FR-SYN — Offline Operation & Synchronization

> Status: Baseline v1.2 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [offline-and-sync](../../07-architecture/offline-and-sync.md) · [ADR-007](../../11-adr/ADR-007-offline-edge-agent.md) · [ADR-008](../../11-adr/ADR-008-uuidv7-idempotency.md) · [FR-ORD](FR-ORD.md) · [FR-POS](FR-POS.md) · [FR-KIT](FR-KIT.md) · [workflow](../../05-workflows/09-offline-and-resync.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | **Sync** |
| Owns | EdgeAgent (registration, version, health), DeviceCommandLog (received offline commands), SyncCursor (per device and data stream), ConflictCase, OfflineNumberRange |
| Depends on | Organization (devices, branch), IAM (device credentials, staff PIN cache), Ordering / Billing & Payments / Cash & Shifts / Kitchen (command handlers), Catalog and Configuration (versioned snapshots) |
| Out of scope | Offline QR, kiosk and online ordering: those channels need the cloud and show a "temporarily unavailable" state **[Confirmed D3]** |

**Connectivity modes [Proposed]:**

| Mode | Meaning | What works |
|---|---|---|
| `ONLINE` | Device reaches the cloud API | Everything enabled for the branch |
| `LAN_ONLY` | Cloud unreachable, edge agent reachable | POS, waiter and KDS coordinate through the agent: orders, firing, bumps, cash payments, manually recorded card/MFS payments, KOT/receipt printing, shifts |
| `DEVICE_ONLY` | Neither cloud nor agent reachable | POS can still create orders and take cash locally; no cross-device coordination; printing only if the device has a direct printer path. Waiter and KDS show a degraded banner. |

The full design is in [offline-and-sync](../../07-architecture/offline-and-sync.md). These requirements are what that design must satisfy.

## 2. Requirements

### FR-SYN-001 — Device keeps a local store of catalog, config and its branch's open orders
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want the POS to keep working when the internet drops, so that guests can still order and pay.
- **Details:**
  - POS, WAITER and KDS devices keep a local store (IndexedDB) of:
    - the published catalog version and effective configuration for the device;
    - price/tax rules and calculator version;
    - staff PIN verifiers (salted hashes, never plain PINs) for users permitted on the device;
    - open orders, sessions and tickets for the branch;
    - the outbox (FR-SYN-003).
  - At-rest protection without a native shell in R1 [Confirmed Q-159]: minimal data (no card data, no customer PII beyond open orders, closed orders purged after sync); OS disk encryption required on managed devices (Android FBE, BitLocker on Windows POS); remote revocation and wipe on next connection; WebCrypto non-extractable keys for sensitive fields (PIN verifiers) as defence in depth.
  - Retained data covers the current and previous business day only.
- **Acceptance criteria:**
  - AC-1: Given a POS that has synced, when the network is cut, then the menu, prices, open tables and open orders are still available within 2 s of opening the screen.
  - AC-2: Given a revoked device (FR-ORG-009), when it reconnects, then the local store is wiped and the device returns to PENDING_PAIRING.
  - AC-3: Given the local store, then no plaintext PIN or customer card data exists in it.
- **Business rules:** BR-SYN-001, BR-SYN-002
- **Depends on:** FR-SYN-010, FR-IAM-002, NFR-SEC-003

### FR-SYN-002 — Offline detection with clear mode indicator on every staff screen
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER, I want to know immediately when we are offline and what that means.
- **Details:**
  - Mode is detected by heartbeat to the cloud (every 10 s) and to the agent. One failure triggers an immediate re-probe; three consecutive failures **or one 15 s timeout** switch the mode (within 30 s). Returning to ONLINE needs the cloud healthy for **30 s** (hysteresis against flapping) and the start of replay [CR-003].
  - A persistent banner shows the mode (ONLINE / LAN_ONLY / DEVICE_ONLY), time since the last cloud sync, and pending outbox count.
  - Restricted actions are disabled with an explanation (FR-SYN-007).
- **Acceptance criteria:**
  - AC-1: Given the cloud becomes unreachable, when 3 heartbeats fail (≤ 30 s), then the banner shows LAN_ONLY (agent reachable) or DEVICE_ONLY.
  - AC-2: Given LAN_ONLY, when the cashier selects "Online payment", then the option is disabled with the text "Not available offline".
  - AC-3: Given the connection returns, then the banner shows "Syncing (n pending)" until the outbox is empty, then ONLINE.
- **Business rules:** BR-SYN-003
- **Depends on:** FR-SYN-007

### FR-SYN-003 — Local command outbox with client UUIDv7 IDs and idempotency keys
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want every offline action recorded durably and replayed exactly once.
- **Details:**
  - Every mutating action, online or offline, is first written to the device outbox as a command: command ID (UUIDv7), idempotency key, type, payload, entity IDs (client UUIDv7), base version, actor, approver, device, client timestamp, monotonic per-device sequence number, offline flag.
  - In ONLINE mode the outbox is drained immediately.
  - Commands are removed only after the cloud acknowledges them (success, or a terminal business rejection recorded as a ConflictCase).
- **Acceptance criteria:**
  - AC-1: Given a POS that loses power after creating an order offline, when restarted, then the order and its outbox command are still present.
  - AC-2: Given a command acknowledged by the cloud, then it is removed from the outbox, and repeating the acknowledged command never changes state (FR-ORD-002).
  - AC-3: Given commands with sequence 1..n from a device, then the cloud applies them in sequence order per device.
- **Business rules:** BR-SYN-004, BR-SYN-005
- **Depends on:** FR-ORD-002, [ADR-008](../../11-adr/ADR-008-uuidv7-idempotency.md)

### FR-SYN-004 — Edge agent relays commands/events among POS, waiter and KDS over the LAN
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As KITCHEN_STAFF, I want orders from POS and waiter tablets to keep arriving on the KDS during an internet outage.
- **Details:**
  - The Branch Edge Agent ([ADR-007](../../11-adr/ADR-007-offline-edge-agent.md)) runs on the branch LAN and is reachable by devices at a known local address.
  - In LAN_ONLY mode devices send commands to the agent. The agent:
    - validates the device token;
    - applies the same domain rules using `packages/domain` (pricing, state transitions);
    - assigns offline order numbers from its range (FR-SYN-006);
    - creates kitchen tickets by station routing;
    - broadcasts events to subscribed devices;
    - stores the commands in its own durable outbox for cloud sync.
  - In ONLINE mode the agent only acts as print spooler (FR-SYN-005) and keeps a warm cache, so failover is fast.
- **Acceptance criteria:**
  - AC-1: Given LAN_ONLY, when a waiter submits a round, then the grill KDS shows the ticket within NFR-PERF-003 (LAN target).
  - AC-2: Given LAN_ONLY, when the KDS bumps an item READY, then the waiter device is notified.
  - AC-3: Given an unregistered device on the LAN, when it connects to the agent, then it is rejected.
  - AC-4: Given the cloud returns, then the agent uploads its outbox and the cloud state matches the LAN state with no duplicate orders or tickets.
- **Business rules:** BR-SYN-006, BR-SYN-007
- **Depends on:** FR-KIT-015, FR-WTR-011, FR-POS-010, NFR-OFF-001

### FR-SYN-005 — Edge agent print spooler with retry and reprint
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want receipts and KOTs printed reliably even when a printer is briefly out of paper.
- **Details:**
  - Print jobs (receipt, pre-bill, KOT, change KOT, X/Z report) are rendered to ESC/POS by the agent and sent to printers by IP:port or USB (FR-INT-001).
  - Job states: QUEUED → SENT → DONE | FAILED (with retry/backoff up to N attempts) → ALERT.
  - Each job has a unique ID: a duplicate request for the same job ID never prints twice unless it is an explicit reprint, which is counted (FR-BIL-009).
  - A failed KOT raises an alert on POS/KDS. A backup printer can be configured.
- **Acceptance criteria:**
  - AC-1: Given a kitchen printer that is offline, when a KOT is queued, then it retries and, after the threshold, alerts the POS with "Kitchen printer not responding"; the order itself is unaffected.
  - AC-2: Given the same print job ID sent twice by retrying devices, then exactly one printout occurs.
  - AC-3: Given a reprint request, then it prints with a "REPRINT n" marker and an audit entry.
- **Business rules:** BR-SYN-008
- **Depends on:** FR-INT-001, FR-KIT-006, FR-BIL-009

### FR-SYN-006 — Offline order-number ranges and per-register invoice counters
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a guest, I want my token number to stay unique and to receive a final VAT invoice even if the restaurant goes offline.
- **Invoice counters** [Confirmed Q-116 · G-TAX] (BR-BIL-012):
  - Each POS register owns an invoice series `<branch code>-<register code>-<sequence>`, sequential and gap-free per register. The paying register issues the number at the moment of issue, online or offline, so every guest receives a **final** Mushak 6.3; there are no provisional receipts and no number assigned at sync.
  - The counter is persisted on the device and mirrored to the edge agent. On re-pair, numbering resumes from max(cloud, agent, device). A lost counter starts a new sub-series (manager action, audited).
  - Fallback if G-TAX rejects per-register series (R-502): the agent becomes the single branch-series issuer. If an EFD/SDC applies, the fiscal device's number governs.
  - Order numbers (below) are display/kitchen numbers only and are separate from invoice numbers.
- **Order-number ranges:**
  - At business-day open, and when a range runs low, the cloud allocates number ranges per agent and per POS device (for DEVICE_ONLY), e.g. agent 5000–5999, POS-1 6000–6199.
  - Ranges are not used while ONLINE. Unused numbers are released at day close (gaps are acceptable, BR-ORD-023).
  - When a range is exhausted, the device falls back to a device-prefixed number (`P1-0001`), which is still unique.
- **Acceptance criteria:**
  - AC-1: Given an agent range 5000–5999, when 3 orders are created in LAN_ONLY, then they get 5000, 5001, 5002.
  - AC-2: Given an exhausted range, then numbering continues with the device prefix and a warning is logged.
  - AC-3: Given resync, then the offline numbers are kept as display numbers, with no renumbering.
  - AC-4: Given POS-2 is offline with last invoice `B01-R2-000417`, when it settles a check, then it issues `B01-R2-000418` immediately and prints a final Mushak 6.3; after resync the cloud holds 000418 with no renumbering.
  - AC-5: Given POS-2 is re-paired after a device reset, when the cloud knows 000418 and the agent mirror knows 000420, then the next invoice is 000421.
  - AC-6: Given the counter cannot be recovered from cloud, agent or device, then issuing is blocked until a manager starts a new sub-series (e.g. `B01-R2A-000001`), and the action is audited.
- **Business rules:** BR-SYN-009, BR-ORD-024, BR-BIL-012
- **Depends on:** FR-ORD-016

### FR-SYN-007 — Offline guardrails (allowed payment methods, discount limits, maximum offline duration)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want offline operation limited to low-risk actions, so that fraud and reconciliation problems stay small.
- **Details:** Configurable per branch (`offline.*`). Defaults:

  | Action | LAN_ONLY | DEVICE_ONLY |
  |---|---|---|
  | Create/edit orders, fire, void unsent items | ✓ | ✓ (POS only) |
  | Void items in preparation (override with cached manager PIN) | ✓ | ✓ |
  | Cash payment | ✓ | ✓ |
  | Card on external terminal / MFS recorded with reference (TrxID mandatory for MFS; default on, per-tenant config [Confirmed Q-209]) | ✓ (flagged for verification) | ✓ (flagged) |
  | Online/gateway payments, QR pay | ✗ | ✗ |
  | Refunds (queued as requests, executed online [Confirmed Q-160]) | ✗ | ✗ |
  | Manual discount | up to `offline.max_discount_percent` (default 10%) | same |
  | Catalog/price edits | ✗ | ✗ |
  | Shift open/close | ✓ (close finalised after sync) | ✗ |
  | Business-day close | ✗ | ✗ |

  - Maximum offline duration: `offline.max_hours` (default 12 h). After it, the device blocks new orders unless a manager extends it (audited).
- **Acceptance criteria:**
  - AC-1: Given LAN_ONLY, when a refund is attempted, then it is blocked with "Refunds require online connection".
  - AC-2: Given LAN_ONLY, when a cashier applies a 15% discount with an offline limit of 10%, then it is blocked even with a manager PIN.
  - AC-3: Given 12 h offline, when a new order is attempted, then the manager-extension prompt appears.
  - AC-4: Given a card or MFS payment recorded offline, then after sync it appears in the "Payments to verify" list (FR-PAY-003, FR-PAY-007).
  - AC-5: Given LAN_ONLY, when a cashier records an MFS payment without a TrxID, then it is blocked; with a TrxID it is accepted and flagged `UNVERIFIED_PAYMENT`.
- **Business rules:** BR-SYN-010, BR-SYN-011
- **Depends on:** FR-CFG-008, FR-PAY-003, FR-PAY-007

### FR-SYN-008 — Resync on reconnect: ordered replay, dedupe, server revalidation
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ACCOUNTANT, I want offline sales to appear in the cloud exactly once and correctly.
- **Details:**
  - On reconnect, the agent and the devices replay outboxes to the cloud:
    - per device in sequence order;
    - agent-applied commands before device-only commands for the same entity;
    - batched (≤ 100 per request).
  - The cloud:
    1. Dedupes by idempotency key and entity ID.
    2. Revalidates business rules in "offline replay" mode. Facts that already happened (orders taken, food fired, cash collected) are **accepted as facts**, not rejected. Discrepancies (price-rule mismatch, sold-out item, offline limit exceeded) are recorded as ConflictCases.
    3. Re-prices with the rules version the device used and records any difference. **The device snapshot always wins, paid or unpaid** [Confirmed Q-305].
  - Server-received time and client time are both kept.
- **Acceptance criteria:**
  - AC-1: Given 1,000 queued commands from a branch, when connectivity returns, then all are applied or recorded as conflicts within NFR-OFF-002.
  - AC-2: Given an offline order for an item that was marked sold out in the cloud meanwhile, when replayed, then the order is accepted (the food was served) and a ConflictCase `AVAILABILITY_MISMATCH` is created for review.
  - AC-3: Given a replayed command already applied via another path, then it is acknowledged as a duplicate with no state change.
  - AC-4: Given replay, then reports for the business day include the offline sales after sync completes.
  - AC-5: Given an offline order priced on a stale catalog (device line ৳350, server recomputation ৳380), when replayed, then the order keeps ৳350, a `PRICE_MISMATCH` ConflictCase is created, and a pricing variance of −৳30 is recorded against the order for the variance report.
- **Business rules:** BR-SYN-012, BR-SYN-013
- **Depends on:** FR-ORD-002, FR-SYN-009, NFR-OFF-002, NFR-REL-001

### FR-SYN-009 — Conflict detection and manager review queue
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want to review and resolve anything the offline period made inconsistent.
- **Details:** Conflict classes:

  | Class | Example | Default resolution |
  |---|---|---|
  | `AVAILABILITY_MISMATCH` | item sold out in cloud | accept; informational |
  | `PRICE_MISMATCH` | offline price ≠ cloud price at that time | keep the device snapshot price (paid or unpaid) and record the variance [Confirmed Q-305]; flag |
  | `CONCURRENT_EDIT` | same order edited in cloud and offline | apply in time order where commutative; otherwise manual |
  | `LIMIT_EXCEEDED` | offline discount above guardrail | flag for approval |
  | `UNVERIFIED_PAYMENT` | card/MFS recorded offline | verify against terminal/MFS statement |
  | `DUPLICATE_SUSPECT` | two orders for the same table with identical items within 1 min | manual review |
  | `REJECTED_COMMAND` | command impossible (e.g. session already closed in cloud) | manual |
  | `REVOKED_ACTOR` | command by a user whose role was revoked during the outage (BR-SYN-021) | accepted as a fact; one review case per command naming the user |
  | `SESSION_CONFLICT` | the same table opened as two sessions offline | both kept; manager merges or moves one (FR-DIN-005) |
  | `NUMBER_COLLISION` | an invoice number already held, or an order number used twice (Q-116) | stored unchanged and flagged; invoice cases block Z and day close; order numbers get a suffixed display number |
  | `SHIFT_RECONCILIATION` | a shift closed offline differs after the server recomputes it | the shift waits for the manager to approve the variance |

  - A ConflictCase has states OPEN → RESOLVED (with resolution, user and note).
  - Business-day close is blocked while **any** conflict case is OPEN (BR-SYN-019). Informational classes (`AVAILABILITY_MISMATCH`) can be bulk-acknowledged by the manager.
  - Replayed commands are authorized against the actor's permissions as of their creation time (BR-SYN-020). Commands of staff revoked since creation are accepted but flagged for manager review (BR-SYN-021).
- **Acceptance criteria:**
  - AC-1: Given an offline discount of 25% above the limit, then a `LIMIT_EXCEEDED` case appears for the branch manager.
  - AC-2: Given OPEN `UNVERIFIED_PAYMENT` cases, when business-day close is attempted, then it is blocked with a link to the queue.
  - AC-3: Given a waiter whose role was revoked in the cloud during an outage, when their offline commands replay, then they are accepted as facts and each creates a review flag naming the revoked user.
  - AC-4: Given a discount applied offline by a cashier whose limit was lowered after the command was created, then the command is evaluated against the limit at its creation time.
  - AC-5: Given a case resolved, then the resolution is audited (FR-AUD-001).
- **Business rules:** BR-SYN-014
- **Depends on:** FR-CSH-008, FR-AUD-001

### FR-SYN-010 — Versioned catalog/config delta sync
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want menu and settings changes to reach all devices quickly and consistently.
- **Details:**
  - Catalog and config are published as monotonically increasing versions per branch.
  - Devices hold a cursor and pull deltas (or a full snapshot if too far behind) when they receive a `CatalogPublished` / `ConfigChanged` realtime event, and also periodically every 5 min.
  - Sold-out toggles (FR-CAT-010) are a separate high-frequency stream.
  - The edge agent caches the latest version for LAN distribution.
  - Each device reports its applied version (FR-SYN-011).
- **Acceptance criteria:**
  - AC-1: Given a catalog published at 10:00, when devices are online, then ≥ 95% of them apply it within 60 s.
  - AC-2: Given a device offline for 2 days, when it reconnects, then it receives a full snapshot and its cursor resets.
  - AC-3: Given LAN_ONLY, when POS marks an item sold out, then the waiter and KDS devices see it through the agent.
- **Business rules:** BR-SYN-015
- **Depends on:** FR-CAT-012, FR-CAT-010, FR-CFG-007

### FR-SYN-011 — Sync status dashboard per branch/device
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER or PLATFORM_SUPPORT, I want to see which devices are behind or have unsynced data.
- **Details:** Per device: mode, last heartbeat, last cloud sync, outbox size, catalog/config version, app version. Per branch: agent status and open conflicts.
- **Acceptance criteria:**
  - AC-1: Given a POS with 30 unsynced commands, then the dashboard shows 30 pending with the oldest timestamp.
  - AC-2: Given a device app version older than N-1 (NFR-UPG-002), then it is flagged as "Update required".
- **Business rules:** BR-SYN-016
- **Depends on:** FR-ORG-009, FR-PLT-010

### FR-SYN-012 — Edge agent installation, pairing and auto-update
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As PLATFORM_SUPPORT, I want to set up an edge agent at a branch in minutes and keep it updated safely.
- **Details:**
  - The agent ships as a platform-managed appliance: a dedicated fanless mini-PC with Ubuntu Server LTS, the agent as a systemd service, on UPS; a pre-imaged spare per city/cluster [Confirmed Q-161 · G-SITE].
  - The cloud creates the agent's DNS record `<agent-id>.edge.<platform-domain>` → LAN IP and delivers a publicly trusted certificate obtained via ACME DNS-01 (NFR-SEC-007) [Confirmed Q-357].
  - Pairing uses a one-time code (FR-ORG-007) with device type EDGE_AGENT, bound to one branch.
  - Auto-update follows a signed, staged rollout. An update is applied only when the outbox is empty and outside peak hours, with automatic rollback on failed health checks.
  - One active agent per branch in R1, with a standby option in R2 ([Open Q-162]).
- **Acceptance criteria:**
  - AC-1: Given a valid pairing code, when the agent is installed, then it registers with the branch and downloads the catalog/config snapshot.
  - AC-2: Given an update with a bad signature, then it is refused.
  - AC-3: Given an update whose health check fails, then the agent rolls back to the previous version and reports the failure.
- **Business rules:** BR-SYN-017
- **Depends on:** FR-ORG-007, NFR-UPG-002

### FR-SYN-013 — Graceful degradation when the edge agent itself is down
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As a CASHIER, I want the POS to keep selling even if both the internet and the edge agent fail.
- **Details:**
  - Devices fall back to DEVICE_ONLY.
  - POS keeps creating orders and taking cash, with number ranges per device.
  - Waiter devices queue rounds locally and show "Kitchen not reachable, tell the kitchen manually or print at POS".
  - Direct printing from POS is **not** in R1 [Confirmed Q-201]; it needs a native shell (Q-009, R3).
  - Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given the agent is down and the cloud is unreachable, when the POS creates a cash order, then it is stored locally and synced later without duplication.
- **Business rules:** BR-SYN-018
- **Depends on:** FR-SYN-003, FR-SYN-006

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-SYN-001 | Devices store only the data of their own branch; local data older than the previous business day is purged after sync. | [Proposed] | FR-SYN-001 |
| BR-SYN-002 | PINs are stored on devices only as salted slow hashes; revoked users' verifiers are removed on next sync. | [Proposed] | FR-SYN-001 |
| BR-SYN-003 | Connectivity mode is displayed on every staff screen at all times. | [Proposed] | FR-SYN-002 |
| BR-SYN-004 | All mutating actions go through the outbox, online or offline (single code path). | [Proposed] | FR-SYN-003 |
| BR-SYN-005 | Commands from one device are applied in device sequence order. | [Proposed] | FR-SYN-003 |
| BR-SYN-006 | Only registered, active devices of the same branch may use the edge agent. | [Proposed] | FR-SYN-004 |
| BR-SYN-007 | The edge agent uses the same domain library version as the cloud for the rules it applies. | [Proposed] | FR-SYN-004 |
| BR-SYN-008 | Print jobs are idempotent by job ID; reprints are explicit and counted. An automatic retry after a paper fault or partial output prints a "REPRINT" marker but is not a counted reprint (EC-040) [CR-003]. | [Proposed] | FR-SYN-005 |
| BR-SYN-009 | Offline order numbers come only from allocated ranges or device-prefixed fallback. | [Proposed] | FR-SYN-006 |
| BR-SYN-010 | Online/gateway payments and refunds are not available offline. | [Proposed] | FR-SYN-007 |
| BR-SYN-011 | Offline duration beyond `offline.max_hours` requires an audited manager extension. | [Proposed] | FR-SYN-007 |
| BR-SYN-012 | Events that physically happened offline (orders, firing, cash collected) are accepted on replay; discrepancies become conflict cases, never silent rejections. | [Proposed] | FR-SYN-008 |
| BR-SYN-013 | Both client time and server receive time are stored for every replayed command. | [Proposed] | FR-SYN-008 |
| BR-SYN-014 | Business-day close is blocked by open conflict cases (see BR-SYN-019 for the full rule). | [Proposed] | FR-SYN-009 |
| BR-SYN-015 | Catalog and config versions are monotonic per branch; devices never apply an older version over a newer one. | [Proposed] | FR-SYN-010 |
| BR-SYN-016 | Devices more than one supported version behind must update before going ONLINE again. | [Proposed] | FR-SYN-011 |
| BR-SYN-017 | Agent updates are signed and applied only with an empty outbox. | [Proposed] | FR-SYN-012 |
| BR-SYN-018 | In DEVICE_ONLY, cross-device workflows are explicitly marked unavailable rather than silently failing. | [Proposed] | FR-SYN-013 |
| BR-SYN-019 | Unresolved sync conflict cases (any class) block business-day close; informational cases may be bulk-acknowledged by a manager. | [Confirmed Q-404 · G-ACCT] | FR-SYN-009, FR-CSH-008 |
| BR-SYN-020 | Replayed commands are authorized as of their creation time (device time, bounded by the sync lease and maximum offline duration). | [Confirmed CR-001] | FR-SYN-009, FR-SYN-008 |
| BR-SYN-021 | Commands of staff revoked since the command was created are accepted as facts but flagged for manager review. | [Confirmed CR-001] | FR-SYN-009 |

## 4. Data touched

| Entity | Owned / read |
|---|---|
| EdgeAgent, DeviceCommandLog, SyncCursor, ConflictCase, OfflineNumberRange | Owned |
| Device, Branch | Read (ORG) |
| Order, DiningSession, KitchenTicket, Payment, Shift | Written via owning contexts' public command handlers |
| CatalogVersion, effective configuration | Read (CAT, CFG) |

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `sync.conflict.view` | SUPERVISOR, BRANCH_MANAGER, ACCOUNTANT, AUDITOR |
| `sync.conflict.resolve` | BRANCH_MANAGER |
| `sync.offline.extend` | BRANCH_MANAGER |
| `sync.status.view` | BRANCH_MANAGER, ORG_ADMIN, PLATFORM_SUPPORT |
| `sync.edge_agent.manage` (pair, update, decommission) | ORG_ADMIN, PLATFORM_SUPPORT |

## 6. Open questions and resolved decisions

| ID | Question |
|---|---|
| Q-159 | **Answered 2026-12-21:** no native shell in R1; minimal device data + OS disk encryption + remote wipe + WebCrypto keys for PIN verifiers (FR-SYN-001) [Confirmed Q-159]. |
| Q-160 | **Answered 2026-12-21:** no offline refunds; they are queued as requests and executed online (FR-SYN-007) [Confirmed Q-160]. |
| Q-161 | **Answered 2026-12-21:** dedicated fanless mini-PC appliance (Ubuntu Server LTS) supplied and managed by the platform, on UPS (FR-SYN-012) [Confirmed Q-161 · G-SITE]. |
| Q-162 | Is a standby (second) edge agent per branch needed for the pilot, or acceptable for R2? |

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C14 four conflict kinds; CR-C22 offline timings and reprint marker | CR-003 / APR-007 |
| v1.2 | 2026-12-21 | CR-C29 FR-SYN-008/009 AC numbering, CAND labels dropped | CR-005 / APR-008 |
