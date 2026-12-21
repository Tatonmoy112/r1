# FR-PAY — Payments

> Status: Baseline v1.1 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-BIL](FR-BIL.md) · [FR-CSH](FR-CSH.md) · [FR-INT](FR-INT.md) · [state-machines](../../06-domain-model/state-machines.md) · [06-split-bill-and-payment](../../05-workflows/06-split-bill-and-payment.md) · [07-refund-void-cancel](../../05-workflows/07-refund-void-cancel.md) · [ADR-008](../../11-adr/ADR-008-uuidv7-idempotency.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | Billing & Payments (payments part) |
| Owns | PaymentMethod configuration, Payment, PaymentIntent (gateway session), PaymentAllocation (payment ↔ check), Refund, Tip, GiftCard (R3), GatewayCallbackInbox (with Integrations) |
| States | Payment: INITIATED → PENDING → CAPTURED; FAILED; CANCELLED; VOIDED. Refund: REQUESTED → APPROVED → COMPLETED \| FAILED; REJECTED. Order payment status is derived: UNPAID / PARTIALLY_PAID / PAID / PARTIALLY_REFUNDED / REFUNDED. |
| Depends on | Billing (checks), Cash & Shifts (cash payments attach to the open shift), Integrations (gateways, terminals), IAM (approvals), Sync (offline payments) |
| Out of scope | Storing card numbers (never: hosted gateways and external terminals only, NFR-SEC-003); acquiring/settlement banking |

Payment is the most failure-sensitive area. **Every payment command is idempotent** (client payment ID plus idempotency key). **Every external callback is deduplicated** by provider transaction ID (NFR-REL-002, NFR-REL-003).

## 2. Requirements

### FR-PAY-001 — Payment methods configurable per branch/channel
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want to choose which payment methods each branch and channel accepts, so that staff and customers see only valid options.
- **Details:**
  - Method types:
    - CASH
    - CARD_EXTERNAL (standalone terminal, recorded manually)
    - MFS_MANUAL (bKash/Nagad/Rocket merchant QR or number, recorded manually)
    - GATEWAY (SSLCommerz/bKash/Nagad, R2)
    - GIFT_CARD (R3)
    - CARD_INTEGRATED (R3)
    - COD (cash on delivery, R2 with delivery)
  - The R1 enum holds CASH, CARD_EXTERNAL, MFS_MANUAL and OTHER (GATEWAY in R2). COD, GIFT_CARD and CARD_INTEGRATED are reserved values, added to the enum by migration in their release [CR-003].
  - Each method has: display name (EN/BN), enabled channels, whether a reference is required, whether it is allowed offline, whether it opens the drawer, and its sort order.
  - Methods are filtered by entitlement and configuration (FR-CFG-004).
- **Acceptance criteria:**
  - AC-1: A method disabled for QR is not offered on the QR checkout.
  - AC-2: The server rejects a payment with a method not enabled for that branch and channel, even if a client submits it.
- **Business rules:** BR-PAY-001
- **Depends on:** FR-CFG-001, FR-CFG-008

### FR-PAY-002 — Cash payment with tendered amount and change
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to enter the cash tendered and see the change, so that cash handling is fast and correct.
- **Details:** Input: check ID, tendered amount, client payment ID. Output: a Payment CAPTURED for min(tendered, balance) and change = tendered − applied. Quick-tender buttons show common notes **[Verify BDT denominations]**. Cash rounding follows FR-PRC-011. The payment is linked to the device's open shift (FR-CSH-002) and the drawer kicks (FR-INT-002).
- **Acceptance criteria:**
  - AC-1: Given a balance of ৳992 and ৳1,000 tendered, then ৳992 is captured and ৳8 change is shown and printed.
  - AC-2: Given no open shift on this register, then the cash payment is refused with "open a shift first".
  - AC-3: Given the same client payment ID is submitted twice (retry), then exactly one payment exists (FR-PAY-008).
  - AC-4: Given the device is offline, then the cash payment is captured locally, queued, and later synced (FR-SYN-003).
- **Business rules:** BR-PAY-002, BR-PAY-003
- **Depends on:** FR-CSH-002, FR-PRC-011, FR-INT-002

### FR-PAY-003 — Card on external terminal recorded with reference/approval code
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to record a card payment taken on the bank's terminal, so that the sale is settled and can be reconciled.
- **Details:** The cashier takes the card on the standalone terminal, then records the amount, card type (optional), last 4 digits (optional, nothing more), and approval or reference code (required when configured). The payment is CAPTURED immediately (the terminal already approved it).
- **Acceptance criteria:**
  - AC-1: Given a required approval code is missing, then the payment is rejected.
  - AC-2: The system never accepts a full card number (input is validated to at most 4 digits).
  - AC-3: The card amount can be at most the balance (no cash-back).
  - AC-4: R1 card payments use the standalone bank terminal only **[Confirmed Q-006]**. Card type, last 4 digits and the approval code are recorded, and the shift's card total is reconciled against the terminal settlement slip at shift close (FR-CSH-005).
  - AC-5: **"Payments to verify" list (CAND-14).** Given a card payment recorded while the device was offline (FR-SYN-007), then after sync it appears on the branch's "Payments to verify" list until a user with `payments.payment.verify` confirms it against the terminal slip or marks it disputed; disputed items raise a conflict case (FR-SYN-009).
- **Business rules:** BR-PAY-004
- **Depends on:** FR-PAY-001, NFR-SEC-003

### FR-PAY-004 — Multiple payments/methods on one check
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to accept part in cash and part by bKash, so that guests can pay however they like.
- **Acceptance criteria:**
  - AC-1: Given a ৳1,500 balance, when ৳1,000 MFS and ৳500 cash are captured, then the check is PAID with two payment allocations.
  - AC-2: Each payment is listed separately on the invoice and receipt.
- **Business rules:** BR-PAY-005
- **Depends on:** FR-BIL-012

### FR-PAY-005 — Partial payments
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to accept a payment smaller than the balance, so that a guest can pay their part and leave.
- **Acceptance criteria:**
  - AC-1: The check moves to PARTIALLY_PAID and the remaining balance is visible everywhere (POS, waiter, floor).
  - AC-2: The dining session cannot close while any check has a balance (BR-BIL-011).
- **Depends on:** FR-BIL-012

### FR-PAY-006 — Online payment via hosted gateway checkout with verified callbacks
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want to pay online by card or MFS, so that I don't have to wait for staff.
- **Details:**
  1. The client asks the server to create a PaymentIntent (amount fixed by the server from the check or order balance).
  2. Payment status: INITIATED → (redirect or deep link to the gateway) → PENDING.
  3. Gateway IPN, webhook or callback → verify the signature, or validate by a server-to-server query to the gateway **[Verify per gateway]** → CAPTURED or FAILED.
  4. The browser return URL is **never** trusted as proof of payment.
  - Amount and currency mismatches are rejected and an alert is raised.
- **Acceptance criteria:**
  - AC-1: Given the customer closes the browser after paying, then the payment still becomes CAPTURED from the server callback or reconciliation (FR-PAY-009).
  - AC-2: Given a callback with an invalid signature, then it is rejected, logged and alerted; no state changes.
  - AC-3: Given a callback amount different from the intent amount, then the payment is flagged for review and not captured.
- **Business rules:** BR-PAY-006, BR-PAY-007
- **Depends on:** FR-INT-004, FR-INT-005, FR-INT-006, NFR-REL-003

### FR-PAY-007 — MFS (bKash/Nagad) payment recorded manually with transaction ID
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to record a bKash or Nagad payment the guest made to our merchant QR or number, so that MFS can be accepted from day one without an integration.
- **Details:** Input: provider, amount, provider transaction ID (TrxID), optional sender's last digits. The TrxID must be unique per provider and tenant (duplicate detection prevents one transfer being claimed twice). The payment is CAPTURED as "unverified" and reconciled later against the merchant statement (FR-PAY-017).
- **Acceptance criteria:**
  - AC-1: Given the TrxID "8N7A6B5C4D" is already recorded, when it is entered again, then it is rejected and shows the original payment.
  - AC-2: The TrxID format is validated per provider (pattern **[Verify]**).
  - AC-3: Unverified MFS payments appear in the reconciliation report until marked verified.
  - AC-4: **Offline MFS_MANUAL is allowed** **[Confirmed Q-209]** (per-tenant setting `payments.mfs_manual_offline_allowed`, default on): the merchant's bKash/Nagad phone still receives the confirmation over mobile data when the restaurant's internet is down. The TrxID is mandatory.
  - AC-5: **"Payments to verify" list (CAND-14).** Given an MFS_MANUAL payment recorded offline, then after sync it appears on the "Payments to verify" list (together with offline card payments, FR-PAY-003 AC-5) until verified with `payments.payment.verify` or `payments.mfs.verify`, or marked disputed.
- **Business rules:** BR-PAY-008
- **Depends on:** FR-PAY-001, FR-RPT-004

### FR-PAY-008 — Idempotent payment processing; duplicate callbacks/submissions applied once
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want retries, double-taps and repeated gateway callbacks never to create duplicate payments, so that money records are exact.
- **Details:**
  - Client commands carry `payment_id` (UUIDv7) and an `Idempotency-Key`. The server stores the key with a request hash and the response:
    - same key + same payload → the stored response is returned
    - same key + different payload → 409
  - Callbacks are stored in an inbox with a unique constraint `(provider, provider_txn_id, event_type)`. Processing is transactional and runs once.
- **Acceptance criteria:**
  - AC-1: The same capture command sent 3 times results in one CAPTURED payment.
  - AC-2: The same gateway callback received 5 times results in one state transition and one `PaymentCaptured` event.
  - AC-3: The idempotency key is reused with a different amount → 409 and an audit entry.
- **Business rules:** BR-PAY-009
- **Depends on:** NFR-REL-002, NFR-REL-003, FR-SYN-003

### FR-PAY-009 — Reconciliation job for pending/unknown gateway payments
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ACCOUNTANT, I want payments stuck in PENDING to be resolved automatically, so that customers are not charged without their order being confirmed.
- **Details:** A scheduled worker job queries the gateway's transaction status API for PENDING payments older than N minutes **[Proposed: 2 min, then backoff up to 24 h]**. Outcomes:
  - Captured at the gateway → CAPTURED, and the order flow continues.
  - Failed or expired → FAILED.
  - Captured, but the order can no longer be fulfilled (e.g. branch closed) → an automatic refund is initiated, plus an alert (compensation).
- **Acceptance criteria:**
  - AC-1: A payment captured at the gateway but whose callback was lost becomes CAPTURED within 5 minutes.
  - AC-2: Payments still unresolved after the maximum window are escalated to a manual review queue.
- **Business rules:** BR-PAY-010
- **Depends on:** FR-PAY-006, FR-INT-013

### FR-PAY-010 — Refunds (full, partial, item-based) with authorization and reason
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a SUPERVISOR, I want to refund a guest fully, partially or for specific items, with a reason, so that complaints are resolved and records stay correct.
- **Details:**
  - A refund is a separate entity: REQUESTED → APPROVED → COMPLETED | FAILED; or REJECTED.
  - It references the original Payment(s) and Invoice.
  - Refund destination: the original method (gateway refund API for GATEWAY, R2) or cash out of the current open shift. Refunds to MFS_MANUAL or CARD_EXTERNAL are recorded as completed manually with a reference.
  - Item-based refunds compute the amount, including proportional tax and charges, through the calculator.
  - A credit note is issued on COMPLETED (FR-BIL-006).
  - Approval thresholds per role (FR-IAM-006). Separation of duties: the requester cannot approve their own refund above the threshold (BR-PAY-012).
  - Inventory effect (R3) depends on whether the food was prepared (waste vs return).
- **Acceptance criteria:**
  - AC-1: Given an invoice of ৳1,000 paid by cash, when 1 item worth ৳250 (incl. VAT) is refunded in cash, then a refund of ৳250 is COMPLETED, cash out is recorded on the current shift, and a credit note of ৳250 is issued.
  - AC-2: Given a refund above the CASHIER limit, then manager override is required, and the requester cannot approve it.
  - AC-3: Given the total refunded would exceed the amount paid, then it is rejected.
  - AC-4: Given a gateway refund API fails, then the refund is FAILED, an alert is raised, and it can be retried or completed manually with a reference.
  - AC-5: Every refund requires a reason code (FR-AUD-003).
  - AC-6: Pilot default limits **[Confirmed Q-227]**: refunds are approved by a manager only (CASHIER may request); BRANCH_MANAGER approves up to **৳5,000**; above ৳5,000 needs OWNER, or a BRANCH_MANAGER whose refund limit the owner has raised.
  - AC-7: **No refunds are executed offline** **[Confirmed Q-160]** (CAND-16). Given the device is in LAN_ONLY or DEVICE_ONLY mode, when a refund is requested, then it is stored as a REQUESTED refund queued for sync; no cash leaves the drawer and no credit note is issued until it is approved and completed online.
- **Business rules:** BR-PAY-011, BR-PAY-012, BR-PAY-013
- **Depends on:** FR-BIL-006, FR-IAM-006, FR-CSH-003

### FR-PAY-011 — Void a payment before settlement / shift close
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to void a payment recorded by mistake (wrong method or amount) before the shift closes, so that I can correct errors without a refund.
- **Details:** Only a CAPTURED payment in the **current open shift** with **no invoice issued yet** may be VOIDED directly; otherwise the refund flow is used. A void requires a reason; above the threshold, approval. A voided cash payment reverses the expected drawer amount.
- **Acceptance criteria:**
  - AC-1: Given a cash payment captured 2 minutes ago and no invoice issued, when it is voided with a reason, then the check balance is restored and the expected cash decreases.
  - AC-2: Given the invoice was already issued or the shift is CLOSED, then a void is not allowed and the refund flow is offered.
- **Business rules:** BR-PAY-014
- **Depends on:** FR-BIL-012, FR-CSH-005

### FR-PAY-012 — Tips recording and distribution rules
`Release: R2 · Priority: P2 · Status: [Proposed]`
- **Story:** As a WAITER, I want tips recorded against my service, so that they are distributed fairly.
- **Acceptance criteria:**
  - AC-1: A tip is recorded separately from sales (not in net sales and not VAT-able **[Verify]**).
  - AC-2: Distribution rule options: individual or pooled by percentage. Detail when planned.
- **Depends on:** FR-RPT-007

### FR-PAY-013 — Prepayment before kitchen release (kiosk/online)
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want kiosk and online orders fired to the kitchen only after payment is confirmed, so that we don't cook unpaid food.
- **Acceptance criteria:**
  - AC-1: The order stays SUBMITTED (not fired) until its payment status is PAID.
  - AC-2: An unpaid order expires after T minutes and is CANCELLED automatically.
  - AC-3: If payment is captured after expiry, an automatic refund is initiated (FR-PAY-009).
- **Depends on:** FR-TKW-008, FR-KSK-005

### FR-PAY-014 — Reservation deposits
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As a HOST, I want to take a deposit for large reservations, so that no-shows are discouraged.
- **Acceptance criteria:**
  - AC-1: The deposit is applied to the session's final check.
  - AC-2: Forfeiture follows the reservation policy. Detail when planned.
- **Depends on:** FR-DIN-010

### FR-PAY-015 — Gift cards and store credit
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want to pay with a gift card or store credit, so that I can use prepaid value.
- **Acceptance criteria:**
  - AC-1: The balance is maintained as an append-only ledger.
  - AC-2: Gift card sale is a liability, not revenue **[Verify accounting treatment]**. Detail when planned.

### FR-PAY-016 — Integrated card terminal
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As a CASHIER, I want the card amount sent to the terminal automatically, so that keying errors are eliminated.
- **Acceptance criteria:**
  - AC-1: Terminal approval, decline and timeout are mapped to CAPTURED / FAILED / PENDING plus reconciliation. Vendor **[Open Q-207]**. Detail when planned.
- **Depends on:** FR-INT-008

### FR-PAY-017 — Gateway settlement reconciliation report
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As an ACCOUNTANT, I want to compare captured payments with gateway and MFS settlement statements, so that missing or extra settlements are detected.
- **Acceptance criteria:**
  - AC-1: Statements are imported (CSV/API **[Verify]**) and matched by provider transaction ID.
  - AC-2: Unmatched items are listed on both sides, with fees shown.
- **Depends on:** FR-PAY-007, FR-RPT-004

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-PAY-001 | The server validates the method against branch/channel configuration and the offline allow-list on every payment | [Proposed] | FR-PAY-001 |
| BR-PAY-002 | Cash payments require an open shift on the capturing register | [Proposed] | FR-PAY-002 |
| BR-PAY-003 | Captured cash is limited to the balance; any excess is change, never stored as overpayment | [Proposed] | FR-PAY-002 |
| BR-PAY-004 | No full card number (PAN) is ever accepted or stored; at most the last 4 digits | [Proposed] | FR-PAY-003 |
| BR-PAY-005 | The sum of captured payments allocated to a check never exceeds its grand total (tips excluded) | [Proposed] | FR-PAY-004 |
| BR-PAY-006 | Only server-verified gateway confirmations can capture a payment; browser redirects are informational | [Proposed] | FR-PAY-006 |
| BR-PAY-007 | Gateway amount and currency must match the intent exactly, otherwise review | [Proposed] | FR-PAY-006 |
| BR-PAY-008 | An MFS transaction ID is unique per provider within a tenant | [Proposed] | FR-PAY-007 |
| BR-PAY-009 | All payment commands are idempotent by payment ID + idempotency key; callbacks are deduplicated by provider transaction ID | [Proposed] | FR-PAY-008 |
| BR-PAY-010 | A payment captured for an order that can no longer be fulfilled triggers automatic refund compensation | [Proposed] | FR-PAY-009, 013 |
| BR-PAY-011 | Cumulative refunds per payment never exceed its captured amount | [Proposed] | FR-PAY-010 |
| BR-PAY-012 | A user may not approve their own refund or void above their limit (separation of duties). Exception: OWNER/BRANCH_MANAGER self-approval is allowed by default, audited and flagged `self_approved`; the tenant can switch it off (SoD-1) | [Confirmed Q-104] | FR-PAY-010, 011 |
| BR-PAY-013 | Every completed refund produces a credit note | [Proposed] | FR-PAY-010 |
| BR-PAY-014 | Direct void only applies within the open shift and before invoice issuance; otherwise refund | [Proposed] | FR-PAY-011 |
| BR-PAY-015 | Offline, only CASH, CARD_EXTERNAL and MFS_MANUAL (default on, configurable) are allowed; gateway methods are disabled; card and MFS payments recorded offline go to the "Payments to verify" list; refunds are queued, never executed offline | [Confirmed Q-209] | FR-SYN-007 |

## 4. Data touched
Payment (id UUIDv7, tenant_id, branch_id, check allocations, method, amount, currency, status, shift_id, device_id, provider refs, idempotency key, captured_at, verified flag), PaymentIntent, GatewayCallbackInbox, Refund (refs, amount, reason, approver, destination, status), CreditNote ref, Tip, GiftCard ledger (R3).

## 5. Permissions introduced

| Permission | Default role templates | Notes |
|---|---|---|
| `payments.payment.capture` | CASHIER, SUPERVISOR; WAITER only if the tenant enables it (default off, Q-210) | |
| `payments.payment.verify` | SUPERVISOR, BRANCH_MANAGER, ACCOUNTANT | "Payments to verify" list (offline card/MFS) |
| `payments.payment.void` | CASHIER (own shift, under limit), SUPERVISOR | reason required |
| `payments.refund.request` | CASHIER, SUPERVISOR, BRANCH_MANAGER | reason required |
| `payments.refund.approve` | BRANCH_MANAGER (≤ ৳5,000 pilot default), OWNER; SUPERVISOR only if given a refund limit (pilot default ৳0) | separation of duties; Q-227 |
| `payments.mfs.verify` | ACCOUNTANT, BRANCH_MANAGER | |
| `payments.method.configure` | ORG_ADMIN | |
| `payments.reconciliation.view` | ACCOUNTANT, OWNER, AUDITOR | |

## 6. Open questions and resolved decisions
- **Q-207:** Which card terminal vendors or acquiring banks do pilot clients use, and do they expose an integration SDK? (Affects R3 FR-PAY-016.)
- **Q-208 (→ Q-227) — Answered 2026-12-21:** refunds are manager-only; BRANCH_MANAGER up to ৳5,000; above → OWNER (or a manager with a raised refund limit).
- **Q-209 — Answered 2026-12-21:** MFS_MANUAL is allowed offline with a mandatory TrxID; the payment goes onto the "Payments to verify" list; per-tenant setting, default on.
- **Q-160 — Answered 2026-12-21:** no refunds are executed offline; they are queued as requests (FR-PAY-010 AC-7).

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C11 reserved payment methods (R2/R3) | CR-003 / APR-007 |
