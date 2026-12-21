# Restaurant Ordering & POS Platform — Project Documentation

> **Status:** Baseline v1.0 · **Phase:** Discovery, Requirements & Architecture Baseline · **Lifecycle stage:** 3 — Approve ✅ completed 2026-12-21 (APR-002, CR-001) → next: Phase 2 detailed design
> **Owner:** Product & Engineering · **Last updated:** 2026-12-21

This folder is the **single source of truth** for the platform. Code, tests, AI-agent skills and decisions must follow it. If the docs and the code disagree, the docs win until an approved change request ([change-control](12-project-management/change-control.md)) updates them.

`demo-plan.md` at the workspace root is **superseded**. It was kept as reference material only; [demo-plan-review](02-analysis/demo-plan-review.md) explains what we kept and what we changed.
`components-reference/` is **read-only**. Its visual style and component kit are the UI standard; see [design-system](09-ui-ux/design-system.md).

---

## 1. What we are building (one paragraph)

We are building one **multi-tenant, modular, configurable restaurant platform**. Six ordering experiences (QR table ordering, self-service kiosk, cashier POS, waiter app, online storefront, takeaway/pickup) run on **one shared business core**: catalog, pricing and tax, order engine, kitchen, billing and payments, cash and shifts. Each client (tenant) gets the modules, channels, devices and rules it needs through **subscription entitlements and hierarchical configuration**, never through a separate codebase. See [vision](01-overview/vision.md).

## 2. Confirmed decisions

| # | Decision | Choice | Recorded in |
|---|---|---|---|
| D1 | First market | Bangladesh first: BDT, Bangla + English, bKash/Nagad/SSLCommerz, NBR VAT/Mushak. Localization stays generic. | [bangladesh-context](03-business-domain/bangladesh-context.md) |
| D2 | Backend | NestJS + PostgreSQL | [ADR-002](11-adr/ADR-002-nestjs-typescript-backend.md), [ADR-003](11-adr/ADR-003-postgresql-multitenancy-rls.md) |
| D3 | Connectivity | Cloud-first SaaS. POS, waiter and KDS keep working offline on the branch LAN. | [ADR-007](11-adr/ADR-007-offline-edge-agent.md), [offline-and-sync](07-architecture/offline-and-sync.md) |
| D4 | Pilot client | Casual dining (QR + waiter + POS + KDS + takeaway) | [scope-and-mvp](01-overview/scope-and-mvp.md) |

### 2.1 Stage 3 decisions (2026-12-21, CR-001)

All 36 blocking R1 decisions are answered; the full list is the answer log in [open-questions](12-project-management/open-questions.md). The ones that shape the design most:

| Area | Decision | Q |
|---|---|---|
| Tax | Branch tax profile, default VAT 5% (restaurant), SD off; service charge inside the VAT base; VAT-exclusive menu prices with a notice; cash rounding outside the invoice total | Q-007, Q-112, Q-113, Q-114, Q-155 |
| Invoices | Superset Mushak 6.3; **per-register invoice series**, final number issued at the register online or offline (no provisional receipts); one invoice per check; split by amount = split tender | Q-115, Q-116, Q-262, Q-251 |
| Fiscal device | EFD/SDC adapter interface only in R1 (FR-BIL-011 = P1) | Q-008 |
| Hosting | AWS Singapore + backups in Mumbai, ECS Fargate, Cloudflare CDN | Q-350, Q-351 |
| Hardware | Windows touch POS, Android 12+ waiter/KDS, 80 mm LAN ESC/POS printers, Bangla always rasterized; edge agent on a dedicated mini-PC appliance on UPS | Q-180, Q-312, Q-353, Q-003 |
| LAN security | One origin per app (service-worker cache); devices reach the agent over WSS with a public certificate (ACME DNS-01); Chrome Local Network Access granted at pairing | Q-357 |
| Offline | Device price snapshot wins on replay; MFS (manual) allowed offline with TrxID; no offline refunds; no direct printing without the agent | Q-305, Q-209, Q-160, Q-201 |
| Operations | One drawer per cashier; waiters don't take payment by default; default approval limits; QR AUTO_OPEN with mandatory staff acceptance of the first round | Q-210, Q-227, Q-104, Q-213, Q-403, Q-404, Q-405, Q-107 |

**Go-live gates.** Answers that an external authority must confirm carry a gate, signed before the R1 pilot goes live: **G-TAX** (VAT consultant), **G-LEGAL** (legal counsel), **G-SITE** (site survey), **G-ACCT** (accountant). See [delivery-lifecycle](12-project-management/delivery-lifecycle.md), stage 9.

## 3. Statement tags (used in every document)

| Tag | Meaning |
|---|---|
| **[Confirmed]** | Decided or stated by the client/product owner |
| **[Proposed]** | Our recommendation. Becomes Confirmed only on approval. |
| **[Assumption]** | Believed true but not validated. Must appear in [open-questions](12-project-management/open-questions.md) or the [risk-register](12-project-management/risk-register.md). |
| **[Open]** | Unresolved question. Must have a `Q-nnn` ID in [open-questions](12-project-management/open-questions.md). |
| **[Verify]** | External fact (law, tax rate, vendor API, library version) to check against an official source before implementation |

## 4. Identifier conventions

| Prefix | Meaning | Example | Defined in |
|---|---|---|---|
| `FR-<AREA>-nnn` | Functional requirement | `FR-ORD-002` | [04-requirements/functional](04-requirements/functional/) |
| `NFR-<AREA>-nnn` | Non-functional requirement | `NFR-REL-002` | [non-functional](04-requirements/non-functional.md) |
| `BR-<AREA>-nnn` | Business rule | `BR-PAY-004` | Inside each FR file; indexed in [business-rules](04-requirements/business-rules.md) |
| `EC-nnn` | Edge case / failure scenario | `EC-012` | [edge-cases](10-quality/edge-cases.md) |
| `TC-<AREA>-nnn` | Test case | `TC-ORD-002-01` | Written in stage 2 of each feature (template in [templates](12-project-management/templates/)) |
| `ADR-nnn` | Architecture decision record | `ADR-008` | [11-adr](11-adr/) |
| `Q-nnn` | Open question | `Q-001` | [open-questions](12-project-management/open-questions.md) |
| `R-nnn` | Risk | `R-001` | [risk-register](12-project-management/risk-register.md) |
| `CR-nnn` | Change request | `CR-001` | [change-control](12-project-management/change-control.md) |
| `M01–M85` | Demo-plan module reference (legacy) | `M28` | [bounded-contexts](06-domain-model/bounded-contexts.md) |

Area codes: [requirements catalog](04-requirements/README.md#area-codes). IDs are **never reused or renumbered**. A withdrawn item stays in place with status `Withdrawn`.

## 5. Document map

| Folder | Contents |
|---|---|
| [01-overview](01-overview/) | [vision](01-overview/vision.md) · [scope-and-mvp](01-overview/scope-and-mvp.md) · [glossary](01-overview/glossary.md) |
| [02-analysis](02-analysis/) | [components-reference-analysis](02-analysis/components-reference-analysis.md) · [demo-plan-review](02-analysis/demo-plan-review.md) |
| [03-business-domain](03-business-domain/) | [business-models](03-business-domain/business-models.md) · [stakeholders-and-roles](03-business-domain/stakeholders-and-roles.md) · [channel-fulfillment-matrix](03-business-domain/channel-fulfillment-matrix.md) · [operational-workflows](03-business-domain/operational-workflows.md) · [bangladesh-context](03-business-domain/bangladesh-context.md) |
| [04-requirements](04-requirements/) | [catalog & area codes](04-requirements/README.md) · [functional/](04-requirements/functional/) · [non-functional](04-requirements/non-functional.md) · [business-rules](04-requirements/business-rules.md) · [permissions-matrix](04-requirements/permissions-matrix.md) |
| [05-workflows](05-workflows/) | End-to-end journeys with sequence diagrams ([index](05-workflows/README.md)) |
| [06-domain-model](06-domain-model/) | [bounded-contexts](06-domain-model/bounded-contexts.md) · [conceptual-erd](06-domain-model/conceptual-erd.md) · [state-machines](06-domain-model/state-machines.md) |
| [07-architecture](07-architecture/) | [overview](07-architecture/architecture-overview.md) · [data-flow](07-architecture/data-flow.md) · [multi-tenancy-and-config](07-architecture/multi-tenancy-and-config.md) · [realtime](07-architecture/realtime.md) · [offline-and-sync](07-architecture/offline-and-sync.md) · [security-architecture](07-architecture/security-architecture.md) · [integrations-and-hardware](07-architecture/integrations-and-hardware.md) · [deployment-and-infrastructure](07-architecture/deployment-and-infrastructure.md) |
| [08-tech-stack](08-tech-stack/) | [tech-stack](08-tech-stack/tech-stack.md) |
| [09-ui-ux](09-ui-ux/) | [design-system](09-ui-ux/design-system.md) · [app-and-screen-inventory](09-ui-ux/app-and-screen-inventory.md) |
| [10-quality](10-quality/) | [test-strategy](10-quality/test-strategy.md) · [edge-cases](10-quality/edge-cases.md) |
| [11-adr](11-adr/) | ADR-001 … ADR-015 ([index](11-adr/README.md)) |
| [12-project-management](12-project-management/) | [delivery-lifecycle](12-project-management/delivery-lifecycle.md) · [approval-log](12-project-management/approval-log.md) · [change-control](12-project-management/change-control.md) · [roadmap-and-releases](12-project-management/roadmap-and-releases.md) · [wbs-and-mvp-backlog](12-project-management/wbs-and-mvp-backlog.md) · [risk-register](12-project-management/risk-register.md) · [dor-dod](12-project-management/dor-dod.md) · [traceability-matrix](12-project-management/traceability-matrix.md) · [open-questions](12-project-management/open-questions.md) · [engineering-standards](12-project-management/engineering-standards.md) · [templates/](12-project-management/templates/) |

## 6. Recommended reading order

| Reader | Read in this order |
|---|---|
| **Business / product owner** | vision → scope-and-mvp → channel-fulfillment-matrix → workflows → open-questions |
| **Architect / tech lead** | bounded-contexts → state-machines → architecture-overview → data-flow → offline-and-sync → ADRs |
| **Engineers** | glossary → requirements catalog → the FR file for your area → conceptual-erd → engineering-standards |
| **QA** | requirements → edge-cases → test-strategy → traceability-matrix |
| **Designers** | stakeholders-and-roles → app-and-screen-inventory → design-system |

## 7. How to review this baseline (stage 3 — Approve)

**Done — Baseline v1.0 approved on 2026-12-21 (APR-002).** The steps that were followed:

1. [scope-and-mvp](01-overview/scope-and-mvp.md) release split confirmed.
2. All blocking R1 items in [open-questions](12-project-management/open-questions.md) answered (answer log); candidate requirements decided ([catalog](04-requirements/README.md)).
3. ADR-001..015 accepted ([ADR index](11-adr/README.md)); ADR-015 conditional on G-LEGAL.
4. Approval recorded in [approval-log](12-project-management/approval-log.md); change recorded as CR-001 in [change-control](12-project-management/change-control.md).

From now on, every change to a baselined document needs a change request. Phase 2 (detailed design) starts with pilot discovery (Q-109). See [delivery-lifecycle](12-project-management/delivery-lifecycle.md).
