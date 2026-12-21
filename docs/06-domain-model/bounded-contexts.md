# Bounded Contexts & Module Map

> Status: Baseline v1.0 · Tags: **[Proposed]** unless stated · Related: [ADR-001](../11-adr/ADR-001-modular-monolith.md), [conceptual-erd](conceptual-erd.md), [state-machines](state-machines.md), [requirements catalog](../04-requirements/README.md)

## 1. Why bounded contexts instead of 85 modules

The demo plan lists 85 "module areas". Many are features of one domain (M18 Menu, M19 Modifiers, M20 Combos all belong to *Catalog*). Others are cross-cutting concerns rather than modules (M80 Security, M82 Backup). If we built 85 technical modules, the system would have too many boundaries, lots of cross-module coupling, and duplicated logic.

We group them into **17 bounded contexts**. Each context:
- **owns** its data. No other context writes to its tables.
- exposes a **public application interface**: commands, queries and published domain events.
- has **one ubiquitous language**. See the [glossary](../01-overview/glossary.md).
- is a NestJS module inside the modular monolith, with boundaries enforced by lint rules (NFR-MAINT-002).

The **six ordering channels are not bounded contexts.** They are **interfaces (apps)** that call the same Ordering, Billing and Payments contexts. This is how the platform achieves "many interfaces, one engine". **[Confirmed by D-principle in vision]**

## 2. Context list

| # | Context | Code(s) | Owns (aggregates) | Core responsibility | Upstream of |
|---|---|---|---|---|---|
| 1 | **Platform & Subscription** | PLT | Tenant, Plan, Subscription, Entitlement, SupportAccessGrant | Tenant lifecycle, packages, entitlements, platform ops | everything |
| 2 | **Organization** | ORG | Brand, Branch, Floor, Zone, Table, Station, Device, Printer | Physical and organizational structure; device registry | Catalog, Ordering, Kitchen, Sync |
| 3 | **Identity & Access** | IAM, EMP | User, StaffProfile, Role, Permission, RoleAssignment, Session, DeviceCredential, Customer identity | Authentication, authorization, approvals, workforce | all (authorization) |
| 4 | **Configuration** | CFG | SettingDefinition, SettingValue (per level), Template, Theme | Hierarchical settings, channel/module enablement, templates, localization | all |
| 5 | **Catalog** | CAT | Menu, Category, Product, Variant, ModifierGroup, Modifier, Combo, AvailabilityRule, CatalogVersion | What can be sold, where, when, and how it routes to the kitchen | Pricing, Ordering, Kitchen |
| 6 | **Pricing, Tax & Promotions** | PRC | PriceList, TaxCategory, TaxRule, ChargeRule, DiscountReason, Promotion, Coupon, RoundingRule | Deterministic price/tax calculation (shared calculator library) | Ordering, Billing |
| 7 | **Ordering** | ORD, DIN | Order, OrderItem, DiningSession, ServiceRequest, Reservation, WaitlistEntry, OrderNumberSequence | Order intake and lifecycle, dining sessions, table occupancy, service requests | Kitchen, Billing, Reporting, Inventory |
| 8 | **Kitchen & Fulfillment** | KIT, DLV, TKW | KitchenTicket, TicketItem, StationQueue, FulfillmentTask, Delivery, Rider | Preparation routing, KDS/KOT, expo, ready/pickup/delivery fulfillment | Ordering (status), Notifications |
| 9 | **Billing & Payments** | BIL, PAY | Check, CheckLine, Invoice, CreditNote, Payment, PaymentIntent, Refund, GiftCard, Tip | Checks and splits, invoices, payment capture, refunds, gateway reconciliation | Cash, Reporting, Ordering (status) |
| 10 | **Cash & Shifts** | CSH | Register, Shift, CashMovement, DenominationCount, BusinessDay | Cash accountability, shift and day close | Reporting |
| 11 | **Customers & Loyalty** | CUS | CustomerProfile, Address, LoyaltyAccount, LoyaltyTransaction, Feedback, Complaint, Campaign, Consent | Customer data, loyalty, feedback, marketing | Pricing (rewards), Notifications |
| 12 | **Inventory & Procurement** | INV | Ingredient, Unit, Recipe, StockLocation, StockMovement, Supplier, PurchaseOrder, GoodsReceipt, Stocktake | Stock and cost | Catalog (availability), Reporting |
| 13 | **Reporting** | RPT | Read models / projections, MetricDefinition, ReportExport | Read-only analytics from domain events and replicas | — |
| 14 | **Notifications** | NTF | NotificationTemplate, NotificationMessage, DeliveryAttempt | Staff in-app, SMS, email, push delivery | — |
| 15 | **Audit** | AUD | AuditEntry (append-only) | Immutable record of sensitive actions | — |
| 16 | **Integrations** | INT | IntegrationAccount, AdapterConfig, WebhookInbox, WebhookOutbox, IntegrationLog | Adapters for gateways, SMS, printers (via edge), aggregators, accounting | Payments, Notifications, Ordering |
| 17 | **Sync** | SYN | SyncCursor, DeviceCommandLog, ConflictCase, EdgeAgent, OfflineNumberRange | Offline command replay, dedupe, conflict handling, catalog/config distribution | Ordering, Payments, Cash, Kitchen |

**Cross-cutting concerns (not contexts):**
- Security & privacy: IAM, AUD and NFR-SEC/PRIV.
- Localization: CFG and the UI layer.
- Observability and backup/restore: infrastructure, see [deployment-and-infrastructure](../07-architecture/deployment-and-infrastructure.md).

## 3. Context map

```mermaid
flowchart LR
  subgraph Channels["Channel apps (interfaces only)"]
    QR[QR table]:::ch
    KSK[Kiosk]:::ch
    POS[Cashier POS]:::ch
    WTR[Waiter]:::ch
    ONL[Online storefront]:::ch
    ADM[Admin back office]:::ch
  end

  PLT[Platform & Subscription]
  ORG[Organization]
  IAM[Identity & Access]
  CFG[Configuration]
  CAT[Catalog]
  PRC[Pricing, Tax & Promotions]
  ORD[Ordering]
  KIT[Kitchen & Fulfillment]
  BIL[Billing & Payments]
  CSH[Cash & Shifts]
  CUS[Customers & Loyalty]
  INV[Inventory & Procurement]
  RPT[Reporting]
  NTF[Notifications]
  AUD[Audit]
  INT[Integrations]
  SYN[Sync]

  Channels --> ORD
  Channels --> BIL
  ADM --> CAT & PRC & CFG & ORG & IAM
  PLT -- entitlements --> CFG
  CFG -- effective settings --> ORD & BIL & KIT & CAT
  ORG --> CAT & ORD & KIT
  CAT -- published catalog --> PRC & ORD
  PRC -- price/tax calc --> ORD & BIL
  ORD -- OrderSubmitted/ItemsFired --> KIT
  KIT -- ItemReady/Fulfilled --> ORD
  ORD -- items & session --> BIL
  BIL -- PaymentCaptured --> ORD
  BIL -- cash payments --> CSH
  ORD & BIL & KIT & CSH -- events --> RPT
  ORD & BIL -- events --> INV
  ORD & KIT & BIL -- events --> NTF
  INT <--> BIL & NTF & ORD
  SYN <--> ORD & BIL & CSH & KIT
  IAM -. authz .- ORD & BIL & CSH
  ORD & BIL & CSH & IAM & CFG -- sensitive actions --> AUD
  classDef ch fill:#e0f7fa,stroke:#486AB8;
```

### Integration rules between contexts
1. **Synchronous calls** go only to a context's *public application service*, never to its repository or tables. Example: Ordering calls `Pricing.calculate()` and `Catalog.validateSelection()`.
2. **State changes that other contexts care about** are published as **domain events** through the transactional outbox ([ADR-010](../11-adr/ADR-010-outbox-domain-events.md)). Kitchen ticket creation, reporting projections, notifications and inventory consumption react to events. They are not called inline.
3. **Data a downstream context needs historically is copied (snapshotted)** at the moment of the business event. Example: an order line stores product name, price and tax at submission ([ADR-009](../11-adr/ADR-009-money-snapshots-append-only.md)).
4. **Tenant ID** and, where relevant, **branch ID** travel on every command, query and event.

## 4. Mapping of the 85 demo-plan modules

Release legend: R1 pilot · R2 · R3 · R4 · **OOS** = out of scope for now (re-evaluate on request).

| Demo ID | Demo module | Context | Primary FR IDs | Release | Note |
|---|---|---|---|---|---|
| M01 | Platform Super Admin | PLT | FR-PLT-001..011 | R1 | |
| M02 | Tenant Management | PLT | FR-PLT-001, 002, 014 | R1 | |
| M03 | Restaurant Management | ORG | FR-ORG-001 | R1 | "Restaurant" = Brand |
| M04 | Branch Management | ORG | FR-ORG-002, 003 | R1 | |
| M05 | Subscription Management | PLT | FR-PLT-003, 004, 007, 009 | R1 (billing R2) | |
| M06 | Module & Feature Management | PLT + CFG | FR-PLT-005, 008; FR-CFG-005, 006 | R1 | Entitlement (PLT) ≠ enablement (CFG) |
| M07 | Configuration Management | CFG | FR-CFG-001..008 | R1 | |
| M08 | White-Label Management | CFG | FR-CFG-011, 012 | R1 basic / R2 domains | |
| M09 | Identity & Access Management | IAM | FR-IAM-001..013 | R1 | |
| M10 | Device Management | ORG + SYN | FR-ORG-007..010; FR-SYN-012 | R1 | |
| M11 | QR Ordering | Channel → ORD | FR-QR-* | R1 (payment R2) | |
| M12 | Kiosk Ordering | Channel → ORD | FR-KSK-* | R2 | |
| M13 | Cashier POS | Channel → ORD/BIL/CSH | FR-POS-* | R1 | |
| M14 | Waiter Ordering | Channel → ORD | FR-WTR-* | R1 | |
| M15 | Online Ordering | Channel → ORD | FR-ONL-* | R2 | |
| M16 | Takeaway & Pickup | KIT/ORD (fulfillment) | FR-TKW-* | R1 (POS/phone), R2 (others) | A fulfillment type, not a channel |
| M17 | Central Order Management | ORD | FR-ORD-* | R1 | |
| M18 | Menu Management | CAT | FR-CAT-001..003, 012 | R1 | |
| M19 | Modifier Management | CAT | FR-CAT-004, 005, 006 | R1 (nested R3) | |
| M20 | Combo & Meal Management | CAT | FR-CAT-007 | R2 | |
| M21 | Pricing Management | PRC | FR-PRC-001, 002, 012–014 | R1 | |
| M22 | Table & Floor Management | ORG (master) + ORD/DIN (operations) | FR-ORG-004, 005; FR-DIN-001 | R1 | |
| M23 | Dining Session Management | ORD (DIN) | FR-DIN-002..007 | R1 | |
| M24 | Reservation Management | ORD (DIN) | FR-DIN-010 | R3 | |
| M25 | Queue & Waitlist | ORD (DIN) | FR-DIN-011 | R3 | |
| M26 | Customer Service Requests | ORD (DIN) | FR-DIN-008, 009 | R1 | |
| M27 | Order Scheduling | ORD | FR-ORD-018 | R2 | |
| M28 | Kitchen Display System | KIT | FR-KIT-001..005, 009, 010 | R1 | |
| M29 | Kitchen Order Ticket | KIT + INT | FR-KIT-006; FR-INT-001 | R1 | |
| M30 | Kitchen Station Management | ORG (master) + KIT | FR-ORG-006; FR-KIT-001 | R1 | |
| M31 | Preparation Management | KIT | FR-KIT-003, 007 | R1 | Item-level status |
| M32 | Expo & Dispatch | KIT | FR-KIT-009 | R1 | |
| M33 | Customer Order Display | KIT | FR-KIT-013 | R2 | |
| M34 | Delivery Management | KIT (DLV) | FR-DLV-001..006 | R2/R3 | |
| M35 | Delivery Staff Management | KIT (DLV) | FR-DLV-003 | R3 | |
| M36 | Packaging Management | PRC + KIT | FR-PRC-006; FR-TKW-004 | R1 | Charges + instructions only |
| M37 | Billing & Invoicing | BIL | FR-BIL-* | R1 | |
| M38 | Payment Management | PAY | FR-PAY-001..011 | R1 | |
| M39 | Tax Management | PRC | FR-PRC-003, 004, 015 | R1 | |
| M40 | Charges Management | PRC | FR-PRC-005..007 | R1 | |
| M41 | Discounts & Promotions | PRC | FR-PRC-008..010 | R1 manual / R2 coupons / R3 promotions | |
| M42 | Refund & Cancellation | PAY + ORD | FR-PAY-010, 011; FR-ORD-009, 010 | R1 | |
| M43 | Cash Drawer Management | CSH | FR-CSH-001, 003, 004 | R1 | |
| M44 | Shift & Register Management | CSH | FR-CSH-002, 005..008 | R1 | |
| M45 | Financial Reconciliation | PAY + CSH + RPT | FR-CSH-005; FR-PAY-009, 017; FR-RPT-004 | R1 cash / R2 gateway | |
| M46 | Expense Management | CSH (paid-outs only) | FR-CSH-003 | R1 partial | Full expense management **OOS**: use the accounting integration (FR-INT-010) |
| M47 | Accounting Integration | INT | FR-INT-010 | R3 | |
| M48 | Gift Cards & Store Credit | PAY | FR-PAY-015 | R3 | |
| M49 | Tips & Gratuity | PAY | FR-PAY-012 | R2 | |
| M50 | Inventory Management | INV | FR-INV-003, 005 | R2 simple / R3 full | |
| M51 | Ingredient Management | INV | FR-INV-001 | R3 | |
| M52 | Recipe Management | INV | FR-INV-002, 004 | R3 | |
| M53 | Unit of Measurement | INV | FR-INV-001 | R3 | |
| M54 | Supplier Management | INV | FR-INV-006 | R3 | |
| M55 | Purchase Management | INV | FR-INV-007 | R3 | |
| M56 | Goods Receiving | INV | FR-INV-008 | R3 | |
| M57 | Stock Adjustment | INV | FR-INV-009 | R3 | |
| M58 | Stock Transfer | INV | FR-INV-010 | R3 | |
| M59 | Waste & Spoilage | INV | FR-INV-011 | R3 | |
| M60 | Stocktake | INV | FR-INV-012 | R3 | |
| M61 | Food Cost Management | INV | FR-INV-013 | R3 | |
| M62 | Batch & Expiry | INV | FR-INV-015 | R4 | |
| M63 | Production & Prep | INV | FR-INV-016 | R4 | |
| M64 | Customer Management | CUS | FR-CUS-001, 002, 008 | R1 basic | |
| M65 | Loyalty Management | CUS | FR-CUS-003, 004 | R3/R4 | |
| M66 | Marketing Management | CUS + NTF | FR-CUS-007 | R4 | |
| M67 | Feedback & Reviews | CUS | FR-CUS-005; FR-QR-013 | R2 | |
| M68 | Complaint Management | CUS | FR-CUS-006 | R3 | |
| M69 | Employee Management | IAM | FR-IAM-013 | R1 | Staff profile only; HR/payroll **OOS** |
| M70 | Attendance Management | IAM (EMP) | FR-EMP-001, 002, 005 | R2 | |
| M71 | Staff Scheduling | IAM (EMP) | FR-EMP-003 | R3 | |
| M72 | Employee Performance | RPT | FR-EMP-004; FR-RPT-008 | R2 | |
| M73 | Reporting & Analytics | RPT | FR-RPT-001..016 | R1+ | |
| M74 | Management Dashboard | RPT | FR-RPT-011 | R1 | |
| M75 | Notification Management | NTF | FR-NTF-* | R1 in-app / R2 SMS | |
| M76 | Hardware Integration | INT + SYN (edge agent) | FR-INT-001..003; FR-SYN-005 | R1 | |
| M77 | Third-Party Integration | INT | FR-INT-004..013 | R2/R3 | |
| M78 | Offline & Synchronization | SYN | FR-SYN-* | R1 | |
| M79 | Audit Logging | AUD | FR-AUD-* | R1 | |
| M80 | Security & Privacy | Cross-cutting | NFR-SEC-*, NFR-PRIV-*; FR-CUS-008 | R1 | |
| M81 | Data Import & Export | PLT + CAT + ORG | FR-PLT-013; FR-CAT-014; FR-ORG-013 | R2 | |
| M82 | Backup & Recovery | Infrastructure | NFR-DR-001, 002 | R1 | |
| M83 | Monitoring & Diagnostics | Infrastructure + PLT | FR-PLT-010; NFR-OBS-* | R1 (infra) / R2 (dashboard) | |
| M84 | Client Support Management | PLT | FR-PLT-011 | R1 access / ticketing **OOS** (use external helpdesk) | |
| M85 | Localization | CFG + cross-cutting | FR-CFG-013; NFR-L10N-* | R1 | |

**Coverage check:** all 85 demo modules (M01–M85) are mapped. Fully OOS: none. Partially OOS: M46 (full expense management), M69 (HR/payroll), M84 (helpdesk ticketing). Each partial-OOS item is recorded in [scope-and-mvp](../01-overview/scope-and-mvp.md#out-of-scope).

## 5. Module boundary rules (enforced in code later)

| Rule | Enforcement (stage 4) |
|---|---|
| A context imports only another context's `public` barrel (application service + DTOs + events) | ESLint boundaries rule / dependency-cruiser in CI |
| No context queries another context's tables | DB schema per context (Postgres schema namespace), code review |
| Cross-context side effects go through outbox events | Architecture tests |
| Channel apps never embed business rules beyond UX validation; server is authoritative | Contract tests; shared `packages/domain` holds calculators only |
| Tenant/branch IDs on every command/event | Typed command envelope; RLS ([ADR-003](../11-adr/ADR-003-postgresql-multitenancy-rls.md)) |
