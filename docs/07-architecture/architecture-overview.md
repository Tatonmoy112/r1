# Architecture Overview

> Status: Baseline v1.2 · Lifecycle stage: 2 — Document · Related: [bounded-contexts](../06-domain-model/bounded-contexts.md), [data-flow](data-flow.md), [multi-tenancy-and-config](multi-tenancy-and-config.md), [realtime](realtime.md), [offline-and-sync](offline-and-sync.md), [security-architecture](security-architecture.md), [integrations-and-hardware](integrations-and-hardware.md), [deployment-and-infrastructure](deployment-and-infrastructure.md), [tech-stack](../08-tech-stack/tech-stack.md), [ADR index](../11-adr/README.md)

Everything in this document is **[Proposed]** unless tagged otherwise. It becomes binding once the baseline is approved.

## 1. Architectural drivers

| Driver | Source | Architectural consequence |
|---|---|---|
| One core, many interfaces | Vision **[Confirmed]** | Channel apps hold no business rules; a single order engine; shared contexts ([bounded-contexts](../06-domain-model/bounded-contexts.md)) |
| Multi-tenant SaaS, configured per client | Vision **[Confirmed]** | Shared schema + RLS ([ADR-003](../11-adr/ADR-003-postgresql-multitenancy-rls.md)); entitlements + hierarchical config ([ADR-013](../11-adr/ADR-013-configuration-entitlements.md)) |
| D1 Bangladesh first | **[Confirmed]** | BDT minor units, VAT/Mushak invoice, local gateways and SMS, EN/BN, region near BD ([ADR-015](../11-adr/ADR-015-hosting-region.md)) |
| D2 NestJS + PostgreSQL | **[Confirmed]** | Modular monolith in NestJS ([ADR-001](../11-adr/ADR-001-modular-monolith.md), [ADR-002](../11-adr/ADR-002-nestjs-typescript-backend.md)) |
| D3 Offline POS/waiter/KDS | **[Confirmed]** | Device outbox + Branch Edge Agent ([ADR-007](../11-adr/ADR-007-offline-edge-agent.md)), client-generated UUIDv7 + idempotency ([ADR-008](../11-adr/ADR-008-uuidv7-idempotency.md)) |
| D4 Casual-dining pilot | **[Confirmed]** | Dining session, split checks, course firing and cross-channel rounds are in R1 |
| No lost orders, no duplicate money | NFR-REL-001, NFR-REL-002, NFR-REL-003 | Transactional outbox ([ADR-010](../11-adr/ADR-010-outbox-domain-events.md)), idempotency store, append-only finance ([ADR-009](../11-adr/ADR-009-money-snapshots-append-only.md)) |
| Kitchen latency | NFR-PERF-003 | WebSocket push ([ADR-011](../11-adr/ADR-011-realtime-websocket.md)); LAN path through the edge agent |
| Tenant isolation | NFR-SEC-001 | Tenant context from credentials only; RLS; tenant-scoped caches |
| Small team, fast delivery | **[Assumption R-300]** | Monolith + monorepo + one language (TypeScript) end to end ([ADR-005](../11-adr/ADR-005-monorepo-and-app-split.md)) |

## 2. Principles

1. **The server is authoritative.** Clients preview prices with the shared calculator (`packages/domain`), but the server recomputes and stores the snapshot (FR-PRC-012, FR-PRC-013).
2. **Commands are idempotent, events are at-least-once, consumers are idempotent.**
3. **Contexts own their data.** Cross-context effects go through events. Synchronous calls go only to public application services.
4. **Financial facts are append-only.** Corrections are reversal records (void, refund, credit note).
5. **Tenant context comes from credentials, never from client-supplied input alone.**
6. **Degrade gracefully.** Every staff screen shows its connectivity mode, and every external dependency has a timeout, a retry policy and a fallback.
7. **Configuration over customization.** No client-specific code branches; differences go through entitlements, settings and templates.
8. **Simplest thing that meets the NFRs.** No microservices, event sourcing or CQRS infrastructure beyond read-model projections until measured need (YAGNI).

## 3. C4 Level 1 — System context

```mermaid
flowchart TB
  guest["Guest customer (phone browser)"]
  regc["Registered customer"]
  staff["Restaurant staff: cashier, waiter, kitchen, manager"]
  owner["Owner / org admin"]
  plat["Platform team: super admin, support, finance"]

  sys["Restaurant Ordering & POS Platform"]

  gw["Payment gateways: SSLCommerz, bKash, Nagad"]
  sms["SMS gateway (BD provider)"]
  mail["Email provider"]
  maps["Maps / geocoding"]
  agg["Delivery aggregators (R3)"]
  acct["Accounting systems (R3)"]
  hw["Branch hardware: printers, cash drawers, KDS screens, kiosks"]

  guest -- "QR menu, order, pay" --> sys
  regc -- "online order, track" --> sys
  staff -- "POS, waiter, KDS" --> sys
  owner -- "back office, reports" --> sys
  plat -- "tenants, plans, support" --> sys
  sys -- "payment intents, refunds" --> gw
  gw -- "IPN / callbacks" --> sys
  sys --> sms
  sys --> mail
  sys --> maps
  agg <--> sys
  sys --> acct
  sys -- "via Branch Edge Agent" --> hw
```

## 4. C4 Level 2 — Containers

```mermaid
flowchart LR
  subgraph Clients["Client applications"]
    admin["apps/admin (Next.js SSR): platform console + back office"]
    ops["apps/ops (Next.js static PWA): POS, Waiter, KDS, Expo, Order display"]
    kiosk["apps/kiosk (Next.js static PWA)"]
    store["apps/storefront (Next.js SSR): QR + online store"]
  end

  subgraph Branch["Branch LAN"]
    edge["apps/edge-agent (Node): LAN relay, print spooler, local cache, upstream queue"]
    printers["ESC/POS printers + cash drawer"]
  end

  subgraph Cloud["Cloud (region near BD)"]
    api["apps/api (NestJS modular monolith): REST /api/v1 + OpenAPI"]
    rt["Realtime gateway (Socket.IO, same NestJS codebase)"]
    worker["apps/worker (NestJS): outbox relay, BullMQ jobs, webhooks, projections"]
    pg[("PostgreSQL: OLTP + RLS")]
    redis[("Redis: queues, cache, pub/sub, rate limits")]
    obj[("Object storage + CDN: menu images, exports")]
  end

  ext["External: gateways, SMS, email, maps"]

  admin --> api
  store --> api
  store <--> rt
  ops --> api
  ops <--> rt
  kiosk --> api
  ops <--> edge
  kiosk <--> edge
  edge <--> api
  edge <--> rt
  edge --> printers
  api --> pg
  api --> redis
  api --> obj
  rt --> redis
  worker --> pg
  worker --> redis
  worker --> ext
  ext -- "callbacks" --> api
```

| Container | Technology ([tech-stack](../08-tech-stack/tech-stack.md)) | Responsibility | Scales by |
|---|---|---|---|
| `apps/api` | NestJS, TypeScript | All commands and queries; authn/authz; idempotency; writes state + outbox in one transaction | Stateless horizontal replicas |
| Realtime gateway | NestJS WebSocket gateway (Socket.IO) + Redis adapter | Pushes versioned events to rooms ([realtime](realtime.md)) | Replicas + Redis adapter |
| `apps/worker` | NestJS standalone app, BullMQ | Outbox relay, kitchen routing consumer, notifications, gateway reconciliation, projections, scheduled jobs | Queue concurrency, replicas |
| PostgreSQL | Managed PostgreSQL [Verify version] | System of record; RLS; schema per context | Vertical first, then read replicas for reporting |
| Redis | Managed Redis | BullMQ queues, cache, Socket.IO adapter, rate-limit counters | Vertical / cluster later |
| Object storage | S3-compatible + CDN | Menu images, theme assets, report exports | Managed |
| `apps/admin` | Next.js (SSR) | Platform console + tenant back office using the reference kit ([design-system](../09-ui-ux/design-system.md)) | Stateless |
| `apps/storefront` | Next.js (SSR) | QR table ordering + online storefront; tenant from host/QR token | Stateless + CDN |
| `apps/ops` | Next.js static export, PWA [Verify — ADR-006] | POS/Waiter/KDS/Expo/Order-display role modes; IndexedDB; outbox | Per device |
| `apps/kiosk` | Next.js static export, PWA | Locked-down self-ordering | Per device |
| `apps/edge-agent` | Node.js service (same monorepo) | LAN relay, print spooler, drawer kick, local cache, upstream queue, static bundle hosting ([offline-and-sync](offline-and-sync.md)) | One per branch (optional standby, R2) |

## 5. Backend module layering (each bounded context)

```mermaid
flowchart TB
  ctrl["Interface layer: REST controllers, WS handlers, queue consumers, DTO validation (zod)"]
  app["Application layer: command & query handlers, transactions, authorization checks, idempotency"]
  dom["Domain layer: aggregates, value objects, state machines, domain events, policies (pure TS)"]
  infra["Infrastructure layer: repositories (Drizzle), outbox writer, adapters"]
  pub["Public interface: application service facade + DTOs + event contracts"]

  ctrl --> app
  app --> dom
  app --> infra
  infra --> dom
  pub --> app
```

| Rule | Detail |
|---|---|
| Domain is pure | No NestJS, DB or HTTP imports in `domain/`. Unit-testable without infrastructure (NFR-MAINT-001). |
| One transaction per command | The application handler opens the transaction, sets the RLS tenant variable, loads aggregates, applies the command, persists, and writes outbox rows. |
| Cross-context access | Only through `<context>/public` (facade + DTOs + event types). Enforced in CI (NFR-MAINT-002). |
| Schema per context | Each context owns a Postgres schema namespace (`ordering.*`, `billing.*` …). Foreign keys across schemas are allowed only to stable reference IDs (tenant, branch). Other links are by ID without FK. **[Proposed]** |
| Events | Named `<context>.<aggregate>.<past-verb>` (for example `ordering.order.submitted`). Versioned contracts in `packages/domain/events`. |

Folder convention inside `apps/api/src/contexts/<context>/`: `interface/`, `application/`, `domain/`, `infrastructure/`, `public/index.ts`.

## 6. Monorepo layout ([ADR-005](../11-adr/ADR-005-monorepo-and-app-split.md))

```
/
├── apps/
│   ├── api/            NestJS HTTP + realtime gateway
│   ├── worker/         NestJS standalone: outbox relay, jobs, webhooks, projections
│   ├── edge-agent/     Node service for the branch LAN
│   ├── admin/          Next.js back office + platform console
│   ├── ops/            Next.js static PWA: POS / Waiter / KDS / Expo / Order display
│   ├── kiosk/          Next.js static PWA
│   └── storefront/     Next.js SSR: QR + online store
├── packages/
│   ├── ui/             design system (tokens + admin & touch density components)
│   ├── domain/         shared types, enums, zod schemas, event contracts, pricing/tax calculator, money
│   ├── api-client/     generated from OpenAPI; adds Idempotency-Key, retries, envelope unwrapping
│   ├── offline/        IndexedDB store, outbox, sync client (used by ops/kiosk)
│   └── config/         eslint, tsconfig, tailwind preset, boundary rules
└── docs/
```

`packages/offline` is an addition to the packages listed in the plan. It keeps sync logic out of the UI app. **[Proposed]**

## 7. API conventions

| Topic | Convention |
|---|---|
| Style | REST over HTTPS, JSON. Contract-first **OpenAPI 3.1** [Verify tooling] published per version; `packages/api-client` generated from it. |
| Base path | `/api/v1/...`. Resource paths are tenant-implicit (`/api/v1/orders`), never `/tenants/{id}/...` for tenant users. The platform console uses `/api/v1/platform/...`. |
| Commands vs resources | CRUD for master data (`POST /catalog/products`). Business commands as sub-resource actions (`POST /orders/{id}/items:void`, `POST /checks/{id}:split`). |
| Response envelope | Compatible with the reference client: `{ "success": true, "data": …, "meta": { … } }`. `meta` carries pagination and `traceId`. |
| Error format | `{ "success": false, "error": { "code": "ORDER_VERSION_CONFLICT", "message": "…", "details": [ … ], "traceId": "…" } }`. Codes are stable and documented; messages are localizable; no stack traces or SQL. |
| HTTP status | 400 validation · 401 unauthenticated · 403 forbidden/not entitled · 404 not found (also for other tenants' IDs; never 403, which would reveal existence) · 409 version conflict / invalid state transition · 422 business-rule violation · 429 rate limited · 503 dependency unavailable |
| Pagination | Cursor-based: `?limit=50&cursor=…`; `meta.nextCursor`. Offset only for small admin lists. |
| Idempotency | `Idempotency-Key` header (UUID) **required** on all mutating requests from devices, kiosks, storefront and QR (FR-ORD-002, NFR-REL-002). Admin web sends it too. The server stores the key, request hash and response for **≥ 72 h** (NFR-REL-002). The same key with a different body returns 422 `IDEMPOTENCY_KEY_REUSED`. |
| Client IDs | Creating commands carry a client-generated UUIDv7 for the new aggregate ([ADR-008](../11-adr/ADR-008-uuidv7-idempotency.md)). |
| Concurrency | Mutable aggregates expose `version`. Updates send `If-Match: <version>` or `baseVersion` in the body. A mismatch returns 409 `VERSION_CONFLICT` with the current version (FR-ORD-019). |
| Tenant resolution | Derived **only** from the authenticated principal: admin session, device token, customer session, QR session token, or storefront host mapping. A client-supplied `X-Tenant` header is never trusted alone. Branch context is taken from the device binding or the session's selected branch, and validated against role scope. |
| Time | ISO-8601 UTC on the wire; business-day and display in branch timezone (Asia/Dhaka default). |
| Money | Integer minor units + ISO currency (`{ "amount": 25000, "currency": "BDT" }`). Never floats. ([ADR-009](../11-adr/ADR-009-money-snapshots-append-only.md)) |
| Localization | `Accept-Language: bn | en`. Catalog texts are returned in both languages where the client needs offline switching. |
| Rate limits | Per principal and per IP for public endpoints (QR, storefront, OTP). Sliding window in Redis; 429 with `Retry-After` (NFR-SEC-006, FR-QR-014). |
| Versioning | URI major version. Additive changes are non-breaking. Device apps on N-1 must remain supported (NFR-UPG-002). |
| Webhooks in | `/api/v1/integrations/{provider}/callbacks`: verified, recorded in the webhook inbox, processed asynchronously ([integrations-and-hardware](integrations-and-hardware.md)). |
| App version | Devices send `X-App-Version` on every request. Below the minimum supported version the server returns `426 UPGRADE_REQUIRED`, never mid-shift without warning (NFR-UPG-002). |

### 7.1 Standard error codes (platform-wide)

These codes are stable and part of every API version. Context-specific codes (e.g. `ORDER_VERSION_CONFLICT`) are added per bounded context in the Phase 2 OpenAPI contract (CAND-20, merged here at baseline approval).

| Code | HTTP | Meaning |
|---|---|---|
| `IDEMPOTENCY_KEY_REQUIRED` | 400 | A mutating request arrived without an `Idempotency-Key` header |
| `IDEMPOTENCY_KEY_REUSED` | 422 | The key was already used with a different request body |
| `REQUEST_IN_PROGRESS` | 409 | The same key is still being processed; retry with the same key after `Retry-After` |
| `DUPLICATE_ENTITY` | 409 | A request with a new idempotency key carries a client-generated ID that already exists (FR-ORD-002); the client fetches the existing entity |
| `MODULE_NOT_ENABLED` | 403 | The tenant is entitled but the module/feature is not enabled at this level (configuration) |
| `NOT_ENTITLED` | 403 | The tenant's plan does not include the module (FR-PLT-006). A numeric plan cap is the context code `LIMIT_REACHED` (403) |
| `SESSION_CLOSED` | 410 | The dining session or staff session is closed; QR guests must rescan or call staff |
| `UPGRADE_REQUIRED` | 426 | The device app version is below the supported minimum (NFR-UPG-002) |
| `VERSION_CONFLICT` | 409 | Optimistic-concurrency mismatch; the response carries the current version |
| `INVALID_TRANSITION` | 409 | The resource's current state does not allow the action ([state-machines](../06-domain-model/state-machines.md)); a context may use a more specific `<NOUN>_INVALID_TRANSITION` |
| `VALIDATION_FAILED` | 400 | Body or parameters invalid; `details` lists the fields |
| `UNAUTHENTICATED` | 401 | No valid session or token |
| `PERMISSION_DENIED` | 403 | Missing permission or branch scope |
| `NOT_FOUND` | 404 | No such resource for this tenant (also returned for another tenant's IDs) |
| `RATE_LIMITED` | 429 | Too many requests; `Retry-After` given (NFR-SEC-006) |
| `SERVICE_UNAVAILABLE` | 503 | A dependency is unavailable; devices switch to offline mode |

The last seven codes were added by CR-003 to match the API contract ([api-guide §4.1](../13-detailed-design/api/api-guide.md#41-platform-error-codes)).

## 8. Quality-attribute scenarios

| NFR | Scenario (stimulus → response) | Tactics |
|---|---|---|
| NFR-REL-001 | API crashes after the order is committed but before kitchen notification → ticket is still created | Transactional outbox; relay retries; idempotent ticket creation (FR-KIT-011) |
| NFR-REL-002 | Waiter app resubmits an order after a timeout → exactly one order exists | Idempotency-Key store, client UUIDv7, unique constraints |
| NFR-REL-003 | Gateway sends the same IPN 3 times → payment captured once | Webhook inbox keyed by provider txn ID; state-machine guard (INITIATED/PENDING → CAPTURED only once) |
| NFR-PERF-003 | Waiter sends a course → KDS shows it within target | WebSocket push to station room; LAN path through edge agent; ticket created by event consumer with low queue latency |
| NFR-PERF-001 | Guest scans QR on 4G → menu interactive within target | SSR + CDN-cached catalog JSON per published version; image CDN; small JS bundle |
| NFR-OFF-001 | Internet down for hours → POS, waiter and KDS keep taking and cooking orders | LAN_ONLY mode through the edge agent; device outbox; offline number ranges ([offline-and-sync](offline-and-sync.md)) |
| NFR-SEC-001 | Bug omits a tenant filter in a query → no cross-tenant rows returned | Postgres RLS with per-transaction `app.tenant_id`; tests that query as another tenant |
| NFR-SCAL-001 | Tenant count grows tenfold → no redesign | Stateless API replicas; Redis-backed realtime; read replica for reporting; partitioning of large append-only tables when measured |
| NFR-UPG-001 | Deploy during service hours → no dropped orders | Rolling deploys, expand/contract migrations, N-1 compatible APIs, clients retry with the same idempotency key |
| NFR-OBS-001 | Kitchen did not receive an order → support can trace it | `traceId` on every request/event/job; logs carry tenant/branch/device/order IDs |
| NFR-MAINT-002 | Developer imports another context's repository → CI fails | Dependency boundary lint rules |

## 9. Deliberate non-choices

| Not chosen (now) | Why | Revisit when |
|---|---|---|
| Microservices | Team size and operational cost; module boundaries give most of the benefit ([ADR-001](../11-adr/ADR-001-modular-monolith.md)) | Independent scaling or team autonomy is measurably blocked |
| Event sourcing | Audit and history requirements are met by append-only finance + audit log + order timeline | A regulator or business needs full temporal reconstruction |
| GraphQL | REST + OpenAPI fits commands, caching and generated clients; less attack surface on public endpoints | Admin dashboards need flexible aggregation beyond the reporting APIs |
| Database per tenant | Operational overhead across hundreds of tenants; RLS gives isolation | A large enterprise contract requires physical isolation **[Open Q-300]** |
| Native mobile apps | PWAs cover staff and customers in R1–R2 | Hardware or OS features are not reachable from a PWA or the edge agent |

## 10. Open items

- **[Open Q-300]** Will any client (e.g. a large chain or hotel group) contractually require a dedicated database or region? This affects the tenancy-tier option in [multi-tenancy-and-config](multi-tenancy-and-config.md).
- **[Open Q-301]** Expected tenant/branch/device counts for the first 24 months, to confirm NFR-SCAL-001 sizing.

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C21 platform error codes extended; CR-C20 NOT_ENTITLED vs LIMIT_REACHED | CR-003 / APR-007 |
| v1.2 | 2026-12-21 | CR-C26 `DUPLICATE_ENTITY` added to §7.1 | CR-005 / APR-008 |
