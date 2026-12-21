# State Machines

> Status: Baseline v1.1 · Lifecycle stage: 2 — Document · Related: [conceptual-erd](conceptual-erd.md), [bounded-contexts](bounded-contexts.md), [data-flow](../07-architecture/data-flow.md), [permissions-matrix](../04-requirements/permissions-matrix.md), [workflows](../05-workflows/README.md)

These are the **authoritative** lifecycle definitions. FR files, APIs, UIs and tests must use these state names exactly. **[Proposed]** until baseline approval.

## 0. Principles

1. **Separate machines, never one overloaded status.** Commercial order state, item preparation, fulfillment, payment, check, session and table are independent. Roll-ups are **derived** and never set directly. This is the demo plan's core insight, kept.
2. **Transitions are commands.** A state changes only through a named command that the server validates: permission, guards, version. Clients cannot write states directly. (FR-IAM-005, FR-ORD-004)
3. **Every transition emits a domain event** through the transactional outbox ([ADR-010](../11-adr/ADR-010-outbox-domain-events.md)). Event names follow `<context>.<aggregate>.<past-tense-verb>`, all lowercase snake_case: `ordering.order.submitted`.
4. **Terminal states are final.** Corrections happen through new records (refund, credit note, new order), never by reopening ([ADR-009](../11-adr/ADR-009-money-snapshots-append-only.md)).
5. **Approval-gated transitions** need a permission or a manager override, recorded as an Approval and an AuditEntry (FR-IAM-006, FR-AUD-001).
6. **Offline:** a device may apply a transition locally only if the transition is on the offline allow-list ([offline-and-sync](../07-architecture/offline-and-sync.md)). The server re-validates on sync, and a rejected transition becomes a ConflictCase (FR-SYN-009).

Event context prefixes: `platform`, `organization`, `identity`, `configuration`, `catalog`, `pricing`, `ordering`, `kitchen`, `billing`, `cash`, `customers`, `inventory`, `notifications`, `sync`.

---

## Order (commercial)

```mermaid
stateDiagram-v2
  [*] --> DRAFT : create / park
  [*] --> SUBMITTED : submit (direct)
  DRAFT --> SUBMITTED : submit
  DRAFT --> CANCELLED : discard
  SUBMITTED --> ACCEPTED : accept (auto or staff)
  SUBMITTED --> REJECTED : reject
  SUBMITTED --> CANCELLED : cancel
  ACCEPTED --> IN_PROGRESS : first item fired
  ACCEPTED --> CANCELLED : cancel
  IN_PROGRESS --> FULFILLED : all live items served/collected/delivered
  IN_PROGRESS --> CANCELLED : cancel (approval)
  FULFILLED --> CLOSED : payment status PAID or session CLOSED
  REJECTED --> [*]
  CANCELLED --> [*]
  CLOSED --> [*]
```

| From | To | Trigger / command | Actor & permission | Guards | Side effects & events |
|---|---|---|---|---|---|
| — | DRAFT | `CreateDraftOrder` / park | CASHIER, WAITER (`ordering.order.create`) | Channel enabled for branch; business day OPEN | `ordering.order.drafted` |
| DRAFT / — | SUBMITTED | `SubmitOrder` | Any ordering channel actor; QR guest needs a valid SessionGuestToken | Idempotency key unique or replayed; items available; modifier rules met; prices recomputed (FR-ORD-002/003, FR-PRC-012) | Order number assigned; `ordering.order.submitted` |
| SUBMITTED | ACCEPTED | `AcceptOrder` (or auto per config FR-ORD-005) | WAITER/CASHIER/SUPERVISOR (`ordering.order.accept`) or SYSTEM | Order still valid; for PREPAY channels payment status PAID (FR-PAY-013) | Items move PENDING, or HELD if their course is held; non-held items auto-fire if configured; `ordering.order.accepted` |
| SUBMITTED | REJECTED | `RejectOrder` | WAITER/CASHIER (`ordering.order.accept`) | Reason required | Customer notified; any captured prepayment → refund; `ordering.order.rejected` |
| ACCEPTED | IN_PROGRESS | first `FireItems` | WAITER/CASHIER or SYSTEM (auto-fire) | ≥1 item FIRED | `ordering.order.started` |
| DRAFT / SUBMITTED / ACCEPTED | CANCELLED | `CancelOrder` | creator, or staff with `ordering.order.cancel` | Reason; no captured payment, or refund initiated | `ordering.order.cancelled` |
| IN_PROGRESS | CANCELLED | `CancelOrder` | SUPERVISOR+ (`ordering.order.cancel`) or override | Reason; fired items are voided (prepared items flagged as waste, FR-INV-011 in R3) | Kitchen gets a cancel ticket; `ordering.order.cancelled` |
| IN_PROGRESS | FULFILLED | derived | SYSTEM | Every non-VOIDED item is SERVED, or the order fulfillment is COLLECTED/DELIVERED | `ordering.order.fulfilled` |
| FULFILLED | CLOSED | derived | SYSTEM | Order payment status is PAID (standalone), or the parent session is CLOSED | `ordering.order.closed` |

Rules:
- Adding items to an order in ACCEPTED or IN_PROGRESS is allowed (FR-ORD-006). New items start PENDING, and the order stays in or returns to IN_PROGRESS once they fire. A FULFILLED order that receives new items moves back to IN_PROGRESS. That is the only backward move allowed.
- An order with zero live items after voids is auto-cancelled, with reason `all_items_voided`.

## Order item (preparation)

```mermaid
stateDiagram-v2
  [*] --> PENDING
  PENDING --> HELD : course held
  HELD --> FIRED : fire course
  PENDING --> FIRED : send / auto-fire
  FIRED --> PREPARING : station starts
  FIRED --> READY : bump ready (skip)
  PREPARING --> READY : bump ready
  READY --> PREPARING : recall
  READY --> SERVED : mark served / collected / delivered
  PENDING --> VOIDED : remove (free)
  HELD --> VOIDED : remove (free)
  FIRED --> VOIDED : void (approval)
  PREPARING --> VOIDED : void (approval)
  READY --> VOIDED : void (approval, waste)
  SERVED --> [*]
  VOIDED --> [*]
```

| From | To | Trigger | Actor & permission | Guards | Side effects & events |
|---|---|---|---|---|---|
| PENDING | HELD | `HoldCourse` | WAITER/CASHIER (`ordering.order.fire`) | Course set on item | `ordering.item.held` |
| PENDING / HELD | FIRED | `FireItems` (send, fire course, or auto-fire) | WAITER/CASHIER/SYSTEM (`ordering.order.fire`) | Order ACCEPTED or IN_PROGRESS | Kitchen creates or updates tickets idempotently per `fire_key` (FR-KIT-011); `ordering.item.fired` |
| FIRED | PREPARING | `StartItem` on KDS | KITCHEN_STAFF/BARTENDER (`kitchen.ticket.bump`) | Ticket not CANCELLED | `kitchen.item.started` |
| FIRED / PREPARING | READY | `BumpItem` / ticket bump | KITCHEN_STAFF/BARTENDER/EXPO | — | Ready notification (FR-KIT-012); `kitchen.item.readied` |
| READY | PREPARING | `RecallTicket` | KITCHEN_STAFF/EXPO (`kitchen.ticket.recall`) | Item not yet SERVED | `kitchen.ticket.recalled` |
| READY | SERVED | `MarkServed` / `MarkCollected` / `MarkDelivered` | WAITER/CASHIER/PACKER/RIDER | — | `ordering.item.served` |
| PENDING / HELD | VOIDED | `RemoveItem` | creator | Not fired | No approval; `ordering.item.removed` |
| FIRED / PREPARING / READY | VOIDED | `VoidItem` | `ordering.order.void_item` (SUPERVISOR) or override | Reason code; not SERVED | Change KOT "VOID" (FR-KIT-005); waste flag if PREPARING or READY; any check line reversed; `ordering.item.voided` |

Served items cannot be voided. Use a **refund** or a **comp/discount** on the check instead (FR-PAY-010, FR-PRC-008).

### Order kitchen status (derived, FR-ORD-023)
Kitchen status is **derived on read and never stored** (FR-ORD-023, CR-003). Over the order's non-VOIDED fired items, evaluated top-down:
- all READY or SERVED → **READY**
- some READY or SERVED → **PARTIALLY_READY**
- any PREPARING → **PREPARING**
- any FIRED → **QUEUED**
- otherwise → **NOT_SENT**

The same rule per station gives the expo view (FR-KIT-009). An order is READY only when **every** station is done.

## Order fulfillment

```mermaid
stateDiagram-v2
  [*] --> PENDING
  PENDING --> READY : all live items READY
  READY --> SERVED : dine-in served
  READY --> COLLECTED : takeaway/pickup collected
  READY --> PENDING : item recalled or new item fired (un-ready)
  PENDING --> COLLECTED : early hand-over (override)
  READY --> OUT_FOR_DELIVERY : rider dispatched
  OUT_FOR_DELIVERY --> DELIVERED
  OUT_FOR_DELIVERY --> DELIVERY_FAILED
  DELIVERY_FAILED --> OUT_FOR_DELIVERY : retry
```

| From | To | Trigger | Actor | Guards | Events |
|---|---|---|---|---|---|
| PENDING | READY | derived from items | SYSTEM | all non-VOIDED items READY/SERVED | `kitchen.order.readied` → customer display / SMS (FR-KIT-013, FR-TKW-005) |
| READY | SERVED | derived when all items SERVED (dine-in) | WAITER | — | `ordering.order.served` |
| READY | COLLECTED | `MarkCollected` | CASHIER/PACKER (`fulfillment.pickup.collect`) | Token/name verified (FR-TKW-006); payment PAID unless pay-on-collection is allowed and is captured first | `fulfillment.pickup.collected` |
| READY | PENDING | derived | SYSTEM | A live item goes back to PREPARING (KDS recall, FR-KIT-004) or a new item is fired into the order | — (`kitchen.order.readied` is raised again when READY is reached) |
| PENDING | COLLECTED | `HandOverEarly` | CASHIER/PACKER (`fulfillment.pickup.early_handover`, override) | Reason code; audited | `fulfillment.pickup.collected` |
| READY | OUT_FOR_DELIVERY | `DispatchDelivery` | DISPATCHER | Rider assigned (R3) | `fulfillment.delivery.dispatched` (R3) |
| OUT_FOR_DELIVERY | DELIVERED / DELIVERY_FAILED | `CompleteDelivery` / `FailDelivery` | RIDER/DISPATCHER | Reason on failure | `fulfillment.delivery.completed` / `fulfillment.delivery.failed` (R3) |

## Order payment status (derived)

Derived from the checks that contain the order's lines. For standalone orders there is usually one check.

| Status | Rule |
|---|---|
| UNPAID | Σ captured allocated to the order's lines = 0 |
| PARTIALLY_PAID | 0 < captured < order total |
| PAID | captured ≥ order total (net of voids and discounts) |
| PARTIALLY_REFUNDED | was PAID and 0 < Σ completed refunds < captured |
| REFUNDED | Σ completed refunds = captured |

When a check pays several orders, payment is allocated to orders in proportion to their check lines. This status is for display and reporting only. **Settlement is always judged at check level.**

## Kitchen ticket

```mermaid
stateDiagram-v2
  [*] --> NEW : items fired to station
  NEW --> IN_PROGRESS : first item started
  NEW --> DONE : bump all
  IN_PROGRESS --> DONE : all items READY / bump
  DONE --> RECALLED : recall
  RECALLED --> IN_PROGRESS : resumed
  NEW --> CANCELLED : all items voided
  IN_PROGRESS --> CANCELLED : all items voided
  DONE --> [*]
  CANCELLED --> [*]
```

| From | To | Trigger | Actor | Guards | Side effects & events |
|---|---|---|---|---|---|
| — | NEW | `ordering.item.fired` handler | SYSTEM | Unique `fire_key` (order + round + station); a duplicate returns the existing ticket | KOT print job if a printer is configured (FR-KIT-006); realtime push to station room; `kitchen.ticket.created` |
| NEW | IN_PROGRESS | `StartItem` | KITCHEN_STAFF | — | `kitchen.ticket.started` |
| NEW / IN_PROGRESS | DONE | `BumpTicket`, or all items READY | KITCHEN_STAFF/EXPO | — | `kitchen.ticket.bumped` |
| DONE | RECALLED → IN_PROGRESS | `RecallTicket` | KITCHEN_STAFF/EXPO | Within the recall window (config, e.g. 30 min) | `kitchen.ticket.recalled` |
| NEW / IN_PROGRESS | CANCELLED | all items voided | SYSTEM | — | "CANCEL" KOT; `kitchen.ticket.cancelled` |

Modifications after firing do not mutate the ticket. A **change ticket item** (`is_change=true`) is appended and highlighted (FR-KIT-005).

## Check (bill)

```mermaid
stateDiagram-v2
  [*] --> OPEN
  OPEN --> PARTIALLY_PAID : payment captured < total
  OPEN --> PAID : payments cover total
  PARTIALLY_PAID --> PAID : remaining captured
  OPEN --> VOIDED : void (no captured payments)
  PAID --> [*]
  VOIDED --> [*]
```

| From | To | Trigger | Actor & permission | Guards | Side effects & events |
|---|---|---|---|---|---|
| — | OPEN | `CreateCheck` / `SplitCheck` (by item or seat, whole units only) / `RequestBill` | WAITER/CASHIER (`billing.check.create`), QR guest bill request | All items allocated exactly once across the session's open checks; equal and amount splits are split tender on the same check, not new checks [Confirmed Q-251] | Pre-bill printable (FR-BIL-004); `billing.check.opened` |
| OPEN | OPEN | `ReallocateLines`, `ApplyDiscount`, `AddCharge` | CASHIER (`billing.check.edit`); discounts over the limit need `pricing.discount.apply_above_limit` | No captured payments, or the change is recomputed against the remaining balance | `billing.check.updated` |
| OPEN | PARTIALLY_PAID | payment captured | SYSTEM | captured < total | `billing.check.partially_paid` |
| OPEN / PARTIALLY_PAID | PAID | payment captured | SYSTEM | captured ≥ total (overpay only as cash change or tip) | **Exactly one invoice issued** with the next number of the paying register's series, online or offline (FR-BIL-005, BR-BIL-012) [Confirmed Q-116 · G-TAX]; `billing.check.paid`, `billing.invoice.issued` |
| OPEN | VOIDED | `VoidCheck` | SUPERVISOR (`billing.check.void`) | Zero captured payments | Lines return to unallocated; `billing.check.voided` |

A PAID check cannot be edited. Corrections use **Refund** plus **CreditNote** (FR-BIL-006). Refunds do not change the check's state. The derived order payment status reflects them.

## Payment

```mermaid
stateDiagram-v2
  [*] --> INITIATED
  INITIATED --> CAPTURED : synchronous method (cash, manual card/MFS)
  INITIATED --> PENDING : redirected to gateway / awaiting confirmation
  PENDING --> CAPTURED : verified callback / reconciliation
  PENDING --> FAILED : declined / expired
  INITIATED --> CANCELLED : abandoned
  PENDING --> CANCELLED : customer cancelled
  CAPTURED --> VOIDED : void before shift close / settlement
  CAPTURED --> [*]
  FAILED --> [*]
  CANCELLED --> [*]
  VOIDED --> [*]
```

| From | To | Trigger | Actor & permission | Guards | Side effects & events |
|---|---|---|---|---|---|
| — | INITIATED | `TakePayment` / `CreatePaymentIntent` | CASHIER/WAITER (`payments.payment.capture`), customer (QR/online/kiosk) | Check OPEN or PARTIALLY_PAID; amount ≤ balance (+ tip); idempotency key | `payments.payment.initiated` (R2) |
| INITIATED | CAPTURED | cash or manually recorded card/MFS | CASHIER | Cash requires an OPEN shift on the device's register (FR-CSH-002); a manual reference is mandatory for card/MFS (FR-PAY-003/007) | Cash adds to shift expected cash; `payments.payment.captured` |
| INITIATED | PENDING | gateway redirect | SYSTEM | Provider enabled | `payments.payment.pending` (R2) |
| PENDING | CAPTURED | verified webhook or reconciliation query | INTEGRATION / SYSTEM | Signature verified; provider txn id not processed before (WebhookInbox); amount matches | `payments.payment.captured` |
| PENDING | FAILED / CANCELLED | callback / timeout / user | INTEGRATION / SYSTEM | — | `payments.payment.failed` (R2) / `payments.payment.cancelled` (R2) |
| CAPTURED | VOIDED | `VoidPayment` | SUPERVISOR (`payments.payment.void`) | Same business day and shift still OPEN; gateway supports void, otherwise use a refund | Cash reversed in the shift; `payments.payment.voided` |

PENDING payments older than the configured timeout go to the reconciliation job (FR-PAY-009). A late callback can still move FAILED to CAPTURED only through a **reconciliation case** that a supervisor reviews, never silently.

## Refund

```mermaid
stateDiagram-v2
  [*] --> REQUESTED
  REQUESTED --> APPROVED : approve
  REQUESTED --> REJECTED : reject
  APPROVED --> COMPLETED : money returned
  APPROVED --> FAILED : provider error
  FAILED --> APPROVED : retry
  COMPLETED --> [*]
  REJECTED --> [*]
```

| From | To | Trigger | Actor & permission | Guards | Side effects & events |
|---|---|---|---|---|---|
| — | REQUESTED | `RequestRefund` | CASHIER (`payments.refund.request`) | Refund total ≤ captured − already refunded; reason code | `payments.refund.requested` |
| REQUESTED | APPROVED / REJECTED | `ApproveRefund` / `RejectRefund` | SUPERVISOR/BRANCH_MANAGER (`payments.refund.approve`); auto-approve below a threshold if configured | Approver ≠ requester (unless permitted) | `payments.refund.approved` / `payments.refund.rejected` |
| APPROVED | COMPLETED | cash paid out / gateway refund confirmed | CASHIER / INTEGRATION | Cash refunds need an OPEN shift | **CreditNote issued** (FR-BIL-006); `payments.refund.completed`, `billing.credit_note.issued` |
| APPROVED | FAILED | provider error | INTEGRATION | — | `payments.refund.failed` (R2) |

## Dining session

```mermaid
stateDiagram-v2
  [*] --> OPEN : seat party / first QR order (policy)
  OPEN --> BILL_REQUESTED : bill requested
  BILL_REQUESTED --> OPEN : more items ordered
  OPEN --> SETTLED : all checks PAID
  BILL_REQUESTED --> SETTLED : all checks PAID
  SETTLED --> OPEN : new round added
  SETTLED --> CLOSED : close / auto-close
  OPEN --> CANCELLED : close with no orders
  CLOSED --> [*]
  CANCELLED --> [*]
```

| From | To | Trigger | Actor & permission | Guards | Side effects & events |
|---|---|---|---|---|---|
| — | OPEN | `OpenSession` | HOST/WAITER/CASHIER (`dining.session.open_close`); QR auto-open if `dining.qr_auto_open_session=true` (default, [Confirmed Q-213]) (FR-QR-004) | Table(s) AVAILABLE, RESERVED for this party, or shared-table allowed | Table(s) → OCCUPIED; QR guest tokens may be issued; `dining.session.opened` |
| OPEN | OPEN | `TransferSession`, `CombineTables`, `ReassignWaiter` | WAITER/SUPERVISOR | Target table available / combinable | SessionTable rows changed; old table → CLEANING; `dining.session.transferred` |
| OPEN | BILL_REQUESTED | `RequestBill` (QR, waiter) | guest / WAITER | ≥1 live item | Table display BILL_REQUESTED; waiter notified; `dining.session.bill_requested` |
| OPEN / BILL_REQUESTED | SETTLED | derived | SYSTEM | Every live item allocated to a check, and all checks PAID | `dining.session.settled` |
| SETTLED | OPEN | `SubmitOrder` into the session | guest/staff | — | `dining.session.reopened` |
| SETTLED | CLOSED | `CloseSession`, or auto-close after N minutes | WAITER/CASHIER or SYSTEM | No unpaid live items | **All guest tokens revoked** (FR-QR-005); table → CLEANING; `dining.session.closed` |
| OPEN | CANCELLED | `CloseSession` | WAITER | No orders, or all orders CANCELLED/REJECTED | Tokens revoked; table → AVAILABLE; `dining.session.cancelled` |

### Session SETTLED rule
A session is SETTLED **iff** every non-VOIDED order item of every non-cancelled order in the session is fully allocated to checks **and** every such check is PAID.

## Table display state (derived)

Tables have no stored lifecycle apart from `OUT_OF_SERVICE` and `CLEANING` flags. Display state is computed in priority order:

| Priority | State | Condition |
|---|---|---|
| 1 | OUT_OF_SERVICE | table flagged inactive/out of service |
| 2 | BILL_REQUESTED | any OPEN session on the table is BILL_REQUESTED |
| 3 | OCCUPIED | any OPEN/SETTLED session occupies the table |
| 4 | CLEANING | cleaning flag set (on session close or transfer) until `MarkTableClean` |
| 5 | RESERVED | reservation (R3) starts within the hold window (config, e.g. 30 min) |
| 6 | AVAILABLE | otherwise |

`MarkTableClean` (WAITER/HOST) clears the cleaning flag. Each change to the derived state, cleaning included, is pushed as `dining.table.state_changed` for floor views (FR-DIN-001).

## Shift

```mermaid
stateDiagram-v2
  [*] --> OPEN : open with float count
  OPEN --> CLOSING : start close (count)
  CLOSING --> OPEN : cancel close
  CLOSING --> CLOSED : variance within threshold
  CLOSING --> PENDING_APPROVAL : variance above threshold
  PENDING_APPROVAL --> CLOSED : manager approves
  CLOSED --> [*]
```

| From | To | Trigger | Actor & permission | Guards | Side effects & events |
|---|---|---|---|---|---|
| — | OPEN | `OpenShift` | CASHIER (`cash.shift.open`) | Register has no other OPEN shift; business day OPEN | `cash.shift.opened` |
| OPEN | OPEN | `PaidIn`, `PaidOut`, `NoSale`, `CashDrop` | CASHIER; `cash.drawer.no_sale` for no-sale | Reason code | CashMovement appended; drawer kick; `cash.movement.recorded` |
| OPEN | CLOSING | `StartCloseShift` | CASHIER | Policy check on open orders and unpaid checks (FR-CSH-006): block, transfer to the next shift, or transfer to a manager | X/Z data frozen; `cash.shift.closing` |
| CLOSING | CLOSED | `SubmitCount` | CASHIER | abs(variance) ≤ threshold (pilot default ±৳100, auto-accepted with a note) [Confirmed Q-211]; card totals reconciled against the terminal settlement slip [Confirmed Q-006] | Z report (FR-CSH-007); `cash.shift.closed` |
| CLOSING | PENDING_APPROVAL → CLOSED | `SubmitCount` → `ApproveVariance` | BRANCH_MANAGER (`cash.shift.approve_variance`) | Variance above ±৳100; reason for variance | `cash.shift.variance_approved`, `cash.shift.closed` |

## Business day

```mermaid
stateDiagram-v2
  [*] --> OPEN
  OPEN --> CLOSING : start day close
  CLOSING --> OPEN : abort
  CLOSING --> CLOSED : all checks done
  CLOSED --> [*]
```

| From | To | Trigger | Actor & permission | Guards | Side effects & events |
|---|---|---|---|---|---|
| — | OPEN | first shift open, or scheduled auto-open at the configured day start | BRANCH_MANAGER / SYSTEM | Previous day CLOSED, or auto-closed with exceptions | Order number sequence reset (FR-ORD-016); `cash.business_day.opened` |
| OPEN | CLOSING | `StartDayClose` | BRANCH_MANAGER (`cash.business_day.close`) | — | New orders blocked except carry-over policy; `cash.business_day.closing` |
| CLOSING | CLOSED | `CompleteDayClose` | BRANCH_MANAGER | All shifts CLOSED; every order settled, voided, or **carried over with a manager reason**; open dine-in sessions crossing the business-day cutoff (default 04:00) carry over automatically; unpaid takeaway resolved or explicitly carried over [Confirmed Q-254 · G-ACCT]; no PENDING payments, or they are moved to the reconciliation queue; **no unresolved sync conflicts** (BR-SYN-019) | Daily reports finalized; sold-out auto-reset (FR-CAT-010); `cash.business_day.closed` |

## Device

```mermaid
stateDiagram-v2
  [*] --> PENDING_PAIRING : register device record
  PENDING_PAIRING --> ACTIVE : pairing code redeemed
  ACTIVE --> SUSPENDED : suspend
  SUSPENDED --> ACTIVE : resume
  ACTIVE --> REVOKED : revoke
  SUSPENDED --> REVOKED : revoke
  REVOKED --> [*]
```

| From | To | Trigger | Actor & permission | Guards | Side effects & events |
|---|---|---|---|---|---|
| — | PENDING_PAIRING | `RegisterDevice` | BRANCH_MANAGER/ORG_ADMIN (`org.device.pair`) | Entitlement device limit (FR-PLT-006) | One-time pairing code (short TTL); `org.device.changed` |
| PENDING_PAIRING | ACTIVE | `PairDevice` with code | DEVICE | Code valid, unused, unexpired | Device credential issued; config profile delivered; `org.device.paired` |
| ACTIVE | SUSPENDED / ACTIVE | `SuspendDevice` / `ResumeDevice` | BRANCH_MANAGER | — | Sessions blocked; `org.device.suspended` / `org.device.changed` |
| ACTIVE / SUSPENDED | REVOKED | `RevokeDevice` | BRANCH_MANAGER/ORG_ADMIN | — | Credential revoked; local data wipe instruction on next contact; un-synced commands **still accepted once** if signed before revocation and flagged for review; `org.device.revoked` |

## Service request

```mermaid
stateDiagram-v2
  [*] --> OPEN
  OPEN --> ACKNOWLEDGED : staff acknowledges
  ACKNOWLEDGED --> RESOLVED : done
  ACKNOWLEDGED --> CANCELLED : session closes
  OPEN --> RESOLVED : done directly
  OPEN --> CANCELLED : guest cancels / session closes
  RESOLVED --> [*]
  CANCELLED --> [*]
```

| From | To | Trigger | Actor | Guards | Events |
|---|---|---|---|---|---|
| — | OPEN | `RaiseServiceRequest` (call waiter, water, cutlery, bill) | QR guest / WAITER | Session OPEN; per-type rate limit (FR-QR-014) | Routed to assigned waiter, then section, then all (FR-DIN-008); `dining.service_request.raised` |
| OPEN | ACKNOWLEDGED | `Acknowledge` | WAITER | — | Guest sees "on the way"; `dining.service_request.acknowledged` |
| OPEN / ACKNOWLEDGED | RESOLVED | `Resolve` | WAITER | — | Response time recorded (FR-DIN-009); `dining.service_request.resolved` |
| OPEN / ACKNOWLEDGED | CANCELLED | guest cancels (OPEN only) / session close | guest / SYSTEM | — | `dining.service_request.cancelled` |

## Domain event catalog (summary)

| Context | Events |
|---|---|
| ordering | `order.drafted`, `order.submitted`, `order.accepted`, `order.rejected`, `order.started`, `order.fulfilled`, `order.served`, `order.closed`, `order.cancelled`, `item.held`, `item.fired`, `item.served`, `item.removed`, `item.voided` |
| dining | `session.opened`, `session.transferred`, `session.bill_requested`, `session.settled`, `session.reopened`, `session.closed`, `session.cancelled`, `table.state_changed`, `service_request.raised/acknowledged/resolved/cancelled` |
| kitchen | `ticket.created`, `ticket.started`, `ticket.bumped`, `ticket.recalled`, `ticket.cancelled`, `item.started`, `item.readied`, `order.readied` |
| fulfillment | `pickup.collected`, `delivery.dispatched/completed/failed` (R3) |
| billing | `check.opened`, `check.updated`, `check.partially_paid`, `check.paid`, `check.voided`, `invoice.issued`, `credit_note.issued` |
| payments | `payment.captured/voided`, `payment.initiated/pending/failed/cancelled` (R2), `refund.requested/approved/rejected/completed`, `refund.failed` (R2) |
| cash | `shift.opened`, `shift.closing`, `shift.closed`, `shift.variance_approved`, `movement.recorded`, `business_day.opened/closing/closed` |
| catalog | `version.published`, `availability.changed` (sold-out toggle) |
| org | `device.paired/changed/suspended/revoked` |
| sync | `command.replayed`, `conflict.raised`, `conflict.resolved` |

Every event uses the [event envelope](../13-detailed-design/events/envelope.schema.json): `eventId` (UUIDv7), `type`, `version`, `tenantId`, `branchId`, `aggregate` (type, id, version), `occurredAt`, `publishedAt`, `correlationId`, `causationId`, `actor` (kind, user, device, channel) and `payload`. The full list is the [event catalog](../13-detailed-design/events/event-catalog.md) ([realtime](../07-architecture/realtime.md), [data-flow](../07-architecture/data-flow.md)).

## Open points

| Tag | Item |
|---|---|
| [Open Q-252] | Auto-close delay for SETTLED sessions, and whether QR guests can keep viewing their receipt after close (read-only link) |
| [Confirmed Q-253] | **Answered 2026-12-21:** no recall after SERVED. A quality complaint creates a **remake** item at ৳0 with a reason code and manager approval (FR-ORD-026); the original line is never edited. |
| [Confirmed Q-254 · G-ACCT] | **Answered 2026-12-21 (primary Q-404):** day close requires every order settled, voided or carried over with a manager reason; dine-in sessions crossing the cutoff (default 04:00) carry over automatically; unpaid takeaway must be resolved or explicitly carried over; unresolved sync conflicts block close. Carried-over revenue falls on the settlement day (Q-221). |
| [Assumption R-251] | Payment gateways used in R2 support void and/or refund APIs. If not, refunds are executed manually outside the system and recorded with a reference. |

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C08 added transitions; kitchen status derived; CR-C09/C18 event names aligned to the event catalog; CR-C23 envelope fields | CR-003 / APR-007 |
