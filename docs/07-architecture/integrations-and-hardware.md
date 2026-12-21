# Integrations & Hardware

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [FR-INT](../04-requirements/functional/FR-INT.md), [FR-PAY](../04-requirements/functional/FR-PAY.md), [offline-and-sync](offline-and-sync.md), [security-architecture](security-architecture.md), [data-flow](data-flow.md), [bangladesh-context](../03-business-domain/bangladesh-context.md), [ADR-007](../11-adr/ADR-007-offline-edge-agent.md)

All content is **[Proposed]**. Vendor capabilities are **[Verify]** until checked against official documentation and a sandbox (guideline §20).

## 1. Integration architecture (ports and adapters)

Each external capability is a **port** (an interface owned by the consuming context) with one or more **adapters** in the Integrations context (FR-INT-013).

| Port (owner) | Operations | Adapters |
|---|---|---|
| `PaymentGatewayPort` (Billing & Payments) | `createIntent`, `getStatus`, `refund`, `parseCallback`, `verifyCallback` | SSLCommerz, bKash, Nagad (R2); `ManualReference` (R1: MFS/card reference recorded by staff) |
| `SmsPort` (Notifications) | `send(to, templateId, vars, locale)`, `getStatus` | BD SMS provider adapter(s) [Open Q-311] |
| `EmailPort` (Notifications) | `send` | Transactional email provider |
| `GeoPort` (Ordering/Delivery) | `geocode`, `distance`, `pointInZone` | Maps provider (R2) |
| `PrintPort` (Kitchen, Billing) | `print(jobType, templateId, payload, target)` | Edge-agent ESC/POS adapter (R1) |
| `FiscalDevicePort` (Billing) | `registerInvoice`, `getStatus` | R1: port present in the invoice path, **adapter disabled** (no device integration). Device integration in R2 (FR-BIL-011, P1) [Confirmed Q-317 · G-TAX] |
| `AggregatorPort` (Ordering) | `pullOrders` / `onOrderWebhook`, `updateStatus`, `syncMenu` | Delivery aggregators (R3) [Open Q-315] |
| `AccountingExportPort` (Reporting) | `exportJournal(period)` | CSV/Excel templates; specific packages R3 |

**Rules:**
- Domain code depends only on ports. Vendor SDKs and HTTP details stay inside adapters.
- Each tenant may have its **own merchant credentials** per provider (`IntegrationAccount`, encrypted). Platform-level credentials (e.g. a shared SMS sender) are also supported.
- Adapters are **feature-flagged per tenant/branch** through configuration (payment methods per channel, FR-PAY-001).

## 2. Inbound webhooks: inbox pattern

```mermaid
sequenceDiagram
  autonumber
  participant P as Provider
  participant API as API /integrations/{provider}/callbacks
  participant DB as webhook_inbox
  participant W as Worker
  participant CTX as Owning context (e.g. Payments)
  P->>API: callback (signed)
  API->>API: verify signature / credentials (fast, no business logic)
  API->>DB: insert (provider, externalId, payloadHash, received_at) ON CONFLICT DO NOTHING
  API-->>P: 2xx quickly
  W->>DB: claim pending rows
  W->>P: optional server-to-server validation [Verify per provider]
  W->>CTX: apply command (idempotent, state-machine guarded)
  W->>DB: mark processed / failed (with error, attempts)
```

- The dedupe key is the provider's unique transaction/event ID (NFR-REL-003).
- Unverifiable callbacks are stored with status `REJECTED_SIGNATURE` and raise an alert. They are never applied.
- The raw payload is stored (PII-scrubbed where possible) for dispute investigation, with retention per NFR-AUD-001.

## 3. Outbound calls: outbox, retries and circuit breaker

| Concern | Policy |
|---|---|
| Triggering | Outbound effects (SMS, aggregator status updates, accounting exports) are jobs created from outbox events, never inline in the user request. **Exception:** creating a payment intent is synchronous because the customer is waiting for the redirect. |
| Timeouts | Connect 3 s, overall 10 s default; payment intent creation 15 s [Proposed] |
| Retries | Exponential backoff with jitter (e.g. 5 s → 30 s → 2 min → 10 min → 1 h), max 8 attempts; only for retryable errors (network, 5xx, 429) |
| Idempotency | Provider idempotency keys where supported; our `intentId`/`messageId` as merchant reference everywhere |
| Circuit breaker | Per provider and tenant account: open after N consecutive failures in a window, half-open probe after cool-down; UI shows "MFS payments temporarily unavailable" and other methods remain |
| Dead letter | After the final attempt → DLQ + alert + visible in the integration log (admin) |
| Observability | Integration log per call: provider, operation, latency, outcome, correlation IDs (no secrets/PII) |

## 4. Provider catalog

| Provider / category | Use | Release | Integration style | Notes / verification |
|---|---|---|---|---|
| **SSLCommerz** (aggregator: cards, MFS, net banking) | QR/online/kiosk payments, refunds | R2 (FR-INT-004) | Hosted checkout session + IPN + server validation API | [Verify] current API version, IPN signature/validation method, refund API, sandbox availability, settlement report format |
| **bKash** (MFS) | Direct MFS payments | R2 (FR-INT-005) | Tokenized checkout (create/execute/query) + callbacks | [Verify] merchant onboarding, token lifetime, refund support, callback model |
| **Nagad** (MFS) | Direct MFS payments | R2 (FR-INT-006) | Merchant checkout API + callback | [Verify] encryption/signature requirements, refund support |
| MFS / card manual reference | Staff record external payments | R1 (FR-PAY-003, FR-PAY-007) | No API; staff enters transaction ID / approval code; reconciliation report | Duplicate-reference warning per branch/day |
| **SMS gateway** (local BD provider) | OTP, order ready, digital receipt | R2 (FR-INT-007) | HTTPS API; delivery reports via callback or polling | [Open Q-311] provider choice; [Verify] masking/sender ID registration rules and Bangla (Unicode) SMS segment pricing |
| Email provider | Admin notices, reports | R2 | HTTPS API / SMTP | Domain authentication (SPF/DKIM) per platform domain |
| **Maps / geocoding** | Delivery zones, distance fees | R2 (FR-INT-015) | HTTPS API; zones stored as polygons in Postgres | [Verify] coverage and pricing for BD addresses; consider zone polygons + manual address confirmation |
| **Delivery aggregators** | Ingest third-party orders, status sync | R3 (FR-INT-009, FR-ORD-025) | Partner API/webhooks (if offered) | [Open Q-315] partner API availability for BD aggregators; may require tablet-based manual entry fallback |
| **Accounting** | Journal export | R3 (FR-INT-010) | File export (CSV/XLSX) first; API later | [Open Q-316] which packages pilot clients use |
| **Fiscal device (EFD/SDC)** | VAT invoice registration | Interface R1 (disabled); integration R2 (FR-BIL-011) | Vendor/NBR-specified protocol | [Confirmed Q-317 · G-TAX]: pilot selection excludes highway locations; if the pilot already has an NBR-issued EFD it runs in parallel with cashier dual entry (R-503). See [bangladesh-context](../03-business-domain/bangladesh-context.md) |
| Hotel PMS | Room posting | R4 (FR-INT-011) | Vendor-specific | Later |

## 5. Hardware matrix

| Device | Use | Supported connection (R1 unless noted) | Path | Notes |
|---|---|---|---|---|
| **Receipt printer** (80 mm / 58 mm thermal, ESC/POS) | Receipts, pre-bills, invoices, Z reports | **Ethernet (TCP 9100)** preferred; USB to the agent host | Device → (cloud or LAN) → **edge agent** → printer | Browsers cannot print silently via raw TCP; the agent is required (FR-INT-001). **Supported: 80 mm thermal, ESC/POS, Ethernet, `GS v 0` raster.** All Bangla is printed as raster images by the agent, so the printer's own fonts don't matter (NFR-L10N-003) [Confirmed Q-312 · G-SITE]. USB only when attached to the agent host. |
| **Kitchen printer** (80 mm thermal, ESC/POS) | KOTs per station | Ethernet | Edge agent | Same requirements as the receipt printer [Confirmed Q-312]; place away from direct heat; buzzer support optional. Impact printers are not in the R1 validation set |
| **Cash drawer** | Cash handling | RJ11/RJ12 to receipt printer (drawer kick command) | Edge agent → printer | Only authorized commands; no-sale opens audited (FR-INT-002, FR-CSH-004) |
| **Barcode scanner** | Item lookup (retail-style items, coupons) | USB/Bluetooth HID (keyboard wedge) | Directly into the POS browser | No driver needed (FR-INT-003) |
| **POS terminal** | POS app | **Windows 10/11 15.6" touch all-in-one**, current Chrome or Edge, installed PWA | Device | Minimum spec: 4 GB RAM (8 GB recommended), wired LAN, BitLocker on. Not in R1: Android POS units with built-in printers (need a native bridge) [Confirmed Q-180 · G-SITE] |
| **Waiter device** | Waiter app | **Android 12+ phone (6"+)**, current Chrome, installed PWA | Wi-Fi | In-app alerts with the Screen Wake Lock API during shifts; web push best-effort; native wrapper re-evaluated in R3 (Q-009) [Confirmed Q-304]. Battery and Wi-Fi coverage survey per branch |
| **KDS screen** | Kitchen display | **10–13" Android 12+ tablet, or a 15–22" display with an Android box**, Chrome in kiosk mode; wall-mounted [Confirmed Q-180] | Wi-Fi or Ethernet | Bump bar R3 (FR-KIT-016); heat/grease-rated enclosures recommended |
| **Order-ready display** | Customer token display | Android TV / signage player browser | LAN | R2 (FR-KIT-013) |
| **Kiosk** | Self-ordering | Touch kiosk (Android or Windows) in kiosk/lock mode + receipt printer + optional payment device | LAN to agent | R2 (FR-KSK-*); lockdown via OS kiosk mode / MDM [Verify] |
| **Payment terminal** | Integrated card payments | Vendor SDK/protocol | Edge agent or vendor app | R3 (FR-INT-008, FR-PAY-016) [Open Q-318] bank/terminal vendor |
| **Edge agent host** | Branch agent | **Dedicated fanless mini-PC, Ubuntu Server LTS**, supplied and managed by the platform as an appliance; UPS; wired Ethernet. Not the POS PC | — | Pre-imaged spare appliance per city/cluster for fast swap [Confirmed Q-353 · G-SITE]; see [offline-and-sync](offline-and-sync.md#6-branch-edge-agent) |
| **Label printer / scale** | Bakery/deli labels, weighed items | USB/Ethernet | Edge agent | R4 (FR-INT-014) |
| **Network** | Everything | Business router; **one flat staff subnet with client isolation off on the staff SSID**; separate isolated guest Wi-Fi; DHCP reservations for the agent and printers [Confirmed Q-353 · G-SITE] | — | Router, switch, staff AP, agent, ≥ 1 POS and KOT printers on UPS ≥ 60 min [Confirmed Q-003 · G-SITE]. Mobile-data backup router recommended. Router must not block public DNS answers with private IPs (needed for the agent's WSS hostname, Q-357); otherwise add a DNS exception (R-504) |

### 5.1 Print pipeline

```mermaid
flowchart LR
  ev["Event (ticket created, check paid, reprint)"] --> job["Print job: template id, data, target printer, copies"]
  job --> agent["Edge agent spooler (persistent queue)"]
  agent --> rend["Render: text or raster (Bangla), logo, QR"]
  rend --> prn["Printer TCP 9100 / USB"]
  prn --> st["Status: OK / paper out / offline"]
  st --> agent
  agent --> back["Status event to cloud and devices"]
```

- Templates are per branch (FR-CFG-009): receipt, pre-bill, VAT invoice, KOT, change-KOT (voids/modifications, FR-KIT-005), shift X/Z.
- Job IDs are idempotent (e.g. `ticketId+version+copy`), so a retry never prints a duplicate KOT unless reprint is requested explicitly (FR-KIT-011). Reprints are marked "REPRINT" and audited (FR-BIL-009).
- Paper-out or offline printer: the job stays queued, devices show an alert, and the job can be rerouted to a backup printer if configured.

## 6. Hardware validation checklist (per model, before it goes on the supported list)

| # | Check | Pass criteria |
|---|---|---|
| 1 | ESC/POS compatibility | Text, bold, sizes, cut, logo raster print correctly |
| 2 | Bangla rendering | Receipt with Bangla product names prints legibly (raster) within NFR-L10N-003 (≤ 2 s per 30-line 80 mm receipt, p95) |
| 3 | Network behaviour | Recovers after printer power cycle without agent restart; correct status for paper out and cover open |
| 4 | Drawer kick | Opens on command; no unintended opens |
| 5 | Throughput | 30 KOTs/min sustained without loss [Proposed] |
| 6 | Kitchen environment | Readability and durability of thermal KOTs accepted by the pilot kitchen |
| 7 | Device browser | Target Android/Windows Chromium version runs the PWA, IndexedDB persistence holds after reboot |
| 8 | Kiosk lockdown | Cannot exit the app; auto-restart after crash/power loss |
| 9 | Scanner | HID input recognized without focus problems in POS search |
| 10 | Documentation | Setup guide + troubleshooting steps written |

The resulting **supported hardware list** is maintained as a living document (stage 10 Maintain). **R1 hardware-lab validation set** [Confirmed Q-401 · G-SITE]: one Epson TM-T82III/TM-T20III-class LAN printer and one Xprinter/Rongta-class LAN printer, the POS all-in-one, an Android 12+ waiter phone, a KDS tablet and the agent mini-PC. Pilot-owned printers found at the site survey are validated before go-live.

### 6.1 R1 supported hardware matrix [Confirmed Q-180 · G-SITE]

| Role | Supported in R1 | Browser |
|---|---|---|
| POS | Windows 10/11 15.6" touch all-in-one | Current Chrome or Edge |
| Waiter | Android 12+ phone, 6"+ | Current Chrome |
| KDS | 10–13" Android 12+ tablet, or 15–22" display + Android box (kiosk mode) | Current Chrome |
| Printers | 80 mm thermal ESC/POS, Ethernet, `GS v 0` raster | — |
| Edge agent | Fanless mini-PC, Ubuntu Server LTS (platform appliance) | — |

The reference pilot profile (2 POS registers, 4 waiter devices, 2 KDS, 3 printers: 1 receipt and 2 KOT) sets the first purchase list (Q-103).

## 7. Open items

- **[Open Q-311]** Which SMS provider(s) will the platform use, and will tenants bring their own sender IDs?
- **Q-312 — Answered 2026-12-21:** printers are 80 mm thermal ESC/POS Ethernet with raster support; Bangla always rasterized by the agent; validation set in section 6 [Confirmed Q-312 · G-SITE].
