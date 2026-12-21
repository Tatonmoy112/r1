# Runbook: Edge Agent Down, Replacement & Spare Swap

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [edge-agent-appliance](../edge-agent-appliance.md), [offline-sync-protocol](../../sync/offline-sync-protocol.md), [hardware-lab](../../hardware-lab.md), [observability](../observability.md)

| Field | Value |
|---|---|
| Purpose | Restore LAN printing and offline capability at a branch when its agent fails; handle long offline periods and replay stalls |
| Owner | Platform support (remote); branch manager (on site); field technician (hardware) |
| Triggered by | AL-23 heartbeat missing, AL-15/16 offline capacity, AL-17 replay stalled, AL-26 print failures, AL-04 LAN latency, or a branch call |
| Target | Service back within 30 min with the spare (hardware-lab E6) |

## Preconditions
- The branch has a pre-imaged, unpaired spare appliance on site, with its image version labelled.
- Support has device-management rights for the tenant through audited platform support access.
- The manager can sign in to the admin app on a phone or the POS.

## Triage (remote, ≤ 10 min)
1. Open the branch in the **Branch operations** dashboard. Note the agent mode, last heartbeat, upstream queue depth, disk and certificate expiry.
2. Ask the manager to check the appliance power LED, the UPS and the network cable, then to open `https://<agent-id>.edge.<platform-domain>/status` (SCR-EDG-001) from the POS.

| Finding | Action |
|---|---|
| Status page loads, cloud unreachable | **Not an agent fault.** Branch internet is down. Branches run LAN_ONLY; check the offline window (AL-15). Extend it with `syn_extendOfflineWindow` only within the platform maximum and with the manager's request recorded. |
| Status page loads, replay stalled (AL-17) | Check `sync.command.rejected` and open conflicts (`syn_listConflictCases`). Poison commands are parked automatically; resolve them per [offline-sync-protocol §4.3](../../sync/offline-sync-protocol.md). |
| Printers fail, agent OK (AL-26) | Run `intg_testPrint`. Check the printer IP and DHCP reservation, paper, cover. |
| Status page does not load after power-cycling once | Go to the swap. |

## Swap steps (on site, guided by support)
1. In admin, **revoke** the old agent (`org_revokeDevice`). This invalidates its device token. Support requests certificate revocation, and the old A record is removed.
2. Connect the spare to the same LAN port and power it on. It shows the pairing page.
3. The manager creates a new EDGE_AGENT slot and pairing code (`org_issuePairingCode`) and enters the code on the spare's SCR-EDG-003 page.
4. Wait for the spare to show **ONLINE**: certificate issued, snapshots pulled (about 5–10 min).
5. Devices pick up the new agent host through configuration. On each POS, KDS or waiter device, accept the **Local Network Access** prompt if Chrome asks (R-505).
6. Run `intg_testPrint` on each printer, then submit a test order end to end in training mode.
7. Check that devices' outboxes drain. Commands that were only on the failed unit are re-sent from the device outboxes ([offline-sync-protocol §9.6](../../sync/offline-sync-protocol.md)).

## Verification
- Agent ONLINE and heartbeat present.
- Queue depths at 0.
- Test print OK on every printer.
- Invoice counters continue without gaps or duplicates (FR-SYN-006).
- No open `sync.conflict.raised` older than 1 h.

## Rollback
If the spare fails to pair, the branch keeps working ONLINE without LAN printing: KOTs queue in the cloud and receipts are owed. Escalate to a technician with a second spare. Do not re-activate the revoked unit.

## After the swap
- Bag the failed unit and send it for diagnosis. It is wiped (`org_confirmWipe`) or destroyed, never re-used without re-imaging.
- Order a new spare within 2 working days.

## Evidence
Support ticket with the timeline, the old and new device IDs, the test-print results and the counter check. Repeated failures of a model are fed into the [hardware-lab](../../hardware-lab.md) supported-hardware list review.
