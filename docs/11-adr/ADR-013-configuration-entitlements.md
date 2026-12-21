# ADR-013 — Hierarchical configuration & entitlement resolution

> Status: Baseline v1.1 · Lifecycle stage: 2 — Document · Related: [ADR index](README.md) · [multi-tenancy-and-config](../07-architecture/multi-tenancy-and-config.md) · [FR-CFG](../04-requirements/functional/FR-CFG.md) · [FR-PLT](../04-requirements/functional/FR-PLT.md)

| Field | Value |
|---|---|
| Status | **Accepted** (Baseline v1.0, 2026-12-21, APR-002) |
| Date | 2026-12-21 |
| Deciders | Product owner, Tech lead — accepted by the product owner via APR-002; the appointed tech lead re-confirms at Phase 2 kickoff |

## Context
"One product, configured per client" is the business model. Five different concepts must not be mixed (demo plan §6.2, kept):

| Concept | Question it answers | Owner |
|---|---|---|
| **Entitlement** | Has the tenant *purchased* this module/channel, and within what limits? | Platform (PLT) |
| **Enablement / configuration** | Is it *switched on and set up* for this brand/branch/channel/device? | Tenant admins (CFG) |
| **Permission** | May *this user* perform *this action* here? | IAM |
| **Business rule parameter** | What threshold/policy applies (e.g. discount > 15% needs approval)? | CFG, consumed by domain |
| **Device configuration** | Which printer, station and role mode does this device use? | ORG/CFG |

Settings vary by level: platform defaults, plan, tenant, brand, branch, channel and device. Some must be lockable (e.g. a chain locks prices centrally). Changes must be auditable and safe for running transactions (FR-CFG-014).

## Decision drivers
FR-CFG-001…014 · FR-PLT-003/005/006/007/008 · FR-IAM-005 · FR-SYN-010 · NFR-SEC-001.

## Considered options
| Option | Pros | Cons |
|---|---|---|
| **A. Typed setting registry + per-level values + deterministic resolver + cached effective snapshot per branch/device** | Explicit; lockable; explainable ("value X comes from Brand"); can be shipped to offline devices as one versioned blob | Registry upkeep for every new setting |
| B. Free-form JSON config per tenant | Fast to start | No types, no validation, no override rules, no explanation; drifts |
| C. Feature-flag SaaS (LaunchDarkly etc.) | Rich targeting UI | Built for releases, not business configuration or entitlements; cost; data residency; no offline snapshot |

## Decision
**A.**

**1. Setting registry** (code, `packages/domain/config`): each `SettingDefinition` has `key` (e.g. `ordering.acceptance_mode`), `type` + zod schema, `default`, `allowedLevels` (where it may be set), `lockableAtLevels`, `requiresEntitlement?` (module key), `dependsOn?` (other settings or modules, FR-CFG-006), `sensitivity` (audit level), `offlineRelevant` (included in device snapshot) and `effectiveTiming` (`immediate` | `nextBusinessDay` | `scheduled`).

**2. Storage:** `setting_values(tenant_id, level, scope_id, key, value jsonb, locked bool, version, valid_from, changed_by, reason)`. History is append-only for audit (FR-CFG-007).

**3. Resolution algorithm** (pure function in `packages/domain`, same on server and devices):
```
order = [PLATFORM, PLAN, TENANT, BRAND, BRANCH, CHANNEL, DEVICE]   // most general → most specific
effective = definition.default; source = PLATFORM
for level in order:
    v = valueAt(level, scope)                    // scope chain derived from the device/branch/brand context
    if v exists and level ∈ definition.allowedLevels:
        effective = v.value; source = level
    if v exists and v.locked: break              // lower levels cannot override a lock
if definition.requiresEntitlement and not entitled(tenant, module): effective = DISABLED; source = ENTITLEMENT
return { value: effective, source, version }
```

**4. Entitlements:** `effectiveEntitlements(tenant) = plan.modules ∪ addOns − suspensions`, plus limits (branches, devices, users) (FR-PLT-005). **Entitlement always caps configuration**: a branch cannot enable a module the tenant is not entitled to. Limits are checked transactionally at create time (FR-PLT-006). Expiry follows FR-PLT-007: grace period, then restricted mode. Data stays intact and read and export keep working [Proposed].

**5. Enforcement points:**
- **Backend:** the request pipeline checks entitlement and enablement for the target module, channel and branch **before** the permission check ([ADR-002](ADR-002-nestjs-typescript-backend.md)). Hiding UI is never sufficient (demo-plan §6.2, kept).
- **Frontends** read the effective config only to shape the UI.

**6. Distribution:** a per-branch **effective-config snapshot** (versioned hash) is cached in Valkey, invalidated on change via an outbox event, and synced to devices and the edge agent (FR-SYN-010). Offline devices operate on the last snapshot.

**7. Safe changes (FR-CFG-014):**
- Disabling a channel or module stops **new** sessions and orders immediately and lets in-flight transactions finish. Examples: open dining sessions can still be billed, and pending gateway payments still reconcile.
- The admin sees a drain report.

**8. Templates** (FR-CFG-010, FR-PLT-012): a business template is a named bundle of setting values applied at tenant or brand level on onboarding. It is a starting point, not a live link.

## Consequences
- **Positive:** explainable configuration ("why is QR auto-accept on?" answered from source level), safe offline snapshots, a clean entitlement/permission split.
- **Negative:** every new setting needs a registry entry and tests.
- **Risks:** configuration sprawl. Mitigation: settings need a requirement ID in the registry metadata, and unused settings are reviewed each release.

## Verification / fitness functions
- Unit tests of the resolver: override order, locks, `allowedLevels`, entitlement cap, dependency validation. The same fixtures run on server and browser.
- An API test calls a disabled-module endpoint with a fully-permitted user: `403 MODULE_NOT_ENABLED` / `403 NOT_ENTITLED` ([architecture-overview §7.1](../07-architecture/architecture-overview.md)).
- Drain test: disable QR during an open session. Existing guests can still request the bill, and new scans are blocked.
- Snapshot test: a config change reaches online devices within 10 s [Proposed] and offline devices on reconnect.

## Related
[ADR-003](ADR-003-postgresql-multitenancy-rls.md) · [ADR-007](ADR-007-offline-edge-agent.md) · [ADR-012](ADR-012-authentication-devices-pin.md) · [10-tenant-onboarding-and-configuration](../05-workflows/10-tenant-onboarding-and-configuration.md)

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C20/C21 error codes aligned to the platform catalog | CR-003 / APR-007 |
