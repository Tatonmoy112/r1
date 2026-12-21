# ADR-001 — Modular monolith (NestJS) with a separate worker process

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [ADR index](README.md) · [bounded-contexts](../06-domain-model/bounded-contexts.md) · [architecture-overview](../07-architecture/architecture-overview.md)

| Field | Value |
|---|---|
| Status | **Accepted** (Baseline v1.0, 2026-12-21, APR-002) |
| Date | 2026-12-21 |
| Deciders | Product owner, Tech lead — accepted by the product owner via APR-002; the appointed tech lead re-confirms at Phase 2 kickoff |
| Supersedes / Superseded by | — |

## Context
The platform has 17 bounded contexts ([bounded-contexts](../06-domain-model/bounded-contexts.md)) and six channel apps. The hardest business operations cross contexts and need strong consistency: submitting an order means pricing it and writing the order plus outbox in one transaction, and settling a check means a payment that moves check, order and shift state. The team is small and building a first release for a casual-dining pilot (D4). Guideline §9 asks for an architecture that fits the project's size and avoids overengineering.

## Decision drivers
- Transactional consistency for orders and money: NFR-REL-001, NFR-REL-002, FR-ORD-002, FR-PAY-008.
- Maintainability with clear module boundaries: NFR-MAINT-002.
- Operating cost and team size (one deployable is simpler to run, observe and debug).
- Scale horizon NFR-SCAL-001/002, which one scaled-out service plus a DB can meet.
- The ability to extract a context later without rewriting it.

## Considered options
| Option | Pros | Cons |
|---|---|---|
| **A. Modular monolith + worker** (one codebase, `api` and `worker` entrypoints) | One DB transaction across contexts where needed; simple deploy and tracing; boundaries enforced in code; cheap | Discipline is needed to keep boundaries; a context can only scale with the whole API |
| B. Microservices per context | Independent deploy and scale; team autonomy | Distributed transactions or sagas for every order/payment; much more ops (service mesh, versioning, tracing); slower to deliver R1 |
| C. Classic layered monolith (no context boundaries) | Fastest at first | Turns into a big ball of mud; duplicated business logic, which the vision forbids |

## Decision
Adopt **A**. One NestJS application with **one NestJS module per bounded context**, deployed as two process types from the same image:
- **`api`**: HTTP + WebSocket gateway. Horizontally scaled and stateless; sessions live in Valkey.
- **`worker`**: outbox relay, BullMQ consumers (kitchen ticket creation, notifications, projections, gateway reconciliation, report exports, scheduled jobs).

Boundary rules:
1. A context exposes only `public/` (application services, DTOs, event types).
2. No cross-context table access. Each context owns a PostgreSQL schema namespace (`ordering.*`, `billing.*`, …).
3. Cross-context side effects go through domain events ([ADR-010](ADR-010-outbox-domain-events.md)).
4. Synchronous cross-context calls are allowed only to public application services and only inside the caller's transaction when consistency requires it (e.g. Ordering → Pricing calculation, which is pure; Billing → Ordering status update via event).

## Consequences
- **Positive:** fewer moving parts for R1; ACID where money is involved; one trace per request; extraction path kept (a context whose only coupling is events and public services can move to its own service).
- **Negative:** one large deploy unit; a bad deploy affects all contexts, mitigated by staged rollout and fast rollback ([deployment-and-infrastructure](../07-architecture/deployment-and-infrastructure.md)).
- **Risks:** boundary erosion over time (mitigated by the fitness functions below); a hot context such as Reporting can steal resources (mitigated by the read replica and moving heavy jobs to the worker).

## Verification / fitness functions
- CI fails if any import crosses a context except through `public/` (ESLint boundaries / dependency-cruiser rule). Tracks NFR-MAINT-002.
- CI fails if any SQL in context X references schema Y (migration lint plus a grep-based check).
- Architecture test: every event published has a registered schema and at least one consumer test.
- Operational: p95 order-submit latency stays within NFR-PERF-002 at the NFR-SCAL-002 peak in k6 tests. If it does not, and profiling shows one context dominates, raise an extraction ADR.

## Related
[ADR-002](ADR-002-nestjs-typescript-backend.md) · [ADR-003](ADR-003-postgresql-multitenancy-rls.md) · [ADR-010](ADR-010-outbox-domain-events.md) · [data-flow](../07-architecture/data-flow.md)
