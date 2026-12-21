# Approval Log

> Status: Baseline v1.0 · Lifecycle stage: 3 — Approve · Related: [delivery-lifecycle](delivery-lifecycle.md), [change-control](change-control.md), [open-questions](open-questions.md)

This log is the **only valid record** that a lifecycle gate requiring approval (stage 3 Approve, release approval in stage 9, accepted risks in stage 7) has passed. An approval that is not recorded here did not happen. **[Proposed]**

## 1. Log

| ID | Item | Version | Date | Approver | Decision | Notes |
|---|---|---|---|---|---|---|
| APR-001 | Discovery plan and driving decisions D1–D4 (Bangladesh first; NestJS + PostgreSQL; cloud-first with offline POS/waiter/KDS; casual-dining pilot), restructured to the 10-stage delivery lifecycle | Plan v1 | 2026-12-21 | Product owner (user) | **Approved** | Approved in the planning session after the user asked for explicit alignment to Plan → Document → Approve → Execute → Test → Audit → Correct → Verify → Deploy → Maintain |
| APR-002 | Discovery, requirements & architecture baseline (`docs/` v0.1 → Baseline v1.0), including answers to all 36 blocking R1 decisions and decisions on CAND-01..20 ([CR-001](change-control.md#3-cr-log)) | Baseline v1.0 | 2026-12-21 | Product owner (user) | **Approved — conditional** | The PO asked Claude to choose the best real-world answers and approved the resulting stage 3 plan. Answers recorded in the [open-questions](open-questions.md) answer log. Conditions: go-live gates APR-003..006 must be signed before the R1 pilot goes live ([delivery-lifecycle §2, stage 9](delivery-lifecycle.md)). ADRs 001–015 accepted with the baseline (ADR-015 conditional on G-LEGAL). |
| APR-003 | Go-live gate **G-TAX**: tax and invoicing defaults (Q-007, Q-008, Q-112, Q-113, Q-114, Q-115, Q-116, Q-118, Q-155, Q-206, Q-251, Q-262) | Baseline v1.0 | — | Bangladesh VAT consultant + Product owner | **Pending** | Book during pilot discovery (weeks 1–2). Contradictions → CR. |
| APR-004 | Go-live gate **G-LEGAL**: PDPO 2025, cross-border hosting, DPA, privacy notice (Q-351, ADR-015) | Baseline v1.0 | — | Legal counsel + Product owner | **Pending** | Required before R1 go-live and before any R2 customer-account feature. |
| APR-005 | Go-live gate **G-SITE**: site survey and hardware (Q-003, Q-103, Q-180, Q-312, Q-353) | Baseline v1.0 | — | Tech lead + pilot client | **Pending** | Use [site-survey checklist](templates/site-survey-checklist.md). |
| APR-006 | Go-live gate **G-ACCT**: report definitions and day close (Q-221, Q-404) | Baseline v1.0 | — | Accountant + Product owner | **Pending** | Checked during UAT (stage 8). Pass rule (CR-007, CR-C41): one real pilot trading day's totals reproduced within ৳1. |
| APR-007 | Phase 2 Wave A — core contracts: D-02 physical data model, D-03 API contracts, D-04 event catalog, D-05 offline sync protocol ([13-detailed-design](../13-detailed-design/README.md)); CR candidates CR-C01..C25 for decision; tracking edits [CR-002](change-control.md#3-cr-log) | Design v1.0 (branch `design/phase-2`, PR #1) | 2026-12-21 | Product owner (user) | **Approved** | Reviewed through the Wave A pull request (#1). Wave B (D-06..D-08) may start. The PO accepted all CR candidates CR-C01..C25 as proposed; they are applied to the baseline as [CR-003](change-control.md#3-cr-log). CR-C10 and CR-C25 stay subject to G-TAX (APR-003). **Baseline v1.1 = Baseline v1.0 + CR-003.** |
| APR-008 | Phase 2 Wave B — experience & tests: D-06 screen flows, wireframes for all 88 R1 screens and clickable HTML prototypes of 5 core flows, D-07 design-system package, D-08 R1 test cases (914 TCs: all R1 P0/P1 ACs, R1 edge cases and R1 NFRs) ([13-detailed-design](../13-detailed-design/README.md)); CR candidates CR-C26..C35 for decision; tracking edits [CR-004](change-control.md#3-cr-log) | Design v1.0 + Wave B (branch `design/phase-2-wave-b`, PR #2, stacked on PR #1) | 2026-12-21 | Product owner (user) | **Approved** | Reviewed through the Wave B pull request (#2). Wave C (D-09..D-12) may start. The PO accepted all CR candidates CR-C26..C35 as proposed; they are applied to the baseline as [CR-005](change-control.md#3-cr-log). CR-C31 stays subject to G-TAX (APR-003). **Baseline v1.2 = Baseline v1.1 + CR-005.** |
| APR-009 | Phase 2 Wave C — operability & readiness, and the design baseline (MS-2): D-09 infrastructure & CI/CD, D-10 hardware lab, D-11 threat model and security test plan (128 threats, 33 security TCs), pilot discovery kit (Q-109), D-12 [design baseline review](../13-detailed-design/design-baseline.md) with the generated [DoR report](../13-detailed-design/dor-report.md) (36/36 R1 features ready) and the WBS re-estimate; decisions in design-baseline §4 (Q-313, telemetry back end, appliance disk encryption, region RPO, lab budget, new risks); CR candidates CR-C36..C51 for decision; tracking edits [CR-006](change-control.md#3-cr-log) | Baseline v1.2 + Wave C (branch `design/phase-2-wave-c`, PR #3, stacked on PR #2) | 2026-12-21 | Product owner (user) | **Approved** | Reviewed through the Wave C pull request (#3). Decisions ([design-baseline §4](../13-detailed-design/design-baseline.md#4-decisions-requested-at-apr-009)): Q-313 pilot in the prod estate as an entitlement-gated cohort; Grafana Cloud + Sentry without PII; edge-agent LUKS2 + TPM; **cross-region automated-backup replication** (RPO ≤ 5 min also for region loss); hardware lab budget ≈ BDT 2.5–5 lakh [Estimate]; new risks R-507..R-514 registered, R-405 closed. The PO accepted all CR candidates CR-C36..C51 as proposed; they are applied as [CR-007](change-control.md#3-cr-log). **Baseline v1.3 = Baseline v1.2 + CR-007.** After the PO merges PRs #1–#3, `main` is tagged `design-baseline-v1.0` (MS-2) and Phase 3 (E0) may start. |

## 2. How to record an approval

1. **Prepare** a review package: what is being approved (doc set, version, scope), what changed since the last approval, decisions needed, and the open questions/risks to accept.
2. **Review:** the approver reviews it synchronously or asynchronously. Feedback becomes either a change to the Draft (back to stage 2) or a CR when it touches an already-approved baseline.
3. **Record** one row per decision:
   - **ID:** next `APR-nnn`. IDs are never reused.
   - **Item:** exact scope, e.g. "R1 release scope", "FR-ORD-001..010 feature specs", "CR-004".
   - **Version:** the document/baseline version approved.
   - **Date:** absolute date (YYYY-MM-DD).
   - **Approver:** role and name. For client approvals, the client's authorized representative.
   - **Decision:** Approved · Approved with conditions · Changes requested · Rejected.
   - **Notes:** conditions, accepted risks (R-IDs), answered questions (Q-IDs), CR IDs.
4. **Apply:** on approval, bump the document status (e.g. Draft v0.3 → Baseline v1.0), tag the repository (`baseline-v1.0`) once version control is set up, and update the [traceability-matrix](traceability-matrix.md) status.

## 3. What needs approval and by whom

| Item | Approver | Lifecycle stage |
|---|---|---|
| Phase plans and phase baselines | Product owner | 1 → 3 |
| Requirement baseline and changes (CR) | Product owner (+ client for client-visible scope) | 3 |
| Architecture decisions (ADR acceptance) | Tech lead + architect; product owner informed (consulted if cost/scope impact) | 3 |
| Feature specifications (Definition of Ready) | Tech lead + product owner | 3 |
| Accepted risks / deferred findings | Product owner | 7 |
| UAT acceptance | Client representative + product owner | 8 |
| Release to pilot/production | Tech lead + product owner | 9 |
| Emergency hotfix | Tech lead + product owner, recorded within 24 h | 3 (compressed) |
