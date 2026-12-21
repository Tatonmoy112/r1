# Work Breakdown Structure & MVP (R1) Backlog

> Status: Baseline v1.3 · Lifecycle stage: 2 — Document · Related: [roadmap-and-releases](roadmap-and-releases.md), [requirements catalog](../04-requirements/README.md), [bounded-contexts](../06-domain-model/bounded-contexts.md), [dor-dod](dor-dod.md), [delivery-lifecycle](delivery-lifecycle.md)

The WBS goes **epic → feature → FR IDs**. Complexity uses T-shirt sizes:
- **S** ≈ ≤ 1 dev-week
- **M** ≈ 1–3 dev-weeks
- **L** ≈ 3–6 dev-weeks
- **XL** ≈ > 6 dev-weeks

Sizes are relative estimates, **re-estimated in Phase 2 (D-12)** from the design contents: operations, tables, events, sync-protocol sections, wireframed screens and test cases per feature ([dor-report](../13-detailed-design/dor-report.md), [design-baseline §3](../13-detailed-design/design-baseline.md#3-wbs-re-estimate)). E8 intake and E15 POS keep XL by judgment. The first sprints of Phase 3 calibrate the sizes against measured velocity. Every feature runs the full 10-stage lifecycle ([delivery-lifecycle](delivery-lifecycle.md)).

## 1. Phase 2 — Detailed design WBS

| ID | Work package | Output | Depends on | Size |
|---|---|---|---|---|
| D-01 | Resolve blocking open questions (tax, fiscal device, payment timing, hardware) — ✅ **done 2026-12-21** (CR-001); pilot discovery (Q-109) and go-live gates G-TAX/G-LEGAL/G-SITE/G-ACCT follow; the [pilot discovery kit](../13-detailed-design/pilot-discovery-kit/README.md) is ready (Wave C) | Answers recorded in [open-questions](open-questions.md); discovery report; CRs if discovery changes the reference pilot profile | APR-002 | M |
| D-02 | Physical data model per bounded context — ✅ **Done (APR-007)** ([data-model](../13-detailed-design/data-model/README.md)) | Logical/physical ERD, data dictionary, RLS policies, index plan, retention rules | D-01, [conceptual-erd](../06-domain-model/conceptual-erd.md) | L |
| D-03 | API contracts — ✅ **Done (APR-007)** ([api-guide](../13-detailed-design/api/api-guide.md)) | OpenAPI for R1 commands/queries; error model; idempotency headers; pagination standard | D-02 | L |
| D-04 | Domain event catalog — ✅ **Done (APR-007)** ([event-catalog](../13-detailed-design/events/event-catalog.md)) | Event schemas and versioning for outbox/realtime | D-02 | M |
| D-05 | Offline sync protocol spec — ✅ **Done (APR-007)** ([offline-sync-protocol](../13-detailed-design/sync/offline-sync-protocol.md)) | Command envelope, replay, dedupe, conflict rules, number ranges, edge-agent API | D-03, D-04, [offline-and-sync](../07-architecture/offline-and-sync.md) | L |
| D-06 | UX: screen flows, wireframes, clickable prototypes — ✅ **Done (APR-008)** ([ux](../13-detailed-design/ux/README.md), [prototypes](../13-detailed-design/prototypes/index.html)) | Admin, ops (POS/waiter/KDS/expo), storefront (QR) | [app-and-screen-inventory](../09-ui-ux/app-and-screen-inventory.md) | L |
| D-07 | Design system package spec — ✅ **Done (APR-008)** ([design-system-package](../13-detailed-design/design-system-package.md)) | Tokens, admin and touch density, Bengali font, component list | [design-system](../09-ui-ux/design-system.md) | M |
| D-08 | R1 test cases — ✅ **Done (APR-008)** ([test-cases](../13-detailed-design/test-cases/README.md)) | `TC-…` for all R1 P0/P1 FRs and linked ECs | D-02..D-06 | L |
| D-09 | Infrastructure & CI/CD design — ✅ **Done (APR-009)** ([infra](../13-detailed-design/infra/README.md)) | Environments, pipelines, secrets, observability, backup/restore plan | [deployment-and-infrastructure](../07-architecture/deployment-and-infrastructure.md) | M |
| D-10 | Hardware shortlist & lab — ✅ **Done (APR-009)** ([hardware-lab](../13-detailed-design/hardware-lab.md)) | Lab bill of materials for the R1 hardware matrix ([Confirmed Q-180], [Confirmed Q-312], [Confirmed Q-353]): Windows touch AIO POS, Android 12+ phones/tablets, two 80 mm LAN ESC/POS printer models, edge agent mini-PC, UPS, test router | D-01 | S |
| D-11 | Threat model refresh — ✅ **Done (APR-009)** ([threat-model](../13-detailed-design/threat-model/README.md)) | STRIDE per R1 flow; security test plan | D-03, [security-architecture](../07-architecture/security-architecture.md) | M |
| D-12 | Design baseline review & approval — ✅ **Done (APR-009)** ([design-baseline](../13-detailed-design/design-baseline.md), [dor-report](../13-detailed-design/dor-report.md)) | APR entry; R1 features meet DoR | D-01..D-11 | S |

## 2. R1 epics and features

Epics are listed in **dependency order**. An epic can start only when the epics it depends on have at least their core features verified.

| Epic | Feature | FR IDs | Size | Depends on |
|---|---|---|---|---|
| **E0 Engineering foundation** | Monorepo, CI/CD, environments, observability, error/logging standards | (NFR-OBS-001, NFR-MAINT-002, NFR-UPG-001) | L | D-09 |
| | Design system package (admin + touch density) | (NFR-A11Y-001, NFR-L10N-001) | M | D-07 |
| **E1 Tenancy & platform** | Tenants, plans, subscriptions, entitlements, limits, expiry | FR-PLT-001..007 | XL | E0 |
| | Support access & onboarding template | FR-PLT-011, 012 | M | E1, E3 |
| | Training/sandbox mode & go-live checklist | FR-PLT-016 | M | E1, E3, E11 |
| **E2 Identity & access** | Web auth (with owner and org-admin MFA, CR-007), device PIN, roles/permissions, scoping, server enforcement | FR-IAM-001..005, 007, 008, 009, 012, 013 | XL | E1 |
| | Manager override | FR-IAM-006 | S | E2 |
| | Guest customer identity | FR-IAM-011 | S | E2 |
| **E3 Configuration** | Hierarchical settings, locks, effective view, enablement, dependencies, safe drain | FR-CFG-001..008, 014 | L | E1 |
| | Templates, theming, localization, document templates | FR-CFG-009..011, 013 | M | E3 |
| **E4 Organization & devices** | Brands, branches, floors, tables, stations, printers | FR-ORG-001..006, 010 | L | E3 |
| | Device registration, profiles, heartbeat, revoke | FR-ORG-007..009 | L | E4, E2 |
| **E5 Audit** | Append-only audit, viewer, reasons, retention, support visibility | FR-AUD-001..003, 005, 006 | L | E2 |
| **E6 Catalog** | Menus, categories, products, variants, modifiers, allergens, availability, courses | FR-CAT-001..005, 008, 009, 016 | XL | E4 |
| | Publish/versioning & sold-out | FR-CAT-010, 012 | M | E6 |
| **E7 Pricing & tax** | Shared calculator (`packages/domain`), price lists, VAT, charges, discounts, rounding, snapshots, price-change policy | FR-PRC-001, 003..006, 008, 011..014 | XL | E6, D-01 (tax answers) |
| **E8 Order engine** | Intake, idempotency, validation, lifecycle, acceptance | FR-ORD-001..005 | XL | E7 |
| | Rounds, hold/fire, edits, voids, cancel, notes | FR-ORD-006..011 | L | E8 |
| | Seats, transfer, merge/split | FR-ORD-012..014 | M | E8 |
| | Timeline, numbering, business day, concurrency, search, attribution, fulfillment, rollups, phone | FR-ORD-015..017, 019..024 | L | E8 |
| | Remake / comp at zero price with approval | FR-ORD-026 | S | E8, E2 |
| **E9 Dining & table service** | Floor view, sessions, transfer/combine, waiter assignment, close, service requests | FR-DIN-001..009 | XL | E8, E4 |
| **E10 Kitchen** | Routing, KDS, bump/recall, modifications, KOT, course firing, expo, aging, dedupe, ready notifications | FR-KIT-001..007, 009..012 | XL | E8 |
| **E11 Billing** | Checks, splits, combine, pre-bill, VAT invoice, immutability/credit notes, BIN, reprint audit, bill request, balances | FR-BIL-001..006, 008..010, 012 | XL | E8, E7, D-01 |
| | Fiscal device (EFD/SDC) adapter interface, disabled ([Confirmed Q-008 · G-TAX]) | FR-BIL-011 | S | E11 |
| **E12 Payments** | Methods, cash, card (external), multi/partial, MFS manual, idempotency, refunds, voids | FR-PAY-001..005, 007, 008, 010, 011 | XL | E11 |
| **E13 Cash & shifts** | Registers, shifts, paid-in/out, no-sale, close & variance, handover, X/Z, day close | FR-CSH-001..008 | XL | E12 |
| **E14 Takeaway** | Common engine, tokens, pickup time, packaging, collection, payment policy | FR-TKW-001..004, 006, 008 | L | E8, E12 |
| **E15 POS app** | Order entry, order types, park/recall, tables, discounts, checkout, printing, customer attach, shortcuts, sold-out, cash controls, refunds, PIN | FR-POS-001..009, 011..013, 015 | XL | E8–E14 |
| **E16 Waiter app** | Sections, sessions, ordering, courses, notifications, QR approval, served, transfer, bill, payment, PWA | FR-WTR-001..010, 012 | L | E9, E10, E11 |
| **E17 QR ordering** | QR codes, menu, modes, session tokens, shared table, cart, submit, tracking, requests, bill, abuse limits, performance | FR-QR-001..011, 014, 016, 017 | XL | E9, E8 |
| **E18 Offline & edge agent** | Local store, mode indicator, outbox, LAN relay, spooler, number ranges, guardrails, replay, conflicts, delta sync, dashboard, agent install/update | FR-SYN-001..012; FR-POS-010; FR-WTR-011; FR-KIT-015 | XL | E8–E16, D-05 |
| **E19 Hardware** | ESC/POS printing, drawer kick, barcode scanner | FR-INT-001..003 | M | E18 (spooler), D-10 |
| **E20 Customers** | Profile, history, consent & deletion | FR-CUS-001, 002, 008 | M | E8 |
| **E21 Reports & notifications** | Sales, channels, products, payments, discounts/voids/refunds, VAT, shifts, dashboard, export, metric definitions; staff in-app notifications | FR-RPT-001..007, 011, 013, 014; FR-NTF-001 | XL | E8–E13 |
| **E22 Hardening & pilot readiness** | Performance tuning, security review fixes, DAST, restore drill, hardware lab certification, UAT, training material, runbooks | (NFR-*) | L | All |

FR-BIL-011 is sized S because R1 ships only the disabled adapter interface ([Confirmed Q-008 · G-TAX]); device integration is planned for R2 (if the pilot already runs an NBR-issued EFD it is used in parallel, R-503).

## 3. Critical path

```mermaid
flowchart LR
  D["Phase 2 design (D-01..D-12)"] --> E0 --> E1 --> E2 --> E3 --> E4 --> E6 --> E7 --> E8
  E8 --> E9 & E10 & E11
  E11 --> E12 --> E13
  E9 & E10 & E13 --> E15
  E15 --> E18
  E16 --> E18
  E17 --> E22
  E18 --> E22["E22 Hardening & UAT"]
```

The critical path is: **design → foundation (E0–E4) → catalog/pricing (E6–E7) → order engine (E8) → billing/payments/cash (E11–E13) → POS (E15) → offline/edge agent (E18) → hardening & UAT (E22)**.

The main schedule risks are:
- the order engine (XL)
- the offline/edge agent (XL), which depends on stable engine commands
- Bangladesh tax/fiscal answers (D-01), which gate E7 and E11

**Parallel streams once E8 is stable:**
- E9/E16/E17 dining and channel apps
- E10 kitchen
- E20/E21 reports
- E19 hardware (alongside E18)

## 4. R1 P0 backlog

Ordered by dependency. The catalog is the source of truth for priority (P0).

| # | Epic | P0 FR IDs |
|---|---|---|
| 1 | E1 Tenancy | FR-PLT-001, 002, 003, 004, 005, 006, 007, 011 |
| 2 | E2 IAM | FR-IAM-001, 002, 003, 004, 005, 006, 007, 008, 009, 011, 012, 013 |
| 3 | E3 Configuration | FR-CFG-001, 002, 004, 005, 006, 008, 009, 013, 014 |
| 4 | E4 Organization | FR-ORG-001, 002, 003, 004, 005, 006, 007, 008, 009, 010 |
| 5 | E5 Audit | FR-AUD-001, 002, 003, 005, 006 |
| 6 | E6 Catalog | FR-CAT-001, 002, 003, 004, 005, 008, 009, 010, 012 |
| 7 | E7 Pricing | FR-PRC-001, 003, 004, 005, 008, 011, 012, 013, 014 |
| 8 | E8 Orders | FR-ORD-001, 002, 003, 004, 005, 006, 007, 008, 009, 010, 011, 015, 016, 017, 019, 020, 021, 022, 023 |
| 9 | E9 Dining | FR-DIN-001, 002, 003, 004, 007, 008 |
| 10 | E10 Kitchen | FR-KIT-001, 002, 003, 004, 005, 006, 007, 011, 012, 015 |
| 11 | E11 Billing | FR-BIL-001, 002, 004, 005, 006, 009, 010, 012 (+ FR-BIL-011 if legally required) |
| 12 | E12 Payments | FR-PAY-001, 002, 003, 004, 005, 007, 008, 010, 011 |
| 13 | E13 Cash | FR-CSH-001, 002, 003, 004, 005, 006, 007, 008 |
| 14 | E14 Takeaway | FR-TKW-001, 002, 006, 008 |
| 15 | E15 POS | FR-POS-001, 002, 003, 004, 005, 006, 007, 009, 010, 012, 013, 015 |
| 16 | E16 Waiter | FR-WTR-001, 002, 003, 004, 005, 006, 009, 011, 012 |
| 17 | E17 QR | FR-QR-001, 002, 003, 004, 005, 006, 007, 008, 009, 010, 011, 014, 016 |
| 18 | E18 Offline | FR-SYN-001, 002, 003, 004, 005, 006, 007, 008, 009, 010, 012 |
| 19 | E19 Hardware | FR-INT-001, 002 |
| 20 | E20 Customers | FR-CUS-008 |
| 21 | E21 Reports & notifications | FR-RPT-001, 002, 003, 004, 005, 006, 007, 013, 014; FR-NTF-001 |

**R1 P1 items** follow their P0 epic when capacity allows. Any P1 slipping out of R1 needs product-owner approval ([change-control](change-control.md)):
- FR-PLT-012
- FR-CFG-003, 007, 010, 011
- FR-CAT-016
- FR-PRC-006
- FR-ORD-012, 013, 014, 024
- FR-DIN-005, 006, 009
- FR-KIT-009, 010
- FR-BIL-003, 008
- FR-TKW-003, 004
- FR-POS-008, 011
- FR-WTR-007, 008, 010
- FR-SYN-011
- FR-CUS-001, 002
- FR-RPT-011

**R1 P2:** FR-INT-003.

## Change history

| Version | Date | Change | Ref |
|---|---|---|---|
| v1.3 | 2026-12-21 | CR-C51 FR-IAM-009 (owner and org-admin MFA) planned in E2 web auth and the R1 P0 backlog | CR-007 / APR-009 |
