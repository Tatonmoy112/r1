# Template — Test Case

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [test-strategy](../../10-quality/test-strategy.md), [edge-cases](../../10-quality/edge-cases.md), [traceability-matrix](../traceability-matrix.md)

Every field is mandatory (guideline §17). Test cases are written in **stage 2 (Document)** before code. Automated tests include the TC ID in their name.

---

### TC-<AREA>-<FR#>-<nn> — <Objective in one line>

| Field | Value |
|---|---|
| Test case ID | TC-<AREA>-<FR#>-<nn> |
| Associated requirement ID(s) | FR-…, NFR-… |
| Linked edge case(s) | EC-… (or "none") |
| Test objective | What this test proves |
| Test level | Unit · Integration · Contract · E2E · Offline · Idempotency · Concurrency · Security · Performance · Accessibility · Localization · Hardware · UAT |
| Technique | Positive · Negative · Boundary · Equivalence partition · State transition · Decision table · Exploratory |
| Preconditions | System state, configuration, permissions, device/network state |
| Test data | Synthetic data set / fixture name (no real PII) |
| Execution steps | 1. … 2. … 3. … |
| Expected result | Observable outcome, including state, persisted records, events, audit entries, UI message |
| Actual result | Filled at execution |
| Priority | P0 · P1 · P2 |
| Severity if failed | S1 · S2 · S3 · S4 |
| Status | Not run · Pass · Fail · Blocked · Quarantined (with defect ID) |
| Automation status | Automated (path) · To automate · Manual by design |
| Environment | Local · CI · Test · Staging · Hardware lab · Pilot |
| Last run | YYYY-MM-DD, build/version |
