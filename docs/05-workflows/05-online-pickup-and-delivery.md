# 05 — Online Pickup & Delivery (R2)

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [FR-ONL](../04-requirements/functional/FR-ONL.md), [FR-DLV](../04-requirements/functional/FR-DLV.md), [FR-PAY](../04-requirements/functional/FR-PAY.md), [integrations-and-hardware](../07-architecture/integrations-and-hardware.md)

## Purpose
Customers order remotely from a brand's storefront for pickup (ASAP or a scheduled slot) or delivery. They pay online or with cash on pickup/delivery.

## Actors
REGISTERED_CUSTOMER / GUEST_CUSTOMER · CASHIER or SUPERVISOR (accepts orders) · KITCHEN_STAFF · PACKER · DISPATCHER/RIDER (R3) · Gateway · SMS provider.

## Preconditions
- ONLINE channel enabled for the branch, and the store is open (or pre-orders are allowed) (FR-ONL-003).
- A payment gateway account is configured (FR-INT-004..006). The SMS gateway is configured (FR-INT-007).

## Main flow — scheduled pickup, paid online

```mermaid
sequenceDiagram
  autonumber
  actor CU as Customer (storefront)
  participant API
  participant ORD as Ordering
  participant PRC as Pricing
  participant PAY as Payments
  participant GW as Gateway
  participant RT as Realtime
  actor ST as Staff (POS)
  participant KIT as Kitchen
  participant NTF as Notifications

  CU->>API: choose branch, pickup slot 19:30
  API->>ORD: check slot capacity
  CU->>API: login via OTP (or guest)
  CU->>API: SubmitOrder(ONLINE, SCHEDULED_PICKUP, slot, idemKey)
  ORD->>PRC: calculate (coupon, charges)
  ORD-->>CU: SUBMITTED, slot reserved (hold)
  CU->>API: pay
  API->>PAY: intent INITIATED->PENDING
  PAY->>GW: hosted checkout
  GW-->>PAY: signed callback (success)
  PAY->>PAY: verify + dedupe -> CAPTURED, check PAID
  PAY-->>ORD: billing.check.paid
  ORD->>RT: new online order
  RT-->>ST: accept? (or auto-accept)
  ST->>API: AcceptOrder
  ORD->>NTF: SMS "confirmed for 19:30"
  Note over ORD,KIT: at 19:30 minus prep lead time
  ORD->>KIT: fire items
  KIT-->>ORD: READY
  ORD->>NTF: SMS "ready for pickup"
  CU->>ST: collect (order no. + phone)
  ST->>API: MarkCollected
```

### Steps
1. Branch selection: manual, or by location or service area (FR-ONL-002). Store hours and closures are enforced (FR-ONL-003).
2. Menu with online-specific availability and prices (FR-ONL-004, FR-PRC-001).
3. Fulfillment choice:
   - **Pickup:** ASAP or a slot. Slots enforce **capacity** (orders or items per slot window) (FR-ONL-007).
   - **Delivery:** the address is validated against the delivery zone. Fee and minimum order apply (FR-ONL-006, 008, FR-PRC-007, FR-DLV-001).
4. Identity: phone OTP login or guest checkout with a verified phone (FR-ONL-005, FR-IAM-010).
5. Submit with an idempotency key. The slot capacity is **held** for N minutes pending payment.
6. Payment (FR-ONL-010):
   - **Online:** gateway hosted checkout. Only a **signed callback** (or a reconciliation query) marks CAPTURED. The browser redirect alone is never trusted.
   - **Cash on pickup/delivery:** the order proceeds unpaid, with a policy limit such as a maximum COD value [Open Q-260].
7. Acceptance: auto or staff (FR-ORD-005). Rejection of a prepaid order triggers an automatic refund (FR-PAY-010).
8. SMS notifications: confirmed, ready, out for delivery (FR-ONL-011, FR-NTF-002).
9. Scheduled orders fire at `slot − prep lead time` (FR-ORD-018, FR-KIT-008).
10. **Pickup:** verify order number and phone → COLLECTED (FR-TKW-006). **Delivery (R2):** the restaurant's own rider is recorded on the order; full dispatch board is R3 (FR-DLV-002, 003) → OUT_FOR_DELIVERY → DELIVERED, with COD collected and recorded against the rider (R3 FR-DLV-004).

## Alternative flows

| ID | Condition | Behavior |
|---|---|---|
| A1 | Customer cancels before acceptance | Allowed; automatic refund if prepaid (FR-ONL-013) |
| A2 | Customer cancels after acceptance | Request goes to staff; decided by policy (preparation started?) |
| A3 | Branch temporarily closes with pending online orders | Pending orders are flagged for staff to call, cancel or refund; new orders blocked (FR-ORG-003) |
| A4 | Coupon invalid at submit | Server rejects the coupon line and returns repriced totals (FR-ONL-009, FR-PRC-010) |
| A5 | Reorder | Copies a previous order into the cart; everything is revalidated (FR-ONL-012) |

## Failure points & recovery

| Point | Failure | Recovery |
|---|---|---|
| Payment | Paid, but the browser closes before redirect | The callback still captures; the customer gets an SMS; the order proceeds |
| Payment | Callback never arrives | Payment PENDING → the reconciliation job queries the provider (FR-PAY-009); if it stays unknown, the slot hold expires and the order is cancelled; a late capture opens a supervisor reconciliation case |
| Payment | Callback replayed or forged | Signature verification plus dedupe on provider event ID (FR-PAY-008, NFR-REL-003) |
| Slots | Two customers take the last slot | Capacity reservation is atomic; the loser is offered the next slot |
| SMS | Provider down | Retries with backoff; status visible; order flow is not blocked (FR-NTF-006) |
| Delivery | Address undeliverable | DELIVERY_FAILED with reason; refund or re-delivery per policy |

## Postconditions
Order CLOSED (paid + collected/delivered), or CANCELLED/REJECTED with the refund completed. All payment callbacks are recorded in the WebhookInbox.

## Requirements covered
FR-ONL-001…FR-ONL-014, FR-PAY-006, FR-PAY-008, FR-PAY-009, FR-PAY-010, FR-ORD-005, FR-ORD-018, FR-KIT-008, FR-DLV-001…FR-DLV-004, FR-TKW-006, FR-NTF-002, FR-NTF-006, FR-PRC-007, FR-PRC-010, FR-IAM-010.

## Open points
- [Open Q-260] Is cash-on-delivery or cash-on-pickup allowed for online orders, and with what maximum value or customer-trust rules?
