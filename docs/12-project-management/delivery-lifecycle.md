# Delivery Lifecycle

> Status: Baseline v1.3 · Lifecycle stage: 2 — Document · Related: [approval-log](approval-log.md), [change-control](change-control.md), [dor-dod](dor-dod.md), [test-strategy](../10-quality/test-strategy.md), [engineering-standards](engineering-standards.md), [roadmap-and-releases](roadmap-and-releases.md)

## 1. The rule

**Plan → Document → Approve → Execute → Test → Audit → Correct → Verify → Deploy → Maintain** **[Confirmed — mandated by the product owner, 2026-12-21]**

This sequence governs every **phase**, every **release** (R1–R4), every **feature** and every **change** on the platform. It works together with the *Universal Software Project Initialization & Engineering Guidelines*; each stage below names the guideline sections (§) it carries out.

1. A stage starts only when the previous stage's **gate** has passed. Gate evidence is recorded; a gate is never assumed.
2. Loops go **back**, never forward:
   - **Correct → Test.** A fix is re-tested before anything moves on.
   - A change to an **approved** requirement, business rule or architecture decision goes back to **Approve** as a change request ([change-control](change-control.md)).
   - A finding in Test or Audit that shows the *specification* is wrong goes back to **Document**, then **Approve**.
3. Without **explicit approval** (stage 3, recorded in the [approval-log](approval-log.md)), nothing is executed.
4. Nothing is reported as done without stage 8 (Verify) evidence.

```mermaid
flowchart LR
  P["1 Plan"] --> D["2 Document"] --> A{"3 Approve"}
  A -- approved --> X["4 Execute"] --> T["5 Test"] --> AU["6 Audit"] --> C["7 Correct"]
  C -- "re-test" --> T
  AU -- "no findings open" --> V["8 Verify"]
  C -- "spec wrong / requirement change (CR)" --> D
  A -- "changes requested" --> D
  V -- "DoD met" --> DP{"9 Deploy"}
  V -- "acceptance failed" --> C
  DP -- released --> M["10 Maintain"]
  M -- "improvement / incident fix" --> P
```

> Note: when Audit (6) finds nothing, Correct (7) is a no-op and the flow passes to Verify (8). The stage is still recorded as "no findings".

## 2. Stage reference

RACI roles:
- **PO** — product owner (client side, currently the user)
- **BA** — business analyst
- **TL** — tech lead
- **AR** — architect
- **DEV** — developer
- **QA**
- **SEC** — security
- **OPS** — DevOps/SRE
- **CL** — pilot client representative

RACI codes: **R**esponsible, **A**ccountable, **C**onsulted, **I**nformed.

### Stage 1 — Plan (§2, §4, §5, §7, §26)
| Aspect | Content |
|---|---|
| Purpose | Decide *what* and *why* before *how*: scope, objectives, dependencies, risks, estimates |
| Inputs | Business need, roadmap, open questions, previous Maintain feedback |
| Activities | Problem statement; identify affected FR/NFR IDs and bounded contexts; dependency analysis; risk identification; WBS and estimate; list open questions |
| Outputs | Phase/release/feature plan with requirement IDs; entries in [risk-register](risk-register.md) and [open-questions](open-questions.md); WBS ([wbs-and-mvp-backlog](wbs-and-mvp-backlog.md)) |
| RACI | PO **A** · BA **R** · TL **R** · AR **C** · QA **C** · CL **C** |
| **Gate** | ☐ Scope and out-of-scope written ☐ FR/NFR IDs identified ☐ Dependencies identified ☐ Risks logged ☐ Open questions listed with owners |

### Stage 2 — Document (§5, §6, §9, §10, §12, §14, §17, §25)
| Aspect | Content |
|---|---|
| Purpose | Specify the solution precisely enough to approve, build and test it |
| Inputs | Approved plan (stage 1 gate) |
| Activities | Requirements with acceptance criteria and business rules ([functional/](../04-requirements/functional/)); workflows ([05-workflows](../05-workflows/README.md)); domain/state changes ([06-domain-model](../06-domain-model/bounded-contexts.md)); ADRs for significant decisions ([11-adr](../11-adr/README.md)); data model and API contract (from Phase 2 onward); UI design; **test cases written before code** ([test-strategy](../10-quality/test-strategy.md)); linked edge cases ([edge-cases](../10-quality/edge-cases.md)) |
| Outputs | Versioned docs in `docs/` with status *Draft v0.x*; test cases `TC-…`; updated [traceability-matrix](traceability-matrix.md) |
| RACI | BA **R** (requirements) · AR **R** (architecture/ADR) · TL **A** · QA **R** (test cases) · Designer **R** (UI) · SEC **C** · PO **C** |
| **Gate** | ☐ **Definition of Ready** met ([dor-dod](dor-dod.md)) ☐ Internal doc QA passes: unique IDs, no broken links, every FR has acceptance criteria and a traceability row, every [Assumption]/[Open] is registered ☐ Test cases exist for every in-scope FR/NFR and linked EC |

### Stage 3 — Approve (§5, §28)
| Aspect | Content |
|---|---|
| Purpose | Get an explicit stakeholder decision on the documented baseline |
| Inputs | Stage 2 outputs and a review summary (what changed, decisions needed, open questions) |
| Activities | Review meeting or async review; resolve or accept open questions; record decision; tag baseline version |
| Outputs | Entry in [approval-log](approval-log.md) (item, version, date, approver, decision); docs move to *Baseline vX.Y*; git tag `baseline-vX.Y` (once the repo exists) |
| RACI | PO **A** · CL **C** (for client-facing scope) · TL/AR **R** (present) · BA **R** (record) |
| **Gate** | ☐ Explicit approval recorded ☐ Blocking open questions answered or accepted as risks ☐ Baseline version tagged. **Without approval, nothing is executed.** |

### Stage 4 — Execute (§13, §15, §22, §23, §26)
| Aspect | Content |
|---|---|
| Purpose | Build exactly what was approved, in small verifiable increments |
| Inputs | Approved baseline; test cases; [engineering-standards](engineering-standards.md) |
| Activities | Feature branch per FR (`feat/<FR-ID>-slug`); small commits referencing IDs; implement tests together with code; migrations (expand/contract); self-review against the spec; update docs touched by the implementation |
| Outputs | Code, migrations, config, automated tests, PR |
| RACI | DEV **R** · TL **A** · AR **C** · QA **C** |
| **Gate** | ☐ Code complete for the approved scope ☐ Automated tests for the TCs implemented ☐ Self-review checklist done ☐ CI green ☐ No deviation from the spec (a deviation → CR, back to stage 3) |

### Stage 5 — Test (§17, §18, §19)
| Aspect | Content |
|---|---|
| Purpose | Prove the implementation meets the documented test cases |
| Inputs | Stage 4 build in the Test environment; TCs; seeded synthetic data |
| Activities | Execute unit, integration, contract, E2E, offline/sync, idempotency, concurrency, security, performance, accessibility, localization and hardware suites as applicable; exploratory charters on linked ECs; log defects with severity/priority |
| Outputs | Test report per TC ID; defects |
| RACI | QA **R/A** · DEV **R** (fixing CI failures) · OPS **C** (environments) |
| **Gate** | ☐ All P0/P1 TCs executed and passing ☐ No open S1/S2 defects ☐ Results recorded against TC IDs (exit criteria in [test-strategy §6](../10-quality/test-strategy.md#6-entry-and-exit-criteria-lifecycle-stages-5-and-8)) |

### Stage 6 — Audit (§16, §23)
| Aspect | Content |
|---|---|
| Purpose | Independent review for things tests do not catch |
| Inputs | Tested build; PR; docs |
| Activities | Code review (correctness, design, boundaries); security review (OWASP, tenant isolation, authorization, secrets); **financial-correctness review** (pricing/tax/rounding/payments/refunds); dependency and license scan; accessibility review; **doc-vs-code drift check** (implementation matches FR, ADR, API contract) |
| Outputs | Audit findings using the [audit-finding template](templates/audit-finding-template.md), each with severity |
| RACI | TL **A** · Reviewer DEV **R** · SEC **R** · AR **C** · QA **C** |
| **Gate** | ☐ All review types applicable to the change performed ☐ Every finding logged with severity and owner; none hidden or informal |

### Stage 7 — Correct (§5, §18)
| Aspect | Content |
|---|---|
| Purpose | Resolve findings and defects without bypassing quality |
| Inputs | Defects (stage 5), audit findings (stage 6), failed acceptance (stage 8) |
| Activities | Fix; add a regression test for every fix; update docs; if a requirement/design must change, raise a CR → stage 3 |
| Outputs | Fixes, regression tests, CRs, updated docs |
| RACI | DEV **R** · TL **A** · QA **C** · PO **C** (for accepted risks) |
| **Gate** | ☐ Each finding fixed **or** formally accepted as a risk by the PO in the [risk-register](risk-register.md) ☐ **Return to stage 5** to re-test |

### Stage 8 — Verify (§17, §26, §28)
| Aspect | Content |
|---|---|
| Purpose | Confirm the delivered increment meets its acceptance criteria and the Definition of Done |
| Inputs | Corrected and re-tested build on staging; traceability matrix |
| Activities | Check every acceptance criterion against passing TCs; full regression; NFR measurements; UAT with the pilot client (release level); DoD checklist |
| Outputs | Verification record; UAT sign-off; traceability status *Verified* |
| RACI | QA **R** · PO **A** · CL **R** (UAT) · TL **C** |
| **Gate** | ☐ **Definition of Done** met ([dor-dod](dor-dod.md)) ☐ Stakeholder acceptance recorded ☐ Traceability coverage 100 % for in-scope P0/P1 |

### Stage 9 — Deploy (§21, §22)
| Aspect | Content |
|---|---|
| Purpose | Release safely and reversibly |
| Inputs | Verified release candidate; [release-checklist](templates/release-checklist.md) |
| Activities | Release approval; staging → pilot → production; migration runbook; feature exposure via entitlements/feature flags; rollback plan rehearsed; edge-agent/device app version compatibility check; release notes and changelog; tag `vX.Y.Z` |
| Outputs | Released version, release notes, changelog entry, deployment record |
| RACI | OPS **R** · TL **A** · PO **C** (approve release) · QA **C** (smoke) · CL **I** |
| **Gate** | ☐ Release approval recorded ☐ Post-deploy health checks and smoke tests green ☐ Rollback tested for this release ☐ Monitoring dashboards and alerts active for new features ☐ **All go-live gates for the release signed** (R1: G-TAX, G-LEGAL, G-SITE, G-ACCT, below) |

#### Go-live gates for R1 (from stage 3 decisions, CR-001) **[Confirmed]**

Some stage 3 answers were taken by the product owner as **design-safe defaults** while the authority that must confirm them is engaged in parallel. Detailed design and build proceed on the default; the gate below must be signed in the [approval-log](approval-log.md) before the R1 pilot goes live. A gate that contradicts a default becomes a change request; the affected rules are effective-dated configuration (ADR-009, ADR-013), so the expected impact is configuration, not redesign.

| Gate | Signed by | Confirms | Answers covered | Approval |
|---|---|---|---|---|
| **G-TAX** | Bangladesh VAT consultant | Tax profile and rate, SD, service charge in the VAT base, calculation order, VAT-exclusive menu prices, Mushak 6.3/6.7 templates, per-register invoice series, one invoice per check, rounding line, EFD/SDC obligation for the pilot site, retention period | Q-007, Q-008, Q-112, Q-113, Q-114, Q-115, Q-116, Q-118, Q-155, Q-206, Q-251, Q-262 | APR-003 |
| **G-LEGAL** | Legal counsel | PDPO 2025 applicability, cross-border hosting conditions, DPA template, privacy notice | Q-351 | APR-004 |
| **G-SITE** | Tech lead + pilot client | Site survey: LAN/Wi-Fi layout, UPS, router DNS behaviour, devices and printers against the hardware matrix, edge agent appliance installed ([site-survey checklist](templates/site-survey-checklist.md)); **guest Wi-Fi cannot reach printers, the cash drawer or the edge agent** (NFR-SEC-007, CR-007) | Q-003, Q-103, Q-180, Q-312, Q-353 | APR-005 |
| **G-ACCT** | Accountant (during UAT) | Report metric definitions, day-close and carry-over treatment, Mushak 9.1-ready VAT summary. **Pass rule [CR-007]:** the system reproduces one real pilot trading day's totals (sales, VAT, payments by method, cash) within ৳1 of the accountant's own figures | Q-221, Q-404 | APR-006 |

### Stage 10 — Maintain (§27)
| Aspect | Content |
|---|---|
| Purpose | Keep production healthy and learn from it |
| Inputs | Monitoring, incidents, support requests, client feedback |
| Activities | Monitoring and on-call; incident response and post-incident review; backup-restore drills; dependency and security updates; cost monitoring; collecting feedback |
| Outputs | Incident log, post-incident reviews, feedback log, improvement items |
| RACI | OPS **R** · TL **A** · Support **R** · PO **I/C** |
| **Gate (exit to a new cycle)** | Each improvement, defect fix or change request starts a **new cycle at stage 1 (Plan)**. Hotfixes run the same stages in compressed form (see §4). |

## 3. How the lifecycle applies at each level

| Level | Plan | Document | Approve | Execute → Verify | Deploy / Maintain |
|---|---|---|---|---|---|
| **Project phase** (e.g. Phase 2 detailed design) | Phase plan, scope, WBS | Phase deliverables (for a design phase, the documents themselves *are* the deliverable) | PO approves phase baseline | For documentation phases: internal doc QA = Test/Audit; review feedback = Correct; baseline check = Verify | Baseline tag; docs maintained through change control |
| **Release** (R1–R4) | Release scope from the catalog, milestones | Release-level NFR targets, UAT scripts, migration plan | PO approves release scope (scope freeze) | Aggregates feature cycles; release regression, performance, security, UAT | Staged rollout to pilot → production; release support |
| **Feature / change** (one FR or a small FR group) | Feature plan in backlog | FR spec + AC + TCs + design deltas | TL + PO approve the feature spec (DoR) | Full stages 4–8 per feature | Shipped with the release; monitored |

## 4. Hotfixes (production S1/S2)

The stages are never skipped. They are compressed:
1. **Plan:** incident ticket with impact.
2. **Document:** root cause and fix description, plus a regression TC.
3. **Approve:** TL + PO; can be async/verbal, but recorded in the approval log within 24 h.
4. **Execute.**
5. **Test.** Targeted, plus the affected regression set.
6. **Audit.** Mandatory peer review.
7. **Correct.**
8. **Verify.**
9. **Deploy** with rollback ready.
10. **Maintain:** post-incident review.

## 5. How this discovery phase followed the lifecycle

| Stage | What happened | Evidence | Status |
|---|---|---|---|
| 1 Plan | Reference analysis of `components-reference/` and `demo-plan.md`; four driving decisions asked and answered (D1–D4); plan written, restructured to this lifecycle at the PO's request, and approved | Approved plan; [approval-log](approval-log.md) APR-001 | ✅ Done (2026-12-21) |
| 2 Document | `docs/` baseline written (overview, analysis, business domain, requirements, workflows, domain model, architecture, stack, ADRs, UI/UX, quality, project management, templates); internal doc QA run | This folder; QA results reported at hand-over | ✅ Draft v0.1 complete at hand-over |
| 3 Approve | PO asked for recommended answers to the 36 blocking R1 decisions and the 20 candidate requirements; answers and candidate decisions approved with the stage 3 plan and applied through CR-001; four go-live gates defined | [approval-log](approval-log.md) APR-002, [change-control](change-control.md) CR-001, [open-questions](open-questions.md) answer log | ✅ **Baseline v1.0 approved (2026-12-21)** |
| 4–10 | Phase 2 (detailed design) may start: pilot discovery (Q-109) in weeks 1–2, then physical schema, OpenAPI and wireframes. Each R1 feature then runs the full loop. Go-live gates G-TAX/G-LEGAL/G-SITE/G-ACCT are prerequisites of stage 9 | — | ▶ Ready to start |

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.3 | 2026-12-21 | CR-C41 G-ACCT pass rule; CR-C49 LAN segmentation as a G-SITE condition | CR-007 / APR-009 |
