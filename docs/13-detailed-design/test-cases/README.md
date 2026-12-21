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
Test cases: 914 in 23 files · R1 P0/P1 ACs covered: 614/614 · R1 edge cases covered: 61/61 · R1 NFRs covered: 40/40.

| Area | File | R1 P0/P1 FRs | ACs | ACs covered | Test cases |
|---|---|---|---|---|---|
| AUD | [TC-AUD.md](TC-AUD.md) | 5 | 10 | 10 | 15 |
| BIL | [TC-BIL.md](TC-BIL.md) | 10 | 32 | 32 | 39 |
| CAT | [TC-CAT.md](TC-CAT.md) | 10 | 26 | 26 | 44 |
| CFG | [TC-CFG.md](TC-CFG.md) | 13 | 30 | 30 | 40 |
| CSH | [TC-CSH.md](TC-CSH.md) | 8 | 26 | 26 | 32 |
| CUS | [TC-CUS.md](TC-CUS.md) | 3 | 6 | 6 | 12 |
| DIN | [TC-DIN.md](TC-DIN.md) | 9 | 26 | 26 | 39 |
| IAM | [TC-IAM.md](TC-IAM.md) | 11 | 32 | 32 | 49 |
| INT | [TC-INT.md](TC-INT.md) | 2 | 7 | 7 | 11 |
| KIT | [TC-KIT.md](TC-KIT.md) | 12 | 38 | 38 | 61 |
| NTF | [TC-NTF.md](TC-NTF.md) | 1 | 3 | 3 | 5 |
| ORD | [TC-ORD.md](TC-ORD.md) | 24 | 77 | 77 | 104 |
| ORG | [TC-ORG.md](TC-ORG.md) | 10 | 26 | 26 | 44 |
| PAY | [TC-PAY.md](TC-PAY.md) | 9 | 32 | 32 | 37 |
| PLT | [TC-PLT.md](TC-PLT.md) | 10 | 31 | 31 | 46 |
| POS | [TC-POS.md](TC-POS.md) | 14 | 35 | 35 | 46 |
| PRC | [TC-PRC.md](TC-PRC.md) | 10 | 33 | 33 | 51 |
| QR | [TC-QR.md](TC-QR.md) | 14 | 41 | 41 | 49 |
| RPT | [TC-RPT.md](TC-RPT.md) | 10 | 20 | 20 | 21 |
| SYN | [TC-SYN.md](TC-SYN.md) | 12 | 44 | 44 | 74 |
| TKW | [TC-TKW.md](TC-TKW.md) | 6 | 13 | 13 | 19 |
| WTR | [TC-WTR.md](TC-WTR.md) | 12 | 26 | 26 | 28 |
| NFR | [TC-NFR.md](TC-NFR.md) | 40 NFRs | — | 40 | 48 |
<!-- test-coverage:end -->
