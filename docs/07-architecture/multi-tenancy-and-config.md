# Multi-Tenancy & Configuration

> Status: Baseline v1.1 · Lifecycle stage: 2 — Document · Related: [ADR-003](../11-adr/ADR-003-postgresql-multitenancy-rls.md), [ADR-013](../11-adr/ADR-013-configuration-entitlements.md), [FR-PLT](../04-requirements/functional/FR-PLT.md), [FR-CFG](../04-requirements/functional/FR-CFG.md), [security-architecture](security-architecture.md), [architecture-overview](architecture-overview.md)

All content is **[Proposed]** unless tagged.

## 1. Organizational hierarchy

```mermaid
flowchart TB
  P["Platform"] --> T["Tenant (client organization)"]
  T --> B1["Brand"]
  T --> B2["Brand"]
  B1 --> BR1["Branch"]
  B1 --> BR2["Branch"]
  BR1 --> CH["Channel settings: QR, POS, Waiter, Kiosk, Online, Takeaway"]
  BR1 --> ST["Stations"]
  BR1 --> DV["Devices"]
  T --> U["Users + role assignments (scoped to tenant / brand / branches)"]
```

- A **tenant** may run one café or 100 branches across several brands. The data model is the same in both cases (vision principle **[Confirmed]**).
- A **branch** belongs to exactly one brand in R1. A branch serving several brands from a shared kitchen (FR-ORG-011) is R3. The model will allow a `branch_brand` link from the start, so it can be added without migration pain.

## 2. Tenancy model

| Aspect | Decision |
|---|---|
| Isolation model | **Shared database, shared schema.** Every tenant-owned table has a `tenant_id uuid NOT NULL` ([ADR-003](../11-adr/ADR-003-postgresql-multitenancy-rls.md)). |
| Defense in depth | 1) Application repositories always filter by tenant from the request context. 2) **PostgreSQL Row-Level Security** on every tenant table: `USING (tenant_id = current_setting('app.tenant_id')::uuid)` with matching `WITH CHECK`. |
| Setting the context | Each transaction runs `SET LOCAL app.tenant_id = '<id>'` (and `app.branch_ids`, `app.actor_id` for auditing) right after `BEGIN`. `SET LOCAL` is transaction-scoped, so it is safe with connection pooling in transaction mode [Verify with chosen pooler]. |
| DB roles | `app_rw` (subject to RLS, no `BYPASSRLS`), `app_migrator` (DDL, CI only), `platform_ops` (cross-tenant **read**, used only by audited platform functions), `reporting_ro`. The application never connects as a superuser or table owner, so RLS cannot be bypassed by ownership. |
| Branch scoping | Not enforced by RLS in R1. It is enforced in the application authorization layer (role assignment scope → allowed branch IDs). Branch-level RLS is an option later **[Open Q-302]**. |
| Global (non-tenant) tables | Plans, setting definitions, tax rate references, platform users. These are not RLS-filtered, and tenant roles can only read them. |
| Uniqueness | Business uniqueness includes `tenant_id`, e.g. `UNIQUE (tenant_id, branch_id, business_day, order_number)`. |
| Indexes | Composite indexes lead with `tenant_id` (and `branch_id` where queries are branch-local). |
| Large tables | Orders, order items, payments, audit and events may be partitioned by time when measured volumes require it (not in R1) **[Proposed]**. |
| Physical isolation tier | Optional "dedicated database" tier for enterprise **[Open Q-300]**. The code must not assume a single database, so the tenant → connection routing goes through one resolver. |

### 2.1 Tenant resolution per app

| App / caller | Credential | Tenant derived from | Branch derived from |
|---|---|---|---|
| `apps/admin` (tenant users) | HttpOnly session cookie | Session → user → tenant | User selects among assigned branches; validated per request |
| `apps/admin` (platform users) | Platform session (separate realm) | No tenant by default; support access sets a tenant only under an active grant (FR-PLT-011) | — |
| `apps/ops`, `apps/kiosk` | Device token (+ staff PIN session) | Device record → tenant | Device record → branch (fixed) |
| `apps/edge-agent` | Agent credential (device type EDGE_AGENT) | Agent record → tenant | Agent record → branch |
| `apps/storefront` (online) | Anonymous or customer session | **Host name** → domain mapping → brand → tenant (FR-CFG-012) | Customer branch selection, validated against the brand |
| `apps/storefront` (QR) | Signed table token in URL → short-lived QR session token | Token claims (tenant, branch, table), verified by signature | Token claims |
| Gateway callbacks | Provider signature / credentials | Payment intent → tenant (looked up by merchant reference) | Intent → branch |

No endpoint accepts a tenant ID from the client as the authority. Path or body IDs are always checked against the resolved tenant, and an ID belonging to another tenant returns 404.

### 2.2 Tenant-aware caching (fixes a reference-project weakness)

The reference client keeps a global GET cache keyed only by URL ([components-reference-analysis](../02-analysis/components-reference-analysis.md)). Rules here:
- Server caches are keyed `t:{tenantId}:...` (plus branch/version as needed).
- Client caches are cleared on logout and on user, device or tenant switch.
- CDN caching is allowed only for public, versioned resources (published catalog JSON per `catalogVersion`, images).

### 2.3 Noisy-neighbor controls

| Risk | Control |
|---|---|
| One tenant floods the API | Per-tenant and per-device rate limits; per-tenant concurrency cap on heavy endpoints (reports, exports) |
| Heavy reports slow down ordering | Reports run on projections / read replica; exports are background jobs with per-tenant queue concurrency |
| Queue starvation | BullMQ jobs carry `tenantId`; fair scheduling through per-tenant rate limiting of job groups [Verify BullMQ feature availability] |
| Large catalog or image uploads | Size limits per plan; image processing offloaded to worker |
| Realtime fan-out | Room-scoped emission only; no tenant-wide broadcasts except config/suspension events |

### 2.4 Per-tenant theming and white-label

- Theme tokens (primary, border, header, action colors, layout) follow the reference `ThemeColors` shape ([design-system](../09-ui-ux/design-system.md)) and are stored as configuration at tenant → brand level (FR-CFG-011).
- They are delivered with the bootstrap/config payload and applied as CSS variables at runtime. `localStorage` is only a cache, never the source.
- Storefront custom domains map host → brand (FR-CFG-012, R2) and need TLS certificate automation [Verify approach with hosting provider].

## 3. Four concepts that must not be mixed

| Concept | Question it answers | Owner | Example | Enforced where |
|---|---|---|---|---|
| **Entitlement** | Has the tenant *bought* it? | Platform (PLT) | Tenant plan includes Kiosk, max 2 kiosks | API step 4 ([data-flow](data-flow.md#1-command-pipeline-every-mutating-request)); creation limits (FR-PLT-006) |
| **Enablement (configuration)** | Is it *switched on* here? | Configuration (CFG) | Kiosk enabled only in Branch 3 of 10 | API step 4; app feature flags |
| **Permission** | May this *user* do it? | IAM | Supervisor may void prepared items | API step 5 |
| **Business rule** | Under what *conditions*? | Owning context, parameters in CFG | Discount above 15% needs manager override | Domain layer |

Effective availability of a feature = entitled ∧ enabled ∧ dependencies satisfied (FR-CFG-006). Hiding a feature in the UI is convenience only; the backend always enforces.

## 4. Configuration hierarchy and resolution

Levels, from lowest to highest precedence:

```
platform default → plan → tenant → brand → branch → channel (per branch) → device
```

Each **setting definition** (global, versioned) declares:

| Field | Meaning |
|---|---|
| `key` | e.g. `ordering.acceptance_mode` |
| `type` / `schema` | boolean, enum, number, money, duration, JSON schema |
| `default` | platform default |
| `overridableAt` | set of levels that may set a value (e.g. `{tenant, branch, channel}`) |
| `lockable` | whether a level may lock the value for all levels below it |
| `requiresEntitlement` | module/feature key required to change it |
| `sensitivity` | `normal` / `financial` / `security` (financial and security changes require an elevated permission and are always audited) |
| `appliesTo` | which apps/devices need it (drives device sync payload) |

### 4.1 Resolution algorithm

```
resolve(key, scope = {tenant, brand, branch, channel, device}):
  def    = definitions[key]
  value  = def.default; source = "platform"
  for level in [plan, tenant, brand, branch, channel, device]:
      if level not in def.overridableAt: continue
      v = values[level][scope[level]][key]
      if v exists:
          value = v.value; source = level
          if v.locked: break            # lower levels cannot override
  validate(value, def.schema)            # defensive
  return { value, source, locked }
```

- **Plan** values express the plan's defaults and caps (e.g. `devices.kiosk.max`). Caps are entitlements, not ordinary settings, and lower levels cannot raise them.
- The resolved result includes its **source level**. The "effective configuration" view (FR-CFG-003) displays it.
- Changes are versioned (`config_version` per tenant) and audited (FR-CFG-007). A change may carry `effectiveAt` for scheduled activation.

### 4.2 Examples

Setting keys that also appear in [FR-CFG-008](../04-requirements/functional/FR-CFG.md) use the names defined there. The final name of every key is in the setting registry ([seed §4](../13-detailed-design/data-model/seed.md#4-setting-definitions)) [CR-003].

| Key | Platform default | Override levels | Lockable | Example use |
|---|---|---|---|---|
| `channel.qr.mode` | `MENU_ONLY` | tenant, brand, branch | yes | Branch 2 = `ORDER` |
| `dining.qr_auto_open_session` | `true` (AUTO_OPEN) | tenant, branch | yes | `false` (STAFF_OPENS) for a branch that wants waiters to seat first; optional session PIN `qr.session_pin_enabled` [Confirmed Q-213] |
| `ordering.acceptance_mode` (QR channel) | `MANUAL` | tenant, branch, channel | no | Applies from the second round only; the **first QR round of a session always needs staff acceptance** [Confirmed Q-213]. Auto-accept drinks-only rounds **[Open Q-303]** (rule granularity) |
| Service charge: a pricing charge rule with its own scope, not a setting (FR-PRC-005) | `0` | tenant, brand, branch, channel (rule scope) | yes | 5% dine-in only |
| `pricing.max_manual_discount_percent` (CASHIER) | `10` | tenant, branch | yes | Owner locks 10% across branches |
| `offline.max_hours` | `12` | tenant, branch | yes | Tightened to 6h for one branch |
| `kitchen.ticket_aging_thresholds_min` | `[5,10,15]` | branch, device | no | KDS for bar = `[2,4,6]` |
| `ui.locale.default` | `bn` [Assumption R-302] | tenant, brand, branch, device | no | Kiosk defaults to `en` |

### 4.3 Validation of dependencies (FR-CFG-006)

Enabling a channel or module runs dependency rules, for example:
- QR ordering needs at least one active table and dining sessions enabled.
- KDS needs at least one station with a bound KDS device or KOT printer.
- Online delivery needs at least one delivery zone and a payment method.
- Kiosk needs a registered kiosk device and a prepayment-capable method or "pay at counter".

A violation blocks the change and lists what is missing. **Disabling** with active transactions follows FR-CFG-014: new intake is blocked, in-flight orders drain to completion, and devices show "channel closed".

## 5. Caching and invalidation of effective config

```mermaid
flowchart LR
  adm["Admin change"] --> api["API: validate, persist, bump config_version"]
  api --> ob["Outbox: config.settings.changed"]
  ob --> w["Worker"]
  w --> rc["Redis: delete t:tenant:cfg:* keys"]
  w --> rt["Realtime: emit to tenant / branch rooms"]
  rt --> dev["Devices: fetch config delta since version"]
  w --> edge["Edge agent: fetch delta, serve LAN devices"]
```

| Layer | Strategy |
|---|---|
| API in-process | Short TTL (≤ 30 s) memo keyed by `(tenant, scope, config_version)` |
| Redis | Effective config per scope, keyed with `config_version`; invalidated on change event |
| Devices | Hold a versioned snapshot in IndexedDB; apply deltas on `config.settings.changed`; poll fallback every 5 min and on reconnect |
| Edge agent | Mirrors branch config for LAN devices during outages |

Devices apply financial/security changes (tax, service charge, discount limits) **only at safe points**: new orders and new checks. Open checks keep the snapshot taken when they were priced (FR-PRC-013, FR-PRC-014).

## 6. Config propagation to offline devices

- A device offline during a change keeps operating with its last snapshot. On reconnect it receives the delta.
- The server revalidates replayed commands against the **effective config at command time where policy allows**, or flags a conflict ([offline-and-sync](offline-and-sync.md#7-conflict-classes-and-resolution)).
- Tenant suspension (`platform.tenant.suspended`) is applied when devices next connect. Offline devices cannot learn about it earlier. This is accepted **[Assumption R-303]**, and the impact is bounded by the max offline duration.

## 7. Open items

- **[Open Q-302]** Is branch-level RLS needed (e.g. a franchisee must never see a sibling branch's data at DB level), or is application-level branch scoping enough for R1–R3?
- **[Open Q-303]** Should QR auto-accept be configurable per category/station (e.g. drinks auto-accepted, food approved by waiter) or only per branch/channel?

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C13 setting keys renamed to the registry names | CR-003 / APR-007 |
