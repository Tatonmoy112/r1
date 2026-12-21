# Wireframes — Edge agent local status page

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [ux README](../README.md), [screen inventory](../../../09-ui-ux/app-and-screen-inventory.md), [screen-flows](../screen-flows.md)

**What this app is.** The edge agent is the platform-managed appliance on the branch LAN: an Ubuntu mini-PC that runs the agent as a service (FR-SYN-012, Q-161). It serves a small status page at `https://<agent-id>.edge.<platform-domain>/`, with the same publicly trusted certificate as its LAN API (NFR-SEC-007, [sync §9.4](../../sync/offline-sync-protocol.md#94-pairing-certificate-and-local-network-access-fr-syn-012-nfr-sec-007-q-357)).
- **Users:** BRANCH_MANAGER and PLATFORM_SUPPORT, opening the page from a browser on the branch LAN. The usual device is the POS all-in-one or a manager laptop.
- **Density:** `admin` (desktop, mouse and keyboard). It is also usable at touch size on the POS.
- **Connectivity:** the page works while the cloud is down; that is its purpose. Actions that need the cloud say so.

**Scope.** The 3 R1 screens of [inventory §2.9](../../../09-ui-ux/app-and-screen-inventory.md), in inventory order.

**Shared frame**

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ Edge agent · Test Kitchen · Dhanmondi · agent-7f3c   [A] ● LAN_ONLY  v1.4.2  │
│ [B] Status | Print spooler | Pairing & update          [C] Karim (MANAGER) ⏻ │
└──────────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| A | Agent mode and version | ONLINE / LAN_ONLY, live from the agent's own state; the same signal devices see | `sync.agent.mode_changed` |
| B | Tabs | The three screens below | UI-only |
| C | Signed-in user | The page requires a staff sign-in. The proposal is a PIN of a user who holds `sync.status.view` on this branch, checked against the agent's cached verifiers, so it works offline. See gap UX-EDG-1. | UI-only (see Notes) |

---

## SCR-EDG-001 — Agent status

| | |
|---|---|
| App · density | edge agent local page · admin |
| Roles · permissions | BRANCH_MANAGER, PLATFORM_SUPPORT — `sync.status.view` (support under an active support-access grant, FR-PLT-011) |
| FRs | FR-SYN-011, FR-SYN-012, FR-SYN-004, FR-SYN-002 |
| Edge cases | EC-024, EC-026, EC-038 |
| Entry | Browser on the LAN; link from POS SCR-POS-018 ("Open agent page") |
| Exits | SCR-EDG-002, SCR-EDG-003 |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ shared frame                                                                 │
├──────────────────────────────────┬───────────────────────────────────────────┤
│[1] Cloud link                    │[2] LAN clients (6 connected)              │
│  Mode       LAN_ONLY since 19:38 │  Device        Mode   Last seen  Pending  │
│  Last cloud sync   19:37:52      │  POS R1        POS    2 s        7        │
│  Health checks     ✗ ✗ ✗ (15 s)  │  Waiter-1      WAITER 4 s        3        │
│  Internet probe    DNS ok · TLS ✗│  Waiter-2      WAITER 1 m ⚠      0        │
│                                  │  KDS-Grill     KDS    3 s        0        │
│[3] Queues                        │  KDS-Bar       KDS    —  offline ✗        │
│  Upstream commands  23 (oldest   │  ···                                      │
│   19:38) → sent when cloud back  │                                           │
│  Print spool  1 failed › (EDG-002)│[4] Appliance                             │
│  Event log    412 events         │  Disk 62 % free · CPU 7 % · UPS on mains  │
│                                  │  Certificate valid to 18 Feb 2027 (68 d)  │
│[5] Versions                      │  LNA: 5/6 devices granted ⚠ Waiter-2      │
│  Agent v1.4.2 (STABLE)           │                                           │
│  Catalog v18 · Config v7         │                                           │
└──────────────────────────────────┴───────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Cloud link | Mode, last cloud sync, the last health probes. LAN_ONLY after 3 failures or a 15 s timeout; back ONLINE after 30 s of healthy cloud (sync §1.1). | `syn_reportAgentTelemetry` · `sync.agent.mode_changed` |
| 2 | LAN clients | Paired devices of this branch connected to the agent: mode, last heartbeat, outbox size. A device without a heartbeat is flagged; a revoked device is refused and listed as revoked. | `org_reportHeartbeat` · `org.device.went_offline` · `org.device.revoked` |
| 3 | Queues | Upstream command queue (oldest first), print spool, local event log. Stuck replay after reconnect shows "Sync stuck" (> 30 min). | `syn_uploadCommands` · `sync.replay.completed` · `sync.replay.stalled` |
| 4 | Appliance | Disk, CPU, UPS state, certificate expiry (alert < 14 days), LNA permission per device (DENIED blocks LAN mode) | `syn_reportAgentTelemetry` |
| 5 | Versions | Agent version and rollout stage, snapshot versions per stream | `syn_getSnapshot` |
| — | Cloud view | The same data as the branch sync dashboard, seen from the cloud while ONLINE | `syn_getBranchSyncStatus` |

| State | Behaviour |
|---|---|
| Loading | Panels show skeletons for at most 1 s; the page reads local agent state |
| Empty | No LAN clients: "No devices connected — check Wi-Fi and the devices' pairing" |
| Error | The page cannot reach the agent service: the browser shows the agent offline page. The cloud dashboard then reports the heartbeat missing after 2 min. |
| Offline | Built for LAN_ONLY: everything on this screen is served by the agent. Cloud-side comparison (`syn_getBranchSyncStatus`) is hidden while LAN_ONLY. |
| No permission | Sign-in refused without `sync.status.view`; support users see a banner "Support access until 20:30 (grant G-…)" |
| Stale data | Each panel shows "as of hh:mm:ss" and refreshes every 5 s |

**Notes**
- Times are local Dhaka time (Asia/Dhaka); durations use plain words ("4 min").
- No personal data is shown: device names and staff first names only.
- Accessibility: status uses icon + word (OK / Warning / Failed), never colour alone.

## SCR-EDG-002 — Print spooler

| | |
|---|---|
| App · density | edge agent local page · admin |
| Roles · permissions | BRANCH_MANAGER — `kitchen.print_queue.manage`, `devices.printer.test`, `kitchen.ticket.reprint`, `billing.receipt.reprint` |
| FRs | FR-SYN-005, FR-INT-001, FR-INT-002, FR-POS-007, FR-BIL-009, FR-KIT-006 |
| Edge cases | EC-005, EC-006, EC-040, EC-071, EC-074 |
| Entry | Tab; "1 failed" link on SCR-EDG-001; printer alert on POS/KDS |
| Exits | SCR-EDG-001 |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ shared frame                                                                 │
├──────────────────────────────────────────────────────────────────────────────┤
│[1] Printers                                                                  │
│  Receipt-R1   192.168.1.51:9100  80 mm  ● OK          [Test page] [Drawer kick]│
│  Kitchen-1    192.168.1.52:9100  80 mm  ✗ No response [Test page]            │
│  Bar          192.168.1.53:9100  80 mm  ● OK          [Test page]            │
├──────────────────────────────────────────────────────────────────────────────┤
│[2] Jobs   Status: All | Queued | Failed | Printed     ⌕ order / ticket       │
│  Time   Kind       Source          Printer    Status     Tries  Action       │
│  19:52  KOT        #0150 GRILL r1  Kitchen-1  FAILED ⚠   3      [Retry][Cancel]│
│  19:51  RECEIPT    DHK1-R1-000853  Receipt-R1 PRINTED    1      [Reprint]     │
│  19:49  PRE_BILL   T2 Check A      Receipt-R1 PRINTED    1                    │
│  19:40  KOT        #0142 BAR r2    Bar        PRINTED (REPRINT 1)             │
│  ···                                                                         │
│[3] Backup printer for Kitchen-1: Bar  (from printer settings)                │
└──────────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Printers | Registered printers of the branch with the live status the agent sees. Test page prints EN + BN through raster rendering (FR-INT-001 AC-1/AC-2). Drawer kick tests the drawer cable (FR-INT-002, EC-074). | `org_listPrinters` · `intg_testPrint` · `intg_testDrawerKick` |
| 2 | Jobs | Spool states QUEUED → SENT → PRINTED, or FAILED with retry (2 s, 5 s, 10 s, then every 30 s). After 3 failures the alert goes to POS and KDS (FR-SYN-005 AC-1). A job is identified by its `dedupeKey`, so duplicates never print twice (AC-2, EC-006). Retry and cancel are manual actions. Reprint creates a new job printed "REPRINT n" and audited (AC-3); it routes to the source's reprint operation. | `kit_listPrintJobs` · `kit_retryPrintJob` · `kit_cancelPrintJob` · `kit_reprintTicket` · `bil_reprintInvoice` · `kitchen.print_job.failed` |
| 3 | Backup printer | Shows the configured backup route; jobs are rerouted after the alert | `org_listPrinters` |

| State | Behaviour |
|---|---|
| Loading | Skeleton rows |
| Empty | "No print jobs today" |
| Error | `PRINT_JOB_NOT_RETRYABLE`, `PRINT_JOB_FINAL`, `PRINTER_INACTIVE`. A paper fault mid-ticket: the retry prints the whole document with a "REPRINT" marker and is not counted as a manual reprint (EC-040). |
| Offline | Retry, cancel, test page, drawer kick and KOT reprint are `lan`, so the agent applies them in LAN_ONLY and reports to the cloud later. Invoice reprint is `lan` too and needs a manager approval (override). |
| No permission | Retry/Cancel need `kitchen.print_queue.manage`; Test needs `devices.printer.test`; Reprint needs the reprint permission and an override |

**Notes**
- Long Bangla product names on 58/80 mm: the preview of a failed job shows the raster wrap as printed (EC-071).
- Training jobs show a TRAINING watermark tag in the list.
- No receipt content is shown beyond the source reference; the receipt preview opens only for reprint.

## SCR-EDG-003 — Pairing & update

| | |
|---|---|
| App · density | edge agent local page · admin |
| Roles · permissions | BRANCH_MANAGER, PLATFORM_SUPPORT — `sync.edge_agent.manage`; the pairing call itself is `public` and authenticated by the code issued with `org.device.pair` |
| FRs | FR-SYN-012, FR-ORG-007, FR-ORG-009 |
| Edge cases | EC-026, EC-065 |
| Entry | First boot of a new or spare appliance (the page opens in pairing mode on the agent's local console or LAN IP); tab |
| Exits | SCR-EDG-001 |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ shared frame (before pairing: "Unpaired agent", no tabs)                     │
├──────────────────────────────────────────────────────────────────────────────┤
│[1] Pairing                                                                   │
│   State: PAIRED to Test Kitchen · Dhanmondi on 01 Dec 2026                   │
│   (unpaired:)  Code [ K 7 Q 4 M 2 X 9 ]   [ Pair agent ]                     │
│[2] Setup steps  ✓ Paired  ✓ TLS key generated on this agent                  │
│                 ✓ Certificate issued for agent-7f3c.edge.…  ✓ Snapshots loaded│
├──────────────────────────────────────────────────────────────────────────────┤
│[3] Updates   Installed v1.4.2 · Stage STABLE                                 │
│   Offered v1.5.0 (PILOT) · signed ✓ · installs when queues are empty and     │
│   outside peak hours (after 03:00)                                           │
│   History: v1.4.2 INSTALLED 20 Nov · v1.4.1 ROLLED_BACK 12 Nov (health ✗)    │
│                                    [ Schedule install ] (support)            │
│[4] Replace this agent → pair the spare, then revoke this one in Back office  │
└──────────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Pairing | A one-time code with device type EDGE_AGENT, bound to one branch (FR-SYN-012). The code is issued from the back-office device slot. | `org_pairDevice` · `org.device.paired` |
| 2 | Setup steps | The TLS key pair is generated on the agent and never leaves it. The CSR is sent, the certificate is issued by ACME DNS-01, then the snapshots download (AC-1). Each step shows its state and a retry. | `syn_requestAgentCertificate` · `syn_getAgentCertificate` · `syn_getSnapshot` |
| 3 | Updates | The offered release with stage and signature check. Install conditions: queues empty and outside peak hours. A bad signature is refused (AC-2); a failed health check rolls back (AC-3). History of states. Support can schedule an install. | `syn_getAgentUpdateOffer` · `syn_reportAgentUpdateStatus` · `syn_scheduleAgentUpdate` · `sync.agent_update.failed` |
| 4 | Replace | Guidance for swapping in the spare appliance (sync §9.6); revocation is done in the back office | `org_revokeDevice` |

| State | Behaviour |
|---|---|
| Loading | Step list with spinners |
| Empty | Unpaired: only the code entry is shown |
| Error | `PAIRING_CODE_INVALID`, `LIMIT_REACHED` (EC-065), `AGENT_CSR_INVALID`, `AGENT_CERTIFICATE_PENDING` ("Waiting for the certificate — DNS check may take a few minutes"), `AGENT_UPDATE_NOT_ALLOWED`, `AGENT_NOT_PAIRED` |
| Offline | Pairing, certificate and updates are `online-only`: "Needs the internet". The installed state and the history stay visible. |
| No permission | Schedule install is shown only to support with `sync.edge_agent.manage`; branch managers see the state |

**Notes**
- Design gap UX-EDG-2: the inventory names an "update channel" choice, but the contract has release stages (CANARY → PILOT → STABLE) assigned by the platform, with no per-agent channel operation. Proposed: branch users only see the stage; support moves an agent with `syn_scheduleAgentUpdate`. Reword the inventory row (CR candidate).

---

**Design gap UX-EDG-1 (all three screens).** The contract defines the agent's LAN subset of the cloud API and its sockets ([sync §9.1](../../sync/offline-sync-protocol.md#91-lan-api-subset-fr-syn-004), [edge-agent.asyncapi.yaml](../../sync/edge-agent.asyncapi.yaml)). It does not define:
- the page's own read endpoint (agent status, LAN clients, queues, appliance health);
- how a staff user signs in to the page from a browser that is not a paired device.

Proposed: add an agent-local `GET /local/status` and a local PIN sign-in (cached verifiers, `sync.status.view`) to the edge-agent contract. CR candidate for D-05/D-09.

## Not in R1
None: all three edge-agent screens are R1.
