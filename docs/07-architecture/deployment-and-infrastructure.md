# Deployment & Infrastructure

> Status: Baseline v1.3 · Lifecycle stage: 2 — Document · Related: [ADR-015](../11-adr/ADR-015-hosting-region.md), [ADR-005](../11-adr/ADR-005-monorepo-and-app-split.md), [architecture-overview](architecture-overview.md), [offline-and-sync](offline-and-sync.md), [security-architecture](security-architecture.md), [tech-stack](../08-tech-stack/tech-stack.md), [engineering-standards](../12-project-management/engineering-standards.md), [delivery-lifecycle](../12-project-management/delivery-lifecycle.md)

All content is **[Proposed]** unless tagged otherwise. **Provider decided [Confirmed Q-350]:** AWS, primary region Singapore (ap-southeast-1), backups in Mumbai (ap-south-1), Cloudflare CDN ([ADR-015](../11-adr/ADR-015-hosting-region.md)). The diagrams use neutral terms (managed Postgres, managed Redis/Valkey, object storage); the AWS mapping is in the component table in section 3.

## 1. Environments

| Environment | Purpose | Data | Deploy trigger | Access |
|---|---|---|---|---|
| `local` | Developer machine via Docker Compose (Postgres, Redis, MinIO/S3 emulator, mail catcher, gateway mocks) | Seed data | Manual | Developer |
| `dev` | Shared integration of `main` | Synthetic | Every merge to `main` | Team |
| `staging` | Release candidate; gateway **sandboxes**; hardware lab; UAT | Synthetic + anonymized samples only | Release branch / tag `rc-*` | Team, QA, product owner |
| `pilot` | Production-grade, restricted to pilot tenants (D4) | Real | Approved release (stage 9) | Pilot clients |
| `prod` | General availability | Real | Approved release | Clients |

`pilot` can be the production environment with an entitlement-gated pilot cohort instead of a separate stack, which avoids a second production estate **[Confirmed Q-313 · APR-009]**: the pilot runs in the prod estate as an entitlement-gated pilot cohort. Production data is never copied to lower environments.

## 2. Hosting and region

- **Primary region: AWS Singapore (ap-southeast-1); cross-region backups: AWS Mumbai (ap-south-1)** [Confirmed Q-350]. A week-long latency study from BD ISPs and mobile networks runs before go-live; if Mumbai is clearly faster, the regions are swapped, which is cheap because everything is infrastructure as code. Expected RTT from Dhaka: tens of milliseconds **[Assumption R-307]**.
- **Data residency [Confirmed Q-314 · G-LEGAL]:** cross-border hosting proceeds with R1 data minimization, data-classification tags (NFR-PRIV-003), a DPA template and a privacy notice. Legal counsel signs off at G-LEGAL before R1 go-live; the end of the PDPO 2025 transition (~May 2027) triggers a review (R-501). If it does, the architecture supports a BD-hosted deployment because it is container-based with no proprietary managed-service lock-in in the core (Postgres, Redis, S3-compatible storage).
- Customer-facing static assets (storefront, QR menu, images, static PWA bundles) are served through **Cloudflare**, which has a Dhaka PoP [Confirmed Q-350; Verify PoP list at setup].

## 3. Runtime topology (cloud)

```mermaid
flowchart TB
  cdn["CDN: storefront assets, images, static PWA bundles"]
  waf["WAF + load balancer (TLS, WebSocket upgrade)"]
  subgraph Compute["Container platform"]
    api["api x N (REST + realtime)"]
    worker["worker x N (outbox relay, jobs, webhooks, projections)"]
    adm["admin (Next.js SSR)"]
    sf["storefront (Next.js SSR)"]
  end
  pg[("Managed PostgreSQL: primary + standby, PITR, read replica for reporting (later)")]
  redis[("Managed Redis")]
  s3[("Object storage")]
  secm["Secrets manager / KMS"]
  obs["Observability: logs, metrics, traces, Sentry"]
  cdn --> waf
  waf --> api
  waf --> adm
  waf --> sf
  api --> pg
  api --> redis
  worker --> pg
  worker --> redis
  api --> s3
  worker --> s3
  api --> secm
  worker --> secm
  api --> obs
  worker --> obs
```

| Component | Choice | Notes |
|---|---|---|
| Containers | OCI images built in CI, one per app (`api`, `worker`, `admin`, `storefront`); `ops`/`kiosk` are static bundles on CDN + edge agent | Non-root, read-only filesystem, minimal base image |
| Orchestration | **AWS ECS on Fargate** for `api`, `worker`, `admin`, `storefront` in R1 [Confirmed Q-350]. Kubernetes only if justified later. | Avoid early operational overhead (YAGNI) |
| PostgreSQL | **Amazon RDS for PostgreSQL**, Multi-AZ standby, **point-in-time recovery**, encrypted | Connection pooling in transaction mode, compatible with `SET LOCAL` [Verify — see [multi-tenancy-and-config](multi-tenancy-and-config.md)] |
| Redis | **Amazon ElastiCache for Valkey**, persistence enabled for BullMQ | Separate logical DBs or instances for queues and cache when load requires |
| Object storage | **Amazon S3**, private buckets, presigned uploads | Image resizing by worker |
| DNS/TLS | Managed DNS; automated certificates; wildcard for `*.storefront-domain`; custom domains R2. **Edge-agent LAN hostnames** `<agent-id>.edge.<platform-domain>`: the cloud writes an A record pointing to the agent's LAN IP and obtains a publicly trusted certificate per agent via **ACME DNS-01**, then delivers it to the agent over its authenticated channel and renews it before expiry [Confirmed Q-357] | [Verify] certificate automation for tenant custom domains; ACME rate limits for many agents (per-agent names vs a per-branch wildcard) |
| Secrets | **AWS Secrets Manager** + KMS | Runtime injection only |
| Infrastructure as code | Terraform/OpenTofu for all cloud resources | Reviewed like code; keeps the region swap and a later BD-local option (ADR-015 option D) cheap |

## 4. CI/CD (GitHub Actions)

```mermaid
flowchart LR
  pr["Pull request"] --> l["Lint + format + boundary rules"]
  l --> t["Typecheck"]
  t --> u["Unit tests"]
  u --> i["Integration tests (Testcontainers Postgres/Redis)"]
  i --> c["Contract tests (OpenAPI)"]
  c --> s["SCA + secret scan + license check"]
  s --> b["Build images/bundles (Turborepo cache)"]
  b --> m["Migration dry-run on ephemeral DB"]
  m --> ok["PR green: review + approve"]
  ok --> main["Merge to main"]
  main --> dev["Deploy dev + E2E smoke"]
  dev --> rc["Tag rc: deploy staging, E2E, DAST, perf"]
  rc --> appr["Release approval (stage 9 gate)"]
  appr --> prod["Deploy pilot/prod (rolling) + smoke + monitor"]
```

- Only affected packages build and test (Turborepo).
- Artifacts are built once and promoted across environments (same image digest).
- Release approval is a manual gate in the CI environment protection rules, recorded in the release checklist ([templates/release-checklist](../12-project-management/templates/release-checklist.md)).

## 5. Release and rollback

| Topic | Policy |
|---|---|
| Strategy | Rolling deployment for API/worker; health-checked; outside peak service hours by default (lunch 12:00–15:00 and dinner 19:00–23:00 BST are **freeze windows** [Assumption R-308]) |
| Feature exposure | New features ship dark and are enabled per tenant/branch through entitlements/config (pilot cohort first) |
| Rollback (app) | Redeploy previous image digest (≤ 10 min) |
| Rollback (DB) | **Expand/contract** migrations only, so the previous app version runs against the new schema. Destructive "contract" steps ship one release later. No down-migrations in production; forward fixes. |
| Device apps | `ops`/`kiosk` bundles are versioned. Devices update at safe points (no open order on screen) and can be pinned to the previous version per branch. |
| Communication | Release notes and maintenance notices to tenants (FR-PLT-015, R3; manual in R1–R2) |

## 6. Database migration procedure

1. Write the migration (SQL/Drizzle kit) plus RLS policies for new tables (a CI check fails if a tenant table lacks RLS).
2. CI applies all migrations on an ephemeral DB and runs the integration suite.
3. Staging: apply; run the regression and performance smoke.
4. Production: run a separate **migration job** before the app rollout with role `app_migrator` (schema owner, **no BYPASSRLS**; tenant tables force RLS, so backfills set the tenant context like the app; defined in `000_foundation.sql`, CR-007); use lock timeouts; add large indexes concurrently; backfills as batched jobs.
5. Verify: schema checksum, smoke tests; record in the release record.

## 7. Edge agent distribution and updates

| Topic | Design |
|---|---|
| Packaging | **Platform-managed appliance**: a fanless mini-PC with an Ubuntu Server LTS image, the agent as a systemd service, disk encryption and remote management. Pre-imaged spare appliance per city/cluster for fast swap [Confirmed Q-306 · G-SITE]. A Windows installer is not built in R1. |
| Provisioning | Image flashed and paired in our workshop (pairing code, EDGE_AGENT role) → shipped → plugged into UPS and LAN → reports its LAN IP → cloud creates the DNS record and issues the DNS-01 certificate → devices at the branch are paired and grant Local Network Access permission [Confirmed Q-357] |
| Release stages | **CANARY → PILOT → STABLE** (lab and internal branches, then pilot branches, then all), plus a **per-branch hold** that freezes a branch on its current release during an incident (`syn.agent_release`, SCR-EDG; CR-007) |
| Update flow | Agent polls the cloud for the release of its stage; downloads a signed package; verifies the signature; installs at a **quiet time** (no open orders, or within a configured maintenance window); health check; **auto-rollback** to the previous version if the health check fails |
| Compatibility | Agent version N must support the cloud API N and N-1; the cloud supports agent N-1 (NFR-UPG-002) |
| Static bundles | The agent keeps the matching `ops`/`kiosk` bundle versions as a **recovery path only**; devices normally run from the service-worker cache of the cloud origin ([ADR-006](../11-adr/ADR-006-nextjs-frontends-static-pwa.md)) [Confirmed Q-357] |
| Inventory | Platform dashboard shows agent versions per branch (FR-PLT-010) |

## 8. Device app versioning

- The server keeps **N-1 compatibility** for device and agent APIs. Breaking changes need a new API version and a deprecation window (NFR-UPG-002).
- Devices report `appVersion` in every request header (`X-App-Version`). The server can return `426 UPGRADE_REQUIRED` for versions below the minimum (NFR-UPG-002). This is never triggered during an open shift without warning.
- An offline device that returns with an old app version can still **replay its outbox** against the N-1 contract before upgrading.

## 9. Observability

| Signal | Implementation | Key content |
|---|---|---|
| Logs | Structured JSON; OpenTelemetry log correlation | `traceId`, `tenantId`, `branchId`, `deviceId`, `userId` (pseudonymous), `orderId`/`checkId` where relevant; PII scrubbed |
| Traces | OpenTelemetry SDK in API/worker/edge agent | HTTP → DB → outbox → job spans linked by trace context in event headers |
| Metrics | OpenTelemetry metrics → time-series backend | API latency per route (p50/p95/p99), order submit rate, outbox lag, queue depth, webhook processing lag, realtime connections, sync queue depth per branch, printer failures |
| Errors | Sentry (frontends + backend + edge agent) with release tagging | Source maps uploaded in CI; PII scrubbing |
| Business monitors | Synthetic checks | QR menu load per region, order submission canary tenant, gateway sandbox ping |

**Alerting (NFR-OBS-002)**, routed to on-call:
- Outbox lag > 30 s.
- Any DLQ entry for payments.
- Webhook verification failures spike.
- Branch offline > 2 h.
- Edge agent heartbeat missing.
- Order submit error rate > 1 % for 5 min.
- p95 order submission above the NFR-PERF-002 target.
- DB replication lag, storage > 80 %.
- Projection reconciliation mismatch.

## 10. Backups and disaster recovery

| Item | Target / practice |
|---|---|
| RPO / RTO | Per NFR-DR-001: proposed **RPO ≤ 5 min, RTO ≤ 4 h** for the cloud platform [Proposed — confirm in [non-functional](../04-requirements/non-functional.md)] |
| Postgres | Continuous WAL archiving / PITR (≥ 14 days) + daily snapshots retained 35 days + monthly retained 12 months; cross-region copy of daily snapshots to **ap-south-1 (Mumbai)** [Confirmed Q-350]; **cross-region automated-backup replication** keeps PITR in the DR region, so RPO ≤ 5 min also holds for region loss (approved at APR-009, CR-007) |
| Redis | Not a system of record. Queues are recoverable from the outbox, so a Redis loss means delayed jobs, not lost data. |
| Object storage | Versioning + cross-region replication for menu assets; exports are regenerable |
| Edge agent | Local queue persisted on disk; the cloud is authoritative after sync. Agent replacement = swap in the pre-imaged spare, pair + resync; POS invoice counters resume from max(cloud, agent, device) ([offline-and-sync](offline-and-sync.md#91-invoice-numbering-per-register-series-fr-syn-006-fr-bil-005-br-bil-012)). |
| Restore drills | Quarterly restore of production backup to an isolated environment with verification queries (NFR-DR-002); results recorded |
| Region failure | Documented runbook to restore into the secondary region from cross-region snapshots (RTO target above). During a cloud outage, branches run LAN_ONLY ([offline-and-sync](offline-and-sync.md)), which is the business continuity mechanism. |

## 11. Capacity and scaling path

| Stage | Expected load [Assumption R-309] | Setup |
|---|---|---|
| Pilot (R1) | 1–5 tenants, ≤ 10 branches, ≤ 100 devices. Reference pilot branch: 25 tables, 2 POS, 4 waiter devices, 2 KDS, 3 printers, peak ~120 orders/hour [Confirmed Q-103 · G-SITE] | 2 API, 1–2 worker replicas; single Postgres primary + standby |
| Early growth (R2) | ≤ 100 tenants, ≤ 300 branches | Autoscale API on CPU/latency; worker per-queue concurrency; Redis sizing |
| Scale (R3+) | ≤ 500 tenants, ≤ 2,000 branches, ≤ 10k devices (NFR-SCAL-001) | Reporting read replica; partition large append-only tables; separate realtime replicas from REST if socket count dominates; dedicated queue Redis |

Scaling decisions follow load tests and production metrics, not anticipation (guideline §19).

## 12. Cost considerations

- R1 runs on a small footprint: managed Postgres (small instance with standby), managed Redis, 2–4 small containers, object storage + CDN, observability on a free/low tier. Monthly cost is in the low hundreds of USD **[Assumption R-310 — estimate to validate with provider pricing]**.
- Main cost drivers as the platform grows: Postgres size and IOPS, observability ingestion volume (control with sampling and log levels), SMS volume (pass-through to tenants where possible), CDN egress for images (image optimization).
- Per-tenant cost visibility: tag resources and meter key usage (orders, SMS, storage) to support pricing decisions (the business model is still open — see [vision](../01-overview/vision.md)).

## 13. Open items

- **Q-313 — Answered 2026-12-21 [Confirmed Q-313 · APR-009]:** no separate `pilot` stack; the pilot runs in the prod estate as an entitlement-gated pilot cohort ([infra §4](../13-detailed-design/infra/README.md#4-q-313-separate-pilot-environment-or-production-with-a-pilot-cohort)).
- **Q-314 — Answered 2026-12-21:** cross-border hosting proceeds with safeguards; legal sign-off at G-LEGAL (section 2) [Confirmed Q-314 · G-LEGAL].

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.3 | 2026-12-21 | Q-313 answered (APR-009); CR-C42 `app_migrator` without BYPASSRLS; CR-C43 agent release stages; CR-C47 cross-region backup replication | CR-007 / APR-009 |
