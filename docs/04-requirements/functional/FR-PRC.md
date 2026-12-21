# FR-PRC — Pricing, Tax & Promotions

> Status: Baseline v1.2 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-CAT](FR-CAT.md) · [FR-ORD](FR-ORD.md) · [FR-BIL](FR-BIL.md) · [bangladesh-context](../../03-business-domain/bangladesh-context.md) · [ADR-009](../../11-adr/ADR-009-money-snapshots-append-only.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | **Pricing, Tax & Promotions** |
| Owns | PriceList, PriceListEntry, TaxProfile (effective-dated, per branch), TaxCategory, TaxRule, ChargeRule (service, packaging, delivery), DiscountReason, DiscountLimit, Promotion, Coupon, RoundingRule |
| Provides | A **deterministic price calculator**, published as the shared package `packages/domain` ([ADR-005](../../11-adr/ADR-005-monorepo-and-app-split.md)). The server uses it authoritatively; offline POS uses it for previews and offline orders. |
| Depends on | Catalog (base prices, tax category per product), Configuration (calculation order, rounding), IAM (discount limits) |
| Out of scope | Payment surcharges (not planned), loyalty reward valuation (CUS R3, but it uses this calculator) |

**Money principles [Proposed, ADR-009]:**
- All amounts are stored as **integer minor units** (BDT poisha, 1 ৳ = 100 poisha).
- Percentages are stored as `numeric(6,3)` percent: 5% is `5.000` (= 500 bp) [CR-003].
- Intermediate tax calculations use exact decimal arithmetic. Rounding happens **only** at the points defined here.

## 2. Requirements

### FR-PRC-001 — Price lists per branch / channel / fulfillment with fallback to base price
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want different prices for dine-in and online, or per branch, so that we can reflect costs such as delivery commissions.
- **Details:**
  - A PriceList has scope (tenant, brand or branch), optional channel and fulfillment filters, a validity window, and a priority.
  - Entries set the price per product, variant and modifier.
  - Resolution for a line: take the most specific active price list matching branch, channel and fulfillment, then priority, then the catalog base price (FR-CAT-003).
  - The resolved price-list ID is snapshotted on the line.
- **Acceptance criteria:**
  - AC-1: Given base price ৳250 and an ONLINE price list at ৳270, when the burger is ordered online, then ৳270 is used; via POS, ৳250.
  - AC-2: Given two matching lists, when priced, then the more specific scope wins; with equal specificity the higher priority wins; a tie is a configuration error flagged at publish time.
  - AC-3: Given a price list with a future validity start, then it is ignored until then.
  - AC-4: Given a user without `pricing.price.manage`, when they edit a price list, then `PERMISSION_DENIED`.
- **Business rules:** BR-PRC-001, BR-PRC-002
- **Depends on:** FR-CAT-003, FR-CAT-012

### FR-PRC-002 — Time-based pricing (happy hour)
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As a MARKETING_MANAGER, I want lower drink prices from 17:00 to 19:00.
- **Details:** A price list with a day/time recurrence, evaluated at the order's submission time in branch time. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given a happy hour 17:00–19:00, when ordered at 18:59, then the happy-hour price applies; at 19:00, it does not.
- **Business rules:** BR-PRC-003
- **Depends on:** FR-PRC-001

### FR-PRC-003 — Tax categories and rates (VAT, supplementary duty) with inclusive/exclusive mode
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ACCOUNTANT, I want each product to carry the correct tax category, so that invoices and VAT reports are correct.
- **Details:**
  - Each branch has an effective-dated **tax profile**. A TaxCategory (e.g. `STANDARD_FOOD`, `BEVERAGE`, `ZERO`) maps to TaxRules within the profile: tax type (VAT, SD), rate in bp, valid from/to, and an `appliesToFulfillment` filter.
  - Seeded profiles **[Confirmed Q-153 · G-TAX]**: **"Restaurant (standard)" = VAT 5%** (pilot default); "Hotel 3★+ / bar restaurant" = VAT 15%; "Catering" = VAT 15%. The SD component exists in the engine but is **OFF** for the pilot profile [Confirmed Q-112 · G-TAX]. Dine-in and takeaway use the same profile unless the tax advisor rules otherwise.
  - Price mode: `TAX_EXCLUSIVE` (tax added on top) or `TAX_INCLUSIVE` (tax extracted from the price). It is set per tenant and inherited by branches; the **default is `TAX_EXCLUSIVE`**. Every customer-facing menu (QR, kiosk, online, printed) shows a configurable notice, e.g. "Prices exclude 5% VAT" [Confirmed Q-114 · G-TAX].
  - Rates are **data, not code**, never stored on products. Bangladesh rates change with the annual budget and are maintained from the current NBR rules ([bangladesh-context](../../03-business-domain/bangladesh-context.md) §1).
  - Rate changes take effect by validity date; historic orders keep their snapshot.
- **Acceptance criteria:**
  - AC-1: Given VAT x% exclusive and a line of ৳1,000 after discount, when priced, then the tax line = ৳1,000 × x% (rounded per FR-PRC-011).
  - AC-2: Given inclusive mode with price ৳1,150 and VAT 15% (illustrative), then net = 1,150 / 1.15 = ৳1,000.00 and VAT = ৳150.00.
  - AC-3: Given a rate change valid from 2027-07-01, when an order is submitted on 2027-06-30 23:59 branch time, then the old rate applies.
  - AC-4: Given a product without a tax category, when the catalog is published, then publishing fails validation (FR-CAT-012).
  - AC-5: Given a branch tax profile with two components (VAT 5% and SD 10%, illustrative) on a category, each with its own validity dates, when a line is priced, then each component is calculated on its configured base and stored as a separate tax line. When the SD component's validity ends, lines priced after that time carry VAT only. Switching a branch to another profile takes effect from the profile's effective date and never re-prices existing lines (CAND-05).
  - AC-6: Given price mode `TAX_EXCLUSIVE` and the VAT-notice setting, when a customer menu is rendered, then the notice with the profile's current rate is visible on the menu.
- **Business rules:** BR-PRC-004, BR-PRC-005, BR-PRC-006
- **Depends on:** FR-CAT-003, FR-BIL-005, FR-RPT-006

### FR-PRC-004 — Configurable calculation order (discount → service charge → tax) and taxable bases
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ACCOUNTANT, I want the calculation sequence and taxable bases to follow the law and our policy.
- **Details:**
  - Default pipeline per check:
    1. Line gross = (unit price + modifier deltas) × qty.
    2. Line discounts.
    3. Order discounts, allocated pro-rata to lines (BR-PRC-008).
    4. Service charge on the discounted subtotal (FR-PRC-005).
    5. Packaging/delivery charges.
    6. Tax per line and per charge on its configured taxable base.
    7. Rounding (FR-PRC-011).
  - Setting `pricing.service_charge_taxable` decides whether VAT applies to the service charge. **Default `true`**: the service charge is part of the VAT base, so VAT is charged on (discounted subtotal + service charge) [Confirmed Q-154 · G-TAX]. The pilot default service charge rate is **0%** (configurable, FR-PRC-005).
  - Cash rounding happens at payment and is outside the VAT base (FR-PRC-011).
  - Every component is stored on the check and order so the invoice can show it.
- **Acceptance criteria:**
  - AC-1: Given subtotal ৳1,000, a 10% order discount, a 5% service charge (taxable) and 5% VAT (illustrative, exclusive), when calculated, then discount −৳100.00, service charge ৳45.00, VAT ৳47.25, total ৳992.25 (matching the demo example) before cash rounding.
  - AC-2: Given `service_charge_taxable=false` and the same inputs, then VAT = ৳45.00 and total ৳990.00.
  - AC-3: Given the same inputs on the server and on an offline POS (same calculator version), then results are identical to the poisha.
- **Business rules:** BR-PRC-007, BR-PRC-008, BR-PRC-009
- **Depends on:** FR-PRC-005, FR-PRC-011, FR-PRC-012

### FR-PRC-005 — Service charge rules by channel, fulfillment, guest count
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want a service charge on dine-in only, optionally only for parties of 6+.
- **Details:**
  - ChargeRule(type=SERVICE): percent or fixed amount; filters for channel, fulfillment and `minGuests`; taxable flag; removable by role (`pricing.service_charge.waive`).
  - Applied at check level. A check-level waiver (`bil_waiveServiceCharge`) needs a reason; without the permission an approval is required. The waiver survives splits and recalculation (CR-005).
- **Acceptance criteria:**
  - AC-1: Given a dine-in-only 5% service charge, when a takeaway check is priced, then no service charge applies.
  - AC-2: Given minGuests 6 and a session of 4 guests, then no service charge applies.
  - AC-3: Given a CASHIER without the waive permission, when they remove the service charge, then `APPROVAL_REQUIRED`.
- **Business rules:** BR-PRC-010
- **Depends on:** FR-DIN-002, FR-IAM-006

### FR-PRC-006 — Packaging charges for takeaway/delivery
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want a packaging fee per item or per order for takeaway.
- **Details:** ChargeRule(type=PACKAGING): per-item (product flag `packaging_unit`) or per-order, with fulfillment filter TAKEAWAY/SCHEDULED_PICKUP/DELIVERY and a taxable flag.
- **Acceptance criteria:**
  - AC-1: Given ৳10 packaging per eligible item and 3 eligible items on a takeaway order, then the packaging charge is ৳30.
  - AC-2: Given a dine-in order, then no packaging charge applies.
- **Business rules:** BR-PRC-011
- **Depends on:** FR-TKW-004

### FR-PRC-007 — Delivery fee rules (zone, distance, order value)
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want delivery fees by zone with free delivery above a threshold.
- **Details:**
  - ChargeRule(type=DELIVERY) per delivery zone (FR-DLV-001): base fee, optional per-km fee, free-above threshold, minimum order.
  - The fee is calculated at checkout and snapshotted.
- **Acceptance criteria:**
  - AC-1: Given Zone A fee ৳60 with free delivery above ৳1,500, when a ৳1,600 order is placed, then the fee is ৳0.
  - AC-2: Given an address outside every zone, then `OUT_OF_DELIVERY_AREA`.
- **Business rules:** BR-PRC-012
- **Depends on:** FR-DLV-001, FR-ONL-008

### FR-PRC-008 — Manual item/order discounts (percent/fixed) with reason codes and per-role limits
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to give a small goodwill discount myself, with larger ones requiring a manager.
- **Details:**
  - The discount is percent or fixed, at item or order level, with a mandatory reason code.
  - DiscountLimit per role: max percent and max amount per check.
  - Above the limit, a manager override is needed (FR-IAM-006).
  - Discounts can't take a line below ৳0.
  - Configurable stacking: max one manual order discount per check (default); a second one is rejected with `ORDER_DISCOUNT_ALREADY_APPLIED` (CR-005).
  - Applied and removed discounts are audited.
- **Acceptance criteria:**
  - AC-1: Given a CASHIER limit of 10%, when 10% is applied, then it succeeds with the reason recorded.
  - AC-2: Given the same cashier, when 20% is applied, then `ITEM_DISCOUNT_ABOVE_LIMIT` (item discount) or `CHECK_DISCOUNT_APPROVAL_REQUIRED` (check discount); with a SUPERVISOR override, it succeeds and the audit records both users.
  - AC-3: Given a ৳500 fixed discount on a ৳300 line, then `DISCOUNT_EXCEEDS_AMOUNT`.
  - AC-4: Given a discount without a reason, then a validation error.
- **Business rules:** BR-PRC-013, BR-PRC-014
- **Depends on:** FR-IAM-006, FR-AUD-003, FR-POS-005

### FR-PRC-009 — Automatic promotions (BOGO, category %, time-based)
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As a MARKETING_MANAGER, I want "Buy 1 Get 1 burger on Tuesdays" applied automatically on all channels.
- **Details:** A rule engine with conditions (items, categories, channel, time, customer segment) and effects (percent, fixed, free item). Best-for-customer or priority-based resolution. Stacking rules. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given an active BOGO, when 2 eligible burgers are in the cart, then the cheaper one is discounted to ৳0 and shown as a promotion line.
- **Business rules:** BR-PRC-015
- **Depends on:** FR-PRC-012

### FR-PRC-010 — Coupons/vouchers with validity and usage limits
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want to enter a coupon code online to get a discount.
- **Details:**
  - Coupon: code, effect, validity, min order, channels, total and per-customer usage limits.
  - Redemption is reserved at submission and consumed on payment capture or acceptance (configurable).
  - Codes are case-insensitive.
  - Brute-force protection: rate limit per customer/IP (NFR-SEC-006).
- **Acceptance criteria:**
  - AC-1: Given a coupon with limit 100 and 100 redemptions, when the 101st is attempted, then `COUPON_EXHAUSTED`.
  - AC-2: Given two simultaneous redemptions of the last unit, then exactly one succeeds.
  - AC-3: Given an expired coupon, then `COUPON_EXPIRED`.
- **Business rules:** BR-PRC-016
- **Depends on:** FR-ONL-009, NFR-SEC-006

### FR-PRC-011 — Currency rounding rules (e.g. BDT cash rounding) applied consistently
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want totals rounded to amounts we can collect in cash, shown transparently.
- **Details:**
  - Rounding points:
    1. Tax per line is calculated at full precision, then rounded half-up to poisha.
    2. The check total is the sum of rounded components.
    3. An optional cash rounding step rounds to the nearest `pricing.cash_rounding_unit` (e.g. ৳1). It applies only to the cash-payable amount and is recorded as a separate `ROUNDING_ADJUSTMENT` line. On the VAT invoice the exact VAT and invoice total are shown; the rounding appears as a separate **"Rounding" line after the invoice total** (payment-level, outside the VAT base) [Confirmed Q-155 · G-TAX].
  - Non-cash methods pay the exact amount unless `pricing.round_all_methods=true`.
- **Acceptance criteria:**
  - AC-1: Given a total of ৳992.25 and a cash rounding unit of ৳1, when paying cash, then the amount due is ৳992.00 with a rounding line of −৳0.25.
  - AC-2: Given the same check paid by card, then ৳992.25 is charged (default).
  - AC-3: Given any check, then the sum of lines, charges, taxes and rounding equals the total exactly.
- **Business rules:** BR-PRC-017, BR-PRC-018
- **Depends on:** FR-PAY-002, FR-BIL-005

### FR-PRC-012 — Server-authoritative price computation; clients preview with the same shared calculator
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want prices that can't be manipulated from a customer's phone, while staff devices still show instant totals.
- **Details:**
  - The calculator is a pure, versioned function `calculate(input, rulesSnapshot) → priced result`, shipped in `packages/domain`.
  - The server always recalculates. A client-sent `clientQuote` is compared, and differences are handled per FR-PRC-014.
  - The calculator version is recorded on each order.
  - Offline devices calculate with their cached rules; the server revalidates on sync (FR-SYN-008).
- **Acceptance criteria:**
  - AC-1: Given a tampered QR request claiming ৳10 for a ৳250 item, when submitted, then the server prices it at ৳250 and applies FR-PRC-014 (the customer must confirm the new quote).
  - AC-2: Given a fixed test vector suite (shared fixtures), when run on the server and in the browser build, then all outputs match exactly.
- **Business rules:** BR-PRC-019, BR-ORD-003
- **Depends on:** FR-ORD-001, FR-SYN-008, NFR-MAINT-001

### FR-PRC-013 — Price, discount and tax snapshot stored on order lines; history is immutable
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ACCOUNTANT, I want yesterday's invoices unchanged when we change today's prices.
- **Details:**
  - Each order line stores: product and variant names (EN/BN), SKU, unit price, price-list ID, modifiers with their prices, discounts with reasons, tax lines (type, rate, base, amount), and the calculator version.
  - Snapshots are never recalculated after the line reaches FIRED, except by explicit staff re-price of unsent lines.
- **Acceptance criteria:**
  - AC-1: Given a paid order from yesterday at ৳250, when the product price changes to ৳270, then reprinting yesterday's invoice still shows ৳250.
  - AC-2: Given a product renamed, then historical reports show the snapshot name; the product-level report groups by product ID.
- **Business rules:** BR-PRC-020
- **Depends on:** [ADR-009](../../11-adr/ADR-009-money-snapshots-append-only.md), FR-BIL-006

### FR-PRC-014 — Defined policy for price changes during an open cart/checkout
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a guest, I want to know if a price changed before my order goes through; as a cashier, I want to keep moving.
- **Details:** On submission the server compares its calculation with `clientQuote`.
  - **Customer channels** (QR, KIOSK, ONLINE): if the total differs → reject with `PRICE_CHANGED` and a new quote; the customer must confirm (resubmit with the new quote hash).
  - **Staff channels** (POS, WAITER, PHONE): auto-apply the server price and return `priceChanged=true` with a per-line diff; the UI shows a visible notice.
  - Lines already FIRED keep their snapshot.
  - **Dine-in sessions:** each round is priced at **its own submission time** (line snapshot); a price change mid-service affects only later rounds. The price at session open is not used [Confirmed Q-405].
  - **Offline replay:** the device snapshot always wins; a difference beyond the rounding tolerance raises a `PRICE_MISMATCH` review case (FR-SYN-008) [Confirmed Q-305].
  - For a prepaid online order (R2), the amount authorized at the gateway must match the server quote; otherwise the payment is not initiated.
- **Acceptance criteria:**
  - AC-1: Given a QR cart quoted at ৳500 and an admin price change to ৳520 before submission, when submitted, then `PRICE_CHANGED` with a new quote of ৳520 and no order is created.
  - AC-2: Given the same on POS, then the order is created at ৳520 and the response includes `priceChanged=true`.
  - AC-3: Given a resubmission with the confirmed quote hash, then the order is created.
  - AC-4: Given an open dine-in session whose first round was submitted at ৳250 per item, when the price changes to ৳270 and a second round of the same item is submitted, then round 1 stays at ৳250 and round 2 is ৳270.
- **Business rules:** BR-PRC-021
- **Depends on:** FR-ORD-001, FR-PAY-013

### FR-PRC-015 — Tax exemption with reference document
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As an ACCOUNTANT, I want to issue a tax-exempt invoice for an eligible customer with the exemption reference recorded.
- **Details:** Requires the `pricing.tax.exempt` permission, a reference number and an attachment reference. The invoice shows the exemption. Detail when planned. [Verify] eligibility rules in BD law.
- **Acceptance criteria:**
  - AC-1: Given an exemption applied with a reference, then the tax lines are 0 and the invoice prints the reference; the action is audited.
- **Business rules:** BR-PRC-022
- **Depends on:** FR-BIL-005, FR-AUD-003

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-PRC-001 | Price resolution order: specificity (branch > brand > tenant; channel+fulfillment > channel > none) → priority → base price. | [Proposed] | FR-PRC-001 |
| BR-PRC-002 | Ambiguous price lists (same specificity and priority) block catalog publishing. | [Proposed] | FR-PRC-001 |
| BR-PRC-003 | Time-based prices are evaluated at submission time in branch timezone. | [Proposed] | FR-PRC-002 |
| BR-PRC-004 | Tax rates are configuration data with validity dates; never hardcoded. | [Proposed] | FR-PRC-003 |
| BR-PRC-005 | Every sellable product must have a tax category before publishing. | [Proposed] | FR-PRC-003 |
| BR-PRC-006 | A branch uses one price mode (inclusive or exclusive) for all channels; the mode is set per tenant and defaults to exclusive (Q-114). | [Assumption Q-156] [Confirmed Q-114 · G-TAX] | FR-PRC-003 |
| BR-PRC-007 | Default calculation order: line discounts → order discounts → service charge on the discounted subtotal → other charges → tax (VAT on discounted subtotal + service charge) → cash rounding at payment, outside the VAT base. | [Confirmed Q-113 · G-TAX] | FR-PRC-004 |
| BR-PRC-008 | Order-level discounts are allocated to lines pro-rata by net line amount; remainder poisha go to the largest line. | [Proposed] | FR-PRC-004 |
| BR-PRC-009 | VAT applies on the service charge by default (`pricing.service_charge_taxable=true`); a per-branch setting allows change after advisor confirmation. | [Confirmed Q-154 · G-TAX] | FR-PRC-004 |
| BR-PRC-010 | Waiving the service charge requires `pricing.service_charge.waive`. | [Proposed] | FR-PRC-005 |
| BR-PRC-011 | Packaging charges apply only to non-dine-in fulfillment. | [Proposed] | FR-PRC-006 |
| BR-PRC-012 | Delivery fee is snapshotted at checkout and does not change afterwards. | [Proposed] | FR-PRC-007 |
| BR-PRC-013 | Manual discounts require a reason code; amounts above role limits need a manager override. | [Proposed] | FR-PRC-008 |
| BR-PRC-014 | No line or check total may become negative through discounts. | [Proposed] | FR-PRC-008 |
| BR-PRC-015 | Promotions and manual discounts stack only as configured; default is no stacking on the same line. | [Proposed] | FR-PRC-009 |
| BR-PRC-016 | Coupon usage limits are enforced atomically. | [Proposed] | FR-PRC-010 |
| BR-PRC-017 | Line tax is rounded half-up to poisha; check total = sum of rounded components. | [Proposed] [Verify] | FR-PRC-011 |
| BR-PRC-018 | Cash rounding is a separate visible adjustment line after the invoice total, outside the VAT base, applied only to cash by default. | [Confirmed Q-155 · G-TAX] | FR-PRC-011 |
| BR-PRC-019 | The server calculation is authoritative; calculator version is recorded on every order. | [Proposed] | FR-PRC-012 |
| BR-PRC-020 | Price/tax snapshots are taken per line at submission (each dine-in round at its own submission) and are immutable after FIRED. | [Confirmed Q-405] | FR-PRC-013, FR-PRC-014 |
| BR-PRC-021 | Price-change policy: customer channels require reconfirmation; staff channels auto-apply with notice. | [Proposed] | FR-PRC-014 |
| BR-PRC-022 | Tax exemptions require a permission, a reference and an audit entry. | [Proposed] | FR-PRC-015 |

## 4. Data touched

| Entity | Owned / read |
|---|---|
| PriceList, PriceListEntry, TaxProfile, TaxCategory, TaxRule, ChargeRule, DiscountReason, DiscountLimit, Promotion, Coupon, CouponRedemption, RoundingRule | Owned |
| Product, Variant, Modifier base prices and tax category | Read (CAT) |
| Branch settings (price mode, rounding, calculation order) | Read (CFG) |
| Order line price snapshot | Written by ORD using the PRC result |

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `pricing.price.manage` | ORG_ADMIN, OWNER |
| `pricing.tax.manage` | ORG_ADMIN, ACCOUNTANT, OWNER |
| `pricing.charge.manage` | ORG_ADMIN, BRANCH_MANAGER |
| `pricing.discount.apply` (within limit; pilot default: cashier ≤ 10%, Q-227) | CASHIER, SUPERVISOR, BRANCH_MANAGER (WAITER may only **request** a discount, [Confirmed Q-228]) |
| `pricing.discount.apply_above_limit` (override) | SUPERVISOR, BRANCH_MANAGER |
| `pricing.service_charge.waive` | SUPERVISOR, BRANCH_MANAGER |
| `pricing.promotion.manage`, `pricing.coupon.manage` | MARKETING_MANAGER, ORG_ADMIN |
| `pricing.tax.exempt` | BRANCH_MANAGER, ACCOUNTANT |

## 6. Open questions and resolved decisions

| ID | Question |
|---|---|
| Q-153 | **Answered 2026-12-21 (primary Q-007):** tax profile "Restaurant (standard)" = VAT 5%, same for dine-in and takeaway; 15% profiles seeded for 3★+ hotel/bar restaurants and catering. Gate G-TAX. |
| Q-154 | **Answered 2026-12-21 (primary Q-113):** yes by default; VAT on (discounted subtotal + service charge); pilot service charge 0%. Gate G-TAX. |
| Q-155 | **Answered 2026-12-21:** invoice shows exact VAT and total; cash rounding to ৳1 is a separate "Rounding" line after the invoice total. Gate G-TAX. |
| Q-156 | Do any pilot clients need tax-inclusive pricing on one channel and exclusive on another? (Assumed no.) |

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C06 rate precision numeric(6,3); CR-C20 ACs aligned to the error catalog | CR-003 / APR-007 |
| v1.2 | 2026-12-21 | CR-C26 `ORDER_DISCOUNT_ALREADY_APPLIED`; CR-C28 check-level service-charge waiver | CR-005 / APR-008 |
