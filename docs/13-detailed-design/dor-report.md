# Definition-of-Ready Report (generated)

> Status: Approved v1.0 (Wave C, APR-009) · Lifecycle stage: 2 — Document (Phase 2) · **Generated** by `tools/doc-qa/dor-check.mjs` — do not edit by hand · Related: [dor-dod §1.1](../12-project-management/dor-dod.md#11-feature-level-one-fr-or-a-cohesive-fr-group), [design-baseline](design-baseline.md), [WBS §2](../12-project-management/wbs-and-mvp-backlog.md#2-r1-epics-and-features), [traceability-matrix](../12-project-management/traceability-matrix.md)

R1 features: 36 · ready: 36 · not ready: 0 · R1 FRs planned: 217 · DoR exceptions listed: 4.

Each WBS §2 feature is checked FR by FR against the feature-level Definition of Ready. ✓ = every R1 FR of the feature meets the criterion, ✗ = at least one does not, E = met through a listed [DoR exception](design-baseline.md#dor-exceptions). How each criterion is checked:

| Criterion | Evidence used |
|---|---|
| R1 goal / catalog | FR in the requirements catalog with release and priority |
| R2 testable ACs | At least one acceptance criterion |
| R3 rules and permissions | A business rule in the FR, or an API operation for the FR with `x-permission` |
| R4 dependencies | WBS *Depends on* cell, FR *Depends on* line |
| R5 workflows / states / ECs | Traceability workflow or edge-case link, named in state-machines, or on a wireframed screen of a D-06 [screen flow](ux/screen-flows.md) |
| R6 data and contracts | Table, operation, event or sync-protocol section in [design coverage](design-coverage.md) (or a coverage exception) |
| R7 UI designs | Every R1 screen that lists the FR has a wireframe naming it (back-end-only FRs pass) |
| R8 security | FR in a [threat-model](threat-model/README.md) flow's scope |
| R9 NFRs | Every R1 NFR has a target and a test case (global) |
| R10 test cases | Every AC and linked R1 edge case has a test case |
| R11 open questions | No open question that blocks R1 names the FR |
| R12 estimate | WBS size present; *Suggested* is derived from contract counts |
| R13 traceability | Row in the traceability matrix |

**Suggested size** = operations × 1 + tables × 1.5 + events × 0.5 + sync-protocol sections × 3 + wireframed screens × 2 + test cases × 0.5, summed over the feature's R1 FRs (S < 20 ≤ M < 50 ≤ L < 110 ≤ XL). It is a relative measure for re-estimation (WBS R-405), not a time estimate.

| Epic | Feature | R1 IDs | R1 | R2 | R3 | R4 | R5 | R6 | R7 | R8 | R9 | R10 | R11 | R12 | R13 | Points | WBS size | Suggested | Ready |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| E0 Engineering foundation | Monorepo, CI/CD, environments, observability, error/logging standards | 3 | — | — | — | — | — | — | — | — | — | ✓ | — | — | — | — | L | L | Yes |
| E0 Engineering foundation | Design system package (admin + touch density) | 2 | — | — | — | — | — | — | — | — | — | ✓ | — | — | — | — | M | M | Yes |
| E1 Tenancy & platform | Tenants, plans, subscriptions, entitlements, limits, expiry | 7 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 127 | XL | XL | Yes |
| E1 Tenancy & platform | Support access & onboarding template | 2 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 43 | M | M | Yes |
| E1 Tenancy & platform | Training/sandbox mode & go-live checklist | 1 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 30 | M | M | Yes |
| E2 Identity & access | Web auth (with owner and org-admin MFA, CR-007), device PIN, roles/permissions, scoping, server enforcement | 10 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 200 | XL | XL | Yes |
| E2 Identity & access | Manager override | 1 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 17 | S | S | Yes |
| E2 Identity & access | Guest customer identity | 1 | ✓ | ✓ | ✓ | ✓ | E | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 3 | S | S | Yes |
| E3 Configuration | Hierarchical settings, locks, effective view, enablement, dependencies, safe drain | 9 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 108 | L | L | Yes |
| E3 Configuration | Templates, theming, localization, document templates | 4 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 37 | M | M | Yes |
| E4 Organization & devices | Brands, branches, floors, tables, stations, printers | 7 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 108 | L | L | Yes |
| E4 Organization & devices | Device registration, profiles, heartbeat, revoke | 3 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 58 | L | L | Yes |
| E5 Audit | Append-only audit, viewer, reasons, retention, support visibility | 5 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 80 | L | L | Yes |
| E6 Catalog | Menus, categories, products, variants, modifiers, allergens, availability, courses | 8 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 143 | XL | XL | Yes |
| E6 Catalog | Publish/versioning & sold-out | 2 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 42 | M | M | Yes |
| E7 Pricing & tax | Shared calculator (`packages/domain`), price lists, VAT, charges, discounts, rounding, snapshots, price-change policy | 10 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 173 | XL | XL | Yes |
| E8 Order engine | Intake, idempotency, validation, lifecycle, acceptance | 5 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 71 | XL | L | Yes |
| E8 Order engine | Rounds, hold/fire, edits, voids, cancel, notes | 6 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 64 | L | L | Yes |
| E8 Order engine | Seats, transfer, merge/split | 3 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 29 | M | M | Yes |
| E8 Order engine | Timeline, numbering, business day, concurrency, search, attribution, fulfillment, rollups, phone | 9 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 78 | L | L | Yes |
| E8 Order engine | Remake / comp at zero price with approval | 1 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 12 | S | S | Yes |
| E9 Dining & table service | Floor view, sessions, transfer/combine, waiter assignment, close, service requests | 9 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 119 | XL | XL | Yes |
| E10 Kitchen | Routing, KDS, bump/recall, modifications, KOT, course firing, expo, aging, dedupe, ready notifications | 11 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 149 | XL | XL | Yes |
| E11 Billing | Checks, splits, combine, pre-bill, VAT invoice, immutability/credit notes, BIN, reprint audit, bill request, balances | 10 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 168 | XL | XL | Yes |
| E11 Billing | Fiscal device (EFD/SDC) adapter interface, disabled ([Confirmed Q-008 · G-TAX]) | — | — | — | — | — | — | — | — | — | — | ✓ | — | — | — | — | S | S | Yes |
| E12 Payments | Methods, cash, card (external), multi/partial, MFS manual, idempotency, refunds, voids | 9 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 140 | XL | XL | Yes |
| E13 Cash & shifts | Registers, shifts, paid-in/out, no-sale, close & variance, handover, X/Z, day close | 8 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 118 | XL | XL | Yes |
| E14 Takeaway | Common engine, tokens, pickup time, packaging, collection, payment policy | 6 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 65 | L | L | Yes |
| E15 POS app | Order entry, order types, park/recall, tables, discounts, checkout, printing, customer attach, shortcuts, sold-out, cash controls, refunds, PIN | 13 | ✓ | ✓ | E | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 105 | XL | L | Yes |
| E16 Waiter app | Sections, sessions, ordering, courses, notifications, QR approval, served, transfer, bill, payment, PWA | 11 | ✓ | ✓ | E | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 75 | L | L | Yes |
| E17 QR ordering | QR codes, menu, modes, session tokens, shared table, cart, submit, tracking, requests, bill, abuse limits, performance | 14 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 142 | XL | XL | Yes |
| E18 Offline & edge agent | Local store, mode indicator, outbox, LAN relay, spooler, number ranges, guardrails, replay, conflicts, delta sync, dashboard, agent install/update | 15 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 314 | XL | XL | Yes |
| E19 Hardware | ESC/POS printing, drawer kick, barcode scanner | 3 | ✓ | ✓ | E | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 31 | M | M | Yes |
| E20 Customers | Profile, history, consent & deletion | 3 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 43 | M | M | Yes |
| E21 Reports & notifications | Sales, channels, products, payments, discounts/voids/refunds, VAT, shifts, dashboard, export, metric definitions; staff in-app notifications | 11 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 112 | XL | XL | Yes |
| E22 Hardening & pilot readiness | Performance tuning, security review fixes, DAST, restore drill, hardware lab certification, UAT, training material, runbooks | — | — | — | — | — | — | — | — | — | — | ✓ | — | — | — | — | L | L | Yes |

## Findings

None: every R1 feature meets the Definition of Ready.

## R1 FRs not planned in a WBS feature

None.
