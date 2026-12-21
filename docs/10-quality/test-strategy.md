# Test Strategy

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [edge-cases](edge-cases.md), [non-functional](../04-requirements/non-functional.md), [delivery-lifecycle](../12-project-management/delivery-lifecycle.md), [dor-dod](../12-project-management/dor-dod.md), [test-case template](../12-project-management/templates/test-case-template.md), [traceability-matrix](../12-project-management/traceability-matrix.md)

## 1. Purpose and principles

This strategy defines **how we prove** that each requirement works before we call it done. It covers lifecycle **stage 5 (Test)** and **stage 8 (Verify)**, and it shapes **stage 2 (Document)**, because test cases are written before code. **[Proposed]**

| # | Principle |
|---|---|
| P1 | **Test-first.** Every FR/NFR in scope for a feature has its test cases (`TC-…`) written and reviewed in stage 2. A feature cannot meet the Definition of Ready without them. |
| P2 | **Traceable.** Every test case references at least one FR/NFR ID and, where relevant, an EC ID. Coverage is reported against the [traceability-matrix](../12-project-management/traceability-matrix.md). |
| P3 | **Money, tenancy and idempotency are never sampled.** Pricing/tax calculation, payment state changes, tenant isolation and duplicate-submission behavior have exhaustive automated tests at unit and integration level. |
| P4 | **Test where the risk is.** The offline/edge-agent path, concurrency, and external callbacks are high-risk and get dedicated suites, not just E2E coverage. |
| P5 | **Automation by default.** Manual tests are kept for exploratory testing, hardware, UAT and usability. |
| P6 | **No real personal data** in any non-production environment. |
| P7 | **A failing P0/P1 test blocks the stage gate.** It is never skipped silently. A quarantined test needs a linked defect and an owner. |

## 2. Test levels (pyramid)

```mermaid
flowchart TB
  UAT["UAT & pilot acceptance (manual, client)"]
  E2E["E2E per app — Playwright (few, critical journeys)"]
  SPEC["Specialised suites — offline/sync, idempotency, concurrency, security, performance, a11y, hardware"]
  CON["Contract tests — OpenAPI, events, gateway adapters"]
  INTG["Integration — NestJS modules + Testcontainers PostgreSQL/Redis"]
  UNIT["Unit — domain logic, calculators, state machines (most tests)"]
  UAT --> E2E --> SPEC --> CON --> INTG --> UNIT
```

| Level | Scope | Tooling **[Proposed]** ([tech-stack](../08-tech-stack/tech-stack.md)) | Runs | Owner |
|---|---|---|---|---|
| **Unit** | Pure domain logic: state machines ([state-machines](../06-domain-model/state-machines.md)), pricing/tax/rounding calculator in `packages/domain`, validation schemas, permission evaluation, configuration resolution | Vitest (or Jest, decided in [tech-stack](../08-tech-stack/tech-stack.md)); property-based tests (fast-check) for money and rounding | Every commit | Developer |
| **Integration** | One bounded context through its application service down to a real PostgreSQL with RLS enabled, plus Redis/BullMQ and the outbox | Testcontainers (PostgreSQL, Redis), NestJS testing module | Every PR | Developer |
| **Contract** | API matches OpenAPI; domain event payload schemas; gateway/SMS adapters against recorded sandbox responses; client SDK generated from OpenAPI compiles against apps | OpenAPI schema validation, consumer-driven contracts for apps ↔ API, schema registry checks for events | Every PR | Developer + Tech lead |
| **E2E** | Critical user journeys per app: admin, ops (POS/waiter/KDS), storefront (QR/online), kiosk | Playwright (multi-browser, mobile viewport emulation, multi-context for multi-device scenarios) | Nightly + pre-release | QA |
| **Offline / sync** | Device outbox, edge-agent LAN relay, replay, dedupe, conflicts, number ranges | Playwright with network emulation + edge-agent test harness + fault injection (cut cloud link, kill agent, clock skew) | Nightly + pre-release | QA + Developer |
| **Idempotency** | Every command endpoint and every external callback: duplicate, out-of-order and concurrent delivery | Integration-level harness that replays each request N times, in parallel, and in shuffled order | Every PR (affected modules) | Developer |
| **Concurrency** | Optimistic versioning on orders/checks/sessions; two actors on the same table/check; last-item availability | Parallel integration tests; deterministic race harness | Every PR (affected modules) | Developer |
| **Security** | SAST, dependency/secret scan, DAST, authorization matrix tests, tenant-isolation tests, token/session tests | Static analysis in CI, dependency audit, secret scanner, OWASP ZAP (DAST) on staging, generated authz tests from [permissions-matrix](../04-requirements/permissions-matrix.md) | SAST/deps every PR; DAST weekly + pre-release | Security + QA |
| **Performance** | Load, stress, spike, soak against NFR targets | k6 scripts; synthetic tenants/branches | Pre-release + monthly | QA/Performance + DevOps |
| **Accessibility** | Customer-facing UIs (QR, online, kiosk) and staff touch UIs | axe-core in Playwright + manual screen-reader/keyboard checks | Every PR (automated), pre-release (manual) | QA + Designer |
| **Localization** | EN/BN strings, Bengali glyph rendering, number/date/currency format, text overflow on receipts and small screens | Pseudo-localization build, visual snapshots, receipt render tests | Every PR (automated), pre-release (manual) | QA |
| **Hardware** | ESC/POS printers (58/80 mm), cash drawer kick, barcode scanner, Android devices, kiosk enclosure | Hardware lab checklist; printer emulator for CI; physical devices for pre-release | Pre-release; on hardware change | QA + DevOps |
| **Exploratory** | Time-boxed charters per feature around ECs | Session notes | Per feature in stage 5 | QA |
| **UAT / pilot** | Real workflows with the pilot casual-dining client on staging, then a controlled live pilot | UAT scripts derived from [workflows](../05-workflows/README.md) | Stage 8 per release | Client + Product owner + QA |
| **Regression** | Full automated suite + risk-based manual regression list | CI pipelines | Every release candidate | QA |

### 2.1 Mandatory specialised coverage (R1)

| Area | What must be proven | Links |
|---|---|---|
| Pricing & tax | Calculation order, inclusive/exclusive VAT, service charge, discount limits, rounding; property tests showing that line totals sum to the check total in every split | FR-PRC-003, 004, 008, 011, 012, 013; FR-BIL-002 |
| Order intake idempotency | Same `idempotency-key` → same result and no second order; different key + same client order ID → rejected as a conflict | FR-ORD-002, NFR-REL-002 |
| Payment exactly-once | Duplicate, late, out-of-order and concurrent gateway callbacks → one capture | FR-PAY-008, NFR-REL-003 |
| Tenant isolation | Every API resource probed with a token from another tenant; RLS tested with the application user and the SQL role directly | NFR-SEC-001, FR-IAM-005 |
| Authorization | Generated test per permission × role template: allowed and denied | FR-IAM-003..006 |
| State machines | Every allowed transition succeeds; every disallowed transition is rejected with a domain error | FR-ORD-004, FR-ORD-022, FR-BIL-001, FR-CSH-005 |
| Offline | 8 h offline simulated session, replay of ≥ 1,000 commands, zero duplicates, conflicts routed to review | NFR-OFF-001, NFR-OFF-002, FR-SYN-003, 008, 009 |
| Kitchen | Ticket per station per round created exactly once; voids and modifications reach KDS and KOT | FR-KIT-001, 005, 011 |
| Invoice numbering (per-register series) | Each register's series is sequential and gap-free online and offline; final Mushak 6.3 printed offline; re-pair resumes from max(cloud, agent, device); unrecoverable counter forces an audited new sub-series; concurrent settles on two registers never collide; one invoice per check | FR-SYN-006, FR-BIL-005, BR-BIL-012 [Confirmed Q-116 · G-TAX] |
| LAN secure context | Agent refuses plain HTTP/WS; certificate valid for `<agent-id>.edge.<platform-domain>` and renewed before expiry; cold offline start from the service-worker cache reaches the agent from the cloud origin; Local Network Access permission granted at pairing and the re-grant flow works after a reset (R-505); router with DNS-rebinding protection is detected by the site-survey probe (R-504) | NFR-SEC-007, [ADR-006](../11-adr/ADR-006-nextjs-frontends-static-pwa.md) [Confirmed Q-357] |
| Offline pricing & payments | Device snapshot wins on replay with a `PRICE_MISMATCH` case and recorded variance; manual MFS offline requires a TrxID and lands on "Payments to verify"; refunds blocked offline | FR-SYN-007, FR-SYN-008 [Confirmed Q-305, Q-209, Q-160] |

## 3. Test-first rule and test case identification

- **When:** test cases are written in **stage 2 (Document)** for the feature, reviewed together with the acceptance criteria, and listed in the feature's Definition of Ready ([dor-dod](../12-project-management/dor-dod.md)). **[Proposed]**
- **ID scheme:** `TC-<AREA>-<FR number>-<nn>`. Example: `TC-ORD-002-03` is the 3rd test case for FR-ORD-002. NFR tests use `TC-NFR-<AREA>-<nnn>-<nn>`, e.g. `TC-NFR-PERF-003-01`. IDs are never reused.
- **Fields** (guideline §17, all mandatory): test case ID · associated requirement ID(s) · linked EC ID(s) · test objective · preconditions · test data · execution steps · expected result · actual result · priority · severity if failed · status · automation status · level · environment · last run (date/build). Template: [test-case-template](../12-project-management/templates/test-case-template.md).
- **Design techniques per FR:** positive, negative, boundary values (e.g. modifier min/max, discount limits, cash denominations), equivalence partitions (channel × fulfillment × payment timing), state-transition tests, decision tables for pricing rules, and every linked EC.
- **Storage:** test case specifications live next to the feature spec during stage 2. Automated tests reference the TC ID in the test name, e.g. `it('TC-ORD-002-03 duplicate key returns original order')`, so the traceability matrix can be generated.

## 4. Environments

| Env | Purpose | Data | Deployed from | Notes |
|---|---|---|---|---|
| Local | Developer loop | Seed scripts | Working branch | Docker Compose: Postgres, Redis, edge-agent simulator, printer emulator |
| CI | Unit, integration, contract, security scans | Ephemeral containers | Every PR | Must stay under the agreed pipeline time budget **[Assumption R-401]** |
| Test/QA | E2E, offline, exploratory | Synthetic seed (rebuildable) | `main` nightly | Network fault injection enabled |
| Staging | Pre-release regression, performance, DAST, UAT | Synthetic production-like volume | Release candidate | Same topology as production; gateway **sandbox** accounts |
| Hardware lab | Printers, drawers, Android tablets, kiosk | Synthetic | Release candidate | Physical branch-LAN replica with the edge agent appliance (Ubuntu mini-PC). R1 set: one Epson TM-T82III/TM-T20III-class and one Xprinter/Rongta-class 80 mm LAN printer, Windows 15.6" touch all-in-one, Android 12+ waiter phone, Android KDS tablet; a consumer router with DNS-rebinding protection on, to test R-504 [Confirmed Q-401 · G-SITE] |
| Pilot (production) | Controlled live pilot | Real (pilot tenant only) | Approved release | Enabled by entitlement/feature flags |

### Test data rules
- **Synthetic Bangladesh data only:** realistic Bangla/English names generated by script, `01X-XXXXXXXX` phone numbers from a reserved fake range, BDT prices, VAT rates taken from configuration fixtures (never hard-coded in tests), Dhaka/Chattogram addresses.
- **No real PII** and no production copies in non-production environments **[Proposed]**. If production data is ever needed to reproduce a defect, it must be irreversibly anonymized and the access approved and audited (FR-AUD-001).
- **Volume profiles** for performance tests: *small café* (1 branch, 3 devices), *pilot casual dining* (1–3 branches, 10–15 devices), *chain* (50 branches) and a *platform horizon* profile sized from NFR-SCAL-001.
- **Payment gateways:** sandbox credentials only, stored in the secrets manager, never in the repository.

## 5. Performance testing

Targets come from [non-functional](../04-requirements/non-functional.md); this strategy fixes only *how* they are measured.

| NFR | Test type | Scenario |
|---|---|---|
| NFR-PERF-001 | Lab + field | QR/online menu first load on a mid-range Android device with network throttling; Lighthouse plus a real-device check |
| NFR-PERF-002 | Load | Order submission at peak branch throughput (NFR-SCAL-002) across N tenants concurrently; p95/p99 latency |
| NFR-PERF-003 | Load | Submit → ticket visible on KDS, measured end to end via timestamps (cloud path and LAN/edge path) |
| NFR-PERF-004 | UI benchmark | POS item tap → cart update on reference hardware |
| NFR-PERF-005 | Load | Standard reports over a 1-month single-branch dataset and a 50-branch consolidated dataset |
| NFR-SCAL-001/002 | Stress / spike | Lunch/dinner spikes (×3 normal load for 15 min); find the breaking point |
| NFR-AVL-001, NFR-OBS-002 | Soak | 24 h steady load: memory, connection pool, queue lag, WebSocket reconnect storms |
| NFR-OFF-002 | Recovery | Reconnect after an 8 h outage with a full outbox: time to drain, server load during replay |

## 6. Entry and exit criteria (lifecycle stages 5 and 8)

### Stage 5 — Test
| | Criteria |
|---|---|
| **Entry** | Stage 4 gate passed (code complete, self-review, matches approved spec); feature deployed to Test env; test cases from stage 2 available; test data seeded; no open build failures |
| **Exit** | 100 % of P0 and P1 test cases executed; all P0/P1 pass; no open S1/S2 defects; P2 failures logged with owner; automated suites green in CI; coverage of domain modules meets NFR-MAINT-001; results recorded per TC ID in the test report |

### Stage 8 — Verify
| | Criteria |
|---|---|
| **Entry** | Stage 7 (Correct) complete; every audit finding fixed or formally accepted as a risk; full regression green on the release candidate in staging |
| **Exit** | Every in-scope FR/NFR shows status *Verified* in the traceability matrix (acceptance criteria → passing TCs); performance and security results meet targets; UAT scripts signed off by the client; Definition of Done met ([dor-dod](../12-project-management/dor-dod.md)); verification record written |

## 7. Defect classification

**Severity** (impact):

| Sev | Definition | Examples |
|---|---|---|
| **S1 Critical** | Financial incorrectness, data loss, cross-tenant exposure, security breach, or a branch unable to take orders/payments | Wrong VAT total; duplicate payment capture; order lost after offline replay; tenant A sees tenant B data |
| **S2 Major** | A core workflow is broken and there is no acceptable workaround | KDS misses voids; split bill fails; shift cannot close |
| **S3 Minor** | Workflow impaired but a workaround exists | Reprint needs two taps more than specified; report filter wrong |
| **S4 Trivial** | Cosmetic | Alignment, typo, non-blocking translation issue |

**Priority** (urgency to fix): **P0** fix before any further release / hotfix; **P1** fix in the current iteration; **P2** fix in a planned iteration; **P3** backlog.
By default an S1 is P0. Severity is never downgraded to pass a gate; a deferral needs product-owner approval recorded as an accepted risk.

## 8. Reporting

| Report | Content | Audience | When |
|---|---|---|---|
| CI dashboard | Pass/fail, flaky list, coverage, scan findings | Developers, Tech lead | Continuous |
| Stage 5 test report | TC results by ID, defects by severity, coverage vs. FR list, residual risk | Tech lead, Product owner | End of stage 5 per feature/release |
| Performance report | NFR target vs. measured, trend, bottlenecks | Architect, DevOps | Pre-release |
| Security report | SAST/DAST/dependency findings and their status | Security, Tech lead | Weekly + pre-release |
| Verification record | Traceability coverage, UAT sign-off, DoD checklist | Product owner, Client | Stage 8 |

## 9. Open items

| Tag | Item |
|---|---|
| [Confirmed Q-401 · G-SITE] | Hardware-lab set defined (section 4); pilot-owned devices found at the site survey are added before go-live. Kiosk hardware remains an R2 question (Q-214). |
| [Open Q-402] | Do SSLCommerz/bKash/Nagad sandboxes support every callback scenario we must test (duplicate, delayed, amount mismatch), or do we need recorded-response simulators? |
| [Assumption R-401] | CI pipeline time budget (≈ 15 min for PR checks) is achievable with parallelised Testcontainers; otherwise integration suites will be split by affected module. |
| [Assumption R-402] | The pilot client provides staff time for UAT (at least 2 sessions per release). |
