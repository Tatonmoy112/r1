# Restaurant Business Models

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [channel-fulfillment-matrix](channel-fulfillment-matrix.md), [operational-workflows](operational-workflows.md), [stakeholders-and-roles](stakeholders-and-roles.md), [scope-and-mvp](../01-overview/scope-and-mvp.md), [FR-CFG](../04-requirements/functional/FR-CFG.md)

The platform must serve very different operating models **without different implementations**. This document describes the 14 candidate segments from the demo plan:
- how each one operates;
- what it needs from the shared core;
- which **business template** (FR-PLT-012, FR-CFG-010) configures it;
- in which release it is reasonably supported.

These are **candidate market segments**, not commitments. **[Proposed]**

## 1. Business templates **[Proposed]**

A template is a preset configuration bundle: enabled channels/modules, rule parameters, role templates and receipt layouts. A tenant can change everything the template sets, within its entitlements.

| Template | Used by | First supported |
|---|---|---|
| `CASUAL_DINING` | Casual dining, hotel restaurant (basic), buffet (basic) | **R1 (pilot)** |
| `CAFE` | Café/coffee shop, bakery, food truck | R1 (POS + takeaway subset); loyalty R3 |
| `QSR` | Fast food, takeaway restaurant | R2 (kiosk + order display) |
| `CLOUD_KITCHEN` | Cloud kitchen, delivery-first | R2 (online) / R3 (dispatch) |
| `FINE_DINING` | Fine dining | R3 (reservations, deposits) |
| `FOOD_COURT` | Food court (multi-counter) | R4 |
| `CHAIN` | Franchise, chain, multi-brand overlay (combined with any of the above) | R3–R4 |

## 2. Segment overview

**Payment timing:** *Pre* = before kitchen release · *Post* = after eating · *Mixed* = depends on channel.

| # | Business type | Operating model | Typical channels | Fulfillment | Payment timing | Distinguishing needs | Template | Release |
|---|---|---|---|---|---|---|---|---|
| 1 | **Fine dining** | Table service, courses, high spend per head, low volume | WAITER, POS | DINE_IN | Post | Reservations + deposits, course pacing, seat-level ordering, split by seat, sommelier/bar station, tips | FINE_DINING | Core R1; reservations R3 |
| 2 | **Casual dining** (pilot) | Table service with guest self-ordering, moderate volume, frequent extra rounds | QR, WAITER, POS, PHONE | DINE_IN, TAKEAWAY | Post (dine-in); Pre/at counter (takeaway) | Dining sessions mixing QR + waiter orders, split bills, service requests, multiple stations, offline resilience | CASUAL_DINING | **R1** |
| 3 | **Fast food / QSR** | Counter + kiosk, high volume, short prep | KIOSK, POS, ONLINE | DINE_IN, TAKEAWAY | Pre | Order tokens, customer order display, combos, upsell, speed (POS ≤ 3 taps/item) | QSR | R2 |
| 4 | **Café / coffee shop** | Counter ordering, some table delivery | POS, QR (menu/order) | TAKEAWAY, DINE_IN | Pre | Fast modifiers (milk, shots, size), name-on-cup, loyalty stamps | CAFE | R1 (POS) / R3 loyalty |
| 5 | **Bakery** | Retail counter, pre-packed + made-to-order | POS | TAKEAWAY, SCHEDULED_PICKUP | Pre | Count-based stock of finished goods, barcode/weighed items, custom-cake pre-orders with deposits | CAFE | R2 (simple stock) / R3–R4 (scale, batches) |
| 6 | **Food court** | Shared seating, several counters/brands, central or per-counter payment | KIOSK, POS | DINE_IN, TAKEAWAY | Pre | One order split across counters/brands, per-counter KDS, settlement between brands | FOOD_COURT | R4 |
| 7 | **Cloud kitchen** | No dine-in; online + aggregators; often multi-brand from one kitchen | ONLINE, AGGREGATOR, PHONE | DELIVERY, SCHEDULED_PICKUP | Pre or COD | Multi-brand per branch, aggregator ingestion, dispatch, prep-time accuracy | CLOUD_KITCHEN | R2 (online) / R3 (aggregators, dispatch) |
| 8 | **Takeaway restaurant** | Pickup-focused counter | POS, PHONE, ONLINE | TAKEAWAY, SCHEDULED_PICKUP | Pre or on collection | Tokens, ready notifications, packaging charges, uncollected-order handling | QSR | R1 (POS/phone) / R2 |
| 9 | **Buffet** | Per-person pricing, timed sessions, add-ons | POS, WAITER | DINE_IN | Post (sometimes Pre) | Per-head price items (adult/child), session time limits, à-la-carte add-ons on the same check | CASUAL_DINING (+ per-person products) | R2 basic **[Open Q-101]** |
| 10 | **Hotel restaurant** | Outlet of a hotel; walk-in and in-house guests | WAITER, POS, QR | DINE_IN, ROOM_SERVICE | Post or charge to room | Room posting to PMS, guest identification, service charge rules | CASUAL_DINING | R1 core / R4 PMS & room service |
| 11 | **Food truck** | Mobile, small menu, weak connectivity | POS | TAKEAWAY | Pre | Single device, long offline periods, mobile data, cash/MFS | CAFE | R2 **[Open Q-102]** (single-device offline without edge agent) |
| 12 | **Franchise** | Franchisor sets menu/brand; franchisees operate branches | Any | Any | Any | Central menu with local overrides, royalty reporting, franchisee data separation | CHAIN overlay | R4 |
| 13 | **Multi-brand restaurant** | Several brands, shared kitchen/staff | Any | Any | Any | Brand per order line, per-brand storefronts, shared stations | CHAIN overlay | R3 |
| 14 | **Restaurant chain** | Many owned branches | Any | Any | Any | Central catalog/pricing, consolidated reports, stock transfers, branch groups | CHAIN overlay | R2 reports / R3 central menu / R4 regions |

**Key insight:** every segment is a **different configuration** of the same contexts: Catalog, Pricing, Ordering, Kitchen, Billing, Cash. No segment needs its own order engine. That is the test of the architecture. **[Proposed]**

## 3. Casual dining in depth (pilot, D4) **[Confirmed D4]**

### 3.1 Operating profile **[Assumption R-101]**
Typical Bangladeshi urban casual-dining restaurant (market range; validated during pilot discovery, Q-109):

| Attribute | Assumed value |
|---|---|
| Branches | 1–5 |
| Covers/tables | 15–40 tables; 2–6 guests per table |
| Peak | Lunch (13:00–15:00), dinner (19:30–22:30); Fridays and holidays heavier |
| Stations | Main kitchen (often split into grill/tandoor, Chinese/wok, fry), beverage/juice bar, dessert |
| Staff on a peak shift | 1–2 cashiers, 4–10 waiters, 4–10 kitchen staff, 1 manager/supervisor |
| Menu size | 80–250 items; many with size variants (half/full, regular/large) and spice-level modifiers |
| Payment mix | Cash dominant; bKash/Nagad/Bangla QR common; cards in upscale venues (D1 context: [bangladesh-context](bangladesh-context.md)) |
| Takeaway share | Significant at counter and by phone; delivery mostly through aggregators today |
| Connectivity | Broadband with occasional outages; power cuts handled by UPS/generator (drives D3) |

**Reference pilot profile [Confirmed Q-103 · G-SITE].** Design and capacity planning use this profile until pilot discovery (Q-109) replaces it through change control (risk R-506):

| Attribute | Reference value |
|---|---|
| Branches | 1 (a second branch optional) |
| Tables | 25 |
| Stations | Hot kitchen, beverage, expo |
| Menu | ~150 items with modifiers |
| Staff | 20 |
| Devices | 2 POS registers, 4 waiter devices, 2 KDS, 3 printers (1 receipt, 2 KOT) |
| Payment mix | ~60% cash, 25% MFS, 15% card |
| Peak | ~120 orders/hour (design headroom: NFR-SCAL-002, 60 orders/min) |
| Selection criteria | Not on a highway (EFD/SDC mandate, Q-008); not a 3★+ hotel restaurant and no liquor bar (15% VAT profile, Q-007) |

### 3.2 What casual dining needs from the platform (R1 scope)

| Need | Why | Requirements |
|---|---|---|
| Dining session as the unit of a visit | Several rounds, several ordering sources, one or several bills | FR-DIN-002/003/007 |
| Guests order themselves by QR, waiter confirms | Reduces waiter load at peak; keeps staff control of what reaches the kitchen | FR-QR-004/008, FR-WTR-006 |
| Waiter app on Android phones | Orders taken at the table, sent straight to the stations | FR-WTR-003/004/012 |
| Station routing + KDS/KOT | Wok, grill and juice bar receive only their items; KOT printers stay as a familiar fallback | FR-KIT-001/002/006 |
| Course/hold handling | Starters first, mains fired later | FR-ORD-007, FR-KIT-007 |
| Split and combined bills | Groups pay separately or one person pays all | FR-BIL-002/003 |
| Cash + MFS + card-on-terminal | Matches the BD payment mix without gateway dependency in R1 | FR-PAY-002/003/007 |
| VAT invoice (Mushak 6.3) | Legal compliance **[Verify]** | FR-BIL-005, FR-BIL-011 |
| Takeaway and phone orders from the same POS | Counter and phone orders form a large share of the business | FR-TKW-001, FR-ORD-024 |
| Shifts, drawer, Z report | Owners' main fraud and loss control | FR-CSH-* |
| Keep working offline | Internet outages during service must not stop orders or kitchen flow | FR-SYN-*, D3 |
| Owner dashboard | Remote owners check sales during the day | FR-RPT-011 |

### 3.3 Not needed for the pilot (deferred)
Kiosk, online storefront, delivery dispatch, inventory/recipes, loyalty, reservations, aggregator integration. See [scope-and-mvp](../01-overview/scope-and-mvp.md).

## 4. Segment-driven configuration differences (examples)

| Rule parameter (FR-CFG-008) | Casual dining | QSR | Café | Cloud kitchen | Fine dining |
|---|---|---|---|---|---|
| Kitchen release trigger | On acceptance | On payment | On payment | On acceptance (prepaid/COD) | On course fire |
| QR order acceptance | Waiter approval (default) or auto | n/a | Auto | n/a | n/a (QR menu-only) |
| Service charge | Optional, dine-in only | None | None | None | Typical |
| Order identifier for guest | Table + session | Token | Name/token | Order number + phone | Table + seat |
| Bill split modes | Item, equal, custom | n/a | n/a | n/a | Seat, item |
| Offline support required | Yes (POS/waiter/KDS) | POS yes; kiosk out of service | POS yes | No (online-only) | Yes |

## 5. Open items and resolved decisions

| ID | Item |
|---|---|
| Q-101 | Should buffet per-person pricing and timed sessions be supported in R2 or later? Is there a target buffet client? |
| Q-102 | Is a single-device deployment without an edge agent (food truck, small kiosk café) a target? It changes the offline design for one-device branches. |
| Q-103 | **Answered 2026-12-21:** reference pilot profile in §3.1, used until discovery (Q-109) replaces it. Gate G-SITE. |
| R-101 | The assumed casual-dining profile may differ from the actual pilot, which affects capacity targets, station design and hardware lists. |
