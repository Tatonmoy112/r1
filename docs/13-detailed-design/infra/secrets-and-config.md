# Secrets & Configuration

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [infra README](README.md), [security-architecture](../../07-architecture/security-architecture.md), [multi-tenancy-and-config](../../07-architecture/multi-tenancy-and-config.md), [ADR-012](../../11-adr/ADR-012-authentication-devices-pin.md), [key-and-secret-rotation](runbooks/key-and-secret-rotation.md)

## 1. Rules (NFR-SEC-004)
1. **No secret value is ever in the repository, an image, an agent image, a log, a ticket or this documentation.** gitleaks runs on every PR and nightly on history.
2. Secrets live in **AWS Secrets Manager**, encrypted with a customer-managed KMS key per environment. They are injected by ECS at task start (`secrets:` with an ARN) and read nowhere else.
3. CI holds **no cloud credentials**; it uses OIDC roles ([ci-cd-pipeline §3](ci-cd-pipeline.md)).
4. Every secret has an owner, a rotation period of **≤ 90 days** unless stated, and a runbook.
5. The **edge agent image contains no secret.** Each agent creates its own keys at first boot. Its device token comes from pairing, and its TLS key never leaves it (NFR-SEC-008). The only thing baked into the image is the **public** release-signing key, which is pinned.
6. Tenant integration credentials (payment gateways in R2, tenant SMS sender IDs) are **data, not platform secrets**. They are stored per tenant with envelope encryption under a KMS key, and only the Integrations context can read them ([security-architecture §5](../../07-architecture/security-architecture.md)).

## 2. Secret inventory (names only)

| Name (per env) | Purpose | Owner | Rotation | Consumers | Storage |
|---|---|---|---|---|---|
| `r1/<env>/db/app_runtime` | DB login for API and worker requests (RLS-bound) | Platform team | 30 days, automatic (Secrets Manager rotation, alternating users) | api, worker | Secrets Manager |
| `r1/<env>/db/app_platform` | DB login for the outbox relay, purges, pre-tenant lookups (BYPASSRLS) | Platform team | 30 days, automatic | worker, api (definer calls only) | Secrets Manager |
| `r1/<env>/db/app_readonly` | Reporting reads | Platform team | 90 days, automatic | worker (report jobs) | Secrets Manager |
| `r1/<env>/db/migrator` | Schema owner, runs DDL | Platform team | 90 days, automatic | migrate task only | Secrets Manager |
| `r1/<env>/db/master` | RDS master user, break-glass only | Tech lead | Managed by RDS, rotated after every use | Nobody routinely | RDS-managed secret |
| `r1/<env>/valkey/auth` | Valkey AUTH token | Platform team | 90 days (dual-token rotation) | api, worker | Secrets Manager |
| `r1/<env>/auth/session-signing` | Signs admin and staff session tokens (ADR-012) | Security owner | 90 days, with a `kid` and an overlap window | api, admin | Secrets Manager (key set JSON) |
| `r1/<env>/auth/device-token-signing` | Signs device tokens issued at pairing | Security owner | 90 days, `kid` overlap equal to the device token lifetime (30-day rotation of tokens) | api | Secrets Manager |
| `r1/<env>/auth/qr-table-token-hmac` | HMAC for table QR tokens (versioned `kid`, so printed QRs stay valid) | Security owner | 180 days, old `kid` accepted until QRs are regenerated (FR-QR-001) | api, storefront | Secrets Manager |
| `r1/<env>/auth/guest-cookie-key` | Encrypts and authenticates the `__Host-guest` cookie | Security owner | 90 days, `kid` overlap = idle timeout (30 min) | storefront, api | Secrets Manager |
| `r1/<env>/auth/csrf-key` | CSRF token HMAC | Security owner | 90 days | admin, api | Secrets Manager |
| `r1/<env>/crypto/field-dek` | Data-encryption keys for customer phone/email and tenant integration credentials (envelope) | Security owner | KMS key rotates yearly; DEKs re-wrapped | api, worker | KMS (`alias/r1-<env>-field`) |
| `r1/<env>/crypto/phone-hash-key` | Keyed hash for searchable phone numbers | Security owner | On compromise only (rotation means a re-hash job) | api | Secrets Manager |
| `r1/<env>/edge/origin-header` | Shared header value proving that traffic came through Cloudflare | Platform team | 90 days | Cloudflare (transform rule), WAF rule | Secrets Manager + Cloudflare |
| `r1/<env>/sms/provider` | SMS provider API credentials (Q-311) | Platform team | Per provider policy, ≤ 90 days | worker | Secrets Manager |
| `r1/<env>/observability/otel-ingest` | Telemetry backend ingest token | Platform team | 90 days | OTel collector sidecars | Secrets Manager |
| `r1/<env>/observability/sentry-dsn` | Sentry DSN. Not a secret in browsers (it is public by design); kept here for server apps to manage it centrally | Platform team | On abuse | all apps | SSM Parameter (String) |
| `r1/shared/signing/cosign` | Image signing | Security owner | KMS asymmetric key, yearly | CI (`gha-ecr-push`) | KMS (`alias/r1-cosign`) |
| `r1/shared/signing/agent-release` | Signs edge-agent release bundles; the public half is pinned in the agent image | Security owner | 2 years, overlapping keys (the agent image carries the current and the next public key) | `agent-release.yml` | KMS asymmetric key |
| `r1/shared/dns/edge-acme-role` | IAM role (not a secret value) that the certificate job assumes to write `edge.` zone records | Platform team | n/a (role) | worker (certificate job) | IAM |

Secrets Manager logs every access in CloudTrail (log-archive). An alert fires on any read of `db/master` or on a read from an unexpected principal ([observability](observability.md)).

## 3. Environment variables (validated at boot)

Every service declares its configuration as a **zod schema** in `packages/config`. At start-up the process parses `process.env` and **exits non-zero** on any missing or invalid value. ECS sees the failed health check, and the deployment circuit breaker rolls back.

| Variable | Example | Note |
|---|---|---|
| `NODE_ENV`, `APP_ENV` | `production`, `prod` | `APP_ENV` selects nothing secret, only the behaviour flags allowed per environment |
| `PORT` | `3000` | |
| `DATABASE_URL_*` | Injected from the secrets above, one per role | Never logged; the logger redacts by key |
| `VALKEY_URL`, `VALKEY_AUTH` | Injected | |
| `PUBLIC_BASE_URL`, `QR_BASE_URL`, `EDGE_DOMAIN` | `https://api.<platform-domain>`, …, `edge.<platform-domain>` | Must be https |
| `OTEL_EXPORTER_OTLP_ENDPOINT`, `OTEL_SERVICE_NAME`, `OTEL_RESOURCE_ATTRIBUTES` | collector sidecar | `deployment.environment`, `service.version` = image digest |
| `SENTRY_DSN`, `SENTRY_RELEASE` | | Release = git SHA |
| `FEATURE_FLAGS_SOURCE` | `db` | Feature exposure is per tenant through entitlements (ADR-013), not env vars |
| `MIN_DEVICE_APP_VERSION`, `MIN_AGENT_VERSION` | `1.3.0` | Drives `426 UPGRADE_REQUIRED` (NFR-UPG-002) |

Browser bundles get only **public** values, from a generated `public-config.json` per environment. No secret can reach a static bundle: the schema separates server and public keys, and a build check fails if a server key is referenced from client code.

## 4. Configuration precedence

| Layer | Holds | Changed by | Example |
|---|---|---|---|
| 1. Code defaults | Safe defaults | Developers (PR) | Pool sizes |
| 2. Environment variables / SSM parameters | Per-environment infrastructure settings | Infra stacks (PR) | URLs, min app versions, log level |
| 3. Platform settings (DB, `cfg` context) | Plans, entitlements, platform defaults | Platform admins (audited) | Plan limits (FR-PLT-003) |
| 4. Tenant / brand / branch settings (DB) | Business configuration, resolved tenant → brand → branch | Tenant admins (audited, versioned, FR-CFG-007) | `offline.max_hours`, `channel.qr.mode`, `ordering.acceptance_timeout_minutes` |

A higher layer never overrides a lower layer's security minimums. For example, a tenant cannot raise `offline.max_hours` above the platform maximum, and cannot turn off audit. The business settings registry and its keys are in the [seed](../data-model/seed.md).
