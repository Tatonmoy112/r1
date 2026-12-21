# FR-ORD — Central Order Engine

> Status: Baseline v1.2 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [bounded-contexts](../../06-domain-model/bounded-contexts.md) · [state-machines](../../06-domain-model/state-machines.md) · [FR-PRC](FR-PRC.md) · [FR-DIN](FR-DIN.md) · [FR-KIT](FR-KIT.md) · [FR-SYN](FR-SYN.md) · [ADR-008](../../11-adr/ADR-008-uuidv7-idempotency.md) · [ADR-009](../../11-adr/ADR-009-money-snapshots-append-only.md) · [ADR-010](../../11-adr/ADR-010-outbox-domain-events.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | **Ordering** ([map](../../06-domain-model/bounded-contexts.md)). Dining sessions are in the same context and specified in [FR-DIN](FR-DIN.md). |
| Owns | Order, OrderItem (with modifier selections and price/tax snapshot), OrderEvent (timeline), OrderNumberSequence, BusinessDay reference (owned by CSH, read here) |
| Depends on | Catalog (validate selection, availability), Pricing (calculate), Configuration (channel rules, acceptance mode), IAM (authorization), Organization (branch, table, device), Sync (offline replay) |
| Publishes events | `OrderSubmitted`, `OrderAccepted`, `OrderRejected`, `ItemsFired`, `ItemVoided`, `OrderCancelled`, `OrderFulfilled`, `OrderClosed`, `OrderItemsTransferred` |
| Out of scope | Kitchen ticket creation (KIT reacts to events), checks and payments (BIL/PAY), inventory consumption (INV reacts to events) |

**Core principle [Confirmed]:** every channel (QR, KIOSK, POS, WAITER, ONLINE, PHONE, AGGREGATOR) creates and changes orders **only** through this engine. Channel apps hold no pricing or lifecycle rules of their own.

**Separate state models:** commercial order state (this file), item preparation state (FR-ORD-023, FR-KIT), fulfillment state (FR-ORD-022), and derived payment status (FR-PAY). A paid order can still be in preparation, and a served order can still be unpaid.

## 2. Requirements

### FR-ORD-001 — Single order-intake API for all channels, carrying channel, fulfillment type, source device and actor
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, WAITER, GUEST_CUSTOMER or REGISTERED_CUSTOMER (through any channel app), I want my order created by one common engine, so that pricing, kitchen routing, billing and reporting behave the same everywhere.
- **Details:**
  - Input is a command envelope: `tenantId`, `branchId`, `orderId` (client UUIDv7), `idempotencyKey`, `channel`, `fulfillmentType`, `sourceDeviceId?`, `actor` (user, customer or system), `diningSessionId?`, `tableId?`, `customer?`, `items[]` (productId, variantId, modifier selections, quantity, notes, seat, course, client line ID), `scheduledFor?`, `clientQuote?` (totals the client displayed).
  - Processing, in order:
    1. Authenticate.
    2. Resolve tenant context.
    3. Check entitlement and channel enablement (FR-CFG-004).
    4. Check permission.
    5. Check idempotency (FR-ORD-002).
    6. Validate (FR-ORD-003).
    7. Calculate price (FR-PRC-012).
    8. Persist the order and an outbox event in one transaction.
    9. Return the order with its server totals.
  - Output: order ID, human order number (FR-ORD-016), state `SUBMITTED` or `ACCEPTED` (FR-ORD-005), priced lines, totals, version.
- **Acceptance criteria:**
  - AC-1: Given QR ordering is enabled for branch B, when a guest submits a valid order with channel QR and fulfillment DINE_IN, then an order is created with `channel=QR`, `fulfillmentType=DINE_IN`, linked to the dining session, and `OrderSubmitted` is published.
  - AC-2: Given the same product is ordered from POS, WAITER and QR, when the orders are created, then all three line prices come from the same Pricing calculation for the applicable price list.
  - AC-3: Given the channel KIOSK is not enabled for branch B, when a kiosk device submits an order, then the request is rejected with `CHANNEL_DISABLED` and no order is stored.
  - AC-4: Given an actor without `ordering.order.create` for branch B, when they submit, then the request is rejected with `PERMISSION_DENIED` and an audit entry is written.
  - AC-5: Given a request without `channel` or `fulfillmentType`, when submitted, then it is rejected with a validation error naming the missing field.
- **Business rules:** BR-ORD-001, BR-ORD-002, BR-ORD-003
- **Depends on:** FR-CFG-004, FR-IAM-005, FR-PRC-012, FR-ORD-002, FR-ORD-003, NFR-PERF-002

### FR-ORD-002 — Idempotent submission: client-generated IDs + idempotency key; a duplicate returns the original result
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER on an unstable network, I want to retry a submission safely, so that a double tap or a retry after a timeout never creates two orders or two kitchen tickets.
- **Details:**
  - Every mutating command carries an `Idempotency-Key` (UUIDv7) and client-generated entity IDs.
  - The server stores `(tenantId, idempotencyKey) → request hash, response, status`.
  - Same key + same request hash → return the stored response with HTTP 200 and the header `Idempotent-Replay: true`.
  - Same key + different hash → `IDEMPOTENCY_KEY_REUSED` (422).
  - If the key is still in flight → `REQUEST_IN_PROGRESS` (409, retry-after).
  - Keys are kept for at least the maximum offline duration + 7 days (BR-ORD-005).
  - A second command with a new key but an existing `orderId` is rejected with `DUPLICATE_ENTITY`, and the client must fetch the existing order.
- **Acceptance criteria:**
  - AC-1: Given an order submitted with key K that succeeded, when the same request with key K is sent again, then the original response is returned and no new order, event or ticket is created.
  - AC-2: Given key K was used with payload P1, when payload P2 is sent with key K, then 422 `IDEMPOTENCY_KEY_REUSED` is returned.
  - AC-3: Given two identical requests arrive concurrently, when both are processed, then exactly one order is persisted and both callers receive the same order ID.
  - AC-4: Given an offline device replays 50 commands that were already applied through the edge agent, when they reach the cloud, then all 50 are recognised as duplicates and none is applied twice.
- **Business rules:** BR-ORD-004, BR-ORD-005
- **Depends on:** FR-SYN-003, FR-SYN-008, NFR-REL-002, [ADR-008](../../11-adr/ADR-008-uuidv7-idempotency.md)

### FR-ORD-003 — Server validation of availability, modifier rules, channel/fulfillment restrictions at submission
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want every order validated against the current published catalog, so that guests cannot order sold-out items or invalid combinations.
- **Details:**
  - Checks, all of which must pass:
    - The product and variant exist in the catalog version the branch has published.
    - The product is available for this branch, channel and fulfillment type (FR-CAT-009).
    - The product is not sold out (FR-CAT-010).
    - The menu schedule is active at the business time (FR-CAT-001).
    - Modifier groups meet min/max and required rules (FR-CAT-005).
    - Quantity is ≥ 1 and ≤ the configured per-line max.
    - Notes are ≤ 200 characters.
    - Seat and course are valid.
    - For dine-in, the dining session is OPEN (FR-DIN-002).
  - Errors are returned per line (`lineId`, `code`, `message`) so the client can highlight the offending items.
- **Acceptance criteria:**
  - AC-1: Given an item marked sold out after the guest added it to the cart, when the order is submitted, then the submission fails with `ITEM_UNAVAILABLE` for that line, and no partial order is created.
  - AC-2: Given modifier group "Choose sauce" with min 1, when a line has no selection, then `MODIFIER_REQUIRED` is returned for that line.
  - AC-3: Given a product restricted to DINE_IN, when it is submitted with TAKEAWAY, then `FULFILLMENT_NOT_ALLOWED` is returned.
  - AC-4: Given a breakfast menu ending at 11:00 branch time, when an item from it is submitted at 11:05, then `MENU_NOT_ACTIVE` is returned. Staff with `ordering.order.override_schedule` may override, and the override is audited.
- **Business rules:** BR-ORD-006, BR-ORD-007
- **Depends on:** FR-CAT-001, FR-CAT-005, FR-CAT-009, FR-CAT-010, FR-CAT-012

### FR-ORD-004 — Commercial order lifecycle with enforced transitions
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a SUPERVISOR, I want orders to move only through defined states, so that reports and money are consistent and no step is skipped.
- **Details:**
  - States: DRAFT → SUBMITTED → ACCEPTED → IN_PROGRESS → FULFILLED → CLOSED, with the alternatives REJECTED (from SUBMITTED) and CANCELLED (FR-ORD-010).
  - The authoritative diagram and guard conditions are in [state-machines](../../06-domain-model/state-machines.md).
  - Transitions:
    - Into IN_PROGRESS when the first item is FIRED.
    - Into FULFILLED when all non-voided items are SERVED, or the order fulfillment is COLLECTED or DELIVERED.
    - Into CLOSED when the order is FULFILLED and its derived payment status is PAID (or REFUNDED for a fully refunded order), or when its dining session closes.
  - Every transition writes an OrderEvent (FR-ORD-015) and increments the version.
- **Acceptance criteria:**
  - AC-1: Given an order in SUBMITTED, when a command to mark it FULFILLED arrives, then it is rejected with `INVALID_TRANSITION`.
  - AC-2: Given an order whose items are all SERVED and whose payment status is PAID, when the last payment is captured, then the order moves to CLOSED automatically.
  - AC-3: Given an order in CLOSED, when any item edit is attempted, then it is rejected. Corrections are possible only through refund or credit note (FR-PAY-010, FR-BIL-006).
  - AC-4: Given any transition, when it succeeds, then the timeline shows the previous state, new state, actor, device and timestamp.
- **Business rules:** BR-ORD-008, BR-ORD-009
- **Depends on:** FR-ORD-015, FR-ORD-022, FR-ORD-023, FR-PAY-005

### FR-ORD-005 — Order acceptance: auto-accept or staff accept/reject per channel/branch config
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want to choose whether QR/online orders are accepted automatically or by staff, so that I control what reaches the kitchen.
- **Details:**
  - The setting `ordering.acceptance_mode` (per channel; levels branch and channel) takes the values `AUTO` or `MANUAL`.
  - Staff channels (POS, WAITER, PHONE) are always AUTO.
  - MANUAL orders stay SUBMITTED and notify WAITER/CASHIER devices (FR-NTF-001).
  - Reject requires a reason code. The customer channel shows the rejection.
  - `ordering.acceptance_timeout_minutes` triggers an escalation notification; the order is not auto-rejected unless configured.
- **Acceptance criteria:**
  - AC-1: Given QR acceptance is MANUAL, when a guest submits, then the order is SUBMITTED, items are not fired, and assigned waiter devices receive a notification within NFR-PERF-003 targets.
  - AC-2: Given a WAITER with `ordering.order.accept`, when they accept, then the order becomes ACCEPTED and non-held items are fired.
  - AC-3: Given a reject without a reason, when submitted, then it fails validation.
  - AC-4: Given QR acceptance is AUTO, when a guest submits a valid order, then it becomes ACCEPTED immediately.
  - AC-5: Given a KITCHEN_STAFF user without the accept permission, when they try to accept, then `PERMISSION_DENIED`.
- **Business rules:** BR-ORD-010, BR-ORD-011
- **Depends on:** FR-CFG-008, FR-WTR-006, FR-NTF-001

### FR-ORD-006 — Add items to an open order or dining session as a new round
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a guest at a table, I want to order more food later in my visit, so that everything is billed together.
- **Details:**
  - For DINE_IN, each submission from any channel creates a **new order (round)** under the same dining session. Rounds are not merged into one mutable order, which keeps per-round kitchen tickets and attribution simple (BR-ORD-012).
  - For a staff-held DRAFT order (POS park), items may be appended before submission.
  - Appending to an order that is already ACCEPTED is allowed only from staff channels, as an "add-on" that creates new lines; the new lines are fired as a new ticket.
- **Acceptance criteria:**
  - AC-1: Given an OPEN dining session with one round, when a guest submits again by QR, then a second order is linked to the same session and both appear on the session bill.
  - AC-2: Given a session in BILL_REQUESTED, when a new round is submitted, then it is accepted only if the setting `dining.allow_order_after_bill_request` is true; otherwise `SESSION_BILL_REQUESTED`.
  - AC-3: Given a CLOSED session, when an order is submitted for it, then `SESSION_NOT_OPEN`.
  - AC-4: Each round is priced at **its own submission time** (line snapshot), not at session open **[Confirmed Q-405]**. Given Chicken Burger costs ৳450 when round 1 is submitted and the price changes to ৳480 before round 2, then round 1 lines stay at ৳450 and round 2 lines are ৳480 (FR-PRC-014, ADR-009).
- **Business rules:** BR-ORD-012, BR-ORD-034, BR-DIN-004
- **Depends on:** FR-DIN-003, FR-KIT-011

### FR-ORD-007 — Hold and fire items/courses
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER, I want to hold main courses until starters are finished, so that food arrives in the right sequence.
- **Details:**
  - On acceptance, items with `hold=true` or a held course stay in HELD; others become FIRED.
  - The command `fireCourse(orderId | sessionId, course)` or `fireItems(itemIds)` moves HELD → FIRED and publishes `ItemsFired`.
  - The setting `ordering.auto_fire_after_minutes` per course is optional.
- **Acceptance criteria:**
  - AC-1: Given starters FIRED and mains HELD, when the waiter fires mains, then the main items become FIRED and a kitchen ticket for them is created.
  - AC-2: Given an item already FIRED, when it is fired again, then the command is a no-op success and no duplicate ticket is created.
  - AC-3: Given the order is offline (LAN_ONLY), when a course is fired, then the KDS receives it through the edge agent (FR-SYN-004).
- **Business rules:** BR-ORD-013
- **Depends on:** FR-KIT-007, FR-CAT-016

### FR-ORD-008 — Free edits before items are sent to the kitchen; after sending, changes use void/re-add
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to fix mistakes freely before the kitchen sees them, while sent items stay controlled.
- **Details:**
  - Items in PENDING or HELD may be edited or removed without approval; an event is still logged.
  - Items in FIRED or later cannot be edited. A change means voiding the item (FR-ORD-009) and adding a new line.
- **Acceptance criteria:**
  - AC-1: Given an item in HELD, when its quantity changes from 2 to 1, then the change is saved without approval and the totals are recalculated.
  - AC-2: Given an item in FIRED, when an edit of its modifiers is attempted, then `ITEM_ALREADY_SENT` is returned with a hint to void and re-add.
- **Business rules:** BR-ORD-014
- **Depends on:** FR-ORD-009, FR-PRC-012

### FR-ORD-009 — Void item with reason; approval required once preparation has started; kitchen notified
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER, I want to void an item the guest no longer wants, with manager approval if it is already being cooked, so that the bill is correct and waste is recorded.
- **Details:**
  - Void requires a reason code (configurable list).
  - Approval depends on the item state:
    - PENDING or HELD: no approval.
    - FIRED (not started): approval only if the setting `ordering.void_fired_requires_approval` is true (default true).
    - PREPARING or READY: always requires a manager override (FR-IAM-006).
    - SERVED: cannot be voided. The correction is a refund or a discount.
  - The item becomes VOIDED and keeps its line for audit, with amount excluded from the bill.
  - `ItemVoided` is published with `wasteCandidate=true` if the state was PREPARING or READY (used by INV in R3).
  - The KDS shows the void prominently (FR-KIT-005).
- **Acceptance criteria:**
  - AC-1: Given an item in PREPARING, when a WAITER voids it without override, then `APPROVAL_REQUIRED`.
  - AC-2: Given a SUPERVISOR's PIN override with a reason, when the void is retried, then the item is VOIDED, the audit entry lists both users, and the KDS ticket shows the item struck through within NFR-PERF-003.
  - AC-3: Given an item already SERVED, when a void is attempted, then `ITEM_ALREADY_SERVED`.
  - AC-4: Given a voided item, when the check is generated, then the item appears as voided with amount 0 and is excluded from taxable totals.
- **Business rules:** BR-ORD-015, BR-ORD-016
- **Depends on:** FR-IAM-006, FR-KIT-005, FR-AUD-003

### FR-ORD-010 — Cancel order with reason, under a state-dependent policy
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a SUPERVISOR, I want to cancel an order that will not be fulfilled, with the money and kitchen effects handled correctly.
- **Details:**
  - Policy by state:

    | State | Who | Approval | Effects |
    |---|---|---|---|
    | DRAFT | creator, CASHIER | none | discarded; no number consumed if never submitted |
    | SUBMITTED | staff with `ordering.order.cancel`; customer (online, R2) before acceptance | none | customer notified |
    | ACCEPTED (no item FIRED) | `ordering.order.cancel` | none | — |
    | IN_PROGRESS | `ordering.order.cancel` | manager override | all items VOIDED with waste candidates; KDS notified |
    | FULFILLED / CLOSED | not allowed | — | use refund (FR-PAY-010) |

  - If captured payments exist, cancellation creates a refund request (FR-PAY-010) and the order can't reach CANCELLED until the refunds complete or are approved as store credit (R3).
- **Acceptance criteria:**
  - AC-1: Given an ACCEPTED order with no fired items, when cancelled with a reason, then it becomes CANCELLED and an `OrderCancelled` event is published.
  - AC-2: Given an IN_PROGRESS order, when a CASHIER without override cancels it, then `APPROVAL_REQUIRED`.
  - AC-3: Given a POS takeaway order paid at the counter and still ACCEPTED with no item fired, when cancelled, then a refund request is created automatically and linked. *(R2: the same for a prepaid kiosk or online order.)*
  - AC-4: Given a CLOSED order, when a cancel is attempted, then `INVALID_TRANSITION`.
- **Business rules:** BR-ORD-017, BR-ORD-016
- **Depends on:** FR-ORD-009, FR-PAY-010, FR-IAM-006

### FR-ORD-011 — Order notes and item-level special instructions
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a guest, I want to say "no onions", so that the kitchen prepares it correctly.
- **Details:**
  - Order-level note: ≤ 300 characters. Item note: ≤ 200 characters.
  - Optional allergy flag: `allergy=true` highlights the line on the KDS/KOT.
  - Free text is sanitised (no markup), stored as entered, and shown on KDS, KOT and the check (configurable).
- **Acceptance criteria:**
  - AC-1: Given an item note "No onions" with the allergy flag, when fired, then the KDS line shows the note with the allergy highlight.
  - AC-2: Given a note of 250 characters on an item, when submitted, then `NOTE_TOO_LONG`.
  - AC-3: Given a note containing `<script>`, when displayed in any app, then it renders as plain text.
- **Business rules:** BR-ORD-018
- **Depends on:** FR-KIT-002, NFR-SEC-002

### FR-ORD-012 — Seat assignment of items
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a WAITER, I want to assign items to seat numbers, so that splitting by seat and serving are accurate.
- **Details:** `seat` is an integer from 1 to the session guest count, or 0 for shared. It can be edited until the item is billed on a check. It is used by FR-BIL-002 split-by-seat and shown on the KDS.
- **Acceptance criteria:**
  - AC-1: Given a session with 4 guests, when an item is assigned seat 5, then `INVALID_SEAT`, unless the guest count is updated first.
  - AC-2: Given items on seats 1–4, when the check is split by seat, then 4 checks are produced with the matching items, and shared items are split per BR-BIL rules.
- **Business rules:** BR-ORD-019
- **Depends on:** FR-BIL-002, FR-DIN-002

### FR-ORD-013 — Transfer items between orders/sessions
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a WAITER, I want to move an item that was entered on the wrong table, so that each table's bill is correct.
- **Details:**
  - Moves the item line, snapshot unchanged, to another open order or session of the same branch.
  - Allowed only for items that are not on a paid check.
  - The source and target timelines both record the transfer; the KDS ticket shows the new table.
  - Requires `ordering.order.transfer`.
- **Acceptance criteria:**
  - AC-1: Given an item on Table 5 not yet on a paid check, when transferred to Table 8's session, then it appears on Table 8's order, disappears from Table 5's, and both timelines record `OrderItemsTransferred`.
  - AC-2: Given an item already on a check with captured payments, when a transfer is attempted, then `ITEM_BILLED`.
  - AC-3: Given a target session in another branch, then `CROSS_BRANCH_NOT_ALLOWED`.
- **Business rules:** BR-ORD-020
- **Depends on:** FR-DIN-004, FR-KIT-002

### FR-ORD-014 — Merge and split orders
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to merge two takeaway orders from one customer, or split a large order into two, so that fulfillment and billing match reality.
- **Details:**
  - **Merge:** source orders in the same branch with the same fulfillment type, all unpaid, are combined into a target order. Source orders become CANCELLED with reason `MERGED_INTO:<id>`. Items keep their original source attribution (FR-ORD-021).
  - **Split:** selected unpaid items move to a new order (same session for dine-in).
  - Kitchen tickets are not duplicated: items keep their ticket references.
  - Splitting a bill uses checks (FR-BIL-002), not order splits.
- **Acceptance criteria:**
  - AC-1: Given two unpaid takeaway orders, when merged, then one order contains all lines, the other is CANCELLED with reason MERGED_INTO, and no new kitchen ticket is generated for already-fired items.
  - AC-2: Given an order with a captured payment, when a merge is attempted, then `ORDER_HAS_PAYMENTS`.
- **Business rules:** BR-ORD-021
- **Depends on:** FR-ORD-021, FR-BIL-002

### FR-ORD-015 — Order timeline: every event with actor, device, channel, timestamp
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an AUDITOR or SUPERVISOR, I want to see what happened to an order and who did it, so that disputes can be resolved.
- **Details:**
  - An append-only OrderEvent row is written for every command: created, accepted, rejected, item added/edited/voided/transferred, fired, state change, note change, discount applied (from PRC), check/payment references (from BIL/PAY events).
  - Each event stores actor, approver, device, channel, server time, client time, offline flag and reason.
  - Sensitive events are also written to AUD (FR-AUD-001).
- **Acceptance criteria:**
  - AC-1: Given an order with 10 actions, when the timeline is opened, then 10 events appear in server order with actor names and device labels.
  - AC-2: Given an event created offline, when synced, then it shows both client time and server receive time, plus the offline badge.
  - AC-3: Given a user with the CASHIER role, when they try to delete or edit a timeline event, then no API exists for it.
- **Business rules:** BR-ORD-022
- **Depends on:** FR-AUD-001, FR-SYN-008

### FR-ORD-016 — Human-readable order number per branch per business day, with offline-safe ranges
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As KITCHEN_STAFF and guests, I want short order or token numbers, so that orders can be called out and found easily.
- **Details:**
  - The globally unique ID is the UUIDv7.
  - The display number is a per-branch, per-business-day sequence starting at the configurable start `ordering.number_start` (default 1).
  - Online numbers are assigned by the cloud at submission.
  - Offline numbers come from a pre-allocated range per device or edge agent (FR-SYN-006), e.g. agent range 5001–5999 for the day, or a device prefix `P2-017`.
  - Takeaway tokens may use a separate sequence (setting `ordering.token_sequence`).
  - Numbers are never reused within a business day. Gaps are allowed and explained (cancelled drafts never take a number).
- **Acceptance criteria:**
  - AC-1: Given business day D for branch B, when 3 orders are submitted online, then they receive 1, 2, 3 (or the configured start).
  - AC-2: Given the branch is in LAN_ONLY mode, when POS creates orders, then they receive numbers from the agent's range, which never collide with cloud numbers for the same day.
  - AC-3: Given a new business day, when the first order arrives, then numbering restarts.
  - AC-4: Given two branches of a tenant, then each has its own sequence.
- **Business rules:** BR-ORD-023, BR-ORD-024
- **Depends on:** FR-ORD-017, FR-SYN-006

### FR-ORD-017 — Business day concept (trading day independent of calendar midnight)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER of a restaurant open until 02:00, I want sales after midnight to belong to the same trading day, so that daily reports match how we operate.
- **Details:**
  - The business day is owned by Cash & Shifts (FR-CSH-008). Ordering stamps every order with `businessDayId` at creation.
  - Each branch has a configurable `business_day.cutover_time` (default 04:00 local), used to auto-select the day when none is open.
  - Orders created while the previous day is still OPEN belong to it until it is closed.
- **Acceptance criteria:**
  - AC-1: Given cutover 04:00 and a business day opened on 2027-01-10, when an order is created at 01:30 on 2027-01-11, then it carries business day 2027-01-10.
  - AC-2: Given no OPEN business day for the branch and auto-open enabled, when the first order arrives, then a day is opened automatically and audited; if auto-open is disabled, then `BUSINESS_DAY_NOT_OPEN`.
- **Business rules:** BR-ORD-025
- **Depends on:** FR-CSH-008, FR-CFG-008

### FR-ORD-018 — Scheduled (future) orders
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want to order now for pickup at 19:30, so that the food is fresh when I arrive.
- **Details:**
  - `scheduledFor` must fall within opening hours and the slot capacity (FR-ONL-007).
  - Items stay HELD until `scheduledFor − prepLeadTime`, when the system fires them (FR-KIT-008).
  - The order takes the business day of `scheduledFor`.
- **Acceptance criteria:**
  - AC-1: Given a slot at 19:30 with lead time 20 min, when 19:10 is reached, then the items are FIRED automatically.
  - AC-2: Given a slot outside opening hours, then `SLOT_UNAVAILABLE`.
  - Detail when planned.
- **Business rules:** BR-ORD-026
- **Depends on:** FR-ONL-007, FR-KIT-008

### FR-ORD-019 — Optimistic concurrency (version) on orders; conflicting edits rejected with a clear error
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER and CASHIER editing the same table, I want conflicting changes detected rather than silently overwritten.
- **Details:**
  - Every Order (and DiningSession) has an integer `version`. Mutating commands include `expectedVersion`.
  - A mismatch returns `VERSION_CONFLICT` (409) with the current state. The client refreshes, re-applies the user's intent and asks the user if needed.
  - Pure additions (new rounds, FR-ORD-006) don't need `expectedVersion` on the session, because they don't conflict.
  - Offline conflicts are handled by FR-SYN-009.
- **Acceptance criteria:**
  - AC-1: Given a WAITER and a CASHIER both load order v5, when the CASHIER applies a discount (→ v6) and the WAITER then voids an item with expectedVersion 5, then the WAITER gets `VERSION_CONFLICT` with v6 data and no change is applied.
  - AC-2: Given two guests submit QR rounds to the same session simultaneously, then both rounds succeed.
- **Business rules:** BR-ORD-027
- **Depends on:** FR-SYN-009, NFR-REL-001

### FR-ORD-020 — Order search by number, table, token, customer phone, status, date
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to find an order quickly when a guest comes to the counter.
- **Details:**
  - Search is scoped to the branches the user can access.
  - Default filter: current business day.
  - Results are paginated and include number, channel, fulfillment, table/token, states, total and age.
  - Phone search is an exact match on the normalised number (E.164) and shows the phone masked unless the user has `customers.profile.view_pii`.
- **Acceptance criteria:**
  - AC-1: Given order 42 today, when the cashier searches "42", then it appears first.
  - AC-2: Given a user scoped to Branch A, when they search, then orders from Branch B never appear (also enforced by RLS).
  - AC-3: Given 10,000 orders in the day, when searching by number, then results return within NFR-PERF-002.
- **Business rules:** BR-ORD-028
- **Depends on:** FR-IAM-004, NFR-SEC-001

### FR-ORD-021 — Per-item source attribution (channel, device, user) kept for reporting/audit
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want to know which channel and staff member produced each item, even inside a shared dining session.
- **Details:**
  - Each OrderItem stores `sourceChannel`, `sourceDeviceId`, `createdBy` (user, customer or guest-session reference), plus `addedAt`.
  - These values are kept through transfers and merges.
  - Reporting by channel aggregates at item level (FR-RPT-002).
- **Acceptance criteria:**
  - AC-1: Given a session with QR, WAITER and POS rounds, when the channel report runs, then each item's revenue is attributed to its own source channel.
  - AC-2: Given an item transferred between tables, then its source attribution is unchanged.
- **Business rules:** BR-ORD-029
- **Depends on:** FR-RPT-002

### FR-ORD-022 — Fulfillment lifecycle (pending → ready → served/collected/delivered)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an EXPO or PACKER, I want to track whether an order has reached the customer, independently of payment.
- **Details:**
  - Order fulfillment states: PENDING → READY → SERVED | COLLECTED | (OUT_FOR_DELIVERY → DELIVERED | DELIVERY_FAILED).
  - DINE_IN: READY when all items are READY; SERVED when all items are SERVED (WAITER marks them, FR-WTR-007, or auto-serve on READY if configured).
  - TAKEAWAY: COLLECTED via FR-TKW-006.
  - DELIVERY flows are in FR-DLV (R2/R3).
- **Acceptance criteria:**
  - AC-1: Given a takeaway order with all items READY, when the packer marks it collected after verifying the token, then fulfillment is COLLECTED, and if it is PAID the order moves to CLOSED.
  - AC-2: Given a dine-in order with one item still PREPARING, then fulfillment stays PENDING.
  - AC-3: Given the setting `fulfillment.auto_serve_on_ready=true`, when all items are READY, then items and the order become SERVED automatically.
- **Business rules:** BR-ORD-030
- **Depends on:** FR-ORD-023, FR-TKW-006, FR-WTR-007

### FR-ORD-023 — Order kitchen status derived from item statuses
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER, I want an order shown as ready only when every station has finished its items.
- **Details:**
  - The order kitchen status is derived on read and never stored or set directly [CR-003]. Over non-voided fired items, evaluated top-down (state-machines §Order kitchen status):
    - `READY` if all are READY or SERVED.
    - `PARTIALLY_READY` if some are READY or SERVED.
    - `PREPARING` if any is PREPARING.
    - `QUEUED` if any is FIRED.
    - `NOT_SENT` otherwise.
  - It is recomputed on each item event from KIT.
- **Acceptance criteria:**
  - AC-1: Given an order with grill items READY and bar items PREPARING, then the order shows PARTIALLY_READY, not READY.
  - AC-2: Given the last bar item bumps READY, then the order becomes READY and FR-KIT-012 notifies the waiter.
- **Business rules:** BR-ORD-031
- **Depends on:** FR-KIT-003, FR-KIT-009

### FR-ORD-024 — Phone orders entered via POS (channel = phone)
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a CASHIER taking a phone call, I want to record the order as a phone order with the caller's name and number.
- **Details:**
  - POS selects channel PHONE.
  - Fulfillment is TAKEAWAY or SCHEDULED_PICKUP in R1, DELIVERY in R2.
  - Customer phone is required; name is optional.
  - Payment timing follows FR-TKW-008, typically pay on collection.
- **Acceptance criteria:**
  - AC-1: Given POS phone mode, when an order is created without a phone number, then `CUSTOMER_PHONE_REQUIRED`.
  - AC-2: Given a phone order, then the channel report counts it under PHONE, not POS.
- **Business rules:** BR-ORD-032
- **Depends on:** FR-POS-002, FR-TKW-002

### FR-ORD-025 — Third-party aggregator order ingestion
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want delivery-platform orders to enter the same kitchen queue automatically.
- **Details:**
  - The INT adapter (FR-INT-009) maps external menu IDs to catalog products and creates the order with channel AGGREGATOR and an external reference.
  - The aggregator's prices are stored as received and flagged `externallyPriced`.
  - Detail when planned. [Open Q-150]
- **Acceptance criteria:**
  - AC-1: Given a valid aggregator webhook, when processed twice, then one order exists (idempotent on external order ID).
  - AC-2: Given an unmapped external item, then the order goes to a review queue rather than failing silently.
- **Business rules:** BR-ORD-033
- **Depends on:** FR-INT-009, FR-INT-013

### FR-ORD-026 — Remake or comp an item at zero price, with reason and manager approval
`Release: R1 · Priority: P1 · Status: [Confirmed CR-001]`
- **Story:** As a SUPERVISOR, I want to remake a dish that was wrong or comp an item for a guest at no charge, with a reason, so that the guest is looked after while sales, kitchen work and waste stay accurate.
- **Details:** **[Confirmed Q-253]**
  - **Remake:** creates a new line linked to the original (`remakeOf`), priced at ৳0, fired immediately to the original station with a "REMAKE" flag on the KDS and KOT. The original line is never edited; it stays billed unless separately voided or discounted. The original item's preparation is recorded as waste (`wasteCandidate=true`, used by INV in R3).
  - **Comp:** a line (new or existing, not yet invoiced) is set to ৳0 through a 100% item discount with a comp reason code, so the original price stays visible on reports as "comped value".
  - Both require a reason code and a manager override (SUPERVISOR or BRANCH_MANAGER, FR-IAM-006), per the pilot default limits (Q-227). Owner/manager self-approval is allowed and flagged `self_approved` (Q-104).
  - Recall of an item after SERVED is not supported; a remake is used instead.
  - Allowed offline (LAN_ONLY) within the cached override verifiers; synced as normal commands.
- **Acceptance criteria:**
  - AC-1: Given a SERVED Beef Tehari reported as cold, when a supervisor approves a remake with reason "Quality — cold", then a new ৳0 line linked to the original is FIRED, the KDS shows it flagged "REMAKE", and the original line remains on the check.
  - AC-2: Given a WAITER without override rights requests a remake, then `APPROVAL_REQUIRED` until a SUPERVISOR enters a PIN and reason.
  - AC-3: Given a comp of a ৳250 dessert, then the check shows the line at ৳0 with "Comp: <reason>", taxable value excludes it, and the comps report shows ৳250 comped value.
  - AC-4: Given a line already on an issued invoice, then comp is refused; a refund (FR-PAY-010) is used instead.
  - AC-5: Every remake and comp writes an audit entry with requester, approver, reason and original line.
- **Business rules:** BR-ORD-035, BR-ORD-016
- **Depends on:** FR-ORD-009, FR-IAM-006, FR-KIT-005, FR-PRC-008, FR-AUD-003

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-ORD-001 | Every order has exactly one `channel` and one `fulfillmentType`; neither changes after submission. | [Proposed] | FR-ORD-001 |
| BR-ORD-002 | Orders are always scoped to one tenant and one branch; cross-branch orders are not allowed. | [Proposed] | FR-ORD-001, 013 |
| BR-ORD-003 | Client-sent prices/totals are informational only; the server calculation is authoritative. | [Proposed] | FR-ORD-001, FR-PRC-012 |
| BR-ORD-004 | Every mutating command must carry an idempotency key; commands without one are rejected (`IDEMPOTENCY_KEY_REQUIRED`). | [Proposed] | FR-ORD-002 |
| BR-ORD-005 | Idempotency records are retained ≥ max offline duration + 7 days (default 8 days). | [Proposed] | FR-ORD-002 |
| BR-ORD-006 | A submission is all-or-nothing: one invalid line rejects the whole order. | [Proposed] | FR-ORD-003 |
| BR-ORD-007 | Validation uses the catalog version currently published to the branch, not the device's cached version. Offline orders are revalidated on sync per FR-SYN-008. | [Proposed] | FR-ORD-003 |
| BR-ORD-008 | Only transitions in the state machine are allowed; skipping states is not allowed. | [Proposed] | FR-ORD-004 |
| BR-ORD-009 | A CLOSED order is immutable; corrections use refunds/credit notes. | [Proposed] | FR-ORD-004 |
| BR-ORD-010 | Staff channels (POS, WAITER, PHONE) are always auto-accepted. | [Proposed] | FR-ORD-005 |
| BR-ORD-011 | Rejecting an order requires a reason code; customer-facing message is configurable per reason. | [Proposed] | FR-ORD-005 |
| BR-ORD-012 | Each dine-in submission creates a new order (round) under the dining session. | [Proposed] | FR-ORD-006 |
| BR-ORD-013 | Firing is idempotent per item; an item can be fired only once. | [Proposed] | FR-ORD-007 |
| BR-ORD-014 | Items in FIRED or later are never edited in place. | [Proposed] | FR-ORD-008 |
| BR-ORD-015 | Void approval matrix: PENDING/HELD none; FIRED configurable (default required); PREPARING/READY manager override; SERVED not voidable. | [Proposed] | FR-ORD-009 |
| BR-ORD-016 | Items voided or cancelled from PREPARING/READY are flagged as waste candidates. | [Proposed] | FR-ORD-009, 010 |
| BR-ORD-017 | Orders with captured payments cannot reach CANCELLED until refunds are completed or approved. | [Proposed] | FR-ORD-010 |
| BR-ORD-018 | Free-text notes are length-limited and always rendered as plain text. | [Proposed] | FR-ORD-011 |
| BR-ORD-019 | Seat 0 = shared; seats > guest count are invalid. | [Proposed] | FR-ORD-012 |
| BR-ORD-020 | Items on a check with captured payments cannot be transferred. | [Proposed] | FR-ORD-013 |
| BR-ORD-021 | Only unpaid orders of the same branch and fulfillment type may be merged. | [Proposed] | FR-ORD-014 |
| BR-ORD-022 | Order events are append-only; no update or delete. | [Proposed] | FR-ORD-015 |
| BR-ORD-023 | Display numbers are unique per branch per business day and never reused. | [Proposed] | FR-ORD-016 |
| BR-ORD-024 | Offline numbers come only from ranges pre-allocated to a device/agent. | [Proposed] | FR-ORD-016, FR-SYN-006 |
| BR-ORD-025 | Every order is stamped with the branch's OPEN business day at creation. | [Proposed] | FR-ORD-017 |
| BR-ORD-026 | Scheduled orders fire automatically at `scheduledFor − lead time`. | [Proposed] | FR-ORD-018 |
| BR-ORD-027 | Modifying commands must provide `expectedVersion`; additive rounds do not. | [Proposed] | FR-ORD-019 |
| BR-ORD-028 | Search results are restricted to branches in the user's role scope. | [Proposed] | FR-ORD-020 |
| BR-ORD-029 | Source attribution is set at item creation and never changes. | [Proposed] | FR-ORD-021 |
| BR-ORD-030 | Fulfillment state is independent of payment status; CLOSED requires both FULFILLED and PAID. | [Proposed] | FR-ORD-022, 004 |
| BR-ORD-031 | Order kitchen status is derived and cannot be set directly. | [Proposed] | FR-ORD-023 |
| BR-ORD-032 | Phone orders require a customer phone number. | [Proposed] | FR-ORD-024 |
| BR-ORD-033 | Aggregator orders are idempotent on the external order ID. | [Proposed] | FR-ORD-025 |
| BR-ORD-034 | Each dine-in round is priced and taxed at its own submission time (line snapshot); a price change never alters lines already submitted. | [Confirmed Q-405] | FR-ORD-006, FR-PRC-014 |
| BR-ORD-035 | Remakes and comps never edit the original line; they require a reason code and manager override, and a remake's original preparation is a waste candidate. | [Confirmed Q-253] | FR-ORD-026 |

## 4. Data touched

| Entity | Owned / read | Notes |
|---|---|---|
| Order | Owned | id (UUIDv7), tenantId, branchId, businessDayId, number, channel, fulfillmentType, state, fulfillmentState, kitchenStatus (derived), diningSessionId?, customerRef?, version, totals snapshot |
| OrderItem | Owned | product/variant snapshot (names EN/BN), modifier snapshot, unit price, discounts, tax lines, qty, seat, course, notes, allergy flag, prep state, source attribution |
| OrderEvent | Owned | append-only timeline |
| OrderNumberSequence | Owned | per branch per business day, plus offline ranges (with SYN) |
| IdempotencyRecord | Owned (shared infrastructure table) | key, request hash, response, status, expiry |
| Catalog version, Product, ModifierGroup | Read (CAT) | via public service |
| Price calculation | Read (PRC) | via shared calculator |
| DiningSession | Read/write (same context, DIN) | |
| BusinessDay | Read (CSH) | |

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `ordering.order.create` | CASHIER, WAITER, SUPERVISOR, BRANCH_MANAGER; DEVICE (KIOSK); GUEST_CUSTOMER/REGISTERED_CUSTOMER via channel tokens |
| `ordering.order.accept` | WAITER, CASHIER, SUPERVISOR, BRANCH_MANAGER |
| `ordering.order.fire` | WAITER, CASHIER, SUPERVISOR |
| `ordering.order.void_item` (unsent / fired) | WAITER, CASHIER, SUPERVISOR, BRANCH_MANAGER |
| `ordering.order.void_item_prepared` (override) | SUPERVISOR, BRANCH_MANAGER |
| `ordering.order.cancel` | CASHIER, SUPERVISOR, BRANCH_MANAGER |
| `ordering.order.cancel` (override) | SUPERVISOR, BRANCH_MANAGER |
| `ordering.order.transfer`, `ordering.order.merge_split` | WAITER, CASHIER, SUPERVISOR |
| `ordering.order.override_schedule` | SUPERVISOR, BRANCH_MANAGER |
| `ordering.item.remake_comp` (override) | SUPERVISOR, BRANCH_MANAGER |
| `ordering.order.view` | all operational roles in scope; AUDITOR (read) |
| `ordering.order.view_timeline` | SUPERVISOR, BRANCH_MANAGER, OWNER, AUDITOR |

## 6. Open questions

| ID | Question |
|---|---|
| Q-150 | Which aggregators matter for pilot clients (Foodpanda, Pathao Food, others), and do they offer order-push APIs to POS vendors? (R3) |
| Q-151 | Should guests be able to cancel their own QR round before staff accepts it? (Default proposed: no; ask staff via service request.) |
| Q-152 | **Answered 2026-12-21:** approval is required by default for voiding FIRED-but-not-started items (`ordering.void_fired_requires_approval` = true, Q-227 limits); configurable per branch. [Confirmed Q-152] |

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C08 kitchen status derived (top-down rule); CR-C20 ACs aligned to the error catalog | CR-003 / APR-007 |
| v1.2 | 2026-12-21 | CR-C30 FR-ORD-010 AC-3 R1 example | CR-005 / APR-008 |
