# ADR-009 — Money in integer minor units; price/tax snapshots; append-only financial records

> Status: Baseline v1.1 · Lifecycle stage: 2 — Document · Related: [ADR index](README.md) · [FR-PRC](../04-requirements/functional/FR-PRC.md) · [FR-BIL](../04-requirements/functional/FR-BIL.md) · [bangladesh-context](../03-business-domain/bangladesh-context.md)

| Field | Value |
|---|---|
| Status | **Accepted** (Baseline v1.0, 2026-12-21; CR-001). Tax defaults are confirmed at gate G-TAX before pilot go-live |
| Date | 2026-12-21 |
| Deciders | Product owner, Tech lead; tax advisor signs the golden fixtures at G-TAX |

## Context
Mistakes in money affect customers, cash accountability and tax filings. Floating-point arithmetic loses precision. If menu prices are edited after the fact, yesterday's invoice must not change (demo-plan principle). Corrections must leave a trace (guideline §16, FR-BIL-006). Rates such as VAT, service charge and discount % can have decimals, and BDT cash handling may round to whole taka (FR-PRC-011) [Verify].

## Decision drivers
FR-PRC-003/004/011/012/013 · FR-BIL-005/006 · FR-PAY-010/011 · NFR-REL-002 · NFR-AUD-001.

## Considered options
| Option | Pros | Cons |
|---|---|---|
| **A. Integer minor units for amounts + fixed-precision decimals for rates + deterministic rounding + snapshots + append-only reversals** | Exact arithmetic; reproducible on server and client; auditable | Developers must use the money helpers consistently |
| B. `numeric(12,2)` everywhere, computed in JS numbers | Familiar | JS float drift; client/server mismatch |
| C. Recalculate invoices from current catalog | Less storage | Historical records change; unacceptable for tax and audit |

## Decision
**A.**

1. **Amounts** are stored as `bigint` **minor units** (BDT: poisha, 1 ৳ = 100 poisha) plus a `currency` code (ISO 4217) on every monetary record. In TypeScript, money is a `Money { amountMinor: bigint | integer-safe number, currency }` type from `packages/domain`. **No `number` arithmetic on money outside the helper.**
2. **Rates** (tax %, service charge %, discount %) are stored as `numeric(6,3)` percent (5% = `5.000`) [CR-003] and computed with a decimal library in `packages/domain` [Verify library choice at kickoff].
3. **Rounding:**
   - Rounding happens per configured rule (FR-PRC-011) **at defined points only**: line tax, check total and the cash-rounding adjustment.
   - Line tax is rounded half-up to the minor unit; the check total is the sum of rounded components.
   - Cash rounding (e.g. to ৳1) is an explicit `ROUNDING_ADJUSTMENT` at payment. It is **outside the VAT base**: the invoice shows the exact VAT and total, and the rounding appears as a separate "Rounding" line after the invoice total [Confirmed Q-359 · G-TAX] (Q-155).
   - **Default calculation order** [Confirmed Q-113 · G-TAX]: line price → item discounts → order discount (allocated pro-rata) → service charge on the discounted subtotal → **VAT on (discounted subtotal + service charge)** (SD component configured but off for the pilot profile) → cash rounding at payment. Order and taxable bases are configuration with effective dates (FR-PRC-004); the calculator records the rule version it applied.
4. **Snapshots:**
   - When an order line is submitted, it stores the product/variant/modifier **names (EN/BN), unit prices, modifier deltas, tax category and rate, discount applied, and the pricing rule version**.
   - In a dine-in session, each round is priced at **its own submission time**; the price at session open is not used, and a mid-service price change affects only later rounds [Confirmed Q-405].
   - Checks and invoices snapshot customer, BIN, branch legal details and totals.
   - Catalog edits never touch historical rows (FR-PRC-013).
5. **Append-only financial records:**
   - Payments, refunds, cash movements, invoices, credit notes and audit entries are **insert-only**.
   - Corrections are **new records** that reference the original: a void creates a reversal payment entry, a refund creates a `Refund` record plus a credit note, and a cash-count error is fixed with an adjusting movement that carries a reason and approver.
   - `UPDATE`/`DELETE` on these tables is revoked from `app_user` at DB-grant level, with a trigger guard as a backstop. Status fields that must change, such as payment `PENDING → CAPTURED`, are modelled as state rows or event rows, not overwrites. Alternatively, a narrowly-scoped status column is allowed, protected by a trigger that permits only legal transitions from [state-machines](../06-domain-model/state-machines.md).
6. **Server authority:** the server recomputes every price at submission (FR-PRC-012). For offline-created orders, **the device snapshot always wins** on replay, paid or unpaid. A difference beyond the rounding tolerance raises a `PRICE_MISMATCH` review case and records a pricing variance ([ADR-007](ADR-007-offline-edge-agent.md), FR-SYN-008) [Confirmed Q-305].

## Consequences
- **Positive:** exact, reproducible totals; tax/audit-safe history; client previews always match the server.
- **Negative:** more storage (snapshots); reporting must sum snapshots, not join to the current catalog.
- **Risks:** the tax advisor may rule differently on rounding or on the service-charge base at G-TAX (risk R-500). Mitigation: rules are configuration-driven, effective-dated and versioned, so a different ruling is a configuration change, not a redesign.

## Verification / fitness functions
- **Golden-fixture tests:** a table of carts with expected totals, signed off by the tax advisor at G-TAX. They run in Node and the browser (ADR-005). The minimum set:
  1. ৳1,000 subtotal, 10% order discount, 5% taxable service charge, 5% VAT exclusive → discount −৳100.00, service charge ৳45.00, VAT ৳47.25, total ৳992.25 (FR-PRC-004 AC-1).
  2. The same with `service_charge_taxable=false` → VAT ৳45.00, total ৳990.00.
  3. Pilot default: 0% service charge, 5% VAT exclusive on ৳1,000 → VAT ৳50.00, total ৳1,050.00.
  4. Inclusive mode, ৳1,050 at 5% → net ৳1,000.00, VAT ৳50.00.
  5. Cash rounding: ৳992.25 paid in cash → due ৳992.00, rounding line −৳0.25 after the invoice total; the invoice VAT stays ৳47.25.
  6. Equal split tender in 3 of ৳1,000.00 → portions ৳333.34 / ৳333.33 / ৳333.33 on one check, one invoice.
  7. Line-level rounding: odd-poisha VAT on several lines, rounded half-up per line.
  8. Rate change at the effective-date boundary (FR-PRC-003 AC-3).
  9. Dine-in price change between rounds: round 1 keeps the old price (Q-405).
  10. Profile with VAT + SD components, SD on and off (FR-PRC-003 AC-5).
- **Property tests:** sum of item/seat-split checks = original check total; split-tender portions sum to the check total; refunds never exceed captured amount; check balance is never negative.
- **DB test:** `UPDATE`/`DELETE` on financial tables as `app_user` fails.
- **Regression:** editing a product price leaves existing invoice and report totals byte-identical.

## Related
[ADR-008](ADR-008-uuidv7-idempotency.md) · [ADR-010](ADR-010-outbox-domain-events.md) · [state-machines](../06-domain-model/state-machines.md) · [FR-PAY](../04-requirements/functional/FR-PAY.md)

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C06 rate precision numeric(6,3) | CR-003 / APR-007 |
