# Definition of Ready & Definition of Done

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [delivery-lifecycle](delivery-lifecycle.md), [test-strategy](../10-quality/test-strategy.md), [engineering-standards](engineering-standards.md), [traceability-matrix](traceability-matrix.md)

The **Definition of Ready (DoR)** is the gate between stage 2 (Document) and stage 3 (Approve): you cannot ask for approval on a feature that is not ready. The **Definition of Done (DoD)** is the gate of stage 8 (Verify). Both are mandatory checklists, not guidelines. **[Proposed]**

## 1. Definition of Ready

### 1.1 Feature level (one FR or a cohesive FR group)

| # | Criterion | Evidence |
|---|---|---|
| R1 | The business problem and goal are stated; the FR IDs are in the [catalog](../04-requirements/README.md) with release and priority | FR file |
| R2 | User stories and **testable acceptance criteria** are written for every FR | FR file |
| R3 | Business rules (BR IDs) and permissions identified | FR file; [permissions-matrix](../04-requirements/permissions-matrix.md) |
| R4 | Dependencies (other features, contexts, external services, hardware) identified and either available or planned | WBS; FR file |
| R5 | Affected workflows, state transitions and edge cases (EC IDs) identified | [05-workflows](../05-workflows/README.md); [state-machines](../06-domain-model/state-machines.md); [edge-cases](../10-quality/edge-cases.md) |
| R6 | Data model changes and API/event contract changes specified (from Phase 2 onward) | Data dictionary; OpenAPI; event catalog |
| R7 | UI designs or wireframes available for every affected screen, in the design-system style | Design file / [app-and-screen-inventory](../09-ui-ux/app-and-screen-inventory.md) |
| R8 | Security and tenancy considerations noted (authz, data exposure, idempotency, audit) | FR file / threat-model note |
| R9 | NFRs that apply are listed with targets | [non-functional](../04-requirements/non-functional.md) |
| R10 | **Test cases written** (`TC-…`) covering every acceptance criterion and linked EC | Test case specs |
| R11 | Blocking open questions answered; non-blocking ones logged | [open-questions](open-questions.md) |
| R12 | Estimate agreed; the feature fits in a release iteration or is split | WBS |
| R13 | Traceability rows exist (FR → workflow → EC → TC) | [traceability-matrix](traceability-matrix.md) |

### 1.2 Story level (an implementable slice of a feature)

- [ ] Belongs to a feature that meets the feature DoR
- [ ] Has its own acceptance criteria (a subset of the feature's) and TC IDs
- [ ] Small enough for ≤ 3 dev-days, and independently testable
- [ ] No unresolved dependency inside the iteration
- [ ] The team agrees it is understood (no "TBD" in the story)

## 2. Definition of Done

### 2.1 Story level

- [ ] Code implements the acceptance criteria exactly. Any deviation went through a CR.
- [ ] Unit and integration tests for the story's TCs are automated and green; TC IDs appear in test names.
- [ ] Idempotency, tenant scoping and permission checks are present on every new command or query.
- [ ] Lint, type-check and formatting pass. No new `any` in domain code. No secrets in code.
- [ ] Peer review approved using the PR checklist ([engineering-standards](engineering-standards.md#3-pull-requests-and-review)).
- [ ] Logs and audit entries added for sensitive actions. No PII in logs.
- [ ] Bangla and English strings provided for any new UI text.
- [ ] Docs touched by the story are updated (FR status, API contract, data dictionary).

### 2.2 Feature level (stage 8 — Verify gate)

- [ ] All stories done.
- [ ] Every acceptance criterion maps to a passing TC; traceability rows marked *Verified*.
- [ ] Linked P0/P1 edge cases tested and passing.
- [ ] Applicable specialised suites green: offline/sync, idempotency, concurrency, security/authz, accessibility, localization.
- [ ] Audit (stage 6) findings closed or formally accepted as risks.
- [ ] No open S1/S2 defects.
- [ ] Feature works end to end in the relevant [workflow](../05-workflows/README.md) on staging.
- [ ] Product owner acceptance recorded.

### 2.3 Release level

- [ ] All in-scope features meet the feature DoD.
- [ ] Full regression green on the release candidate.
- [ ] NFR targets measured and met (performance, availability readiness, offline duration, resync time).
- [ ] Security review + DAST + dependency scan done; findings closed or accepted.
- [ ] Hardware lab certification done for supported devices.
- [ ] Backup restore drill performed for this release's migrations.
- [ ] Migration and rollback runbook rehearsed on staging.
- [ ] Release notes, changelog and user-facing guides (EN/BN as applicable) ready.
- [ ] UAT signed off by the client (for client-facing releases). For R1 the UAT exit criteria are OSC-01..12 ([operational-workflows](../03-business-domain/operational-workflows.md), [Confirmed Q-110]).
- [ ] **R1:** go-live gates G-TAX, G-LEGAL, G-SITE and G-ACCT signed (APR-003..006, [delivery-lifecycle](delivery-lifecycle.md) stage 9).
- [ ] Release approval recorded in the [approval-log](approval-log.md); [release-checklist](templates/release-checklist.md) completed.

## 3. Documentation deliverables (phase level)

For documentation phases such as this discovery baseline, "Done" means:

- [ ] Every planned document exists, with a status header and tags.
- [ ] IDs are unique and every cross-reference resolves (scripted check).
- [ ] Every FR has acceptance criteria and a traceability row; every EC links to an FR/NFR.
- [ ] Every [Assumption] and [Open] item is registered in [open-questions](open-questions.md) or the [risk-register](risk-register.md).
- [ ] Mermaid diagrams render.
- [ ] Product-owner approval recorded (APR entry).
