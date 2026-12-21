# Template — Audit Finding

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [delivery-lifecycle](../delivery-lifecycle.md) (stage 6 Audit, stage 7 Correct), [risk-register](../risk-register.md)

Use one record per finding from stage 6 (Audit). Every finding must end as **Fixed** (verified by a re-test) or **Accepted risk** (product-owner approval recorded). Findings are never closed informally.

---

### AF-<nnn> — <Short title>

| Field | Value |
|---|---|
| Finding ID | AF-<nnn> |
| Date / auditor | YYYY-MM-DD / role |
| Audit type | Code review · Security · Tenancy/isolation · Financial correctness · Dependency/license · Accessibility · Doc-vs-code drift · Performance |
| Scope | PR / release / component |
| Related IDs | FR/NFR/BR/EC/ADR IDs |
| Location | File/line, endpoint, screen |
| Description | What is wrong and the evidence |
| Impact | What could happen (who, how bad) |
| Severity | S1 Critical · S2 Major · S3 Minor · S4 Trivial ([test-strategy §7](../../10-quality/test-strategy.md#7-defect-classification)) |
| Recommendation | Proposed fix |
| Owner | Role / person |
| Resolution | Fixed (commit, regression TC ID) · Accepted risk (R-ID, APR-ID) · Spec change (CR-ID) |
| Re-test | TC IDs, result, date |
| Status | Open · In progress · Fixed – awaiting re-test · Closed · Accepted risk |
