# Change Control

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [delivery-lifecycle](delivery-lifecycle.md), [approval-log](approval-log.md), [change-request template](templates/change-request-template.md), [traceability-matrix](traceability-matrix.md)

## 1. Purpose

Once something is **approved** (Baseline v1.0 or later), it may change only through a **change request (CR)**. This prevents uncontrolled scope growth (guideline §7) and silent changes to approved requirements or architecture (§28). **[Proposed]**

**A CR is required for:**
- adding, removing or changing an approved FR, NFR or BR, or its acceptance criteria
- changing release assignment or priority (R/P)
- changing or superseding an accepted ADR
- a deviation found during Execute (stage 4) that differs from the approved spec
- changing an approved UI design or API contract

**A CR is not required for:**
- editing a Draft (v0.x) document before approval
- typo or formatting fixes that do not change meaning (recorded in the document change history)
- adding new test cases that do not change behavior

## 2. Process

```mermaid
flowchart LR
  R["1 Raise CR"] --> I["2 Impact analysis"] --> D{"3 Decision (stage 3 Approve)"}
  D -- approved --> U["4 Update docs + version bump"] --> P["5 Plan execution (lifecycle stage 1)"]
  D -- rejected --> C["Close CR with reason"]
  D -- "more info" --> I
```

| Step | What happens | Who |
|---|---|---|
| 1. Raise | Anyone raises a CR using the [template](templates/change-request-template.md): what, why, urgency, requester | Any stakeholder |
| 2. Impact analysis | List affected FR/NFR/BR/EC/ADR IDs, workflows, data model, API, UI, test cases, estimates, schedule, cost, risks, and migration/compatibility effects (devices, offline clients, existing tenant data) | BA + Tech lead (architect for ADR impact) |
| 3. Decision | Approve / approve with conditions / reject / request more info; recorded in the [approval-log](approval-log.md) | Product owner (client for client-visible scope) |
| 4. Update | Affected documents updated, version bumped, change history entry added, traceability updated; superseded ADRs marked | Document owners |
| 5. Execute | The approved change enters the normal lifecycle at stage 1 (Plan) | Tech lead |

**Emergency changes** (production S1): see the hotfix rule in [delivery-lifecycle §4](delivery-lifecycle.md#4-hotfixes-production-s1s2). The CR is still recorded, within 24 h.

## 3. CR log

| CR ID | Title | Requested by | Date | Affected IDs | Impact (S/M/L) | Decision | APR ID | Status |
|---|---|---|---|---|---|---|---|---|
| CR-001 | Stage 3 decisions: answers to the 36 blocking R1 questions (+ 5 non-blocking: Q-118, Q-160, Q-228, Q-253, Q-268); CAND-01..20 accepted or merged (new FR-PLT-016, FR-ORD-026, FR-QR-017, FR-POS-016; BR-BIL-012, BR-SYN-019..021; NFR-L10N-003, NFR-SEC-007, NFR-PRIV-003); FR-BIL-011 P0-conditional → P1; go-live gates G-TAX/G-LEGAL/G-SITE/G-ACCT | Product owner (user) | 2026-12-21 | See [open-questions](open-questions.md) answer log and [requirements catalog](../04-requirements/README.md#candidate-requirements-decided-at-stage-3--approve-cr-001) | M | Approved (applied to Draft v0.1 before baselining) | APR-002 | Closed |
| CR-002 | Phase 2 progress tracking: WBS D-02..D-05 status, APR-007 entry, *Design* column in the generated traceability matrix (links to the generated design-coverage). No requirement, rule or decision changes. | Claude (Phase 2) | 2026-12-21 | WBS D-02..D-05, approval-log, traceability-matrix | S | Approved | APR-007 | Closed |
| CR-003 | Design alignment from Phase 2 Wave A: CR candidates CR-C01..C25 accepted as proposed (pairing TTL, revoked-device upload, training access to SETUP branches, platform-staff MFA in R1, table→floor, rate precision, QR idle timeout, state transitions, event renames, reserved payment methods, 16 permissions and grants, setting keys, conflict kinds, template kinds, new setting keys, physical names, AC error codes, platform error codes, offline timings and NFR-SEC-008, realtime envelope, QR revoke wording). CR-C10 and CR-C25 accepted pending G-TAX. | Product owner (user) | 2026-12-21 | scope-and-mvp, FR-BIL, FR-CAT, FR-CFG, FR-DIN, FR-IAM, FR-KIT, FR-ORD, FR-ORG, FR-PAY, FR-PLT, FR-POS, FR-PRC, FR-QR, FR-SYN, non-functional, permissions-matrix, conceptual-erd, state-machines, architecture-overview, data-flow, multi-tenancy-and-config, offline-and-sync, realtime, security-architecture, app-and-screen-inventory, edge-cases, ADR-008-uuidv7-idempotency, ADR-009-money-snapshots-append-only, ADR-012-authentication-devices-pin, ADR-013-configuration-entitlements, requirements README (NFR-SEC-008); design contracts (API permissions, seed, cfg DDL kinds) | M | Approved | APR-007 | Closed — Baseline v1.1 |
| CR-004 | Phase 2 Wave B progress tracking: WBS D-06..D-08 status, APR-008 entry, *Test cases* column in the generated traceability matrix (counts the D-08 test cases per requirement). No requirement, rule or decision changes. | Claude (Phase 2) | 2026-12-21 | WBS D-06..D-08, approval-log, traceability-matrix | S | Approved | APR-008 | Closed |
| CR-005 | Design alignment from Phase 2 Wave B: CR candidates CR-C26..C35 accepted as proposed (platform error code `DUPLICATE_ENTITY` and context codes `VARIANT_REQUIRED`, `DISCOUNT_EXCEEDS_AMOUNT`, `ORDER_DISCOUNT_ALREADY_APPLIED`; 4 setting keys; missing operations for platform users, brand assets, catalog diff, template preview and test print, service-charge waiver, check write-off with the new permission `billing.check.write_off`, and the edge-agent local console; AC renumbering; R1 examples in R2/R3-only ACs; waiter-payment invoice series; call waiter before a session; guest tokens revoked on transfer; shift hand-over acknowledgement; clarifications). CR-C31 accepted pending G-TAX. | Product owner (user) | 2026-12-21 | FR-AUD, FR-BIL, FR-CFG, FR-CSH, FR-DIN, FR-IAM, FR-KIT, FR-ORD, FR-ORG, FR-PLT, FR-POS, FR-PRC, FR-QR, FR-SYN, FR-TKW, FR-WTR, business-rules, permissions-matrix, architecture-overview, app-and-screen-inventory, edge-cases; design contracts (API, events, edge-agent AsyncAPI, sync protocol, DDL `ord.service_request` and `bil.check`, seed), wireframes, prototype notes, test cases | M | Approved | APR-008 | Closed — Baseline v1.2 |
| CR-006 | Phase 2 Wave C progress tracking: WBS D-09..D-12 status and D-01 note (pilot discovery kit ready), WBS §2 sizes re-estimated from the design (D-12, replaces the [Assumption R-405] sizes), APR-009 entry, roadmap MS-2 status. No requirement, rule or decision changes. | Claude (Phase 2) | 2026-12-21 | WBS §1 D-01, D-09..D-12; WBS §2 sizes; approval-log; roadmap-and-releases | S | Approved | APR-009 | Closed |
| CR-007 | Design alignment from Phase 2 Wave C: CR candidates CR-C36..C51 accepted as proposed (per-printer throughput and fire-to-print targets; regulator notification steps; OSC measurement rules; privacy-notice placement; G-ACCT pass rule; migration role; agent release stages; idempotency retention; PostgreSQL 18 verification; ADR-011 no sticky sessions; region RPO via cross-region backup replication; PIN reset after device loss and 6-digit manager PIN; LAN segmentation as a G-SITE condition; security limits; owner MFA in R1) | Product owner (user) | 2026-12-21 | FR-IAM, FR-ORG, FR-PLT, FR-QR, non-functional, requirements catalog, permissions-matrix, scope-and-mvp, ADR-011, ADR-012, security-architecture, deployment-and-infrastructure, tech-stack, operational-workflows, delivery-lifecycle, approval-log, roadmap, WBS, site-survey and release checklists, app-and-screen-inventory; design contracts (API: 5 MFA operations and new error codes, event `iam.user.mfa_changed`, DDL `iam.mfa_factor`, `iam.mfa_recovery_code`, `iam.login_challenge`, role `app_migrator`, seed permission `iam.user.reset_mfa`), wireframes, test cases, threat model, DR design, design-baseline ([candidates](../13-detailed-design/README.md#wave-c-candidates-raised-with-apr-009)) | M | Approved | APR-009 | Closed — Baseline v1.3 |

## 4. Document versioning

| Version | Meaning | Who can change it | How |
|---|---|---|---|
| **v0.x** (Draft) | Work in progress, not approved | Document owner | Direct edits; minor bump per review round (v0.1 → v0.2) |
| **v1.0** (Baseline) | First approved baseline | Nobody without a CR | Set at approval (APR entry) |
| **v1.1, v1.2 …** (Minor) | Approved CR that adds or clarifies without changing approved behavior or architecture (e.g. new P2 requirement, clarified AC) | Document owner after CR approval | CR + APR entry |
| **v2.0** (Major) | Approved CR that changes approved behavior, scope of a release, data model, API contract or an accepted ADR | Document owner after CR approval | CR + APR entry; downstream impact plan required |

Each document's header shows its current version. Every document carries a short change history once it is baselined:

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.0 | YYYY-MM-DD | Baseline | APR-nnn |

**Initial baseline (2026-12-21).** Every document in `docs/` moved from Draft v0.1 to **Baseline v1.0** under APR-002; the stage 3 decisions were applied as CR-001 before the version was set. That shared history is recorded here once instead of in each file. Per-document change-history tables start with the first change request after the baseline.
