# ORD — Ordering and dining sessions (schema `ord`)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · DDL: [sql/120_ord.sql](sql/120_ord.sql) · Related: [FR-ORD](../../04-requirements/functional/FR-ORD.md), [FR-DIN](../../04-requirements/functional/FR-DIN.md), [FR-QR](../../04-requirements/functional/FR-QR.md), [FR-TKW](../../04-requirements/functional/FR-TKW.md), [business-rules](../../04-requirements/business-rules.md) (BR-ORD, BR-DIN, BR-QR), [state-machines](../../06-domain-model/state-machines.md), [conceptual-erd §4.4](../../06-domain-model/conceptual-erd.md), [ADR-009](../../11-adr/ADR-009-money-snapshots-append-only.md), [ADR-012](../../11-adr/ADR-012-authentication-devices-pin.md), [workflows 01–04, 12](../../05-workflows/README.md), [kit](kit.md), [prc](prc.md), [design-conventions](../design-conventions.md)

`ord` is the single entry point for orders from every channel (QR, kiosk, POS, waiter, online, phone; aggregator in R3). It holds:
- dining sessions, the tables they occupy, and the QR guest tokens of a session;
- orders: a dine-in **round** under a session, or a standalone takeaway, pickup or kiosk order;
- order items with their full catalog, price and tax snapshot, plus their modifiers, tax lines and discounts;
- the append-only order timeline;
- service requests;
- the cloud display-number counters, and the reason-code lists.

**Model decisions.**
- **Every submission is its own order.** A dine-in session has many orders (rounds): `session_round_no` 1, 2, …. The session is what gets billed (`bil.check` belongs to the session, or to the order when there is no session).
- **Commercial status and fulfillment status are two machines.** `status` and `fulfillment_status` are separate columns. Kitchen status and payment status are **derived, never stored**: kitchen status from `order_item.prep_status` / `kit`, payment status in `bil`/`pay`.
- **Snapshots at submission (ADR-009).** An order item copies everything later documents need. After the item is fired, the snapshot is frozen by a trigger; a change after fire is a void plus a new line.
- **Item-level totals only.** `ord.order` holds the item totals (gross, discount, net, tax, total). Check-level charges (service, packaging), order-level discounts and cash rounding are applied in `bil`; an order-level discount comes back here only as per-item `ORDER_ALLOCATION` rows.

## 1. ERD

```mermaid
erDiagram
  BRANCH ||--o{ DINING_SESSION : hosts
  DINING_SESSION ||--|{ SESSION_TABLE : occupies
  DINING_TABLE ||--o{ SESSION_TABLE : "used by"
  DINING_SESSION ||--o{ SESSION_GUEST_TOKEN : "guest browsers"
  DINING_TABLE ||--o{ SESSION_GUEST_TOKEN : "scanned at"
  DINING_SESSION |o--o{ ORDER : "rounds"
  SESSION_GUEST_TOKEN |o--o{ ORDER : "submitted by"
  ORDER ||--|{ ORDER_ITEM : contains
  ORDER_ITEM ||--o{ ORDER_ITEM_MODIFIER : "selected"
  ORDER_ITEM ||--o{ ORDER_ITEM_TAX : "taxed by"
  ORDER_ITEM ||--o{ ORDER_ITEM_DISCOUNT : "discounted by"
  ORDER_ITEM |o--o{ ORDER_ITEM : "remake of"
  ORDER |o--o{ ORDER : "merged into"
  ORDER |o--o{ ORDER_EVENT : timeline
  DINING_SESSION |o--o{ ORDER_EVENT : timeline
  DINING_SESSION ||--o{ SERVICE_REQUEST : raises
  APPROVAL |o--o{ ORDER_ITEM : "void / remake approval"
  BRANCH ||--o{ ORDER_NUMBER_COUNTER : numbers
```

`business_day_id` (csh), `customer_id` (cus), the catalog and pricing references (cat, prc), `number_lease_id` (syn) and `source_discount_id` (bil) are soft references with no FK.

## 2. Tables

All 11 tables are tenant-scoped, with RLS ENABLE + FORCE and policy `tenant_isolation`. None is platform-global.

| Table | Key columns | Purpose |
|---|---|---|
| `ord.dining_session` | `business_day_id`, `status`, `share_label`, `guest_count`, `waiter_user_id`, `opened_via` (STAFF/QR_AUTO/RESERVATION), `first_qr_round_accepted_at`, `pin_sha256`, `close_kind`, `last_activity_at`, `version` | One party's visit (FR-DIN-002) |
| `ord.session_table` | `table_id`, `is_primary`, `joined_at`, `left_at`, `left_reason` | Tables a session occupies over time: combine and transfer (FR-DIN-004/005) |
| `ord.session_guest_token` | `token_sha256`, `table_id`, `qr_token_version`, `guest_label`, `idle_expires_at`, `pin_failed_attempts`, `revoked_at`, `revoke_reason` | QR guest browser token, hash only (FR-QR-004/005, ADR-012) |
| `ord.order` | `business_day_id`, `dining_session_id`, `session_round_no`, `order_no`, `number_source`, `pickup_token`, `channel`, `fulfillment_type`, `status`, `fulfillment_status`, `acceptance_*`, `escalation_level`, pricing context, totals, lifecycle timestamps, attribution | One order or round (FR-ORD-001) |
| `ord.order_item` | snapshot columns, `quantity`, money columns, `price_source`, `course_*`, `seat_no`, `prep_status`, `fire_no`, `routing_snapshot`, attribution, remake, void and transfer columns | One snapshotted line (FR-ORD-001, FR-PRC-013) |
| `ord.order_item_modifier` | name snapshots, `quantity`, `price_delta_minor`, `removed_at` | Modifier selections of a line |
| `ord.order_item_tax` | `tax_type` (VAT/SD), `rate_percent`, `is_inclusive`, `taxable_base_minor`, `amount_minor` | Tax lines of a line (BR-PRC-017) |
| `ord.order_item_discount` | `kind` (MANUAL/COMP/ORDER_ALLOCATION/PROMOTION), `calc_method`, `amount_minor`, `reason_code`, `source_discount_id`, `approval_id`, `removed_at` | Line discounts and comps (FR-PRC-008) |
| `ord.order_event` | `order_id` and/or `dining_session_id`, `event_type`, `from/to_status`, `actor_kind`, `command_id`, `payload`, `occurred_at` | **Append-only** timeline (FR-ORD-015) |
| `ord.service_request` | `request_type`, `status`, `escalation_level`, ack/resolve/cancel facts | Call waiter, water, bill … (FR-DIN-008) |
| `ord.order_number_counter` | PK (`branch_id`, `business_day_id`, `sequence_kind` ORDER/TOKEN), `next_value` | Cloud display-number sequence (FR-ORD-016) |

## 3. Mapping from the conceptual model

| Conceptual (§4.4) | Physical | Note |
|---|---|---|
| DINING_SESSION | `ord.dining_session` | Status OPEN → BILL_REQUESTED ⇄ OPEN → SETTLED → CLOSED, or CANCELLED |
| SESSION_TABLE | `ord.session_table` | Rows are closed (`left_at`), never deleted; active rows drive the derived table state |
| GUEST_SESSION / QR token | `ord.session_guest_token` | Token stored as SHA-256 only; resolved before tenant context by `ord.resolve_guest_token()` |
| ORDER | `ord.order` | Round number, numbering source and escalation added |
| ORDER_ITEM (+ snapshot) | `ord.order_item` | Snapshot columns, routing snapshot and attribution per BR-ORD-029 |
| ORDER_ITEM_MODIFIER | `ord.order_item_modifier` | |
| ORDER_ITEM_TAX | `ord.order_item_tax` | One row per component (VAT, SD) |
| ITEM_DISCOUNT / COMP | `ord.order_item_discount` | A comp is a 100% item discount (`kind = COMP`); a remake is a new ৳0 line |
| ORDER_EVENT (timeline) | `ord.order_event` | Append-only (ADR-009) |
| SERVICE_REQUEST | `ord.service_request` | |
| ORDER_NUMBER_RANGE | `ord.order_number_counter` + `syn.number_lease` (G4) | Offline number blocks belong to `syn`; the cloud counter skips leased ranges |
| REASON_CODE | `aud.reason_code` | Single reason list for all action types (void, cancel, reject with `customer_message`, remake/write-off with `is_waste`, discount); ord stores the code as a snapshot |
| Kitchen status, payment status | not stored | Derived (state-machines.md) |
| Carry-over at day close | `csh.business_day_carry_over` (G3) | `ord` keeps the original `business_day_id` |
| RESERVATION | not modelled | R3; `dining_session.reservation_id` is reserved |

## 4. Design notes

- **State machines (state-machines.md).** The service enforces guards, permissions and approvals. The database backstop is `ord.allowed_transition(machine, from, to)` plus the BEFORE UPDATE triggers `ord.guard_order()`, `ord.guard_order_item()`, `ord.guard_dining_session()` and `ord.guard_service_request()` (ADR-009 §5). The function adds three transitions that state-machines.md does not list (CR candidate):
  - fulfillment READY → PENDING, when a new round or a recall makes a ready order not ready again;
  - fulfillment PENDING → COLLECTED, for an audited early handover (FR-TKW-006);
  - service request ACKNOWLEDGED → CANCELLED, when the session closes.
- **`guard_order()`**:
  - identity (`id`, `tenant_id`, `branch_id`) never changes;
  - after DRAFT, channel, fulfillment type, business day, session, round number, price mode and attribution are fixed (BR-ORD-002);
  - `order_no` never changes once assigned;
  - CLOSED, REJECTED and CANCELLED are final.
- **`guard_order_item()`.** Attribution is immutable (BR-ORD-029). Once the item leaves PENDING/HELD, the snapshot (product, variant, names, quantity, unit price, modifiers, price source, tax category, course, routing) is frozen. Discount, tax and total may still change through comps and allocations, and seat and note may change.
- **Numbering (FR-ORD-016, FR-SYN-006).** A DRAFT has no number. At submission the cloud takes `order_number_counter.next_value` under a row lock (`number_source = CLOUD`). Offline devices use a block leased from `syn.number_lease` (`LEASE`, with `number_lease_id`) or, as a last resort, a device-prefixed number (`DEVICE_PREFIX`, "P1-0001"). Uniqueness per branch per business day is enforced by `uq_order_no` and `uq_order_pickup_token`.
- **Acceptance and escalation (BR-QR-004/005, FR-QR-017).** The first QR round of a session always needs staff acceptance (`acceptance_reason = FIRST_QR_ROUND`). Later rounds follow `ordering.acceptance_mode` and the value and quantity caps. Escalation steps (0–3) are written to `escalation_level` and to the timeline.
- **Totals.** `chk_order_net` and `chk_order_total` tie the totals together for both price modes: exclusive `total = net + tax`; inclusive `total = net` with tax contained. The item check `gross = (unit + modifiers) × qty` holds on every row. VOIDED items stay for audit and are excluded from totals and bills.
- **Voids and remakes.**
  - A void from PREPARING or READY always needs `void_approval_id` (CHECK). A void from FIRED needs one when `ordering.void_fired_requires_approval` (default true).
  - Voided-from-prepared items and remake originals are marked `is_waste_candidate` (BR-ORD-016, BR-ORD-035).
  - A remake is a new ৳0 line with `price_source = REMAKE`, a reason and an approval (CHECK).
- **Transfers and merges.** Items move by updating `order_id`, with `transferred_from_order_id/at` and an `item.transferred` event. A merged-away order is CANCELLED with `merged_into_order_id`.
- **Guest tokens.** The cookie holds an opaque random token; the database stores only its SHA-256 (`uq_session_guest_token_hash`). `ord.resolve_guest_token(bytea)` is SECURITY DEFINER, owned by `app_platform`, and executable only by `app_runtime`. It returns tenant, branch, session, token and table ids plus status facts, so the API can answer 401 / 410 SESSION_CLOSED before setting tenant context. `app_readonly` has no SELECT on this table. The idle timeout is 30 minutes (FR-QR-005 / ADR-012); security-architecture says about 3 hours (CR candidate).
- **Offline.** Orders and items carry `occurred_at` (device time), `connectivity_mode` and `source_device_id`. Replays are idempotent through `command_id` on the timeline and the outbox inbox (D-04). A replayed order keeps its device pricing snapshot; a mismatch raises PRICE_MISMATCH in `syn`.
- **Deletes.** `app_runtime` has no DELETE. Removed modifier selections and discounts are soft-removed (`removed_at`). Sessions, orders and items are never deleted: they are cancelled or voided.
- **RLS.** Every table uses the standard `tenant_isolation` policy. Guest requests run in the tenant context resolved from the token, and the API restricts them to their own session (BR-QR-002); this is a service rule, not an RLS rule (SI-ORD-14).

## 5. Service-enforced invariants

| # | Invariant | Rule |
|---|---|---|
| SI-ORD-01 | A status change follows the state machines; guards, permissions and approvals are checked before the update (the trigger is only a backstop) | state-machines.md |
| SI-ORD-02 | An order is created only on the branch's OPEN business day, and `business_day_id` never changes | BR-ORD-025 |
| SI-ORD-03 | A session's `session_round_no` is allocated at submission, gap-free per session | FR-DIN-003 |
| SI-ORD-04 | Order numbers and pickup tokens are never reused within a branch business day, across cloud, lease and device-prefix sources | BR-ORD-023 |
| SI-ORD-05 | Every order is validated against the branch's published catalog version (availability, sold-out, schedule, channel, fulfillment, modifier min/max) and priced by the calculator with the published pricing snapshot; the server recomputes and compares the client quote | BR-ORD-007, FR-PRC-014 |
| SI-ORD-06 | `seat_no` ≤ the session guest count; `variant_id` is set when the product has variants | BR-ORD-019 |
| SI-ORD-07 | An item fires once (`fire_no` set once). A change after fire is void + re-add, producing a change ticket. | BR-ORD-013 |
| SI-ORD-08 | `order.items_gross_minor`, `discount_minor`, `net_minor`, `tax_minor`, `total_minor` equal the sums over live (non-VOIDED) items, and `order_item.tax_minor` equals the sum of its tax lines | ADR-009 |
| SI-ORD-09 | Item discounts respect the role limit or carry an approval. `ORDER_ALLOCATION` rows of one source discount add up to it exactly, with remainder poisha on the largest line. | BR-PRC-008, BR-PRC-013 |
| SI-ORD-10 | A session is SETTLED only when every live item is allocated to a check and all checks are PAID (bil/pay), and CANCELLED only when it has no live orders | BR-DIN-009 |
| SI-ORD-11 | Session tables: per-table session limit (`dining.max_sessions_per_table`), same branch (FK), one primary active table; a transfer closes the old row and opens a new one | BR-DIN-005/006/007 |
| SI-ORD-12 | Guest tokens: issued only for a valid signed table QR of the current `qr_token_version`; revoked at session close/cancel, QR regeneration or 5 wrong PINs; sliding idle expiry | BR-QR-002/003 |
| SI-ORD-13 | At most one active service request per type per session (index); routing and escalation by waiter → section → floor | BR-DIN-011/012 |
| SI-ORD-14 | A guest token reads and writes only its own session's orders and requests; QR orders are always DINE_IN under a session | BR-QR-002 |
| SI-ORD-15 | Rejecting a QR order needs a reason whose `customer_message` is shown to the guest | BR-ORD-011 |
| SI-ORD-16 | Cancelling an IN_PROGRESS order needs a manager approval (`cancel_approval_id`) | FR-ORD-010 |
| SI-ORD-17 | Every command writes exactly one `order_event` per affected subject in the same transaction as the state change and its outbox event | FR-ORD-015 |
| SI-ORD-18 | Phone orders carry a customer phone; `customer_snapshot` holds only a display name and a masked phone | BR-ORD-032, NFR-PRIV-002 |

## 6. Indexes, retention and partitioning

| Table | Indexes beyond PK/unique | Retention | Partitioning |
|---|---|---|---|
| `reason_code` | — | Life of tenant (archived) | none |
| `dining_session` | `ix_dining_session_live`, `_day`, `_waiter` (partial) | ≥ 6 years (NFR-AUD-001) | none in R1 |
| `session_table` | `uq_session_table_active`, `uq_session_table_primary`, `ix_session_table_table_active` (partial) | ≥ 6 years | none |
| `session_guest_token` | `ix_session_guest_token_session` (partial) | 90 days after session close (no financial value); purge by `app_platform` | none |
| `order` | `uq_order_no`, `uq_order_pickup_token`, `uq_order_session_round`, `uq_order_external` (partial); `ix_order_day_status`, `_session`, `_awaiting_acceptance`, `_pickup_queue`, `_customer` | ≥ 6 years | none in R1; candidate: range on `created_at` by year once a tenant passes ~10 M rows |
| `order_item` | `ix_order_item_order`, `_kitchen` (partial), `_remake_of` (partial), `_product` | ≥ 6 years | as `order` |
| `order_item_modifier` | `ix_order_item_modifier_item` (partial) | ≥ 6 years | as `order` |
| `order_item_tax` | — | ≥ 6 years | as `order` |
| `order_item_discount` | `ix_order_item_discount_item` (partial) | ≥ 6 years | as `order` |
| `order_event` | `ix_order_event_order`, `ix_order_event_session` (partial) | ≥ 6 years | none in R1 (append-only, unpartitioned); plan: monthly range on `created_at` when volume requires, PK becomes (`id`, `created_at`) |
| `service_request` | `uq_service_request_active_type`, `ix_service_request_open` (partial) | 2 years (response-time reports) | none |
| `order_number_counter` | — | 90 days after the business day | none |
