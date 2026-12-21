# Threat model — Device pairing and revocation (DEV)

> Status: Approved v1.0 (Wave C, APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [threat model](../README.md), [abuse cases](../abuse-cases.md), [security-architecture](../../../07-architecture/security-architecture.md), [ADR-012](../../../11-adr/ADR-012-authentication-devices-pin.md), [FR-ORG](../../../04-requirements/functional/FR-ORG.md), [TC-ORG](../../test-cases/TC-ORG.md), [TC-SEC](../../test-cases/TC-SEC.md)

**FRs in scope:** FR-ORG-007, FR-ORG-008, FR-ORG-009, FR-IAM-002, FR-IAM-008, FR-SYN-012, FR-CSH-001

An admin creates a device slot and issues a one-time pairing code. The device exchanges the code and its generated public key for a device token bound to device, tenant and branch, and is granted Local Network Access for the agent. Admins can suspend, revoke and wipe devices; a revoked device uploads its outbox, then wipes.

## Data flow

```mermaid
flowchart LR
  subgraph CLOUD["Cloud VPC: trusted"]
    ADM["Admin web"]
    API["API"]
    DB[("PostgreSQL with RLS")]
  end
  subgraph LAN["Branch LAN: semi-trusted"]
    D["New or paired device"]
    AG["Edge agent"]
  end
  subgraph INET["Internet: untrusted"]
    X["Attacker or thief"]
  end
  ADM -->|"create slot, issue code, revoke"| API
  D -->|"code and public key"| API
  API -->|"device token"| D
  API --> DB
  D -->|"device token on LAN"| AG
  API -->|"revocation list"| AG
  X -.->|"code guessing, stolen device"| API
```

## Assets and entry points

- **Assets:** pairing codes (`org.device_pairing_code`); device credentials (`org.device_credential`) and device key pairs; device profile (branch, role mode, station, register); cached PIN verifiers and local data on the device.
- **Entry points:** `org_createDevice`, `org_issuePairingCode`, `org_pairDevice` (public), `org_updateDevice`, `org_suspendDevice`, `org_reactivateDevice`, `org_revokeDevice`, `org_confirmWipe`, `org_reportHeartbeat`, `iam_startDeviceUserSession`.

## Threats

| THR | STRIDE | Threat | Entry point / asset | L | I | Risk | Controls | Residual | Verified by |
|---|---|---|---|---|---|---|---|---|---|
| THR-DEV-01 | S | Pairing codes are guessed or intercepted to register a rogue device | `org_pairDevice` · `org.device_pairing_code` | L | H | Medium | Single-use 8-character code, 15-minute expiry, rate-limited (BR-ORG-008); only `org.device.pair` holders issue codes (`org_issuePairingCode`) | Low | TC-ORG-007-02, TC-ORG-007-03 |
| THR-DEV-02 | S | A device token is copied to another device | `org.device_credential` | L | H | Medium | Token bound to device ID and device key; rotated every 30 days; binding failure revokes it (ADR-012) | Low | TC-IAM-008-04 |
| THR-DEV-03 | T | A device changes its own branch, role mode or station | `org_updateDevice` · device profile | L | M | Low | One branch and one role mode per device (BR-ORG-009); profile changes only by admins with `org.device.pair` | Low | TC-ORG-007-05, TC-ORG-006-04 |
| THR-DEV-04 | R | An admin denies revoking or suspending a device | `org_revokeDevice` · `org.device.revoked` | L | L | Low | Revoke and suspend audited with reason (FR-ORG-009 AC-3, FR-AUD-003) | Low | TC-ORG-009-05 |
| THR-DEV-05 | I | A thief brute-forces the cached PIN verifiers of a stolen device offline and learns a manager PIN that an insider then uses on another device of the branch | stolen device · cached PIN verifiers | M | H | High | Salted slow verifiers for branch staff only (BR-SYN-002, NFR-SEC-005); OS disk encryption (Q-159); PIN usable only on active devices of the branch (BR-IAM-003); revoke and wipe (`org_revokeDevice`); revoking the device forces a new PIN for every user cached on it and refuses the old PIN everywhere (BR-IAM-018, FR-ORG-009 AC-4, CR-007); approver PINs have at least 6 digits (BR-IAM-019) | High: a 4–6 digit PIN space falls to offline guessing whatever the hash cost. Since CR-007 a learned PIN is void once the device is revoked, so the exposure is the time from theft to revoke; it stays High until prompt revoke is part of the site procedure (R-508) | TC-NFR-SEC-005-51, TC-ORG-009-01, TC-ORG-009-07, TC-IAM-006-07 |
| THR-DEV-06 | I | A lost device shows open orders and customer details | device local store | M | M | Medium | Auto-lock (FR-IAM-008); minimal local data; wipe after revoke (BR-ORG-011) | Low | TC-ORG-009-01, TC-IAM-002-06 |
| THR-DEV-07 | D | Device slots are exhausted, or a compromised admin revokes every device in service | `org_createDevice` · `org_revokeDevice` | L | M | Low | Atomic device limit (BR-PLT-008); revoke needs `org.device.revoke` and is audited | Low | TC-PLT-006-02, TC-ORG-009-05 |
| THR-DEV-08 | E | A revoked or suspended device keeps acting offline and syncs later | outbox · `org.device.suspended` | M | M | Medium | Commands created after revocation are quarantined for review; suspended devices are blocked (FR-ORG-009) | Low | TC-ORG-009-03, TC-ORG-009-06 |
| THR-DEV-09 | E | A staff member not assigned to the branch uses a PIN on its device | `iam_startDeviceUserSession` | M | M | Medium | PIN accepted only for users assigned to the device's branch (BR-IAM-003) | Low | TC-IAM-002-04, TC-IAM-004-02 |
