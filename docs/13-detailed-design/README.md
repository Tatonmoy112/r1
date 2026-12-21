# 13 — Detailed Design (Phase 2)

> Status: Wave A approved (APR-007) · Wave B approved (APR-008) · Wave C approved (APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [roadmap](../12-project-management/roadmap-and-releases.md), [WBS §1](../12-project-management/wbs-and-mvp-backlog.md), [delivery-lifecycle](../12-project-management/delivery-lifecycle.md), [design-conventions](design-conventions.md)

Phase 2 turns the baseline (v1.0, APR-002; v1.1 with CR-003; v1.2 with CR-005; v1.3 with CR-007) into **build-ready contracts** for R1. It is delivered in three waves, each reviewed as one pull request and approved in the [approval-log](../12-project-management/approval-log.md):

| Wave | Work packages | Approval | Status |
|---|---|---|---|
| **A — Core contracts** | D-02 [data model](data-model/README.md) · D-03 [API](api/api-guide.md) · D-04 [events](events/event-catalog.md) · D-05 [offline sync protocol](sync/offline-sync-protocol.md) | APR-007 | **Approved** 2026-12-21 (PR #1) |
| **B — Experience & tests** | D-06 [UX flows and wireframes](ux/README.md), [HTML prototypes](prototypes/index.html) · D-07 [design-system package](design-system-package.md) · D-08 [R1 test cases](test-cases/README.md) | APR-008 | **Approved** 2026-12-21 (PR #2) |
| **C — Operability & readiness** | D-09 [infra & CI/CD](infra/README.md) · D-10 [hardware lab](hardware-lab.md) · D-11 [threat model](threat-model/README.md) · [pilot discovery kit](pilot-discovery-kit/README.md) · D-12 [design baseline](design-baseline.md) | APR-009 | **Approved** 2026-12-21 (PR #3) |

**Rules:**
- The baseline is not changed silently. A gap or conflict found here becomes a **CR candidate**, listed below and decided at the wave's approval.
- Wave A's candidates CR-C01..C25 were **accepted as proposed** with APR-007 and are applied to the baseline as CR-003 (Baseline v1.1). CR-C10 and CR-C25 stay subject to G-TAX.
- Wave B's candidates CR-C26..C35 were **accepted as proposed** with APR-008 and are applied as CR-005 (Baseline v1.2). CR-C31 stays subject to G-TAX.
- Wave C's candidates CR-C36..C51 were **accepted as proposed** with APR-009 and are applied as CR-007 (Baseline v1.3).
- Scope is R1. R2+ appears only as a reserved extension point.

## How to validate
From `tools/doc-qa`: `npm ci`, then `npm run qa`. This runs:
- docs QA and mermaid checks;
- the PostgreSQL DDL plus RLS tests in PGlite;
- the OpenAPI build and Redocly lint;
- JSON Schema compilation with example validation;
- AsyncAPI validation;
- design coverage: every R1 FR is implemented by a table, operation, event or protocol section, or is listed under coverage exceptions; every operationId and event named in the design docs exists;
- UX coverage: every R1 screen has exactly one wireframe in the agreed format; every ID it names exists; the prototypes cover the core flows, name real screens, FRs and operations, use no remote resources and pass HTML validation;
- test coverage: every acceptance criterion of every R1 P0/P1 FR, every R1 edge case and every R1 NFR has a test case in the template fields;
- contrast: every declared design-token pair meets WCAG contrast;
- threat coverage: every R1 flow file names each STRIDE letter (or justifies N/A), every threat has a rating, controls that cite real IDs and an existing verifying test case, and every R1 FR is in a flow's scope;
- DoR: every WBS §2 feature meets the feature-level Definition of Ready, or the failure is a listed [DoR exception](design-baseline.md#dor-exceptions).

`npm run gen` regenerates the derived files: [data dictionary](data-model/data-dictionary.md), [RLS policies](data-model/rls-policies.md), [index plan](data-model/index-plan.md), `api/openapi.yaml` and the generated parts of the [API guide](api/api-guide.md) and [event catalog](events/event-catalog.md), [design coverage](design-coverage.md), the coverage sections of [ux/](ux/README.md) and [test-cases/](test-cases/README.md), the contrast table in the [design-system package](design-system-package.md), the coverage section of the [threat model](threat-model/README.md), the [DoR report](dor-report.md), and the *Design* and *Test cases* columns of the [traceability matrix](../12-project-management/traceability-matrix.md).

## Wave A at a glance
| Artefact | Size |
|---|---|
| Data model | 17 schemas, 175 tables (all tenant tables RLS-forced), 5 SQL test files |
| API | 446 operations in 17 files, 232 context error codes |
| Events | 154 event types (JSON Schema, each with a validated example) |
| Offline sync | Protocol (13 sections, 10 sequence diagrams, 26-row conflict matrix), AsyncAPI for the edge agent, 20 sync operations |
| Coverage | 217 / 217 R1 FRs (214 by artefacts, 3 UI-only exceptions) |

## Wave B at a glance
| Artefact | Size |
|---|---|
| Screen flows | 7 app flows + the table-05 cross-channel scenario (mermaid) |
| Wireframes | 88 / 88 R1 screens (platform 7, back office 34, POS 21, waiter 10, KDS/expo 5, QR 8, edge 3); R2+ screens listed per app |
| Prototypes | 5 clickable offline flows (POS, waiter, KDS/expo, QR, back office), 43 R1 screens, EN/বাংলা, 3 densities, annotations |
| Design-system package | `packages/ui` layout, tokens and density, theming contract with contrast guard, component API list, a11y checklist; 30 token pairs pass contrast |
| Test cases | 914 TCs in 23 files: 614 / 614 R1 P0/P1 ACs, 61 / 61 R1 edge cases, 40 / 40 R1 NFRs; all 26 sync-conflict rows |

## Wave C at a glance
| Artefact | Size |
|---|---|
| Infra & CI/CD (D-09) | 8 design documents and 6 runbooks: AWS accounts and environments, network and runtime, Terraform module map, GitHub Actions with OIDC (no stored keys), secret inventory without values, observability with 38 alerts mapped to NFR targets, backup/restore/DR, edge-agent appliance |
| Hardware lab (D-10) | Bill of materials for the R1 hardware matrix (prices to be quoted), lab topology, certification procedures P1–P8 per device class, result record, supported-hardware governance |
| Threat model (D-11) | 11 R1 flows, 128 STRIDE threats (32 High before controls, 2 High after), abuse cases for 7 adversaries, security test plan; 33 new security test cases in [TC-SEC](test-cases/TC-SEC.md) |
| Pilot discovery kit | 2-day visit agenda, interview guides for 6 roles, peak observation sheets, OSC-01..12 baseline forms, G-TAX / G-LEGAL / G-ACCT question packs |
| Design baseline (D-12) | [DoR report](dor-report.md): 36 / 36 R1 features ready (4 listed exceptions); WBS re-estimated from the design; decisions and residual risks for APR-009 |
| Test cases (after CR-005 and TC-SEC) | 963 TCs in 24 files: 615 / 615 ACs, 61 / 61 edge cases, 40 / 40 NFRs |

## Contents
| Artefact | Purpose |
|---|---|
| [design-conventions](design-conventions.md) | Rules shared by every artefact: schemas, types, RLS, naming, API and event conventions |
| [data-model/](data-model/README.md) | PostgreSQL DDL per bounded context, ERDs, RLS, index plan, retention, generated data dictionary |
| [api/](api/api-guide.md) | OpenAPI 3.1 contract (`openapi.yaml` is generated from `openapi.root.yaml` + `paths/`), error catalog |
| [events/](events/event-catalog.md) | Domain event envelope + per-event JSON Schemas, catalog of producers/consumers |
| [sync/](sync/offline-sync-protocol.md) | Offline command envelope, replay/conflict protocol, edge-agent AsyncAPI |
| [design-coverage](design-coverage.md) | Generated: R1 FR → tables, operations, events, protocol sections |
| [ux/](ux/README.md) | D-06 screen flows and wireframes for every R1 screen |
| [prototypes/](prototypes/index.html) | D-06 clickable HTML prototypes of the core flows (open from disk) |
| [design-system-package](design-system-package.md) | D-07 build specification of `packages/ui` |
| [test-cases/](test-cases/README.md) | D-08 R1 test cases, one file per requirement area (plus D-11 security cases in TC-SEC) |
| [infra/](infra/README.md) | D-09 environments, network and runtime, Terraform, CI/CD, secrets, observability, backup/DR, edge-agent appliance, runbooks |
| [hardware-lab](hardware-lab.md) | D-10 lab bill of materials, topology and certification procedures |
| [threat-model/](threat-model/README.md) | D-11 STRIDE threat model per R1 flow, abuse cases, security test plan |
| [pilot-discovery-kit/](pilot-discovery-kit/README.md) | Q-109 pilot visit kit: interviews, observation, OSC baselines, gate question packs |
| [design-baseline](design-baseline.md) | D-12 design baseline review: DoR result and exceptions, WBS re-estimate, APR-009 decisions, residual risks, Phase 3 entry |
| [dor-report](dor-report.md) | Generated: Definition of Ready per R1 feature |

## Coverage exceptions
R1 FRs that no data-model, API or event artefact implements, with the reason. The UI-only FRs are designed in Wave B (wireframes, prototypes, design-system package) and have test cases.

| FR | Reason |
|---|---|
| FR-POS-009 | UI-only: keyboard shortcuts and touch layout of the POS app. Designed in Wave B: shortcuts and touch layout in the [POS wireframes](ux/wireframes/pos.md) shared frame and the POS prototype; density in [D-07](design-system-package.md#3-density-modes). |
| FR-WTR-012 | UI-only / NFR: the waiter app is an installable PWA (manifest, service worker, ADR-006). Screens in the [waiter wireframes](ux/wireframes/wtr.md); manifest and service-worker build in D-09 (Wave C). |
| FR-INT-003 | UI-only: keyboard-wedge barcode input is read by the POS app and looked up in the cached device catalog (`cat_getDeviceCatalog`, barcode field); no server operation is needed. |

## CR candidates found during Phase 2

**Decision (2026-12-21, APR-007):** the product owner accepted all candidates CR-C01..C25 as proposed. They are applied to the baseline as **CR-003** (Baseline v1.1, see [change-control](../12-project-management/change-control.md#3-cr-log)). CR-C10 and CR-C25 are accepted **pending G-TAX** (APR-003): the text is marked [Pending G-TAX].

| # | Finding | Affected baseline items | Proposed change | Wave |
|---|---|---|---|---|
| CR-C01 | Device pairing-code lifetime conflicts: [security-architecture](../07-architecture/security-architecture.md) says 10 min, BR-ORG-008 / FR-ORG-007 say 15 min | BR-ORG-008, FR-ORG-007, security-architecture | Use **15 min** everywhere (the DDL uses 15) | A |
| CR-C02 | BR-ORG-011 says a revoked credential is "never accepted again", but the device must still upload its outbox before wiping | BR-ORG-011, FR-ORG-009 | Reword: a revoked credential is accepted **only** for the final outbox upload and wipe confirmation, until `wiped_at` is set | A |
| CR-C03 | BR-ORG-002 hides a SETUP branch from customer channels, so staff cannot practise QR/kiosk ordering in training mode (FR-PLT-016) | BR-ORG-002, FR-PLT-016 | Allow paired devices and staff-preview QR codes to reach a SETUP + TRAINING branch; public customers still blocked | A |
| CR-C04 | Platform-staff MFA timing conflicts: FR-IAM-012 implies R1, BR-IAM-013 says R2 | FR-IAM-012, BR-IAM-013 | Require MFA for platform staff in **R1**; tenant-user MFA stays R2 (FR-IAM-009). The DDL already requires it. | A |
| CR-C05 | The conceptual ERD places every table inside a zone; physically a table belongs to a floor and its zone is optional (same floor) | conceptual-erd §4.1 | Clarify the ERD note | A |
| CR-C06 | Tax-rate precision is stated three ways: FR-PRC (basis points), ADR-009 (`numeric(9,4)`), design-conventions (`numeric(6,3)`) | FR-PRC, ADR-009 | Use `numeric(6,3)` percent (e.g. `5.000`), as in the DDL; align FR-PRC and ADR-009 wording | A |
| CR-C07 | QR guest-token idle timeout: 30 min in FR-QR-005 / ADR-012 vs about 3 h in security-architecture | FR-QR-005, ADR-012, security-architecture | Keep **30 min idle**, token ends when the session settles; fix security-architecture | A |
| CR-C08 | `state-machines.md` lacks transitions the flows need: fulfillment READY→PENDING (un-ready) and PENDING→COLLECTED (early hand-over), service request ACKNOWLEDGED→CANCELLED. FR-ORD-023 lists a stored kitchen status (incl. PARTIALLY_READY) that the state machine derives. | state-machines, FR-ORD-023 | Add the three transitions; state that kitchen status is derived, as the DDL does | A |
| CR-C09 | Baseline payment/refund event names use the `billing.` prefix (mixed with `payments.refund.approved`); conventions require the owning context | event names in FR-PAY, data-flow | Rename to `payments.*`, listed in the event catalog §Renames (D-04) | A |
| CR-C10 | Invoice-numbering details that need tax-advisor confirmation: sub-series suffix `-S<n>` after a lost counter, fiscal-year label in the prefix, one cloud-numbered credit-note series per branch, offline duplicate numbers stored *flagged* (review item) rather than rejected | FR-BIL-005, Q-116, G-TAX | Confirm at **G-TAX** (APR-003); the DDL supports all four | A |
| CR-C11 | Payment methods COD, GIFT_CARD and CARD_INTEGRATED appear in FR-PAY but not in the canonical `payment_method` enum | FR-PAY, design-conventions §1.6 | Add them to the enum by CR before R2/R3 (not R1) | A |
| CR-C12 | Permissions matrix vs FRs: `catalog.view`, `catalog.import`, `catalog.export` used in FR-CAT §5 are missing from the matrix; matrix gives `catalog.publish` to BRANCH_MANAGER (FR-CAT does not); matrix gives ORG_ADMIN `audit.log.export` and `reports.export` (FRs do not). Platform role → permission mapping is code, not data. | permissions-matrix, FR-CAT, FR-AUD, FR-RPT | Add the 3 catalog permissions; decide the 3 grants (the seed currently follows matrix for publish, FRs for exports); matrix §2.10 says platform mapping is code | A |
| CR-C13 | Setting keys in baseline prose differ from the registry: offline-and-sync §8 (`sync.offline.*` camelCase, `allowRefunds`, manual-MFS flag) and multi-tenancy §4.2 (`ordering.qr.mode`/`ORDER_ENABLED`, `billing.serviceCharge.percent`, `kitchen.ticketAging`, `payment.timing.<channel>`) | offline-and-sync §8, multi-tenancy-and-config §4.2 | Rename to the registry keys in [seed](data-model/seed.md) (`offline.*`, `channel.qr.mode`=`ORDER`, service charge as a pricing charge rule, `payments.mfs_manual_offline_allowed`, …) | A |
| CR-C14 | FR-SYN-009 conflict kinds are incomplete: replay also meets REVOKED_ACTOR, SESSION_CONFLICT, NUMBER_COLLISION, SHIFT_RECONCILIATION | FR-SYN-009 | Add the four kinds (the DDL and D-05 use them) | A |
| CR-C15 | FR-CFG-009 document-template kinds lack CREDIT_NOTE (Mushak 6.7) and TEST print; FR-CFG lists theme as a setting but it is owned by the brand | FR-CFG-009, FR-CFG | Add the two kinds; state theme lives on `org.brand.theme` | A |
| CR-C16 | Defaults the design had to propose (marked [Proposed] in the seed): order acceptance timeout 5 min, service-request escalation 120 s, ready escalation 3 min, cash rounding 0, SUPERVISOR/BRANCH_MANAGER discount limits 0 until set at onboarding, per-check maximum manual discount amount (new key), `retention.*` and `training.retention_days` (new keys) | FR-CFG-008, FR-PRC, NFR-AUD-001 | Confirm with the pilot client at onboarding (site survey); add the new keys to FR-CFG-008 | A |
| CR-C17 | Conceptual names replaced physically: ORDER_NUMBER_RANGE → `syn.number_lease`; FR-KIT `round_no` → `fire_no`; R1 has no payment-to-check allocation (one payment pays one check; allocation and gateway tables are R2) | conceptual-erd, FR-KIT, FR-PAY | Update conceptual-erd and FR-KIT naming; note the R2 allocation | A |
| CR-C18 | Further event renames to the owning-context prefix: `ordering.session.*`, `ordering.table.*`, `ordering.service_request.*` → `dining.*`; `kitchen.item.ready` → `kitchen.item.readied`; `kitchen.pickup.collected` → `fulfillment.pickup.collected`; `TenantCreated` → `platform.tenant.created`; `organization.table.cleaned` → `dining.table.state_changed` | realtime.md, state-machines, data-flow, FR prose | Update the baseline prose to the catalog names ([event-catalog §6](events/event-catalog.md#6-renames-from-the-baseline), generated from `x-replaces`) | A |
| CR-C19 | Permissions the contract needs that the matrix lacks (the contract uses the nearest existing one for now): `dining.floor.view`, `dining.session.request_bill`, `cash.business_day.open`, `cash.movement.correct`, `billing.invoice_series.manage`, `billing.invoice_number.resolve`, `payments.refund.view`, `customers.data_request.manage`, `pricing.view`, `fulfillment.pickup.view`, `kitchen.print_queue.manage`, `platform.user.manage`, `platform.agent_release.manage` | permissions-matrix | Add them (with Sens/Reason/Ovr flags), then switch the operations to them | A |
| CR-C20 | Error codes in FR acceptance criteria differ from the platform catalog: FR-ORD-002 AC-2 gives 409 for `IDEMPOTENCY_KEY_REUSED` (catalog: 422); FR-DIN-002 AC-4 says `FORBIDDEN` (catalog: `PERMISSION_DENIED`); FR-PLT-006 says `LIMIT_REACHED` where §7.1 implies `NOT_ENTITLED`; several ACs use un-prefixed codes (`CHANNEL_DISABLED`, `MODIFIER_REQUIRED`, `MENU_NOT_ACTIVE`, …) | FR-ORD-002, FR-DIN-002, FR-PLT-006, FR-ORD/QR ACs | Align ACs with the contract: 422; `PERMISSION_DENIED`; `LIMIT_REACHED` (403) = a numeric cap is reached, `NOT_ENTITLED` = the module is not in the plan; keep the existing un-prefixed codes as they are already unique | A |
| CR-C21 | The platform error catalog (architecture-overview §7.1, 8 codes) is extended with `VALIDATION_FAILED`, `UNAUTHENTICATED`, `PERMISSION_DENIED`, `NOT_FOUND`, `RATE_LIMITED`, `SERVICE_UNAVAILABLE`, `INVALID_TRANSITION` | architecture-overview §7.1 | Add them to §7.1 ([api-guide §4.1](api/api-guide.md#41-platform-error-codes)) | A |
| CR-C22 | Offline details: EC-063 says ordering continues past the offline limit, FR-SYN-007 AC-3 blocks new orders without a manager extension (design follows the FR); FR-SYN-002 lacks the 15 s timeout and 30 s hysteresis for returning online; EC-040 wants a REPRINT marker after a paper fault, BR-SYN-008 counts only explicit reprints; no requirement says the agent's TLS key is generated on the agent and never leaves it | EC-063, EC-040, FR-SYN-002, FR-SYN-007, BR-SYN-008, NFR-SEC | Align EC-063 to the FR; add the timings to FR-SYN-002; mark-but-not-count paper-fault reprints; add an NFR-SEC row for agent key custody ([sync protocol §13](sync/offline-sync-protocol.md)) | A |
| CR-C23 | The realtime envelope in realtime.md §3 uses `entity`/`data`; the event envelope uses `aggregate`/`payload` | realtime.md §3 | Update realtime.md to the [envelope](events/envelope.schema.json) | A |
| CR-C24 | QR and kitchen details: FR-QR-001's "revoke" is implemented as regenerating the table's QR token; new setting `kitchen.recall_window_minutes` (FR-KIT-004) and station `output_mode` (FR-KIT-006) were needed | FR-QR-001, FR-KIT-004, FR-KIT-006, FR-CFG-008 | Reword FR-QR-001; add the setting to FR-CFG-008 | A |
| CR-C25 | An equal split is a split tender on one check; a guest who pays one portion gets a payment slip, the one invoice is issued when the check is fully paid | FR-BIL-002, FR-POS-006, Q-116, G-TAX | Confirm with the tax advisor at **G-TAX** that a per-portion slip without its own Mushak 6.3 is acceptable | A |

Resolved in design (no CR needed):
- **Purges of append-only data.** Training-data purge (FR-PLT-016) and retention purges use the audited `app_platform` purge path in `core.forbid_update_delete()` ([design-conventions §1.8](design-conventions.md)).
- **Pre-tenant lookups.** These go through `SECURITY DEFINER` functions owned by `app_platform` (§1.7).
- **TRUNCATE bypassed the append-only trigger** for `app_platform`. Fixed by [990_hardening.sql](data-model/sql/990_hardening.sql) plus structure rules 9–10.
- **Link tables had no removal path** (no DELETE for the app, no end column). `removed_at` added to 7 link tables; convention in §1.4.
- **No generic event-consumer dedupe.** `core.consumer_inbox` added (ADR-010/011).
- **Projections and training data.** `rpt.*` carry no `is_training` because training events are never projected (§1.8 clarified).
- **Payment verification** of manual MFS / offline card payments is its own append-only record (`pay.payment_verification`), not a mutable flag. This is consistent with FR-PAY and needs no CR.
- **Discount reason codes** use the single `aud.reason_code` list (kind DISCOUNT), not a second pricing list.
- **Duplicate guest menu.** Two forks defined it; merged into one `cat_getGuestMenu` that works with a table token or a guest session.
- **Shared headers.** `X-Approval-Token` and `X-Staff-Session` moved to `common.yaml`. The guest token is an HttpOnly cookie (FR-QR-005 AC-3), not a bearer header.
- **Offline flags.** Aligned with offline-and-sync §3: item void and KDS bump are `device`, refund *request* is `lan`, refund execution and payment voids are `online-only`. The sync protocol now names only real operationIds; QA checks this.
- **Event consumers.** Every consumer one context declared is listed on the producer's `x-consumers`, and only names from event-catalog §3 are allowed.
- **Small DDL gaps** found by the API work: `org.dining_table.cleaning_since`, `org.station.output_mode`, print-job kind `DRAWER_KICK`, `ord.order.printed_order_no` (offline number collision), setting `kitchen.recall_window_minutes`.
- **Actor kind.** The event envelope gained `PLATFORM_USER` to match `aud.audit_entry.actor_kind`.
- **Read-only POST.** `prc_quote` is a safe POST (`x-safe`), so it needs no Idempotency-Key.

Still open: Q-170 (PIN unique per branch). Salted PIN hashes cannot be uniqueness-checked by the database. A "yes" answer means name + PIN login, or a keyed index.

### Wave B candidates (decided with APR-008)
**Decision (2026-12-21, APR-008):** the product owner accepted all candidates CR-C26..C35 as proposed. They are applied to the baseline as **CR-005** (Baseline v1.2, see [change-control](../12-project-management/change-control.md#3-cr-log)). CR-C31 is accepted **pending G-TAX** (APR-003).

Found while writing wireframes, prototypes and test cases. Applied with CR-005 (Baseline v1.2); the table keeps the original findings for the record.

| # | Finding | Affected baseline items | Proposed change | Wave |
|---|---|---|---|---|
| CR-C26 | Error codes named in requirements that the contract does not define: `DUPLICATE_ENTITY` (new key, existing client ID; FR-ORD-002, payments too), `VARIANT_REQUIRED` (FR-CAT-004 AC-2), `DISCOUNT_EXCEEDS_AMOUNT` (FR-PRC-008 AC-3); no specific code for a second manual order discount (FR-PRC-008), a pickup time out of range (FR-TKW-003 AC-1), an expired guest token (FR-QR-005) or ordering on a settled session (EC-030) | FR-ORD-002, FR-CAT-004, FR-PRC-008, FR-TKW-003, FR-QR-005, EC-030, api-guide §4 | Add `DUPLICATE_ENTITY` (409) to the platform catalog and `VARIANT_REQUIRED`, `DISCOUNT_EXCEEDS_AMOUNT`, `ORDER_DISCOUNT_ALREADY_APPLIED` (422) to the contexts; state that an expired guest token is 401 `UNAUTHENTICATED`, a settled session is `SESSION_NOT_OPEN` and an out-of-range pickup time is `VALIDATION_FAILED` | B |
| CR-C27 | Settings the requirements use but the registry lacks: QR order value/quantity caps (FR-QR-014 AC-2), service-request rate-limit window (FR-QR-010 AC-2), print default modifiers on KOT (FR-CAT-005 AC-2), open-orders policy at shift close (FR-CSH-006 a/b/c) | FR-CFG-008, seed | Add the four keys to FR-CFG-008 and the seed, defaults [Proposed] until onboarding | B |
| CR-C28 | Operations screens need that the contract lacks: platform-user management (SCR-PLT-009, FR-IAM-012), brand logo/asset upload (SCR-ADM-003), catalog draft-vs-published diff (SCR-ADM-015, FR-CAT-012), template preview and template test print (SCR-ADM-022, FR-CFG-009), waive service charge on a check (FR-PRC-005 AC-3), write-off of an unpaid balance (EC-017), edge-agent local status read and local sign-in (SCR-EDG-001..003, FR-SYN-011/012) | API contract, edge-agent AsyncAPI | Add the operations to plt, org, cat, intg, prc/bil and the agent's local API; until then the wireframes mark them as gaps | B |
| CR-C29 | Acceptance-criteria numbering defects: FR-SYN-009 has two AC-3 (one labelled CAND-17), FR-SYN-008 AC-5 carries a CAND label, FR-IAM-006 lists AC-5 before AC-3 | FR-SYN-008, FR-SYN-009, FR-IAM-006 | Renumber and drop the CAND labels; update the TC *Covers* cells in the same change | B |
| CR-C30 | R1 ACs whose only example is an R2/R3 channel or behaviour: FR-ORD-010 AC-3 (prepaid kiosk refund), FR-ORG-002 AC-2 (online store), FR-CFG-004 AC-1/AC-4 (kiosk, delivery), FR-CFG-008 AC-1 (kiosk prepay), FR-AUD-005 AC-2 (R3 deletion job) | Those FRs | Reword with R1 examples (TCs already test the R1 equivalents); tag the R2/R3 parts with their release | B |
| CR-C31 | A waiter-captured payment that settles a check has no invoice series (series belong to POS registers) | FR-WTR-010, FR-BIL-005, SCR-WTR-009 | Waiter capture only ONLINE or LAN_ONLY; the invoice is numbered from the branch's default register series; state the sub-series number format after a lost counter. Confirm at **G-TAX** with CR-C10 | B |
| CR-C32 | The guest "call waiter" before a dining session exists (staff-seat policy) cannot work: the guest service-request operation needs a session | FR-QR-004 AC-1, FR-DIN-008, SCR-QR-001 | Accept a call-waiter request with the table-token cookie before a session opens (rate-limited) | B |
| CR-C33 | Session transfer: whether the old table's guest tokens are revoked, and which code a guest then gets | BR-QR-002, FR-DIN, `ord_transferSession` | Revoke the old table's guest tokens on transfer; later calls get `SESSION_NOT_OPEN` | B |
| CR-C34 | Shift hand-over policy (b) needs the receiving cashier to acknowledge, but there is no operation | FR-CSH-006, SCR-POS-016 | The receiving cashier confirms with a PIN on the same sheet, recorded as an approval (`iam_createApproval`) | B |
| CR-C35 | Small clarifications: POS favourites are a device-local list in R1 (FR-POS-001); customer lookup is online-only in R1, the phone on the order is matched after sync (FR-POS-008); no manual re-page from expo in R1 (FR-KIT-012); the edge "update channel" is the platform release stage (inventory SCR-EDG-003); PACKER template gets `fulfillment.pickup.collect`; blind-close fields in the cash contract are R2 (FR-CSH-010); `plt_getEntitlements` returns the subscription state, term, trial end and grace (FR-PLT-007); a cross-tenant ID returns the same 404 `NOT_FOUND` as a random ID (EC-025, api-guide §4) | FR-POS-001, FR-POS-008, FR-KIT-012, screen inventory, permissions-matrix, FR-CSH-010, FR-PLT-007, api-guide | Apply as clarifications | B |

Noted, not a CR: TC-KIT-007-03 (auto-fire) depends on Q-200, still open. The QR cart shows a client-side price preview from the shared calculator because guests cannot call `prc_quote`; the server price at submit is authoritative (FR-PRC-014).

### Wave C candidates (raised with APR-009)
**Decision (2026-12-21, APR-009):** the product owner accepted all candidates CR-C36..C51 as proposed. They are applied to the baseline as **CR-007** (Baseline v1.3, see [change-control](../12-project-management/change-control.md#3-cr-log)).

Found while writing the infrastructure design, hardware lab, pilot discovery kit and threat model. Applied with CR-007 (Baseline v1.3); the table keeps the original findings for the record.

| # | Finding | Affected baseline items | Proposed change | Wave |
|---|---|---|---|---|
| CR-C36 | The site-survey checklist asks for 30 KOTs/min per printer, NFR-SCAL-002 asks for 60 orders/min per branch; no per-printer target | NFR-SCAL-002, [site-survey checklist](../12-project-management/templates/site-survey-checklist.md) | State a per-printer throughput target and test both in the [hardware lab](hardware-lab.md#7-open-items-and-cr-candidates) | C |
| CR-C37 | No target for the time from fire to printed KOT | NFR-PERF-003 | Add fire → printed KOT ≤ 5 s p95 at peak | C |
| CR-C38 | Registration or notification to NBR and the data-protection regulator before go-live is not in the release steps | [release-checklist](../12-project-management/templates/release-checklist.md), G-TAX, G-LEGAL | Add the steps if the advisors confirm them ([gate packs](pilot-discovery-kit/gate-packs.md)) | C |
| CR-C39 | OSC measurement rules (tolerance, party-size bands, minimum samples, OSC-02 proxy) are not agreed with the pilot client | [operational-workflows](../03-business-domain/operational-workflows.md) OSC-01..12, Q-110 | Record the rules from [baseline-measurements](pilot-discovery-kit/baseline-measurements.md) once the client agrees | C |
| CR-C40 | Where the privacy notice is shown (QR, takeaway, staff onboarding, BN + EN) is not specified | NFR-PRIV, FR-QR, G-LEGAL | Specify placement and add it to the QR and onboarding screens | C |
| CR-C41 | G-ACCT has no pass rule | APR-006, report definitions | UAT reproduces one real pilot day's totals within ৳1 | C |
| CR-C42 | Deployment names a migration role that `000_foundation.sql` does not define | [deployment §6](../07-architecture/deployment-and-infrastructure.md), `000_foundation.sql` | Add a migration-owner role without BYPASSRLS to the foundation DDL ([infra §9](infra/README.md#9-cr-candidates-raised-with-apr-009-the-baseline-is-not-edited-here)) | C |
| CR-C43 | Agent update channels stable/beta/pinned differ from the contract's CANARY/PILOT/STABLE | Deployment §7, `syn.agent_release` | Use stages CANARY → PILOT → STABLE plus a per-branch hold | C |
| CR-C44 | Idempotency-key retention ≥ 72 h is shorter than the offline window | NFR-REL-002, FR-ORD-002 | State both rules: 72 h online, max offline + 7 days for sync commands | C |
| CR-C45 | PostgreSQL 18 availability on RDS in both regions (with cross-region backup replication) is not verified | [tech-stack](../08-tech-stack/tech-stack.md) | Verify before E0, or pin 17 for the pilot | C |
| CR-C46 | ADR-011 leaves sticky sessions to deployment design | ADR-011 | Record WebSocket-only transport with the Valkey adapter, no sticky sessions | C |
| CR-C47 | RPO ≤ 5 min holds for region loss only with cross-region backup replication | NFR-DR-001 | Approve replication, or accept a 24 h region RPO for the pilot as a risk ([design-baseline §4](design-baseline.md#4-decisions-requested-at-apr-009)) | C |
| CR-C48 | A stolen device holds PIN verifiers that can be guessed offline (THR-DEV-05) | FR-ORG-009, FR-IAM-002, FR-IAM-006 | Force a PIN reset for every user cached on a revoked device; manager PINs ≥ 6 digits | C |
| CR-C49 | Any LAN host can drive printers and the cash drawer (THR-KIT-01) | G-SITE, site-survey checklist, NFR-SEC-007 | Guest Wi-Fi isolated from printers, drawer and agent as a G-SITE condition | C |
| CR-C50 | New security test cases assume limits no requirement states | NFR-SEC-006, NFR-SEC-008, FR-PLT-011 | Add: guest PIN failure cap per session; fresh MFA to enter a support grant; agent refuses downgrade; per-tenant export cap, per-device sync upload rate, outstanding number-lease cap | C |
| CR-C51 | Owner accounts have no MFA in R1 (THR-AUTH-01, THR-ADM-01) | FR-IAM-009 (R2) | Bring owner MFA forward to R1 | C |

Decisions requested with these candidates are listed in [design-baseline §4](design-baseline.md#4-decisions-requested-at-apr-009).
