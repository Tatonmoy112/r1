# PAY — Payments (schema `pay`)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · DDL: [sql/220_pay.sql](sql/220_pay.sql) · Related: [FR-PAY](../../04-requirements/functional/FR-PAY.md), [FR-SYN-007](../../04-requirements/functional/FR-SYN.md), [state-machines](../../06-domain-model/state-machines.md) (Payment, Refund), [conceptual-erd §4.6](../../06-domain-model/conceptual-erd.md), [workflow 06](../../05-workflows/06-split-bill-and-payment.md), [workflow 07](../../05-workflows/07-refund-void-cancel.md), [ADR-008](../../11-adr/ADR-008-uuidv7-idempotency.md), [ADR-009](../../11-adr/ADR-009-money-snapshots-append-only.md), [design-conventions](../design-conventions.md)

`pay` holds:
- the **payment methods** a tenant accepts, enabled per branch;
- **payments**: immutable facts, with status events and verification records;
- **refunds**: immutable requests, with allocations to payments, refunded items and status events.

No card number is ever stored (BR-PAY-004, NFR-SEC-003).

## 1. ERD

```mermaid
erDiagram
  PAYMENT_METHOD ||--o{ PAYMENT_METHOD_BRANCH : "enabled at"
  PAYMENT_METHOD ||--o{ PAYMENT : "tendered as"
  PAYMENT ||--|{ PAYMENT_STATUS_EVENT : "state history"
  PAYMENT ||--o{ PAYMENT_VERIFICATION : "verified / disputed"
  REFUND ||--|{ REFUND_ALLOCATION : "reverses"
  PAYMENT ||--o{ REFUND_ALLOCATION : "refunded by"
  REFUND ||--o{ REFUND_ITEM : "items"
  REFUND ||--|{ REFUND_STATUS_EVENT : "state history"
```

Cross-context references are plain uuid columns:
- `bil.check`, `bil.invoice`, `bil.invoice_line`, `bil.credit_note`;
- `csh.shift`, `csh.register`, `csh.business_day`, `csh.cash_movement`;
- `ord.order_item`;
- the `intg` webhook inbox and `syn` conflict cases.

FKs go to `org.branch`, `org.device`, `iam.app_user`, `iam.approval` and `plt.tenant`.

## 2. Tables

| Table | Tenant-scoped | Mutability | Purpose |
|---|---|---|---|
| `pay.payment_method` | tenant · RLS | mutable | Method type, provider, EN/BN name, channels, reference required, offline allowed, drawer kick |
| `pay.payment_method_branch` | tenant · RLS | mutable | Branch enablement (optional channel narrowing) |
| `pay.payment` | tenant · RLS | **append-only** | One tender against one check |
| `pay.payment_status_event` | tenant · RLS | **append-only** | Payment state transitions; current = highest `seq` |
| `pay.payment_verification` | tenant · RLS | **append-only** | VERIFIED / DISPUTED for MFS and offline card payments |
| `pay.refund` | tenant · RLS | **append-only** | Refund request (full, partial, item) |
| `pay.refund_allocation` | tenant · RLS | **append-only** | Split of a refund over the original payments |
| `pay.refund_item` | tenant · RLS | **append-only** | Refunded invoice lines and quantities |
| `pay.refund_status_event` | tenant · RLS | **append-only** | Refund state transitions; current = highest `seq` |

## 3. Mapping from the conceptual model

| Conceptual (§4.6) / FR-PAY scope | Physical | Note |
|---|---|---|
| PaymentMethod configuration | `pay.payment_method` + `pay.payment_method_branch` | Canonical types CASH, CARD_EXTERNAL, MFS_MANUAL, GATEWAY (R2), OTHER. GIFT_CARD, CARD_INTEGRATED (R3) and COD need a CR to add enum values. |
| PAYMENT (`method`, `status`, `amount`, `tendered`, `change`, `external_ref`, `idempotency_key`, `captured_at`) | `pay.payment` + `pay.payment_status_event` | Status moved to events. `external_ref` is split into `approval_code`/`terminal_ref` (card) and `provider_txn_id` (MFS/gateway). `idempotency_key` = `command_id`. |
| PaymentAllocation (payment ↔ check) | `pay.payment.check_id` | R1: one payment pays one check. A many-to-many allocation table is deferred to R2 order prepayment (§4). |
| "verified flag" (FR-PAY data touched) | `pay.payment.is_verification_required` + `pay.payment_verification` | Append-only verification instead of a mutable flag |
| REFUND (`amount`, `reason`, `status`, `approved_by`) | `pay.refund` + `pay.refund_status_event` (+ `iam.approval`) | Approver comes from `iam.approval`, including the self-approval flag |
| (refund ↔ payments, items) | `pay.refund_allocation`, `pay.refund_item` | "References the original Payment(s)" (FR-PAY-010) |
| PAYMENT_INTENT, GatewayCallbackInbox | — | R2 (§4); the callback inbox is in `intg` (G4) |
| Tip | `pay.payment.tip_minor` (0 in R1) | Tip distribution is R2 |

## 4. Design notes

### 4.1 Status pattern (design-conventions §1.8)
`pay` uses **immutable fact + status-event rows**, for both payments and refunds:
- **Payment rows never change.**
  - Synchronous methods (cash, external card, manual MFS) are written with a single `CAPTURED` event (`seq = 1`, `from_status` NULL). The state machine's INITIATED → CAPTURED step collapses because nothing can happen between them.
  - Gateway payments (R2) start at `INITIATED`.
- **Allowed transitions are a CHECK** (`chk_payment_status_event_transition`):
  - INITIATED → PENDING | CAPTURED | CANCELLED;
  - PENDING → CAPTURED | FAILED | CANCELLED;
  - CAPTURED → VOIDED;
  - FAILED → CAPTURED, only from a supervisor-approved reconciliation case.
- **Each status is reached at most once** (`uq_payment_status_event_status`). The unique `(payment_id, seq)` makes concurrent writers conflict instead of interleaving.
- **Refunds.** REQUESTED → APPROVED | REJECTED; APPROVED → COMPLETED | FAILED; FAILED → APPROVED (retry). Only one COMPLETED is allowed (`uq_refund_status_event_completed`).
- **Current status** is the row with the highest `seq`, read through `ix_*_status_event_* (…, seq desc)`. The API exposes it as `status`. No mutable status column exists, so there is a single source of truth.

### 4.2 Split tender
A check is settled by any number of payments, each with its own method, so one guest can pay part in cash and part by bKash (FR-PAY-004).
- An equal split in N stores `split_portion_no`/`split_portion_count` on each payment, for the slip and the invoice. The remainder poisha go to portion 1 (BR-BIL-004).
- Σ captured, not-voided payment amounts never exceed the check's payable amount (BR-PAY-005). The service enforces this under a lock on the check, and `bil."check".chk_check_paid` is the backstop.
- Cash `amount_minor` is the applied amount. `change_minor = tendered − amount` (CHECK), so overpayment is never stored (BR-PAY-003).

### 4.3 Payment verification (Q-209, CAND-14)
- `is_verification_required` is set at capture:
  - always for MFS_MANUAL (`chk_payment_mfs`);
  - for CARD_EXTERNAL when the device was not ONLINE (`chk_payment_card_offline`).
- **Payments to verify** (FR-PAY-003/007 AC-5) = required, captured with `connectivity_mode <> 'ONLINE'`, and no VERIFIED row. The **reconciliation report** (FR-RPT-004) lists every unverified MFS payment, online or offline. Both lists use `ix_payment_to_verify`.
- Verification is an append-only `pay.payment_verification` row:
  - **VERIFIED** (once, `uq_payment_verification_verified`) with the evidence (terminal slip, MFS statement, merchant app);
  - **DISPUTED** with a note and the conflict case it raised (FR-SYN-009), which blocks day close until resolved.

### 4.4 Duplicates, idempotency and PAN safety
- `id` = client payment id (UUIDv7) and `command_id` = Idempotency-Key, unique per tenant. An offline replay or a double tap yields one payment (FR-PAY-008).
- `uq_payment_provider_txn (provider, provider_txn_id)` rejects a reused bKash/Nagad TrxID within the tenant (BR-PAY-008). Training rows are excluded, so practice entries cannot block real ones.
- `card_last4` allows exactly 4 digits. `approval_code` rejects any run of 12 or more digits, so a pasted PAN cannot be stored (BR-PAY-004).

### 4.5 Offline rules (BR-PAY-015, Q-160)
- GATEWAY payments require ONLINE (`chk_payment_gateway`).
- Refunds recorded offline exist only as REQUESTED (`refund.connectivity_mode` records the mode). Every later transition must be ONLINE (`chk_refund_status_event_online`): no cash leaves the drawer and no credit note is issued offline.

### 4.6 Refund completion
COMPLETED carries the Mushak 6.7 `credit_note_id` issued by `bil` in the same transaction (BR-PAY-013), plus:
- for cash, the OPEN shift and the `CASH_REFUND` movement in `csh`;
- for MFS/card completed outside the system, a manual reference.

Approval comes from `iam.approval`, holding `payments.refund.approve` within the approver's limit (pilot: BRANCH_MANAGER ≤ ৳5,000, above that OWNER; Q-227), or from a configured auto-approval below a threshold.

### 4.7 R2 reserved: PaymentIntent and allocations
Gateway checkout (FR-PAY-006/009/013) adds `pay.payment_intent`:
- provider session, amount fixed by the server, expiry, status;
- verified callbacks deduplicated in the `intg` inbox, linked from `payment_status_event.callback_inbox_id`.

Kiosk/online prepayment before a check exists adds `pay.payment_allocation` (payment ↔ check or order). R1 columns are already compatible: `method_type = 'GATEWAY'`, `provider`, `provider_txn_id`, `source = 'GATEWAY_CALLBACK' | 'RECONCILIATION'`.

## 5. Service-enforced invariants

| # | Invariant | Rule |
|---|---|---|
| SI-PAY-01 | The method is active, enabled for the branch and channel, entitled, and (offline) on the allow-list | BR-PAY-001, BR-PAY-015 |
| SI-PAY-02 | A CASH payment's `shift_id` is the OPEN shift of the capturing device's register | BR-PAY-002 |
| SI-PAY-03 | Σ CAPTURED − VOIDED amounts per check ≤ payable (tips excluded); `bil."check".paid_minor` is updated in the same transaction | BR-PAY-005, FR-BIL-012 |
| SI-PAY-04 | `is_verification_required` is set for every MFS_MANUAL payment and for every card payment captured while not ONLINE | FR-PAY-003/007, CAND-14 |
| SI-PAY-05 | The approval code is required when `payment_method.is_reference_required`; the TrxID matches the provider pattern ([Verify]) | FR-PAY-003, FR-PAY-007 |
| SI-PAY-06 | A VOIDED event only for a CAPTURED payment whose shift is still OPEN and whose check has no invoice; above the limit it needs an approval; cash voids write a CASH_SALE_VOID movement | BR-PAY-014, FR-PAY-011 |
| SI-PAY-07 | `payment_status_event.seq` = previous max + 1 for the payment (no gaps) | §4.1 |
| SI-PAY-08 | Σ `refund_allocation.amount_minor` = `refund.amount_minor`; for ITEM refunds Σ `refund_item.amount_minor` = `refund.amount_minor` | FR-PAY-010 |
| SI-PAY-09 | Per payment, Σ allocations of non-REJECTED refunds ≤ its captured amount | BR-PAY-011 |
| SI-PAY-10 | The approver differs from the requester unless self-approval is allowed (flagged in `iam.approval`) and the amount is within the approver's refund limit | BR-PAY-012, Q-104, Q-227 |
| SI-PAY-11 | COMPLETED issues exactly one credit note and, for cash, a CASH_REFUND movement on an OPEN shift | BR-PAY-013 |
| SI-PAY-12 | A refund is requested only against an issued invoice of the same check; before issue, a void is used | BR-PAY-014 |
| SI-PAY-13 | A DISPUTED verification raises a sync conflict case; a payment is VERIFIED at most once | CAND-14 |
| SI-PAY-14 | `is_training` equals the branch operating mode at write time; training payments never reach reports | FR-PLT-016 |

## 6. Indexes, retention and partitioning

| Table | Indexes beyond PK/unique | Retention | Partitioning |
|---|---|---|---|
| `payment_method` | `uq_payment_method_code` | Life of tenant (archived) | none |
| `payment` | `uq_payment_command`, `uq_payment_provider_txn` (partial), `ix_payment_check`, `ix_payment_shift` (partial), `ix_payment_business_day`, `ix_payment_to_verify` (partial) | ≥ 6 years (Q-118) | Candidate for yearly range partitioning on `occurred_at` |
| `payment_status_event` | `uq_payment_status_event_seq`, `uq_payment_status_event_status`, `ix_payment_status_event_payment` | ≥ 6 years | with `payment` |
| `payment_verification` | `uq_payment_verification_verified` (partial), `ix_payment_verification_payment` | ≥ 6 years | none |
| `refund` | `uq_refund_command`, `ix_refund_check`, `ix_refund_invoice` | ≥ 6 years | none |
| `refund_allocation` | `ix_refund_allocation_payment` | ≥ 6 years | none |
| `refund_status_event` | `uq_refund_status_event_seq`, `uq_refund_status_event_completed` (partial), `ix_refund_status_event_refund` | ≥ 6 years | none |

## 7. Events (input to D-04)

The baseline names payment and refund events under `billing.` (state-machines). Design-conventions §3 makes the event prefix follow the owning context (`payments`). The baseline also already mixes the two (`payments.refund.approved` next to `billing.refund.rejected`). Proposed renames for the event catalog §Renames:

| Proposed event | Baseline name | When |
|---|---|---|
| `payments.payment.initiated` / `.pending` (R2) | `billing.payment.initiated` / `.pending` | Gateway payment created / redirected |
| `payments.payment.captured` | `billing.payment.captured` | CAPTURED event (payload: method, amount, check, shift, connectivity, verification required) |
| `payments.payment.failed` / `.cancelled` (R2) | `billing.payment.failed` / `.cancelled` | Gateway outcome |
| `payments.payment.voided` | `billing.payment.voided` | VOIDED event (reason, approval) |
| `payments.payment.verified` / `.disputed` (new) | — | Verification row |
| `payments.refund.requested` / `.approved` / `.rejected` / `.completed` / `.failed` | `billing.refund.*` / `payments.refund.approved` | Refund transitions (`completed` carries the credit note id) |
