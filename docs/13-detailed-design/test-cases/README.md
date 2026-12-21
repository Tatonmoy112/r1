# R1 Test Cases (D-08)

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [test-strategy](../../10-quality/test-strategy.md), [test-case-template](../../12-project-management/templates/test-case-template.md), [edge-cases](../../10-quality/edge-cases.md), [traceability-matrix](../../12-project-management/traceability-matrix.md), [api-guide](../api/api-guide.md), [event-catalog](../events/event-catalog.md), [offline-sync-protocol](../sync/offline-sync-protocol.md)

These are the stage-2 test case specifications for R1 ([test-strategy §3](../../10-quality/test-strategy.md#3-test-first-rule-and-test-case-identification)). They cover:
- every acceptance criterion of every R1 P0/P1 functional requirement;
- every R1 edge case;
- every R1 non-functional requirement with a measurable target.

Automated tests later carry the TC ID in their name, for example `it('TC-ORD-002-03 …')`, so the traceability matrix can count them.

## Files
One file per requirement area: `TC-<AREA>.md`, where AREA is the FR prefix (ORD, DIN, QR, POS, WTR, KIT, TKW, CAT, PRC, BIL, PAY, CSH, CUS, RPT, ORG, PLT, IAM, CFG, AUD, NTF, INT, SYN). NFR tests are in [TC-NFR.md](TC-NFR.md).

## Format (checked by `tools/doc-qa/test-coverage.mjs`)
Inside each file there is one level-3 section per FR, headed `### FR-<AREA>-<nnn> — <title>`, and under it one table with one row per test case. In TC-NFR.md the sections are per NFR.

| Column | Template field(s) | Rules |
|---|---|---|
| TC | Test case ID | `TC-<AREA>-<nnn>-<nn>` (NFR: `TC-NFR-<AREA>-<nnn>-<nn>`). Unique, never reused. |
| Covers | Associated requirement ID(s) | FR ID followed by the AC numbers this TC proves, e.g. `FR-ORD-002 AC-1 AC-3`. Separate several FRs with `;`. NFR rows give the NFR ID. |
| EC | Linked edge case(s) | `EC-nnn` list, or `none` |
| Objective | Test objective | One line: what the test proves |
| Level | Test level | One of: Unit · Integration · Contract · E2E · Offline · Idempotency · Concurrency · Security · Performance · Accessibility · Localization · Hardware · UAT |
| Technique | Technique | Positive · Negative · Boundary · Equivalence · State transition · Decision table · Exploratory |
| Preconditions · data | Preconditions, Test data | State, configuration, permissions, device/network state; a fixture name from the table below |
| Steps | Execution steps | `1. … 2. … 3. …` |
| Expected | Expected result | Observable outcome: HTTP status and error code, persisted state, events, audit entry, UI message |
| Contract | — (traceability) | The operationIds and events exercised, in backticks; `UI-only` for pure UI tests |
| Pri | Priority | P0 / P1 / P2, normally the FR's priority |
| Sev | Severity if failed | S1–S4 ([test-strategy §7](../../10-quality/test-strategy.md#7-defect-classification)) |
| Automation | Automation status | `To automate (<suite>)` (suite: unit, integration, contract, e2e, offline, idem, race, security, perf, a11y, l10n), or `Manual by design` |
| Env | Environment | Local · CI · Test · Staging · Hardware lab · Pilot |

**Execution fields.** The template's execution fields have the same value in every row until the first run. Each file declares them once in its header: *Actual result: — · Status: Not run · Last run: —*. When a TC first runs, its results are recorded in the test run report and the row moves to the full template form.

**Rules**
- Every R1 P0/P1 AC needs at least one TC, and every R1 EC needs at least one TC in the file of one of its linked FRs.
- Negative and boundary cases come from the FR details, the business rules and the error codes in the contract (`x-error-codes`, api-guide §4.1). Error codes must be written exactly as the contract writes them.
- Offline TCs follow the [sync protocol](../sync/offline-sync-protocol.md) conflict matrix and the operations' `x-offline` flags.
- Test data is synthetic only (test-strategy §4, "Test data rules"). Never use real names, phones or credentials.

## Fixtures
Named synthetic data sets. They are built on the seed ([seed.md](../data-model/seed.md)) and the business template CASUAL_DINING v1.

| Fixture | Content |
|---|---|
| `fx-pilot` | One tenant "Tenant A" (synthetic, brand "Test Kitchen"), 1 brand, 1 branch ACTIVE, casual-dining template applied, VAT config from the tax fixture, 2 floors / 12 tables / 3 zones, stations KITCHEN, GRILL, BAR, EXPO, 40 products (EN/BN) with variants, modifier groups and combos, one published menu, staff of each R1 role with PINs, 1 POS register, 2 waiter phones, 2 KDS, 1 edge agent paired |
| `fx-two-tenants` | `fx-pilot` plus a second tenant "Tenant B" with the same shape, for isolation and authorization tests |
| `fx-open-service` | `fx-pilot` with business day OPEN, one shift OPEN, 4 occupied tables with sessions and orders in mixed states (SUBMITTED, ACCEPTED, partly READY, SERVED), one check PARTIALLY_PAID |
| `fx-offline-branch` | `fx-open-service` with the cloud link cut (LAN_ONLY), an invoice-number lease and order-number lease issued, device outboxes empty |
| `fx-device-only` | `fx-offline-branch` with the edge agent also unreachable from one POS device (DEVICE_ONLY) |
| `fx-setup-branch` | A new tenant/branch in SETUP with operating mode TRAINING, no published menu |
| `fx-platform` | Platform users of each platform role, plans and modules, 3 tenants in ACTIVE, SUSPENDED and SETUP states |
| `fx-tax` | Tax configuration fixture: VAT rates and inclusive/exclusive settings from configuration, never hard-coded |
| `fx-volume-pilot` | Volume profile "pilot casual dining" (test-strategy §4) for performance TCs |

## Coverage (generated)
<!-- test-coverage:start -->
_Not generated yet: run `npm run gen` in `tools/doc-qa`._
<!-- test-coverage:end -->
