# 08 — Shift & Business-Day Close

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [FR-CSH](../04-requirements/functional/FR-CSH.md), [state-machines](../06-domain-model/state-machines.md#shift), [FR-RPT](../04-requirements/functional/FR-RPT.md)

## Purpose
Make each cashier accountable for their cash, close the trading day cleanly, and produce reconciled X/Z reports.

## Actors
CASHIER · BRANCH_MANAGER · SUPERVISOR · SYSTEM.

## Preconditions
Registers are configured and bound to POS devices (FR-CSH-001). **One drawer, one cashier per shift**: shared-drawer mode exists in configuration but is off by default, and waiters do not take payments in R1 by default [Confirmed Q-210]. The business day is OPEN, or opens with the first shift.

## Main flow

```mermaid
sequenceDiagram
  autonumber
  actor C as Cashier (POS)
  actor M as Branch manager
  participant API
  participant CSH as Cash & Shifts
  participant BIL as Billing/Payments
  participant RPT as Reporting
  participant EDGE as Edge printer

  C->>API: OpenShift(register R1, float by denomination)
  CSH-->>C: shift OPEN
  Note over C,BIL: sales: cash payments add to expected cash
  C->>API: PaidOut(200, "ice purchase")
  C->>API: X report
  CSH-->>EDGE: print X
  C->>API: StartCloseShift
  CSH->>BIL: open orders / unpaid checks on this register?
  BIL-->>CSH: 1 open takeaway (policy: transfer)
  C->>API: SubmitCount(denominations)
  CSH->>CSH: expected vs counted -> variance -150
  alt abs(variance) above threshold
    CSH-->>M: approval required
    M->>API: ApproveVariance(reason)
  end
  CSH-->>EDGE: print Z
  M->>API: StartDayClose
  CSH->>CSH: all shifts CLOSED? orders settled or carried over? sync conflicts resolved?
  M->>API: CompleteDayClose
  CSH->>RPT: business_day.closed (finalize daily reports)
```

### Steps
1. **Open shift:** the cashier counts the opening float by denomination (FR-CSH-002). There is one OPEN shift per register.
2. **During the shift:**
   - Cash payments increase expected cash (FR-PAY-002).
   - Paid-in/out with a reason (FR-CSH-003). Pilot default: a cashier may record a paid-out up to ৳500 per entry; above that needs a manager [Confirmed Q-211].
   - No-sale drawer opens need a permission and are audited (FR-CSH-004).
   - Cash drops to the safe (R2, FR-CSH-009).
3. **X report** at any time: sales, payments by method, discounts, voids, refunds, expected cash (FR-CSH-007).
4. **Start close:** the system checks open orders and unpaid checks taken on this register, and the cashier enters the card terminal's settlement-slip totals so card payments are reconciled against the terminal [Confirmed Q-006]. Policy (FR-CSH-006): *block*, *transfer to the incoming shift*, or *transfer to the manager* [Proposed default: transfer to the incoming shift with an acknowledgement].
5. **Count:** denomination count (a blind count hides the expected figure in R2, FR-CSH-010). Variance = counted − expected.
6. **Variance check:** a variance up to **±৳100** is auto-accepted with a note. Above that (config, FR-CFG-008), the shift goes to PENDING_APPROVAL and the manager approves it with a reason (FR-CSH-005) [Confirmed Q-211]. This matches OSC-07.
7. **Z report** printed and stored (FR-CSH-007, FR-RPT-007).
8. **Business-day close** (FR-CSH-008), checks in order:
   1. All shifts CLOSED.
   2. Every order settled, voided, or **carried over with a manager reason**. Open dine-in sessions crossing the business-day cutoff (default 04:00) carry over automatically; unpaid takeaway must be resolved or explicitly carried over. Carried-over revenue falls on the business day the check is settled (Q-221) [Confirmed Q-254 · G-ACCT].
   3. PENDING gateway payments moved to the reconciliation queue.
   4. **No unresolved sync conflicts** for the branch (BR-SYN-019). A sync backlog still draining is shown, and the manager acknowledges it (FR-SYN-011).

   Then daily reports are finalized, sold-out flags auto-reset (FR-CAT-010), and the order-number sequence resets for the next day (FR-ORD-016).

## Alternative flows

| ID | Condition | Behavior |
|---|---|---|
| A1 | Cashier hand-over mid-day | Close shift A, open shift B on the same register; open orders transfer per policy |
| A2 | Shared drawer by multiple cashiers | Off by default (one drawer, one cashier per shift). A tenant may enable it as one shift with multiple users, with attribution per payment [Confirmed Q-265] |
| A3 | Day close past midnight | Business day ≠ calendar day; orders after midnight belong to the still-open business day (FR-ORD-017) |
| A4 | Day not closed (manager forgot) | Auto-close at a configured time with exceptions listed for review; the next day can still open |

## Failure points & recovery

| Point | Failure | Recovery |
|---|---|---|
| Offline | Shift closed while the device has un-synced cash payments | Close is allowed locally (offline allow-list) but the Z report is marked **provisional** until sync completes; final Z is regenerated on sync and differences raise a ConflictCase (FR-SYN-009) |
| Power loss | POS restarts during count | Count draft persisted locally; resumes |
| Dispute | Variance contested | Shift record keeps the denomination count, payments list, movements, approver and reason; reopening a CLOSED shift is not allowed, corrections are adjustments on the next shift with a reason |

## Postconditions
Each shift has expected, counted, variance and approver recorded. Z reports are immutable. The business day is CLOSED with reports finalized.

## Requirements covered
FR-CSH-001…FR-CSH-010, FR-PAY-002, FR-CAT-010, FR-ORD-016, FR-ORD-017, FR-RPT-004, FR-RPT-007, FR-SYN-011, FR-CFG-008.

## Open points and resolved decisions
- [Confirmed Q-265] **Answered 2026-12-21 (primary Q-210):** one drawer, one cashier per shift; handover = count and close, then open a new shift; shared-drawer mode is config-off. Waiters do not take payment in R1 by default.
