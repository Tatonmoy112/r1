# Requirements Catalog

> Status: Baseline v1.3 · Lifecycle stage: Document · All items are **[Proposed]** until baseline approval unless tagged otherwise.

**Baseline v1.0 (APR-002, 2026-12-21):** every requirement in this catalog is approved as specified. A **[Proposed]** tag inside an FR file now means *approved as proposed*; **[Confirmed Q-nnn]** marks an explicit stage 3 decision, and **[Confirmed Q-nnn · G-…]** one that must still be signed at a go-live gate ([delivery-lifecycle](../12-project-management/delivery-lifecycle.md), stage 9). Changes from here on follow [change-control](../12-project-management/change-control.md).

This catalog is the **master list of requirement IDs**. Each ID is specified in detail (user story, acceptance criteria, business rules, dependencies) in the matching file under [functional/](functional/). The [traceability-matrix](../12-project-management/traceability-matrix.md) links every ID to workflows, edge cases, ADRs and, later, test cases and code.

**Release** (see [roadmap](../12-project-management/roadmap-and-releases.md)):
- **R1** casual-dining pilot
- **R2** kiosk, online and quick service
- **R3** operations depth
- **R4** enterprise and specialised features

**Priority within a release:**
- **P0** — release cannot ship without it
- **P1** — expected; can slip one iteration with approval
- **P2** — desirable

## Area codes

| Code | Area | Bounded context ([map](../06-domain-model/bounded-contexts.md)) | FR file |
|---|---|---|---|
| PLT | Platform, tenants, subscriptions, entitlements | Platform & Subscription | [FR-PLT](functional/FR-PLT.md) |
| ORG | Brands, branches, floors, tables (master), stations, devices, printers | Organization | [FR-ORG](functional/FR-ORG.md) |
| IAM | Users, staff, roles, permissions, authentication, approvals | Identity & Access | [FR-IAM](functional/FR-IAM.md) |
| EMP | Workforce: attendance, scheduling, performance | Identity & Access (Workforce sub-area) | [FR-EMP](functional/FR-EMP.md) |
| CFG | Hierarchical configuration, channel and module enablement, templates, theming, localization | Configuration | [FR-CFG](functional/FR-CFG.md) |
| CAT | Menus, categories, products, variants, modifiers, combos, availability | Catalog | [FR-CAT](functional/FR-CAT.md) |
| PRC | Price lists, tax, charges, discounts, promotions, rounding | Pricing, Tax & Promotions | [FR-PRC](functional/FR-PRC.md) |
| ORD | Central order engine | Ordering | [FR-ORD](functional/FR-ORD.md) |
| DIN | Dining sessions, table operations, service requests, reservations, waitlist | Ordering (Dining sub-area) | [FR-DIN](functional/FR-DIN.md) |
| KIT | Kitchen routing, KDS, KOT, expo, ready display | Kitchen & Fulfillment | [FR-KIT](functional/FR-KIT.md) |
| DLV | Delivery dispatch and riders | Kitchen & Fulfillment (Delivery sub-area) | [FR-DLV](functional/FR-DLV.md) |
| BIL | Checks, splits, invoices, receipts | Billing & Payments | [FR-BIL](functional/FR-BIL.md) |
| PAY | Payments, refunds, gateways, tips, gift cards | Billing & Payments | [FR-PAY](functional/FR-PAY.md) |
| CSH | Registers, shifts, cash drawer, business day close | Cash & Shifts | [FR-CSH](functional/FR-CSH.md) |
| QR | QR table ordering channel | Channel (uses Ordering) | [FR-QR](functional/FR-QR.md) |
| KSK | Self-service kiosk channel | Channel | [FR-KSK](functional/FR-KSK.md) |
| POS | Cashier POS channel | Channel | [FR-POS](functional/FR-POS.md) |
| WTR | Waiter app channel | Channel | [FR-WTR](functional/FR-WTR.md) |
| ONL | Online storefront channel | Channel | [FR-ONL](functional/FR-ONL.md) |
| TKW | Takeaway & pickup fulfillment workflow | Kitchen & Fulfillment / Ordering | [FR-TKW](functional/FR-TKW.md) |
| CUS | Customers, loyalty, feedback, complaints, marketing | Customers & Loyalty | [FR-CUS](functional/FR-CUS.md) |
| INV | Inventory, recipes, procurement | Inventory & Procurement | [FR-INV](functional/FR-INV.md) |
| RPT | Reports, dashboards | Reporting | [FR-RPT](functional/FR-RPT.md) |
| NTF | Notifications | Notifications | [FR-NTF](functional/FR-NTF.md) |
| AUD | Audit logging | Audit | [FR-AUD](functional/FR-AUD.md) |
| INT | Hardware & third-party integrations | Integrations | [FR-INT](functional/FR-INT.md) |
| SYN | Offline operation & synchronization | Sync | [FR-SYN](functional/FR-SYN.md) |

---

## Functional requirements

### PLT — Platform & subscription
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-PLT-001 | Platform admin creates a tenant (legal name, country, currency, timezone, default language, owner account) | R1 | P0 |
| FR-PLT-002 | Platform admin suspends/reactivates a tenant; suspended tenants follow a defined restricted mode without data loss | R1 | P0 |
| FR-PLT-003 | Platform admin defines plans (packages) with included modules, channels and limits (branches, devices, users) | R1 | P0 |
| FR-PLT-004 | Platform admin assigns a subscription (plan, term, trial, start/end, status) to a tenant | R1 | P0 |
| FR-PLT-005 | System resolves effective entitlements (modules, channels, limits) per tenant from plan + add-ons + overrides | R1 | P0 |
| FR-PLT-006 | System enforces entitlement limits when creating branches, devices and users | R1 | P0 |
| FR-PLT-007 | Subscription expiry applies grace period, then restricted mode; operational data is never deleted or corrupted | R1 | P0 |
| FR-PLT-008 | Platform admin adds/removes add-on modules for a tenant | R2 | P1 |
| FR-PLT-009 | Platform records subscription invoices and payment status for tenants | R2 | P1 |
| FR-PLT-010 | Platform operations dashboard: tenants, branches, device health, sync backlog, error rates | R2 | P1 |
| FR-PLT-011 | Support access: tenant-approved, time-boxed, audited access by platform support | R1 | P0 |
| FR-PLT-012 | Tenant onboarding wizard applies a business template (casual dining, QSR, café, cloud kitchen) | R1 | P1 |
| FR-PLT-013 | Tenant data export for portability | R2 | P1 |
| FR-PLT-014 | Tenant offboarding with retention period and verified deletion | R3 | P1 |
| FR-PLT-015 | Platform announcements and maintenance notices to tenants | R3 | P2 |
| FR-PLT-016 | Training/sandbox mode and go-live checklist (training orders excluded from reports, invoices and legal numbering) — CAND-01 | R1 | P1 |

### ORG — Organization
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-ORG-001 | Tenant admin manages brands (name, logo, theme reference) | R1 | P0 |
| FR-ORG-002 | Tenant admin manages branches (address, geo, contact, VAT BIN, timezone, operating hours, holidays) | R1 | P0 |
| FR-ORG-003 | Branch manager opens/closes a branch or a single channel temporarily with a reason | R1 | P0 |
| FR-ORG-004 | Tenant admin manages floors and zones per branch | R1 | P0 |
| FR-ORG-005 | Tenant admin manages tables (number, capacity, zone, floor-plan position, combinable flag, active) | R1 | P0 |
| FR-ORG-006 | Tenant admin manages kitchen/prep stations per branch and binds KDS devices and printers to them | R1 | P0 |
| FR-ORG-007 | Device registration with one-time pairing code; device type, role mode and branch binding | R1 | P0 |
| FR-ORG-008 | Device configuration profile (role mode, station, printers, receipt settings, language) | R1 | P0 |
| FR-ORG-009 | Device heartbeat, status view, remote revoke/wipe of device credentials | R1 | P0 |
| FR-ORG-010 | Printer and peripheral registry (connection, type, paper width, station/receipt role) | R1 | P0 |
| FR-ORG-011 | Multiple brands operating from one branch with a shared kitchen | R3 | P1 |
| FR-ORG-012 | Branch groups/regions for chains and franchises | R4 | P1 |
| FR-ORG-013 | Bulk import of branches, floors and tables | R2 | P2 |

### IAM — Identity & access
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-IAM-001 | Staff sign in to admin web with email or phone + password | R1 | P0 |
| FR-IAM-002 | Staff sign in / switch user on a registered shared device with a personal PIN | R1 | P0 |
| FR-IAM-003 | Role templates per business type plus custom roles with granular permissions | R1 | P0 |
| FR-IAM-004 | Role assignments scoped to tenant, brand or specific branches | R1 | P0 |
| FR-IAM-005 | All permissions enforced server-side on every command and query | R1 | P0 |
| FR-IAM-006 | Manager override: a sensitive action is authorized by another user's PIN/credentials with a reason | R1 | P0 |
| FR-IAM-007 | Password policy, reset via verified channel, lockout after failed attempts | R1 | P0 |
| FR-IAM-008 | Session expiry, idle auto-lock on devices, revoke sessions | R1 | P0 |
| FR-IAM-009 | Multi-factor authentication for tenant owners and platform users | R1 | P0 |
| FR-IAM-010 | Customer accounts via phone OTP (online, QR) | R2 | P0 |
| FR-IAM-011 | Guest customers identified optionally by name/phone without an account | R1 | P0 |
| FR-IAM-012 | Platform users (super admin, support, finance) separated from tenant users | R1 | P0 |
| FR-IAM-013 | Staff profile (employee code, contact, branch assignments, active status) | R1 | P0 |

### EMP — Workforce
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-EMP-001 | Staff clock-in/clock-out on a registered device | R2 | P1 |
| FR-EMP-002 | Timesheet report per staff and branch | R2 | P1 |
| FR-EMP-003 | Staff shift scheduling | R3 | P2 |
| FR-EMP-004 | Staff performance metrics (orders, sales, service times) | R2 | P2 |
| FR-EMP-005 | Attendance corrections with approval | R3 | P2 |

### CFG — Configuration
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-CFG-001 | Hierarchical settings resolution: platform → plan → tenant → brand → branch → channel → device | R1 | P0 |
| FR-CFG-002 | Each setting declares which levels may override it, and higher levels can lock it | R1 | P0 |
| FR-CFG-003 | "Effective configuration" view that shows each value and its source level | R1 | P1 |
| FR-CFG-004 | Channel enablement per branch (QR mode, POS, waiter, kiosk, online, takeaway, delivery) within entitlements | R1 | P0 |
| FR-CFG-005 | Module enablement per branch within entitlements | R1 | P0 |
| FR-CFG-006 | Module/channel dependency validation (e.g. QR ordering requires tables and dining sessions) | R1 | P0 |
| FR-CFG-007 | Configuration changes are versioned, audited, and can be scheduled | R1 | P1 |
| FR-CFG-008 | Business-rule parameters (approval thresholds, QR auto-accept, payment timing per channel, offline limits) | R1 | P0 |
| FR-CFG-009 | Receipt, KOT and invoice templates per branch | R1 | P0 |
| FR-CFG-010 | Business templates (preset configuration bundles per business type) | R1 | P1 |
| FR-CFG-011 | Tenant/brand theming (colors, logo) applied across customer and staff apps | R1 | P1 |
| FR-CFG-012 | Storefront subdomain and custom domain per brand | R2 | P1 |
| FR-CFG-013 | Localization settings: enabled languages, default language, number/date/currency format | R1 | P0 |
| FR-CFG-014 | Disabling a module or channel drains active transactions safely | R1 | P0 |

### CAT — Catalog
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-CAT-001 | Menus with day/time schedules | R1 | P0 |
| FR-CAT-002 | Categories with sort order, image, schedule | R1 | P0 |
| FR-CAT-003 | Products: bilingual name/description, images, SKU, base price, tax category, station routing, course | R1 | P0 |
| FR-CAT-004 | Variants (e.g. size) with own price | R1 | P0 |
| FR-CAT-005 | Modifier groups with min/max, required/optional, defaults, price deltas, reusable across products | R1 | P0 |
| FR-CAT-006 | Nested modifiers (modifier with its own modifier group) | R3 | P2 |
| FR-CAT-007 | Combos/meal deals with selectable components and price rules | R2 | P1 |
| FR-CAT-008 | Allergen and dietary tags shown on all customer channels | R1 | P0 |
| FR-CAT-009 | Availability by branch, channel and fulfillment type | R1 | P0 |
| FR-CAT-010 | Real-time sold-out ("86") toggle from POS/KDS/admin with optional auto-reset next business day | R1 | P0 |
| FR-CAT-011 | Product-level time windows (e.g. breakfast items until 11:00) | R2 | P1 |
| FR-CAT-012 | Catalog draft → publish workflow with versioning; devices sync the published version | R1 | P0 |
| FR-CAT-013 | Product preparation-time estimates | R2 | P2 |
| FR-CAT-014 | Bulk menu import/export (CSV/XLSX) | R2 | P1 |
| FR-CAT-015 | Central chain menu with branch-level overrides | R3 | P1 |
| FR-CAT-016 | Default course assignment (starter, main, dessert, drink) | R1 | P1 |
| FR-CAT-017 | Stock-linked availability when inventory module is enabled | R3 | P2 |
| FR-CAT-018 | Upsell / cross-sell suggestion configuration | R2 | P2 |

### PRC — Pricing, tax & promotions
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-PRC-001 | Price lists per branch / channel / fulfillment with fallback to base price | R1 | P0 |
| FR-PRC-002 | Time-based pricing (happy hour) | R3 | P2 |
| FR-PRC-003 | Tax categories and rates (VAT, supplementary duty) with inclusive/exclusive mode | R1 | P0 |
| FR-PRC-004 | Configurable calculation order (discount → service charge → tax) and taxable bases | R1 | P0 |
| FR-PRC-005 | Service charge rules by channel, fulfillment, guest count | R1 | P0 |
| FR-PRC-006 | Packaging charges for takeaway/delivery | R1 | P1 |
| FR-PRC-007 | Delivery fee rules (zone, distance, order value) | R2 | P0 |
| FR-PRC-008 | Manual item/order discounts (percent/fixed) with reason codes and per-role limits | R1 | P0 |
| FR-PRC-009 | Automatic promotions (BOGO, category %, time-based) | R3 | P1 |
| FR-PRC-010 | Coupons/vouchers with validity and usage limits | R2 | P1 |
| FR-PRC-011 | Currency rounding rules (e.g. BDT cash rounding) applied consistently | R1 | P0 |
| FR-PRC-012 | Server-authoritative price computation; clients preview with the same shared calculator | R1 | P0 |
| FR-PRC-013 | Price, discount and tax snapshot stored on order lines; history is immutable | R1 | P0 |
| FR-PRC-014 | Defined policy for price changes during an open cart/checkout | R1 | P0 |
| FR-PRC-015 | Tax exemption with reference document | R3 | P2 |

### ORD — Central order engine
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-ORD-001 | Single order-intake API for all channels, carrying channel, fulfillment type, source device and actor | R1 | P0 |
| FR-ORD-002 | Idempotent submission: client-generated IDs + idempotency key; a duplicate returns the original result | R1 | P0 |
| FR-ORD-003 | Server validation of availability, modifier rules, channel/fulfillment restrictions at submission | R1 | P0 |
| FR-ORD-004 | Commercial order lifecycle with enforced transitions | R1 | P0 |
| FR-ORD-005 | Order acceptance: auto-accept or staff accept/reject per channel/branch config | R1 | P0 |
| FR-ORD-006 | Add items to an open order or dining session as a new round | R1 | P0 |
| FR-ORD-007 | Hold and fire items/courses | R1 | P0 |
| FR-ORD-008 | Free edits before items are sent to the kitchen; after sending, changes use void/re-add | R1 | P0 |
| FR-ORD-009 | Void item with reason; approval required once preparation has started; kitchen notified | R1 | P0 |
| FR-ORD-010 | Cancel order with reason, under a state-dependent policy | R1 | P0 |
| FR-ORD-011 | Order notes and item-level special instructions | R1 | P0 |
| FR-ORD-012 | Seat assignment of items | R1 | P1 |
| FR-ORD-013 | Transfer items between orders/sessions | R1 | P1 |
| FR-ORD-014 | Merge and split orders | R1 | P1 |
| FR-ORD-015 | Order timeline: every event with actor, device, channel, timestamp | R1 | P0 |
| FR-ORD-016 | Human-readable order number per branch per business day, with offline-safe ranges | R1 | P0 |
| FR-ORD-017 | Business day concept (trading day independent of calendar midnight) | R1 | P0 |
| FR-ORD-018 | Scheduled (future) orders | R2 | P1 |
| FR-ORD-019 | Optimistic concurrency (version) on orders; conflicting edits rejected with a clear error | R1 | P0 |
| FR-ORD-020 | Order search by number, table, token, customer phone, status, date | R1 | P0 |
| FR-ORD-021 | Per-item source attribution (channel, device, user) kept for reporting/audit | R1 | P0 |
| FR-ORD-022 | Fulfillment lifecycle (pending → ready → served/collected/delivered) | R1 | P0 |
| FR-ORD-023 | Order kitchen status derived from item statuses | R1 | P0 |
| FR-ORD-024 | Phone orders entered via POS (channel = phone) | R1 | P1 |
| FR-ORD-025 | Third-party aggregator order ingestion | R3 | P1 |
| FR-ORD-026 | Remake or comp an item at zero price, with reason and manager approval — CAND-02 | R1 | P1 |

### DIN — Dining sessions & table service
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-DIN-001 | Live floor view with table states (available, occupied, reserved, bill requested, cleaning, out of service) | R1 | P0 |
| FR-DIN-002 | Open a dining session: table(s), guest count, assigned waiter | R1 | P0 |
| FR-DIN-003 | A dining session aggregates orders from QR, waiter and POS | R1 | P0 |
| FR-DIN-004 | Transfer a session to another table | R1 | P0 |
| FR-DIN-005 | Combine tables into one session; allow multiple sessions at one shared table | R1 | P1 |
| FR-DIN-006 | Reassign waiter for a session or section | R1 | P1 |
| FR-DIN-007 | Close session only when all checks are settled; table moves to cleaning → available | R1 | P0 |
| FR-DIN-008 | Service requests (call waiter, water, cutlery, bill) routed to assigned waiter or section | R1 | P0 |
| FR-DIN-009 | Acknowledge/resolve service requests with response-time tracking | R1 | P1 |
| FR-DIN-010 | Reservations: create, confirm, assign table, no-show, deposit | R3 | P1 |
| FR-DIN-011 | Walk-in waitlist with SMS/notification when table is ready | R3 | P2 |
| FR-DIN-012 | Idle open-session warnings | R2 | P2 |

### KIT — Kitchen & fulfillment
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-KIT-001 | Route items to stations by product routing with branch overrides | R1 | P0 |
| FR-KIT-002 | KDS ticket shows items, modifiers, notes, seat, course, channel, table/token, elapsed time | R1 | P0 |
| FR-KIT-003 | Item-level and ticket-level bump (preparing, ready) | R1 | P0 |
| FR-KIT-004 | Recall a bumped ticket | R1 | P0 |
| FR-KIT-005 | Modifications/voids highlighted on KDS and reprinted as change KOT | R1 | P0 |
| FR-KIT-006 | KOT printing per station (primary or backup to KDS) | R1 | P0 |
| FR-KIT-007 | Course firing: held courses appear only when fired | R1 | P0 |
| FR-KIT-008 | Priority/rush flags; scheduled orders surface at fire time | R2 | P1 |
| FR-KIT-009 | Expo view across stations; order ready only when all its items are ready | R1 | P1 |
| FR-KIT-010 | Configurable ticket-aging thresholds and colors | R1 | P1 |
| FR-KIT-011 | Duplicate-ticket prevention (idempotent ticket per order round and station) | R1 | P0 |
| FR-KIT-012 | Ready notifications to waiter/POS | R1 | P0 |
| FR-KIT-013 | Customer order-status display (preparing/ready tokens) | R2 | P0 |
| FR-KIT-014 | Kitchen performance metrics (prep time, late tickets) | R2 | P1 |
| FR-KIT-015 | KDS keeps working offline over the branch LAN via the edge agent | R1 | P0 |
| FR-KIT-016 | Bump-bar input support | R3 | P2 |
| FR-KIT-017 | All-day item counts per station | R2 | P2 |

### DLV — Delivery
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-DLV-001 | Delivery orders with address, zone validation and fee | R2 | P0 |
| FR-DLV-002 | Dispatch board (ready for dispatch, assigned, out for delivery, delivered, failed) | R3 | P1 |
| FR-DLV-003 | Rider assignment and minimal rider view | R3 | P1 |
| FR-DLV-004 | Cash-on-delivery reconciliation per rider | R3 | P1 |
| FR-DLV-005 | Hand-off to third-party delivery partners | R3 | P2 |
| FR-DLV-006 | Delivery time estimates | R3 | P2 |

### BIL — Billing
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-BIL-001 | Generate check(s) for an order or dining session | R1 | P0 |
| FR-BIL-002 | Split check: equal parts, by item, by seat, by custom amount | R1 | P0 |
| FR-BIL-003 | Combine orders/checks into one check | R1 | P1 |
| FR-BIL-004 | Print/reprint pre-bill (guest check) | R1 | P0 |
| FR-BIL-005 | VAT invoice in the legally required format with sequential branch numbering [Verify] | R1 | P0 |
| FR-BIL-006 | Issued invoices are immutable; corrections via credit note | R1 | P0 |
| FR-BIL-007 | Digital receipt (SMS link / view page) | R2 | P1 |
| FR-BIL-008 | Customer name/BIN on invoice on request | R1 | P1 |
| FR-BIL-009 | Receipt/invoice reprints are counted and audited | R1 | P0 |
| FR-BIL-010 | Bill request from QR or waiter updates table state | R1 | P0 |
| FR-BIL-011 | Fiscal device (EFD/SDC) adapter interface, disabled in R1; device integration R2 [Confirmed Q-008 · G-TAX] | R1 | P1* |
| FR-BIL-012 | Outstanding balance tracking per check with partial payments | R1 | P0 |

\* FR-BIL-011 changed from P0-conditional to **P1** by CR-001: R1 ships only the adapter interface; the pilot site must not be a highway location, and an existing NBR-issued EFD runs in parallel during the pilot (R-503). If G-TAX finds a legal obligation for the pilot, the device integration is raised by change request ([Q-008](../12-project-management/open-questions.md)).

### PAY — Payments
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-PAY-001 | Payment methods configurable per branch/channel | R1 | P0 |
| FR-PAY-002 | Cash payment with tendered amount and change | R1 | P0 |
| FR-PAY-003 | Card on external terminal recorded with reference/approval code | R1 | P0 |
| FR-PAY-004 | Multiple payments/methods on one check | R1 | P0 |
| FR-PAY-005 | Partial payments | R1 | P0 |
| FR-PAY-006 | Online payment via hosted gateway checkout with verified callbacks | R2 | P0 |
| FR-PAY-007 | MFS (bKash/Nagad) payment recorded manually with transaction ID | R1 | P0 |
| FR-PAY-008 | Idempotent payment processing; duplicate callbacks/submissions applied once | R1 | P0 |
| FR-PAY-009 | Reconciliation job for pending/unknown gateway payments | R2 | P0 |
| FR-PAY-010 | Refunds (full, partial, item-based) with authorization and reason | R1 | P0 |
| FR-PAY-011 | Void a payment before settlement / shift close | R1 | P0 |
| FR-PAY-012 | Tips recording and distribution rules | R2 | P2 |
| FR-PAY-013 | Prepayment before kitchen release (kiosk/online) | R2 | P0 |
| FR-PAY-014 | Reservation deposits | R3 | P2 |
| FR-PAY-015 | Gift cards and store credit | R3 | P2 |
| FR-PAY-016 | Integrated card terminal | R3 | P2 |
| FR-PAY-017 | Gateway settlement reconciliation report | R2 | P1 |

### CSH — Cash & shifts
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-CSH-001 | Registers/cash drawers bound to devices | R1 | P0 |
| FR-CSH-002 | Open shift with counted opening float | R1 | P0 |
| FR-CSH-003 | Paid-in / paid-out with reasons | R1 | P0 |
| FR-CSH-004 | No-sale drawer open requires permission and is audited | R1 | P0 |
| FR-CSH-005 | Close shift: expected vs counted by denomination, variance, approval above threshold | R1 | P0 |
| FR-CSH-006 | Shift handover with policy for open/unpaid orders | R1 | P0 |
| FR-CSH-007 | X report (mid-shift) and Z report (close) | R1 | P0 |
| FR-CSH-008 | Business-day close (all shifts closed, open orders resolved or carried over) | R1 | P0 |
| FR-CSH-009 | Cash drops to safe | R2 | P2 |
| FR-CSH-010 | Blind close option | R2 | P2 |

### QR — QR table ordering
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-QR-001 | Generate, print, download, regenerate and revoke per-table QR codes (signed table token) | R1 | P0 |
| FR-QR-002 | Scan opens the branded menu in the browser without installing an app; EN/BN toggle | R1 | P0 |
| FR-QR-003 | QR mode per branch: menu-only, order-enabled, pay-enabled | R1 | P0 |
| FR-QR-004 | Ordering requires an active dining session (staff-opened or auto-opened per policy) | R1 | P0 |
| FR-QR-005 | Short-lived dining-session token; scanning an old photo cannot order after the session closes | R1 | P0 |
| FR-QR-006 | Several guests at one table share the session and see all its rounds | R1 | P0 |
| FR-QR-007 | Cart with modifiers, notes, allergens and price breakdown | R1 | P0 |
| FR-QR-008 | Submit order; staff approval or auto-accept per configuration | R1 | P0 |
| FR-QR-009 | Live order status tracking | R1 | P0 |
| FR-QR-010 | Service requests from the QR page | R1 | P0 |
| FR-QR-011 | Request and view the bill | R1 | P0 |
| FR-QR-012 | Pay online (MFS/card via gateway) | R2 | P0 |
| FR-QR-013 | Feedback/rating after the session | R2 | P2 |
| FR-QR-014 | Rate limiting and abuse prevention | R1 | P0 |
| FR-QR-015 | Optional presence check (branch Wi-Fi/geofence) [Open Q-212] | R2 | P2 |
| FR-QR-016 | Accessible, fast on low-end phones and slow networks | R1 | P0 |
| FR-QR-017 | Escalation when a QR order waits too long for staff acceptance (2 → 4 → 5 min, configurable) — CAND-03 | R1 | P1 |

### KSK — Self-service kiosk
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-KSK-001 | Attract/welcome screen with promotions and language choice | R2 | P0 |
| FR-KSK-002 | Choose dine-in or takeaway | R2 | P0 |
| FR-KSK-003 | Large-touch menu, customization, upsell prompts | R2 | P0 |
| FR-KSK-004 | Cart review with price breakdown | R2 | P0 |
| FR-KSK-005 | Payment: gateway QR/MFS, card terminal (when integrated), or pay at counter | R2 | P0 |
| FR-KSK-006 | Order token; optional table-tent number | R2 | P0 |
| FR-KSK-007 | Receipt printing | R2 | P0 |
| FR-KSK-008 | Idle timeout and full reset; abandoned carts discarded | R2 | P0 |
| FR-KSK-009 | Kiosk lockdown and remote device management | R2 | P0 |
| FR-KSK-010 | Failure handling: printer/payment errors; offline → out-of-service screen | R2 | P0 |
| FR-KSK-011 | Accessibility mode (lower reach layout, larger text) | R2 | P1 |

### POS — Cashier POS
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-POS-001 | Fast order entry: category grid, search, favorites, barcode | R1 | P0 |
| FR-POS-002 | Order types: dine-in (table), takeaway, phone; delivery in R2 | R1 | P0 |
| FR-POS-003 | Park/hold and recall orders | R1 | P0 |
| FR-POS-004 | Table selection from floor view | R1 | P0 |
| FR-POS-005 | Discounts within role limits or with manager override | R1 | P0 |
| FR-POS-006 | Checkout with split payments and change calculation | R1 | P0 |
| FR-POS-007 | Print receipts/KOT and reprint | R1 | P0 |
| FR-POS-008 | Attach customer by phone lookup | R1 | P1 |
| FR-POS-009 | Keyboard shortcuts and touch-optimized layout | R1 | P0 |
| FR-POS-010 | Offline mode: orders, cash payments, KOT printing through the edge agent | R1 | P0 |
| FR-POS-011 | Sold-out toggle from POS | R1 | P1 |
| FR-POS-012 | Shift and cash controls inside POS | R1 | P0 |
| FR-POS-013 | Refund/void flows with approvals | R1 | P0 |
| FR-POS-014 | Customer-facing second display | R3 | P2 |
| FR-POS-015 | Staff PIN login/switch and auto-lock | R1 | P0 |
| FR-POS-016 | "Awaiting payment" list for kiosk/online pay-at-counter orders — CAND-11 | R2 | P1 |

### WTR — Waiter app
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-WTR-001 | Assigned sections/tables view | R1 | P0 |
| FR-WTR-002 | Open session with guest count | R1 | P0 |
| FR-WTR-003 | Take orders with seats, courses and notes | R1 | P0 |
| FR-WTR-004 | Send, hold and fire courses | R1 | P0 |
| FR-WTR-005 | Notifications: food ready, service requests, QR orders awaiting approval | R1 | P0 |
| FR-WTR-006 | Approve/reject QR orders | R1 | P0 |
| FR-WTR-007 | Mark items served | R1 | P1 |
| FR-WTR-008 | Transfer/merge tables | R1 | P1 |
| FR-WTR-009 | Request/print bill and split bill | R1 | P0 |
| FR-WTR-010 | Collect payment if permitted (cash/MFS record) | R1 | P1 |
| FR-WTR-011 | Works offline over the LAN via the edge agent | R1 | P0 |
| FR-WTR-012 | Runs as installable PWA on Android phones/tablets | R1 | P0 |

### ONL — Online storefront
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-ONL-001 | Branded storefront per brand (subdomain; custom domain) | R2 | P0 |
| FR-ONL-002 | Branch selection manually or by location/service area | R2 | P0 |
| FR-ONL-003 | Store hours, holidays, temporary closure; pre-orders while closed | R2 | P0 |
| FR-ONL-004 | Menu with online-specific availability and pricing | R2 | P0 |
| FR-ONL-005 | Customer account by phone OTP; guest checkout | R2 | P0 |
| FR-ONL-006 | Address book and delivery-area validation | R2 | P0 |
| FR-ONL-007 | Pickup ASAP or scheduled slot with capacity limits | R2 | P0 |
| FR-ONL-008 | Delivery fee, minimum order and zones | R2 | P0 |
| FR-ONL-009 | Coupons at checkout | R2 | P1 |
| FR-ONL-010 | Payment via gateway (SSLCommerz/bKash/Nagad) or cash on delivery/pickup | R2 | P0 |
| FR-ONL-011 | Order tracking and SMS notifications | R2 | P0 |
| FR-ONL-012 | Reorder a previous order | R2 | P2 |
| FR-ONL-013 | Customer cancellation request before acceptance | R2 | P1 |
| FR-ONL-014 | SEO-friendly, shareable menu pages | R2 | P1 |

### TKW — Takeaway & pickup
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-TKW-001 | Takeaway orders from POS, phone, kiosk and online all use the common engine | R1 | P0 |
| FR-TKW-002 | Token/reference number and optional customer name/phone | R1 | P0 |
| FR-TKW-003 | Pickup time ASAP or scheduled | R1 | P1 |
| FR-TKW-004 | Packaging instructions and charges | R1 | P1 |
| FR-TKW-005 | Ready notification (display, SMS) | R2 | P1 |
| FR-TKW-006 | Collection verification and "collected" status | R1 | P0 |
| FR-TKW-007 | Late/uncollected order handling | R2 | P2 |
| FR-TKW-008 | Prepaid vs pay-on-collection policy per channel | R1 | P0 |

### CUS — Customers & loyalty
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-CUS-001 | Customer profile (phone as primary key, name, email, addresses, preferences) | R1 | P1 |
| FR-CUS-002 | Customer order history | R1 | P1 |
| FR-CUS-003 | Loyalty points earn/burn rules | R3 | P1 |
| FR-CUS-004 | Membership tiers | R4 | P2 |
| FR-CUS-005 | Feedback and ratings | R2 | P2 |
| FR-CUS-006 | Complaints with resolution workflow | R3 | P2 |
| FR-CUS-007 | Segments and SMS campaigns | R4 | P2 |
| FR-CUS-008 | Marketing consent and personal-data deletion requests | R1 | P0 |

### INV — Inventory & procurement
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-INV-001 | Ingredients and units with conversions | R3 | P0 |
| FR-INV-002 | Recipes (bill of materials) per product/variant/modifier | R3 | P0 |
| FR-INV-003 | Stock locations per branch | R3 | P0 |
| FR-INV-004 | Configurable consumption event (on fire / on fulfillment) | R3 | P0 |
| FR-INV-005 | Simple count-based stock for finished goods (e.g. bottled drinks) | R2 | P2 |
| FR-INV-006 | Suppliers | R3 | P1 |
| FR-INV-007 | Purchase orders | R3 | P1 |
| FR-INV-008 | Goods receiving (GRN) | R3 | P1 |
| FR-INV-009 | Stock adjustments with approval | R3 | P0 |
| FR-INV-010 | Inter-branch transfers | R3 | P1 |
| FR-INV-011 | Waste and spoilage, including cancelled prepared food | R3 | P0 |
| FR-INV-012 | Stocktake | R3 | P1 |
| FR-INV-013 | Food cost and margin | R3 | P1 |
| FR-INV-014 | Low-stock alerts | R3 | P1 |
| FR-INV-015 | Batch and expiry tracking | R4 | P2 |
| FR-INV-016 | Production of semi-finished goods | R4 | P2 |

### RPT — Reporting
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-RPT-001 | Sales summary by day/hour/branch | R1 | P0 |
| FR-RPT-002 | Sales by channel and fulfillment type | R1 | P0 |
| FR-RPT-003 | Product, category and modifier sales | R1 | P0 |
| FR-RPT-004 | Payments by method and cash reconciliation | R1 | P0 |
| FR-RPT-005 | Discounts, voids, refunds, cancellations | R1 | P0 |
| FR-RPT-006 | VAT report supporting statutory filing [Verify] | R1 | P0 |
| FR-RPT-007 | Shift/cashier reports | R1 | P0 |
| FR-RPT-008 | Staff performance | R2 | P2 |
| FR-RPT-009 | Kitchen performance | R2 | P1 |
| FR-RPT-010 | Table turnover and dining duration | R2 | P2 |
| FR-RPT-011 | Owner dashboard with near-real-time KPIs | R1 | P1 |
| FR-RPT-012 | Multi-branch consolidated reports | R2 | P1 |
| FR-RPT-013 | Export CSV/XLSX/PDF | R1 | P0 |
| FR-RPT-014 | Published metric definitions (gross, net, collected, etc.) | R1 | P0 |
| FR-RPT-015 | Inventory and food-cost reports | R3 | P1 |
| FR-RPT-016 | Scheduled report delivery by email | R3 | P2 |

### NTF — Notifications
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-NTF-001 | Real-time in-app notifications to staff devices | R1 | P0 |
| FR-NTF-002 | SMS to customers (OTP, order ready, digital receipt) via local SMS gateway | R2 | P0 |
| FR-NTF-003 | Email notifications (admin, reports) | R2 | P1 |
| FR-NTF-004 | Notification templates per tenant in EN/BN | R2 | P1 |
| FR-NTF-005 | Web push notifications | R3 | P2 |
| FR-NTF-006 | Delivery status tracking and retries | R2 | P1 |

### AUD — Audit
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-AUD-001 | Append-only audit log of security, configuration and financial events (who, what, when, where, before/after) | R1 | P0 |
| FR-AUD-002 | Audit viewer with filters and export | R1 | P0 |
| FR-AUD-003 | Mandatory reason codes for sensitive actions | R1 | P0 |
| FR-AUD-004 | Tamper evidence (hash chaining) | R2 | P1 |
| FR-AUD-005 | Audit retention policy | R1 | P0 |
| FR-AUD-006 | Tenant can see all platform-support access to its data | R1 | P0 |

### INT — Integrations & hardware
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-INT-001 | ESC/POS network/USB receipt and kitchen printers via edge agent | R1 | P0 |
| FR-INT-002 | Cash drawer kick via printer | R1 | P0 |
| FR-INT-003 | Barcode scanner (keyboard-wedge) input | R1 | P2 |
| FR-INT-004 | SSLCommerz payment gateway | R2 | P0 |
| FR-INT-005 | bKash payment API | R2 | P0 |
| FR-INT-006 | Nagad payment API | R2 | P1 |
| FR-INT-007 | SMS gateway (local provider) | R2 | P0 |
| FR-INT-008 | Integrated card terminal | R3 | P2 |
| FR-INT-009 | Delivery aggregator integration [Open Q-224] | R3 | P1 |
| FR-INT-010 | Accounting export | R3 | P1 |
| FR-INT-011 | Hotel PMS room posting | R4 | P2 |
| FR-INT-012 | Public API and outbound webhooks for partners | R4 | P2 |
| FR-INT-013 | Integration adapter framework: retries, circuit breaker, logs, health | R2 | P0 |
| FR-INT-014 | Label printer / weighing scale | R4 | P2 |
| FR-INT-015 | Maps/geocoding for delivery zones | R2 | P1 |

### SYN — Offline & synchronization
| ID | Requirement | Rel | Pri |
|---|---|---|---|
| FR-SYN-001 | Device keeps a local store of catalog, config and its branch's open orders | R1 | P0 |
| FR-SYN-002 | Offline detection with clear mode indicator on every staff screen | R1 | P0 |
| FR-SYN-003 | Local command outbox with client UUIDv7 IDs and idempotency keys | R1 | P0 |
| FR-SYN-004 | Edge agent relays commands/events among POS, waiter and KDS over the LAN | R1 | P0 |
| FR-SYN-005 | Edge agent print spooler with retry and reprint | R1 | P0 |
| FR-SYN-006 | Offline order-number ranges per device/agent | R1 | P0 |
| FR-SYN-007 | Offline guardrails (allowed payment methods, discount limits, maximum offline duration) | R1 | P0 |
| FR-SYN-008 | Resync on reconnect: ordered replay, dedupe, server revalidation | R1 | P0 |
| FR-SYN-009 | Conflict detection and manager review queue | R1 | P0 |
| FR-SYN-010 | Versioned catalog/config delta sync | R1 | P0 |
| FR-SYN-011 | Sync status dashboard per branch/device | R1 | P1 |
| FR-SYN-012 | Edge agent installation, pairing and auto-update | R1 | P0 |
| FR-SYN-013 | Graceful degradation when the edge agent itself is down | R2 | P1 |

---

## Non-functional requirements (IDs)

Targets and measurement methods: [non-functional](non-functional.md).

| ID | Requirement (short) |
|---|---|
| NFR-PERF-001 | QR/online menu first load on mid-range Android over 4G |
| NFR-PERF-002 | Order submission API latency |
| NFR-PERF-003 | Kitchen ticket appears on KDS after submission (online and LAN) |
| NFR-PERF-004 | POS UI response to item tap |
| NFR-PERF-005 | Standard report generation time |
| NFR-AVL-001 | Cloud service availability |
| NFR-AVL-002 | Planned maintenance windows outside trading hours |
| NFR-REL-001 | No accepted order is ever lost |
| NFR-REL-002 | No duplicate financial transaction from retries/duplicates |
| NFR-REL-003 | Exactly-once business effect for external callbacks |
| NFR-OFF-001 | Offline operating duration for POS/waiter/KDS |
| NFR-OFF-002 | Resync time after reconnect |
| NFR-SCAL-001 | Capacity horizon (tenants, branches, devices) |
| NFR-SCAL-002 | Peak branch throughput |
| NFR-SEC-001 | Tenant data isolation |
| NFR-SEC-002 | Application security verification level |
| NFR-SEC-003 | Encryption in transit and at rest |
| NFR-SEC-004 | Secrets management |
| NFR-SEC-005 | Credential storage |
| NFR-SEC-006 | Abuse/rate limiting |
| NFR-SEC-007 | Secure context on the branch LAN (WSS with publicly trusted agent certificate) — CAND-08 |
| NFR-SEC-008 | Edge-agent key custody (TLS key generated on the agent, never leaves it) — CR-003 |
| NFR-PRIV-001 | Personal-data minimization and purpose limitation |
| NFR-PRIV-002 | Data subject requests (access/deletion) |
| NFR-PRIV-003 | Data-classification tags on every entity — CAND-09 |
| NFR-AUD-001 | Retention of financial and audit records |
| NFR-OBS-001 | Logs, metrics, traces with tenant/branch/device correlation |
| NFR-OBS-002 | Alerting on business-critical failures |
| NFR-DR-001 | Recovery point / recovery time objectives |
| NFR-DR-002 | Restore drills |
| NFR-A11Y-001 | Accessibility level of customer-facing UIs |
| NFR-L10N-001 | Bangla and English across customer and staff UIs |
| NFR-L10N-002 | Currency, number, date and time formatting |
| NFR-L10N-003 | Bangla prints legibly on certified receipt/KOT printers — CAND-07 |
| NFR-COMP-001 | Supported browsers, OS and devices |
| NFR-USAB-001 | POS speed and learnability |
| NFR-MAINT-001 | Automated test coverage of domain logic |
| NFR-MAINT-002 | Enforced module boundaries |
| NFR-UPG-001 | Zero-downtime deployments |
| NFR-UPG-002 | Backward compatibility window for device apps and offline clients |
| NFR-PORT-001 | Tenant data export format |

---

## Candidate requirements (decided at stage 3 — Approve, CR-001)

The documentation QA pass (2026-12-21) found these possible additions. They were decided at baseline approval (APR-002, [CR-001](../12-project-management/change-control.md)): **18 accepted, 2 accepted by merging into existing items, 0 rejected**. New items follow [change-control](../12-project-management/change-control.md) from here on.

| CAND | Addition | Decision | Result | Related |
|---|---|---|---|---|
| CAND-01 | Go-live checklist and training/sandbox mode (orders excluded from reports and invoices) | Accepted (R1, P1) | **FR-PLT-016** | Q-268, [workflow 10](../05-workflows/10-tenant-onboarding-and-configuration.md) |
| CAND-02 | Remake / comp item at zero price, with reason and approval | Accepted (R1, P1) | **FR-ORD-026** | Q-253 |
| CAND-03 | Escalation when a QR order waits too long for approval | Accepted (R1, P1) | **FR-QR-017** | Q-403 |
| CAND-04 | Record pricing variance for offline orders priced on a stale catalog | Accepted | AC on FR-SYN-008 | Q-305 |
| CAND-05 | Effective-dated branch tax profile with several components (VAT + SD) | Accepted | AC on FR-PRC-003 | Q-007, Q-112 |
| CAND-06 | Joint rule for legal invoice numbering of offline sales | Accepted (per-register series) | **BR-BIL-012** (FR-BIL-005, FR-SYN-006) | Q-116 |
| CAND-07 | Bangla text prints legibly on certified receipt/KOT printers | Accepted | **NFR-L10N-003** | R-106, Q-312 |
| CAND-08 | Secure context (HTTPS/WSS) on the branch LAN for PWAs and the edge agent | Accepted | **NFR-SEC-007** | Q-357 |
| CAND-09 | Data-classification tags on entities (PII / financial / operational) | Accepted | **NFR-PRIV-003** | Q-351, [ADR-015](../11-adr/ADR-015-hosting-region.md) |
| CAND-10 | Dead-letter queue view and event replay tool for platform operators | Accepted | AC on FR-PLT-010 | [ADR-010](../11-adr/ADR-010-outbox-domain-events.md) |
| CAND-11 | "Awaiting payment" list at POS for kiosk/online pay-at-counter orders | Accepted (R2, P1) | **FR-POS-016** | Q-259 |
| CAND-12 | Credit note when buyer details change after the invoice is issued | Accepted | AC on FR-BIL-008 | Q-115 |
| CAND-13 | Guest-facing order-status update latency ≤ 5 s p95 | Accepted | Extends NFR-PERF-003 | FR-QR-009 |
| CAND-14 | "Payments to verify" list for card/MFS payments recorded offline | Accepted | AC on FR-PAY-003 / FR-PAY-007 | FR-SYN-007, Q-209 |
| CAND-15 | Explicit "sell outside menu schedule" override | Merged | Stays an AC of FR-ORD-003 (permission `ordering.order.override_schedule`) | FR-CAT-001 |
| CAND-16 | Refunds are not executed offline; they are queued as requests | Accepted | AC on FR-PAY-010 and FR-POS-013 | Q-160 |
| CAND-17 | Unresolved sync conflicts block business-day close; replayed commands authorized as of their creation time; actions of since-revoked staff flagged | Accepted | **BR-SYN-019, BR-SYN-020, BR-SYN-021** (FR-SYN-009, FR-CSH-008) | Q-404 |
| CAND-18 | Idempotency-key retention ≥ 72 h | Accepted | Extends NFR-REL-002 | [ADR-008](../11-adr/ADR-008-uuidv7-idempotency.md) |
| CAND-19 | Device app version gate (`X-App-Version` → `426 UPGRADE_REQUIRED`) | Accepted | Extends NFR-UPG-002 | [deployment-and-infrastructure](../07-architecture/deployment-and-infrastructure.md) |
| CAND-20 | Standard API error codes (`IDEMPOTENCY_KEY_REQUIRED`, `IDEMPOTENCY_KEY_REUSED`, `REQUEST_IN_PROGRESS`, `MODULE_NOT_ENABLED`, `NOT_ENTITLED`, `SESSION_CLOSED`) | Merged | API conventions in [architecture-overview](../07-architecture/architecture-overview.md); OpenAPI in Phase 2 | — |

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C22 NFR-SEC-008 added to the catalog | CR-003 / APR-007 |
| v1.3 | 2026-12-21 | CR-C51 FR-IAM-009 moved to R1 (P0) | CR-007 / APR-009 |
