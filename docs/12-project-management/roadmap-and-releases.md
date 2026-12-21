# Roadmap & Releases

> Status: Baseline v1.3 · Lifecycle stage: 2 — Document · Related: [scope-and-mvp](../01-overview/scope-and-mvp.md), [requirements catalog](../04-requirements/README.md), [wbs-and-mvp-backlog](wbs-and-mvp-backlog.md), [delivery-lifecycle](delivery-lifecycle.md), [risk-register](risk-register.md)

## 1. Principles

- **Foundation before features.** Tenancy, identity, configuration and the shared business core (catalog, pricing, order engine, billing) come before any channel UI. Channels are thin interfaces over the core. **[Proposed]**
- **One end-to-end workflow before breadth.** R1 makes one casual-dining visit work completely, including offline, with real money, before adding more channels (D4). **[Confirmed D4]**
- **All six channels stay in the product vision.** The release order only sequences them. **[Confirmed]**
- **Every phase and release runs the 10-stage lifecycle** with its gates ([delivery-lifecycle](delivery-lifecycle.md)).

## 2. Phase sequence

| # | Phase | Lifecycle focus | Main outputs | Exit criteria |
|---|---|---|---|---|
| 1 | **Discovery & architecture baseline** ✅ | Plan, Document, Approve | `docs/` baseline (this folder) | APR-002 approved → Baseline v1.0 (2026-12-21) |
| 2 | **Detailed design** ✅ *(APR-007, APR-008, APR-009)* | Plan → Approve per design area | **Pilot discovery in weeks 1–2** ([Confirmed Q-109]: 2-day on-site visit, interviews, peak observation, OSC baselines, site survey for G-SITE; tax advisor and legal counsel booked for G-TAX/G-LEGAL); Physical data model + ERD and data dictionary; OpenAPI contracts and event schemas; wireframes and clickable prototypes for admin/ops/storefront; test cases for R1 FRs; hardware shortlist; Bangladesh tax/fiscal verification (Q items); environment and CI design | Design baseline approved; R1 features meet DoR |
| 3 | **Foundation build** ← *next* | Execute → Verify per feature | Monorepo, CI/CD, environments, observability; tenancy + RLS; IAM; configuration and entitlements; organization and devices; audit; design system package | Foundation verified on staging; tenant isolation and authz suites green |
| 4 | **R1 pilot build** | Execute → Verify per feature | Catalog, pricing/tax, order engine, dining sessions, kitchen, billing, payments, cash/shifts, POS, waiter, QR, KDS/KOT, edge agent + offline, reports | R1 feature set verified; release regression, performance and security green |
| 5 | **Pilot UAT & rollout** | Verify, Deploy, Maintain | UAT with the casual-dining client; hardware installation; staff training; controlled go-live; hypercare | UAT sign-off; pilot running stable for an agreed period **[Open Q-406]** |
| 6 | **R2** | Full lifecycle | Kiosk, online ordering, ready display, customer accounts, gateway payments, SMS | R2 verified and deployed |
| 7 | **R3** | Full lifecycle | Inventory/recipes/procurement, loyalty, advanced reports, delivery management, aggregators, accounting export | R3 verified and deployed |
| 8 | **R4** | Full lifecycle | Franchise/multi-brand depth, hotel PMS, marketing automation, public API | R4 verified and deployed |

## 3. Release contents

FR IDs are from the [requirements catalog](../04-requirements/README.md); the catalog is the source of truth for each item's release.

### R1 — Casual-dining pilot
**Theme:** one restaurant visit, end to end, on every staff channel and the QR channel, resilient to internet loss, with correct money and VAT.

| Area | Included |
|---|---|
| Platform & foundation | FR-PLT-001..007, 011, 012, 016; FR-ORG-001..010; FR-IAM-001..009, 011..013; FR-CFG-001..011, 013, 014; FR-AUD-001..003, 005, 006 |
| Catalog & pricing | FR-CAT-001..005, 008..010, 012, 016; FR-PRC-001, 003..006, 008, 011..014 |
| Ordering & dining | FR-ORD-001..017, 019..024, 026; FR-DIN-001..009 |
| Kitchen & takeaway | FR-KIT-001..007, 009..012, 015; FR-TKW-001..004, 006, 008 |
| Billing, payments, cash | FR-BIL-001..006, 008..012 (FR-BIL-011 = EFD/SDC adapter interface only, P1); FR-PAY-001..005, 007, 008, 010, 011; FR-CSH-001..008 |
| Channels | FR-POS-001..013, 015; FR-WTR-001..012; FR-QR-001..011, 014, 016, 017 |
| Offline & hardware | FR-SYN-001..012; FR-INT-001..003 |
| Customers, reports, notifications | FR-CUS-001, 002, 008; FR-RPT-001..007, 011, 013, 014; FR-NTF-001 |

**Explicitly not in R1:** kiosk, online storefront, integrated gateway payments (QR online pay), SMS, combos, coupons, delivery, inventory, loyalty.

### R2 — Quick service & online
**Theme:** prepaid, customer-driven ordering.
- FR-KSK-*
- FR-ONL-*
- FR-QR-012, 013, 015
- FR-PAY-006, 009, 012, 013, 017
- FR-KIT-008, 013, 014, 017
- FR-TKW-005, 007
- FR-DLV-001
- FR-CAT-007, 011, 013, 014, 018
- FR-PRC-007, 010
- FR-ORD-018
- FR-DIN-012
- FR-CFG-012
- FR-IAM-010 (FR-IAM-009 moved to R1 by CR-007; SMS fallback for MFA stays R2)
- FR-EMP-001, 002, 004
- FR-INT-004..007, 013, 015
- FR-NTF-002..004, 006
- FR-BIL-007
- FR-CSH-009, 010
- FR-RPT-008..010, 012
- FR-PLT-008..010, 013
- FR-ORG-013
- FR-SYN-013
- FR-AUD-004
- FR-INV-005
- FR-CUS-005

### R3 — Operations depth
**Theme:** cost control and growth.
- FR-INV-001..004, 006..014
- FR-CUS-003, 006
- FR-DLV-002..006
- FR-DIN-010, 011
- FR-PRC-002, 009, 015
- FR-PAY-014..016
- FR-INT-008..010
- FR-CAT-006, 015, 017
- FR-ORD-025
- FR-KIT-016
- FR-RPT-015, 016
- FR-EMP-003, 005
- FR-NTF-005
- FR-ORG-011
- FR-POS-014
- FR-PLT-014, 015

### R4 — Enterprise & specialised
**Theme:** chains, franchises and ecosystem.
- FR-ORG-012
- FR-CUS-004, 007
- FR-INV-015, 016
- FR-INT-011, 012, 014
- curbside and room-service fulfillment types

## 4. Milestones

| ID | Milestone | Evidence |
|---|---|---|
| MS-1 | Discovery baseline approved ✅ 2026-12-21 | APR-002 in [approval-log](approval-log.md) |
| MS-1a | Pilot discovery done; reference pilot profile replaced by measured profile | Discovery report; CR if the profile changes (R-506) |
| MS-2 | Detailed design baseline approved — ✅ **Approved (APR-009)**; tag `design-baseline-v1.0` after the merge to `main` ([design-baseline](../13-detailed-design/design-baseline.md); [DoR report](../13-detailed-design/dor-report.md): 36/36 R1 features ready) | APR entry; R1 features meet DoR |
| MS-3 | Foundation verified (tenancy, IAM, config, devices, audit) | Stage 8 record; isolation + authz suites green |
| MS-4 | Core engine verified (catalog → order → kitchen → bill → payment → shift close) on POS | Stage 8 record; workflow [03](../05-workflows/03-pos-dine-in-and-takeaway.md) passes E2E |
| MS-5 | Full R1 channel set + offline verified | Workflows [12](../05-workflows/12-table-05-cross-channel-scenario.md) and [09](../05-workflows/09-offline-and-resync.md) pass E2E/offline suites |
| MS-6 | R1 release candidate verified | Regression, performance, security, hardware lab green |
| MS-7 | Pilot UAT signed off against OSC-01..12 ([Confirmed Q-110]) | UAT sign-off in approval log; G-ACCT (APR-006) signed |
| MS-7a | Go-live gates signed | APR-003 (G-TAX), APR-004 (G-LEGAL), APR-005 (G-SITE) in the approval log |
| MS-8 | Pilot go-live and hypercare complete | Stability period met; incident log reviewed |

## 5. Indicative timeline

> **[Assumption R-403]** These durations are planning placeholders, **not commitments**. They assume a team of about 1 tech lead/architect, 3 backend developers, 2–3 frontend developers, 1 QA/automation engineer, 0.5 DevOps, 0.5 designer and 0.5 BA, with the pilot client available for reviews and UAT. They will be re-estimated in Phase 2 using the WBS ([wbs-and-mvp-backlog](wbs-and-mvp-backlog.md)).

| Phase | Indicative duration |
|---|---|
| Phase 2 — Detailed design | 4–6 weeks |
| Phase 3 — Foundation build | 6–8 weeks |
| Phase 4 — R1 pilot build | 14–20 weeks |
| Phase 5 — Pilot UAT & rollout | 4–6 weeks |
| R2 | 12–16 weeks |
| R3 | 14–20 weeks |

```mermaid
gantt
  title Illustrative sequence (relative weeks, not commitments)
  dateFormat  X
  axisFormat  W%s
  section Baseline
  Discovery baseline (approved)        :done, p1, 0, 1
  section Design
  Detailed design                       :p2, 1, 6
  section Build
  Foundation                            :p3, 6, 14
  R1 pilot build                        :p4, 14, 32
  section Pilot
  UAT and rollout                       :p5, 32, 37
  section Next
  R2                                    :p6, 37, 52
```

## 6. Release exit criteria (all releases)

1. Every in-scope P0/P1 FR is *Verified* in the [traceability-matrix](traceability-matrix.md).
2. NFR targets for the release are met and measured ([test-strategy §5](../10-quality/test-strategy.md#5-performance-testing)).
3. No open S1/S2 defects. S3/S4 defects carry a decision.
4. Security review and DAST completed; findings closed or formally accepted.
5. Release checklist complete ([release-checklist](templates/release-checklist.md)).
6. Release approval recorded in the [approval-log](approval-log.md).
7. **R1 only:** the go-live gates G-TAX, G-LEGAL, G-SITE and G-ACCT are signed ([delivery-lifecycle](delivery-lifecycle.md), stage 9), and the pilot meets the OSC-01..12 UAT exit criteria ([operational-workflows](../03-business-domain/operational-workflows.md), [Confirmed Q-110]).

## 7. Open items

| Tag | Item |
|---|---|
| [Open Q-406] | How long must the pilot run without S1/S2 incidents before R1 counts as complete and R2 rollout to more clients can begin? (Proposal: 4 consecutive trading weeks.) |
| [Open Q-407] | What team size and composition are actually available? The timeline in §5 depends on it. |
| [Assumption R-404] | The pilot client's hardware (printers, tablets, network) is procured and installed before Phase 5; procurement lead time could delay go-live. |

## Change history

| Version | Date | Change | Ref |
|---|---|---|---|
| v1.3 | 2026-12-21 | CR-C51 FR-IAM-009 (owner and org-admin MFA) moved from R2 to R1 | CR-007 / APR-009 |
