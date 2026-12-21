# Conceptual Data Model (ERD)

> Status: Baseline v1.1 · Lifecycle stage: 2 — Document · Related: [bounded-contexts](bounded-contexts.md), [state-machines](state-machines.md), [ADR-003](../11-adr/ADR-003-postgresql-multitenancy-rls.md), [ADR-008](../11-adr/ADR-008-uuidv7-idempotency.md), [ADR-009](../11-adr/ADR-009-money-snapshots-append-only.md), [requirements catalog](../04-requirements/README.md)

This is a **conceptual** model: entities, relationships and key attributes only. The physical schema, data dictionary, indexes and constraints come in the next phase (detailed design), after the baseline is approved. **[Proposed]**

## 1. Modelling conventions (apply to every entity)

| Convention | Rule | Why / reference |
|---|---|---|
| Identifiers | `id` is a **UUIDv7**. Clients may generate it (offline devices, idempotent creates). Human-readable numbers (order no., invoice no., token) are separate attributes. | [ADR-008](../11-adr/ADR-008-uuidv7-idempotency.md), FR-ORD-002, FR-SYN-003 |
| Tenant ownership | Every tenant-owned entity has `tenant_id`. Every operational entity also has `branch_id`. Platform-level entities (Plan, PlatformUser) have no `tenant_id`. | [ADR-003](../11-adr/ADR-003-postgresql-multitenancy-rls.md), NFR-SEC-001 |
| Concurrency | Mutable aggregates (Order, DiningSession, Check, Shift, Table, CatalogVersion draft, SettingValue) have a `version` integer for optimistic concurrency | FR-ORD-019 |
| Money | Integer **minor units** (poisha) plus a `currency` code at tenant/branch level. Rates are decimals with explicit precision. | [ADR-009](../11-adr/ADR-009-money-snapshots-append-only.md), FR-PRC-011 |
| Snapshots | Order lines copy catalog and pricing facts at submission: name (EN/BN), variant, modifiers, unit price, discounts, tax lines, station, course. Later catalog changes never alter history. | FR-PRC-013 |
| Financial immutability | Payment, Refund, Invoice, CreditNote, CashMovement, LoyaltyTransaction, StockMovement and AuditEntry are **append-only**. They are never updated in business terms and never deleted. A correction is a new reversing record. | FR-BIL-006, FR-AUD-001 |
| Master data deletion | Master data (Product, Table, Station, Role, Device…) is **soft-deleted/deactivated** (`active=false`, `archived_at`) once referenced, so history stays resolvable | [Proposed] |
| Personal data | Customer PII sits in CustomerProfile and Address only. Orders carry a `customer_id` plus a minimal snapshot (display name, masked phone). Deletion requests anonymize the profile but keep financial records. | FR-CUS-008, NFR-PRIV-002 |
| Attribution | Operational records carry `created_by_user_id`, `device_id`, `channel` and timestamps (`created_at`, `occurred_at` for offline-created records) | FR-ORD-021 |
| Business day | Operational and financial records carry `business_day_id`; the business day is not the calendar date | FR-ORD-017, FR-CSH-008 |

## 2. Resolving the "we must not assume" relationships

| Wrong assumption (demo plan §8.2) | How the model resolves it |
|---|---|
| One order = one payment | Payments attach to **Checks**, not to orders. An order's lines can be allocated to one or more checks, and each check can have **1..\* Payments** (mixed methods, partial payments). The order's payment status is **derived** (see [state-machines](state-machines.md#order-payment-status-derived)). |
| One table = one order | A **DiningSession** is a visit. It has **0..\* Orders** (rounds from QR, waiter and POS). A session links to **1..\* Tables** through `SessionTable`, which handles combined tables. A large shared table can host **several concurrent sessions**. |
| One order = one kitchen ticket | Each time items are fired, Kitchen creates **one KitchenTicket per Station per fire event** (round/course). An order therefore has 0..\* tickets, and each TicketItem points to one OrderItem. |
| One customer = one bill | A session or order can have **1..\* Checks**. **CheckLine** allocates an OrderItem, or **whole units** of it, to a check. That covers splits by item and by seat. Equal and custom-amount splits are **split tender**: one check, several payments. There are no fractional quantities in R1 [Confirmed Q-251 · G-TAX]. The sum of allocations equals the line total (invariant). |
| Completed payment = food served | Payment state (Check/Payment) and preparation/fulfillment state (OrderItem, Order fulfillment) are **independent state machines** with separate roll-ups. |

## 3. Cross-context overview

```mermaid
erDiagram
  TENANT ||--o{ BRAND : owns
  TENANT ||--o{ BRANCH : operates
  BRAND ||--o{ BRANCH : "trades as"
  BRANCH ||--o{ TABLE : has
  BRANCH ||--o{ STATION : has
  BRANCH ||--o{ DEVICE : registers
  TENANT ||--o{ PRODUCT : catalogs
  BRANCH ||--o{ DINING_SESSION : hosts
  DINING_SESSION ||--o{ ORDER : groups
  BRANCH ||--o{ ORDER : receives
  ORDER ||--|{ ORDER_ITEM : contains
  PRODUCT ||--o{ ORDER_ITEM : "snapshotted into"
  ORDER_ITEM ||--o{ TICKET_ITEM : "prepared as"
  KITCHEN_TICKET ||--|{ TICKET_ITEM : lists
  STATION ||--o{ KITCHEN_TICKET : queues
  ORDER_ITEM ||--o{ CHECK_LINE : "allocated to"
  CHECK ||--|{ CHECK_LINE : bills
  CHECK ||--o{ PAYMENT : "settled by"
  CHECK ||--o| INVOICE : "issues"
  SHIFT ||--o{ PAYMENT : "collects (cash)"
  CUSTOMER_PROFILE ||--o{ ORDER : places
  BUSINESS_DAY ||--o{ ORDER : "trades in"
```

## 4. Area models

### 4.1 Organization & tenancy (PLT, ORG)

```mermaid
erDiagram
  PLAN ||--o{ SUBSCRIPTION : "sold as"
  TENANT ||--o{ SUBSCRIPTION : holds
  SUBSCRIPTION ||--o{ ENTITLEMENT : grants
  TENANT ||--o{ SUPPORT_ACCESS_GRANT : approves
  TENANT ||--o{ BRAND : owns
  TENANT ||--o{ BRANCH : operates
  BRAND }o--o{ BRANCH : "BRAND_BRANCH (R3 multi-brand)"
  BRANCH ||--o{ FLOOR : has
  FLOOR ||--o{ ZONE : has
  FLOOR ||--o{ TABLE : contains
  ZONE |o--o{ TABLE : "groups (optional)"
  BRANCH ||--o{ STATION : has
  BRANCH ||--o{ PRINTER : has
  STATION }o--o{ PRINTER : "prints KOT on"
  BRANCH ||--o{ DEVICE : registers
  DEVICE }o--o| STATION : "bound to (KDS)"
  BRANCH ||--o| EDGE_AGENT : "served by"

  TENANT {
      uuid id
      string legal_name
      string country
      string currency
      string timezone
      string status
  }
  PLAN {
      uuid id
      string code
      json limits
  }
  SUBSCRIPTION {
      uuid id
      date start_date
      date end_date
      string status
  }
  ENTITLEMENT {
      uuid id
      string module_or_channel
      int limit_value
  }
  BRANCH {
      uuid id
      uuid tenant_id
      string name
      string vat_bin
      string timezone
      json operating_hours
      string status
  }
  TABLE {
      uuid id
      uuid branch_id
      string number
      int capacity
      bool combinable
      bool active
      int version
  }
  STATION {
      uuid id
      uuid branch_id
      string name
      string kind
  }
  DEVICE {
      uuid id
      uuid branch_id
      string role_mode
      string status
      datetime last_heartbeat
  }
  PRINTER {
      uuid id
      uuid branch_id
      string connection
      string role
      int paper_width
  }
```

Physically a table belongs to a **floor**; its zone is optional and, when set, is on the same floor (`org.dining_table`) [CR-003].

### 4.2 Identity & configuration (IAM, EMP, CFG)

```mermaid
erDiagram
  TENANT ||--o{ USER : employs
  USER ||--o| STAFF_PROFILE : has
  USER ||--o{ ROLE_ASSIGNMENT : holds
  ROLE ||--o{ ROLE_ASSIGNMENT : "assigned via"
  ROLE }o--o{ PERMISSION : grants
  ROLE_ASSIGNMENT }o--o{ BRANCH : "scoped to"
  USER ||--o{ SESSION : opens
  DEVICE ||--o{ DEVICE_CREDENTIAL : authenticates
  USER ||--o{ APPROVAL : "authorizes (override)"
  USER ||--o{ ATTENDANCE_ENTRY : "clocks (R2)"
  SETTING_DEFINITION ||--o{ SETTING_VALUE : "set at level"
  TENANT ||--o{ THEME : brands

  USER {
      uuid id
      uuid tenant_id
      string email
      string phone
      string pin_hash
      string status
  }
  ROLE {
      uuid id
      uuid tenant_id
      string name
      bool is_template
  }
  PERMISSION {
      string code "context.resource.action"
  }
  APPROVAL {
      uuid id
      string action_code
      uuid approver_id
      uuid requester_id
      string reason
      datetime at
  }
  SETTING_DEFINITION {
      string key
      string type
      string lowest_overridable_level
      bool lockable
  }
  SETTING_VALUE {
      uuid id
      string level
      uuid scope_id
      json value
      bool locked
      int version
  }
```

`SETTING_VALUE.level` takes one of PLATFORM, PLAN, TENANT, BRAND, BRANCH, CHANNEL or DEVICE. Resolution is described in [multi-tenancy-and-config](../07-architecture/multi-tenancy-and-config.md).

### 4.3 Catalog & pricing (CAT, PRC)

```mermaid
erDiagram
  CATALOG_VERSION ||--o{ MENU : publishes
  MENU ||--o{ MENU_CATEGORY : orders
  CATEGORY ||--o{ MENU_CATEGORY : "appears in"
  CATEGORY ||--o{ PRODUCT : groups
  PRODUCT ||--|{ VARIANT : "sold as"
  PRODUCT }o--o{ MODIFIER_GROUP : "PRODUCT_MODIFIER_GROUP"
  MODIFIER_GROUP ||--|{ MODIFIER : offers
  COMBO ||--|{ COMBO_SLOT : has
  COMBO_SLOT }o--o{ PRODUCT : "choice of"
  PRODUCT ||--o{ AVAILABILITY_RULE : "restricted by"
  PRODUCT }o--|| TAX_CATEGORY : "taxed as"
  PRODUCT ||--o{ ROUTING_RULE : "routes to station"
  PRICE_LIST ||--o{ PRICE_ENTRY : contains
  PRICE_ENTRY }o--|| VARIANT : prices
  TAX_CATEGORY ||--o{ TAX_RULE : applies
  CHARGE_RULE }o--o{ BRANCH : "applies at"
  PROMOTION ||--o{ COUPON : "redeemed via"

  CATALOG_VERSION {
      uuid id
      uuid tenant_id
      int number
      string status
      datetime published_at
  }
  PRODUCT {
      uuid id
      string name_en
      string name_bn
      string sku
      string course_default
      bool active
  }
  VARIANT {
      uuid id
      string name
      int base_price_minor
  }
  MODIFIER_GROUP {
      uuid id
      int min_select
      int max_select
      bool required
  }
  MODIFIER {
      uuid id
      string name
      int price_delta_minor
      bool is_default
  }
  AVAILABILITY_RULE {
      uuid id
      uuid branch_id
      string channel
      string fulfillment
      json schedule
      bool sold_out
  }
  PRICE_LIST {
      uuid id
      string scope "branch/channel/fulfillment"
      int priority
  }
  TAX_RULE {
      uuid id
      string tax_type "VAT/SD"
      decimal rate
      bool inclusive
      date effective_from
  }
  CHARGE_RULE {
      uuid id
      string kind "service/packaging/delivery"
      json condition
      decimal rate
      int amount_minor
  }
```

Sold-out ("86") is runtime state kept per branch (`AVAILABILITY_RULE.sold_out` / BranchProductState). It sits **outside** the published catalog version, so toggling it needs no republish (FR-CAT-010).

### 4.4 Ordering & dining (ORD, DIN)

```mermaid
erDiagram
  BRANCH ||--o{ DINING_SESSION : hosts
  DINING_SESSION ||--|{ SESSION_TABLE : occupies
  TABLE ||--o{ SESSION_TABLE : "used by"
  DINING_SESSION ||--o{ SESSION_GUEST_TOKEN : "issues (QR)"
  DINING_SESSION ||--o{ ORDER : groups
  DINING_SESSION ||--o{ SERVICE_REQUEST : receives
  ORDER ||--|{ ORDER_ITEM : contains
  ORDER_ITEM ||--o{ ORDER_ITEM_MODIFIER : "customized by"
  ORDER_ITEM ||--o{ ORDER_ITEM_TAX : "taxed by"
  ORDER_ITEM ||--o{ ORDER_ITEM_DISCOUNT : "discounted by"
  ORDER ||--o{ ORDER_EVENT : "timeline"
  BRANCH ||--o{ NUMBER_LEASE : allocates
  RESERVATION }o--o| DINING_SESSION : "becomes (R3)"

  DINING_SESSION {
      uuid id
      uuid branch_id
      string status
      int guest_count
      uuid waiter_id
      datetime opened_at
      int version
  }
  SESSION_GUEST_TOKEN {
      uuid id
      string token_hash
      datetime expires_at
      string status
  }
  ORDER {
      uuid id
      uuid branch_id
      uuid session_id
      string order_no
      string channel
      string fulfillment_type
      string status
      string fulfillment_status
      string payment_status
      uuid business_day_id
      string idempotency_key
      int version
  }
  ORDER_ITEM {
      uuid id
      string name_snapshot
      string variant_snapshot
      int qty
      int unit_price_minor
      int line_total_minor
      string course
      int seat_no
      string prep_status
      uuid station_id_snapshot
      string source_channel
      uuid source_device_id
  }
  ORDER_ITEM_MODIFIER {
      string name_snapshot
      int price_delta_minor
  }
  ORDER_ITEM_TAX {
      string tax_type
      decimal rate
      int taxable_base_minor
      int amount_minor
  }
  ORDER_EVENT {
      uuid id
      string type
      uuid actor_id
      uuid device_id
      datetime occurred_at
      json payload
  }
  SERVICE_REQUEST {
      uuid id
      string kind
      string status
      datetime acknowledged_at
  }
```

Notes:
- **Order = one submission/round context.** For dine-in, every QR or waiter submission into the same session is its own Order (round), linked to the session. Its items keep `source_channel` and `source_device_id` (FR-ORD-021). The POS may also add items to an existing open order (FR-ORD-006). Both patterns roll up to the session.
- `NUMBER_LEASE` (physically `syn.number_lease`; named ORDER_NUMBER_RANGE before CR-003) lets offline devices and the edge agent allocate order numbers that never collide (FR-ORD-016, FR-SYN-006).
- Takeaway, kiosk and online orders have no session. `session_id` is null and the fulfillment type drives the flow.

### 4.5 Kitchen & fulfillment (KIT, DLV, TKW)

```mermaid
erDiagram
  ORDER ||--o{ KITCHEN_TICKET : "fires into"
  STATION ||--o{ KITCHEN_TICKET : queues
  KITCHEN_TICKET ||--|{ TICKET_ITEM : lists
  ORDER_ITEM ||--o{ TICKET_ITEM : "prepared as"
  KITCHEN_TICKET ||--o{ PRINT_JOB : "printed as KOT"
  ORDER ||--o| PICKUP_TASK : "collected via"
  ORDER ||--o| DELIVERY : "delivered via"
  RIDER ||--o{ DELIVERY : "assigned (R3)"

  KITCHEN_TICKET {
      uuid id
      uuid station_id
      string fire_key "order+round+station"
      string status
      datetime fired_at
      datetime done_at
  }
  TICKET_ITEM {
      uuid id
      uuid order_item_id
      int qty
      string status
      bool is_change "void/modify marker"
  }
  PRINT_JOB {
      uuid id
      uuid printer_id
      string kind "KOT/receipt/invoice"
      string status
      int attempts
  }
  PICKUP_TASK {
      uuid id
      string token
      string customer_name
      datetime promised_at
      datetime collected_at
  }
  DELIVERY {
      uuid id
      json address_snapshot
      string zone
      int fee_minor
      string status
  }
```

`fire_key` is unique: firing the same items for the same round and station twice returns the existing ticket (FR-KIT-011).

### 4.6 Billing, payments & cash (BIL, PAY, CSH)

```mermaid
erDiagram
  DINING_SESSION ||--o{ CHECK : "billed by"
  ORDER ||--o{ CHECK : "billed by (no session)"
  CHECK ||--|{ CHECK_LINE : contains
  ORDER_ITEM ||--o{ CHECK_LINE : "allocated by"
  CHECK ||--o{ CHECK_CHARGE : "service/packaging/rounding"
  CHECK ||--o{ PAYMENT : "settled by"
  PAYMENT ||--o| PAYMENT_INTENT : "via gateway"
  PAYMENT ||--o{ REFUND : "reversed by"
  CHECK ||--o| INVOICE : issues
  REGISTER ||--o{ INVOICE_SERIES : "numbers invoices with"
  INVOICE_SERIES ||--o{ INVOICE : numbers
  INVOICE ||--o{ CREDIT_NOTE : "corrected by"
  REGISTER ||--o{ SHIFT : runs
  SHIFT ||--o{ CASH_MOVEMENT : records
  SHIFT ||--o{ DENOMINATION_COUNT : "counted by"
  PAYMENT }o--o| SHIFT : "cash collected in"
  BUSINESS_DAY ||--o{ SHIFT : contains

  CHECK {
      uuid id
      uuid branch_id
      string status
      int subtotal_minor
      int discount_minor
      int charges_minor
      int tax_minor
      int rounding_minor
      int total_minor
      int paid_minor
      int version
  }
  CHECK_LINE {
      uuid id
      uuid order_item_id
      int alloc_qty "whole units (R1)"
      int amount_minor
      int seat_no
  }
  PAYMENT {
      uuid id
      string method
      string status
      int amount_minor
      int tendered_minor
      int change_minor
      string external_ref
      string idempotency_key
      datetime captured_at
  }
  PAYMENT_INTENT {
      uuid id
      string provider
      string provider_txn_id
      string status
      json last_callback
  }
  REFUND {
      uuid id
      int amount_minor
      string reason
      string status
      uuid approved_by
  }
  INVOICE {
      uuid id
      string invoice_no "branch-register-seq"
      uuid register_id
      datetime issued_at
      json tax_breakdown_snapshot
  }
  INVOICE_SERIES {
      uuid id
      uuid register_id
      string prefix "branch-register"
      int sub_series
      int next_seq
      datetime mirrored_at
  }
  CREDIT_NOTE {
      uuid id
      string credit_no
      int amount_minor
      string reason
  }
  SHIFT {
      uuid id
      uuid register_id
      uuid opened_by
      string status
      int opening_float_minor
      int expected_cash_minor
      int counted_cash_minor
      int variance_minor
  }
  CASH_MOVEMENT {
      uuid id
      string kind "paid_in/paid_out/drop/no_sale"
      int amount_minor
      string reason
  }
```

Invariants (detailed in the BIL/PAY FR files):
- Σ CheckLine amounts of an OrderItem = the item's line total, excluding voided items.
- `Check.paid_minor` = Σ captured payments − Σ completed refunds.
- An Invoice is issued once per Check when the check reaches PAID [Confirmed Q-262 · G-TAX]. Invoice numbers are gapless **per register series** (`InvoiceSeries`: `<branch>-<register>-<seq>`), issued by the paying register at the moment of issue, online or offline; the counter is mirrored to the edge agent and resumes from max(cloud, agent, device) on re-pair (FR-BIL-005, BR-BIL-012) [Confirmed Q-116 · G-TAX].
- `CheckLine.alloc_qty` is a whole number in R1. Fractional allocation (`share`) is deferred to R2+ [Confirmed Q-251].
- In R1 one Payment pays exactly one Check. Allocating one payment across checks, and PAYMENT_INTENT (gateways), are R2 [CR-003].

### 4.7 Customers (CUS)

```mermaid
erDiagram
  TENANT ||--o{ CUSTOMER_PROFILE : knows
  CUSTOMER_PROFILE ||--o{ ADDRESS : saves
  CUSTOMER_PROFILE ||--o{ CONSENT : grants
  CUSTOMER_PROFILE ||--o{ ORDER : places
  CUSTOMER_PROFILE ||--o| LOYALTY_ACCOUNT : "earns (R3)"
  LOYALTY_ACCOUNT ||--o{ LOYALTY_TRANSACTION : records
  CUSTOMER_PROFILE ||--o{ FEEDBACK : gives
  CUSTOMER_PROFILE {
      uuid id
      uuid tenant_id
      string phone_e164
      string name
      string status
  }
  CONSENT {
      string purpose
      bool granted
      datetime at
      string source
  }
```

A customer belongs to a **tenant**, not to the platform. The same phone number at two tenants means two separate profiles **[Proposed]**. See [Open Q-250].

### 4.8 Sync, integrations & audit (SYN, INT, AUD)

```mermaid
erDiagram
  DEVICE ||--o{ DEVICE_COMMAND_LOG : submits
  EDGE_AGENT ||--o{ DEVICE_COMMAND_LOG : relays
  DEVICE ||--o{ SYNC_CURSOR : tracks
  DEVICE_COMMAND_LOG ||--o| CONFLICT_CASE : raises
  IDEMPOTENCY_RECORD }o--|| TENANT : "scoped to"
  WEBHOOK_INBOX }o--|| INTEGRATION_ACCOUNT : receives
  OUTBOX_EVENT }o--|| TENANT : publishes
  AUDIT_ENTRY }o--|| TENANT : records

  DEVICE_COMMAND_LOG {
      uuid command_id
      string type
      datetime client_time
      datetime received_at
      string result
  }
  IDEMPOTENCY_RECORD {
      string key
      string request_hash
      json response
      datetime expires_at
  }
  CONFLICT_CASE {
      uuid id
      string kind
      string status
      uuid resolved_by
  }
  OUTBOX_EVENT {
      uuid id
      string event_name
      json payload
      datetime published_at
  }
  WEBHOOK_INBOX {
      string provider_event_id
      string status
      datetime processed_at
  }
  AUDIT_ENTRY {
      uuid id
      string action
      uuid actor_id
      uuid device_id
      json before
      json after
      string reason
      string prev_hash
  }
```

## 5. Entity glossary

| Entity | Context | Description | Key relationships | Lifecycle |
|---|---|---|---|---|
| Tenant | PLT | A client organization (legal customer of the platform) | has Brands, Branches, Subscription | active / suspended / offboarded (FR-PLT-002, 014) |
| Plan / Subscription / Entitlement | PLT | Package, the tenant's contract for it, and the effective rights it grants | Tenant 1..* Subscription → Entitlements | FR-PLT-003..007 |
| Brand | ORG | Restaurant brand (what customers see) | Tenant 1..* Brand; Brand ↔ Branch | active/archived |
| Branch | ORG | Physical outlet or kitchen; the unit of operations, VAT registration and device binding | Floors, Tables, Stations, Devices, Shifts | open/closed + temporary closure (FR-ORG-003) |
| Floor / Zone / Table | ORG | Physical seating layout | Table ↔ DiningSession via SessionTable | [Table display state](state-machines.md#table-display-state-derived) |
| Station | ORG | Preparation station (grill, bar…) | Tickets, Printers, KDS devices | active/archived |
| Device | ORG | Registered terminal in a role mode | Branch, Station, DeviceCredential | [Device](state-machines.md#device) |
| Edge Agent | SYN/ORG | Branch LAN relay, print spooler, sync queue | Branch 1..1 (R1), Devices | Device lifecycle |
| Printer | ORG | ESC/POS receipt or kitchen printer | Station, PrintJob | active/inactive |
| User / StaffProfile | IAM | Person who signs in; staff details | RoleAssignments, Sessions, Approvals | active/locked/disabled |
| Role / Permission / RoleAssignment | IAM | Permission bundles, scoped to tenant, brand or branches | User ↔ Role | versioned |
| Approval | IAM | Recorded manager override for a sensitive action | approver, requester, action | append-only |
| SettingDefinition / SettingValue | CFG | Typed setting and its value at a hierarchy level | level + scope | versioned (FR-CFG-007) |
| CatalogVersion | CAT | Immutable published snapshot of menus and products | Menus, Products | draft → published → superseded (FR-CAT-012) |
| Menu / Category / Product / Variant | CAT | Sellable items and structure | Modifier groups, availability, routing | active/archived |
| ModifierGroup / Modifier | CAT | Customization rules and options | Product ↔ ModifierGroup | active/archived |
| Combo / ComboSlot | CAT | Bundle with selectable slots (R2) | Products | active/archived |
| AvailabilityRule | CAT | Where/when/channel/fulfillment a product is sellable; runtime sold-out flag | Product, Branch | runtime |
| PriceList / PriceEntry | PRC | Price overrides per scope | Variant | effective dated |
| TaxCategory / TaxRule | PRC | VAT/SD rates, inclusive/exclusive mode | Product | effective dated [Verify rates] |
| ChargeRule | PRC | Service, packaging and delivery charges | Branch, channel | effective dated |
| Promotion / Coupon | PRC | Automatic/coded discounts (R2/R3) | Orders | active/expired |
| DiningSession | ORD (DIN) | One party's visit | SessionTables, Orders, Checks, ServiceRequests, GuestTokens | [Dining session](state-machines.md#dining-session) |
| SessionGuestToken | ORD (DIN) | Short-lived token that authorizes QR ordering into a session | Session | issued/expired/revoked (FR-QR-005) |
| Order | ORD | A round/submission or a standalone order with channel and fulfillment type | OrderItems, Tickets, Checks/Lines, Events | [Order](state-machines.md#order-commercial) |
| OrderItem | ORD | Snapshotted line with prep state, seat, course, source | Modifiers, Taxes, Discounts, TicketItems, CheckLines | [Order item](state-machines.md#order-item-preparation) |
| OrderEvent | ORD | Timeline entry for every change | Order | append-only |
| ServiceRequest | ORD (DIN) | Call waiter, water, bill… | Session, Table | [Service request](state-machines.md#service-request) |
| Reservation / WaitlistEntry | ORD (DIN) | Future booking / queue (R3) | Table, Session | R3 |
| KitchenTicket / TicketItem | KIT | Per-station preparation unit per fire event | Station, OrderItems | [Kitchen ticket](state-machines.md#kitchen-ticket) |
| PrintJob | KIT/INT | Spooled KOT/receipt/invoice print | Printer | queued/printed/failed |
| PickupTask | KIT (TKW) | Collection details and token | Order | [Fulfillment](state-machines.md#order-fulfillment) |
| Delivery / Rider | KIT (DLV) | Delivery job (R2/R3) | Order | [Fulfillment](state-machines.md#order-fulfillment) |
| Check / CheckLine / CheckCharge | BIL | A bill and its allocations of order items | Session or Order, Payments, Invoice | [Check](state-machines.md#check-bill) |
| Invoice / CreditNote | BIL | Legal tax document (Mushak 6.3) / its correction (Mushak 6.7) | Check, InvoiceSeries | issued (immutable) |
| InvoiceSeries | BIL | Gap-free invoice number series of one POS register (`<branch>-<register>-<seq>`, sub-series after a lost counter) | Register, Invoices | active → closed (new sub-series) |
| Payment / PaymentIntent | PAY | Money received / gateway interaction | Check, Shift | [Payment](state-machines.md#payment) |
| Refund | PAY | Money returned | Payment | [Refund](state-machines.md#refund) |
| Register / Shift / CashMovement / DenominationCount | CSH | Cash accountability | Payments (cash), BusinessDay | [Shift](state-machines.md#shift) |
| BusinessDay | CSH | Trading day of a branch | Shifts, Orders | [Business day](state-machines.md#business-day) |
| CustomerProfile / Address / Consent | CUS | Customer identity and consent per tenant | Orders | active/anonymized |
| LoyaltyAccount / LoyaltyTransaction | CUS | Points (R3) | Customer | append-only txns |
| Ingredient / Recipe / StockMovement … | INV | Inventory (R3) | Products | R3 |
| OutboxEvent | cross | Event written in the same transaction as the state change | — | pending → published |
| IdempotencyRecord | cross | Stored result of a command for its key | — | expires after the retention window |
| DeviceCommandLog / SyncCursor / ConflictCase | SYN | Offline command intake, device sync position, conflicts | Device, Edge Agent | open → resolved |
| WebhookInbox | INT | Deduplicated inbound provider callbacks | IntegrationAccount | received → processed |
| AuditEntry | AUD | Append-only, hash-chained audit record (hash chain R2) | actor, device | append-only |

## 6. Open points and resolved decisions

| Tag | Item |
|---|---|
| [Open Q-250] | Should a customer's identity (phone) be shared across brands of the same tenant (yes, proposed) and across tenants (no, proposed)? This affects loyalty and privacy consent. |
| [Confirmed Q-251 · G-TAX] | **Answered 2026-12-21:** no fractional quantities in R1. Item splits move whole lines or whole units to separate checks; amount splits are split tender on one check (one pizza shared by three = one line, three tenders). One invoice per check (Q-262). Fractional `CheckLine.share` is deferred to R2+. |
| [Confirmed Q-116 · G-TAX] R-250 | **Answered 2026-12-21:** invoice numbering is gap-free **per register series**, so each register can issue final numbers offline; there are no provisional numbers. If G-TAX rejects per-register series, the edge agent issues a single branch series (risk R-502). See [bangladesh-context](../03-business-domain/bangladesh-context.md) §2. |

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C05 table belongs to a floor, zone optional; CR-C17 physical names (number lease, one payment per check) | CR-003 / APR-007 |
