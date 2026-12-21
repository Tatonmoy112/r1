# Threat model — Offline sync and edge agent (SYN)

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [threat model](../README.md), [abuse cases](../abuse-cases.md), [security-architecture](../../../07-architecture/security-architecture.md), [offline-sync-protocol](../../sync/offline-sync-protocol.md), [FR-SYN](../../../04-requirements/functional/FR-SYN.md), [TC-SYN](../../test-cases/TC-SYN.md), [TC-SEC](../../test-cases/TC-SEC.md)

**FRs in scope:** FR-SYN-001, FR-SYN-002, FR-SYN-003, FR-SYN-004, FR-SYN-005, FR-SYN-006, FR-SYN-007, FR-SYN-008, FR-SYN-009, FR-SYN-010, FR-SYN-011, FR-SYN-012, FR-ORD-016

Every mutating action goes through the device outbox (BR-SYN-004). Online, commands go to the cloud; when the internet is down, staff devices talk to the edge agent over WSS on the LAN (publicly trusted certificate, Chrome Local Network Access), and the agent replays to the cloud later, where every command is validated again. The agent also receives signed updates and its TLS certificate through a CSR ([ADR-007](../../../11-adr/ADR-007-offline-edge-agent.md)).

## Data flow

```mermaid
flowchart LR
  subgraph LAN["Branch LAN: semi-trusted"]
    D["Staff device: local store and outbox"]
    AG["Edge agent: mirror, leases, spool"]
    RH["Rogue LAN host"]
  end
  subgraph INET["Internet: untrusted"]
    WEB["Malicious web page in a staff browser"]
  end
  subgraph CLOUD["Cloud VPC: trusted"]
    SYNC["Sync API"]
    UPD["Update and certificate service"]
    DB[("PostgreSQL with RLS")]
  end
  D -->|"online: commands, device token"| SYNC
  D -->|"offline: WSS, device token"| AG
  AG -->|"replay, leases, counters"| SYNC
  SYNC --> DB
  UPD -->|"signed releases, certificate for CSR"| AG
  RH -.->|"impersonation, flooding"| AG
  WEB -.->|"DNS rebinding attempt"| AG
```

## Assets and entry points

- **Assets:** the device local store and outbox; the agent mirror; number leases (`syn.number_lease`) and invoice counters (`syn.invoice_counter_mirror`); the agent private key and certificate (`org.edge_agent`); agent releases (`syn.agent_release`); conflict cases (`syn.conflict_case`); cached PIN verifiers.
- **Entry points:** `syn_uploadCommands`, `syn_pullChanges`, `syn_getSnapshot`, `syn_allocateNumberLease`, `syn_extendOfflineWindow`, `syn_resolveConflictCase`, `syn_reportInvoiceCounters`, `syn_requestAgentCertificate`, `syn_getAgentUpdateOffer`, `syn_scheduleAgentUpdate`, the agent WSS endpoint on the LAN.

## Threats

| THR | STRIDE | Threat | Entry point / asset | L | I | Risk | Controls | Residual | Verified by |
|---|---|---|---|---|---|---|---|---|---|
| THR-SYN-01 | S | A command is sent under another device's identity | `syn_uploadCommands` · `syn.device_command_log` | L | H | Medium | Device token bound to device ID and branch; commands signed with the device key; per-device sequence (BR-SYN-005) | Low | TC-SYN-003-05 |
| THR-SYN-02 | S | A rogue host on the LAN impersonates the edge agent to collect PINs and commands | agent WSS endpoint | M | H | High | Publicly trusted certificate for the agent's own hostname (NFR-SEC-007); devices use only the hostname from pairing; plain HTTP/WS refused | Low | TC-NFR-SEC-007-52, TC-NFR-SEC-007-01 |
| THR-SYN-03 | S | A web page opened in a staff browser reaches the agent by DNS rebinding | agent LAN API | L | H | Medium | Agent checks Host and Origin; Local Network Access permission granted only at pairing (NFR-SEC-007) | Low: router rebinding protection can break LAN mode instead; tracked as R-504 and R-505 | TC-NFR-SEC-007-51, TC-NFR-SEC-007-02 |
| THR-SYN-04 | T | The local store is edited so a queued command no longer matches its offline approval | outbox · `iam.approval` | M | H | High | Approval bound to the command hash (BR-IAM-010); the cloud revalidates every replayed command; `sync.command.rejected` raises a conflict case | Low | TC-SYN-003-51, TC-IAM-006-04 |
| THR-SYN-05 | T | A malicious or older agent build is installed through the update channel | `syn_getAgentUpdateOffer` · `syn.agent_release` | L | H | Medium | Signature check (FR-SYN-012); staged CANARY, PILOT, STABLE rollout (`syn_scheduleAgentUpdate`); downgrade refused; rollback on failed health check | Low | TC-SYN-012-02, TC-NFR-SEC-008-51 |
| THR-SYN-06 | T | Someone with physical access gains root on the agent appliance and alters the mirror or LAN answers | agent appliance | L | H | Medium | OS disk encryption on the appliance (Q-159); private key generated on the box and never exported (NFR-SEC-008); cloud revalidates all replayed commands (BR-SYN-007); revoke with `org_revokeDevice` | Medium: during an outage the branch trusts the agent until it syncs | TC-NFR-SEC-008-52, TC-SYN-003-51 |
| THR-SYN-07 | R | Offline actions are disputed after sync (who, when, on which device) | `syn.device_command_log` · `ord.order_event` | M | M | Medium | Client time, server receive time and device sequence on every event (FR-ORD-015); actor IDs forwarded by the agent | Low | TC-ORD-015-02 |
| THR-SYN-08 | I | A stolen device or agent disk exposes branch data | local store · agent mirror | M | M | Medium | Only own-branch data, older data purged (BR-SYN-001); no card data; OS disk encryption on managed devices (Q-159) | Low | TC-SYN-001-03, TC-NFR-SEC-005-51 |
| THR-SYN-09 | I | The agent's private key leaks through a backup, log or support bundle | `org.edge_agent` key material | L | H | Medium | Agent sends only a CSR (`syn_requestAgentCertificate`, NFR-SEC-008); key excluded from bundles and logs | Low | TC-NFR-SEC-008-01 |
| THR-SYN-10 | D | A device floods uploads or hoards number leases so others cannot get numbers | `syn_uploadCommands` · `syn_allocateNumberLease` | L | M | Low | Per-device rate limits and outstanding-lease cap (NFR-SEC-006) | Low | TC-NFR-SEC-006-53 |
| THR-SYN-11 | D | The offline window is extended again and again to keep working outside cloud controls | `syn_extendOfflineWindow` | M | M | Medium | Maximum offline duration with warnings (FR-SYN-007); extension needs `sync.offline.extend` and emits `sync.offline.extended` | Low | TC-POS-010-03 |
| THR-SYN-12 | E | A revoked device keeps working against the agent on the LAN | agent LAN API · `org.device_credential` | M | H | High | Agent refuses revoked credentials (BR-ORG-011, `org.device.revoked`); commands created after revocation are quarantined | Low | TC-ORG-009-02, TC-ORG-009-03 |
| THR-SYN-13 | E | Offline mode is used to exceed limits that the cloud would enforce | outbox · offline limits | M | M | Medium | Reduced offline discount limit (FR-PRC-008); online-only operations stay online (BR-SYN-010); offline refunds stay REQUESTED | Low | TC-PRC-008-07, TC-POS-013-03 |
