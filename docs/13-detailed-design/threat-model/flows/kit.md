# Threat model — Kitchen and printing (KIT)

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [threat model](../README.md), [abuse cases](../abuse-cases.md), [security-architecture](../../../07-architecture/security-architecture.md), [FR-KIT](../../../04-requirements/functional/FR-KIT.md), [FR-INT](../../../04-requirements/functional/FR-INT.md), [TC-KIT](../../test-cases/TC-KIT.md), [TC-SEC](../../test-cases/TC-SEC.md), [hardware lab](../../hardware-lab.md)

**FRs in scope:** FR-KIT-001, FR-KIT-002, FR-KIT-003, FR-KIT-004, FR-KIT-005, FR-KIT-006, FR-KIT-007, FR-KIT-009, FR-KIT-010, FR-KIT-011, FR-KIT-012, FR-KIT-015, FR-INT-001, FR-INT-002, FR-ORG-006, FR-ORG-010

Fired items become station tickets. KDS devices show them; the edge agent renders KOTs, receipts and drawer kicks and sends them to network or USB printers in every connectivity mode (BR-INT-001). Thermal printers speak raw ESC/POS over TCP and have no authentication of their own, so the branch network is part of this flow's trust boundary.

## Data flow

```mermaid
flowchart LR
  subgraph CLOUD["Cloud VPC: trusted"]
    API["API"]
    Q["Print-job queue"]
  end
  subgraph LAN["Branch LAN: semi-trusted"]
    AG["Edge agent"]
    KDS["KDS and expo devices"]
    PR["Thermal printers, raw TCP"]
    DR["Cash drawer on printer port"]
    ROGUE["Any other LAN host"]
  end
  API -->|"tickets"| KDS
  API --> Q
  AG -->|"pull jobs with device token"| Q
  AG -->|"ESC/POS"| PR
  PR -->|"kick pulse"| DR
  KDS -->|"bump, recall"| API
  ROGUE -.->|"no authentication on printer port"| PR
```

## Assets and entry points

- **Assets:** kitchen tickets and their station routing; print jobs (`kit.print_job`) with deterministic IDs; printers and the cash drawer attached to the receipt printer; KDS devices.
- **Entry points:** `kit_bumpTicket`, `kit_bumpTicketItem`, `kit_recallTicket`, `kit_reprintTicket`, `kit_pullPrintJobs`, `kit_reportPrintJob`, `kit_retryPrintJob`, `kit_cancelPrintJob`, `intg_testPrint`, `intg_testDrawerKick`, `org_setStationDevices`, the printer's raw TCP port on the LAN.

## Threats

| THR | STRIDE | Threat | Entry point / asset | L | I | Risk | Controls | Residual | Verified by |
|---|---|---|---|---|---|---|---|---|---|
| THR-KIT-01 | S | A host on the branch network sends raw ESC/POS to a printer: fake KOTs, fake receipts, or a drawer-kick pulse that opens the cash drawer without a sale | printer TCP port · cash drawer | M | H | High | Printing only through the agent (BR-INT-001); guest Wi-Fi isolated from the staff network at install (site survey, hardware-lab router with VLAN/SSID isolation); drawer variance found at shift close (FR-CSH-005) | High: printers cannot authenticate; protection depends on site network segmentation outside the product | TC-NFR-SEC-007-54, TC-CSH-005-01 |
| THR-KIT-02 | S | An unregistered device poses as a KDS to receive tickets | edge agent LAN API · station binding | L | M | Low | Only registered active devices of the branch may use the agent (BR-SYN-006); KDS bound to a station (`org_setStationDevices`) | Low | TC-SYN-004-03, TC-ORG-006-04 |
| THR-KIT-03 | T | A print job is altered or reported for another branch | `kit_reportPrintJob` · `kit.print_job` | L | M | Low | Jobs come from the cloud or an authenticated device; deterministic job IDs (BR-KIT-008, BR-SYN-008); device token bound to branch | Low | TC-INT-001-06, TC-KIT-006-51 |
| THR-KIT-04 | T | Printer control sequences in a note or product name cut paper, kick the drawer or change printer settings | `ord_submitGuestOrder` · KOT text | M | H | High | Notes plain text and length-limited (BR-ORD-018); renderer strips control bytes before ESC/POS encoding | Low | TC-KIT-006-52 |
| THR-KIT-05 | R | Kitchen staff deny bumping or recalling a ticket | `kit_bumpTicket` · `kit_recallTicket` | L | L | Low | Idempotent bumps with actor and device (BR-KIT-005); recall window (BR-KIT-006); order timeline | Low | TC-KIT-003-03, TC-ORD-015-01 |
| THR-KIT-06 | R | A manual reprint produces a second KOT for food that is never billed, and nobody owns it | `kit_reprintTicket` | M | M | Medium | Reprints labelled REPRINT and audited (BR-KIT-009, FR-KIT-006); permission `kitchen.ticket.reprint` | Low | TC-KIT-006-03 |
| THR-KIT-07 | I | A KDS shows other stations' tickets or prices | KDS · station queue | L | L | Low | KDS shows no prices or payment data (BR-KIT-003); station-bound queues | Low | TC-KIT-002-06 |
| THR-KIT-08 | I | An agent pulls another branch's print jobs | `kit_pullPrintJobs` | L | H | Medium | Device token bound to device and branch; RLS (NFR-SEC-001) | Low | TC-KIT-006-51 |
| THR-KIT-09 | D | Printer offline, out of paper or flooded stops the kitchen | printer queue | M | M | Medium | Retry with alert, job stays queued (FR-KIT-006 AC-2); printing continues if the KDS fails (FR-KIT-006 AC-4); paper-ticket SOP | Medium: agent and cloud both down stops tickets; tracked as R-306 | TC-KIT-006-02, TC-KIT-006-04, TC-KIT-015-03 |
| THR-KIT-10 | E | Kitchen staff bump or accept orders without the permission | `kit_bumpTicket` · `ord_acceptOrder` | L | M | Low | Server-side permission `kitchen.ticket.bump`; acceptance needs its own permission | Low | TC-KIT-003-04, TC-ORD-005-05 |
