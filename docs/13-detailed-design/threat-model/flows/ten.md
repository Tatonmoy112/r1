# Threat model — Tenant onboarding and isolation (TEN)

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [threat model](../README.md), [abuse cases](../abuse-cases.md), [security-architecture](../../../07-architecture/security-architecture.md), [ADR-003](../../../11-adr/ADR-003-postgresql-multitenancy-rls.md), [rls-policies](../../data-model/rls-policies.md), [FR-PLT](../../../04-requirements/functional/FR-PLT.md), [TC-PLT](../../test-cases/TC-PLT.md), [TC-SEC](../../test-cases/TC-SEC.md)

**FRs in scope:** FR-PLT-001, FR-PLT-002, FR-PLT-003, FR-PLT-004, FR-PLT-005, FR-PLT-006, FR-PLT-007, FR-PLT-012, FR-PLT-016, FR-ORG-001, FR-ORG-002, FR-AUD-001, FR-AUD-005, FR-CFG-010

The platform creates a tenant, its subscription and owner; the owner sets up brands and branches with the onboarding wizard, trains in TRAINING mode and goes live. All tenants share one database: the tenant comes from credentials only, and RLS (enabled and forced, `tenant_id = core.current_tenant()`, fail-closed) isolates every tenant table.

## Data flow

```mermaid
flowchart LR
  subgraph INET["Internet: untrusted"]
    TA["Tenant A users"]
    TB["Tenant B users"]
    PU["Platform operator"]
  end
  subgraph CLOUD["Cloud VPC: trusted"]
    API["API: tenant from credentials"]
    PLT["Platform module"]
    POOL["Runtime pool: app_runtime"]
    PPOOL["Platform pool: app_platform"]
    DB[("Shared PostgreSQL, RLS forced")]
    CACHE["CDN and cache"]
  end
  TA --> API
  TB --> API
  TA --> CACHE
  PU --> PLT
  API -->|"SET LOCAL tenant"| POOL
  POOL --> DB
  PLT --> PPOOL
  PPOOL --> DB
```

## Assets and entry points

- **Assets:** tenant records, subscriptions and entitlements (`plt.tenant`); every tenant-scoped table; the runtime and platform database roles; idempotency records (`core.idempotency_record`); outbox and realtime fan-out (`core.outbox_event`); cached public responses; training-mode data.
- **Entry points:** `plt_createTenant`, `plt_suspendTenant`, `plt_changeSubscription`, `plt_createEntitlementOverride`, `org_createBranch`, `org_goLive`, `org_purgeTrainingData`, `cfg_applyBusinessTemplate`, every tenant API operation, realtime rooms.

## Threats

| THR | STRIDE | Threat | Entry point / asset | L | I | Risk | Controls | Residual | Verified by |
|---|---|---|---|---|---|---|---|---|---|
| THR-TEN-01 | S | A request claims another tenant through a header, subdomain or body field | any tenant operation | M | H | High | Tenant resolved from credentials only; every query filtered to the caller's tenant (BR-IAM-007); RLS fail-closed (ADR-003, NFR-SEC-001) | Low | TC-NFR-SEC-001-01, TC-IAM-005-04 |
| THR-TEN-02 | S | Someone other than the platform creates tenants | `plt_createTenant` | L | M | Low | `plt_createTenant` is a platform-realm operation (BR-IAM-016); the support role cannot create tenants; creation is atomic and idempotent (FR-PLT-001) | Low | TC-PLT-001-04 |
| THR-TEN-03 | T | A pooled connection keeps the previous request's tenant and writes into the wrong tenant | `app_runtime` pool | L | H | Medium | Tenant set with SET LOCAL per transaction; RLS enabled and forced, fail-closed without a tenant (ADR-003) | Low: tracked as R-353 | TC-NFR-SEC-001-02, TC-IAM-005-05 |
| THR-TEN-04 | T | Training-mode data leaks into legal reports or uses real invoice numbers | `org_goLive` · `org_purgeTrainingData` | L | M | Low | Training records never appear in sales, VAT or Z reports and never consume legal numbers (BR-PLT-018) | Low | TC-PLT-016-01, TC-PLT-016-02 |
| THR-TEN-05 | R | A tenant disputes a subscription or entitlement change | `plt_changeSubscription` · `plt_createEntitlementOverride` | L | M | Low | Subscription changes audited and entitlements recomputed (FR-PLT-004, BR-PLT-006) | Low | TC-PLT-004-03 |
| THR-TEN-06 | I | Tenant B reads tenant A's data through API IDs, cached responses or realtime | tenant tables · cache · realtime | M | H | High | RLS (NFR-SEC-001); 404 on foreign IDs; cache keys per tenant and branch; room isolation | Low | TC-NFR-SEC-001-01, TC-NFR-SEC-001-52, TC-NFR-SEC-001-55 |
| THR-TEN-07 | I | A reused idempotency key returns another tenant's stored response | `core.idempotency_record` | L | M | Low | Idempotency records scoped by tenant and caller (ADR-008) | Low | TC-NFR-SEC-001-54 |
| THR-TEN-08 | D | One tenant's load starves the shared database for the others | shared database | M | M | Medium | Per-tenant rate limits and export caps (NFR-SEC-006); tenant-leading indexes | Medium: shared-database contention remains; tracked as R-358 | TC-NFR-SEC-006-54, TC-NFR-SEC-006-01 |
| THR-TEN-09 | D | Suspension or expiry destroys or alters tenant data | `plt_suspendTenant` | L | H | Medium | Suspension and expiry never delete or alter data (BR-PLT-003); expiry closes channels only at day close (BR-PLT-009) | Low | TC-PLT-007-03, TC-PLT-002-04 |
| THR-TEN-10 | E | A race creates more branches or devices than the plan allows | `org_createBranch` · `org_createDevice` | M | L | Low | Limit checks are atomic (BR-PLT-008) | Low | TC-PLT-006-02, TC-PLT-006-01 |
| THR-TEN-11 | E | A branch goes live without passing its checks | `org_goLive` | L | M | Low | Go-live needs dependency validation and a completed test order (BR-PLT-014) | Low | TC-PLT-016-03 |
