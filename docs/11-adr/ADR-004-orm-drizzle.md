# ADR-004 — Drizzle ORM + SQL migrations

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [ADR index](README.md) · [ADR-003](ADR-003-postgresql-multitenancy-rls.md) · [tech-stack](../08-tech-stack/tech-stack.md)

| Field | Value |
|---|---|
| Status | **Accepted** (Baseline v1.0, 2026-12-21, APR-002) |
| Date | 2026-12-21 |
| Deciders | Tech lead, Database architect — accepted by the product owner via APR-002; the appointed tech lead re-confirms at Phase 2 kickoff |

## Context
Data access must support: per-transaction `SET LOCAL` for RLS ([ADR-003](ADR-003-postgresql-multitenancy-rls.md)); explicit transaction boundaries across contexts (order + outbox); `SELECT … FOR UPDATE` and optimistic version checks (FR-ORD-019); partitioned tables; RLS policies, check constraints and triggers in migrations; and reviewable SQL.

## Decision drivers
ADR-003 · FR-ORD-019 · NFR-REL-001/002 · NFR-MAINT-001 · reviewable migrations (guideline §10).

## Considered options
| Option | Pros | Cons |
|---|---|---|
| **A. Drizzle ORM + drizzle-kit (SQL migrations)** | SQL-like typed queries; easy raw SQL; transactions are plain callbacks where `SET LOCAL` is trivial; migrations are SQL files we can hand-edit (RLS, partitions); no separate engine binary | **1.0 still in RC as of 2026-12-21** [Verify]; smaller ecosystem than Prisma |
| B. Prisma | Mature DX and tooling; large community | RLS needs workarounds (extensions or interactive transactions for `SET LOCAL`); query engine abstraction; less control over generated SQL; partition and RLS DDL handled outside the schema file |
| C. TypeORM | Familiar in the NestJS ecosystem | Weaker type safety; known migration and relations pitfalls; maintenance concerns [Verify] |
| D. MikroORM | Unit of work, good typing | Heavier abstraction; smaller community |
| E. Kysely (query builder only) | Excellent typing, very explicit | No schema/migration tooling of its own |

## Decision
**A. Drizzle ORM** with **drizzle-kit-generated SQL migrations that are reviewed and committed**. Hand-written SQL migrations are allowed for RLS policies, partitions, triggers and data backfills.

Rules:
1. Drizzle is used **only inside each context's `infrastructure/` repositories**. Application and domain layers never import it. This keeps a future ORM swap contained.
2. Every unit of work runs as `db.transaction(async tx => { await tx.execute(sql\`SET LOCAL app.tenant_id = …\`); … })` through one shared `withTenantTx()` helper. Direct `db.*` calls outside the helper fail lint.
3. Version pinning: adopt **Drizzle 1.0 GA** if it is released before stage 4. Otherwise pin the latest stable 0.x and record a planned upgrade CR (R-350).
4. Migrations are forward-only in production. Each has a tested rollback plan (restore or compensating migration) per the [release-checklist](../12-project-management/templates/release-checklist.md).

## Consequences
- **Positive:** full control over SQL and RLS; light runtime; types generated from the schema.
- **Negative:** fewer batteries included (no built-in seeding UI); the team must write more SQL.
- **Risks:** pre-1.0 churn (R-350). Mitigation: repository isolation and version pinning.

## Verification / fitness functions
- A lint rule bans importing `drizzle-orm` outside `**/infrastructure/**`.
- An integration test confirms `withTenantTx` sets and clears tenant context (pairs with the ADR-003 pooling test).
- Every migration runs against a Testcontainers PostgreSQL 18 in CI, upgrading from the previous release snapshot.
- Revisit trigger: if two or more blocking Drizzle defects hit during R1, write a superseding ADR (fallback: Kysely + a SQL migration tool).

## Related
[ADR-003](ADR-003-postgresql-multitenancy-rls.md) · [ADR-009](ADR-009-money-snapshots-append-only.md) · [ADR-010](ADR-010-outbox-domain-events.md)
