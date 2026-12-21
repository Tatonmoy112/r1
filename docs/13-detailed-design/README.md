# 13 — Detailed Design (Phase 2)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2) · Related: [roadmap](../12-project-management/roadmap-and-releases.md), [WBS §1](../12-project-management/wbs-and-mvp-backlog.md), [delivery-lifecycle](../12-project-management/delivery-lifecycle.md), [design-conventions](design-conventions.md)

Phase 2 turns Baseline v1.0 (APR-002) into **build-ready contracts** for R1. It is delivered in three waves, each reviewed as one pull request and approved in the [approval-log](../12-project-management/approval-log.md):

| Wave | Work packages | Approval | Status |
|---|---|---|---|
| **A — Core contracts** | D-02 [data model](data-model/README.md) · D-03 [API](api/api-guide.md) · D-04 [events](events/event-catalog.md) · D-05 [offline sync protocol](sync/offline-sync-protocol.md) | APR-007 | In progress |
| B — Experience & tests | D-06 UX flows, wireframes, HTML prototypes · D-07 design-system package · D-08 R1 test cases | APR-008 | Not started |
| C — Operability & readiness | D-09 infra & CI/CD · D-10 hardware lab · D-11 threat model · pilot discovery kit · D-12 design baseline | APR-009 | Not started |

**Rules:**
- The baseline is not changed silently. A gap or conflict found here becomes a **CR candidate**, listed below and decided at the wave's approval.
- Scope is R1. R2+ appears only as a reserved extension point.

## How to validate
From `tools/doc-qa`: `npm ci`, then `npm run qa`. This runs:
- docs QA and mermaid checks;
- the PostgreSQL DDL plus RLS tests in PGlite;
- the OpenAPI build and Redocly lint;
- JSON Schema compilation with example validation;
- AsyncAPI validation.

`npm run gen` regenerates the [data dictionary](data-model/data-dictionary.md) and the traceability matrix.

## Contents
| Artefact | Purpose |
|---|---|
| [design-conventions](design-conventions.md) | Rules shared by every artefact: schemas, types, RLS, naming, API and event conventions |
| [data-model/](data-model/README.md) | PostgreSQL DDL per bounded context, ERDs, RLS, index plan, retention, generated data dictionary |
| [api/](api/api-guide.md) | OpenAPI 3.1 contract (`openapi.yaml` is generated from `openapi.root.yaml` + `paths/`), error catalog |
| [events/](events/event-catalog.md) | Domain event envelope + per-event JSON Schemas, catalog of producers/consumers |
| [sync/](sync/offline-sync-protocol.md) | Offline command envelope, replay/conflict protocol, edge-agent AsyncAPI |

## Coverage exceptions
R1 FRs that no data-model, API or event artefact implements, with the reason. A UI-only FR is covered in Wave B instead.

| FR | Reason |
|---|---|
| — | *(filled at the end of Wave A)* |

## CR candidates found during Phase 2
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

Resolved in design (no CR needed):
- **Purges of append-only data.** Training-data purge (FR-PLT-016) and retention purges use the audited `app_platform` purge path in `core.forbid_update_delete()` ([design-conventions §1.8](design-conventions.md)).
- **Pre-tenant lookups.** These go through `SECURITY DEFINER` functions owned by `app_platform` (§1.7).
- **TRUNCATE bypassed the append-only trigger** for `app_platform`. Fixed by [990_hardening.sql](data-model/sql/990_hardening.sql) plus structure rules 9–10.
- **Link tables had no removal path** (no DELETE for the app, no end column). `removed_at` added to 7 link tables; convention in §1.4.
- **No generic event-consumer dedupe.** `core.consumer_inbox` added (ADR-010/011).
- **Projections and training data.** `rpt.*` carry no `is_training` because training events are never projected (§1.8 clarified).
- **Payment verification** of manual MFS / offline card payments is its own append-only record (`pay.payment_verification`), not a mutable flag. This is consistent with FR-PAY and needs no CR.
- **Discount reason codes** use the single `aud.reason_code` list (kind DISCOUNT), not a second pricing list.

Still open: Q-170 (PIN unique per branch). Salted PIN hashes cannot be uniqueness-checked by the database. A "yes" answer means name + PIN login, or a keyed index.
