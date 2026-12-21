# ADR-003 — PostgreSQL, shared schema with `tenant_id` + Row-Level Security

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [ADR index](README.md) · [multi-tenancy-and-config](../07-architecture/multi-tenancy-and-config.md) · [security-architecture](../07-architecture/security-architecture.md)

| Field | Value |
|---|---|
| Status | **Accepted** (Baseline v1.0, 2026-12-21, APR-002) (PostgreSQL itself is **[Confirmed]** by D2) |
| Date | 2026-12-21 |
| Deciders | Product owner, Tech lead — accepted by the product owner via APR-002; the appointed tech lead re-confirms at Phase 2 kickoff |

## Context
The platform serves many tenants, from a single café to a 100-branch chain. A cross-tenant data leak is the most damaging security failure possible (NFR-SEC-001; demo-plan scenario "client attempts to access another client's data"). Tenants must be isolated without one deployment per client (vision: one core product). Branch-level scoping exists inside a tenant, for permissions and data such as orders.

## Decision drivers
NFR-SEC-001 · NFR-SCAL-001 · NFR-PORT-001 · FR-PLT-001 · FR-IAM-004/005 · operating cost.

## Considered options
| Option | Pros | Cons |
|---|---|---|
| **A. Shared DB, shared schema, `tenant_id` column + RLS** | Cheapest to operate; one migration path; cross-tenant platform analytics possible; RLS gives isolation even if app code forgets a filter | Noisy neighbours; tenant export/delete needs care; RLS must be set up correctly with pooled connections |
| B. Schema per tenant | Strong logical isolation; easy per-tenant export | Migrations × N tenants; catalog bloat at hundreds of tenants; pooling complexity |
| C. Database per tenant | Strongest isolation; per-tenant restore | Highest cost and ops; hard platform reporting; slow onboarding |

## Decision
**A**, with defence in depth:
1. **Every tenant-owned table** has `tenant_id uuid NOT NULL`. Most operational tables also carry `branch_id`. Composite indexes lead with `tenant_id`.
2. **RLS enabled and forced** (`ENABLE` + `FORCE ROW LEVEL SECURITY`) on every tenant-owned table, with a policy like:
   `USING (tenant_id = current_setting('app.tenant_id')::uuid) WITH CHECK (tenant_id = current_setting('app.tenant_id')::uuid)`.
3. **Tenant context per transaction:** the API sets `SET LOCAL app.tenant_id = '<uuid>'` (and `app.branch_ids`, `app.actor_id` for auditing) **inside each transaction**. `SET LOCAL` is reset at commit or rollback, so with **pooled connections** (transaction-mode pooling) the context can never leak to the next borrower. Session-level `SET` is **forbidden**. A request without tenant context runs with `app.tenant_id` unset, the policy cast fails, and the query is denied.
4. **Database roles:** the application connects as `app_user` (no `BYPASSRLS`, not the table owner). Migrations run as `app_migrator`. Platform-wide jobs (billing, metrics) use a separate `platform_reader` role with explicit, audited queries. Support access to tenant data goes through FR-PLT-011 grants, which set tenant context and write an audit entry.
5. **Application-level filtering is still required.** Repositories always filter by `tenant_id`. RLS is the safety net, not the only control.
6. **Tenant-global reference data** (plans, platform templates) lives in `platform.*` tables without RLS and is read-only to `app_user`.
7. **Growth path:** time-partition the high-volume tables (`orders`, `order_items`, `payments`, `audit_entries`, `outbox`) by month. A very large tenant can later move to a dedicated database (option C for that tenant only) using the same schema.

## Consequences
- **Positive:** isolation enforced by the DB engine; one schema to migrate; low cost.
- **Negative:** every query pays a small policy-evaluation cost; developers must understand `SET LOCAL`.
- **Risks:** misconfigured policy or role (R-353); noisy neighbour (R-358); tenant export/delete must cover every table (FR-PLT-013/014).

## Verification / fitness functions
- **Integration test (Testcontainers):** for every tenant-owned table, inserting with tenant A's context and selecting with tenant B's context returns 0 rows, and a write with a mismatched `tenant_id` is rejected. The test enumerates tables from `information_schema`, so new tables are covered automatically.
- **CI migration lint:** a new table without `tenant_id` + RLS policy fails unless it is on the `platform` allow-list.
- **Startup check:** the app refuses to start if `app_user` has `BYPASSRLS` or owns tables.
- **Pooling test:** two concurrent transactions for different tenants on one pooled connection never see each other's rows.
- **Pen test item** in the release checklist: cross-tenant IDOR attempts (NFR-SEC-001).

## Related
[ADR-004](ADR-004-orm-drizzle.md) · [ADR-012](ADR-012-authentication-devices-pin.md) · [ADR-013](ADR-013-configuration-entitlements.md) · [FR-PLT](../04-requirements/functional/FR-PLT.md)
