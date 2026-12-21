# 06 — Split Bill & Payment

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [FR-BIL](../04-requirements/functional/FR-BIL.md), [FR-PAY](../04-requirements/functional/FR-PAY.md), [FR-PRC](../04-requirements/functional/FR-PRC.md), [state-machines](../06-domain-model/state-machines.md#check-bill), [conceptual-erd](../06-domain-model/conceptual-erd.md#46-billing-payments--cash-bil-pay-csh), [bangladesh-context](../03-business-domain/bangladesh-context.md)

## Purpose
Turn a dining session's (or an order's) items into one or more **checks**, take one or more payments per check by any mix of methods (split tender), and issue exactly **one legally compliant invoice per check** [Confirmed Q-262 · G-TAX]. This is financially critical. Correctness and auditability matter more than speed here.

## Actors
WAITER · CASHIER · guest(s) · SUPERVISOR (discount/void approvals) · Gateway (R2 online pay) · SYSTEM. In R1 the **cashier** takes payments; by default the waiter brings the bill folder to the cashier, and `payments.payment.capture` is config-off for WAITER [Confirmed Q-210].

## Preconditions
- The session (or order) has live items. Payment methods are configured for the branch and channel (FR-PAY-001).
- Cash requires an OPEN shift on the collecting register (FR-CSH-002).

## Main flow — two checks, cash + MFS

```mermaid
sequenceDiagram
  autonumber
  actor W as Waiter/Cashier
  participant API
  participant BIL as Billing
  participant PRC as Pricing
  participant PAY as Payments
  participant CSH as Cash
  participant OB as Outbox/Worker
  participant EDGE as Edge printer

  W->>API: RequestBill(session)
  API->>BIL: create check C1 (all lines)
  BIL->>PRC: totals (discount, service, VAT, rounding)
  BIL-->>W: pre-bill C1
  W->>API: SplitCheck(C1, by seat: seats 1-2 / seats 3-4)
  BIL->>BIL: C1 VOIDED (no payments) -> C2, C3 OPEN, lines reallocated
  BIL->>PRC: recompute each check
  W->>EDGE: print pre-bills C2, C3
  W->>API: TakePayment(C2, CASH, tendered 1000)
  API->>PAY: CAPTURED (idemKey)
  PAY->>CSH: add to shift expected cash
  PAY->>BIL: C2 PAID -> invoice DHK1-R1-000231
  W->>API: TakePayment(C3, BKASH, ref TX9...)
  PAY->>BIL: C3 PAID -> invoice DHK1-R1-000232
  BIL->>OB: billing.check.paid x2
  OB-->>API: session SETTLED
  W->>EDGE: print invoices
```

### Steps
1. **Bill request:** from QR, waiter or POS. The session becomes BILL_REQUESTED (FR-BIL-010).
2. **Check creation:** by default one check holds all unallocated live items (FR-BIL-001).
3. **Totals:** the Pricing calculator computes them in the configured order (FR-PRC-004). Default for Bangladesh [Confirmed Q-261 · G-TAX]:
   1. item subtotal
   2. − item and check discounts
   3. \+ service charge (on the discounted subtotal; pilot default rate 0%)
   4. \+ VAT (5% pilot profile; SD configured but off) on **(discounted subtotal + service charge)**
   5. ± cash rounding at payment, outside the VAT base, shown after the invoice total (FR-PRC-011)

   Every amount is in poisha, using the stated rounding mode per step (ADR-009).
4. **Split options** (FR-BIL-002). No fractional quantities in R1 [Confirmed Q-251 · G-TAX]. Every split preserves the invariant that the sum of allocations equals each line total.
   - **By item:** drag whole lines into checks. A multi-quantity line can be split in whole units (2 burgers → 1 + 1), never in fractions.
   - **By seat:** lines are allocated by `seat_no`. Unseated lines go to a shared check or are assigned manually.
   - **Equal (N):** split tender: the check stays one check and is paid in N equal payment portions; the remainder poisha goes to the first portion.
   - **Custom amount:** split tender: guests pay chosen amounts against the same check until the balance is 0. One pizza shared by three guests = one line, three tenders.
5. **Combine:** checks or orders can be merged into one check, as long as none has captured payments (FR-BIL-003).
6. **Pre-bill:** print or reprint the guest check (FR-BIL-004). The pre-bill is not a tax invoice.
7. **Payment:** per check, one or more payments (FR-PAY-004, 005):
   - **Cash:** tendered amount, change calculated, drawer kick (FR-PAY-002, FR-INT-002).
   - **Card on external terminal:** amount, card type, last 4 digits and approval code; reconciled against the terminal settlement slip at shift close (FR-PAY-003) [Confirmed Q-006].
   - **MFS (bKash/Nagad) manual:** customer pays the merchant number or QR; cashier records the transaction ID (FR-PAY-007). Allowed offline; such payments go onto the "Payments to verify" list [Confirmed Q-209].
   - **Online via gateway (R2):** a QR guest pays their own check (FR-QR-012); only the signed callback captures.
8. **PAID → exactly one invoice issued** by the paying register, with the next number of its own series `<branch>-<register>-<seq>`, online or offline (FR-BIL-005, BR-BIL-012) [Confirmed Q-116 · G-TAX]. The invoice uses the superset Mushak 6.3 template: seller BIN, tax breakdown per line and optional customer BIN/name (FR-BIL-005, 008) [Confirmed Q-115 · G-TAX].
9. When all checks are PAID, the session is SETTLED and can be closed ([workflow 01](01-qr-dine-in.md), [02](02-waiter-table-service.md)).

## Alternative flows

| ID | Condition | Behavior |
|---|---|---|
| A1 | Guest pays only part now | Check PARTIALLY_PAID; outstanding balance shown everywhere (FR-BIL-012, FR-PAY-005) |
| A2 | Re-split after a partial payment | The remaining balance is paid by split tender on the same check; item and seat splits are no longer allowed once a payment is captured (BR-BIL-005) |
| A3 | More items ordered after a check is PAID | New items stay unallocated; session moves SETTLED → OPEN; a new check is needed |
| A4 | Discount applied at checkout | Within the role limit, with a reason; above the limit, manager override (FR-PRC-008, FR-IAM-006); the check is recomputed |
| A5 | Tip added | Recorded separately from sales and excluded from VAT base [Verify] (FR-PAY-012, R2) |
| A6 | Overpayment by card/MFS | Rejected: amount must be ≤ balance (+ tip); only cash produces change |
| A7 | Payment entered on the wrong check | Void the payment (same shift) and re-take it on the correct check (FR-PAY-011) |
| A8 | Customer needs VAT invoice with their BIN | Captured before payment; after issue, only via credit note + re-issue (FR-BIL-006, 008) |

## Failure points & recovery

| Point | Failure | Recovery |
|---|---|---|
| Concurrency | Two staff take payment on the same check simultaneously | Check version check: the second payment fails if the balance changed; UI refreshes (FR-ORD-019 pattern) |
| Duplicate | Network retry on TakePayment | Idempotency key → same payment (FR-PAY-008) |
| Gateway | Payment succeeded but the app lost connection | Payment PENDING until the callback or reconciliation; staff UI shows "awaiting confirmation"; no second request is allowed while PENDING |
| Rounding | Equal-split remainder poisha | Deterministic remainder allocation (first payment portion) and documented rule; reproduced in unit tests |
| Invoice numbering offline | The cloud cannot allocate numbers while offline | Not a failure: each register issues final numbers from its own series offline (BR-BIL-012); see [workflow 09](09-offline-and-resync.md) and [conceptual-erd](../06-domain-model/conceptual-erd.md#6-open-points-and-resolved-decisions) |
| Printer | Invoice print fails | Invoice is already issued; reprint with a reprint counter (FR-BIL-009) |

## Postconditions
Every live item is allocated exactly once. Each check is PAID with an issued invoice. Cash is reflected in the shift's expected cash. The session is SETTLED.

## Requirements covered
FR-BIL-001…FR-BIL-012, FR-PAY-001…FR-PAY-008, FR-PAY-011, FR-PAY-012, FR-PRC-004, FR-PRC-008, FR-PRC-011, FR-QR-011, FR-QR-012, FR-WTR-009, FR-WTR-010, FR-POS-006, FR-CSH-002, FR-INT-002.

## Open points and resolved decisions
- [Confirmed Q-261 · G-TAX] **Answered 2026-12-21 (primary Q-113):** the service charge is in the VAT base; order: discounts → service charge → VAT → cash rounding outside VAT.
- [Confirmed Q-262 · G-TAX] **Answered 2026-12-21:** one invoice per check. Split tender on one check produces one invoice; item and seat splits produce one invoice per resulting check.
