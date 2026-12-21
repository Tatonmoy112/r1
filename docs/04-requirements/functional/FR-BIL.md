# FR-BIL — Billing (Checks, Splits, Invoices, Receipts)

> Status: Baseline v1.2 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-PAY](FR-PAY.md) · [FR-PRC](FR-PRC.md) · [FR-DIN](FR-DIN.md) · [bangladesh-context](../../03-business-domain/bangladesh-context.md) · [06-split-bill-and-payment](../../05-workflows/06-split-bill-and-payment.md) · [ADR-009](../../11-adr/ADR-009-money-snapshots-append-only.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | Billing & Payments (billing part) |
| Owns | Check, CheckLine (allocation of whole order-item quantities to a check), Invoice, CreditNote, InvoiceSeries (per register), ReceiptPrintLog |
| Key principle | **A Check (bill) is separate from an Order. [Proposed]** One dining session can produce many orders (rounds) and many checks. One order can be split across checks, and one check can cover several orders. This supports "one table ≠ one order ≠ one bill ≠ one payment". |
| Depends on | Ordering (order items with price/tax snapshots), Pricing (calculator for check totals, rounding), Payments (payment allocation to checks), Configuration (templates, VAT registration), Integrations (fiscal device if required) |
| Out of scope | Platform subscription invoicing (FR-PLT-009); accounting ledger (integration FR-INT-010) |

Money is stored as integer minor units (poisha). Totals are computed by the shared calculator ([ADR-009](../../11-adr/ADR-009-money-snapshots-append-only.md)).

## 2. Requirements

### FR-BIL-001 — Generate check(s) for an order or dining session
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to produce a bill for a table's whole visit or for a single order, so that guests can pay what they consumed.
- **Details:**
  - Input: a dining session ID or an order ID. The system creates one check in state **OPEN** containing CheckLines that reference every non-voided, billable order item not yet allocated to another check.
  - Each line carries the snapshotted unit price, modifiers, discounts and tax.
  - Check-level charges (service charge FR-PRC-005, packaging FR-PRC-006) and order-level discounts are calculated by the Pricing calculator in the configured order (FR-PRC-004). Rounding follows FR-PRC-011.
  - New items added to the session after a check exists are **not** added automatically. The check shows an "unbilled items exist" warning and staff can add them **[Proposed]**.
  - Totals per check: subtotal, discounts, service charge, taxable base, VAT and supplementary duty per tax category, rounding adjustment, grand total, paid, balance.
- **Acceptance criteria:**
  - AC-1: Given a session with 2 orders and 5 items (1 voided), when a check is generated, then it contains the 4 non-voided items and the totals match the calculator.
  - AC-2: Given every item is already allocated to checks, when generating again, then the system reports that nothing is left to bill.
  - AC-3: Given a check is OPEN and a new round is added, then the floor view and check view show "unbilled items" until they are allocated.
  - AC-4: Given a user without `billing.check.create`, then generation is refused server-side.
- **Business rules:** BR-BIL-001, BR-BIL-002, BR-BIL-003
- **Depends on:** FR-PRC-012, FR-PRC-013, FR-DIN-003

### FR-BIL-002 — Split check: equal parts, by item, by seat, by custom amount
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER or CASHIER, I want to split a bill the way the guests ask, so that each guest pays their share.
- **Details:**
  - **No fractional quantities in R1** [Confirmed Q-251 · G-TAX]. There are two kinds of split:
    - **Item splits create separate checks** with whole quantities. They apply only to an OPEN check with **no captured payments**:
      1. **By item:** whole lines, or whole units of a multi-quantity line (e.g. 1 of 3 burgers), move to a target check. A unit is never divided.
      2. **By seat:** lines are grouped by seat number (FR-ORD-012). Lines without a seat go to a "shared" check.
    - **Amount splits stay on ONE check paid by several tenders** (split tender, FR-PAY-004):
      3. **Equal (N):** the balance is divided into N payment portions on the same check. Remainders in poisha go to the first portion (BR-BIL-004).
      4. **By custom amount:** guests pay chosen amounts against the same check until the balance is 0. A partially paid check can always continue this way.
    - One pizza shared by three guests is **one line, paid by three tenders**.
  - Every check created by an item split is recalculated by the calculator (service charge and VAT per check). The sum of the new checks equals the original total within the rounding rule.
  - Because amount splits never create checks, every check produces exactly **one invoice** when fully paid (FR-BIL-005, Q-262). A guest who leaves after paying a portion gets a payment slip, not a tax invoice; the invoice is issued once the balance reaches 0. **[Pending G-TAX — CR-003]** The tax advisor confirms at G-TAX that a per-portion payment slip without its own Mushak 6.3 is acceptable.
- **Acceptance criteria:**
  - AC-1: Given a check of ৳1,000.00, when split equally in 3, then the check stays a single check with three payment portions of ৳333.34, ৳333.33 and ৳333.33, and one invoice of ৳1,000.00 is issued after the third payment.
  - AC-2: Given seats 1–4 with items, when split by seat, then 4 checks are created with each seat's items, and service charge and VAT are recomputed per check.
  - AC-3: Given a check with a captured payment, when an item split is attempted, then it is rejected with the reason "check has payments; pay the remaining balance by split tender".
  - AC-5: Given a line with quantity 1, when a user tries to move a fraction of it (e.g. ⅓ of a pizza) to another check, then the action is not offered; the UI offers split tender instead.
  - AC-4: Given a split is undone (merge back) before any payment, then the original allocation is restored (FR-BIL-003).
- **Business rules:** BR-BIL-004, BR-BIL-005
- **Depends on:** FR-BIL-001, FR-ORD-012, FR-PRC-004, FR-PRC-011

### FR-BIL-003 — Combine orders/checks into one check
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to combine several checks or orders into one bill, so that one guest can pay for the group.
- **Details:** Only OPEN checks with no captured payments, in the same branch and business day, can be combined. Combining across dining sessions (e.g. two tables) requires `billing.check.merge_cross_session`.
- **Acceptance criteria:**
  - AC-1: Merging checks A (৳500) and B (৳300) produces one check of ৳800 after recalculation of service charge and tax. A and B become VOIDED with reference "merged into C".
  - AC-2: A merge involving a check with payments is rejected.
- **Business rules:** BR-BIL-005, BR-BIL-006
- **Depends on:** FR-BIL-001

### FR-BIL-004 — Print/reprint pre-bill (guest check)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER, I want to print the bill for guests to review before paying, so that they can check it.
- **Details:** The pre-bill is clearly marked "Guest check — not a tax invoice" **[Verify wording]**. It uses the branch template (FR-CFG-009) and the language chosen at print. Printing a pre-bill moves the dining session to BILL_REQUESTED (FR-BIL-010) if it is not already.
- **Acceptance criteria:**
  - AC-1: The pre-bill shows lines, discounts, charges, tax breakdown, total, and the table/order reference.
  - AC-2: Reprints are counted (FR-BIL-009).
- **Depends on:** FR-INT-001, FR-CFG-009

### FR-BIL-005 — VAT invoice (Mushak 6.3) with per-register sequential numbering
`Release: R1 · Priority: P0 · Status: [Confirmed Q-115 · G-TAX] [Confirmed Q-116 · G-TAX]`
- **Story:** As an ACCOUNTANT, I want a compliant VAT invoice for every completed sale, so that the business meets NBR requirements.
- **Details:**
  - When a check becomes **PAID**, exactly **one invoice per check** is **ISSUED** [Confirmed Q-262 · G-TAX], at the time of supply.
  - **Numbering — per-register invoice series** `<branch code>-<register code>-<sequence>` [Confirmed Q-116 · G-TAX] (BR-BIL-007, BR-BIL-012):
    - The sequence is gap-free per register. The paying POS register (the one that captures the payment that makes the check PAID) issues the number **at the moment of issue, online or offline**. Every guest therefore receives a **final** Mushak 6.3; there are **no provisional receipts and no number-at-sync**.
    - The counter is persisted on the device and mirrored to the edge agent. On re-pair, numbering resumes from max(cloud, agent, device). A lost counter starts a new sub-series (manager action, audited).
    - No reset by default; a yearly reset on 1 July (fiscal year) is available as configuration.
    - Fallback if G-TAX rejects per-register series: the edge agent becomes the single branch-series issuer (risk R-502). If an EFD/SDC is enabled (FR-BIL-011), the fiscal device number governs.
    - **[Pending G-TAX — CR-005]** A settlement without a paying register (a waiter capture, FR-WTR-010, or a write-off, FR-BIL-012) takes the next number of the **branch's default register series** (the active POS register with the lowest code, e.g. `DHK1-R1-…`). The cloud issues it ONLINE and the edge agent from its counter mirror in LAN_ONLY; a waiter device never issues numbers, so waiter captures are not possible in DEVICE_ONLY. After a lost counter that series continues as `<branch>-<register>-S<n>-<sequence>` (e.g. `DHK1-R1-S2-000001`).
    - Order numbers (kitchen and ticket display numbers, FR-SYN-006) are a separate series and never appear as the invoice number.
    - **[Pending G-TAX — CR-003]** Accepted design, to be confirmed by the tax advisor at G-TAX (APR-003): a lost counter starts a sub-series with the suffix `-S<n>` (e.g. `DHK1-R2-S2-000001`); the fiscal-year label can be part of the prefix; credit notes use one cloud-numbered series per branch; an offline duplicate number is stored and flagged for review, not rejected.
  - The invoice uses the **superset Mushak 6.3 template** [Confirmed Q-115 · G-TAX]:
    - supplier name, address and BIN
    - invoice number, issue date **and time**
    - buyer name, address and BIN: optional, required above a configurable value threshold ৳X (FR-BIL-008)
    - per line: description, quantity, unit price, value excluding VAT, VAT rate, VAT amount, SD amount
    - totals: value excluding VAT, VAT, SD, total including VAT
    - cash rounding, if any, as a separate "Rounding" line **after** the invoice total, outside the VAT base [Confirmed Q-155 · G-TAX]
  - The layout is versioned in templates (FR-CFG-009).
- **Acceptance criteria:**
  - AC-1: Given a check becomes PAID, then exactly one invoice is issued with the next sequence number of the paying register's series, and the number is never reused even if issuing is retried.
  - AC-2: Given a VAT-registered branch, then the invoice contains every field of the superset Mushak 6.3 checklist (maintained in [bangladesh-context](../../03-business-domain/bangladesh-context.md) §2).
  - AC-3: Given a sequence gap is detected (e.g. a crash), then an alert is raised and the gap is documented in the audit log with its reason.
  - AC-4: Given register R2 of branch DHK1 is offline, when it settles a check, then it prints a final invoice numbered `DHK1-R2-<next>` immediately; after reconnecting, the cloud accepts the number unchanged and flags any duplicate or gap for review.
  - AC-5: Given a POS device is re-paired after a reinstall, when it issues its next invoice, then the sequence continues from max(cloud, agent, device) for that register. If no counter can be recovered, a manager starts a new sub-series and the action is audited.
- **Business rules:** BR-BIL-007, BR-BIL-008
- **Depends on:** FR-ORG-002, FR-PRC-003, FR-SYN-006, NFR-AUD-001

### FR-BIL-006 — Issued invoices are immutable; corrections via credit note
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an AUDITOR, I want issued invoices never to change, so that financial records are trustworthy.
- **Details:** No update or delete of an Invoice or its lines is possible (enforced in the database and the API). A correction or refund creates a **CreditNote** in **Mushak 6.7** format that references the invoice, with its own sequence [Confirmed Q-206 · G-TAX]. Refunds (FR-PAY-010) trigger credit notes.
- **Acceptance criteria:**
  - AC-1: Any API attempt to modify an issued invoice returns 409/422, and the attempt is audited.
  - AC-2: A partial refund of ৳200 on invoice INV-100 creates a credit note for ৳200 (including the proportional VAT) referencing INV-100.
- **Business rules:** BR-BIL-009
- **Depends on:** FR-PAY-010, FR-AUD-001

### FR-BIL-007 — Digital receipt (SMS link / view page)
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want my receipt by SMS link, so that I don't need paper.
- **Acceptance criteria:**
  - AC-1: The link opens a read-only receipt page protected by an unguessable token that expires after a configurable period.
  - AC-2: The receipt is sent only with the customer's consent.
- **Depends on:** FR-NTF-002, FR-CUS-008

### FR-BIL-008 — Customer name/BIN on invoice on request
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a corporate customer, I want my company name and BIN on the invoice, so that I can claim VAT.
- **Details:** The buyer details can be entered before the invoice is issued. Buyer details are optional, but a configurable threshold ("required above ৳X") can make them mandatory [Confirmed Q-115 · G-TAX]. After issuing, changing them requires a credit note and re-issue. The BIN format is validated (13 digits; checksum **[Verify]**).
- **Acceptance criteria:**
  - AC-1: The buyer BIN entered at checkout appears on the issued invoice.
  - AC-2: An invalid BIN format is rejected with guidance.
  - AC-3: Given an issued invoice, when a manager changes the buyer name or BIN, then the system issues a Mushak 6.7 credit note for the full original invoice and a new invoice with the corrected buyer details and the next number in the register series. Both documents reference each other, and the action is audited (CAND-12).
  - AC-4: Given a buyer-details threshold of ৳X is configured, when a check above ৳X is paid without buyer details, then the cashier is prompted for them before the invoice is issued.
- **Depends on:** FR-BIL-005

### FR-BIL-009 — Receipt/invoice reprints are counted and audited
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an AUDITOR, I want every reprint recorded, so that duplicate receipts cannot be used for fraud.
- **Acceptance criteria:**
  - AC-1: Reprints are marked "COPY / প্রতিলিপি" and show the reprint count [Confirmed Q-115 · G-TAX].
  - AC-2: Each reprint writes an audit entry (user, device, time).
  - AC-3: Reprinting requires `billing.receipt.reprint`.
- **Business rules:** BR-BIL-010
- **Depends on:** FR-AUD-001

### FR-BIL-010 — Bill request from QR or waiter updates table state
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER, I want to see which tables asked for the bill, so that I can respond quickly.
- **Details:** A bill request from QR (FR-QR-011), the waiter app, or a pre-bill print moves the dining session OPEN → BILL_REQUESTED, and the floor shows the table as BILL_REQUESTED. Ordering more items moves the session back to OPEN **[Proposed]**.
- **Acceptance criteria:**
  - AC-1: A QR bill request shows the table as BILL_REQUESTED and notifies the assigned waiter (FR-NTF-001).
  - AC-2: A new round after the bill request reverts the session to OPEN and flags the existing check as having unbilled items.
- **Depends on:** FR-DIN-001, FR-DIN-008

### FR-BIL-011 — Fiscal device (EFD/SDC) adapter interface (R1) and integration (R2)
`Release: R1 (interface, disabled) · R2 (device integration) · Priority: P1 · Status: [Confirmed Q-205 · G-TAX]`
- **Story:** As an OWNER, I want my sales reported through the NBR-approved electronic fiscal device or sales data controller where the law requires it, so that the restaurant stays compliant.
- **Details:**
  - **R1** ships the **adapter interface, disabled**: the invoice-issuing path has a fiscal-submission port (FR-INT-013) so a device can be added without redesign. There is no device integration in R1 [Confirmed Q-008 · G-TAX].
  - **Pilot selection criterion:** the pilot is not on a highway (the March 2025 NBR mandate covers highway hotels and restaurants). If the pilot already has an NBR-issued EFD, it runs **in parallel** during the pilot: the cashier enters the sale on the EFD as well (dual entry, accepted risk R-503).
  - **R2** integrates the device or system confirmed at G-TAX. When enabled, each issued invoice is submitted through the adapter, the fiscal reference or QR is printed on the invoice, and the fiscal device number governs invoice numbering (FR-BIL-005). A failed submission is queued and retried; whether a sale may complete during a fiscal failure is set at G-TAX.
- **Acceptance criteria (R2, when enabled):**
  - AC-1: When enabled, every issued invoice has a fiscal submission record (SUBMITTED / CONFIRMED / FAILED).
  - AC-2: Failed submissions alert the branch manager and are retried until CONFIRMED.
- **Depends on:** FR-INT-013, FR-BIL-005

### FR-BIL-012 — Outstanding balance tracking per check with partial payments
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to see what remains due on each check, so that partial payments are never lost.
- **Details:** Balance = grand total − sum of CAPTURED (not VOIDED) payments allocated to the check. **Refunds after PAID do not reopen the check**; they create credit notes (FR-BIL-006), and reports net them separately (FR-RPT-005). Check state transitions: OPEN → PARTIALLY_PAID → PAID. **Write-off (CR-005):** when a guest leaves without paying in full (EC-017), a holder of `billing.check.write_off`, or a cashier with that holder's approval, writes off the whole remaining balance with a reason code of action type WRITE_OFF (`bil_writeOffCheck`, online only). The check becomes PAID, the invoice is issued for the full total from the branch's default register series (FR-BIL-005), and the written-off amount is reported as a loss, never as a payment or a discount **[Proposed · Q-158, G-ACCT]**. Overpayment is allowed only for cash (change is returned) or tips (FR-PAY-012).
- **Acceptance criteria:**
  - AC-1: Given ৳992.25 due, when ৳500 cash is captured, then the check is PARTIALLY_PAID with a balance of ৳492.25.
  - AC-2: Given the balance reaches 0, then the check is PAID, the invoice is issued (FR-BIL-005), and the session can settle.
  - AC-3: Given a payment is VOIDED, then the balance increases accordingly and the state moves back (PAID → PARTIALLY_PAID / OPEN) **only if no invoice was issued yet**. If an invoice was issued, a credit note is needed **[Proposed]**.
- **Business rules:** BR-BIL-002, BR-BIL-011
- **Depends on:** FR-PAY-004, FR-PAY-005, FR-PAY-011

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-BIL-001 | An order item quantity may be allocated across checks only in whole units, and total allocation never exceeds 100% of it; no fractional quantities in R1 | [Confirmed Q-251 · G-TAX] | FR-BIL-001, 002 |
| BR-BIL-002 | Check totals are always computed by the server-side calculator from snapshots; clients never submit totals | [Proposed] | FR-BIL-001, 012 |
| BR-BIL-003 | Voided items are never billable | [Proposed] | FR-BIL-001 |
| BR-BIL-004 | Equal-split rounding remainders (poisha) are assigned to the first payment portion | [Proposed] | FR-BIL-002 |
| BR-BIL-005 | Item/seat split and merge are allowed only on checks with zero captured payments; equal and amount splits are split tender on the same check | [Confirmed Q-251] | FR-BIL-002, 003 |
| BR-BIL-006 | Combining checks across dining sessions requires special permission | [Proposed] | FR-BIL-003 |
| BR-BIL-007 | Invoice numbers are sequential per register series (`<branch>-<register>-<seq>`), never reused; a gap requires a documented reason | [Confirmed Q-116 · G-TAX] | FR-BIL-005 |
| BR-BIL-008 | An invoice is issued exactly once per check, when the check becomes PAID | [Confirmed Q-262 · G-TAX] | FR-BIL-005 |
| BR-BIL-009 | Issued invoices and credit notes are immutable; corrections are new documents | [Proposed] | FR-BIL-006 |
| BR-BIL-010 | Any reprint is marked as a copy and audited | [Proposed] | FR-BIL-009 |
| BR-BIL-011 | A dining session can be SETTLED only when all its checks are PAID or VOIDED and no billable item is unallocated | [Proposed] | FR-BIL-012, FR-DIN-007 |
| BR-BIL-012 | The paying POS register issues the final invoice number from its own gap-free series at the moment of issue, online or offline; no provisional receipts; the counter is mirrored to the edge agent and resumes from max(cloud, agent, device) on re-pair; a lost counter starts an audited new sub-series; fallback single branch series issued by the edge agent; an enabled fiscal device's number governs | [Confirmed Q-116 · G-TAX] | FR-BIL-005, FR-SYN-006 |

## 4. Data touched
Check (id, tenant_id, branch_id, session_id?, status, totals snapshot, version), CheckLine (check_id, order_item_id, allocated whole quantity, amounts), Invoice (number, series_id, register_id, issued_at, buyer details, totals, template version, fiscal ref), CreditNote (Mushak 6.7), InvoiceSeries (branch_id, register_id, prefix, sub_series, next_seq, mirrored_at), ReceiptPrintLog.

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `billing.check.create` | CASHIER, WAITER, SUPERVISOR, BRANCH_MANAGER |
| `billing.check.split` | CASHIER, WAITER, SUPERVISOR |
| `billing.check.merge` | CASHIER, SUPERVISOR |
| `billing.check.merge_cross_session` | SUPERVISOR, BRANCH_MANAGER |
| `billing.check.void` | SUPERVISOR, BRANCH_MANAGER (reason required) |
| `billing.check.write_off` | BRANCH_MANAGER, OWNER (reason and approval required; CR-005) |
| `billing.prebill.print` | CASHIER, WAITER |
| `billing.receipt.reprint` | CASHIER, SUPERVISOR |
| `billing.invoice.view` | CASHIER, ACCOUNTANT, BRANCH_MANAGER, AUDITOR |
| `billing.credit_note.issue` | via refund flow (FR-PAY-010) only |

## 6. Open questions and resolved decisions
All answered 2026-12-21 (CR-001); each is confirmed at gate **G-TAX** before pilot go-live.
- **Q-204 (primary Q-116) — Answered:** offline pre-allocated ranges are not used for invoices. Each register has its own gap-free series and issues final numbers online or offline (BR-BIL-012).
- **Q-205 (primary Q-008) — Answered:** R1 has a disabled EFD/SDC adapter interface; device integration in R2; the pilot is not on a highway; an existing NBR EFD runs in parallel (dual entry).
- **Q-206 (with Q-115) — Answered:** superset Mushak 6.3 template, Mushak 6.7 credit notes, reprints marked "COPY / প্রতিলিপি", no numbering reset by default (1 July reset available as config).

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C10 and CR-C25 accepted, pending G-TAX | CR-003 / APR-007 |
| v1.2 | 2026-12-21 | CR-C28 write-off; CR-C31 default register series [Pending G-TAX] | CR-005 / APR-008 |
