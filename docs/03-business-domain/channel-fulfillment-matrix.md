# Channel × Fulfillment Matrix

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [business-models](business-models.md), [FR-ORD](../04-requirements/functional/FR-ORD.md), [FR-TKW](../04-requirements/functional/FR-TKW.md), [FR-CFG](../04-requirements/functional/FR-CFG.md), [state-machines](../06-domain-model/state-machines.md), [offline-and-sync](../07-architecture/offline-and-sync.md)

## 1. Two separate dimensions

Every order carries **where it came from** (channel) and **how the guest receives it** (fulfillment type). **[Proposed]** These are independent fields on the order (FR-ORD-001). Each order item also records its own source (FR-ORD-021).

| Channel | Meaning |
|---|---|
| `QR` | Guest's own phone via a table QR code |
| `KIOSK` | Self-service touchscreen in the restaurant |
| `POS` | Cashier terminal |
| `WAITER` | Waiter phone/tablet at the table |
| `ONLINE` | Branded storefront (web/PWA) |
| `PHONE` | Phone call entered by staff on the POS (FR-ORD-024) |
| `AGGREGATOR` | Third-party platform order ingested via integration (R3, FR-ORD-025) |

| Fulfillment type | Meaning |
|---|---|
| `DINE_IN` | Served at a table inside a dining session (or at a counter/token for QSR dine-in) |
| `TAKEAWAY` | Prepared now, collected at the counter (ASAP) |
| `SCHEDULED_PICKUP` | Collected at a chosen future time |
| `DELIVERY` | Delivered to an address |
| `CURBSIDE` (R4) | Handed to the customer's vehicle |
| `ROOM_SERVICE` (R4) | Delivered to a hotel room, charged to the room |

### Why takeaway is a fulfillment type, not a channel
- A takeaway order can come from the **POS, phone, kiosk or online**. If takeaway were a "channel", we would need a separate takeaway app *and* still handle takeaway inside the other channels, which duplicates the same logic. **[Proposed]**
- What changes for takeaway is **fulfillment behaviour**: token, packaging charge, ready notification, collection check, uncollected-order handling. These belong to the Kitchen & Fulfillment context (FR-TKW-*) and apply whatever the source.
- Reports need both views: "sales by channel" and "sales by fulfillment" (FR-RPT-002). Keeping the two dimensions separate makes both reports correct.

## 2. Allowed combinations and release

✓ = allowed (release) · — = not allowed / not meaningful · (cfg) = allowed only if enabled in configuration.

| Channel ↓ / Fulfillment → | DINE_IN | TAKEAWAY | SCHEDULED_PICKUP | DELIVERY | CURBSIDE | ROOM_SERVICE |
|---|---|---|---|---|---|---|
| QR | ✓ R1 | (cfg) R2 *counter-pickup QR* **[Open Q-106]** | — | — | — | (cfg) R4 |
| KIOSK | ✓ R2 | ✓ R2 | — | — | — | — |
| POS | ✓ R1 | ✓ R1 | ✓ R2 | ✓ R2 | (cfg) R4 | (cfg) R4 |
| WAITER | ✓ R1 | (cfg) R1 *guest wants food packed* | — | — | — | — |
| ONLINE | — | ✓ R2 | ✓ R2 | ✓ R2 | (cfg) R4 | — |
| PHONE | — | ✓ R1 | ✓ R2 | ✓ R2 | — | (cfg) R4 |
| AGGREGATOR | — | (cfg) R3 | (cfg) R3 | ✓ R3 | — | — |

Validation of the combination happens server-side at intake (FR-ORD-003) against branch configuration (FR-CFG-004).

## 3. Default policies per combination **[Proposed]**

All defaults are configurable rule parameters (FR-CFG-008). Columns:
- **Acceptance**: who confirms the order before the kitchen (FR-ORD-005).
- **Kitchen release**: the event that creates kitchen tickets.
- **Payment timing**: when payment is expected (FR-TKW-008, FR-PAY-013).
- **Guest identification**: how staff and the guest match food to people.

| # | Channel | Fulfillment | Acceptance | Kitchen release | Payment timing | Guest identification | Offline (D3) |
|---|---|---|---|---|---|---|---|
| 1 | QR | DINE_IN | Waiter/POS approval (default) or auto-accept | On acceptance (respecting course holds) | Post (bill at end); pay-online R2 | Table + dining session | ✗ cloud required; staff can enter the order on POS/waiter instead |
| 2 | WAITER | DINE_IN | Auto (staff is trusted) | On send/fire | Post | Table + session (+ seat) | ✓ via edge agent |
| 3 | POS | DINE_IN | Auto | On send/fire | Post (or Pre if branch setting "pay first") | Table + session, or token for counter dine-in | ✓ |
| 4 | POS | TAKEAWAY | Auto | **On send** (default, [Confirmed Q-107]); on payment configurable per channel | Pre (default) / on collection | Token + optional name/phone | ✓ (cash/manual card/MFS reference) |
| 5 | PHONE | TAKEAWAY | Auto (staff) | On send (pickup time) | On collection (default) | Token + name + phone (required) | ✓ |
| 6 | WAITER | TAKEAWAY | Auto | On send | Added to the table's check, or paid at counter | Table + "packed" flag, or token | ✓ |
| 7 | KIOSK | DINE_IN / TAKEAWAY | Auto after payment | On payment (or on "pay at counter" confirmation by cashier) | Pre | Token (+ optional table tent) | ✗ kiosk shows out-of-service (FR-KSK-010) |
| 8 | ONLINE | TAKEAWAY / SCHEDULED_PICKUP | Auto or staff accept (configurable; with auto-reject timeout) | Prepaid: on payment capture; COD: on acceptance; scheduled: at fire time = pickup − prep time | Pre (gateway) or on pickup | Order number + phone (OTP-verified) | ✗ |
| 9 | ONLINE | DELIVERY | Staff accept (default) | As row 8 | Pre (gateway) or COD | Order number + phone + address | ✗ |
| 10 | POS / PHONE | DELIVERY (R2) | Auto | On send | Pre or COD | Order number + phone + address | ✓ order capture; dispatch needs cloud (R3) |
| 11 | AGGREGATOR | DELIVERY | Per aggregator contract (auto or staff accept) | On acceptance | Aggregator-paid (settled by aggregator) | Aggregator order ID | ✗ |

### Notes
- **Payment ≠ fulfillment.** An order may be paid and not yet ready (kiosk), or served and not yet paid (dine-in). The separate lifecycles in [state-machines](../06-domain-model/state-machines.md) handle this.
- **Kitchen release on payment** applies only where it is configured. It is the default for kiosk and online (R2); POS takeaway fires on send by default, because staff-entered orders are trusted and phone and pay-at-pickup orders need it [Confirmed Q-107]. Where pay-on-collection is allowed, the branch accepts the risk of uncollected orders (FR-TKW-007).
- **Online orders must never be silently auto-accepted when the branch cannot see them.** If no staff device for the branch is online for N minutes, the storefront pauses ordering (FR-ONL-003). **[Proposed]**

## 4. Mixed-channel dining session (pilot scenario)

In casual dining (D4), one `DINE_IN` dining session normally contains orders from **QR + WAITER + POS**. Each order keeps its channel, and each item keeps its source device and user. Billing works on the **session's checks**, not per order. The full walkthrough is in [12-table-05-cross-channel-scenario](../05-workflows/12-table-05-cross-channel-scenario.md).

## 5. Open items and resolved decisions

| ID | Item |
|---|---|
| Q-106 | Should QR support counter pickup (scan at a counter/QSR table → TAKEAWAY), or is QR DINE_IN-only until the kiosk and online channels exist? |
| Q-107 | **Answered 2026-12-21:** POS takeaway fires to the kitchen **on send**. "Fire on payment" is configurable per channel and is the default for kiosk and online (R2). |
| Q-108 | For online orders, what auto-reject timeout applies when staff do not accept (e.g. 5 minutes), and how is the customer refunded if they prepaid? |
