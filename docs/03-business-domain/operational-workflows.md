# Operational Workflows (Day in the Life)

> Status: Baseline v1.3 · Lifecycle stage: 2 — Document · Related: [business-models](business-models.md), [channel-fulfillment-matrix](channel-fulfillment-matrix.md), [05-workflows](../05-workflows/README.md), [non-functional](../04-requirements/non-functional.md), [FR-CSH](../04-requirements/functional/FR-CSH.md)

This document describes **how restaurants actually operate** across a trading day. It identifies today's pain points and defines **measurable operational success criteria**. The system-level sequence diagrams are in [05-workflows](../05-workflows/README.md). Descriptions of current practice are **[Assumption R-103]** until validated by pilot discovery interviews, scheduled for weeks 1–2 after baseline approval **[Confirmed Q-109]**.

## 1. Casual dining (pilot, D4) — a full trading day

### 1.1 Opening (≈ 10:00–12:00)
| Step | Who | What happens | System support |
|---|---|---|---|
| 1 | Manager | Arrives, powers on edge agent PC, printers, tablets | Edge agent auto-starts; device heartbeat dashboard (FR-ORG-009, FR-SYN-011) |
| 2 | Manager | Opens business day | Business day OPEN (FR-ORD-017, FR-CSH-008) |
| 3 | Cashier | Counts opening float, opens shift | Shift OPEN with denomination count (FR-CSH-002) |
| 4 | Kitchen manager | Checks prep; marks unavailable items sold out | Sold-out toggle propagates to QR, POS and waiter (FR-CAT-010) |
| 5 | Manager | Reviews today's menu (lunch menu active), staff on duty, sections → waiters | Menu schedules (FR-CAT-001); waiter sections (FR-DIN-006) |
| 6 | Devices | Pull latest catalog/config version | Delta sync (FR-SYN-010) |

### 1.2 Service — normal flow
| Step | Who | What happens | System support |
|---|---|---|---|
| 1 | Host/waiter | Seats the party, records guest count | Dining session OPEN (FR-DIN-002) |
| 2 | Guests | Scan the table QR, browse in Bangla/English, order | FR-QR-002..008 |
| 3 | Waiter | Approves the QR order (or auto-accept); adds items the guests asked for verbally | FR-WTR-006, FR-ORD-006 |
| 4 | Kitchen/bar | Each station sees only its items; mains held until fired | FR-KIT-001/002/007 |
| 5 | Waiter | Fires mains when starters are cleared; serves on ready alert | FR-WTR-004, FR-KIT-012 |
| 6 | Guests | Order another round, call the waiter, ask for water | FR-ORD-006, FR-DIN-008 |
| 7 | Guests | Request the bill (QR or verbally) | FR-BIL-010 |
| 8 | Waiter/cashier | Splits the bill if asked; takes cash/MFS/card | FR-BIL-002, FR-PAY-002..007 |
| 9 | System | Session SETTLED → CLOSED; table → CLEANING → AVAILABLE | FR-DIN-007 |

### 1.3 Peak (lunch 13:00–15:00, dinner 19:30–22:30)
| Pressure | Today (typical, assumed) | Target behaviour |
|---|---|---|
| Waiters can't reach tables fast enough | Guests wait to order; lost extra rounds | QR self-ordering with approval in one tap |
| Handwritten KOTs | Illegible tickets, lost slips, wrong station | Digital routing per station; KOT print as fallback |
| Kitchen overload | No view of order age | Ticket aging colours, expo view (FR-KIT-009/010) |
| Takeaway and phone orders mixed with dine-in | Missed pickups, wrong bags | Token + ready status, collection check (FR-TKW-002/006) |
| Bill disputes | Manual addition errors | System-calculated checks, itemized splits |
| Internet drops | Card/online stops; POS stops if cloud-only | POS/waiter/KDS continue on LAN (D3) |

### 1.4 Exceptions during service
Item sold out mid-service · wrong item sent (void with reason) · guest moves table (transfer) · two groups merge (combine) · guest leaves without paying (walk-out → manager write-off with audit) · printer out of paper (reprint from spooler) · power cut (UPS; devices resume, open orders recovered). Each becomes an edge case in [edge-cases](../10-quality/edge-cases.md).

### 1.5 Closing (≈ 23:00–00:30)
| Step | Who | What happens | System support |
|---|---|---|---|
| 1 | Manager | Ensures every session is settled or transferred | Open-session list; business day cannot close with open checks unless carried over (FR-CSH-008) |
| 2 | Cashier | Counts the drawer by denomination; prints Z report | FR-CSH-005, FR-CSH-007 |
| 3 | Manager | Approves variance above threshold; records cash drop | FR-CSH-005, FR-CSH-009 (R2) |
| 4 | Kitchen | Sold-out flags auto-reset for next day (if configured) | FR-CAT-010 |
| 5 | Manager | Closes business day; owner sees day summary | FR-CSH-008, FR-RPT-001/011 |
| 6 | Edge agent | Confirms all offline commands synced; sync backlog = 0 | FR-SYN-008/011 |

## 2. Other business types (summary)

| Type | Opening | Service pattern | Peak behaviour | Closing |
|---|---|---|---|---|
| **QSR / fast food** (R2) | Open shifts on POS and kiosks; check kiosk printers and payment | Order → pay → token → prepare → call token on display → collect | Kiosks absorb queue; order display reduces crowding at counter | Kiosk reset/lock; shift close; uncollected orders resolved |
| **Café** | Open shift; prep pastries | Counter order with modifiers, name on cup; table delivery optional | Pre-made items, quick modifiers, favorites | Shift close; waste of unsold pastries (R3) |
| **Bakery** | Stock count of display items | Retail sale of pre-packed goods + custom pre-orders | Barcode/quick keys | Count leftovers; waste/markdown |
| **Cloud kitchen** (R2/R3) | Open storefronts/aggregator availability | Online/aggregator accept → prepare → pack → dispatch/hand to rider | Throttle (pause storefront, extend prep time) | Close storefronts; reconcile aggregator payouts (R3) |
| **Fine dining** (R3) | Review reservations, table plan | Course-paced service, seat-level orders, sommelier/bar | Reservation slot management | Tip distribution; close |
| **Takeaway** | Open shift | Phone/counter orders with pickup times | Pickup time slots, ready SMS | Uncollected-order policy |
| **Food court** (R4) | Each counter opens | Central kiosk/POS order split to counters | Per-counter queues | Inter-brand settlement |

## 3. Current pain points (to validate) **[Assumption R-103]**

| # | Pain point | Impact | Addressed by |
|---|---|---|---|
| P1 | Handwritten or verbal orders to the kitchen | Errors, remakes, waste, slow service | KDS/KOT routing (FR-KIT-*) |
| P2 | Waiter bottleneck at peak | Fewer rounds per table, lower revenue | QR ordering (FR-QR-*) |
| P3 | Manual bill calculation, wrong VAT/service charge | Disputes, tax risk | Server-side pricing (FR-PRC-012), VAT invoice (FR-BIL-005) |
| P4 | Cash leakage, unrecorded discounts and voids | Revenue loss | Shifts, approvals, audit (FR-CSH-*, FR-IAM-006, FR-AUD-*) |
| P5 | No reliable sales data for remote owners | Poor decisions | Owner dashboard (FR-RPT-011) |
| P6 | Cloud-only POS stops during outages | Service stops | Offline mode (D3, FR-SYN-*) |
| P7 | Separate systems for dine-in, takeaway and online | Double entry, no consolidated reports | One engine, one report base |
| P8 | Menu changes need a vendor or manual reprints | Stale menus, wrong prices | Self-service catalog publish (FR-CAT-012) |

## 4. Key operational events the system must capture

Session opened/closed · order submitted/accepted/rejected · items fired/ready/served/voided · service request raised/acknowledged/resolved · bill requested · check split · payment captured/voided/refunded · drawer opened (sale / no-sale) · shift opened/closed · business day closed · device offline/online · sync replayed/conflicted. These feed reporting and the success metrics below.

## 5. Measurable operational success criteria **[Confirmed Q-110]**

**OSC-01..12 are the R1 UAT exit criteria** (stage 8 *Verify*, [roadmap-and-releases](../12-project-management/roadmap-and-releases.md)). Baselines are measured in the pilot **before go-live** during pilot discovery (Q-109): manual observation or the existing system, covering OSC-03/04/05/06/09. Results are compared after 4 weeks of use; baseline-relative targets use the Q-109 measurements.

| ID | Metric | Definition | Target (pilot) |
|---|---|---|---|
| OSC-01 | Order-to-kitchen time | From the guest's QR submit or the waiter's send, to the ticket visible at the station (excludes approval wait) | p95 ≤ 2 s online; ≤ 1 s on LAN (same as NFR-PERF-003) |
| OSC-02 | QR approval wait | From QR submit to waiter/POS acceptance | median ≤ 2 min |
| OSC-03 | Ticket preparation time | Ticket FIRED → all items READY, per station | Baseline + no regression; visible per station |
| OSC-04 | Table turn time | Session OPEN → CLOSED, per party size, at peak | −10% vs baseline |
| OSC-05 | Bill settle time | BILL_REQUESTED → SETTLED | median ≤ 5 min |
| OSC-06 | Void rate | Voided items / total items (by reason) | −30% vs baseline for "wrong order" reasons |
| OSC-07 | Cash variance | |Counted − expected| per shift | ≤ ৳100 per shift, or ≤ 0.2% of cash sales |
| OSC-08 | Discount leakage | Discounts without a reason code or approval | 0 (enforced) |
| OSC-09 | Average rounds per dine-in session | Orders per session | +10% vs baseline (QR effect) |
| OSC-10 | Service-request response time | OPEN → ACKNOWLEDGED | median ≤ 90 s |
| OSC-11 | Offline continuity | Orders taken during outages / outage minutes; lost orders | 0 lost orders (NFR-REL-001) |
| OSC-12 | Staff onboarding time | Time for a new cashier/waiter to complete the core flows unaided | ≤ 1 hour (NFR-USAB-001) |

### 5.1 Measurement rules [Proposed — confirm with the pilot client, Q-110] (CR-007)

Applied to the before-system baseline ([baseline-measurements](../13-detailed-design/pilot-discovery-kit/baseline-measurements.md)) and to the UAT measurement after 4 weeks of use:
- **Sample size:** at least the minimum per metric in the baseline forms (e.g. 20 orders over 2 peaks for OSC-01, 15 tickets per station and 60 in total for OSC-03, 20 tables with ≥ 5 per party band for OSC-04, 30 bills for OSC-05). A result from fewer rows is "indicative" and cannot fail UAT on its own.
- **OSC-02 proxy:** pilots without QR ordering have no baseline; use the time from "seated" to "first order taken" as the comparison.
- **OSC-03 tolerance:** the per-station p50 may not be worse than the baseline p50 by more than **+10 %**, which covers the change from a stopwatch to system timestamps.
- **OSC-04 party bands:** 1–2, 3–4, 5–6 and 7+; the −10 % target applies per band that has enough samples.
- **Peaks:** lunch 13:00–15:00 and dinner 19:30–22:30 unless the client's peaks differ (recorded on the observation sheet).

## 6. Open items and resolved decisions

| ID | Item |
|---|---|
| Q-109 | **Answered 2026-12-21:** pilot discovery in weeks 1–2 after baseline approval. It is a 2-day on-site visit: interview the owner, manager, cashier, 2 waiters and the head chef; observe the lunch and dinner peaks; record baselines for OSC-03/04/05/06/09; run the site survey for G-SITE. Findings replace the reference pilot profile via change control. |
| Q-110 | **Answered 2026-12-21:** OSC-01..12 are accepted as the R1 UAT exit criteria; baseline-relative targets use the Q-109 measurements. |
| R-103 | Pain points and current practice are assumed from typical BD casual dining; the real pilot may differ, which would change priorities. |

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.3 | 2026-12-21 | CR-C39 OSC measurement rules (§5.1), pending pilot-client agreement (Q-110) | CR-007 / APR-009 |
