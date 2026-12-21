# 07 — Refund, Void & Cancel

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [FR-ORD](../04-requirements/functional/FR-ORD.md), [FR-PAY](../04-requirements/functional/FR-PAY.md), [FR-BIL](../04-requirements/functional/FR-BIL.md), [state-machines](../06-domain-model/state-machines.md), [security-architecture](../07-architecture/security-architecture.md)

## Purpose
Correct mistakes and handle customer changes **without deleting or overwriting financial or operational history**. Every reversal is a new, attributed, reasoned record ([ADR-009](../11-adr/ADR-009-money-snapshots-append-only.md)).

## Decision guide

| Situation | Item state / money state | Correct action | Approval |
|---|---|---|---|
| Remove item not yet sent | PENDING / HELD | `RemoveItem` | none |
| Remove item sent, not started | FIRED | `VoidItem` + change KOT "VOID" | manager approval by default (`ordering.void_fired_requires_approval` = true, configurable) [Confirmed Q-263] |
| Remove item being made / made | PREPARING / READY | `VoidItem` + waste flag | SUPERVISOR (`ordering.order.void_item`) or override |
| Item served but customer unhappy | SERVED, check OPEN | Comp: 100% item discount with reason | per discount limit / override |
| Item served, check PAID | SERVED, PAID | Refund (item-based) + credit note | SUPERVISOR (`payments.refund.approve`) |
| Cancel whole order before kitchen | SUBMITTED / ACCEPTED | `CancelOrder` | creator / staff |
| Cancel order after kitchen start | IN_PROGRESS | `CancelOrder` (voids fired items, waste) | SUPERVISOR |
| Wrong payment entered, same shift | Payment CAPTURED, shift OPEN | `VoidPayment` | SUPERVISOR (`payments.payment.void`) |
| Payment needs reversing after shift close or on gateway | CAPTURED, shift CLOSED | Refund | SUPERVISOR |
| Check created wrongly, no payment | Check OPEN, no payments | `VoidCheck` | SUPERVISOR |

## Main flow — item-based refund after payment

```mermaid
sequenceDiagram
  autonumber
  actor C as Cashier
  actor S as Supervisor
  participant API
  participant PAY as Payments
  participant BIL as Billing
  participant CSH as Cash
  participant AUD as Audit
  participant GW as Gateway

  C->>API: RequestRefund(payment P1, items [L3], reason "wrong dish")
  API->>PAY: validate amount <= refundable
  PAY-->>C: Refund REQUESTED
  S->>API: ApproveRefund (PIN override on same POS)
  API->>AUD: approval + reason recorded
  alt original method cash
    PAY->>CSH: paid-out from OPEN shift
  else original method gateway
    PAY->>GW: refund API
    GW-->>PAY: confirmed (callback/response)
  end
  PAY->>BIL: Refund COMPLETED -> CreditNote CN-000045 (refs INV-000231)
  BIL-->>C: print credit note
```

### Steps (refund)
1. The cashier finds the order or invoice (FR-ORD-020) and selects items or an amount and a **reason code** (FR-AUD-003).
2. Refundable amount = captured − already refunded, per payment.
3. **Refund method** (FR-PAY-010), [Proposed]:
   - The default is the original method.
   - Cash refunds of non-cash payments need extra permission.
   - Manual MFS refunds are recorded with the transaction ID of the money sent back.
4. Approval (FR-IAM-006), pilot defaults [Confirmed Q-227]: refunds need a **manager**; above **৳5,000** they need the owner or a manager with refund authority. Owner/manager self-approval is allowed but flagged `self_approved` and listed in the daily exceptions report [Confirmed Q-104]. Refunds are never executed offline; they are queued as requests [Confirmed Q-160].
5. On completion a **credit note** referencing the original invoice is issued. The original invoice is never changed (FR-BIL-006).
6. The order payment status is derived as PARTIALLY_REFUNDED or REFUNDED. Reports show gross sales and refunds separately (FR-RPT-005).

### Steps (void item after fire)
1. The waiter or cashier selects the item and taps Void, choosing a reason (wrong entry, customer changed mind, out of stock, quality).
2. If the item is PREPARING or READY: manager override, and the item is **flagged as waste** (feeds inventory waste in R3, FR-INV-011).
3. Kitchen gets a highlighted "VOID" change line on the KDS and a change KOT print (FR-KIT-005).
4. If the item was allocated to an OPEN check, the check is recomputed. If the check is PAID, voiding is blocked and a refund is required.

### Steps (cancel order)
1. Allowed per the [order state machine](../06-domain-model/state-machines.md#order-commercial), with a reason.
2. Fired items are voided (with waste flags if started). Captured prepayments are refunded automatically for customer-channel orders (kiosk/online/QR prepaid).
3. Session impact: if all orders in a session are cancelled, the session can be CANCELLED.

## Failure points & recovery

| Point | Failure | Recovery |
|---|---|---|
| Gateway refund | Provider refund API fails or is unsupported | Refund FAILED → retry; or mark "refund manually" with an external reference (assumption R-251 in [state-machines](../06-domain-model/state-machines.md#open-points)) |
| Duplicate | Refund submitted twice | Idempotency key; refundable-amount guard prevents over-refund |
| Fraud | Cashier refunds to themselves in cash | Separation of duties (approver ≠ requester), audit, refund reports per staff, alerts on anomalies (FR-RPT-005) |
| Offline | Refund requested while offline | **Not executed offline** in R1: the refund is recorded as a REQUESTED refund queued for sync, with no cash out and no credit note until it is approved and completed online (FR-PAY-010 AC-7, FR-POS-013 AC-2, [Confirmed Q-160]); voids before payment are allowed and synced |
| Approval | Supervisor not present | Remote approval request to the manager's device (R2) [Open Q-264]; otherwise the action waits |

## Postconditions
History is intact: original order, item, payment and invoice are unchanged. Reversal records (void event, refund, credit note, cash movement) exist with actor, approver, reason and device, and reports reconcile.

## Requirements covered
FR-ORD-008, FR-ORD-009, FR-ORD-010, FR-ORD-020, FR-PAY-010, FR-PAY-011, FR-BIL-006, FR-KIT-005, FR-IAM-006, FR-AUD-001, FR-AUD-003, FR-POS-013, FR-RPT-005, FR-INV-011.

## Open points
- [Confirmed Q-263] Voiding a FIRED item that has not been started needs manager approval by default (Q-227 pilot limits; FR-CFG-008 `ordering.void_fired_requires_approval` = true). Branches may turn it off.
- [Open Q-264] Is remote approval (manager approves from their own device) wanted in R1 or R2?
