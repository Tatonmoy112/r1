# FR-TKW — Takeaway & Pickup

> Status: Baseline v1.2 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [channel-fulfillment-matrix](../../03-business-domain/channel-fulfillment-matrix.md) · [FR-ORD](FR-ORD.md) · [FR-KIT](FR-KIT.md) · [FR-POS](FR-POS.md) · [03-pos-dine-in-and-takeaway](../../05-workflows/03-pos-dine-in-and-takeaway.md)

## 1. Scope

| Item | Description |
|---|---|
| Nature | **Takeaway is a fulfillment type (TAKEAWAY, SCHEDULED_PICKUP), not a channel. [Confirmed — demo-plan principle kept]** Every channel that supports it (POS, PHONE, KIOSK, ONLINE) creates the order through the common order engine. |
| Owns | Pickup token assignment, pickup slot, collection verification. The fulfillment states live on the order (FR-ORD-022). |
| Depends on | Ordering, Kitchen (ready), Pricing (packaging FR-PRC-006), Payments (prepaid vs pay on collection), Notifications |
| Out of scope | Curbside (R4), lockers |

## 2. Requirements

### FR-TKW-001 — Takeaway orders from POS, phone, kiosk and online all use the common engine
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want every takeaway order, whatever its source, to follow the same rules and appear in one queue, so that staff run one consistent process.
- **Details:** Channels POS and PHONE are in R1; KIOSK and ONLINE in R2. The order carries `fulfillment_type = TAKEAWAY` (ASAP) or `SCHEDULED_PICKUP`. A single pickup queue view (POS and expo) lists all takeaway orders with their channel badge.
- **Acceptance criteria:**
  - AC-1: Given a POS takeaway order and a phone takeaway order, then both appear in the same pickup queue, ordered by promised time.
  - AC-2: Given a product restricted to DINE_IN (FR-CAT-009), when it is added to a takeaway order, then submission is rejected with the item named.
- **Business rules:** BR-TKW-001
- **Depends on:** FR-ORD-001, FR-CAT-009

### FR-TKW-002 — Token/reference number and optional customer name/phone
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want each takeaway order to get a short token, so that the customer and staff can identify it at handover.
- **Details:** The token is the human-readable order number (FR-ORD-016) or a separate short token per branch and business day (format configurable, e.g. `T-047`). The customer name and phone are optional (FR-IAM-011). The phone is required when SMS notification is chosen (R2).
- **Acceptance criteria:**
  - AC-1: Tokens are unique per branch per business day, including those created offline (FR-SYN-006).
  - AC-2: The token is printed on the receipt and on the packing slip or KOT.
- **Business rules:** BR-TKW-002
- **Depends on:** FR-ORD-016, FR-SYN-006

### FR-TKW-003 — Pickup time ASAP or scheduled
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a CASHIER taking a phone order, I want to set a pickup time, so that the food is ready when the customer arrives.
- **Details:** In R1, POS/PHONE can set a pickup time on the same business day, and kitchen fire time is computed per FR-KIT-008 (R2). Until then, scheduled orders show the promised time and staff fire them manually **[Proposed]**. Slot capacity limits apply to online orders (FR-ONL-007).
- **Acceptance criteria:**
  - AC-1: A pickup time in the past, or outside opening hours, is rejected with `VALIDATION_FAILED` naming the field (CR-005).
  - AC-2: The promised time is shown on the queue and the KOT.
- **Depends on:** FR-ORD-018, FR-KIT-008

### FR-TKW-004 — Packaging instructions and charges
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As PACKER, I want packaging instructions on the ticket, and packaging charges applied automatically, so that orders are packed correctly and costs are recovered.
- **Details:** Packaging charge rules come from FR-PRC-006 (per item or per order, by fulfillment type). An order-level packing note (e.g. "separate sauces") is printed on the packing slip.
- **Acceptance criteria:**
  - AC-1: Given the packaging charge "৳10 per order" for TAKEAWAY, then a takeaway check shows the packaging line and dine-in checks do not.
  - AC-2: Packaging charges follow the taxability configured in Pricing.
- **Depends on:** FR-PRC-006

### FR-TKW-005 — Ready notification (display, SMS)
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER, I want to be told when my order is ready, so that I can collect it.
- **Acceptance criteria:**
  - AC-1: When the order fulfillment becomes READY, the token moves to Ready on the display (FR-KIT-013) and an SMS is sent if a phone number and consent exist (FR-NTF-002).
  - AC-2: The SMS is sent at most once per order.
- **Depends on:** FR-KIT-013, FR-NTF-002

### FR-TKW-006 — Collection verification and "collected" status
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER or PACKER, I want to verify the token and payment before handing over, so that the right customer gets the right, paid order.
- **Details:** Search by token, phone or order number. Handover is blocked when the payment status is not PAID and the policy says prepaid (FR-TKW-008), unless payment is collected at that moment. Marking COLLECTED sets the fulfillment to COLLECTED. If the order is PAID, it moves to FULFILLED → CLOSED (FR-ORD-004).
- **Acceptance criteria:**
  - AC-1: Given an unpaid pay-on-collection order, when handover starts, then the POS opens checkout first.
  - AC-2: Given the order is not READY, then marking COLLECTED requires confirmation ("hand over early?") and is audited.
  - AC-3: Given the order is already COLLECTED, then a second collect is rejected and shows who collected it and when.
- **Business rules:** BR-TKW-003, BR-TKW-004
- **Depends on:** FR-ORD-022, FR-PAY-002

### FR-TKW-007 — Late/uncollected order handling
`Release: R2 · Priority: P2 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want uncollected orders flagged and resolved by policy, so that food and money are accounted for.
- **Acceptance criteria:**
  - AC-1: An order READY for longer than X minutes is flagged.
  - AC-2: At business-day close, uncollected prepaid orders must be resolved: collected, refunded per policy, or written off as waste with a reason.
- **Depends on:** FR-CSH-008

### FR-TKW-008 — Prepaid vs pay-on-collection policy per channel
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want to configure whether takeaway is paid before preparation or on collection, per channel, so that risk matches the business.
- **Details:**
  - Setting `payment.timing.<channel>` (FR-CFG-008): PREPAY = PREPAID_BEFORE_FIRE, POSTPAY = PAY_ON_COLLECTION (fire on send).
  - Defaults **[Confirmed Q-107]**:
    - POS: PAY_ON_COLLECTION, i.e. **fire on send** (staff-entered orders are trusted; at the counter the cashier usually takes payment in the same flow). A branch may switch POS takeaway to PREPAID_BEFORE_FIRE.
    - PHONE: PAY_ON_COLLECTION.
    - KIOSK: PREPAID_BEFORE_FIRE (FR-PAY-013, R2).
    - ONLINE: PREPAID_BEFORE_FIRE (R2), unless cash on pickup is enabled (Q-260).
- **Acceptance criteria:**
  - AC-1: Given PREPAID_BEFORE_FIRE, then items are not fired until the check is PAID.
  - AC-2: Given PAY_ON_COLLECTION, then items fire on acceptance and the order stays UNPAID until collection.
- **Business rules:** BR-TKW-004
- **Depends on:** FR-CFG-008, FR-PAY-013

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-TKW-001 | Takeaway is a fulfillment type; the same order, pricing and kitchen rules apply as for any other order | [Confirmed] | all |
| BR-TKW-002 | The pickup token is unique per branch per business day | [Proposed] | FR-TKW-002 |
| BR-TKW-003 | An order can be marked COLLECTED only once; early handover (before READY) is audited | [Proposed] | FR-TKW-006 |
| BR-TKW-004 | Under PREPAID_BEFORE_FIRE, kitchen fire requires payment status PAID | [Proposed] | FR-TKW-006, 008 |
| BR-TKW-005 | At business-day close, every READY-but-uncollected order must be resolved (collect / refund / waste) | [Proposed] | FR-TKW-007 |

## 4. Data touched
Order (fulfillment_type, promised_time, token, packing_note, fulfillment status), check (packaging charge lines), notification messages.

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `fulfillment.pickup.collect` | CASHIER, PACKER, EXPO, SUPERVISOR |
| `fulfillment.pickup.early_handover` | SUPERVISOR, BRANCH_MANAGER |
| `fulfillment.pickup.override_payment_timing` | SUPERVISOR, BRANCH_MANAGER |
| `fulfillment.pickup.write_off_uncollected` | BRANCH_MANAGER |

## 6. Open questions
- **Q-203:** Should takeaway tokens reuse the order number or use a separate short token series (e.g. T-001 per day)? This affects receipt and display design.

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.2 | 2026-12-21 | CR-C26 pickup time → `VALIDATION_FAILED` | CR-005 / APR-008 |
