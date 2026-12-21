# Network & Runtime

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [infra README](README.md), [deployment-and-infrastructure](../../07-architecture/deployment-and-infrastructure.md), [realtime](../../07-architecture/realtime.md), [multi-tenancy-and-config](../../07-architecture/multi-tenancy-and-config.md), [ADR-006](../../11-adr/ADR-006-nextjs-frontends-static-pwa.md), [ADR-011](../../11-adr/ADR-011-realtime-websocket.md), [api-guide](../api/api-guide.md)

This document applies to each workload account (dev, staging, prod), all in ap-southeast-1. The sizes are those in the [README §5](README.md).

## 1. Topology

```mermaid
flowchart TB
  user["Guests, staff devices, admin browsers"] --> cf["Cloudflare: DNS for the platform zone, TLS, DDoS, cache for static bundles and media"]
  agent["Edge agent (branch LAN)"] -->|"HTTPS sync + WSS directives"| cf
  cf --> waf["AWS WAF (on ALB)"]
  waf --> alb["ALB (public subnets): HTTPS 443 only, WebSocket upgrade"]
  subgraph vpc["VPC 10.20.0.0/16, 2 AZs"]
    subgraph app["Private app subnets"]
      api["ECS api (REST + Socket.IO)"]
      worker["ECS worker (outbox relay, BullMQ jobs, projections, purges)"]
      admin["ECS admin (Next.js SSR)"]
      sf["ECS storefront (Next.js SSR, QR)"]
      web["ECS web-static (immutable ops/kiosk PWA bundles)"]
      mig["ECS one-off task: migrate"]
    end
    subgraph data["Private data subnets (no route to the internet)"]
      rds[("RDS PostgreSQL Multi-AZ")]
      vk[("ElastiCache Valkey primary + replica")]
    end
    nat["NAT gateway per AZ"]
    vpce["VPC endpoints: S3 (gateway), ECR api/dkr, Secrets Manager, KMS, CloudWatch Logs, STS"]
  end
  alb --> api
  alb --> admin
  alb --> sf
  alb --> web
  api --> rds
  api --> vk
  worker --> rds
  worker --> vk
  mig --> rds
  api --> vpce
  worker --> vpce
  worker --> nat
  nat --> ext["Outbound: SMS provider, ACME CA, Sentry, OTel backend"]
  s3[("S3: media, exports, agent releases, static artefacts")] --- vpce
  r53["Route 53: delegated zone edge.platform-domain (agent A records, ACME TXT)"]
  worker --> r53
```

**Why `web-static` is a container.** The static-export PWAs (`ops`; `kiosk` in R2) are baked into an image whose paths are immutable per version, for example `/ops/1.4.2/…`. That makes them artefacts like everything else: built once, promoted by digest, rolled back by digest. Cloudflare caches them with long TTLs (immutable paths); `index.html` and the service-worker script are short-TTL. Branches pin a version through the app manifest ([deployment §8](../../07-architecture/deployment-and-infrastructure.md)).

## 2. VPC, subnets and security groups

| Item | Design |
|---|---|
| CIDR | dev `10.10.0.0/16`, staging `10.20.0.0/16`, prod `10.30.0.0/16`. Non-overlapping, so a later VPN or peering is possible. |
| AZs | 2 (`a`, `b`). Every tier spans both. |
| Subnets per AZ | public `/24` (ALB, NAT), app `/20` (ECS tasks), data `/24` (RDS, Valkey). The data subnets have no NAT route. |
| Egress | NAT gateway per AZ in prod (one shared in dev and staging). AWS services go through VPC endpoints, which keeps that traffic off NAT and the internet. |
| Flow logs | VPC flow logs → log-archive account (90 days hot, 1 year cold) |

| Security group | Inbound | Outbound |
|---|---|---|
| `sg-alb` | 443 from the Cloudflare IP ranges (AWS managed prefix list, kept current by a scheduled job). **No 80**; HTTP is redirected at Cloudflare. | app SG on the container ports |
| `sg-app` | Container ports from `sg-alb` only | `sg-rds` 5432, `sg-valkey` 6379, VPC endpoints 443, NAT 443 |
| `sg-rds` | 5432 from `sg-app` (and the migrate task, which uses `sg-app`) | none |
| `sg-valkey` | 6379 from `sg-app` | none |

**Origin protection.** The ALB accepts traffic only from Cloudflare ranges. A WAF rule also requires a per-environment origin header that Cloudflare adds; the value is a secret, see [secrets-and-config](secrets-and-config.md). Direct hits on the ALB DNS name are blocked.

## 3. ECS services

| Service | Port / health | Scaling (prod) | Shutdown | Notes |
|---|---|---|---|---|
| `api` | 3000. `/health/live` (process) and `/health/ready` (DB, Valkey, migrations at the expected version). The ALB uses `ready`. | Target tracking on CPU 60 % and ALB p95 latency; min 2, max 6 | `SIGTERM` → stop accepting, drain HTTP and close sockets with reason `server_restart` (clients reconnect, then resync), finish in-flight transactions; `stopTimeout` 60 s; ALB deregistration delay 30 s | Socket.IO with the **Valkey adapter**; **WebSocket-only transport** (no long-polling), so **no sticky sessions** are needed (closes the ADR-011 "decide in deployment design" item); ALB idle timeout 120 s, Socket.IO ping 25 s |
| `worker` | No inbound. Health = heartbeat key in Valkey plus the ECS container health command. | Min 2. Step scaling on BullMQ queue depth (> 500 waiting for 2 min → +1, max 4). | Finish the current job (BullMQ graceful close, 60 s); the outbox relay releases its advisory lock | One active outbox relay per partition (advisory lock) ([ADR-010](../../11-adr/ADR-010-outbox-domain-events.md)). Purges run as `app_platform` ([retention](../data-model/retention-and-partitioning.md)). |
| `admin` | 3001 `/api/health` | Min 2, max 3 | Next.js graceful | Session cookie `__Host-` prefixed; CSRF per ADR-012 |
| `storefront` | 3002 `/api/health` | Min 2, max 4 (QR peaks follow meal times) | Next.js graceful | Guest token cookie `__Host-guest` |
| `web-static` | 8080 `/healthz` | Min 2 | Instant | Serves immutable bundles. Cache headers: `immutable, max-age=31536000` on versioned paths; `no-cache` on the entry points. |
| `migrate` (task) | — | Run once per release, before rollout | — | Runs as the migration role (see §4). Lock timeout 5 s, statement timeout per step, concurrent index builds. |

**Task settings**
- arm64 (Graviton);
- read-only root filesystem with a tmpfs for `/tmp`;
- non-root user;
- no SSH or ECS Exec in prod except BreakGlass, which is audited;
- logs to stdout (JSON) → OTel collector sidecar → backend (see [observability](observability.md));
- secrets injected by ECS from Secrets Manager ARNs, never baked into images.

**Deployments**
- ECS rolling with circuit breaker and automatic rollback on failed health checks;
- `minimumHealthyPercent` 100, `maximumPercent` 200, giving zero planned downtime (NFR-UPG-001);
- every deploy references an image **digest**, never a tag.

## 4. PostgreSQL (RDS)

| Item | Design |
|---|---|
| Engine | PostgreSQL 18 (as the DDL is written; [Verify] RDS availability at build time, otherwise the latest RDS major with `uuidv7()` replaced by the app-side generator, which the design already uses) |
| Topology | Multi-AZ instance (standby in the second AZ). A read replica for reporting is added only when load requires (deployment §11). |
| Storage | gp3, encrypted with a customer-managed KMS key, storage autoscaling to 500 GB |
| Parameters | `rds.force_ssl=1`, `log_min_duration_statement=500ms`, `idle_in_transaction_session_timeout=60s`, `statement_timeout` per role, `pg_stat_statements` |
| Roles | `app_runtime`, `app_platform`, `app_readonly` (000_foundation.sql), plus a **migration owner** role that owns the schemas and runs DDL. The migration role is not yet in the DDL (CR candidate, see the report section of the D-09 review). Credentials per role in Secrets Manager with rotation. |
| Pooling | **R1: application-side pools only.** node-postgres, 10 connections per `api` task and 5 per `worker` task; at most about 80 connections in prod. The tenant context is set **per transaction** with `set_config('app.tenant_id', $1, true)` (the same as `SET LOCAL`), so there is no session state to leak between requests. |
| Pooling (later) | If connection count becomes the limit, add **PgBouncer in transaction mode** as an ECS service. It is safe because the context is transaction-scoped. **RDS Proxy is not chosen:** it pins a connection to the client session when it sees `SET` statements, which would defeat pooling with this pattern ([Verify] current pinning rules before revisiting). |
| Backups | See [backup-restore-dr](backup-restore-dr.md) |
| Access | No public endpoint. Humans query prod only through a BreakGlass bastion task (SSM port forwarding), read-only role by default. |

## 5. Valkey (ElastiCache)

| Use | Keys / DB | Persistence | Note |
|---|---|---|---|
| BullMQ queues | `bull:*` | AOF every second; Multi-AZ replica | Not a system of record: jobs can be rebuilt from `core.outbox_event` ([deployment §10](../../07-architecture/deployment-and-infrastructure.md)) |
| Socket.IO adapter | pub/sub channels | n/a | Fan-out across `api` tasks |
| Rate limits, short caches | `rl:*`, `cache:*` | — | Evictable; `maxmemory-policy` = `volatile-lru` so queue keys (no TTL) are never evicted |

TLS in transit and AUTH token (Secrets Manager) are on. Snapshots are daily, kept 7 days.

## 6. S3 buckets

| Bucket (per env) | Content | Access | Lifecycle |
|---|---|---|---|
| `media` | Product and brand images (presigned uploads, resized by the worker) | Private. Read through a CloudFront origin with Origin Access Control, which Cloudflare caches in front of. | Versioning; cross-region replication to ap-south-1 |
| `exports` | Report and audit exports | Private, presigned download (short TTL) | Expire after 30 days (regenerable) |
| `agent-releases` (shared-services) | Signed edge-agent packages and manifests | Read by agents through presigned URLs from `syn_getAgentUpdateOffer` | Keep all released versions |
| `audit-cold` (log-archive) | Detached audit partitions (retention class A) | Write-once (Object Lock, compliance mode) | ≥ 6 years (NFR-AUD-001) |

All buckets have Block Public Access on, SSE-KMS, TLS-only bucket policies and access logs to log-archive.

## 7. Edge: Cloudflare, WAF and rate limits

**DNS split**
- **Cloudflare** is authoritative for the platform zone. It proxies `api.`, `admin.`, `app.` (ops PWA), `qr.` (storefront) and `media.`.
- **`edge.<platform-domain>` is delegated to a Route 53 hosted zone** in shared-services. The cloud writes the agent A records (`<agent-id>.edge.<platform-domain>` → the agent's LAN IP) and the ACME `_acme-challenge` TXT records there, through an IAM role used only by the worker's certificate job (ADR-007, [sync protocol §9.4](../sync/offline-sync-protocol.md)).
- These records are **DNS only**, never proxied, because they resolve to private LAN addresses.

**TLS**
- Cloudflare full (strict) to the ALB, with an ACM certificate on the ALB;
- HSTS with preload on the web hosts;
- minimum TLS 1.2 (NFR-SEC-003).

**Rate limits** (NFR-SEC-006, FR-QR-010) are enforced in two layers.

| Layer | Rule | Limit (initial) | Action |
|---|---|---|---|
| Cloudflare / AWS WAF | Per IP on `qr.` and the guest API paths (`/api/v1/guest/*`) | 300 requests / 5 min | Managed challenge, then block |
| AWS WAF | Per IP on sign-in and PIN endpoints | 20 / 5 min | Block 15 min |
| AWS WAF | AWS managed rule groups: common, known bad inputs, SQLi, IP reputation | — | Block (count mode for the first week in staging) |
| Application (Valkey) | Per guest token: service requests per type (FR-QR-010) and order submissions per session | From settings (CR-C27 key) | `429 RATE_LIMITED` with `Retry-After` |
| Application | Per tenant and per device token on write endpoints | 60 orders/min/branch burst (NFR-SCAL-002) × 2 headroom | `429 RATE_LIMITED` |

## 8. Outbound dependencies

| Dependency | From | Path | Failure behaviour |
|---|---|---|---|
| SMS provider (Q-311) | worker | NAT | Retry with backoff; notification falls back to in-app |
| ACME CA (Let's Encrypt or equivalent) | worker (certificate job) | NAT | Renew 30 days ahead; alert when a certificate has < 14 days left |
| Sentry, OTel backend | all | NAT | Buffer locally and drop when full; never block requests |
| Payment gateways | — | — | R2 (R1 payments are recorded at the POS, with no gateway calls) |
