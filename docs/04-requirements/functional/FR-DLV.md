# FR-DLV — Delivery

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-ONL](FR-ONL.md) · [FR-PRC](FR-PRC.md) · [FR-INT](FR-INT.md) · [05-online-pickup-and-delivery](../../05-workflows/05-online-pickup-and-delivery.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | Kitchen & Fulfillment, Delivery sub-area |
| Owns | Delivery (address snapshot, zone, rider assignment, status), Rider (staff with RIDER role), RiderCashSettlement |
| Depends on | Ordering (fulfillment = DELIVERY), Pricing (delivery fee FR-PRC-007), Integrations (maps FR-INT-015, partners FR-DLV-005), Payments (COD) |
| Out of scope (now) | Live GPS rider tracking for customers, route optimization, owning a rider fleet across tenants |

Delivery uses the fulfillment states `PENDING → READY → OUT_FOR_DELIVERY → DELIVERED | DELIVERY_FAILED`. **[Proposed]**

## 2. Requirements

### FR-DLV-001 — Delivery orders with address, zone validation and fee
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want to enter my address and see whether the restaurant delivers there and for what fee, so that I can order with confidence.
- **Details:**
  - Zones are polygons or radius bands per branch, each with a fee, a minimum order and an ETA band.
  - The address is geocoded (FR-INT-015) or picked on a map, with a manual landmark note (common in Bangladesh).
  - The order stores an address snapshot. The fee is calculated by Pricing (FR-PRC-007).
  - POS can also create delivery orders for phone customers.
- **Acceptance criteria:**
  - AC-1: Given an address outside every zone, when the customer checks out, then delivery is refused with a clear message and pickup is offered.
  - AC-2: Given an order below the zone minimum, then checkout is blocked and the shortfall amount is shown.
  - AC-3: Given geocoding fails, then the customer can place a pin manually. If that also fails, the order is flagged for staff verification **[Proposed]**.
- **Business rules:** BR-DLV-001, BR-DLV-002
- **Depends on:** FR-PRC-007, FR-ONL-006, FR-INT-015

### FR-DLV-002 — Dispatch board (ready for dispatch, assigned, out for delivery, delivered, failed)
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As a DISPATCHER, I want a board of delivery orders by status, so that I can assign riders and monitor deliveries.
- **Acceptance criteria:**
  - AC-1: Orders appear in "Ready for dispatch" when fulfillment is READY.
  - AC-2: DELIVERY_FAILED requires a reason (customer unreachable, address wrong, refused) and triggers the refund/waste policy.
- **Detail when planned.**
- **Depends on:** FR-ORD-022

### FR-DLV-003 — Rider assignment and minimal rider view
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As a RIDER, I want to see my assigned deliveries with address, phone and amount to collect, so that I can deliver and mark the result.
- **Acceptance criteria:**
  - AC-1: A rider sees only the deliveries assigned to them.
  - AC-2: The rider can mark OUT_FOR_DELIVERY, DELIVERED or DELIVERY_FAILED.
- **Detail when planned.**

### FR-DLV-004 — Cash-on-delivery reconciliation per rider
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to settle the cash each rider collected against their delivered COD orders, so that cash is accounted for.
- **Acceptance criteria:**
  - AC-1: Expected COD equals the sum of DELIVERED COD order balances.
  - AC-2: A variance requires a reason and, above the threshold, approval (same mechanism as FR-CSH-005).
- **Detail when planned.**
- **Depends on:** FR-CSH-005, FR-PAY-002

### FR-DLV-005 — Hand-off to third-party delivery partners
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want to request a courier from a delivery partner, so that I can deliver without my own riders.
- **Acceptance criteria:**
  - AC-1: The partner status updates are mapped to the fulfillment states.
- **Vendors [Open Q-202]. Detail when planned.**
- **Depends on:** FR-INT-013

### FR-DLV-006 — Delivery time estimates
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want an estimated delivery time, so that I can plan.
- **Acceptance criteria:**
  - AC-1: The ETA = prep estimate + zone travel band, shown as a range.
- **Detail when planned.**

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-DLV-001 | Delivery is accepted only for addresses inside an active zone of the selected branch | [Proposed] | FR-DLV-001 |
| BR-DLV-002 | The delivery address and fee are snapshotted on the order; later zone changes do not alter it | [Proposed] | FR-DLV-001 |
| BR-DLV-003 | A failed delivery of prepared food is recorded as waste (when INV is enabled) and refunded per the cancellation policy | [Proposed] | FR-DLV-002 |
| BR-DLV-004 | A rider cannot close their COD settlement with unexplained variance | [Proposed] | FR-DLV-004 |

## 4. Data touched
Delivery (order_id, address snapshot, geo point, zone_id, fee snapshot, rider_id, status, timestamps, failure_reason), DeliveryZone (branch_id, geometry, fee rule ref, min order, eta band), RiderCashSettlement.

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `delivery.zone.manage` | ORG_ADMIN, BRANCH_MANAGER |
| `delivery.dispatch.assign` | DISPATCHER, BRANCH_MANAGER |
| `delivery.task.update_own` | RIDER |
| `delivery.cod.settle` | CASHIER, BRANCH_MANAGER |

## 6. Open questions
- **Q-202:** Which third-party delivery partners (e.g. Pathao, Foodpanda logistics, RedX) should be integrated first, and do they offer partner APIs to us?
