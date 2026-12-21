# Physical Data Model (D-02)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · Related: [design-conventions](../design-conventions.md), [conceptual-erd](../../06-domain-model/conceptual-erd.md), [state-machines](../../06-domain-model/state-machines.md), [ADR-003](../../11-adr/ADR-003-postgresql-multitenancy-rls.md), [ADR-009](../../11-adr/ADR-009-money-snapshots-append-only.md)

PostgreSQL 18, one schema per bounded context ([design-conventions §1](../design-conventions.md)). The DDL in [sql/](sql/) is the source of truth. It loads in file order and is validated on every QA run, together with [tests/](tests/). The [data dictionary](data-dictionary.md) is generated from it.

## Context documents
Each context has one document. It contains:
- the ERD (mermaid);
- design notes and the mapping from the conceptual model;
- **service-enforced invariants**: rules the database cannot enforce;
- that context's index plan, retention and partitioning rows.

| Schema | Context(s) | DDL | Document |
|---|---|---|---|
| `core` | shared | [000_foundation.sql](sql/000_foundation.sql) | this page §Foundation |
| *(filled as contexts are added)* | | | |

Cross-cutting summaries:
- [rls-policies](rls-policies.md): tenant isolation and the platform-global allowlist.
- [index-plan](index-plan.md)
- [retention-and-partitioning](retention-and-partitioning.md)

## Foundation (`core`)
| Object | Purpose |
|---|---|
| Roles `app_runtime`, `app_platform` (BYPASSRLS), `app_readonly` | Least privilege; RLS applies to runtime and readonly |
| `core.current_tenant()` / `core.current_branch()` | Tenant/branch context from `SET LOCAL app.tenant_id` / `app.branch_id`; fail-closed |
| Domains `i18n_text`, `money_minor`, `currency_code`, `percent`, `channel`, `fulfillment_type` | Shared value types |
| `core.touch_updated_at()`, `core.forbid_update_delete()` | Triggers for `updated_at` and append-only tables |
| `core.outbox_event`, `core.outbox_dead_letter` | Transactional outbox and dead letters (ADR-010, CAND-10) |
| `core.idempotency_record` | Idempotency-Key store, ≥ 72 h (ADR-008, CAND-18) |
