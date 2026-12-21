# PLT — Platform & subscription (schema `plt`)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · DDL: [sql/010_plt.sql](sql/010_plt.sql) · Related: [FR-PLT](../../04-requirements/functional/FR-PLT.md), [FR-IAM](../../04-requirements/functional/FR-IAM.md) (FR-IAM-012), [business-rules](../../04-requirements/business-rules.md) (BR-PLT), [conceptual-erd §4.1](../../06-domain-model/conceptual-erd.md), [ADR-003](../../11-adr/ADR-003-postgresql-multitenancy-rls.md), [design-conventions](../design-conventions.md)

`plt` holds the tenant registry and everything the platform sells and controls for a tenant: plans, subscriptions, entitlements, usage counters, support access, and the platform's own users. It is an **anchor** context: every other context may FK to `plt.tenant`.

## 1. ERD

```mermaid
erDiagram
  TENANT ||--o{ SUBSCRIPTION : holds
  PLAN ||--o{ PLAN_VERSION : "versioned as"
  PLAN_VERSION ||--o{ PLAN_VERSION_FEATURE : includes
  FEATURE ||--o{ PLAN_VERSION_FEATURE : "included in"
  PLAN_VERSION ||--o{ SUBSCRIPTION : "sold as"
  TENANT ||--o{ ENTITLEMENT_OVERRIDE : "granted"
  FEATURE ||--o{ ENTITLEMENT_OVERRIDE : overrides
  TENANT ||--o{ ENTITLEMENT_SNAPSHOT : "resolved as"
  SUBSCRIPTION ||--o{ ENTITLEMENT_SNAPSHOT : "basis of"
  TENANT ||--o{ TENANT_USAGE_COUNTER : counts
  FEATURE ||--o{ TENANT_USAGE_COUNTER : "limit key"
  TENANT ||--o{ SUPPORT_ACCESS_GRANT : approves
  PLATFORM_USER ||--o{ SUPPORT_ACCESS_GRANT : requests
  PLATFORM_USER ||--o{ PLATFORM_MFA_FACTOR : enrols
  PLATFORM_USER ||--o{ PLATFORM_SESSION : opens
  PLATFORM_USER ||--o{ ENTITLEMENT_OVERRIDE : creates
```

## 2. Tables

| Table | Tenant-scoped | Mutability | Purpose |
|---|---|---|---|
| `plt.tenant` | root (id = tenant) · RLS `tenant_self` | mutable | Tenant registry: slug, legal/trade name, country, currency, time zone, locale, optional BIN, status |
| `plt.feature` | PLATFORM-GLOBAL | seeded | Entitlement keys: modules, channels, limits |
| `plt.plan` | PLATFORM-GLOBAL | mutable | Package catalog |
| `plt.plan_version` | PLATFORM-GLOBAL | immutable once published | Plan content: trial days, list prices |
| `plt.plan_version_feature` | PLATFORM-GLOBAL | immutable once published | Features and limit values in a plan version |
| `plt.subscription` | tenant · RLS | mutable (platform only) | Tenant's subscription and state |
| `plt.entitlement_override` | tenant · RLS | mutable (platform only) | Per-tenant grant/revoke/limit delta with reason and expiry |
| `plt.entitlement_snapshot` | tenant · RLS | **append-only** | Versioned resolved entitlements |
| `plt.tenant_usage_counter` | tenant · RLS | mutable | Active counts per LIMIT key, row-locked for atomic limit checks |
| `plt.support_access_grant` | tenant · RLS | mutable | Time-boxed, tenant-approved support access |
| `plt.platform_user` | PLATFORM-GLOBAL | mutable | Platform staff (separate realm) |
| `plt.platform_mfa_factor` | PLATFORM-GLOBAL | mutable | TOTP/WebAuthn factors of platform users |
| `plt.platform_session` | PLATFORM-GLOBAL | mutable | Platform-console sessions |

**Platform-global tables and why.** Each one carries the `PLATFORM-GLOBAL:` marker in its table comment.
- `plt.tenant` is the root of tenancy. It still has RLS: a runtime session sees only its own row.
- `plt.feature`, `plt.plan`, `plt.plan_version` and `plt.plan_version_feature` are the catalog the platform sells. It is the same for every tenant.
- `plt.platform_user`, `plt.platform_mfa_factor` and `plt.platform_session` hold platform staff. They belong to no tenant (BR-IAM-016).

`app_runtime` and `app_readonly` have **no** privileges on the three platform-user tables.

## 3. Mapping from the conceptual model

| Conceptual (§4.1) | Physical | Note |
|---|---|---|
| TENANT | `plt.tenant` | `timezone` → `time_zone`; adds `slug`, `trade_name`, `default_locale`, `status_before_suspension`, `slug_locked_at` |
| PLAN (`limits` json) | `plt.plan` + `plt.plan_version` + `plt.plan_version_feature` | The JSON is split into rows so that plans are versioned (BR-PLT-005) and limits are typed |
| SUBSCRIPTION (`start_date`/`end_date`) | `plt.subscription` | `timestamptz` periods; adds term, trial and grace ends, and billing basis (Q-168) |
| ENTITLEMENT | `plt.entitlement_snapshot` (resolved) + `plt.entitlement_override` (inputs) | Plan features are the base, overrides are the inputs, the snapshot is the result. Add-ons (FR-PLT-008) are R2 and get their own table then. |
| SUPPORT_ACCESS_GRANT | `plt.support_access_grant` | |
| (FR-IAM-012 platform users) | `plt.platform_user`, `plt.platform_mfa_factor`, `plt.platform_session` | Kept in `plt`, not `iam`, so the two realms share no table |

## 4. Design notes

- **Tenant lookup before a tenant context exists.**
  - Login resolves the tenant from the admin subdomain or tenant code through `plt.resolve_tenant_by_slug(slug)`. This is a `SECURITY DEFINER` function owned by `app_platform` that returns only `tenant_id` and `status`. The API then runs `SET LOCAL app.tenant_id`.
  - The migration that creates the function must keep `alter function … owner to app_platform`. An owner without `BYPASSRLS` would see no rows under FORCE RLS.
- **Least-privilege grants.** `app_runtime` reads every tenant-scoped `plt` table and may write only:
  - the `plt.tenant` profile columns: legal and trade name, locale, BIN, time zone. Status, slug and suspension stay platform-only;
  - `plt.tenant_usage_counter`, for atomic limit checks;
  - the decision columns of `plt.support_access_grant`.

  Subscriptions, overrides and entitlement snapshots are written only by `app_platform`. A compromised tenant session cannot raise its own entitlements.
- **Entitlement resolution.** Every subscription or override change inserts a new `entitlement_snapshot` with `snapshot_version + 1` in the same transaction and emits the EntitlementsChanged event (named in D-04). Consumers cache the latest version, and the event invalidates the cache within 60 s (FR-PLT-005 AC-3). `valid_until` tells the worker when to recompute, for example when an override expires.
- **Limit checks (BR-PLT-008).** Creating a branch, device or user runs `SELECT … FOR UPDATE` on the `tenant_usage_counter` row for that key, compares it with the snapshot limit, inserts the entity and increments the counter, all in one transaction. Two requests for the last slot therefore serialise (FR-PLT-006 AC-2).
- **Restricted mode.**
  - A SUSPENDED tenant is in restricted mode: read-only admin, exports, and settling open sessions for `platform.suspension_grace_minutes`. The API enforces this from `plt.tenant.status`.
  - Subscription EXPIRED gives the same restricted mode after the next business-day close (BR-PLT-009). The CFG draining job applies it.
  - No data is ever changed by either (BR-PLT-003).
- **Support access.** A support user works as `app_runtime`, with `app.tenant_id` set and a validated grant: approved, not expired, branch in scope, and READ_WRITE for any mutation. Every request carries `supportGrantId` into the audit entry (FR-AUD-006). Platform staff have no other path to tenant rows (BR-PLT-012).
- **Training/go-live state (FR-PLT-016)** lives on `org.branch.operating_mode`, not in `plt`. See [org](org.md) §4. `plt.tenant.slug_locked_at` is set at the first go-live.

## 5. Service-enforced invariants

| # | Invariant | Rule |
|---|---|---|
| SI-PLT-01 | Reserved slugs (`www`, `api`, `admin`, `edge`, `app`, …) are rejected | BR-PLT-002 |
| SI-PLT-02 | `slug_locked_at` is set when the tenant's first branch goes LIVE. The trigger enforces immutability from then on. | BR-PLT-002 |
| SI-PLT-03 | Tenant creation, subscription, OWNER user and first snapshot are created in one transaction | FR-PLT-001 |
| SI-PLT-04 | A PUBLISHED or RETIRED `plan_version` and its features are never edited; changes create a new version | BR-PLT-005 |
| SI-PLT-05 | `plan_version_feature.limit_value` is set only for LIMIT features. A plan must pass the plan-level dependency rules (FR-CFG-006). | FR-PLT-003 AC-2 |
| SI-PLT-06 | Subscription transitions follow TRIAL → ACTIVE → PAST_DUE → GRACE → EXPIRED / CANCELLED, and each writes a new snapshot in the same transaction | BR-PLT-006 |
| SI-PLT-07 | Snapshot versions are contiguous per tenant; only `app_platform` writes them | BR-PLT-007 |
| SI-PLT-08 | `tenant_usage_counter.used_count` equals the active (non-deactivated) entities. It changes only in the same transaction as the create or deactivate, under the row lock. | BR-PLT-008 |
| SI-PLT-09 | A support grant is requested only with `platform.support.request_access`, and approved only by a tenant user holding `tenant.support_access.approve` | FR-PLT-011 |
| SI-PLT-10 | An emergency grant needs a PLATFORM_SUPER_ADMIN requester and a second, different platform approver, and notifies the owner immediately (`owner_notified_at`) | BR-PLT-013 |
| SI-PLT-11 | `support_access_grant.branch_ids` belong to the tenant. Requests after `expires_at` are rejected even before the expiry job runs. | FR-PLT-011 AC-3 |
| SI-PLT-12 | In restricted mode (SUSPENDED or EXPIRED), writes are rejected except settling open dining sessions within the grace window | BR-PLT-003, BR-PLT-004 |
| SI-PLT-13 | Platform users: lockout after 5 failures, and MFA verified before any console action | FR-IAM-012, BR-IAM-011 |

## 6. Indexes, retention and partitioning

| Table | Indexes beyond PK/unique | Retention | Partitioning |
|---|---|---|---|
| `tenant` | `uq_tenant_slug` | Life of tenant + offboarding (FR-PLT-014, R3) | none |
| `plan_version` | `uq_plan_version_one_published` (partial) | forever | none |
| `subscription` | `uq_subscription_live` (partial: one live per tenant) | Life of tenant | none |
| `entitlement_override` | `ix_entitlement_override_active` (partial) | Life of tenant | none |
| `entitlement_snapshot` | `uq_entitlement_snapshot_version` | Keep latest 50 versions per tenant; older ones are archived by an `app_platform` job (needs a retention exception to the append-only trigger, decided in retention-and-partitioning) | none |
| `support_access_grant` | `ix_support_access_grant_active` (partial) | 6 years (audit evidence, same as AUD) | none |
| `platform_session` | `uq_platform_session_token`, `ix_platform_session_user` | 90 days after expiry | none |
