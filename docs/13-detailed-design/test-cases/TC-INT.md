# Test Cases — INT (Integrations: printers, cash drawer, barcode scanner)

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [test-cases README](README.md), [FR-INT](../../04-requirements/functional/FR-INT.md), [edge-cases](../../10-quality/edge-cases.md)

Execution fields for every row: Actual result: — · Status: Not run · Last run: —

### FR-INT-001 — ESC/POS network/USB receipt and kitchen printers via edge agent

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-INT-001-01 | FR-INT-001 AC-1 | none | A test page prints from admin for each registered printer | Hardware | Positive | Hardware lab · Epson-class and Xprinter-class 80 mm LAN printers | 1. Test print on each printer. | Both print an EN+BN test page; jobs DONE | `intg_testPrint` `kit_reportPrintJob` | P0 | S2 | Manual by design | Hardware lab |
| TC-INT-001-02 | FR-INT-001 AC-2 | EC-071 | An EN + BN 30-line receipt prints legibly within 2 s p95 | Hardware | Boundary | Hardware lab · 30-line bilingual receipt · 20 prints per printer | 1. Print the receipt repeatedly. 2. Time submit-to-cut. | Legible raster Bangla; p95 ≤ 2 s (NFR-L10N-003) | `bil_reprintInvoice` `kit_reportPrintJob` | P0 | S2 | Manual by design | Hardware lab |
| TC-INT-001-03 | FR-INT-001 AC-3 | EC-005 | Printer offline or out of paper: status on POS, retry, no duplicate printout | Hardware | Negative | Receipt printer with the paper removed after payment | 1. Pay a check. 2. Restore paper. | Sale complete; POS shows printer status; job retried; one printout (REPRINT marker if output was partial); `kitchen.print_job.failed` on threshold | `pay_recordPayment` `kit_reportPrintJob` `kitchen.print_job.failed` | P0 | S1 | Manual by design | Hardware lab |
| TC-INT-001-04 | FR-INT-001 AC-4 | none | A certified printer list is maintained from hardware testing | UAT | Positive | Hardware lab results for the release candidate | 1. Review the certified list against TC-INT-001-01..03 results. | Every listed model passed; failures removed; list versioned with the release | UI-only | P0 | S3 | Manual by design | Hardware lab |
| TC-INT-001-05 | FR-INT-001 AC-5 | none | Silent printing goes through the agent in every mode, and the queue drains after an agent outage | Integration | Equivalence | Printer emulator · agent present · modes ONLINE and LAN_ONLY; then agent stopped | 1. Print a KOT in ONLINE. 2. In LAN_ONLY. 3. Stop the agent, fire 2 orders, restart it. | 1–2. Jobs pulled and printed by the agent. 3. Printing pauses; `EDGE_AGENT_REQUIRED` for direct print requests; queue drains on recovery without duplicates | `kit_pullPrintJobs` `kit_reportPrintJob` `intg_testPrint` | P0 | S1 | To automate (integration) | CI |
| TC-INT-001-06 | FR-INT-001 AC-3 | none | Print jobs are idempotent by deterministic job ID | Idempotency | Negative | Same KOT job submitted twice by retrying devices | 1. Submit the job twice. | One printout; second report is a duplicate with no effect | `kit_reportPrintJob` | P0 | S2 | To automate (idem) | CI |

### FR-INT-002 — Cash drawer kick via printer

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-INT-002-01 | FR-INT-002 AC-1 | none | The drawer opens on cash capture and on permitted no-sale | Hardware | Positive | Hardware lab · drawer on the register printer · open shift | 1. Capture a cash payment. 2. No-sale with permission and reason. 3. Card payment. | Drawer opens for 1 and 2 (DRAWER_KICK job), not for 3 | `pay_recordPayment` `csh_openDrawerNoSale` `intg_testDrawerKick` | P0 | S2 | Manual by design | Hardware lab |
| TC-INT-002-02 | FR-INT-002 AC-2 | EC-074 | A kick failure is shown, audited, and the payment stays recorded | Hardware | Negative | Drawer cable unplugged | 1. Capture a cash payment. | Payment captured; cashier told to open the drawer with the key; failure audited | `pay_recordPayment` `kit_reportPrintJob` | P1 | S2 | Manual by design | Hardware lab |
| TC-INT-002-03 | FR-INT-002 AC-2 | EC-074 | Drawer-kick failure handling with the printer emulator | Integration | Negative | Emulator returns an error for the kick command | 1. Capture a cash payment. | Payment `payments.payment.captured`; DRAWER_KICK job FAILED and audited; POS alert | `pay_recordPayment` `kit_reportPrintJob` `payments.payment.captured` | P1 | S2 | To automate (integration) | CI |

### FR-INT-003 — Barcode scanner (keyboard-wedge) input

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-INT-003-01 | FR-INT-003 AC-1 | none | Scanner input is recognised and matched to the product barcode | E2E | Positive | POS with cached device catalog containing barcode 8941000000017 | 1. Simulate fast keystrokes plus Enter for the barcode. | Product added to the cart; normal typing is not mistaken for a scan | `cat_getDeviceCatalog` | P2 | S3 | To automate (e2e) | Test |
| TC-INT-003-02 | FR-INT-003 AC-1 | none | An unknown barcode shows "not found" | E2E | Negative | Barcode not in the catalog | 1. Scan it. | "Not found" message; cart unchanged | UI-only | P2 | S4 | To automate (e2e) | Test |
