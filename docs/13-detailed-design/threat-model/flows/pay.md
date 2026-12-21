# Threat model — Payments, refunds and voids (PAY)

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [threat model](../README.md), [abuse cases](../abuse-cases.md), [security-architecture](../../../07-architecture/security-architecture.md), [FR-PAY](../../../04-requirements/functional/FR-PAY.md), [FR-BIL](../../../04-requirements/functional/FR-BIL.md), [FR-CSH](../../../04-requirements/functional/FR-CSH.md), [TC-PAY](../../test-cases/TC-PAY.md), [TC-SEC](../../test-cases/TC-SEC.md)

**FRs in scope:** FR-PAY-001, FR-PAY-002, FR-PAY-003, FR-PAY-004, FR-PAY-005, FR-PAY-007, FR-PAY-008, FR-PAY-010, FR-PAY-011, FR-BIL-001, FR-BIL-002, FR-BIL-003, FR-BIL-004, FR-BIL-005, FR-BIL-006, FR-BIL-008, FR-BIL-009, FR-BIL-012, FR-CSH-001, FR-CSH-002, FR-CSH-003, FR-CSH-004, FR-CSH-005, FR-CSH-006, FR-CSH-007, FR-CSH-008

R1 takes cash, external card terminals (approval code typed in) and manual MFS (bKash, Nagad) with a transaction ID. There are no gateway callbacks in R1. A paid check issues one VAT invoice from the register's gap-free series. Refunds need approval above the cashier's limit and always produce a credit note; voids are allowed only inside the open shift and before the invoice. The main adversary in this flow is an insider at the till.

## Data flow

```mermaid
flowchart LR
  subgraph LAN["Branch LAN: semi-trusted"]
    POS["POS register"]
    AG["Edge agent"]
    DR["Cash drawer"]
    TERM["External card terminal, not integrated"]
    MFS["Merchant MFS phone"]
  end
  subgraph CLOUD["Cloud VPC: trusted"]
    API["Payments, billing, cash"]
    DB[("PostgreSQL with RLS")]
  end
  subgraph ADMIN["Back office"]
    MGR["Manager verifying payments"]
  end
  TERM -.->|"approval code read by cashier"| POS
  MFS -.->|"TrxID read by cashier"| POS
  POS -->|"record payment, refund, void"| API
  POS -->|"offline: queued commands"| AG
  AG -->|"replay"| API
  AG -->|"drawer kick"| DR
  API --> DB
  MGR -->|"verify, approve refund"| API
```

## Assets and entry points

- **Assets:** payments (`pay.payment`, `pay.payment_verification`); refunds (`pay.refund`); invoices, series and credit notes (`bil.invoice`, `bil.invoice_series`, `bil.credit_note`); receipt print log (`bil.receipt_print_log`); shifts and cash movements (`csh.shift`, `csh.cash_movement`); the cash in the drawer.
- **Entry points:** `pay_recordPayment`, `pay_voidPayment`, `pay_listPaymentsToVerify`, `pay_verifyPayment`, `pay_requestRefund`, `pay_approveRefund`, `pay_completeRefund`, `bil_generateCheck`, `bil_splitCheck`, `bil_applyCheckDiscount`, `bil_reprintInvoice`, `bil_voidCheck`, `csh_openShift`, `csh_closeShift`, `csh_approveShiftVariance`, `csh_openDrawerNoSale`, `csh_recordPaidOut`, `csh_correctCashMovement`, `csh_closeBusinessDay`.

## Threats

| THR | STRIDE | Threat | Entry point / asset | L | I | Risk | Controls | Residual | Verified by |
|---|---|---|---|---|---|---|---|---|---|
| THR-PAY-01 | S | A cashier records a cash sale as MFS with an invented transaction ID and keeps the cash | `pay_recordPayment` · `pay.payment` | M | H | High | TrxID unique per provider and tenant (BR-PAY-008); format check; unverified MFS listed on "Payments to verify" until a manager verifies it against the statement (FR-PAY-007, `pay_verifyPayment`); `payments.payment.disputed` | Medium: found after the fact, at verification or reconciliation; tracked as R-202 | TC-PAY-007-01, TC-PAY-007-06, TC-PAY-007-51 |
| THR-PAY-02 | S | A card payment is recorded without a real terminal approval | `pay_recordPayment` · card details | M | M | Medium | Approval code required (FR-PAY-003); card total compared with the terminal settlement slip at shift close (FR-CSH-005) | Medium: the terminal is not integrated in R1, so the check is manual | TC-PAY-003-01, TC-CSH-005-06 |
| THR-PAY-03 | T | A payment command is replayed to capture twice or to confuse the balance | `pay_recordPayment` · `core.idempotency_record` | M | H | High | Idempotent by payment ID and key (BR-PAY-009); key reuse with a different amount rejected and audited; captures never exceed the balance (BR-PAY-005) | Low | TC-PAY-008-01, TC-PAY-008-03, TC-POS-006-03 |
| THR-PAY-04 | T | An issued invoice is changed, or invoice numbers are skipped to hide a sale | `bil.invoice` · `bil.invoice_series` | L | H | Medium | Issued invoices immutable, corrections are new documents (BR-BIL-009); gap-free series per register (BR-BIL-007); gaps raise `billing.invoice_number.exception_raised` | Low | TC-BIL-006-01, TC-BIL-005-04 |
| THR-PAY-05 | T | Cash movements are edited after the fact to hide a shortage | `csh.cash_movement` · `csh_correctCashMovement` | M | H | High | Movements immutable; corrections are opposite movements with a reason (BR-CSH-002); closed shifts are frozen (BR-CSH-005) | Low | TC-CSH-003-03, TC-CSH-005-03 |
| THR-PAY-06 | R | A cashier denies a refund, void or no-sale | `pay.refund` · `aud.audit_entry` | M | M | Medium | Audit committed atomically with the financial change (BR-AUD-002); reason codes required (BR-AUD-005); no-sales counted on X/Z | Low | TC-AUD-001-01, TC-CSH-004-02, TC-PAY-010-05 |
| THR-PAY-07 | R | A reprinted receipt is passed off as proof of a second sale | `bil_reprintInvoice` · `billing.receipt.printed` | M | M | Medium | Reprints marked COPY with a count and audited (BR-BIL-010) | Low | TC-BIL-009-01, TC-BIL-009-02 |
| THR-PAY-08 | I | A full card number is typed in and stored | `pay_recordPayment` | L | H | Medium | No PAN accepted or stored, last four digits at most (BR-PAY-004); no card data on devices | Low | TC-PAY-003-02, TC-SYN-001-03 |
| THR-PAY-09 | D | Day close is blocked on purpose by leaving shifts open or conflicts unresolved | `csh_closeBusinessDay` · `syn_resolveConflictCase` | L | M | Low | Blocking items are listed with owners (BR-CSH-007); conflicts resolvable by managers; open dine-in sessions carry over (BR-DIN-017) | Low | TC-CSH-008-05, TC-CSH-008-01 |
| THR-PAY-10 | E | A cashier approves their own refund or one above their limit | `pay_approveRefund` | M | H | High | Separation of duties and per-role limits (BR-PAY-012); approver must differ (BR-IAM-009) | Low | TC-PAY-010-02, TC-PAY-010-06 |
| THR-PAY-11 | E | A payment is voided after the invoice or after shift close to erase a sale | `pay_voidPayment` | M | H | High | Void only within the open shift and before the invoice (BR-PAY-014); online-only with approval above threshold | Low | TC-PAY-011-02, TC-PAY-011-03 |
| THR-PAY-12 | E | The drawer is opened without a sale, or cash paid out above the limit | `csh_openDrawerNoSale` · `csh_recordPaidOut` | M | M | Medium | No-sale needs `cash.drawer.no_sale` and a reason; paid-out above the threshold needs manager override (BR-CSH-003) | Low | TC-CSH-004-01, TC-CSH-003-02 |
| THR-PAY-13 | E | A cashier approves their own shift variance | `csh_approveShiftVariance` · `cash.shift.variance_approved` | M | M | Medium | Variance above threshold needs approval by someone else (BR-CSH-004) | Low | TC-CSH-005-02 |
