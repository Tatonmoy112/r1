# 03 — POS Dine-in, Takeaway & Phone Orders

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [FR-POS](../04-requirements/functional/FR-POS.md), [FR-TKW](../04-requirements/functional/FR-TKW.md), [FR-ORD](../04-requirements/functional/FR-ORD.md), [channel-fulfillment-matrix](../03-business-domain/channel-fulfillment-matrix.md)

## Purpose
The cashier POS is the fastest order-entry point and the place where money is handled. This workflow covers three order types that share one engine:
- dine-in for a table
- counter takeaway with a token
- phone orders for later pickup

## Actors
CASHIER · KITCHEN_STAFF · PACKER (optional) · customer · SUPERVISOR (approvals).

## Preconditions
The cashier is signed in with a PIN on a registered POS (FR-POS-015). The register has an OPEN shift (FR-CSH-002). The business day is OPEN.

## Main flow — counter takeaway (prepaid)

```mermaid
sequenceDiagram
  autonumber
  actor C as Cashier (POS)
  participant API
  participant ORD as Ordering
  participant PRC as Pricing
  participant BIL as Billing/Payments
  participant OB as Outbox/Worker
  participant KIT as Kitchen
  participant EDGE as Edge Agent
  actor CU as Customer

  C->>C: select TAKEAWAY, add items (grid/search)
  C->>API: SubmitOrder(POS, TAKEAWAY, packaging, name)
  API->>ORD: validate
  ORD->>PRC: calculate (packaging charge)
  ORD-->>API: SUBMITTED->ACCEPTED, token T-047
  OB->>KIT: item.fired (fire on send)
  KIT->>EDGE: KOT per station
  C->>API: TakePayment(cash 500 / total 470)
  API->>BIL: check PAID, payment CAPTURED, invoice issued
  BIL-->>API: change 30
  API-->>C: print receipt + token
  C->>EDGE: print receipt, kick drawer
  KIT-->>API: READY (bump)
  API-->>C: T-047 ready (customer display R2)
  CU->>C: shows token T-047
  C->>API: MarkCollected(T-047)
```

### Steps — takeaway
1. The cashier selects the order type **TAKEAWAY** (FR-POS-002) and adds items through the category grid, search, favorites or barcode (FR-POS-001).
2. Optionally the cashier captures the customer's name and phone (FR-TKW-002, FR-POS-008), packaging instructions and the packaging charge (FR-TKW-004, FR-PRC-006).
3. Submit ("Send"). POS orders auto-accept. A **token** (per business day) is assigned (FR-TKW-002, FR-ORD-016).
4. **Items fire on send** (POS takeaway default, **[Confirmed Q-107]**): KOTs print and the KDS shows "TAKEAWAY · T-047" (FR-KIT-002). A branch may switch POS takeaway to "fire on payment" (FR-TKW-008, FR-CFG-008).
5. **Payment** is normally taken in the same flow at the counter (FR-TKW-008). Checkout supports mixed methods, cash change calculation and rounding (FR-POS-006, FR-PRC-011). On PAID the invoice is issued and the receipt is printed with the token (FR-BIL-005, FR-POS-007).
6. When the order is READY, the POS (and the order-ready display in R2) shows the token (FR-KIT-013).
7. Collection: the cashier verifies the token or name and marks the order COLLECTED (FR-TKW-006). The order is FULFILLED and PAID, so it is CLOSED.

### Steps — dine-in from POS
1. Order type DINE_IN. Pick the table from the floor view (FR-POS-004). If no session is open, the POS opens one.
2. Items are submitted into the session, with hold/fire available as in [workflow 02](02-waiter-table-service.md).
3. Payment happens later (postpaid) through [workflow 06](06-split-bill-and-payment.md).

### Steps — phone order (pickup later)
1. Order type TAKEAWAY with channel **PHONE** (FR-ORD-024). Name and phone are mandatory, and a pickup time is chosen: ASAP or scheduled (FR-TKW-003).
2. Payment is **on collection** by default (configurable).
3. Scheduled orders are held and fire at `pickup_time − prep_lead_time` (R2 scheduling, FR-ORD-018). In R1, phone orders are ASAP and fire immediately.
4. At pickup: verify the customer, take payment, then mark COLLECTED.

## Alternative flows

| ID | Condition | Behavior |
|---|---|---|
| A1 | Customer not ready to pay; cashier serves the next person | **Park** the order as DRAFT and recall it later (FR-POS-003) |
| A2 | Discount requested | Within the role limit: applied with a reason code. Above the limit: manager PIN override (FR-POS-005, FR-PRC-008, FR-IAM-006) |
| A3 | Item sold out mid-service | Cashier toggles 86 from the POS; all channels update (FR-POS-011, [workflow 11](11-catalog-publish-and-sold-out.md)) |
| A4 | Customer pays part cash, part bKash | Two payments on one check; MFS recorded with transaction ID (FR-PAY-004, 007) |
| A5 | Takeaway order not collected | Shows on the uncollected list; handling policy is R2 (FR-TKW-007) |
| A6 | Pay-on-collection order paid, then customer never comes | Remains READY/PAID; end-of-day policy prompts the manager [Open Q-258] |

## Failure points & recovery

| Point | Failure | Recovery |
|---|---|---|
| Payment | Printer jams after payment | Sale is preserved (PAID); reprint from order history, with reprints counted and audited (FR-BIL-009) |
| Payment | Cashier presses "Pay" twice | Payment idempotency key → single capture (FR-PAY-008) |
| Payment | Card terminal approved but cashier mistyped the reference | Edit the reference before shift close, with an audit entry; amount mismatches are caught in the shift close card total check |
| Power loss | POS reboots mid-order | DRAFT and unsent commands persist in the local store; the order is recovered on restart (FR-SYN-001, 003) |
| Internet down | POS continues offline | Cash and manual card/MFS only; KOT and receipt print via the edge agent; offline order-number range ([workflow 09](09-offline-and-resync.md)) |

## Postconditions
Takeaway: order CLOSED (PAID + COLLECTED), token released, cash in the shift. Dine-in: the session has the order. Phone: order ACCEPTED with a customer contact.

## Requirements covered
FR-POS-001…FR-POS-013, FR-POS-015, FR-TKW-001…FR-TKW-004, FR-TKW-006, FR-TKW-008, FR-ORD-016, FR-ORD-024, FR-PRC-006, FR-PRC-008, FR-PRC-011, FR-BIL-005, FR-BIL-009, FR-PAY-002…FR-PAY-008, FR-KIT-002, FR-KIT-013.

## Open points
- [Open Q-258] End-of-day handling of paid but uncollected takeaway orders (waste, store credit or carry over).
