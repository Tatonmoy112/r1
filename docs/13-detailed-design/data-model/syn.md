# SYN — Offline & Sync (schema `syn`)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · DDL: [sql/070_syn.sql](sql/070_syn.sql) · Related: [FR-SYN](../../04-requirements/functional/FR-SYN.md), [offline-and-sync](../../07-architecture/offline-and-sync.md), [ADR-007](../../11-adr/ADR-007-offline-edge-agent.md), [design-conventions](../design-conventions.md)

`syn` is the cloud-side record of offline operation. It holds:
- the command log that makes replay idempotent;
- per-device and per-agent cursors;
- conflict cases;
- leases of offline order numbers;
- the invoice-counter mirror (Q-116);
- connectivity episodes and offline-time extensions;
- edge-agent releases and updates.

Device and agent local stores (SQLite) are not part of this model; they are described in offline-and-sync §6–7. Devices and edge agents themselves are `org.device` and `org.edge_agent`.

## 1. ERD

```mermaid
erDiagram
  EDGE_AGENT ||--|| EDGE_AGENT_SYNC_STATE : "sync state"
  DEVICE ||--o{ DEVICE_COMMAND_LOG : sends
  DEVICE ||--o{ SYNC_CURSOR : "cursor per stream"
  DEVICE_COMMAND_LOG |o--o{ CONFLICT_CASE : "raised by (soft ref)"
  BRANCH ||--o{ CONFLICT_CASE : "reviewed in"
  DEVICE ||--o{ NUMBER_LEASE : holds
  NUMBER_LEASE |o--o{ NUMBER_LEASE : "sub-lease"
  DEVICE ||--o{ INVOICE_COUNTER_MIRROR : reports
  DEVICE ||--o{ CONNECTIVITY_EPISODE : "offline periods"
  CONNECTIVITY_EPISODE |o--o{ OFFLINE_EXTENSION : extended
  APPROVAL |o--o{ OFFLINE_EXTENSION : "manager PIN"
  AGENT_RELEASE ||--o{ AGENT_UPDATE : "rolled out as"
  EDGE_AGENT ||--o{ AGENT_UPDATE : updates
```

## 2. Tables

| Table | Tenant-scoped | Mutability | Purpose |
|---|---|---|---|
| `syn.edge_agent_sync_state` | tenant · RLS | mutable (1 row per agent) | Agent mode, upstream queue depth, oldest unsent command, last cloud contact, catalog and config versions held |
| `syn.device_command_log` | tenant · RLS | **append-only** | Every accepted command (id = `commandId`): device seq, path DIRECT/VIA_AGENT, outcome, payload hash, offline and training flags |
| `syn.sync_cursor` | tenant · RLS | mutable, forward-only | Last version each device or agent holds per stream (CATALOG, CONFIG, AVAILABILITY, STAFF, OPEN_ORDERS, NOTIFICATIONS, COMMAND_SEQ) |
| `syn.conflict_case` | tenant · RLS | mutable (review) | Replay conflicts for review: kind, severity INFO/REVIEW, money variance, resolution |
| `syn.number_lease` | tenant · RLS | mutable | Offline order-number blocks per business day; agent → device sub-leases |
| `syn.invoice_counter_mirror` | tenant · RLS | mutable, forward-only | Highest invoice sequence each device or agent has reported per register series |
| `syn.connectivity_episode` | tenant · RLS | mutable | Non-ONLINE periods with the offline deadline `max_until` |
| `syn.offline_extension` | tenant · RLS | **append-only** | Manager extensions of the offline deadline (≤ 24 h each, idempotent by command id) |
| `syn.agent_release` | PLATFORM-GLOBAL | mutable (platform) | Signed edge-agent releases with staged rollout |
| `syn.agent_update` | tenant · RLS | mutable | One update attempt per agent; at most one live attempt per agent |

## 3. Mapping from the conceptual model

| Conceptual (FR-SYN §4, offline-and-sync) | Physical | Note |
|---|---|---|
| CommandLog / idempotency record | `syn.device_command_log` | The generic HTTP idempotency store (`core`, Valkey) covers online calls; this table is the durable replay ledger |
| SyncCursor | `syn.sync_cursor` | |
| ConflictCase | `syn.conflict_case` | Four kinds added to FR-SYN-009 (CR SYN-1) |
| NumberLease | `syn.number_lease` | |
| Invoice counter (Q-116, FR-SYN-006 AC-4–6) | `syn.invoice_counter_mirror` | The legal counter is BIL's `invoice_series`; this is the reconciliation mirror |
| EdgeAgent sync state, AgentRelease/Update | `syn.edge_agent_sync_state`, `syn.agent_release`, `syn.agent_update` | |
| OfflineEpisode, OfflineExtension | `syn.connectivity_episode`, `syn.offline_extension` | |

## 4. Design notes

- **Idempotent replay.**
  - The device generates the `commandId` (UUIDv7) and the command log uses it as its `id`. A replay of the same id returns the stored outcome. A different payload under the same id (by `payload_sha256`) is rejected as `IDEMPOTENCY_KEY_REUSED`.
  - `(tenant, device, seq)` is unique, so gaps in a device's sequence are visible (BR-SYN-005).
  - The command's domain effects and its log row commit in the **same** transaction.
- **Ordering.** Commands from one device apply in `seq` order. Across devices, `client_created_at` is recorded but **never** trusted for ordering of money. Money always comes from the server-side recomputation (BR-SYN-007).
- **Revoked actors.** A command from a user or device revoked after it was created is still accepted. It is stored with `is_actor_revoked` and raises a REVIEW conflict of kind REVOKED_ACTOR (FR-SYN-009, BR-SYN-021). A command from a device that was already revoked when it was created is REJECTED.
- **Cursors** only move forward (`syn.guard_cursor_forward`); a backwards move needs `is_full_snapshot`. The `CONFIG` cursor equals `cfg.config_version.version_no`.
- **Conflict cases.**
  - Money differences (`variance_minor`, `is_money_involved`) are always REVIEW. INFO cases are resolved automatically with ACCEPTED.
  - `command_id` is a soft reference with no FK, because the command log is purged after 90 days while cases live for 2 years.
- **Order-number leases.**
  - Leases exist only while offline. Unused numbers are released at day close, so gaps are expected.
  - When a lease is exhausted, the device falls back to device-prefixed numbers. Order numbers are never invoice numbers (BR-ORD-023/024).
- **Invoice counter mirror (Q-116, provisional until G-TAX).** Each device or agent reports the highest invoice sequence it has issued per register series. The mirror may only increase (`syn.guard_counter_forward`). Reconciliation compares it with BIL's series counter and raises `NUMBER_COLLISION` on any overlap.
- **Offline guardrails.**
  - The device enforces `offline.max_hours` locally (FR-SYN-007). The cloud records the deadline in `connectivity_episode.max_until` and checks replayed commands against it.
  - Extensions need `sync.offline.extend` (manager PIN, possibly offline). Each adds ≤ 24 h, and a replay never extends twice.
- **Agent updates.** Releases are signed (`artifact_sha256`, `signature`, `signing_key_id`). An update is applied only when the upstream queue is empty and outside peak hours. A failed health check rolls back; a bad signature is REFUSED.

## 5. Service-enforced invariants

| # | Invariant | Rule |
|---|---|---|
| SI-SYN-01 | Command effects and the command-log row commit atomically; a replay returns the stored outcome | BR-SYN-004, FR-SYN-004 AC-1 |
| SI-SYN-02 | Commands of one device apply in `seq` order; a gap holds later commands until filled or declared lost (conflict) | BR-SYN-005 |
| SI-SYN-03 | Totals, taxes and charges are recomputed server-side on replay; device totals are compared, and a difference raises a REVIEW conflict with `variance_minor` | BR-SYN-007, FR-SYN-009 |
| SI-SYN-04 | Commands created after `max_until` (plus extensions) are rejected | BR-SYN-011 |
| SI-SYN-05 | Commands by an actor revoked after creation are accepted and flagged; by a device revoked before creation, rejected | FR-SYN-009, BR-SYN-020, BR-SYN-021 |
| SI-SYN-06 | Payment capture is never replayed against a gateway offline; offline MFS entries are manual-reference only (`payments.mfs_manual_offline_allowed`) | BR-SYN-008 |
| SI-SYN-07 | Number leases of one branch and business day never overlap; a sub-lease lies inside its parent | BR-SYN-009 |
| SI-SYN-08 | The invoice number of a replayed invoice is unique per series; any overlap raises NUMBER_COLLISION and blocks Z close | Q-116, FR-SYN-006 AC-6 |
| SI-SYN-09 | Every money-involved conflict must be RESOLVED before the business day closes | FR-SYN-009 AC-3, FR-CSH |
| SI-SYN-10 | Devices never apply a config or catalog version older than the one held | BR-SYN-015 |
| SI-SYN-11 | The agent installs only releases whose signature verifies with a known platform key | BR-SYN-017 |

## 6. Indexes, retention and partitioning

| Table | Indexes beyond PK/unique | Retention | Partitioning |
|---|---|---|---|
| `device_command_log` | `ix_device_command_log_device_seq`, `_aggregate` (partial), `_received` | 90 days (operational constant; the domain effects remain), purged by `app_platform` with `app.retention_purge` | none in R1; monthly partitions if volume requires |
| `sync_cursor` | — | Life of device | none |
| `conflict_case` | `ix_conflict_case_open` (partial), `_branch_time` | 2 years | none |
| `number_lease` | `ix_number_lease_active` (partial) | 1 year | none |
| `invoice_counter_mirror` | — | Life of series | none |
| `connectivity_episode` | `ix_connectivity_episode_open` (partial) | 1 year | none |
| `offline_extension` | `uq_offline_extension_command` | 6 years (audit evidence) | none |
| `agent_update` | `uq_agent_update_live` (partial) | 2 years | none |

## 7. Events (input to D-04)

- `sync.conflict.raised` and `sync.conflict.resolved`.
- `sync.command.rejected`.
- `sync.offline.extended`.
- `sync.agent.mode_changed`, which also drives the LAN_ONLY > 15 min and > 2 h alerts.
- `sync.agent_update.failed`.
- `sync.number_lease.allocated`.

## 8. CR candidates

Both accepted with APR-007 and applied as CR-003 (SYN-1 → CR-C14, SYN-2 → CR-C13).

| # | Candidate |
|---|---|
| SYN-1 | FR-SYN-009 lists conflict kinds; the model adds REVOKED_ACTOR (FR-SYN-009, BR-SYN-021), SESSION_CONFLICT (two devices claiming one dine-in session), NUMBER_COLLISION (Q-116) and SHIFT_RECONCILIATION (offline shift close). Add them to FR-SYN-009. |
| SYN-2 | offline-and-sync §8 uses camelCase `sync.offline.*` keys (`maxHours`, `allowRefunds`, `allowManualMfsReference`). The registry uses `offline.max_hours`, drops `allowRefunds` (refunds are never allowed offline, BR-SYN-008), and moves the MFS flag to `payments.mfs_manual_offline_allowed`. Update §8. |
