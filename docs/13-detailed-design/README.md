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
| — | *(none yet)* | | | |
