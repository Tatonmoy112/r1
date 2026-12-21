# FR-CSH — Cash & Shifts

> Status: Baseline v1.2 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-PAY](FR-PAY.md) · [FR-POS](FR-POS.md) · [FR-RPT](FR-RPT.md) · [state-machines](../../06-domain-model/state-machines.md) · [08-shift-and-business-day-close](../../05-workflows/08-shift-and-business-day-close.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | Cash & Shifts |
| Owns | Register (cash drawer bound to a device), Shift (OPEN → CLOSING → CLOSED, with PENDING_APPROVAL on variance), CashMovement (opening float, sale, refund, paid-in, paid-out, drop, no-sale), DenominationCount, BusinessDay (OPEN → CLOSING → CLOSED) |
| Depends on | Payments (cash payments and refunds post movements), Organization (devices), IAM (approvals), Ordering (open orders at close), Sync (offline movements) |
| Out of scope | Bank deposits and accounting ledger (integration); full expense management (paid-outs only, see [bounded-contexts](../../06-domain-model/bounded-contexts.md)) |

**Expected cash** = opening float + cash sales − cash refunds + paid-ins − paid-outs − drops. Cash payments VOIDED within the shift are excluded. **[Proposed]**

## 2. Requirements

### FR-CSH-001 — Registers/cash drawers bound to devices
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want each cash drawer defined and bound to a POS device, so that cash accountability is per drawer.
- **Details:** A Register has a name, branch, bound device(s) (one active binding at a time **[Proposed]**), printer for the drawer kick, and status. A device without a register can take orders but not cash.
- **Acceptance criteria:**
  - AC-1: Binding a register already bound to another active device requires unbinding first.
  - AC-2: A cash payment from a device without a register is rejected (BR-PAY-002).
- **Depends on:** FR-ORG-007, FR-INT-002

### FR-CSH-002 — Open shift with counted opening float
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to start my shift by counting the opening float, so that I am accountable only for my own cash.
- **Details:** Shift (register, user, business_day, opening count by denomination, opened_at). At most one OPEN shift per register. Shift mode is configured (`cash.shift_mode`). **[Confirmed Q-210]** Default **SINGLE_CASHIER**: one drawer, one cashier per shift (individual accountability); a handover is count + close, then the next cashier opens a new shift. SHARED_DRAWER mode exists but is off by default. Waiters do not hold cash in R1: the waiter brings the bill folder to the cashier, who settles it. If the count differs from the previous close's left-in-drawer amount, the variance is recorded.
- **Acceptance criteria:**
  - AC-1: Given the register already has an OPEN shift, then opening another is rejected.
  - AC-2: Given the business day is CLOSED, then a new shift opens on the next business day (FR-ORD-017).
  - AC-3: The opening count is entered by denomination (BDT notes 2, 5, 10, 20, 50, 100, 200, 500, 1000 and coins 1, 2, 5 **[Verify current legal tender]**) or as a total, per configuration.
- **Business rules:** BR-CSH-001
- **Depends on:** FR-CSH-001, FR-ORD-017

### FR-CSH-003 — Paid-in / paid-out with reasons
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to record cash put into or taken out of the drawer for non-sale reasons (e.g. buying ice), so that the drawer balances.
- **Acceptance criteria:**
  - AC-1: A reason code (configurable list) and amount are required; a note is optional and a receipt photo optional (R2).
  - AC-2: Paid-outs above the threshold require manager override (FR-IAM-006). Pilot default threshold: **৳500 per entry** for CASHIER **[Confirmed Q-227]**.
  - AC-3: Movements are immutable; mistakes are corrected with an opposite movement and a reason.
- **Business rules:** BR-CSH-002, BR-CSH-003
- **Depends on:** FR-IAM-006, FR-AUD-003

### FR-CSH-004 — No-sale drawer open requires permission and is audited
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want every drawer opening without a sale controlled and logged, so that theft risk is reduced.
- **Acceptance criteria:**
  - AC-1: The no-sale action requires `cash.drawer.no_sale` and a reason.
  - AC-2: An audit entry is written and the count appears on the X/Z report.
- **Depends on:** FR-AUD-001

### FR-CSH-005 — Close shift: expected vs counted by denomination, variance, approval above threshold
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to count my drawer at shift end and see the variance, so that differences are visible and approved.
- **Details:**
  1. OPEN → CLOSING: the cashier counts, by denomination, the cash and the totals for non-cash methods (card slips, MFS).
  2. The system computes the variance per method.
  3. |variance| ≤ threshold → CLOSED. Above the threshold → PENDING_APPROVAL, and a manager approves with a reason → CLOSED.
  - An optional blind close (FR-CSH-010) hides the expected amount until after counting.
  - Unresolved items at close are handled by FR-CSH-006.
- **Acceptance criteria:**
  - AC-1: Given expected cash ৳12,450 and counted ৳12,400 with a threshold of ৳100, then the shift is CLOSED with variance −৳50 recorded.
  - AC-2: Given a variance of −৳500, then the shift goes to PENDING_APPROVAL, and only a user with `cash.shift.approve_variance` other than the cashier can close it.
  - AC-3: After CLOSED, the shift's movements and payments can no longer be voided (BR-PAY-014).
  - AC-4: A shift closed offline is synced and its variance recomputed server-side. Any discrepancy goes to the conflict queue (FR-SYN-009).
  - AC-5: The card total recorded for the shift (CARD_EXTERNAL payments, FR-PAY-003) is compared with the total on the standalone terminal's settlement slip entered at close; a difference is shown as a card variance with the same approval rule **[Confirmed Q-006]**.
  - AC-6: Pilot default threshold is ±৳100 (matches OSC-07) **[Confirmed Q-227]**.
- **Business rules:** BR-CSH-004, BR-CSH-005
- **Depends on:** FR-IAM-006, FR-SYN-009

### FR-CSH-006 — Shift handover with policy for open/unpaid orders
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a SUPERVISOR, I want a clear rule for open orders when a cashier's shift ends, so that responsibility is never lost.
- **Details:** Policy options (FR-CFG-008):
  - (a) block closing while the cashier owns open unpaid orders
  - (b) transfer ownership to another user's open shift, with both acknowledging: the receiving cashier confirms with their PIN on the same sheet, recorded as an approval (`iam_createApproval`, CR-005)
  - (c) leave orders with the branch (unassigned) and flag them for the supervisor

  The policy is the setting `cash.shift_close_open_orders_policy` (BLOCK, TRANSFER, FLAG); the default is (b) **[Proposed]**.
- **Acceptance criteria:**
  - AC-1: Under (a), closing is blocked and the open orders are listed.
  - AC-2: Under (b), ownership is transferred only with the receiving cashier's PIN acknowledgement, the transfer is audited with both users, and later payments go to the receiving shift.
- **Business rules:** BR-CSH-006
- **Depends on:** FR-CFG-008

### FR-CSH-007 — X report (mid-shift) and Z report (close)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want an X report during the shift and a Z report at close, so that I can check totals and have a printed record.
- **Details:** The report contents are:
  - sales gross/net
  - discounts, voids, refunds
  - VAT and service charge
  - payment totals by method
  - expected and counted cash, variance
  - paid-ins and paid-outs, no-sale count
  - number of orders and guests

  Z reports are numbered sequentially per register and printable. An X report does not reset anything. Metric definitions come from FR-RPT-014.
- **Acceptance criteria:**
  - AC-1: The Z report totals equal the sum of the shift's payments and movements (reconciliation test).
  - AC-2: Reprinted Z reports are marked COPY.
- **Depends on:** FR-RPT-007, FR-RPT-014

### FR-CSH-008 — Business-day close (all shifts closed, open orders resolved or carried over)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want to close the trading day once everything is reconciled, so that reports for the day are final.
- **Details:**
  1. BusinessDay OPEN → CLOSING. Checks:
     - all shifts CLOSED
     - no PENDING payments
     - every order settled, voided, or **carried over with a manager reason** **[Confirmed Q-404 · G-ACCT]**. Open dine-in sessions that cross the business-day cutoff (`business_day.cutover_time`, default 04:00) carry over automatically. Unpaid takeaway must be resolved or explicitly carried over.
     - takeaway uncollected resolved (BR-TKW-005)
     - **no unresolved sync conflicts** (BR-SYN-019)
     - sync backlog empty, or acknowledged if offline (FR-SYN-011)
  2. → CLOSED: reports for that business day are finalized. Later corrections are posted to the current day with a reference **[Proposed]**. Revenue of a carried-over order falls on the business day its check is settled **[Confirmed Q-221 · G-ACCT]**.
  - Auto-close at a configured time is optional **[Proposed]**.
- **Acceptance criteria:**
  - AC-1: Given an OPEN shift exists, then the day close is blocked and the shift is listed.
  - AC-2: After CLOSED, new orders belong to the next business day.
  - AC-3: The day-close summary is printable and exportable.
  - AC-4: Given an unpaid takeaway order, then close is blocked until it is paid, voided, or carried over by a manager with a reason; carried-over orders are listed on the day-close summary.
  - AC-5: Given an unresolved sync conflict for the branch, then close is blocked and the conflict is listed (BR-SYN-019).
  - AC-6: Given a dine-in session still OPEN at close, then it carries over to the next business day and appears on the summary.
- **Business rules:** BR-CSH-007, BR-SYN-019
- **Depends on:** FR-ORD-017, FR-TKW-007, FR-SYN-011, FR-SYN-009

### FR-CSH-009 — Cash drops to safe
`Release: R2 · Priority: P2 · Status: [Proposed]`
- **Story:** As a SUPERVISOR, I want to remove excess cash from the drawer during the shift, so that less cash is at risk.
- **Acceptance criteria:**
  - AC-1: A drop is recorded as a movement with amount and witness (second user); expected cash decreases.
- **Depends on:** FR-CSH-003

### FR-CSH-010 — Blind close option
`Release: R2 · Priority: P2 · Status: [Proposed]`
- **Story:** As an OWNER, I want cashiers to count without seeing the expected amount, so that counts are honest.
- **Acceptance criteria:**
  - AC-1: With blind close on, the expected amount is hidden until the counts are submitted.
- **Note (CR-005):** the blind-close fields already in the R1 cash contract (`isBlindClose`, nullable `expectedCash`) are reserved for this R2 feature; in R1 the expected amount is always shown.

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-CSH-001 | At most one OPEN shift per register | [Proposed] | FR-CSH-002 |
| BR-CSH-002 | Cash movements are immutable; corrections are opposite movements with a reason | [Proposed] | FR-CSH-003 |
| BR-CSH-003 | Paid-out above the configured threshold (pilot default ৳500 per entry) requires manager override | [Confirmed Q-227] | FR-CSH-003 |
| BR-CSH-004 | Variance up to the threshold (pilot default ±৳100) is accepted with a note; above it, approval by a user with approval permission is required (a different user, except owner/manager self-approval per Q-104, which is flagged `self_approved`) | [Confirmed Q-227] | FR-CSH-005 |
| BR-CSH-005 | After shift CLOSED, its payments cannot be voided; refunds are used instead | [Proposed] | FR-CSH-005 |
| BR-CSH-006 | Every open order always has an accountable owner (user + shift) or is explicitly flagged to the branch | [Proposed] | FR-CSH-006 |
| BR-CSH-007 | A business day can close only when all its shifts are CLOSED and no payment is PENDING | [Proposed] | FR-CSH-008 |

## 4. Data touched
Register, Shift (status, opening/closing counts, expected snapshot, variance, approver), CashMovement (type, amount, reason, shift_id, user, device, ref payment/refund), DenominationCount, BusinessDay (branch, date, status, opened/closed at, closed_by), ZReport sequence.

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `cash.shift.open` / `cash.shift.close` | CASHIER, SUPERVISOR |
| `cash.shift.approve_variance` | SUPERVISOR, BRANCH_MANAGER |
| `cash.movement.paid_in` / `cash.movement.paid_out` | CASHIER (≤ limit), SUPERVISOR |
| `cash.drawer.no_sale` | SUPERVISOR (CASHIER optional) |
| `cash.report.x` / `cash.report.z` | CASHIER, SUPERVISOR, BRANCH_MANAGER, ACCOUNTANT |
| `cash.business_day.close` | BRANCH_MANAGER |
| `cash.register.manage` | BRANCH_MANAGER, ORG_ADMIN |

## 6. Open questions
- **Q-210 — Answered 2026-12-21:** one drawer, one cashier per shift (SINGLE_CASHIER); shared-drawer mode is config-off; waiters do not take payment by default. Card payments from the standalone bank terminal are reconciled against the terminal settlement slip at shift close (Q-006).
- **Q-211 (→ Q-227) — Answered 2026-12-21:** variance ≤ ±৳100 accepted with a note, above → manager approval; paid-out ≤ ৳500 per entry by CASHIER, above → manager override.

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.2 | 2026-12-21 | CR-C34 hand-over acknowledged by PIN approval; CR-C27 policy key; CR-C35 blind-close fields are R2 | CR-005 / APR-008 |
