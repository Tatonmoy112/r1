# CSH — Cash & Shifts (schema `csh`)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · DDL: [sql/200_csh.sql](sql/200_csh.sql) · Related: [FR-CSH](../../04-requirements/functional/FR-CSH.md), [FR-ORD-017](../../04-requirements/functional/FR-ORD.md), [state-machines](../../06-domain-model/state-machines.md) (Shift, Business day), [conceptual-erd §4.6](../../06-domain-model/conceptual-erd.md), [workflow 08](../../05-workflows/08-shift-and-business-day-close.md), [ADR-009](../../11-adr/ADR-009-money-snapshots-append-only.md), [design-conventions](../design-conventions.md)

`csh` holds:
- **registers**: cash drawers, each bound to one POS device;
- **business days**: the branch trading day, with the list of orders carried over at day close;
- **shifts**: one cashier's accountability on one register, plus members in shared-drawer mode;
- **cash counts** by denomination;
- **cash movements**: append-only and signed;
- **Z reports**: append-only, numbered per register.

Every order, check, payment and movement carries a `business_day_id` from here. Other contexts hold it as a plain uuid (`ref csh.business_day`).

## 1. ERD

```mermaid
erDiagram
  REGISTER ||--o{ SHIFT : runs
  BUSINESS_DAY ||--o{ SHIFT : contains
  BUSINESS_DAY ||--o{ BUSINESS_DAY_CARRY_OVER : "carries over"
  SHIFT ||--o{ SHIFT_MEMBER : "shared drawer"
  SHIFT ||--o{ CASH_COUNT : "counted by"
  CASH_COUNT ||--o{ DENOMINATION_COUNT : "lines"
  SHIFT ||--o{ CASH_MOVEMENT : records
  REGISTER ||--o{ CASH_MOVEMENT : "drawer of"
  CASH_MOVEMENT |o--o| CASH_MOVEMENT : "corrects"
  SHIFT ||--o| Z_REPORT : "closes with"
  REGISTER ||--o{ Z_REPORT : numbers
```

Anchor references (FK): `org.branch`, `org.device` (register binding, opening and closing device, movement device), `org.printer` (drawer kick), `iam.app_user` and `iam.approval` (variance approval, paid-out override, carry-over approval).

## 2. Tables

| Table | Tenant-scoped | Mutability | Purpose |
|---|---|---|---|
| `csh.register` | tenant · RLS | mutable | Cash drawer; code used in the invoice-series prefix; at most one bound device |
| `csh.business_day` | tenant · RLS | mutable (status) | Trading day OPEN → CLOSING → CLOSED; at most one non-CLOSED day per branch |
| `csh.business_day_carry_over` | tenant · RLS | **append-only** | Orders carried over at day close (automatic for dine-in past the cutoff; manual with reason otherwise) |
| `csh.shift` | tenant · RLS | mutable (status, counts) | Cashier accountability; at most one non-CLOSED shift per register |
| `csh.shift_member` | tenant · RLS | mutable (`left_at`) | Extra cashiers in SHARED_DRAWER mode (off by default) |
| `csh.cash_count` | tenant · RLS | **append-only** | Opening, closing or recount, by denomination or total; card-slip and MFS totals |
| `csh.denomination_count` | tenant · RLS | **append-only** | Lines of a denomination count |
| `csh.cash_movement` | tenant · RLS | **append-only** | Signed drawer movements; expected cash = Σ `amount_minor` |
| `csh.z_report` | tenant · RLS | **append-only** | Z figures at shift close, numbered per register |

## 3. Mapping from the conceptual model

| Conceptual (§4.6) | Physical | Note |
|---|---|---|
| REGISTER | `csh.register` (`device_id`, `drawer_printer_id`, `code`) | One active binding (`uq_register_device`) |
| SHIFT (`opening_float_minor`, `expected_cash_minor`, `counted_cash_minor`, `variance_minor`) | `csh.shift` | Adds card variance (Q-006), threshold snapshot, approval, `shift_mode` (Q-210) |
| CASH_MOVEMENT (`kind`) | `csh.cash_movement` | Kinds are OPENING_FLOAT, CASH_SALE, CASH_SALE_VOID, CASH_REFUND, PAID_IN, PAID_OUT, DROP, NO_SALE and CORRECTION. The amount is signed. |
| DENOMINATION_COUNT | `csh.cash_count` (header) + `csh.denomination_count` (lines) | A recount is a new header row; the shift points at the count it used |
| BUSINESS_DAY | `csh.business_day` + `csh.business_day_carry_over` | Carry-over list for FR-CSH-008 (Q-404) |
| ZReport sequence (FR-CSH data touched) | `csh.z_report.z_no` | Unique per register; training reports are unnumbered |

## 4. Design notes

- **Expected cash is a sum, not a stored counter.** Every drawer change is a signed movement:
  - into the drawer: float, cash sale, paid-in;
  - out of the drawer: cash-sale void, cash refund, paid-out, drop;
  - no change: no-sale (0).

  `expected_cash_minor` on the shift is the server-computed snapshot taken when the count is submitted. A shift closed offline is recomputed on sync, and any difference opens a conflict case (FR-CSH-005 AC-4).
- **Cash sale = applied amount.** A movement records `pay.payment.amount_minor` (tendered − change), never the tendered amount. `uq_cash_movement_payment (payment_id, kind)` allows one CASH_SALE and at most one CASH_SALE_VOID per payment, which makes replays idempotent.
- **One open shift per register.** The partial unique index `uq_shift_register_open` covers every status except CLOSED, so a register in CLOSING or PENDING_APPROVAL still blocks a new shift. SINGLE_CASHIER is the default (Q-210): a handover is count + close, then the next cashier opens a new shift.
- **Variance approval in the row.**
  - `chk_shift_variance_approved` rejects CLOSED when `|cash variance|` or `|card variance|` exceeds the snapshotted threshold, unless `variance_approval_id` points to an `iam.approval`. The pilot default threshold is ±৳100 = 10 000 poisha (Q-227).
  - The approval row records the approver and whether they approved their own variance (`is_self_approved`).
  - A non-zero cash variance needs a note.
- **Card reconciliation (Q-006).** The closing count stores the terminal settlement-slip total. `expected_card_minor` is Σ CARD_EXTERNAL payments of the shift. The card variance follows the same approval rule as cash.
- **Business day.**
  - `uq_business_day_current` allows one non-CLOSED day per branch, so orders created after midnight but before the cutoff still join the open day (FR-ORD-017).
  - `uq_business_day_date` keeps LIVE dates unique.
  - A training day must be closed or purged before the branch goes LIVE.
  - Revenue of carried-over orders falls on the day their check is settled (Q-221). The carry-over table only lists the orders; it never moves an order's `business_day_id`.
- **Day-close guards across contexts.** These run in the service as one read-consistent check, because the data sits in other schemas:
  - all shifts CLOSED;
  - no PENDING payment;
  - every order settled, voided or carried over;
  - takeaway resolved;
  - no open sync conflict case (BR-SYN-019);
  - no open invoice-number exception.
- **Register code is part of the legal prefix.** `bil.invoice_series.prefix` = `<branch code>-<register code>`, so a register's code must not change after its first invoice (SI-CSH-02).
- **Training.** Shifts, days, counts, movements and Z reports carry `is_training`, copied from the branch. Training Z reports have no number (`chk_z_report_number`).

## 5. Service-enforced invariants

| # | Invariant | Rule |
|---|---|---|
| SI-CSH-01 | A register is bound only to an ACTIVE device in role mode POS; rebinding requires unbinding first; binding changes are audited | FR-CSH-001 |
| SI-CSH-02 | `register.code` (and the branch code) never change once an invoice series of the register has issued a number | BR-BIL-012 |
| SI-CSH-03 | A shift opens only on an OPEN business day of the same branch (the day is auto-opened if configured, else `BUSINESS_DAY_NOT_OPEN`) | FR-CSH-002 AC-2, FR-ORD-017 |
| SI-CSH-04 | SINGLE_CASHIER shifts have no `shift_member` rows; in SHARED_DRAWER mode every member holds `cash.shift.open` | Q-210 |
| SI-CSH-05 | Σ `denomination_count.amount_minor` = `cash_count.cash_total_minor` for DENOMINATION counts | FR-CSH-002 AC-3 |
| SI-CSH-06 | `expected_cash_minor` = Σ `cash_movement.amount_minor` of the shift at count time; the server recomputes counts submitted offline | FR-CSH-005 |
| SI-CSH-07 | Status transitions follow the shift and business-day state machines (CLOSING → OPEN on cancel, PENDING_APPROVAL only from CLOSING) | state-machines |
| SI-CSH-08 | A PAID_OUT above the threshold (pilot ৳500 per entry for CASHIER) has an approval; a NO_SALE needs `cash.drawer.no_sale` or an approval | BR-CSH-003, FR-CSH-004 |
| SI-CSH-09 | Z totals equal the sums of the shift's payments and movements, using the metric definitions in force | FR-CSH-007 AC-1 |
| SI-CSH-10 | `z_no` is the next number of the register (gap-free, issued on the closing device online or offline) | FR-CSH-007 |
| SI-CSH-11 | Shift close applies the open-order policy (block / transfer / flag to the branch, default transfer) and audits transfers | FR-CSH-006, BR-CSH-006 |
| SI-CSH-12 | Day close: all shifts CLOSED, no PENDING payment, every order settled, voided or carried over (manual carry-over has a reason), no open conflict case or invoice-number exception | FR-CSH-008, BR-CSH-007, BR-SYN-019, Q-404 |
| SI-CSH-13 | No movement or payment void is accepted on a CLOSED shift | BR-CSH-005 |
| SI-CSH-14 | A cash movement's `register_id` and `business_day_id` equal those of its shift | FR-CSH-003 |
| SI-CSH-15 | `is_training` equals the branch operating mode at write time | FR-PLT-016 |

## 6. Indexes, retention and partitioning

| Table | Indexes beyond PK/unique | Retention | Partitioning |
|---|---|---|---|
| `register` | `uq_register_code`, `uq_register_device` (partial) | Life of tenant (archived, never deleted) | none |
| `business_day` | `uq_business_day_current` (partial), `uq_business_day_date` (partial), `ix_business_day_branch_date` | ≥ 6 years (financial, Q-118) | none |
| `business_day_carry_over` | `uq_business_day_carry_over_order` | ≥ 6 years | none |
| `shift` | `uq_shift_register_open` (partial), `ix_shift_business_day`, `ix_shift_cashier` | ≥ 6 years | none |
| `cash_count`, `denomination_count` | `ix_cash_count_shift` | ≥ 6 years | none |
| `cash_movement` | `uq_cash_movement_payment`, `uq_cash_movement_refund`, `uq_cash_movement_reverses` (partial), `ix_cash_movement_shift`, `ix_cash_movement_day_kind` | ≥ 6 years; purge only by the platform after the G-TAX period | Candidate for yearly range partitioning on `occurred_at` |
| `z_report` | `uq_z_report_shift`, `uq_z_report_no` (partial) | ≥ 6 years | none |

Training rows are purged by `app_platform` with the purge flag (FR-PLT-016, design-conventions §1.8).

## 7. Events (input to D-04)

| Event | When | Payload essentials |
|---|---|---|
| `cash.business_day.opened` / `.closing` / `.closed` | Business-day transitions (CLOSING → OPEN emits `cash.business_day.close_aborted`, new) | day id, branch, date, status; `closed` adds a summary of carried-over orders |
| `cash.shift.opened` / `.closing` / `.closed` / `.variance_approved` | Shift transitions (cancelling a close emits `cash.shift.close_cancelled`, new) | shift, register, cashier, float; `closed` adds expected/counted/variance and `z_no` |
| `cash.movement.recorded` | Any cash movement | kind, signed amount, reason, shift, payment/refund ref |
| `cash.register.bound` / `.unbound` (new) | Device binding changes | register, device |
