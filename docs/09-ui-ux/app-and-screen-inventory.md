# Application & Screen Inventory

> Status: Baseline v1.3 · Lifecycle stage: 2 — Document · Related: [design-system](design-system.md), [stakeholders-and-roles](../03-business-domain/stakeholders-and-roles.md), [requirements catalog](../04-requirements/README.md), [05-workflows](../05-workflows/README.md), [ADR-005](../11-adr/ADR-005-monorepo-and-app-split.md), [ADR-006](../11-adr/ADR-006-nextjs-frontends-static-pwa.md)

This inventory lists every application and screen needed for the full product vision, tagged by release. Screen IDs use the namespace `SCR-<APP>-nnn`. Wireframes and prototypes come in the **detailed design phase**, after baseline approval (guideline §14). This is the screen list they will cover. **[Proposed]**

## 1. Applications

| App | Users | Form factor | Density ([design-system](design-system.md)) | Connectivity | Release |
|---|---|---|---|---|---|
| **admin** — platform console | PLATFORM_* roles | Desktop browser | admin | Online | R1 |
| **admin** — restaurant back office | OWNER, ORG_ADMIN, BRANCH_MANAGER, ACCOUNTANT, AUDITOR, … | Desktop/tablet browser; owner dashboard also mobile | admin | Online | R1 |
| **ops** — mode POS | CASHIER, SUPERVISOR, BRANCH_MANAGER | Windows 10/11 15.6" touch all-in-one, current Chrome/Edge, + LAN receipt printer + drawer ([Confirmed Q-180 · G-SITE]) | touch | Offline-capable (LAN via edge agent) | R1 |
| **ops** — mode WAITER | WAITER, HOST, SUPERVISOR | Android 12+ phone, 6" or larger (installable PWA, FR-WTR-012) | touch | Offline-capable | R1 |
| **ops** — mode KDS | KITCHEN_STAFF, BARTENDER, KITCHEN_MANAGER | 10–13" Android 12+ tablet, or a 15–22" display with an Android box, Chrome kiosk mode | kds | Offline-capable | R1 |
| **ops** — mode EXPO | EXPO, KITCHEN_MANAGER, PACKER | Tablet/display | kds | Offline-capable | R1 |
| **ops** — mode ORDER_DISPLAY | Customers (view only) | TV display | kds | Offline-capable (read-only) | R2 |
| **kiosk** | GUEST_CUSTOMER | Portrait touchscreen kiosk | kiosk | Online required | R2 |
| **storefront** — QR | GUEST_CUSTOMER (REGISTERED in R2) | Guest's phone browser | touch | Online required | R1 |
| **storefront** — online | GUEST_/REGISTERED_CUSTOMER | Phone/desktop browser | touch | Online required | R2 |
| **edge agent** — local status page | BRANCH_MANAGER, PLATFORM_SUPPORT | Browser on branch LAN | admin | LAN | R1 |
| **rider view** | RIDER | Phone browser | touch | Online | R3 |

## 2. Screen inventory

### 2.1 Admin — platform console (`SCR-PLT`)

| ID | Screen | Purpose | Roles | FR refs | Rel |
|---|---|---|---|---|---|
| SCR-PLT-001 | Platform sign-in with MFA | Authenticate platform users | PLATFORM_* | FR-IAM-001, FR-IAM-009, FR-IAM-012 | R1 |
| SCR-PLT-002 | Tenants list | Search, status, plan, health | PLATFORM_SUPER_ADMIN, PLATFORM_SUPPORT | FR-PLT-001, FR-PLT-002 | R1 |
| SCR-PLT-003 | Tenant detail | Profile, subscription, entitlements, branches, suspend/reactivate | PLATFORM_SUPER_ADMIN | FR-PLT-002, FR-PLT-004, FR-PLT-005 | R1 |
| SCR-PLT-004 | Create tenant / onboarding wizard | Legal info, owner account, business template | PLATFORM_SUPER_ADMIN | FR-PLT-001, FR-PLT-012 | R1 |
| SCR-PLT-005 | Plans & modules | Define plans, modules, limits; add-ons | PLATFORM_SUPER_ADMIN | FR-PLT-003, FR-PLT-008 | R1 |
| SCR-PLT-006 | Support access requests | Request/see tenant-approved grants | PLATFORM_SUPPORT | FR-PLT-011 | R1 |
| SCR-PLT-007 | Platform operations dashboard | Device health, sync backlog, errors per tenant | PLATFORM_SUPER_ADMIN, PLATFORM_SUPPORT | FR-PLT-010 | R2 |
| SCR-PLT-008 | Subscription billing | Invoices and payment status | PLATFORM_FINANCE | FR-PLT-009 | R2 |
| SCR-PLT-009 | Platform users & roles | Manage platform staff | PLATFORM_SUPER_ADMIN | FR-IAM-012 | R1 |
| SCR-PLT-010 | Announcements | Maintenance notices | PLATFORM_SUPER_ADMIN | FR-PLT-015 | R3 |
| SCR-PLT-011 | Dead-letter queue & event replay | Failed events/jobs, payload under support grant, replay (audited) | PLATFORM_SUPER_ADMIN, PLATFORM_SUPPORT | FR-PLT-010 | R2 |

### 2.2 Admin — restaurant back office (`SCR-ADM`)

| ID | Screen | Purpose | Roles | FR refs | Rel |
|---|---|---|---|---|---|
| SCR-ADM-001 | Sign-in, MFA, password reset | Staff authentication; MFA for OWNER and ORG_ADMIN (TOTP, recovery codes) | All tenant staff | FR-IAM-001, FR-IAM-007, FR-IAM-009 | R1 |
| SCR-ADM-002 | Owner dashboard | Today's sales, orders, channel mix, open tables, alerts | OWNER, BRANCH_MANAGER | FR-RPT-011 | R1 |
| SCR-ADM-003 | Brands | Brand profile, logo, theme | ORG_ADMIN | FR-ORG-001, FR-CFG-011 | R1 |
| SCR-ADM-004 | Branches | Address, BIN, hours, holidays, temporary closure | ORG_ADMIN, BRANCH_MANAGER | FR-ORG-002, FR-ORG-003 | R1 |
| SCR-ADM-005 | Floor plan editor | Floors, zones, tables (drag to position) | BRANCH_MANAGER | FR-ORG-004, FR-ORG-005 | R1 |
| SCR-ADM-006 | Table QR codes | Generate, print, regenerate, revoke | BRANCH_MANAGER | FR-QR-001 | R1 |
| SCR-ADM-007 | Stations & routing | Stations, KDS/printer binding | KITCHEN_MANAGER, BRANCH_MANAGER | FR-ORG-006, FR-KIT-001 | R1 |
| SCR-ADM-008 | Devices | Pair (code), profile, status, revoke | BRANCH_MANAGER | FR-ORG-007, FR-ORG-008, FR-ORG-009 | R1 |
| SCR-ADM-009 | Printers & peripherals | Printer registry, test print | BRANCH_MANAGER | FR-ORG-010, FR-INT-001 | R1 |
| SCR-ADM-010 | Users & staff | Staff profiles, PIN reset, MFA reset (OWNER), branch assignment | ORG_ADMIN, HR_MANAGER, OWNER | FR-IAM-013, FR-IAM-002, FR-IAM-009 | R1 |
| SCR-ADM-011 | Roles & permissions | Templates, custom roles, scopes | OWNER, ORG_ADMIN | FR-IAM-003, FR-IAM-004 | R1 |
| SCR-ADM-012 | Menus & categories | Menus with schedules, category order | ORG_ADMIN | FR-CAT-001, FR-CAT-002 | R1 |
| SCR-ADM-013 | Products | Product editor: bilingual, variants, modifiers, tax category, routing, course, allergens, availability | ORG_ADMIN | FR-CAT-003, FR-CAT-004, FR-CAT-008, FR-CAT-009, FR-CAT-016 | R1 |
| SCR-ADM-014 | Modifier groups | Reusable groups with rules | ORG_ADMIN | FR-CAT-005 | R1 |
| SCR-ADM-015 | Catalog publish | Diff draft vs published, publish to branches, version history | ORG_ADMIN | FR-CAT-012 | R1 |
| SCR-ADM-016 | Combos | Meal deals | ORG_ADMIN | FR-CAT-007 | R2 |
| SCR-ADM-017 | Price lists | Branch/channel/fulfillment prices | ORG_ADMIN | FR-PRC-001 | R1 |
| SCR-ADM-018 | Taxes & charges | Tax categories, rates with effective dates, service/packaging charges, calculation order, rounding | ORG_ADMIN, ACCOUNTANT | FR-PRC-003, FR-PRC-004, FR-PRC-005, FR-PRC-006, FR-PRC-011 | R1 |
| SCR-ADM-019 | Discount reasons & limits | Reason codes, per-role limits | ORG_ADMIN | FR-PRC-008 | R1 |
| SCR-ADM-020 | Coupons & promotions | Coupons (R2), automatic promotions (R3) | MARKETING_MANAGER | FR-PRC-009, FR-PRC-010 | R2 |
| SCR-ADM-021 | Configuration | Hierarchical settings with effective-value view and source level; channel/module enablement; rule parameters | ORG_ADMIN, BRANCH_MANAGER | FR-CFG-001 – FR-CFG-008, FR-CFG-014 | R1 |
| SCR-ADM-022 | Templates (receipt/KOT/invoice) | Layout and fields, preview | ORG_ADMIN | FR-CFG-009 | R1 |
| SCR-ADM-023 | Localization | Languages, formats | ORG_ADMIN | FR-CFG-013 | R1 |
| SCR-ADM-024 | Orders explorer | Search, timeline, details | BRANCH_MANAGER, ACCOUNTANT, AUDITOR | FR-ORD-015, FR-ORD-020 | R1 |
| SCR-ADM-025 | Invoices & credit notes | Search, reprint (audited), credit note | ACCOUNTANT, BRANCH_MANAGER | FR-BIL-005, FR-BIL-006, FR-BIL-009 | R1 |
| SCR-ADM-026 | Payments & refunds | Payment list, refund approvals | ACCOUNTANT, BRANCH_MANAGER | FR-PAY-010, FR-PAY-011 | R1 |
| SCR-ADM-027 | Shifts & business days | Shift list, variance approvals, day close | BRANCH_MANAGER, ACCOUNTANT | FR-CSH-005, FR-CSH-008 | R1 |
| SCR-ADM-028 | Reports | Sales, channel/fulfillment, products, payments, discounts/voids/refunds, VAT, shift; export | OWNER, BRANCH_MANAGER, ACCOUNTANT | FR-RPT-001 – FR-RPT-007, FR-RPT-013, FR-RPT-014 | R1 |
| SCR-ADM-029 | Audit log | Filter and export audit entries, support-access history | OWNER, AUDITOR | FR-AUD-002, FR-AUD-006 | R1 |
| SCR-ADM-030 | Sync & conflicts | Branch/device sync status, conflict review queue | BRANCH_MANAGER | FR-SYN-009, FR-SYN-011 | R1 |
| SCR-ADM-031 | Customers | Profiles, history, consent | BRANCH_MANAGER, MARKETING_MANAGER | FR-CUS-001, FR-CUS-002, FR-CUS-008 | R1 |
| SCR-ADM-032 | Support access approvals | Approve/revoke platform support grants | OWNER | FR-PLT-011, FR-AUD-006 | R1 |
| SCR-ADM-033 | Subscription & plan | View plan, entitlements, usage vs limits | OWNER | FR-PLT-005, FR-PLT-006 | R1 |
| SCR-ADM-034 | Storefront settings | Domain, hours, delivery zones, slots | ORG_ADMIN | FR-CFG-012, FR-ONL-003, FR-ONL-008 | R2 |
| SCR-ADM-035 | Payment methods & gateways | Methods per branch/channel, gateway credentials | OWNER, ORG_ADMIN | FR-PAY-001, FR-INT-004 | R1 (methods) / R2 (gateways) |
| SCR-ADM-036 | Notifications templates | SMS/email templates EN/BN | ORG_ADMIN | FR-NTF-004 | R2 |
| SCR-ADM-037 | Attendance & timesheets | Clock records, corrections | HR_MANAGER | FR-EMP-001, FR-EMP-002, FR-EMP-005 | R2 |
| SCR-ADM-038 | Feedback | Ratings and comments | BRANCH_MANAGER | FR-CUS-005 | R2 |
| SCR-ADM-039 | Inventory (suite) | Ingredients, recipes, stock, suppliers, PO, GRN, adjustments, transfers, waste, stocktake | INVENTORY_MANAGER, STOREKEEPER, PURCHASER | FR-INV-001 – FR-INV-014 | R3 |
| SCR-ADM-040 | Reservations & waitlist | Bookings calendar, deposits | HOST, BRANCH_MANAGER | FR-DIN-010, FR-DIN-011 | R3 |
| SCR-ADM-041 | Loyalty & campaigns | Rules, tiers, segments | MARKETING_MANAGER | FR-CUS-003, FR-CUS-004, FR-CUS-007 | R3/R4 |
| SCR-ADM-042 | Data import/export | Menu/branch import, tenant export | ORG_ADMIN, OWNER | FR-CAT-014, FR-ORG-013, FR-PLT-013 | R2 |
| SCR-ADM-043 | Training mode & go-live checklist | Branch TRAINING/LIVE switch, checklist items with fix links, go-live confirmation | BRANCH_MANAGER, OWNER | FR-PLT-016, FR-PLT-012 | R1 |
| SCR-ADM-044 | Payments to verify | Offline card/MFS payments awaiting verification against slips/statements; verify or dispute | SUPERVISOR, BRANCH_MANAGER, ACCOUNTANT | FR-PAY-003, FR-PAY-007 | R1 |

### 2.3 Ops — POS mode (`SCR-POS`)

| ID | Screen | Purpose | Roles | FR refs | Rel |
|---|---|---|---|---|---|
| SCR-POS-001 | Device pairing | Enter pairing code; select mode/station | BRANCH_MANAGER | FR-ORG-007 | R1 |
| SCR-POS-002 | PIN lock / user switch | PIN sign-in, auto-lock | CASHIER, SUPERVISOR | FR-POS-015, FR-IAM-002, FR-IAM-008 | R1 |
| SCR-POS-003 | Shift open / count | Opening float by denomination | CASHIER | FR-CSH-002 | R1 |
| SCR-POS-004 | Home: order type & floor | Choose dine-in (floor view) / takeaway / phone; open orders list | CASHIER | FR-POS-002, FR-POS-004, FR-DIN-001 | R1 |
| SCR-POS-005 | Order entry | Category grid, search, favorites, modifiers, cart, notes, seats, courses, send/hold | CASHIER | FR-POS-001, FR-ORD-006, FR-ORD-007, FR-ORD-011, FR-ORD-012 | R1 |
| SCR-POS-006 | Parked orders | Hold/recall | CASHIER | FR-POS-003 | R1 |
| SCR-POS-007 | Order detail & actions | Timeline, void, transfer, merge/split, cancel | CASHIER, SUPERVISOR | FR-ORD-009, FR-ORD-010, FR-ORD-013, FR-ORD-014, FR-POS-013 | R1 |
| SCR-POS-008 | Check & split | Pre-bill, split modes, combine | CASHIER | FR-BIL-001, FR-BIL-002, FR-BIL-003, FR-BIL-004 | R1 |
| SCR-POS-009 | Payment | Cash/card-ref/MFS-ref, multiple methods, change, receipt/invoice print | CASHIER | FR-POS-006, FR-PAY-002 – FR-PAY-005, FR-PAY-007, FR-BIL-005 | R1 |
| SCR-POS-010 | Discount & manager override | Apply discount, reason; override PIN | CASHIER, SUPERVISOR | FR-POS-005, FR-IAM-006, FR-AUD-003 | R1 |
| SCR-POS-011 | Refund / void payment | Refund flows with approval | CASHIER, BRANCH_MANAGER | FR-PAY-010, FR-PAY-011, FR-POS-013 | R1 |
| SCR-POS-012 | Customer lookup | Attach customer by phone | CASHIER | FR-POS-008, FR-CUS-001 | R1 |
| SCR-POS-013 | Takeaway queue & collection | Tokens, ready, collected | CASHIER, PACKER | FR-TKW-002, FR-TKW-006 | R1 |
| SCR-POS-014 | Sold-out manager | Toggle 86 items | CASHIER, SUPERVISOR | FR-POS-011, FR-CAT-010 | R1 |
| SCR-POS-015 | Cash movements | Paid-in/out, no-sale | CASHIER, SUPERVISOR | FR-CSH-003, FR-CSH-004 | R1 |
| SCR-POS-016 | Shift close & X/Z report | Denomination count, variance, reports | CASHIER, BRANCH_MANAGER | FR-CSH-005, FR-CSH-006, FR-CSH-007 | R1 |
| SCR-POS-017 | Service requests & QR approvals | Inbox of requests and pending QR orders; escalated QR rounds highlighted with wait time | CASHIER, SUPERVISOR | FR-DIN-008, FR-DIN-009, FR-WTR-006, FR-QR-017 | R1 |
| SCR-POS-018 | Sync / offline status | Pending commands, conflicts, edge agent link | CASHIER, BRANCH_MANAGER | FR-SYN-002, FR-SYN-011 | R1 |
| SCR-POS-019 | Business day close | Pre-checks and close | BRANCH_MANAGER | FR-CSH-008 | R1 |
| SCR-POS-020 | Delivery order capture | Address, zone, fee | CASHIER | FR-DLV-001, FR-POS-002 | R2 |
| SCR-POS-021 | Customer-facing display | Cart and total mirror | — | FR-POS-014 | R3 |
| SCR-POS-022 | Payments to verify | Offline card/MFS payments to verify after sync (POS view of SCR-ADM-044) | SUPERVISOR, BRANCH_MANAGER | FR-PAY-003, FR-PAY-007 | R1 |
| SCR-POS-023 | Remake / comp dialog | Pick line, remake or comp, reason, manager PIN | CASHIER, SUPERVISOR | FR-ORD-026, FR-IAM-006 | R1 |
| SCR-POS-024 | Awaiting payment | Kiosk/online pay-at-counter orders by token, age, expiry | CASHIER | FR-POS-016 | R2 |

### 2.4 Ops — WAITER mode (`SCR-WTR`)

| ID | Screen | Purpose | Roles | FR refs | Rel |
|---|---|---|---|---|---|
| SCR-WTR-001 | PIN sign-in | As POS | WAITER | FR-IAM-002 | R1 |
| SCR-WTR-002 | My tables | Assigned sections/tables with alerts | WAITER | FR-WTR-001, FR-DIN-001 | R1 |
| SCR-WTR-003 | Open session | Guest count, table(s) | WAITER, HOST | FR-WTR-002, FR-DIN-002 | R1 |
| SCR-WTR-004 | Table session | Rounds, item statuses, served marking, QR orders | WAITER | FR-WTR-007, FR-DIN-003 | R1 |
| SCR-WTR-005 | Take order | Menu, modifiers, seats, courses, notes, send/hold/fire | WAITER | FR-WTR-003, FR-WTR-004 | R1 |
| SCR-WTR-006 | Notifications | Food ready, service requests, QR approvals (re-alert at 2 min); screen kept awake during shift | WAITER | FR-WTR-005, FR-WTR-006, FR-NTF-001, FR-QR-017 | R1 |
| SCR-WTR-007 | Transfer / merge | Move session or items | WAITER, SUPERVISOR | FR-WTR-008, FR-DIN-004, FR-DIN-005 | R1 |
| SCR-WTR-008 | Bill & split | Request/print bill, split | WAITER | FR-WTR-009, FR-BIL-002 | R1 |
| SCR-WTR-009 | Collect payment | Cash/MFS record if permitted (off by default, Q-210: "Bill sent to cashier") | WAITER | FR-WTR-010 | R1 |
| SCR-WTR-010 | Offline status | Connection, pending items | WAITER | FR-WTR-011, FR-SYN-002 | R1 |

### 2.5 Ops — KDS, EXPO, ORDER_DISPLAY (`SCR-KDS`, `SCR-EXP`, `SCR-ODS`)

| ID | Screen | Purpose | Roles | FR refs | Rel |
|---|---|---|---|---|---|
| SCR-KDS-001 | Station queue | Tickets for this station, aging, item/ticket bump | KITCHEN_STAFF, BARTENDER | FR-KIT-002, FR-KIT-003, FR-KIT-010 | R1 |
| SCR-KDS-002 | Recall & history | Recently bumped tickets, recall | KITCHEN_STAFF | FR-KIT-004 | R1 |
| SCR-KDS-003 | Sold-out quick toggle | Mark items unavailable | KITCHEN_MANAGER | FR-CAT-010 | R1 |
| SCR-KDS-004 | All-day counts | Pending quantities per item | KITCHEN_STAFF | FR-KIT-017 | R2 |
| SCR-EXP-001 | Expo board | All stations per order; ready when complete; call waiter | EXPO, KITCHEN_MANAGER | FR-KIT-009, FR-KIT-012 | R1 |
| SCR-EXP-002 | Packing view | Takeaway/delivery bagging checklist | PACKER | FR-TKW-004, FR-TKW-006 | R1 |
| SCR-ODS-001 | Customer order display | Preparing / Ready tokens | — (public display) | FR-KIT-013, FR-TKW-005 | R2 |

### 2.6 Storefront — QR (`SCR-QR`)

| ID | Screen | Purpose | Roles | FR refs | Rel |
|---|---|---|---|---|---|
| SCR-QR-001 | Landing (scan result) | Brand, table, language, session state (menu-only / order / closed) | GUEST_CUSTOMER | FR-QR-002, FR-QR-003, FR-QR-005 | R1 |
| SCR-QR-002 | Menu | Categories, items, search, tags, sold-out | GUEST_CUSTOMER | FR-QR-002, FR-CAT-008 | R1 |
| SCR-QR-003 | Item detail | Variants, modifiers, notes, quantity | GUEST_CUSTOMER | FR-QR-007 | R1 |
| SCR-QR-004 | Cart & submit | Review, price breakdown with "Prices exclude 5% VAT" notice, submit | GUEST_CUSTOMER | FR-QR-007, FR-QR-008 | R1 |
| SCR-QR-005 | Table orders & status | All rounds of the session with status; "We're confirming your order with staff" after 5 min waiting | GUEST_CUSTOMER | FR-QR-006, FR-QR-009, FR-QR-017 | R1 |
| SCR-QR-006 | Service request | Call waiter, water, cutlery, bill | GUEST_CUSTOMER | FR-QR-010, FR-QR-011 | R1 |
| SCR-QR-007 | Bill view | Current bill / split view | GUEST_CUSTOMER | FR-QR-011 | R1 |
| SCR-QR-008 | Pay online | Gateway hand-off and result | GUEST_CUSTOMER | FR-QR-012, FR-PAY-006 | R2 |
| SCR-QR-009 | Feedback | Rating after session | GUEST_CUSTOMER | FR-QR-013 | R2 |
| SCR-QR-010 | Unavailable / expired | Session closed, ordering paused, offline branch | GUEST_CUSTOMER | FR-QR-005, FR-QR-014 | R1 |

### 2.7 Storefront — online (`SCR-ONL`), R2

| ID | Screen | Purpose | Roles | FR refs | Rel |
|---|---|---|---|---|---|
| SCR-ONL-001 | Home / branch selection | Brand landing, branch by location | GUEST/REGISTERED_CUSTOMER | FR-ONL-001, FR-ONL-002 | R2 |
| SCR-ONL-002 | Menu & item detail | Online menu (SEO pages) | Customers | FR-ONL-004, FR-ONL-014 | R2 |
| SCR-ONL-003 | Cart | Lines, coupon, fees | Customers | FR-ONL-009, FR-ONL-008 | R2 |
| SCR-ONL-004 | Checkout | Fulfillment, slot, address, payment | Customers | FR-ONL-006, FR-ONL-007, FR-ONL-010 | R2 |
| SCR-ONL-005 | OTP sign-in | Phone OTP | Customers | FR-ONL-005, FR-IAM-010 | R2 |
| SCR-ONL-006 | Order tracking | Status timeline, cancel request | Customers | FR-ONL-011, FR-ONL-013 | R2 |
| SCR-ONL-007 | Account | Addresses, history, reorder, consent | REGISTERED_CUSTOMER | FR-ONL-006, FR-ONL-012, FR-CUS-008 | R2 |
| SCR-ONL-008 | Store closed / pre-order | Hours, holidays, pause | Customers | FR-ONL-003 | R2 |

### 2.8 Kiosk (`SCR-KSK`), R2

| ID | Screen | Purpose | FR refs | Rel |
|---|---|---|---|---|
| SCR-KSK-001 | Attract / welcome | Promotions, language | FR-KSK-001 | R2 |
| SCR-KSK-002 | Order type | Dine-in / takeaway | FR-KSK-002 | R2 |
| SCR-KSK-003 | Menu & customization | Large tiles, modifiers, upsell | FR-KSK-003 | R2 |
| SCR-KSK-004 | Cart review | Breakdown | FR-KSK-004 | R2 |
| SCR-KSK-005 | Payment | Gateway QR/MFS, card, pay at counter | FR-KSK-005 | R2 |
| SCR-KSK-006 | Confirmation & token | Token, receipt print | FR-KSK-006, FR-KSK-007 | R2 |
| SCR-KSK-007 | Idle warning / reset | Timeout | FR-KSK-008 | R2 |
| SCR-KSK-008 | Out of service | Offline or hardware fault | FR-KSK-010 | R2 |
| SCR-KSK-009 | Staff maintenance (PIN) | Device status, printer test | FR-KSK-009 | R2 |

### 2.9 Edge agent local status page (`SCR-EDG`)

| ID | Screen | Purpose | Roles | FR refs | Rel |
|---|---|---|---|---|---|
| SCR-EDG-001 | Agent status | Cloud link, LAN clients, queue depth, last sync, version | BRANCH_MANAGER, PLATFORM_SUPPORT | FR-SYN-011, FR-SYN-012 | R1 |
| SCR-EDG-002 | Print spooler | Jobs, failures, reprint, printer test | BRANCH_MANAGER | FR-SYN-005, FR-INT-001 | R1 |
| SCR-EDG-003 | Pairing & update | Pair agent, see the release stage (CANARY/PILOT/STABLE, assigned by the platform) and update state | BRANCH_MANAGER | FR-SYN-012 | R1 |

**Count (R1):** 7 platform-console, 34 back-office, 21 POS, 10 waiter, 5 KDS/expo, 8 QR and 3 edge screens, **88 R1 screens** in total (4 added by CR-001). This drives UI/UX effort in the WBS.

## 3. Key navigation flows

### 3.1 POS (R1)

```mermaid
flowchart TD
  A["Device paired"] --> B["PIN lock screen"]
  B --> C{"Shift open?"}
  C -- No --> D["Shift open: count float"] --> E
  C -- Yes --> E["Home: order type + floor + open orders"]
  E -->|Dine-in| F["Floor view: pick table"] --> G["Order entry"]
  E -->|Takeaway / Phone| G
  E --> Q["Service requests and QR approvals"]
  E --> T["Takeaway queue"]
  G -->|Send / Hold / Fire| H["Order detail"]
  G -->|Park| P["Parked orders"] --> G
  H --> I["Check and split"]
  I --> J["Payment"]
  J --> K["Receipt / VAT invoice print"]
  K --> E
  H -->|Void, transfer, discount| M["Manager override PIN"] --> H
  E --> S["Shift close and Z report"] --> B
  E -.-> O["Offline / sync status"]
```

### 3.2 QR table ordering (R1)

```mermaid
flowchart TD
  A["Guest scans table QR"] --> B{"Token valid and branch accepting?"}
  B -- No --> X["Unavailable / expired screen"]
  B -- Yes --> C{"QR mode"}
  C -->|Menu-only| M["Menu browse only"]
  C -->|Order-enabled| D{"Dining session open?"}
  D -- "No (policy: staff opens)" --> W["Ask waiter to seat you + call waiter"]
  D -- "Yes / auto-open" --> E["Menu"]
  E --> F["Item detail: variants and modifiers"] --> G["Cart"]
  G --> H["Submit order"] --> I["Table orders and status"]
  I -->|Order more| E
  I --> R["Service request"]
  I --> J["Request bill / view bill"]
  J -->|"R2: pay online"| K["Gateway payment"] --> L["Paid / feedback"]
  J -->|"R1: pay to staff"| Z["Waiter / counter settles"]
```

## 4. Open items

| ID | Item |
|---|---|
| Q-126 | **Answered 2026-12-21 (→ Q-180):** POS = Windows 10/11 15.6" touch all-in-one; waiter = Android 12+ phones (6"+); KDS = 10–13" Android tablet or 15–22" display with Android box. Wireframes target these sizes; confirmed at G-SITE. |
| Q-127 | Should the owner dashboard be a separate mobile-first view, or the responsive admin dashboard (SCR-ADM-002)? |

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C04 platform-staff MFA in R1 | CR-003 / APR-007 |
| v1.2 | 2026-12-21 | CR-C35 SCR-EDG-003 release stage instead of update channel | CR-005 / APR-008 |
| v1.3 | 2026-12-21 | CR-C51 tenant MFA on SCR-ADM-001 and MFA reset on SCR-ADM-010 (FR-IAM-009) | CR-007 / APR-009 |
