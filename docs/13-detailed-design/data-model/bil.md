# BIL — Billing (schema `bil`)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · DDL: [sql/210_bil.sql](sql/210_bil.sql) · Related: [FR-BIL](../../04-requirements/functional/FR-BIL.md), [FR-PRC-011](../../04-requirements/functional/FR-PRC.md), [FR-SYN-006](../../04-requirements/functional/FR-SYN.md), [bangladesh-context §2](../../03-business-domain/bangladesh-context.md), [state-machines](../../06-domain-model/state-machines.md) (Check), [conceptual-erd §4.6](../../06-domain-model/conceptual-erd.md), [workflow 06](../../05-workflows/06-split-bill-and-payment.md), [ADR-009](../../11-adr/ADR-009-money-snapshots-append-only.md), [design-conventions](../design-conventions.md)

`bil` holds:
- **checks (bills)**: whole-unit allocations of order items, charges and billing-time discounts;
- **numbering series** for invoices (per register) and credit notes;
- **VAT invoices**: superset Mushak 6.3, with lines and tax lines;
- **credit notes**: Mushak 6.7;
- **review queue** for invoice-number anomalies;
- **print log** for pre-bills, invoices, credit notes and payment slips.

Invoices, credit notes, their lines and the print log are **append-only**.

## 1. ERD

```mermaid
erDiagram
  CHECK ||--|{ CHECK_LINE : allocates
  CHECK ||--o{ CHECK_CHARGE : "service / packaging / rounding"
  CHECK ||--o{ CHECK_DISCOUNT : "billing-time discount"
  CHECK_LINE |o--o{ CHECK_DISCOUNT : "line discount"
  CHECK |o--o{ CHECK : "split from / merged into"
  CHECK ||--o{ INVOICE : "issues (one, plus re-issues)"
  INVOICE_SERIES ||--o{ INVOICE : numbers
  INVOICE ||--|{ INVOICE_LINE : contains
  INVOICE ||--|{ INVOICE_TAX_LINE : "tax breakdown"
  INVOICE |o--o| INVOICE : "re-issue replaces"
  INVOICE ||--o{ CREDIT_NOTE : "corrected by"
  INVOICE_SERIES ||--o{ CREDIT_NOTE : numbers
  CREDIT_NOTE ||--|{ CREDIT_NOTE_LINE : contains
  INVOICE_SERIES ||--o{ INVOICE_NUMBER_EXCEPTION : "anomalies"
  CHECK ||--o{ RECEIPT_PRINT_LOG : "pre-bill prints"
  INVOICE ||--o{ RECEIPT_PRINT_LOG : "prints / copies"
```

Cross-context references are plain uuid columns:
- `ord.order`, `ord.order_item`, `ord.dining_session`;
- `csh.business_day`, `csh.register`;
- `pay.payment`, `pay.refund`;
- `prc` charge rules, promotions and tax categories;
- `syn` conflict cases.

FKs go to `org.branch`, `org.device`, `org.printer`, `org.edge_agent`, `iam.app_user` and `iam.approval`.

## 2. Tables

| Table | Tenant-scoped | Mutability | Purpose |
|---|---|---|---|
| `bil."check"` | tenant · RLS | mutable aggregate (version) | Bill: status, calculator totals, rounding, paid cache, buyer details, split/merge links |
| `bil.check_line` | tenant · RLS | insert + release | Whole-unit allocation of an order item with its price/tax snapshot |
| `bil.check_charge` | tenant · RLS | insert + release | Service charge, packaging, delivery fee, cash rounding adjustment |
| `bil.check_discount` | tenant · RLS | insert + release | Discount applied at billing time (who, reason, approval) |
| `bil.invoice_series` | tenant · RLS | mutable counter | Gap-free series: one per register for invoices; one cloud series per branch for credit notes |
| `bil.invoice` | tenant · RLS | **append-only** | Mushak 6.3 superset (or an unnumbered TRAINING_RECEIPT) |
| `bil.invoice_line` | tenant · RLS | **append-only** | Invoice line snapshot (ITEM or CHARGE) |
| `bil.invoice_tax_line` | tenant · RLS | **append-only** | VAT/SD per category and rate |
| `bil.credit_note` | tenant · RLS | **append-only** | Mushak 6.7 for refunds and buyer corrections |
| `bil.credit_note_line` | tenant · RLS | **append-only** | Credited lines |
| `bil.invoice_number_exception` | tenant · RLS | mutable (review) | GAP / DUPLICATE / COUNTER_LOST review queue |
| `bil.receipt_print_log` | tenant · RLS | **append-only** | Every print and reprint, with copy number |

`check` is a reserved word in SQL, so the table is always written as `bil."check"`. The API resource is `Check`.

## 3. Mapping from the conceptual model

| Conceptual (§4.6) | Physical | Note |
|---|---|---|
| CHECK (`subtotal`, `discount`, `charges`, `tax`, `rounding`, `total`, `paid`) | `bil."check"` | Adds `taxable_base`, `vat`/`sd` split, generated `payable_minor`, buyer fields (FR-BIL-008) and `paying_register_id` |
| CHECK_LINE (`alloc_qty` whole units, `amount`, `seat_no`) | `bil.check_line` | Full snapshot (gross, discount, net, VAT, SD, line total) and `released_at` instead of delete |
| CHECK_CHARGE (service/packaging/rounding) | `bil.check_charge` | ROUNDING_ADJUSTMENT kind, outside the VAT base, linked to the paying payment |
| (discount application) | `bil.check_discount` | Needed for the value-reduction report (FR-RPT-005) |
| INVOICE (`invoice_no`, `register_id`, `issued_at`, `tax_breakdown_snapshot`) | `bil.invoice` + `bil.invoice_line` + `bil.invoice_tax_line` | Tax breakdown as relational rows (source of the Mushak 9.1 summary) |
| INVOICE_SERIES (`prefix`, `sub_series`, `next_seq`, `mirrored_at`) | `bil.invoice_series` (`last_issued_seq`, `mirrored_seq`, `issuer_kind`, `document_type`, `period_label`) | Also numbers credit notes and the R-502 / EFD fallbacks |
| CREDIT_NOTE (`credit_no`, `amount`, `reason`) | `bil.credit_note` + `bil.credit_note_line` | Mushak 6.7 with its own series |
| ReceiptPrintLog (FR-BIL scope) | `bil.receipt_print_log` | Pre-bill, invoice, credit note, payment slip |
| (number review, FR-BIL-005 AC-3/4) | `bil.invoice_number_exception` | New: needed to accept offline numbers as facts |

## 4. Design notes

### 4.1 Invoice numbering (Q-116, BR-BIL-012)
- **Series per register.**
  - Each POS register has one ACTIVE `INVOICE` series (`uq_invoice_series_register_active`) with the prefix `<branch code>-<register code>`. The printed number is `prefix-<zero-padded seq>`, e.g. `DHK1-R2-000123`.
  - `uq_invoice_series_number_space` keeps every prefix, sub-series and period unique within the tenant.
- **Issue at the paying register, online or offline.**
  - The payment that makes the check PAID determines `paying_register_id`. In the same transaction the device or the API takes the next number:
    - online: the API takes it under a row lock on the series;
    - offline: the device takes it from its persisted counter, mirrored to the edge agent.
  - The invoice is always final; there are no provisional numbers.
- **Sync accepts facts.**
  - An offline invoice arrives with its number. The cloud stores it unchanged and raises `last_issued_seq` to the maximum.
  - If numbers are missing in between, the service opens a **GAP** exception. It becomes AUTO_RESOLVED when the missing invoices arrive.
  - If the number already exists (e.g. a device restored from an old backup), the invoice is still stored, with `is_number_conflict = true`. This exempts it from `uq_invoice_series_seq` / `uq_invoice_no`, and a **DUPLICATE** exception opens. Online issue never sets the flag (SI-BIL-05).
  - Every exception alerts the manager and needs an explanation to close. Exceptions from an offline replay also open a sync conflict case, which blocks day close.
- **Re-pair and lost counter.**
  - On re-pair, numbering resumes from max(`last_issued_seq`, `mirrored_seq`, device counter).
  - If no counter can be recovered, a manager closes the series with `COUNTER_LOST` and starts sub-series *n + 1*. This requires `started_reason`, `started_by_user_id` and an approval, and opens a COUNTER_LOST exception.
  - The printed prefix of a later sub-series gets `-S<n>`, e.g. `DHK1-R2-S2-000001`.
- **Fiscal year reset.** Off by default (Q-206). When configured, the series closes with `FISCAL_YEAR_RESET` on 1 July, and the next series carries `period_label` (`2026-27`) in its prefix.
- **Fallbacks.**
  - `EDGE_AGENT`: a single branch series issued by the agent, if G-TAX rejects per-register series (R-502).
  - `FISCAL_DEVICE`: R2, when an EFD/SDC governs numbering.
- **Credit notes.** One `CLOUD` series per branch, prefix `<branch code>-CN`. Refunds complete online only (Q-160), so the cloud always numbers them gap-free.
- **Training.** Training checks produce an invoice row with `document_form = TRAINING_RECEIPT` and no series, seq or number (`chk_invoice_training`). The legal series is never touched (FR-PLT-016).

### 4.2 One invoice per check, split tender (Q-262, Q-251)
- Item and seat splits create **new checks**, only while the check has no captured payment. Allocations are whole units only:
  - `alloc_qty` is an integer;
  - `uq_check_line_item_active` allows one active line per item and check;
  - across checks, Σ `alloc_qty` ≤ the item quantity (SI-BIL-01).
- Equal and custom-amount splits are **split tender** on one check: several `pay.payment` rows. Equal portions carry `split_portion_no`/`count`, and the remainder poisha go to portion 1 (BR-BIL-004).
- `uq_invoice_check_reissue (check_id, reissue_no)` gives exactly one original invoice per check. A buyer-details correction (FR-BIL-008 AC-3) issues a full Mushak 6.7 credit note (`reason_kind = BUYER_CORRECTION`, `replacement_invoice_id`) plus a re-issue (`reissue_no + 1`, `replaces_invoice_id`) with the next register number.
- A guest who pays one portion and leaves gets a **payment slip** (`receipt_print_log.document_type = PAYMENT_SLIP`), not an invoice.

### 4.3 Totals and rounding (ADR-009, Q-113, Q-155)
- Check totals come from the calculator only (BR-BIL-002). The row enforces the arithmetic:
  - `total = subtotal − discount + charges + vat + sd`;
  - `payable = total + rounding`;
  - status ⇔ `paid_minor` (OPEN = 0, PARTIALLY_PAID between, PAID = payable, VOIDED = 0 + reason).
- Cash rounding is a `ROUNDING_ADJUSTMENT` charge linked to the cash payment that applied it. It is never in the VAT base. On the invoice it appears as `rounding_minor`, printed after the total.
- Lines and charges are **released, not edited**, when checks are split, merged or recalculated, so history stays visible. `app_runtime` has no DELETE.

### 4.4 Immutability and corrections
- Invoice, invoice lines, tax lines, credit notes, credit-note lines and the print log carry `core.forbid_update_delete()`, and UPDATE is revoked. 990_hardening also blocks TRUNCATE.
- A PAID check is never edited; refunds produce credit notes in `bil` and refunds in `pay`.
- `paid_minor` is a cache of captured, not-voided payments, maintained in the payment transaction. A refund never reduces it (FR-BIL-012).

## 5. Service-enforced invariants

| # | Invariant | Rule |
|---|---|---|
| SI-BIL-01 | Σ active `check_line.alloc_qty` per order item ≤ the item quantity (ord); allocation only in whole units | BR-BIL-001 |
| SI-BIL-02 | Voided order items are never allocated; voiding an item before payment releases its lines (`ITEM_VOIDED`) | BR-BIL-003 |
| SI-BIL-03 | Check totals equal the calculator's output over active lines, charges and discounts at `calculated_at` (`subtotal` = Σ gross, `discount` = Σ line discounts, `charges` = Σ non-rounding charges, `vat`/`sd` = Σ lines + charges, `rounding` = Σ rounding charges) | BR-BIL-002, FR-PRC-011 |
| SI-BIL-04 | Item/seat split, merge and void only with zero captured payments; merging across sessions needs `billing.check.merge_cross_session` | BR-BIL-005, BR-BIL-006 |
| SI-BIL-05 | Online issue takes `last_issued_seq + 1` under a row lock; `is_number_conflict` is set only when an offline fact collides on sync, and opens a DUPLICATE exception | BR-BIL-007, BR-BIL-012 |
| SI-BIL-06 | Exactly one original invoice, issued in the transaction that makes the check PAID, numbered from the series of `paying_register_id`; never for training | BR-BIL-008, Q-262 |
| SI-BIL-07 | Invoice totals equal the check totals at issue; Σ invoice lines = `value_excl_vat`/`vat`/`sd` | FR-BIL-005 |
| SI-BIL-08 | Σ `invoice_tax_line.tax_minor` per component = `invoice.vat_minor` / `sd_minor` | FR-RPT-006 |
| SI-BIL-09 | Σ credit-note lines = credit-note totals | FR-BIL-006 |
| SI-BIL-10 | Σ credit notes of an invoice ≤ its `total_incl_vat_minor`; a BUYER_CORRECTION credit note is for the full amount | FR-BIL-006, FR-BIL-008 |
| SI-BIL-11 | Buyer details are required before issue when the check total exceeds `billing.buyer_details_threshold`; BIN is 13 digits (checksum [Verify]) | FR-BIL-008 |
| SI-BIL-12 | Every gap, duplicate or lost counter opens an exception, alerts the manager and is audited; EXPLAINED needs an explanation | FR-BIL-005 AC-3 |
| SI-BIL-13 | A new sub-series starts only after the previous one is CLOSED (COUNTER_LOST), with manager approval | BR-BIL-012 |
| SI-BIL-14 | Reprints (`copy_no ≥ 1`) need `billing.receipt.reprint`, print "COPY / প্রতিলিপি" with the count and write an audit entry | BR-BIL-010 |
| SI-BIL-15 | A dining session is SETTLED only when all its checks are PAID or VOIDED and no billable item is unallocated (checked with ord) | BR-BIL-011 |
| SI-BIL-16 | Printing a pre-bill moves the session to BILL_REQUESTED (via ord) | FR-BIL-004, FR-BIL-010 |
| SI-BIL-17 | A voided payment re-opens the check (PAID → PARTIALLY_PAID/OPEN) only if no invoice was issued; otherwise a credit note is required | FR-BIL-012 AC-3 |
| SI-BIL-18 | `is_training` on the check, lines and documents equals the branch operating mode at write time | FR-PLT-016 |

## 6. Indexes, retention and partitioning

| Table | Indexes beyond PK/unique | Retention | Partitioning |
|---|---|---|---|
| `check` | `ix_check_session`, `ix_check_order` (partial), `ix_check_open` (partial), `ix_check_business_day` | ≥ 6 years (Q-118) | Candidate for yearly partitioning at scale |
| `check_line` | `uq_check_line_item_active`, `ix_check_line_check`, `ix_check_line_order_item` (partial, active) | ≥ 6 years | with `check` |
| `check_charge`, `check_discount` | `ix_*_check` (partial, active) | ≥ 6 years | none |
| `invoice_series` | `uq_invoice_series_number_space`, `uq_invoice_series_register_active`, `uq_invoice_series_branch_active` (partial) | Life of tenant | none |
| `invoice` | `uq_invoice_series_seq`, `uq_invoice_no`, `uq_invoice_replaces` (partial), `ix_invoice_business_day`, `ix_invoice_branch_issued` | ≥ 6 years; no deletion in R1 | Candidate for yearly range partitioning on `issued_at` |
| `invoice_line`, `invoice_tax_line` | PK/unique only | ≥ 6 years | with `invoice` |
| `credit_note` | `uq_credit_note_series_seq`, `uq_credit_note_no`, `uq_credit_note_refund` (partial), `ix_credit_note_invoice`, `ix_credit_note_business_day` | ≥ 6 years | none |
| `invoice_number_exception` | `ix_invoice_number_exception_open` (partial) | ≥ 6 years | none |
| `receipt_print_log` | `uq_receipt_print_log_copy` (expression) | ≥ 6 years | Candidate for yearly partitioning |

## 7. Events (input to D-04)

| Event | When | Payload essentials |
|---|---|---|
| `billing.check.opened` / `.updated` / `.partially_paid` / `.paid` / `.voided` | Check lifecycle (baseline names) | check id, session/order, status, totals (Money), unbilled-items flag |
| `billing.check.split` / `.merged` (new) | Item/seat split, merge | source and target check ids, moved order items and quantities |
| `billing.invoice.issued` | Invoice row inserted | number, series, register, issued_at, totals, tax lines, connectivity mode, training flag (training is never projected) |
| `billing.credit_note.issued` | Credit note row inserted | number, invoice ref, reason kind, refund ref, totals |
| `billing.invoice_number.exception_raised` / `.exception_resolved` (new) | GAP / DUPLICATE / COUNTER_LOST | series, kind, seq range, invoice id |
| `billing.receipt.printed` (new; reprints only, for audit and notification) | `copy_no ≥ 1` | document type and id, copy number, user, device |
