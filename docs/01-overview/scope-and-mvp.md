# Scope, MVP & Releases

> Status: Baseline v1.3 · Lifecycle stage: 2 — Document · Related: [vision](vision.md), [requirements catalog](../04-requirements/README.md), [roadmap-and-releases](../12-project-management/roadmap-and-releases.md), [wbs-and-mvp-backlog](../12-project-management/wbs-and-mvp-backlog.md), [bounded-contexts](../06-domain-model/bounded-contexts.md)

## 1. Product scope (whole vision)

**[Confirmed]** All six ordering experiences are in the product scope:
- QR table ordering
- self-service kiosk
- cashier POS
- waiter app
- online ordering
- takeaway/pickup

They are delivered on one multi-tenant platform, with access configured per client.

The full functional scope is the **requirements catalog** ([04-requirements/README.md](../04-requirements/README.md)), organized into 17 bounded contexts. The scope is split into releases so the platform can reach a working pilot early without compromising the shared core.

## 2. Release definitions **[Proposed]**

| Release | Theme | Primary target | Contents (summary) |
|---|---|---|---|
| **R1 — Casual-dining pilot** (D4) | Shared core + table service, offline-capable | Pilot casual-dining client, 1–3 branches | **Platform & tenancy:** tenants, plans, entitlements, support access, onboarding template · **Organization:** brands, branches, floors/tables, stations, devices, printers · **IAM:** users, PIN, roles, scoped permissions, manager override, MFA for owners, org admins and platform staff (CR-007) · **Configuration:** hierarchy, channel/module enablement, templates, theme, localization EN/BN · **Catalog:** menus, products, variants, modifiers, allergens, availability, sold-out, publish · **Pricing:** price lists, VAT, service charge, packaging, manual discounts, rounding, snapshots · **Ordering:** order engine, dining sessions, service requests · **Kitchen:** routing, KDS, KOT, course firing, expo · **Billing:** checks, splits, VAT invoice, credit notes · **Payments:** cash, external card terminal, manual MFS, refunds/voids · **Cash & shifts:** shifts, X/Z, day close · **Channels:** POS (dine-in, takeaway, phone), Waiter, QR (menu + order; pay via staff) · **Offline:** device outbox + Branch Edge Agent · **Audit**, core reports, in-app notifications, basic customer profile |
| **R2 — Quick service & online** | Prepaid & remote channels | QSR, cafés, takeaway, cloud kitchens | Kiosk · online storefront (pickup, then delivery) · integrated gateways (SSLCommerz, bKash, Nagad) · QR online payment · order-ready display · customer OTP accounts · SMS · combos · coupons · scheduled orders · tips · simple stock · attendance · multi-branch reports · custom domains · tenant-owner MFA (platform-staff MFA is R1) · tenant data export · platform ops dashboard |
| **R3 — Operations depth** | Back-of-house and growth | Established restaurants, small chains | Recipe inventory & procurement · reservations & waitlist · loyalty · complaints · delivery dispatch & riders · aggregator integration · accounting export · promotions engine · central chain menus · multi-brand branches · gift cards · integrated card terminal |
| **R4 — Enterprise & specialised** | Chains, franchises, niche models | Franchises, hotels | Branch groups/regions · membership tiers · marketing campaigns · hotel PMS · public API/webhooks · batch/expiry · production · label printers/scales · curbside, room service |

Exact FR assignment per release: the `Rel` column of the [catalog](../04-requirements/README.md).

### Why this MVP cut
1. **Casual dining is the hardest shared case.** Dining sessions spanning QR, waiter and POS, station routing, courses and split bills all appear in R1. If the core handles casual dining, QSR (R2) is a simpler subset: prepaid, token-based, no sessions.
2. **Offline in R1** is required by D3. The offline model (client IDs, idempotency, outbox, edge agent) affects the order engine's design, so it can't be bolted on later ([ADR-007](../11-adr/ADR-007-offline-edge-agent.md), [ADR-008](../11-adr/ADR-008-uuidv7-idempotency.md)).
3. **Integrated online payments move to R2.** R1 table service can collect via cash, an external card terminal, or MFS with a manually recorded reference. This keeps gateway certification off the pilot's critical path [Assumption R-002].
4. **Inventory comes in R3.** Recipe-based stock adds no value for the pilot until sales data is reliable. Order lines record what inventory will need later (void-after-fire flags waste).

## 3. R1 pilot assumptions — resolved at stage 3 (CR-001, 2026-12-21)

The assumptions are now decisions. Those that need external confirmation carry a go-live gate (G-TAX, G-SITE; see [delivery-lifecycle](../12-project-management/delivery-lifecycle.md)).

| # | Decision | Tracked as |
|---|---|---|
| A1 | Design and capacity use the **reference pilot profile** below until pilot discovery replaces it | [Confirmed Q-002 · G-SITE] (cluster Q-103), R-506 |
| A2 | **Site prerequisite:** router, switch, staff access point, edge agent, ≥ 1 POS and the KOT printers on UPS for ≥ 60 min; a mobile-data backup router is recommended. Edge agent on a dedicated fanless mini-PC (Ubuntu Server LTS) supplied and managed by us; one flat staff subnet with client isolation off; separate isolated guest Wi-Fi | [Confirmed Q-003 · G-SITE], R-001 |
| A3 | Printers: 80 mm thermal, ESC/POS, **Ethernet (LAN)**, supporting `GS v 0` raster; all Bangla printed as raster images by the edge agent; cash drawer via the receipt printer. USB printers only when attached to the agent host | [Confirmed Q-004 · G-SITE] (cluster Q-312) |
| A4 | Supported R1 hardware (current Chrome/Edge only): POS = Windows 10/11 15.6" touch all-in-one; waiter = Android 12+ phones (6"+); KDS = 10–13" Android 12+ tablet or a 15–22" display with an Android box, in Chrome kiosk mode. Android POS units with built-in printers are **not** supported in R1 | [Confirmed Q-005 · G-SITE] (cluster Q-180) |
| A5 | Card payments in R1 run on the bank's standalone terminal; the POS records card type, last 4 digits and approval code, reconciled against the terminal settlement slip at shift close | [Confirmed Q-006] |
| A6 | Tax profile "Restaurant (standard)" = VAT 5%, VAT-exclusive menu prices with a notice, superset Mushak 6.3 template, per-register invoice series (no provisional receipts) | [Confirmed Q-007 · G-TAX] (with Q-113…Q-116) |
| A7 | R1 ships a disabled EFD/SDC adapter interface; integration in R2. If the pilot already has an NBR EFD, it runs in parallel (dual entry) | [Confirmed Q-008 · G-TAX], R-503 |

### Reference pilot profile and selection criteria [Confirmed Q-103]

| Attribute | Value |
|---|---|
| Branches | 1 (a second branch optional) |
| Tables / stations | 25 tables; hot kitchen, beverage, expo |
| Menu / staff | ~150 items with modifiers; 20 staff |
| Devices | 2 POS registers, 4 waiter devices, 2 KDS, 3 printers (1 receipt, 2 KOT) |
| Payment mix / peak | ~60% cash, 25% MFS, 15% card; ~120 orders/hour (headroom NFR-SCAL-002: 60 orders/min) |
| **Selection criteria** | **Not on a highway** (EFD/SDC mandate, Q-008); **not a 3★+ hotel restaurant and no liquor bar** (15% VAT profile, Q-007) |

Pilot discovery in weeks 1–2 after baseline approval validates this profile and records baselines (Q-109). OSC-01..12 are the R1 UAT exit criteria (Q-110, [operational-workflows](../03-business-domain/operational-workflows.md)).

## 4. Out of scope {#out-of-scope}

| Item | Reason | Alternative |
|---|---|---|
| Full accounting (ledger, P&L, payables) | Not our core; high compliance load | Export/integration (FR-INT-010) |
| HR & payroll (salary, leave, recruitment) | Not restaurant-ordering scope (the reference project's HRM modules are **not** reused) | Staff profiles, attendance, scheduling only (FR-IAM-013, FR-EMP-*) |
| Full expense management (demo M46) | Overlaps accounting | Paid-outs in shifts (FR-CSH-003) |
| Helpdesk ticketing (demo M84) | Commodity tooling | External helpdesk; we build only support *access* (FR-PLT-011) |
| Native mobile apps (iOS/Android store apps) | PWA covers R1–R2 needs | Re-evaluate in R3 ([Q-009](../12-project-management/open-questions.md)) |
| Storing card data / acting as a payment processor | PCI scope | Hosted gateway pages and external terminals |
| Own delivery-rider marketplace | Different business | Restaurant-managed riders (R3) or partner hand-off |
| Client-specific code forks | Violates P2 | Configuration, templates, approved extension points |
| Countries other than Bangladesh in R1–R2 | D1 | Generic currency/tax/i18n abstractions keep it possible |

## 5. Constraints

| Constraint | Source |
|---|---|
| UI must follow components-reference visual style and component anatomy only | [Confirmed] user instruction · [design-system](../09-ui-ux/design-system.md) |
| Backend NestJS + PostgreSQL | [Confirmed] D2 |
| Offline operation for POS/waiter/KDS | [Confirmed] D3 |
| Bangladesh VAT, invoice, data and payment rules apply | [Confirmed] D1 · details [Verify] |
| No implementation before baseline approval | [Confirmed] guidelines §28 + lifecycle |
| Next.js 16 has breaking changes vs common knowledge | components-reference `AGENTS.md` · [Verify] in Phase 2 |

## 6. Scope change

Any change to this scope after baseline approval follows [change-control](../12-project-management/change-control.md). Moving an FR between releases, or adding or withdrawing one, is a change request.

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C04 platform-staff MFA in R1 | CR-003 / APR-007 |
| v1.3 | 2026-12-21 | CR-C51 owner and org-admin MFA in R1 | CR-007 / APR-009 |
