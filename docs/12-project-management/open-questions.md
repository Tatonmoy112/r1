# Open Questions & Decisions Register

> Status: Baseline v1.0 · Lifecycle stage: 3 — Approve (completed 2026-12-21, [APR-002](approval-log.md), [CR-001](change-control.md)) · Related: [risk-register](risk-register.md), [approval-log](approval-log.md), [scope-and-mvp](../01-overview/scope-and-mvp.md), [bangladesh-context](../03-business-domain/bangladesh-context.md)

Every **[Open]** item and most **[Assumption]** items in the documentation have a `Q-nnn` here. IDs were allocated in ranges per documentation area, so numbering is not contiguous. Several areas raised the **same underlying decision**; such questions are listed in a **decision cluster** with one *primary* ID. Answering the primary answers the whole cluster. IDs are never deleted: when answered, set **Status = Answered**, record the answer and the date, and raise a change request if an approved document changes ([change-control](change-control.md)).

**Blocking R1** = must be answered before Phase 2 detailed design of the affected area starts (stage 1 *Plan* of that work). Non-blocking items have a default **[Proposed]** answer in the referenced documents and can be confirmed later.

**Stage 3 outcome (2026-12-21):** all blocking R1 decisions were answered by the product owner (CR-001). Answers that still need an external authority carry a **go-live gate**: **G-TAX** (VAT consultant), **G-LEGAL** (legal counsel), **G-SITE** (site survey) or **G-ACCT** (accountant). The answer is the design basis now; the gate must be signed before R1 pilot go-live ([delivery-lifecycle](delivery-lifecycle.md)). If a gate contradicts an answer, the change goes through [change-control](change-control.md); the affected rules are configuration, not code.

## Summary

| Metric | Count |
|---|---|
| Question IDs registered | 154 |
| Distinct decisions (after clustering duplicates) | 100 |
| Distinct decisions **blocking R1** | 36 |
| Blocking R1 decisions answered | 36 |
| Question IDs answered (incl. cluster members) | 84 |
| Answers awaiting a go-live gate | 20 |

### Blocking R1 decisions by original answerer

| Primary Q | Decision | Answer from | Status |
|---|---|---|---|
| Q-221 | Accountant agreement on metric definitions & VAT return outputs | Accountant | **Answered** 2026-12-21 · G-ACCT |
| Q-227 | Pilot role limits (discount, void, refund, paid-out, variance) | Client | **Answered** 2026-12-21 |
| Q-351 | PDPO 2025: is restaurant customer data "restricted"/cross-border conditions? | Legal counsel | **Answered** 2026-12-21 · G-LEGAL |
| Q-003 | Does each pilot branch have LAN/Wi-Fi + router on UPS that survive internet outages? | Pilot client | **Answered** 2026-12-21 · G-SITE |
| Q-103 | Pilot profile: branches, tables, stations, menu size, staff, payment mix, existing hardware | Pilot client | **Answered** 2026-12-21 · G-SITE |
| Q-107 | Pilot POS takeaway kitchen release: on payment or on send? | Pilot client | **Answered** 2026-12-21 |
| Q-110 | Confirm OSC success targets as UAT exit criteria | Pilot client | **Answered** 2026-12-21 |
| Q-180 | Exact pilot devices (tablets, PCs, printers) | Pilot client | **Answered** 2026-12-21 · G-SITE |
| Q-312 | Printer models pilot restaurants already own | Pilot client | **Answered** 2026-12-21 · G-SITE |
| Q-210 | Drawer per cashier vs shared; waiter cash to till? | Pilot ops | **Answered** 2026-12-21 |
| Q-213 | QR session policy default STAFF_OPENS vs AUTO_OPEN; session PIN? | Pilot ops | **Answered** 2026-12-21 |
| Q-109 | Schedule pilot discovery interviews & baseline measurement | PO | **Answered** 2026-12-21 |
| Q-403 | QR order approval timeout escalation (minutes, to whom) | PO | **Answered** 2026-12-21 |
| Q-405 | Price change during open dine-in session: which price applies | PO | **Answered** 2026-12-21 |
| Q-006 | R1 card payments via standalone bank terminal with manual reference — acceptable? | PO + client | **Answered** 2026-12-21 |
| Q-404 | Business-day close with open orders: carry over vs must close | PO + client | **Answered** 2026-12-21 · G-ACCT |
| Q-104 | Owner self-approval of sensitive actions by default? | PO + pilot | **Answered** 2026-12-21 |
| Q-353 | Edge agent host: main POS PC or dedicated mini-PC? Pilot routers single subnet, client isolation off? | PO + pilot client | **Answered** 2026-12-21 · G-SITE |
| Q-251 | Item splits: fractional quantities or amount-share only? | PO + Tax advisor | **Answered** 2026-12-21 · G-TAX |
| Q-350 | Cloud provider choice (AWS/GCP/Azure/local BD DC) | PO + Tech lead | **Answered** 2026-12-21 |
| Q-201 | Direct printing from POS when cloud AND edge agent down required in R1? | PO/Architect | **Answered** 2026-12-21 |
| Q-209 | MFS_MANUAL allowed offline? | PO/Client | **Answered** 2026-12-21 |
| Q-305 | Offline price differs from server: device snapshot or server price wins on replay? | PO/Finance | **Answered** 2026-12-21 |
| Q-007 | Pilot VAT regime, rates & invoice format confirmed by tax advisor | Tax advisor | **Answered** 2026-12-21 · G-TAX |
| Q-008 | Is EFD/SDC fiscal device legally required for pilot client? | Tax advisor | **Answered** 2026-12-21 · G-TAX |
| Q-112 | SD applicability & invoice presentation | Tax advisor | **Answered** 2026-12-21 · G-TAX |
| Q-113 | Service charge in VAT base? legal calculation order | Tax advisor | **Answered** 2026-12-21 · G-TAX |
| Q-114 | Must menu prices be VAT-inclusive? | Tax advisor | **Answered** 2026-12-21 · G-TAX |
| Q-115 | Mushak 6.3 mandatory fields, numbering scope, reprint marking | Tax advisor | **Answered** 2026-12-21 · G-TAX |
| Q-116 | Legal invoice numbering for offline-issued invoices | Tax advisor | **Answered** 2026-12-21 · G-TAX |
| Q-118 | VAT record retention 5 or 6 years? | Tax advisor | **Answered** 2026-12-21 · G-TAX |
| Q-155 | Cash rounding allowed on VAT invoice? presentation | Tax advisor | **Answered** 2026-12-21 · G-TAX |
| Q-206 | Mushak forms (6.3, 6.7) mandatory fields & numbering reset | Tax advisor | **Answered** 2026-12-21 · G-TAX |
| Q-262 | One invoice per check (proposed)? | Tax advisor | **Answered** 2026-12-21 · G-TAX |
| Q-159 | Browser-PWA encryption at rest feasible or native shell needed? | Tech lead | **Answered** 2026-12-21 |
| Q-357 | Secure context (HTTPS) on branch LAN for SW when served by edge agent (local CA, public domain DNS-01, …) | Tech lead + Security | **Answered** 2026-12-21 |

### Decision clusters (duplicates answered together)

| Primary | Also answers |
|---|---|
| Q-008 | Q-117, Q-205, Q-317 |
| Q-116 | Q-204, Q-267, Q-307, Q-358 |
| Q-113 | Q-154, Q-261, Q-359 |
| Q-007 | Q-111, Q-153 |
| Q-118 | Q-173 |
| Q-351 | Q-123, Q-314, Q-219, Q-177 |
| Q-120 | Q-223 |
| Q-103 | Q-002 |
| Q-180 | Q-005, Q-126, Q-356, Q-215, Q-304 |
| Q-312 | Q-004, Q-401, Q-169 |
| Q-353 | Q-161, Q-306 |
| Q-357 | Q-176, Q-308 |
| Q-201 | Q-266 |
| Q-404 | Q-254 |
| Q-403 | Q-255 |
| Q-152 | Q-263 |
| Q-213 | Q-157 |
| Q-210 | Q-105, Q-265 |
| Q-227 | Q-208, Q-211, Q-164 |
| Q-318 | Q-207 |
| Q-224 | Q-150, Q-202, Q-315 |
| Q-316 | Q-225 |
| Q-311 | Q-121, Q-222 |
| Q-122 | Q-163, Q-179 |
| Q-124 | Q-360 |
| Q-167 | Q-250 |
| Q-310 | Q-171 |
| Q-301 | Q-175 |

## T1. Tax, VAT & invoicing (Bangladesh)

| ID | Question | Why it matters | Blocking R1 | Answer from | Cluster | Raised in | Status |
|---|---|---|---|---|---|---|---|
| Q-007 | Pilot VAT regime, rates & invoice format confirmed by tax advisor | Pricing/invoice correctness | Y | Tax advisor | **primary** | Main thread | **Answered** 2026-12-21 · G-TAX |
| Q-008 | Is EFD/SDC fiscal device legally required for pilot client? | FR-BIL-011 priority | Y | Tax advisor | **primary** | Main thread | **Answered** 2026-12-21 · G-TAX |
| Q-111 | Pilot VAT rate & tax category (AC/non-AC/hotel) | tax correctness | Y | Tax advisor | → Q-007 | Fork A (analysis, business domain, UI/UX) | Answered → Q-007 |
| Q-112 | SD applicability & invoice presentation | tax engine | Y | Tax advisor | — | Fork A (analysis, business domain, UI/UX) | **Answered** 2026-12-21 · G-TAX |
| Q-113 | Service charge in VAT base? legal calculation order | bill totals | Y | Tax advisor | **primary** | Fork A (analysis, business domain, UI/UX) | **Answered** 2026-12-21 · G-TAX |
| Q-114 | Must menu prices be VAT-inclusive? | price display | Y | Tax advisor | — | Fork A (analysis, business domain, UI/UX) | **Answered** 2026-12-21 · G-TAX |
| Q-115 | Mushak 6.3 mandatory fields, numbering scope, reprint marking | invoice template | Y | Tax advisor | — | Fork A (analysis, business domain, UI/UX) | **Answered** 2026-12-21 · G-TAX |
| Q-116 | Legal invoice numbering for offline-issued invoices | offline design | Y | Tax advisor | **primary** | Fork A (analysis, business domain, UI/UX) | **Answered** 2026-12-21 · G-TAX |
| Q-117 | EFD/SDC mandatory for pilot? integration method | FR-BIL-011, hardware | Y | Tax advisor/NBR | → Q-008 | Fork A (analysis, business domain, UI/UX) | Answered → Q-008 |
| Q-118 | VAT record retention 5 or 6 years? | NFR-AUD-001 | N | Tax advisor | **primary** | Fork A (analysis, business domain, UI/UX) | **Answered** 2026-12-21 · G-TAX |
| Q-153 | Current VAT/SD rates pilot category, dine-in vs takeaway | tax correctness | Y | Tax advisor | → Q-007 | Fork B1 (requirements part 1) | Answered → Q-007 |
| Q-154 | VAT on service charge per NBR? | calculation order | Y | Tax advisor | → Q-113 | Fork B1 (requirements part 1) | Answered → Q-113 |
| Q-155 | Cash rounding allowed on VAT invoice? presentation | invoice/rounding | Y | Tax advisor | — | Fork B1 (requirements part 1) | **Answered** 2026-12-21 · G-TAX |
| Q-165 | Combo revenue allocation to components | R2 reporting | N | Accountant | — | Fork B1 (requirements part 1) | Open |
| Q-173 | BD statutory retention for sales/VAT/audit records | NFR-AUD-001 | Y | Tax advisor/Legal | → Q-118 | Fork B1 (requirements part 1) | Answered → Q-118 |
| Q-204 | Non-contiguous offline invoice number ranges NBR-compliant? | offline invoicing | Y | Tax advisor | → Q-116 | Fork B2 (requirements part 2) | Answered → Q-116 |
| Q-205 | EFD/SDC for pilot? device? can sale complete if fiscal submission fails? | compliance FR-BIL-011 | Y | Tax advisor/Client | → Q-008 | Fork B2 (requirements part 2) | Answered → Q-008 |
| Q-206 | Mushak forms (6.3, 6.7) mandatory fields & numbering reset | invoice templates | Y | Tax advisor | — | Fork B2 (requirements part 2) | **Answered** 2026-12-21 · G-TAX |
| Q-218 | Loyalty redemption: payment method or discount (VAT base)? | tax treatment | N | Tax advisor | — | Fork B2 (requirements part 2) | Open |
| Q-221 | Accountant agreement on metric definitions & VAT return outputs | reporting correctness | Y | Accountant | — | Fork B2 (requirements part 2) | **Answered** 2026-12-21 · G-ACCT |
| Q-251 | Item splits: fractional quantities or amount-share only? | split UX, invoice layout | Y | PO + Tax advisor | — | Fork C (domain + workflows) | **Answered** 2026-12-21 · G-TAX |
| Q-261 | Is service charge VAT-able for pilot category? | calculation order | Y | Tax advisor | → Q-113 | Fork C (domain + workflows) | Answered → Q-113 |
| Q-262 | One invoice per check (proposed)? | invoice numbering | Y | Tax advisor | — | Fork C (domain + workflows) | **Answered** 2026-12-21 · G-TAX |
| Q-267 | Provisional offline invoice numbers legal, or edge-allocated ranges required? | compliance/offline | Y | Tax advisor | → Q-116 | Fork C (domain + workflows) | Answered → Q-116 |
| Q-307 | Provisional receipts offline with VAT invoice number assigned later — legal? | offline invoice numbering | Y | Tax advisor | → Q-116 | Fork D1 (architecture) | Answered → Q-116 |
| Q-317 | EFD/SDC legally required? spec? | FR-BIL-011 priority | Y | Tax advisor | → Q-008 | Fork D1 (architecture) | Answered → Q-008 |
| Q-358 | Can VAT invoice numbers be issued offline legally, or central/EFD? | offline receipts vs legal invoices | Y | Tax advisor | → Q-116 | Fork D2 (tech stack + ADRs) | Answered → Q-116 |
| Q-359 | BD VAT rounding & calculation-order rules, cash rounding | ADR-009 golden fixtures | Y | Tax advisor/accountant | → Q-113 | Fork D2 (tech stack + ADRs) | Answered → Q-113 |

## T2. Legal, privacy, hosting & commercial model

| ID | Question | Why it matters | Blocking R1 | Answer from | Cluster | Raised in | Status |
|---|---|---|---|---|---|---|---|
| Q-120 | Merchant-of-record model for online payments | licensing/liability | N (R2) | PO + Legal | **primary** | Fork A (analysis, business domain, UI/UX) | Open |
| Q-123 | PDPO 2025 permits Singapore/Mumbai hosting? | ADR-015 | Y | Legal | → Q-351 | Fork A (analysis, business domain, UI/UX) | Answered → Q-351 |
| Q-177 | BD personal data protection law status | privacy obligations | N | Legal | → Q-351 | Fork B1 (requirements part 1) | Answered → Q-351 |
| Q-219 | BD data-protection obligations (consent, retention, hosting) | privacy/hosting | Y | Legal | → Q-351 | Fork B2 (requirements part 2) | Answered → Q-351 |
| Q-223 | Tenant-owned merchant accounts vs platform aggregator | regulatory/settlement | N (R2) | Business/Legal | → Q-120 | Fork B2 (requirements part 2) | Open |
| Q-309 | Break-glass support access (notify tenant after) acceptable for P1 incidents? | support process/audit | N | PO/Legal | — | Fork D1 (architecture) | Open |
| Q-314 | Does BD regulation require in-country hosting? | region choice | Y | Legal/Tax advisor | → Q-351 | Fork D1 (architecture) | Answered → Q-351 |
| Q-350 | Cloud provider choice (AWS/GCP/Azure/local BD DC) | managed services, cost, region; ADR-015 | Y | PO + Tech lead | — | Fork D2 (tech stack + ADRs) | **Answered** 2026-12-21 |
| Q-351 | PDPO 2025: is restaurant customer data "restricted"/cross-border conditions? | hosting region, DPA, privacy notice | Y | Legal counsel | **primary** | Fork D2 (tech stack + ADRs) | **Answered** 2026-12-21 · G-LEGAL |

## T3. Pilot profile, hardware & devices

| ID | Question | Why it matters | Blocking R1 | Answer from | Cluster | Raised in | Status |
|---|---|---|---|---|---|---|---|
| Q-002 | Pilot size: branches, tables per branch, staff devices per branch | Capacity, hardware, licensing | Y | Pilot client | → Q-103 | Main thread | Answered → Q-103 |
| Q-003 | Does each pilot branch have LAN/Wi-Fi + router on UPS that survive internet outages? | Offline LAN mode depends on it | Y | Pilot client | — | Main thread | **Answered** 2026-12-21 · G-SITE |
| Q-004 | Pilot printer models (ESC/POS network/USB?) | Edge agent print support | Y | Pilot client | → Q-312 | Main thread | Answered → Q-312 |
| Q-005 | Pilot device platforms (Android phones/tablets for waiter/KDS; Windows PC or Android POS) | App/PWA testing matrix | Y | Pilot client | → Q-180 | Main thread | Answered → Q-180 |
| Q-102 | Single-device branch without edge agent (food truck/small café)? | offline design | N | PO | — | Fork A (analysis, business domain, UI/UX) | Open |
| Q-103 | Pilot profile: branches, tables, stations, menu size, staff, payment mix, existing hardware | capacity NFRs, hardware, stations | Y | Pilot client | **primary** | Fork A (analysis, business domain, UI/UX) | **Answered** 2026-12-21 · G-SITE |
| Q-126 | Pilot device types (POS PC vs tablet, waiter phones, KDS displays) | wireframes, hardware | Y | Pilot client | → Q-180 | Fork A (analysis, business domain, UI/UX) | Answered → Q-180 |
| Q-161 | Edge agent hardware & who supplies/supports | deployment, cost | Y | Business owner + Tech lead | → Q-353 | Fork B1 (requirements part 1) | Answered → Q-353 |
| Q-162 | Standby edge agent needed in R1? | resilience scope | N | Pilot client | — | Fork B1 (requirements part 1) | Open |
| Q-169 | Printers support Bangla natively or rasterize? | receipt/KOT rendering | Y | Tech lead + pilot hardware | → Q-312 | Fork B1 (requirements part 1) | Answered → Q-312 |
| Q-180 | Exact pilot devices (tablets, PCs, printers) | compatibility testing | Y | Pilot client | **primary** | Fork B1 (requirements part 1) | **Answered** 2026-12-21 · G-SITE |
| Q-214 | Kiosk hardware/OS & card integration | R2 kiosk | N | Client | — | Fork B2 (requirements part 2) | Open |
| Q-215 | POS hardware: Windows PC vs Android POS with built-in printer | edge agent printing path | Y | Client | → Q-180 | Fork B2 (requirements part 2) | Answered → Q-180 |
| Q-304 | Waiter devices Android phones; alerts must work with screen off? | web push vs native wrapper earlier | Y | Pilot client | → Q-180 | Fork D1 (architecture) | Answered → Q-180 |
| Q-306 | Edge agent OS at pilot (Windows/Linux/Android) | packaging/installer | Y | Pilot client/Tech lead | → Q-353 | Fork D1 (architecture) | Answered → Q-353 |
| Q-312 | Printer models pilot restaurants already own | hardware validation set | Y | Pilot client | **primary** | Fork D1 (architecture) | **Answered** 2026-12-21 · G-SITE |
| Q-353 | Edge agent host: main POS PC or dedicated mini-PC? Pilot routers single subnet, client isolation off? | agent reliability, LAN relay | Y | PO + pilot client | **primary** | Fork D2 (tech stack + ADRs) | **Answered** 2026-12-21 · G-SITE |
| Q-356 | Pilot POS hardware OS/versions | agent packaging, PWA support, NFR-COMP-001 | Y | Pilot client | → Q-180 | Fork D2 (tech stack + ADRs) | Answered → Q-180 |
| Q-401 | Pilot hardware models (printers, tablets, kiosk) | hardware lab & tests EC-040/071 | Y | Pilot client + PO | → Q-312 | Fork E | Answered → Q-312 |

## T4. Offline operation, edge agent & LAN security

| ID | Question | Why it matters | Blocking R1 | Answer from | Cluster | Raised in | Status |
|---|---|---|---|---|---|---|---|
| Q-159 | Browser-PWA encryption at rest feasible or native shell needed? | offline security, ADR-006/007 | Y | Tech lead | — | Fork B1 (requirements part 1) | **Answered** 2026-12-21 |
| Q-160 | Offline cash refunds with manager PIN allowed? | offline guardrails | N | Pilot client | — | Fork B1 (requirements part 1) | **Answered** 2026-12-21 |
| Q-176 | LAN TLS device↔agent mandatory for pilot? | offline security | Y | Tech lead/Security | → Q-357 | Fork B1 (requirements part 1) | Answered → Q-357 |
| Q-201 | Direct printing from POS when cloud AND edge agent down required in R1? | native shell need | Y | PO/Architect | **primary** | Fork B2 (requirements part 2) | **Answered** 2026-12-21 |
| Q-209 | MFS_MANUAL allowed offline? | offline payments | Y | PO/Client | — | Fork B2 (requirements part 2) | **Answered** 2026-12-21 |
| Q-266 | Direct printing when agent down / DEVICE_ONLY (needs native shell)? | hardware architecture | Y | Tech lead | → Q-201 | Fork C (domain + workflows) | Answered → Q-201 |
| Q-305 | Offline price differs from server: device snapshot or server price wins on replay? | replay conflict policy | Y | PO/Finance | — | Fork D1 (architecture) | **Answered** 2026-12-21 |
| Q-308 | TLS on branch LAN required for R1? | edge agent cert distribution | N | Security/Tech lead | → Q-357 | Fork D1 (architecture) | Answered → Q-357 |
| Q-357 | Secure context (HTTPS) on branch LAN for SW when served by edge agent (local CA, public domain DNS-01, …) | ADR-006/007 offline | Y | Tech lead + Security | **primary** | Fork D2 (tech stack + ADRs) | **Answered** 2026-12-21 |

## T5. Payments, cash, limits & approvals

| ID | Question | Why it matters | Blocking R1 | Answer from | Cluster | Raised in | Status |
|---|---|---|---|---|---|---|---|
| Q-006 | R1 card payments via standalone bank terminal with manual reference — acceptable? | Payment scope R1 | Y | PO + client | — | Main thread | **Answered** 2026-12-21 |
| Q-104 | Owner self-approval of sensitive actions by default? | SoD/approvals | Y | PO + pilot | — | Fork A (analysis, business domain, UI/UX) | **Answered** 2026-12-21 |
| Q-105 | Do waiters collect payment at table? | WAITER permissions, drawer accountability | Y | Pilot client | → Q-210 | Fork A (analysis, business domain, UI/UX) | Answered → Q-210 |
| Q-119 | Dynamic Bangla QR with auto-confirmation via API/aggregator? | R2 payments | N | Payment providers | — | Fork A (analysis, business domain, UI/UX) | Open |
| Q-164 | Pilot defaults for R1 business-rule parameters | config defaults | Y | Pilot client | → Q-227 | Fork B1 (requirements part 1) | Answered → Q-227 |
| Q-207 | Card terminal vendors/banks & SDK | R3 | N | Client | → Q-318 | Fork B2 (requirements part 2) | Open |
| Q-208 | Refund approval thresholds per role | config defaults | Y | Client | → Q-227 | Fork B2 (requirements part 2) | Answered → Q-227 |
| Q-210 | Drawer per cashier vs shared; waiter cash to till? | shift model | Y | Pilot ops | **primary** | Fork B2 (requirements part 2) | **Answered** 2026-12-21 |
| Q-211 | Variance & paid-out thresholds | config defaults | Y | Client | → Q-227 | Fork B2 (requirements part 2) | Answered → Q-227 |
| Q-217 | OTP required for guest COD orders? | fraud | N | PO | — | Fork B2 (requirements part 2) | Open |
| Q-227 | Pilot role limits (discount, void, refund, paid-out, variance) | permissions setup | Y | Client | **primary** | Fork B2 (requirements part 2) | **Answered** 2026-12-21 |
| Q-228 | Waiters apply discounts or request only? | permissions | N | Client | — | Fork B2 (requirements part 2) | **Answered** 2026-12-21 |
| Q-260 | Online COD / pay-at-pickup allowed? limits | R2 risk | N | PO | — | Fork C (domain + workflows) | Open |
| Q-264 | Remote manager approval from own device: R1 or R2? | approval UX | N | PO | — | Fork C (domain + workflows) | Open |
| Q-265 | Shared drawers (multiple cashiers per shift) at pilot? | cash accountability | Y | Pilot client | → Q-210 | Fork C (domain + workflows) | Answered → Q-210 |
| Q-318 | Integrated card terminal bank/vendor | R3 integration | N | PO | **primary** | Fork D1 (architecture) | Open |
| Q-402 | Gateway sandboxes simulate duplicate/delayed/mismatched callbacks? | exactly-once tests may need simulators | N (R2) | Tech lead | — | Fork E | Open |

## T6. Ordering, dining & kitchen operating policies

| ID | Question | Why it matters | Blocking R1 | Answer from | Cluster | Raised in | Status |
|---|---|---|---|---|---|---|---|
| Q-106 | QR for counter pickup (TAKEAWAY) or DINE_IN only? | QR scope | N | PO | — | Fork A (analysis, business domain, UI/UX) | Open |
| Q-107 | Pilot POS takeaway kitchen release: on payment or on send? | default rule | Y | Pilot client | — | Fork A (analysis, business domain, UI/UX) | **Answered** 2026-12-21 |
| Q-108 | Online order auto-reject timeout & prepaid refund handling | online flow R2 | N | PO | — | Fork A (analysis, business domain, UI/UX) | Open |
| Q-151 | May guests cancel own QR round before acceptance? | QR UX/policy | N | Pilot client | — | Fork B1 (requirements part 1) | Open |
| Q-152 | Void FIRED-not-started requires approval? | void default | N | Pilot client | **primary** | Fork B1 (requirements part 1) | **Answered** 2026-12-21 |
| Q-157 | QR self-seating (auto-open) with/without staff PIN? | session/QR security | Y | Pilot client | → Q-213 | Fork B1 (requirements part 1) | Answered → Q-213 |
| Q-158 | Walk-out / unpaid session policy | session closure | N | Pilot client | — | Fork B1 (requirements part 1) | Open |
| Q-200 | Course firing: auto-fire mains after delay or manual only? | course firing design | N | Pilot ops | — | Fork B2 (requirements part 2) | Open |
| Q-203 | Takeaway token = order number or separate daily series? | receipts/display | N | Pilot ops | — | Fork B2 (requirements part 2) | Open |
| Q-213 | QR session policy default STAFF_OPENS vs AUTO_OPEN; session PIN? | pilot QR flow | Y | Pilot ops | **primary** | Fork B2 (requirements part 2) | **Answered** 2026-12-21 |
| Q-216 | Shared waiter tablet per section with PIN switching? | waiter UX | N | Pilot ops | — | Fork B2 (requirements part 2) | Open |
| Q-252 | SETTLED → auto-close delay; read-only receipt link for guests? | QR UX, token revocation | N | PO | — | Fork C (domain + workflows) | Open |
| Q-253 | Recall after SERVED, or remake item at zero price with approval (proposed)? | kitchen flow, waste | N | Pilot ops | — | Fork C (domain + workflows) | **Answered** 2026-12-21 |
| Q-254 | Day close: carry-over open orders (proposed) vs forced resolution | day close, reports | Y | Pilot client + accountant | → Q-404 | Fork C (domain + workflows) | Answered → Q-404 |
| Q-255 | QR approval-wait escalation timings/targets | guest experience | Y | Pilot ops | → Q-403 | Fork C (domain + workflows) | Answered → Q-403 |
| Q-256 | QR guests see all rounds at the table without guest identity (proposed)? | privacy/UX | N | PO | — | Fork C (domain + workflows) | Open |
| Q-257 | Shared-table multi-party QR in R1? | session/token design | N | Pilot client | — | Fork C (domain + workflows) | Open |
| Q-258 | Uncollected paid takeaway at end of day policy | refund/waste | N | Pilot client | — | Fork C (domain + workflows) | Open |
| Q-259 | Kiosk pay-at-counter expiry; late payment release vs refund | R2 kiosk | N | PO | — | Fork C (domain + workflows) | Open |
| Q-263 | Void FIRED-but-not-started requires approval? (proposed no) | approval matrix | N | Pilot client | → Q-152 | Fork C (domain + workflows) | Answered → Q-152 |
| Q-303 | QR auto-accept granularity: per category/station or per branch/channel only | config model, waiter load | N | Pilot client/PO | — | Fork D1 (architecture) | Open |
| Q-403 | QR order approval timeout escalation (minutes, to whom) | EC-029 defaults | N | PO | **primary** | Fork E | **Answered** 2026-12-21 |
| Q-404 | Business-day close with open orders: carry over vs must close | Day-close logic EC-019, FR-CSH-008 | Y | PO + client | **primary** | Fork E | **Answered** 2026-12-21 · G-ACCT |
| Q-405 | Price change during open dine-in session: which price applies | FR-PRC-014, EC-012 | Y | PO | — | Fork E | **Answered** 2026-12-21 |

## T7. Localization & UX

| ID | Question | Why it matters | Blocking R1 | Answer from | Cluster | Raised in | Status |
|---|---|---|---|---|---|---|---|
| Q-010 | Bangla UI copy review by native copywriter | UX quality | N | PO/Design | — | Main thread | Open |
| Q-100 | Keep 4 admin nav positions or left only? | admin shell scope | N | PO | — | Fork A (analysis, business domain, UI/UX) | Open |
| Q-122 | Bengali numerals/calendar on customer screens, receipts, invoices | L10N | N | Pilot/PO | **primary** | Fork A (analysis, business domain, UI/UX) | Open |
| Q-124 | Bengali font choice (visual test real menu) | design system | N | Design + PO | **primary** | Fork A (analysis, business domain, UI/UX) | Open |
| Q-125 | Dark storefront theme allowed? | theming scope | N | PO | — | Fork A (analysis, business domain, UI/UX) | Open |
| Q-127 | Separate mobile owner dashboard vs responsive admin? | UI scope | N | PO | — | Fork A (analysis, business domain, UI/UX) | Open |
| Q-163 | Bengali vs Latin digits in customer UIs | L10N | N | Pilot client | → Q-122 | Fork B1 (requirements part 1) | Open |
| Q-178 | Bangla admin back office at R1? | L10N scope | N | Pilot client | — | Fork B1 (requirements part 1) | Open |
| Q-179 | Lakh/crore vs international digit grouping | formatting | N | Pilot client | → Q-122 | Fork B1 (requirements part 1) | Open |
| Q-360 | Bengali font choice on POS/KDS hardware | ADR-014 | N | UI/UX lead | → Q-124 | Fork D2 (tech stack + ADRs) | Open |

## T8. Integrations (R2+)

| ID | Question | Why it matters | Blocking R1 | Answer from | Cluster | Raised in | Status |
|---|---|---|---|---|---|---|---|
| Q-121 | SMS provider, sender ID, OTP rules | R2 notifications | N | PO | → Q-311 | Fork A (analysis, business domain, UI/UX) | Open |
| Q-150 | Which aggregators matter; order-push APIs? | R3 integration scope | N | Business owner | → Q-224 | Fork B1 (requirements part 1) | Open |
| Q-202 | First third-party delivery partners; APIs? | R3 DLV | N | PO | → Q-224 | Fork B2 (requirements part 2) | Open |
| Q-222 | SMS provider, sender ID, who pays SMS | R2 cost | N | Business | → Q-311 | Fork B2 (requirements part 2) | Open |
| Q-224 | Aggregators provide POS partner APIs? | R3 | N | PO | **primary** | Fork B2 (requirements part 2) | Open |
| Q-225 | Accounting software used by targets | R3 export | N | PO | → Q-316 | Fork B2 (requirements part 2) | Open |
| Q-226 | Maps/geocoding provider for BD addresses | R2 delivery | N | Architect | — | Fork B2 (requirements part 2) | Open |
| Q-311 | SMS provider(s); tenant-owned sender IDs? | notifications/OTP/cost | N (R2) | PO | **primary** | Fork D1 (architecture) | Open |
| Q-315 | BD delivery aggregators partner APIs available? | R3 feasibility | N | PO | → Q-224 | Fork D1 (architecture) | Open |
| Q-316 | Accounting packages used by pilot clients | export format | N | Pilot client | **primary** | Fork D1 (architecture) | Open |

## T9. Product scope, platform & delivery

| ID | Question | Why it matters | Blocking R1 | Answer from | Cluster | Raised in | Status |
|---|---|---|---|---|---|---|---|
| Q-001 | Confirm proposed business objectives/success targets (vision §6) | Sets acceptance of pilot | N | PO | — | Main thread | Open |
| Q-009 | Native apps needed? Re-evaluate in R3 | Distribution strategy | N | PO | — | Main thread | Open |
| Q-101 | Buffet per-person pricing/timed sessions: R2 or later? | catalog/pricing scope | N | PO | — | Fork A (analysis, business domain, UI/UX) | Open |
| Q-109 | Schedule pilot discovery interviews & baseline measurement | validates assumptions/metrics | Y | PO | — | Fork A (analysis, business domain, UI/UX) | **Answered** 2026-12-21 |
| Q-110 | Confirm OSC success targets as UAT exit criteria | Verify stage | Y | Pilot client | — | Fork A (analysis, business domain, UI/UX) | **Answered** 2026-12-21 |
| Q-156 | Mixed inclusive/exclusive pricing per channel needed? | price mode | N | Pilot client | — | Fork B1 (requirements part 1) | Open |
| Q-166 | Halal tag needed? | catalog tags | N | Pilot client | — | Fork B1 (requirements part 1) | Open |
| Q-167 | Identity per tenant vs global login | IAM model | N | PO | **primary** | Fork B1 (requirements part 1) | Open |
| Q-168 | Commercial model, plan contents & limits | entitlements | N | Business owner | — | Fork B1 (requirements part 1) | Open |
| Q-170 | PIN uniqueness per branch vs name+PIN | device login UX | N | Pilot client | — | Fork B1 (requirements part 1) | Open |
| Q-171 | SMS OTP acceptable as MFA fallback? | security vs cost | N | PO | → Q-310 | Fork B1 (requirements part 1) | Answered → Q-310 |
| Q-172 | Photo at clock-in? | R2 workforce privacy | N | Pilot client | — | Fork B1 (requirements part 1) | Open |
| Q-174 | 99.9% vs 99.95% availability | infra cost | N | Business owner | — | Fork B1 (requirements part 1) | Open |
| Q-175 | Tenant/branch growth forecast years 1–3 | capacity | N | Business owner | → Q-301 | Fork B1 (requirements part 1) | Open |
| Q-212 | QR presence check wanted & privacy acceptable? | R2 security | N | PO | — | Fork B2 (requirements part 2) | Open |
| Q-220 | Simple finished-goods stock sufficient before recipe inventory? | R2/R3 scope | N | PO | — | Fork B2 (requirements part 2) | Open |
| Q-250 | Customer identity shared across brands of a tenant (yes) / across tenants (no)? | loyalty, privacy consent | N | PO | → Q-167 | Fork C (domain + workflows) | Open |
| Q-268 | Training/sandbox mode required for R1 go-live (proposed yes)? | onboarding, reports | N | PO | — | Fork C (domain + workflows) | **Answered** 2026-12-21 |
| Q-269 | Scheduled catalog publish by managers (proposed R1 yes)? | catalog workflow | N | PO | — | Fork C (domain + workflows) | Open |
| Q-300 | Will any client need a dedicated DB/region (tenancy tier)? | tenancy tier + connection resolver | N | PO/Sales | — | Fork D1 (architecture) | Open |
| Q-301 | Expected tenants/branches/devices in first 24 months | NFR-SCAL-001 sizing & cost | N | PO | **primary** | Fork D1 (architecture) | Open |
| Q-302 | Branch-level RLS in DB needed, or app-level branch scoping enough? | franchise isolation | N | PO/Architect | — | Fork D1 (architecture) | Open |
| Q-310 | Which roles must use MFA at pilot? | admin auth scope | N | PO | **primary** | Fork D1 (architecture) | **Answered** 2026-12-21 |
| Q-313 | Separate pilot environment vs production cohort | infra cost/ops | N | Tech lead | — | Fork D1 (architecture) | **Answered** 2026-12-21 |
| Q-352 | Team familiarity Drizzle vs Prisma, NestJS 12 ESM, Next 16 | velocity; revisit ADR-004 | N | Tech lead | — | Fork D2 (tech stack + ADRs) | Open |
| Q-354 | Budget for managed/SaaS ops (managed DB HA, Sentry SaaS vs self-host) | tooling/cost | N | PO | — | Fork D2 (tech stack + ADRs) | Open |
| Q-406 | Incident-free pilot duration for R1 exit | R1 exit / R2 start | N | PO | — | Fork E | Open |
| Q-407 | Actual team size & composition | roadmap durations placeholder | N | PO | — | Fork E | Open |

## Answer log

| Date | Q (primary) | Answer | Go-live gate | Answered by | Documents updated / CR |
|---|---|---|---|---|---|
| 2026-12-21 | Q-003 | Site prerequisite: network gear, edge agent, ≥ 1 POS and KOT printers on UPS ≥ 60 min | G-SITE | PO (user), on Claude's recommendation | integrations-and-hardware · CR-001 |
| 2026-12-21 | Q-006 | Yes: standalone bank terminal, POS records card type/last 4/approval code, reconciled at shift close | — | PO (user), on Claude's recommendation | FR-PAY-003, FR-CSH · CR-001 |
| 2026-12-21 | Q-007 | Tax profile "Restaurant (standard)" VAT 5%, effective-dated; seeded 15% profiles for 3★+ hotel/bar restaurants and catering; pilot must not be a 3★+ hotel or bar restaurant | G-TAX | PO (user), on Claude's recommendation | bangladesh-context, FR-PRC-003 · CR-001 |
| 2026-12-21 | Q-008 | EFD/SDC adapter interface in R1 (disabled), integration R2; FR-BIL-011 = P1; pilot not on a highway; existing EFD runs in parallel | G-TAX | PO (user), on Claude's recommendation | FR-BIL-011, bangladesh-context · CR-001 |
| 2026-12-21 | Q-103 | Reference pilot profile: 1 branch, 25 tables, 3 stations, ~150 items, 20 staff, 2 POS, 4 waiter devices, 2 KDS, 3 printers, peak ~120 orders/h | G-SITE | PO (user), on Claude's recommendation | scope-and-mvp · CR-001 |
| 2026-12-21 | Q-104 | Self-approval allowed by default, audited and flagged self_approved, shown in exceptions report; SoD-1 optional | — | PO (user), on Claude's recommendation | stakeholders-and-roles, FR-IAM, FR-RPT · CR-001 |
| 2026-12-21 | Q-107 | POS takeaway fires on send; fire-on-payment default for kiosk/online (R2) | — | PO (user), on Claude's recommendation | channel-fulfillment-matrix, FR-POS, FR-ORD · CR-001 |
| 2026-12-21 | Q-109 | Pilot discovery in weeks 1–2 after baseline approval (2-day on-site visit, baselines, site survey) | — | PO (user), on Claude's recommendation | roadmap-and-releases · CR-001 |
| 2026-12-21 | Q-110 | OSC-01..12 are the R1 UAT exit criteria | — | PO (user), on Claude's recommendation | operational-workflows, dor-dod, roadmap · CR-001 |
| 2026-12-21 | Q-112 | SD component supported but off for the pilot profile | G-TAX | PO (user), on Claude's recommendation | FR-PRC-003/004 · CR-001 |
| 2026-12-21 | Q-113 | Order: line → item discounts → order discount → service charge on discounted subtotal → VAT on (subtotal + service charge) → cash rounding at payment; pilot service charge 0% | G-TAX | PO (user), on Claude's recommendation | FR-PRC-004, ADR-009 · CR-001 |
| 2026-12-21 | Q-114 | Default VAT-exclusive prices with a "Prices exclude 5% VAT" notice on every customer menu; inclusive mode available | G-TAX | PO (user), on Claude's recommendation | FR-PRC-003, FR-QR · CR-001 |
| 2026-12-21 | Q-115 | Superset Mushak 6.3 template; reprints marked COPY/প্রতিলিপি; corrections by Mushak 6.7 credit note; no numbering reset by default | G-TAX | PO (user), on Claude's recommendation | FR-BIL-005/006/008 · CR-001 |
| 2026-12-21 | Q-116 | Per-register invoice series <branch>-<register>-<seq>, issued at the paying register online or offline; final invoice always, no provisional numbers; fallback = edge agent single series | G-TAX | PO (user), on Claude's recommendation | FR-BIL-005, BR-BIL-012, FR-SYN-006, ADR-007 · CR-001 |
| 2026-12-21 | Q-118 | No deletion of financial/audit records in R1; default retention ≥ 6 years; final period at G-TAX | G-TAX | PO (user), on Claude's recommendation | NFR-AUD-001 · CR-001 |
| 2026-12-21 | Q-152 | Yes: voiding an item that is FIRED but not started needs manager approval by default (`ordering.void_fired_requires_approval` = true, from the Q-227 limits); void before fire needs only a reason | — | PO (user), on Claude's recommendation | FR-CFG-008, permissions-matrix, FR-ORD · CR-001 |
| 2026-12-21 | Q-155 | Exact VAT and total on invoice; cash rounding is a separate line after the total, outside the VAT base | G-TAX | PO (user), on Claude's recommendation | FR-PRC-011, FR-BIL-005 · CR-001 |
| 2026-12-21 | Q-159 | No native shell in R1; minimal device data, OS disk encryption, remote revoke/wipe, WebCrypto keys for sensitive fields | — | PO (user), on Claude's recommendation | FR-SYN-002, ADR-012 · CR-001 |
| 2026-12-21 | Q-160 | No refunds offline; queued as requests | — | PO (user), on Claude's recommendation | FR-PAY-010, FR-POS-013 · CR-001 |
| 2026-12-21 | Q-180 | Hardware matrix: Windows 10/11 touch AIO POS; Android 12+ waiter phones; Android 12+ KDS tablets/boxes; Chrome/Edge only; no Android POS with built-in printer in R1 | G-SITE | PO (user), on Claude's recommendation | integrations-and-hardware, NFR-COMP-001 · CR-001 |
| 2026-12-21 | Q-201 | No direct printing in R1; agent on UPS with watchdog and spare appliance | — | PO (user), on Claude's recommendation | FR-INT-001, FR-KIT, FR-SYN-013 · CR-001 |
| 2026-12-21 | Q-206 | Same as Q-115: superset Mushak 6.3 and 6.7 credit-note templates; numbering per register series without reset by default (yearly reset on 1 July configurable) | G-TAX | PO (user), on Claude's recommendation | FR-BIL-005/006 · CR-001 |
| 2026-12-21 | Q-209 | MFS_MANUAL allowed offline with TrxID; listed in "Payments to verify" | — | PO (user), on Claude's recommendation | FR-PAY-007, FR-SYN-007 · CR-001 |
| 2026-12-21 | Q-210 | One drawer per cashier per shift; shared mode off; waiters do not take payment by default | — | PO (user), on Claude's recommendation | FR-CSH-001, FR-WTR-010, permissions-matrix · CR-001 |
| 2026-12-21 | Q-213 | AUTO_OPEN; first QR round of every session needs staff acceptance; no session PIN by default | — | PO (user), on Claude's recommendation | FR-QR, FR-DIN, security-architecture · CR-001 |
| 2026-12-21 | Q-221 | Gross/net sales definitions adopted; revenue on settlement business day; Mushak 9.1-ready monthly VAT summary | G-ACCT | PO (user), on Claude's recommendation | FR-RPT, glossary · CR-001 |
| 2026-12-21 | Q-227 | Defaults: cashier discount ≤ 10%; waiter request-only; post-fire void/comp = manager; refunds manager, > ৳5,000 owner; paid-out ≤ ৳500; variance ≤ ±৳100 | — | PO (user), on Claude's recommendation | permissions-matrix, FR-CSH, FR-PAY · CR-001 |
| 2026-12-21 | Q-228 | Waiters request discounts only | — | PO (user), on Claude's recommendation | permissions-matrix, FR-WTR · CR-001 |
| 2026-12-21 | Q-251 | No fractional quantities in R1: item split = whole lines; amount split = split tender on one check | G-TAX | PO (user), on Claude's recommendation | conceptual-erd, workflow 06, FR-BIL · CR-001 |
| 2026-12-21 | Q-253 | Remake/comp item at zero price with manager approval (FR-ORD-026); no recall after SERVED | — | PO (user), on Claude's recommendation | FR-ORD-026 · CR-001 |
| 2026-12-21 | Q-262 | One invoice per check | G-TAX | PO (user), on Claude's recommendation | FR-BIL-005, workflow 06 · CR-001 |
| 2026-12-21 | Q-268 | Training/sandbox mode required for R1 (FR-PLT-016) | — | PO (user), on Claude's recommendation | FR-PLT-016 · CR-001 |
| 2026-12-21 | Q-305 | Device snapshot always wins on replay; PRICE_MISMATCH review case and recorded variance | — | PO (user), on Claude's recommendation | offline-and-sync, FR-SYN-008 · CR-001 |
| 2026-12-21 | Q-310 | OWNER and ORG_ADMIN must use TOTP MFA with recovery codes from R1; other admin users may enrol; no SMS OTP fallback in R1 (R2 may add it) | — | PO (user), on Claude's recommendation | FR-IAM-009, BR-IAM-013, security-architecture · CR-007 |
| 2026-12-21 | Q-312 | 80 mm thermal ESC/POS LAN printers with GS v 0 raster; all Bangla rasterized by the edge agent; drawer via receipt printer | G-SITE | PO (user), on Claude's recommendation | FR-INT-001/002, NFR-L10N-003 · CR-001 |
| 2026-12-21 | Q-313 | No separate pilot stack: the pilot runs in the prod estate as an entitlement-gated pilot cohort | — | PO (user), on Claude's recommendation | infra/README §4, design-baseline §4 · APR-009 |
| 2026-12-21 | Q-350 | AWS ap-southeast-1 (RDS PostgreSQL Multi-AZ, ElastiCache Valkey, ECS Fargate, S3); backups to ap-south-1; Cloudflare CDN; latency study before go-live | — | PO (user), on Claude's recommendation | ADR-015, deployment-and-infrastructure, tech-stack · CR-001 |
| 2026-12-21 | Q-351 | Cross-border hosting with R1 data minimization, classification tags, DPA and privacy notice; option D ready | G-LEGAL | PO (user), on Claude's recommendation | ADR-015, NFR-PRIV-003, security-architecture · CR-001 |
| 2026-12-21 | Q-353 | Dedicated fanless mini-PC (Ubuntu Server LTS) appliance on UPS, platform-managed; flat staff subnet, no client isolation, isolated guest Wi-Fi | G-SITE | PO (user), on Claude's recommendation | ADR-007, integrations-and-hardware · CR-001 |
| 2026-12-21 | Q-357 | One origin per app with SW app-shell cache; devices reach agent via wss://<agent-id>.edge.<domain> with ACME DNS-01 public cert; LNA permission at pairing; LAN TLS mandatory | — | PO (user), on Claude's recommendation | ADR-006/007, NFR-SEC-007, security-architecture · CR-001 |
| 2026-12-21 | Q-403 | Escalation 2 min waiter → 4 min supervisor/POS → 5 min guest message; configurable | — | PO (user), on Claude's recommendation | FR-QR-017, EC-029 · CR-001 |
| 2026-12-21 | Q-404 | Day close needs every order settled, voided or carried over with reason; dine-in sessions past cutoff carry over; sync conflicts block close | G-ACCT | PO (user), on Claude's recommendation | FR-CSH-008, BR-SYN-019, EC-019 · CR-001 |
| 2026-12-21 | Q-405 | Price at each round's submission (line snapshot) | — | PO (user), on Claude's recommendation | FR-PRC-014, EC-012, ADR-009 · CR-001 |
