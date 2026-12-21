# Technology Stack

> Status: Baseline v1.3 · Lifecycle stage: 2 — Document · Related: [ADR index](../11-adr/README.md) · [architecture-overview](../07-architecture/architecture-overview.md) · [deployment-and-infrastructure](../07-architecture/deployment-and-infrastructure.md) · [components-reference-analysis](../02-analysis/components-reference-analysis.md) · [requirements catalog](../04-requirements/README.md)

## 1. Selection principles (guideline §8)

1. **Requirements first.** Each choice traces to FR/NFR IDs or decisions D1–D4. Popularity alone is not a reason.
2. **One language end to end (TypeScript).** The team is small, the reference frontend is already TypeScript, and the pricing/tax calculator must run on the server *and* on offline devices from the same code (FR-PRC-012, FR-SYN-003).
3. **Keep what the reference proved.** components-reference already uses Next.js 16, React 19, Tailwind v4, Redux Toolkit, lucide-react, react-hot-toast, recharts, clsx and tailwind-merge. We keep these unless a requirement disagrees.
4. **Stable, supported versions only.** We use LTS or current-stable lines. Pre-release only when an ADR says so and has an exit gate.
5. **No vendor lock-in for core data.** We use standard PostgreSQL, standard Redis protocol and OpenTelemetry, so hosting can move if Bangladesh data rules change (see [ADR-015](../11-adr/ADR-015-hosting-region.md)).
6. **Every exact version is [Verify].** Versions below were checked against official or primary sources on **2026-12-21**. The implementation phase must re-confirm them and pin them in the lockfile. The concrete pins go in the stage-4 kickoff ADR addendum.

## 2. Stack by layer

### 2.1 Runtime & language
| Item | Choice | Version policy | Why (traces to) | Alternatives considered | Risks |
|---|---|---|---|---|---|
| Runtime (api, worker, edge agent, build) | **Node.js** | Current **Active LTS** line. On 2026-12-21 that is Node **26 LTS** (Node 24 entered Maintenance on 2026-10-20). [Verify] ([Node.js releases](https://nodejs.org/about/releases/), [release schedule](https://nodejs.org/en/blog/announcements/evolving-the-nodejs-release-schedule)) | Same runtime everywhere, including the edge agent (ADR-007). From Node 27 on, majors are yearly, so upgrades are predictable. | Deno, Bun (younger ecosystems; NestJS/BullMQ support is less proven) | Native addons (printer/USB) must support the LTS line. Edge agent upgrades go out via auto-update (FR-SYN-012). |
| Language | **TypeScript** (strict) | Latest stable that NestJS and Next.js both support. NestJS 12's migration guide points to **TypeScript 6** [Verify]. The reference uses `^5`, so the upgrade happens in the new monorepo. | Type-safe shared domain package (`packages/domain`), safe refactors | JavaScript (no types) | Gaps in TS 6 support in some tools. Pin and check in CI. |
| Package manager | **pnpm** | Latest stable major [Verify] | Fast, strict dependency isolation, workspaces | npm (the reference uses npm), yarn | Teams new to pnpm need a short onboarding note in [engineering-standards](../12-project-management/engineering-standards.md) |

### 2.2 Backend
| Item | Choice | Version policy | Why | Alternatives | Risks |
|---|---|---|---|---|---|
| Framework | **NestJS** **[Confirmed D2]** | **v12** line (released 2026-08-27; 12.6.x by late Nov 2026). ESM core, Standard Schema validation, built-in observability. [Verify] ([endoflife.date/nestjs](https://endoflife.date/nestjs), [migration guide](https://docs.nestjs.com/migration-guide)) | Modules match bounded contexts ([ADR-001](../11-adr/ADR-001-modular-monolith.md)). Guards and interceptors carry tenant, permission and idempotency checks. Its conventions match the reference API client (CSRF header, `{success,data,meta}` envelope). | Fastify alone, Express alone, Laravel, .NET, Go ([ADR-002](../11-adr/ADR-002-nestjs-typescript-backend.md)) | Some third-party Nest packages may lag behind the v12 ESM migration. Check each dependency at kickoff. |
| HTTP adapter | **Fastify** adapter | Version supported by Nest 12 [Verify] | Faster than the Express adapter; matters for order-intake latency (NFR-PERF-002) | Express adapter (better middleware ecosystem) | Some Express-only middleware won't work. Choose libraries accordingly. |
| ORM / query builder | **Drizzle ORM** + **drizzle-kit** migrations | Drizzle **1.0 was still RC** (1.0.0-rc.x) in late 2026. The latest stable 0.x was reported as 0.45.x [Verify] ([Drizzle releases](https://orm.drizzle.team/docs/latest-releases), [v0→v1 changes](https://orm.drizzle.team/docs/v0-v1-changes)). **Policy:** adopt 1.0 GA if it ships before stage 4; otherwise pin the latest 0.x and plan one migration. | Explicit SQL, transaction control, `SET LOCAL` for RLS, typed schemas ([ADR-004](../11-adr/ADR-004-orm-drizzle.md)) | Prisma, TypeORM, MikroORM, Kysely | API churn while 1.0 stabilises (R-350). Repositories wrap Drizzle so the change stays contained. |
| Validation | **zod** (one schema shared by API DTOs, forms and offline commands) | Latest stable major [Verify] | One source of truth across `packages/domain`, the API and clients. NestJS 12 supports Standard Schema natively, and zod implements it. [Verify] | class-validator (decorators, not shareable with clients), valibot | Make sure error-message localisation (EN/BN) is wired in |
| API style | **REST + JSON** with the `{success, data, meta}` envelope. Commands use `POST` with an `Idempotency-Key` header ([ADR-008](../11-adr/ADR-008-uuidv7-idempotency.md)). | — | Matches the reference client. Simple to cache, trace and contract-test. | GraphQL, gRPC (see §4) | Field selection is coarser than GraphQL. Use targeted read endpoints. |
| API contract | **OpenAPI 3.1**, generated from Nest + zod and committed to the repo | Latest Nest OpenAPI module compatible with v12 [Verify] | Contract tests; generated `packages/api-client` | Hand-written specs (they drift) | Generator gaps with zod. Possible fallback: `zod-to-openapi` style tooling [Verify]. |
| Client codegen | Typed client generated from OpenAPI (e.g. `openapi-typescript` + thin fetch wrapper, or RTK Query codegen) | Latest stable [Verify] | Keeps clients and server in step (guideline §15) | Manual service files like the reference's `services/*.ts` | — |
| Jobs / queues | **BullMQ** | Latest stable major [Verify] | Outbox relay, webhooks, notifications, report exports, gateway reconciliation ([ADR-010](../11-adr/ADR-010-outbox-domain-events.md)) | pg-boss (Postgres-only), RabbitMQ, SQS | Must be confirmed against Valkey ([R-357](../12-project-management/risk-register.md)) |
| Realtime | **Socket.IO** server with the **Redis/Valkey adapter** | Latest stable major [Verify] | Rooms per `tenant:branch[:station|:table]`, reconnection and fallback transports ([ADR-011](../11-adr/ADR-011-realtime-websocket.md)) | Native `ws`, SSE, managed pub/sub (Ably/Pusher) | Sticky sessions or the WebSocket-only transport are needed behind the load balancer |
| Auth helpers | Nest guards + server-side sessions in Redis/Valkey. Password hashing with **argon2id**. | Latest stable [Verify] | [ADR-012](../11-adr/ADR-012-authentication-devices-pin.md), NFR-SEC-005 | Passport strategies (allowed internally), Auth0/Clerk (cost, Bangladesh SMS OTP fit) | — |
| Scheduling | BullMQ repeatable jobs | — | Business-day auto-reset (FR-CAT-010), reconciliation (FR-PAY-009) | cron in the container | — |

### 2.3 Data
| Item | Choice | Version policy | Why | Alternatives | Risks |
|---|---|---|---|---|---|
| Primary database | **PostgreSQL** **[Confirmed D2]** | **PostgreSQL 18** (current major; minor 18.6 released 2026-08-13; 19 appears to be newly released and unproven on managed services). Use the newest 18.x minor on the chosen managed service. **E0 verification step [CR-007]:** confirm RDS for PostgreSQL 18 in ap-southeast-1 and ap-south-1, including cross-region automated-backup replication for major 18; if either is missing, **pin 17 for the pilot** and record the decision. [Verify] ([PostgreSQL release notes](https://www.postgresql.org/docs/current/release-18-6.html), [versioning policy](https://www.postgresql.org/support/versioning/)) | ACID transactions for money, RLS for tenant isolation ([ADR-003](../11-adr/ADR-003-postgresql-multitenancy-rls.md)), JSONB for snapshots and config, partitioning for big tables, full-text search | MySQL, MongoDB, CockroachDB | Shared DB means noisy neighbours (R-358). Mitigate with indexes, partitioning and per-tenant rate limits. |
| IDs | **UUIDv7** generated on clients and the server | PG18 has a native `uuidv7()` function [Verify]. Clients use a vetted library. | Offline creation and dedupe ([ADR-008](../11-adr/ADR-008-uuidv7-idempotency.md)) | bigint sequences (break offline), UUIDv4 (poor index locality) | Client clock skew affects ordering only, not uniqueness. Never use the ID for business ordering. |
| Cache / sessions / queue backend / pub-sub | **Valkey** (BSD-3) by default; Redis-protocol compatible | Valkey **8.1 or 9.x** as offered by the managed provider [Verify] ([licensing comparison](https://betterstack.com/community/comparisons/redis-vs-valkey/), [AWS ElastiCache](https://aws.amazon.com/elasticache/redis/)) | Permissive licence for a SaaS operator. Managed offerings exist on AWS and GCP. | Redis 8 (AGPL/RSAL/SSPL tri-licence, which creates obligations for a SaaS operator) | BullMQ officially supports Redis ≥ 6.2. Valkey compatibility must be verified ([BullMQ discussion](https://github.com/taskforcesh/bullmq/discussions/2484)) [Verify]. Fallback: managed Redis OSS 7.2. |
| Object storage | S3-compatible (provider-native) | — | Menu images, exports, invoice PDFs | Storing files in the DB | — |
| Search | PostgreSQL full-text + trigram indexes (EN + BN) | — | Order/customer/product search (FR-ORD-020). No extra system. | OpenSearch/Meilisearch (later, only if needed) | Bengali FTS quality. Trigram fallback; evaluate with data. [Verify] |
| Analytics store | Same PostgreSQL: projections and materialised views on a **read replica** | — | Reporting (FR-RPT-*) without a second database in R1 | ClickHouse/BigQuery (R3+ only if NFR-PERF-005 fails) | Replica lag. Show "as of" timestamps on reports. |

### 2.4 Frontend (all apps)
| Item | Choice | Version policy | Why | Alternatives | Risks |
|---|---|---|---|---|---|
| Framework | **Next.js 16** (App Router). `admin` and `storefront` run with SSR. `ops` and `kiosk` are **static-export PWAs** ([ADR-006](../11-adr/ADR-006-nextjs-frontends-static-pwa.md)). | 16.x latest minor. **16.5** published 2026-12-02; the reference pins 16.2.9 [Verify] ([Next.js blog](https://nextjs.org/blog/next-16-5), [v16 upgrade guide](https://nextjs.org/docs/app/guides/upgrading/version-16)). **AGENTS.md warning: Next 16 has breaking changes. Read `node_modules/next/dist/docs/` before writing code** [Verify]. | Same framework as the reference; SSR/SEO for the storefront (FR-ONL-014); static export lets the edge agent serve `ops` on the LAN (FR-SYN-004) | Vite + React SPA for ops/kiosk (simpler offline, but a second toolchain) | Static-export limits (no middleware, no server actions, no image optimisation in ops/kiosk) (R-351) |
| UI library | **React 19** | Version that Next 16.x bundles (19.2, with 19.3 features in 16.4+) [Verify] | Matches the reference | — | — |
| Styling | **Tailwind CSS v4** with CSS-variable theme tokens | v4 latest minor [Verify] | Reference tokens (`--theme-*`) work directly, and per-tenant theming swaps variables at runtime ([ADR-014](../11-adr/ADR-014-design-system.md)) | CSS modules, styled-components | — |
| Class utilities | **clsx + tailwind-merge** (`cn()` helper as in the reference) | Latest stable [Verify] | Reference convention | — | — |
| UI kit | **`packages/ui`**: the components-reference shared components (DataTable, PageToolbar, FormModal, FormField, TableActions, Pagination, StatsCard, SectionHeader, ActionModal, FormActions), extracted and fixed, plus touch-density variants and an accessible dialog/menu layer | Internal | The user requires the reference style "only, nothing else" ([design-system](../09-ui-ux/design-system.md)) | shadcn/ui, MUI, Mantine | Reference components lack ARIA/focus management. Fix them during extraction (NFR-A11Y-001). |
| Icons | **lucide-react** | Latest stable major [Verify] | Reference convention | — | — |
| Toasts / confirm | **react-hot-toast** | Latest stable [Verify] | Reference convention. **But** destructive or financial confirmations use an accessible modal, not a toast. | sonner | — |
| Charts | **recharts** | v3 line as in the reference [Verify] | Reference convention; dashboards (FR-RPT-011) | ECharts, visx | Large datasets: aggregate on the server |
| Client state | **Redux Toolkit** | Latest stable major [Verify] | Consistent with the reference store. Holds the cart, offline outbox status, device session and UI state. Predictable, inspectable state matters for the POS. | Zustand, Jotai | Boilerplate. Use RTK slices only, no custom middleware sprawl. |
| Server state | **RTK Query** (part of RTK) with generated endpoints | Same as RTK | One store, cache invalidation by tags, and it fixes the reference's global, untenanted GET cache (cache key includes tenant/branch) | TanStack Query | Offline: RTK Query does not replace the IndexedDB outbox. Writes go through the outbox layer ([offline-and-sync](../07-architecture/offline-and-sync.md)). |
| Forms | **react-hook-form** + zod resolver | Latest stable [Verify] | Reuses the shared zod schemas. Replaces the reference FormModal's untyped `Record<string, any>`. | Formik, uncontrolled FormModal | — |
| i18n | **next-intl** (EN + BN; ICU messages; BDT formatting) | Version compatible with Next 16 [Verify] | NFR-L10N-001/002, D1 | react-i18next | Static export mode for ops/kiosk needs client-side message loading. Validate in the spike. |
| Fonts | **Outfit** (Latin, reference) + **Hind Siliguri** or **Noto Sans Bengali** (Bengali), via `next/font`, self-hosted for offline | — | Outfit has no Bengali glyphs ([ADR-014](../11-adr/ADR-014-design-system.md)) | System fonts | Font weight/metric mismatch. Design check required. |
| Offline storage | **Dexie** (IndexedDB) | Latest stable major [Verify] | Device outbox, catalog cache, open orders (FR-SYN-001/003) | idb, localForage, SQLite WASM | Storage eviction on Android. Request persistent storage. [Verify] |
| Service worker / PWA | **Serwist** (Workbox-based) or a hand-written Workbox config, decided in the ADR-006 spike | Latest stable with Next 16 support [Verify] | App shell precache, installable PWA (FR-WTR-012). **Offline start comes from the service-worker cache of the cloud origin**, so IndexedDB and the outbox stay in one origin; the edge agent serves bundles only as a recovery path [Confirmed Q-357] | next-pwa (unmaintained) | Next 16 build changes may affect SW tooling (R-351) |
| Dates / money | `Intl` APIs + **date-fns** (tz) on the client. Money is integer minor units with a shared formatter. | Latest stable [Verify] | [ADR-009](../11-adr/ADR-009-money-snapshots-append-only.md) | moment, dayjs | — |

### 2.5 Edge agent (branch LAN)
| Item | Choice | Why | Risks |
|---|---|---|---|
| Runtime | Node.js LTS, same monorepo (`apps/edge-agent`), sharing `packages/domain` | Reuses the validation and pricing code ([ADR-007](../11-adr/ADR-007-offline-edge-agent.md)) | — |
| Local store | **SQLite** (WAL mode) through a mature Node binding [Verify] | Crash-safe, single-file outbox and relay log | Native binding per OS/arch |
| LAN transport | Socket.IO server on the LAN over **WSS** at `wss://<agent-id>.edge.<platform-domain>` (public DNS record → agent LAN IP; publicly trusted certificate via ACME DNS-01; Chrome Local Network Access permission granted at pairing) [Confirmed Q-357] | Same client library as the cloud connection; no local CA to distribute | Client isolation must be off on the staff SSID [Confirmed Q-353]; router DNS-rebinding protection (R-504); LNA permission reset (R-505) |
| Printing | ESC/POS over TCP 9100 (network) and USB; drawer kick via the printer port | FR-INT-001/002 | Printer model quirks. Certified-printer list ([integrations-and-hardware](../07-architecture/integrations-and-hardware.md)). |
| Packaging | Single-executable build (Node SEA or equivalent) [Verify] as a **systemd service on a platform-managed Ubuntu Server LTS mini-PC appliance** [Confirmed Q-353 · G-SITE]. No Windows installer and no Android build in R1. | Easy install and auto-update (FR-SYN-012) | Antivirus false positives, OS update breakage (R-356) |
| Updates | Signed releases, staged rollout, automatic rollback on failed health check | NFR-UPG-002 | — |

### 2.6 Quality & testing
| Level | Tool | Notes |
|---|---|---|
| Unit | **Vitest** for packages and frontends. **Vitest** for NestJS too, since Nest 12 adopted it [Verify]. Jest is an allowed fallback. | Domain calculators (pricing, tax, state machines) need ≥ 90% branch coverage (NFR-MAINT-001) |
| Integration | **Testcontainers** (PostgreSQL 18, Valkey) | Real RLS, real transactions, outbox. Never mock the DB for repository tests. |
| Contract | OpenAPI schema diff in CI + consumer contract tests on the generated client | Breaking changes block the merge (NFR-UPG-002) |
| E2E | **Playwright** (multi-context: QR guest + waiter + KDS in one test) | Includes offline simulation (network blocking) |
| Load | **k6** | NFR-PERF-002/003, NFR-SCAL-002 scenarios |
| Security | Dependency scanning (GitHub Dependabot/`pnpm audit`), SAST (CodeQL), secret scanning, OWASP ZAP baseline on staging | NFR-SEC-002 |
| Accessibility | axe-core in Playwright | NFR-A11Y-001 |
| Static analysis | ESLint (flat config, as in the reference), **boundaries rules** for contexts, TypeScript strict, Prettier | NFR-MAINT-002 |

### 2.7 Build, delivery & operations
| Item | Choice | Version policy / notes |
|---|---|---|
| Monorepo | **pnpm workspaces + Turborepo** ([ADR-005](../11-adr/ADR-005-monorepo-and-app-split.md)) | Latest stable [Verify]. Remote cache optional. |
| CI/CD | **GitHub Actions** | Lint → typecheck → unit → integration (Testcontainers) → contract → build → E2E (staging) → deploy with approval ([delivery-lifecycle](../12-project-management/delivery-lifecycle.md)) |
| Containers | **Docker** (multi-stage, distroless or slim base) | One image for api and worker (different entrypoints) |
| Cloud provider | **AWS**: primary ap-southeast-1 (Singapore), cross-region backups ap-south-1 (Mumbai); RDS for PostgreSQL Multi-AZ, ElastiCache for Valkey, S3, Secrets Manager + KMS | [Confirmed Q-350]; region swap possible after the latency study ([ADR-015](../11-adr/ADR-015-hosting-region.md)) |
| Orchestration | **AWS ECS on Fargate** (api, worker, admin, storefront); Kubernetes only when justified | [Confirmed Q-350] |
| Infrastructure as code | **Terraform/OpenTofu** [Verify licence/provider support] | Region portability (ADR-015) |
| Observability | **OpenTelemetry** SDK (traces, metrics, logs). Tenant, branch, device and correlation IDs on every span (NFR-OBS-001). Backend: provider-native or Grafana stack. | Nest 12 has built-in observability hooks [Verify] |
| Error tracking | **Sentry** (backend + all frontends + edge agent), with PII scrubbing | Sentry SaaS with PII scrubbing in R1; self-hosting reconsidered if G-LEGAL requires it (Q-351, R-501) |
| Logs | Structured JSON (pino) | No PII or secrets in logs (NFR-PRIV-001) |
| Secrets | Cloud secret manager. Never in env files committed to the repo. | NFR-SEC-004. The reference `.gitignore` already ignores `.env*`. |
| CDN / edge | **Cloudflare** (Dhaka PoP [Verify]) for storefront/QR static assets, images and PWA bundles | NFR-PERF-001 (BD users reach Singapore) [Confirmed Q-350] |

## 3. Compatibility matrix (to be confirmed at the stage-4 kickoff)

| Component | Must be compatible with | Status |
|---|---|---|
| NestJS 12 | Node 26 LTS, TypeScript 6, Fastify adapter, zod (Standard Schema), BullMQ, Socket.IO adapter, OpenAPI module | [Verify] each package's peer range |
| Drizzle (1.0 GA or pinned 0.x) | PostgreSQL 18, `node-postgres` driver, PG18 `uuidv7()` | [Verify] |
| BullMQ | Valkey 8.1/9.x (managed) | [Verify] (R-357) |
| Socket.IO adapter | Valkey pub/sub | [Verify] |
| Next.js 16.x | React 19.x, Tailwind v4, next-intl, Serwist/Workbox, static export for ops/kiosk | [Verify] by the ADR-006 spike |
| Dexie | Chrome/Android WebView versions on target devices (NFR-COMP-001) | [Verify] |
| Edge agent | Node 26 LTS SEA build, SQLite binding, Ubuntu Server LTS x64 (appliance) | [Verify] build; OS decided [Confirmed Q-306] |
| `packages/domain` | Runs unchanged in Node (api, worker, edge) and browsers (ops, kiosk, storefront) | Design constraint: no Node-only APIs |

## 4. Considered and not chosen

| Option | Why not (now) | Revisit when |
|---|---|---|
| **Microservices** | Small team, one domain, strong transactional needs across order/payment. The operations cost exceeds the benefit. Modular-monolith boundaries keep extraction possible ([ADR-001](../11-adr/ADR-001-modular-monolith.md)). | A context has independent scaling needs or its own team (e.g. Reporting, Integrations) |
| **GraphQL** | Commands need idempotency keys, simple HTTP caching and per-endpoint rate limits. Offline replay is command-oriented. REST + OpenAPI matches the reference client. | Many third-party consumers need flexible reads (public API, R4) |
| **MongoDB** | Money and orders need multi-document ACID transactions, relational integrity, RLS and SQL reporting | — |
| **Prisma** | RLS needs per-transaction `SET LOCAL` and explicit SQL, which works better with Drizzle. Prisma's query engine and migration model add friction for RLS-heavy designs ([ADR-004](../11-adr/ADR-004-orm-drizzle.md)). | Drizzle fails the ADR-004 fitness checks |
| **Electron-first desktop POS** | A heavy runtime per terminal and an auto-update burden on every POS. A PWA plus one edge agent per branch covers printing and offline needs. | Integrated card terminals or peripherals need native SDKs that the edge agent cannot broker (FR-PAY-016, R3) |
| **React Native-first** | Doubles the UI stack. Waiter/POS needs are met by a PWA on Android (FR-WTR-012). | App-store distribution or deep device APIs become required |
| **Firebase / BaaS** | Weak multi-tenant RLS and financial transaction guarantees, vendor lock-in, data-residency uncertainty | — |
| **Redis 8 (source-available/AGPL)** | Licence obligations for a SaaS operator. Valkey gives the same protocol under BSD. | Managed provider offers only Redis |
| **Separate analytics DB in R1** | Not needed at pilot scale | NFR-PERF-005 is breached on the replica |

## 5. Upgrade & lifecycle policy (feeds stage 10 — Maintain)
- Dependency updates arrive weekly through automated PRs. Security patches are merged within 72 h (critical) or 14 days (high), following the [delivery-lifecycle](../12-project-management/delivery-lifecycle.md) loop.
- Node and PostgreSQL: move to the next LTS or major within 6 months of its LTS promotion or the managed-service GA, and before EOL.
- Next.js and NestJS majors: upgrade in a dedicated change request with the full test suite and a staging soak.
- Edge agent and PWAs must stay backward compatible with the API for ≥ 2 minor API versions (NFR-UPG-002).

## 6. Sources (checked 2026-12-21)
- Node.js releases: https://nodejs.org/about/releases/ · schedule change: https://nodejs.org/en/blog/announcements/evolving-the-nodejs-release-schedule
- PostgreSQL 18.6 release notes: https://www.postgresql.org/docs/current/release-18-6.html · versioning: https://www.postgresql.org/support/versioning/
- NestJS: https://endoflife.date/nestjs · https://docs.nestjs.com/migration-guide
- Drizzle releases: https://orm.drizzle.team/docs/latest-releases · https://orm.drizzle.team/docs/v0-v1-changes
- Next.js 16.5: https://nextjs.org/blog/next-16-5 · upgrade guide: https://nextjs.org/docs/app/guides/upgrading/version-16
- Valkey vs Redis: https://betterstack.com/community/comparisons/redis-vs-valkey/ · https://aws.amazon.com/elasticache/redis/ · BullMQ: https://github.com/taskforcesh/bullmq/discussions/2484

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.3 | 2026-12-21 | CR-C45 PostgreSQL 18 on RDS verified in E0, fallback 17 for the pilot | CR-007 / APR-009 |
