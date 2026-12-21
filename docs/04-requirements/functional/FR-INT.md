# FR-INT — Integrations & Hardware

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [integrations-and-hardware](../../07-architecture/integrations-and-hardware.md) · [FR-SYN](FR-SYN.md) · [FR-PAY](FR-PAY.md) · [ADR-007](../../11-adr/ADR-007-offline-edge-agent.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | Integrations |
| Owns | IntegrationAccount (per tenant credentials, stored as secret references), AdapterConfig, WebhookInbox (inbound, deduplicated), WebhookOutbox (outbound), IntegrationLog, adapter health |
| Principle | Every external system sits behind an **adapter interface** owned by the consuming context (e.g. `PaymentGatewayPort`, `SmsPort`, `PrinterPort`, `FiscalPort`). Vendors can be swapped without changing domain code. **All vendor API facts are [Verify] until checked against official documentation and sandbox tests.** |
| Hardware path | Browsers cannot open raw TCP/USB to printers. **All printing and drawer kicks go through the Branch Edge Agent** (FR-SYN-005). |
| Out of scope | Building vendor SDKs; storing card data |

## 2. Requirements

### FR-INT-001 — ESC/POS network/USB receipt and kitchen printers via edge agent
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want receipts and KOTs to print on standard thermal printers, so that I can use affordable hardware.
- **Details:**
  - Supported in R1: **80 mm thermal ESC/POS printers over Ethernet (TCP 9100) that support `GS v 0` raster**; USB only when connected to the edge-agent host. Hardware-lab set: one Epson TM-T82III/TM-T20III-class and one Xprinter/Rongta-class LAN model [Confirmed Q-312 · G-SITE].
  - Bangla printing: **all** Bangla text is rendered as a raster image by the edge agent, so the printer's own fonts don't matter (NFR-L10N-003) [Confirmed Q-169].
  - Print jobs carry a template ID, data, printer ID and a deterministic job ID (BR-KIT-008).
- **Acceptance criteria:**
  - AC-1: A test page prints from admin for each registered printer.
  - AC-2: An English + Bangla receipt prints legibly on every printer in the supported list, within NFR-L10N-003 (≤ 2 s per 30-line receipt, p95).
  - AC-3: Printer offline or out of paper → status shown on POS, job retried, no duplicate printout.
  - AC-4: A certified printer list is maintained from hardware testing (stage 5).
  - AC-5: Silent printing of receipts and KOTs goes through the edge agent **in every connectivity mode, including ONLINE**. Browsers cannot open raw TCP/USB connections to printers. Every branch that prints therefore needs an edge agent, not only branches that need offline operation ([ADR-007](../../11-adr/ADR-007-offline-edge-agent.md)). **Direct printing without an agent is not in R1** [Confirmed Q-201]: while the agent is down, KOT printing pauses and the print queue drains on recovery; mitigations are UPS, watchdog/auto-restart and a pre-imaged spare appliance.
- **Business rules:** BR-INT-001
- **Depends on:** FR-SYN-005, FR-ORG-010

### FR-INT-002 — Cash drawer kick via printer
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want the drawer to open automatically on cash payment, so that I serve faster.
- **Acceptance criteria:**
  - AC-1: The ESC/POS drawer-kick command is sent to the register's printer on cash capture and on permitted no-sale (FR-CSH-004).
  - AC-2: A kick failure is shown and audited.
- **Depends on:** FR-CSH-001, FR-CSH-004

### FR-INT-003 — Barcode scanner (keyboard-wedge) input
`Release: R1 · Priority: P2 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to scan packaged-item barcodes, so that I add them quickly.
- **Acceptance criteria:**
  - AC-1: Scanner input (fast keystrokes + Enter) on the POS is recognized and matched to the SKU/barcode. An unknown code shows "not found".

### FR-INT-004 — SSLCommerz payment gateway
`Release: R2 · Priority: P0 · Status: [Proposed] [Verify]`
- **Story:** As an OWNER, I want to accept cards and MFS online through SSLCommerz, so that customers can pay online.
- **Acceptance criteria:**
  - AC-1: Implements `PaymentGatewayPort`: create session, redirect, IPN handling, transaction validation query, refund API (per vendor docs **[Verify]**).
  - AC-2: Sandbox certification tests pass before production.
  - AC-3: Credentials are per tenant (the tenant's own merchant account) **[Open Q-223]**.
- **Depends on:** FR-PAY-006, FR-INT-013

### FR-INT-005 — bKash payment API
`Release: R2 · Priority: P0 · Status: [Proposed] [Verify]`
- **Story:** As an OWNER, I want direct bKash checkout, so that the most common MFS works smoothly.
- **Acceptance criteria:**
  - AC-1: Implements create, execute, query and refund (tokenized checkout per bKash merchant docs **[Verify]**). Token refresh is handled.
  - AC-2: Duplicate execute calls are safe (FR-PAY-008).
- **Depends on:** FR-PAY-006

### FR-INT-006 — Nagad payment API
`Release: R2 · Priority: P1 · Status: [Proposed] [Verify]`
- **Story:** As an OWNER, I want Nagad checkout, so that more customers can pay.
- **Acceptance criteria:**
  - AC-1: Implements the gateway port per Nagad merchant docs **[Verify]**, with signature/encryption key management in the secret store.
- **Depends on:** FR-PAY-006

### FR-INT-007 — SMS gateway (local provider)
`Release: R2 · Priority: P0 · Status: [Proposed] [Verify]`
- **Story:** As an OWNER, I want SMS sent through a reliable Bangladeshi provider, so that OTPs and updates arrive.
- **Acceptance criteria:**
  - AC-1: Implements `SmsPort` (send, delivery-receipt callback, balance check).
  - AC-2: Failover to a secondary provider is configurable **[Proposed]**.
- **Depends on:** FR-NTF-002

### FR-INT-008 — Integrated card terminal
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As a CASHIER, I want the POS to drive the card terminal, so that amounts are never mistyped.
- **Acceptance criteria:**
  - AC-1: Vendor-specific (Q-207). Communication goes through the edge agent. Detail when planned.

### FR-INT-009 — Delivery aggregator integration [Open Q-224]
`Release: R3 · Priority: P1 · Status: [Open Q-224]`
- **Story:** As a BRANCH_MANAGER, I want aggregator orders (e.g. Foodpanda) to appear automatically in our system, so that staff don't re-key them.
- **Acceptance criteria:**
  - AC-1: Aggregator orders are ingested with `channel = AGGREGATOR`, mapped to catalog items, and accepted or rejected with status sync back (FR-ORD-025). Availability of partner APIs to us is unknown.

### FR-INT-010 — Accounting export
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As an ACCOUNTANT, I want daily sales, VAT and payment journals exported in a format my accounting software accepts, so that I avoid manual entry.
- **Acceptance criteria:**
  - AC-1: The export is configurable by account mapping. Target software **[Open Q-225]**.

### FR-INT-011 — Hotel PMS room posting
`Release: R4 · Priority: P2 · Status: [Proposed]`
- **Story:** As a hotel restaurant CASHIER, I want to charge a check to a guest room, so that the guest pays at checkout.
- **Acceptance criteria:**
  - AC-1 (key): Given an OPEN hotel-guest check and a valid room/folio confirmed by the PMS, when the cashier posts it to the room, then the check is settled by a ROOM_CHARGE payment that carries the PMS reference, and a PMS rejection leaves the check OPEN. Full criteria detailed when planned (R4).

### FR-INT-012 — Public API and outbound webhooks for partners
`Release: R4 · Priority: P2 · Status: [Proposed]`
- **Story:** As an enterprise tenant, I want an API and webhooks, so that I can connect my own systems.
- **Acceptance criteria:**
  - AC-1: OAuth client credentials per tenant, scoped permissions, signed webhooks. Detail when planned.

### FR-INT-013 — Integration adapter framework: retries, circuit breaker, logs, health
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As PLATFORM_SUPPORT, I want every integration to behave consistently under failure, so that outages are contained and diagnosable.
- **Details:**
  - Common adapter features:
    - timeouts
    - bounded retries with exponential backoff and jitter (only for idempotent operations)
    - circuit breaker per tenant+provider
    - request/response logging with secrets and PII redacted
    - health status
    - inbound webhook verification and an inbox with dedupe
  - An R1 subset uses the same conventions: printer via edge agent, and the **fiscal-device (EFD/SDC) port, present but with the adapter disabled** in R1; device integration in R2 (FR-BIL-011) [Confirmed Q-317 · G-TAX].
- **Acceptance criteria:**
  - AC-1: A provider outage opens the circuit after N failures. Dependent features show "temporarily unavailable" and alerts fire (NFR-OBS-002).
  - AC-2: Logs never contain API secrets, full phone numbers in bulk, or card data.
  - AC-3: Retries never re-run a non-idempotent call without an idempotency key.
- **Business rules:** BR-INT-002, BR-INT-003
- **Depends on:** NFR-OBS-001, NFR-SEC-004

### FR-INT-014 — Label printer / weighing scale
`Release: R4 · Priority: P2 · Status: [Proposed]`
- **Story:** As a STOREKEEPER, I want labels and scale readings, so that prepared items are labelled and weighed.
- **Acceptance criteria:**
  - AC-1 (key): Given a registered label printer or scale on the edge agent, when a weighed item is sold or labeled, then the captured weight/label data is attached to the order line, and device errors are shown without blocking manual entry. Full criteria detailed when planned (R4).

### FR-INT-015 — Maps/geocoding for delivery zones
`Release: R2 · Priority: P1 · Status: [Proposed] [Verify]`
- **Story:** As an ORG_ADMIN, I want to draw delivery zones on a map, and customers to pin their location, so that delivery validation works.
- **Acceptance criteria:**
  - AC-1: The map provider is behind an adapter. Bangladeshi address geocoding quality is to be evaluated **[Open Q-226]**.
- **Depends on:** FR-DLV-001

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-INT-001 | Printing and peripheral control from staff apps go only through the edge agent, never directly from cloud to device | [Proposed] | FR-INT-001, 002 |
| BR-INT-002 | Integration credentials are stored only in the secret manager and referenced by ID; they are never returned by APIs | [Proposed] | all |
| BR-INT-003 | Inbound callbacks are verified (signature or server-side validation) and deduplicated before any domain effect | [Proposed] | FR-INT-004..007, 013 |

## 4. Data touched
IntegrationAccount (tenant, provider, secret ref, mode sandbox/live), WebhookInbox (provider, external id, payload hash, processed_at), IntegrationLog, AdapterHealth, PrintJob (via SYN).

## 5. Permissions introduced
`integrations.account.manage` (OWNER, ORG_ADMIN; sensitive), `integrations.log.view` (ORG_ADMIN, PLATFORM_SUPPORT), `devices.printer.test` (BRANCH_MANAGER, SUPERVISOR).

## 6. Open questions
- **Q-223:** Will tenants use their own gateway/MFS merchant accounts, or will the platform act as an aggregator/sub-merchant? (Regulatory and settlement implications.)
- **Q-224:** Do Bangladeshi delivery aggregators (Foodpanda, Pathao Food, etc.) provide partner APIs for POS integration?
- **Q-225:** Which accounting software do target clients use (Tally, QuickBooks, local ERP, Excel)?
- **Q-226:** Which maps/geocoding provider gives acceptable quality and cost for Bangladeshi addresses?
