# Infrastructure & CI/CD Design (D-09)

> Status: Approved v1.0 (Wave C, APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [deployment-and-infrastructure](../../07-architecture/deployment-and-infrastructure.md), [security-architecture](../../07-architecture/security-architecture.md), [tech-stack](../../08-tech-stack/tech-stack.md), [ADR-005](../../11-adr/ADR-005-monorepo-and-app-split.md), [ADR-007](../../11-adr/ADR-007-offline-edge-agent.md), [ADR-015](../../11-adr/ADR-015-hosting-region.md), [non-functional](../../04-requirements/non-functional.md)

D-09 turns the architecture-level deployment view ([deployment-and-infrastructure](../../07-architecture/deployment-and-infrastructure.md)) into a **build-ready infrastructure and delivery design** for the R1 pilot. Phase 3 (epic E0 "Engineering foundation") implements it as Terraform/OpenTofu code and GitHub Actions workflows.

**Fixed inputs**

| Topic | Decision | Source |
|---|---|---|
| Region | Primary **AWS Singapore (ap-southeast-1)**; backups and the DR target in **AWS Mumbai (ap-south-1)** | Q-350, ADR-015 |
| Compute | ECS on Fargate | |
| Data | RDS for PostgreSQL Multi-AZ, ElastiCache for Valkey, S3 | |
| Edge and DNS | Cloudflare CDN (Dhaka PoP) for static assets and PWA bundles; ALB + AWS WAF for the APIs; Route 53 for DNS, including the edge-agent records `<agent-id>.edge.<platform-domain>` and ACME DNS-01 | ADR-006, ADR-007 |
| Secrets | Secrets Manager + KMS | |
| Infra as code | Terraform/OpenTofu | |
| CI/CD | GitHub Actions with OIDC; no long-lived cloud keys anywhere | |

**What is not decided here:** application code, the observability vendor contract, and the final cost. Those come in Phase 3. Values marked **[Estimate]** are planning numbers.

## 1. Documents
| File | Content |
|---|---|
| [network-and-runtime](network-and-runtime.md) | VPC and subnets, security groups, ECS services, RDS and pooling, Valkey, S3, CDN, WAF and rate limits, DNS |
| [terraform-module-map](terraform-module-map.md) | Modules, remote state, per-environment stacks, naming and tagging, drift detection, review policy |
| [ci-cd-pipeline](ci-cd-pipeline.md) | Workflows per trigger, required checks, OIDC roles, build once / promote by digest, SBOM and signing, migrations, bundle and agent releases |
| [secrets-and-config](secrets-and-config.md) | Secret inventory (names only), env-var schema, configuration precedence |
| [observability](observability.md) | OpenTelemetry pipeline, dashboards, SLOs, the alert catalog mapped to every R1 NFR it serves |
| [backup-restore-dr](backup-restore-dr.md) | RPO/RTO, backup schedule, cross-region copies, restore drills, region failure |
| [edge-agent-appliance](edge-agent-appliance.md) | Appliance image pipeline, hardening, key custody, signed staged updates, provisioning and spare swap |
| [runbooks/](runbooks/restore-drill.md) | [Restore drill](runbooks/restore-drill.md) · [Region failover](runbooks/region-failover.md) · [Edge-agent replacement](runbooks/edge-agent-replacement.md) · [Key and secret rotation](runbooks/key-and-secret-rotation.md) · [Incident response](runbooks/incident-response.md) · [Release rollback](runbooks/release-rollback.md) |

## 2. Environments

| Environment | Purpose | Where it runs | Data | Deployed by |
|---|---|---|---|---|
| `local` | Developer loop | Docker Compose: PostgreSQL 18, Valkey, MinIO (S3 API), Mailpit, gateway and SMS mocks, edge-agent simulator, ESC/POS printer emulator | Seed + synthetic fixtures (D-08 `fx-*`) | Developer |
| `dev` | Integration of `main` | AWS account **dev** | Synthetic, rebuildable | Every merge to `main` |
| `staging` | Release candidates, E2E, DAST, performance, UAT, hardware lab | AWS account **staging**, same topology as prod but smaller | Synthetic production-like volume (`fx-volume-pilot`); never production data | Tag `rc-*` |
| `prod` | Pilot cohort and, later, general availability | AWS account **prod** | Real | Approved release (stage 9 gate) |

`pilot` is **not** a separate estate in this design. See §4 for the Q-313 recommendation.

## 3. AWS account layout (AWS Organizations)

```mermaid
flowchart TB
  root["Organization root (management account: billing, Organizations, IAM Identity Center only)"]
  subgraph sec["OU Security"]
    logs["log-archive: CloudTrail org trail, Config, ALB/WAF/VPC flow logs (immutable S3, Object Lock)"]
    audit["security-tooling: GuardDuty, Security Hub, IAM Access Analyzer (delegated admin)"]
  end
  subgraph shared["OU Shared"]
    ss["shared-services: ECR (images), Route 53 public zones, CI OIDC trust, artefact buckets"]
  end
  subgraph wl["OU Workloads"]
    dev["dev"]
    stg["staging"]
    prod["prod"]
  end
  subgraph dr["OU Recovery"]
    bk["backup-vault: cross-region (ap-south-1) backup copies, AWS Backup vault lock"]
  end
  root --> sec
  root --> shared
  root --> wl
  root --> dr
```

**Service control policies (guardrails)**

| SCP | Applies to | Effect |
|---|---|---|
| Region allowlist | All except management | Only ap-southeast-1, ap-south-1 and global services (IAM, Route 53, CloudFront for ACM if used, Organizations). Keeps data where the privacy notice says (G-LEGAL). |
| Deny root user | All member accounts | Root actions denied except break-glass recovery |
| Protect security baseline | All | Deny disabling CloudTrail, Config, GuardDuty, Security Hub, or deleting the log-archive buckets |
| Deny IAM users with keys | Workloads, shared | `iam:CreateAccessKey` denied: humans use IAM Identity Center, CI uses OIDC roles (NFR-SEC-004) |
| Protect backups | backup-vault, prod | Deny deleting recovery points and changing vault lock |
| Encryption required | Workloads | Deny unencrypted RDS, EBS, S3 puts without SSE (NFR-SEC-003) |

**Human access.** Through IAM Identity Center with MFA. The permission sets are:
- `ReadOnly` in all accounts;
- `Developer` in dev;
- `Operator` in staging and prod, time-boxed and with an approval ticket;
- `BreakGlass` in prod, with a hardware MFA key and alerts on every use.

Nobody has standing write access to prod. Releases go only through the pipeline.

## 4. Q-313: separate `pilot` environment or production with a pilot cohort?

**Decided at APR-009** (Q-313 answered): run the pilot in the **`prod` estate with an entitlement-gated pilot cohort**. Do not build a separate `pilot` stack.

| Option | For | Against |
|---|---|---|
| **A. Prod + pilot cohort (recommended)** | One production estate to secure, monitor, back up and drill. Pilot data is real data from day one, with no migration at GA. Features stay dark per tenant through entitlements and config (ADR-013). This matches the "ship dark, enable per tenant" release policy. | Pilot defects reach the production estate. The mitigations are feature flags, staged rollout and the stage-9 gate. |
| B. Separate pilot estate | Hard isolation of the pilot | Double the cost, drills and attack surface. Pilot data must be migrated to prod at GA (a risky one-off). Configuration drift between the estates. |

The extra control that comes with option A: the pilot tenants are the only tenants on prod during R1. Platform onboarding (FR-PLT-001) is restricted to PLATFORM_SUPER_ADMIN until the R1 exit criteria are met.

## 5. Pilot sizing per environment [Estimate]

Load basis:
- deployment §11: 1–5 tenants, ≤ 10 branches, ≤ 100 devices;
- reference branch: peak ~120 orders/h;
- NFR-SCAL-002: 60 orders/min per branch as the burst design point.

| Component | dev | staging | prod |
|---|---|---|---|
| `api` (Fargate, arm64) | 1 × 0.5 vCPU / 1 GB | 2 × 0.5 vCPU / 1 GB | 2–6 × 1 vCPU / 2 GB (autoscale) |
| `worker` | 1 × 0.5 vCPU / 1 GB | 1 × 0.5 vCPU / 1 GB | 2 × 0.5 vCPU / 1 GB (+ queue-depth scaling to 4) |
| `admin`, `storefront` (Next.js SSR) | 1 each × 0.25 vCPU / 0.5 GB | 1 each | 2 each × 0.5 vCPU / 1 GB |
| RDS PostgreSQL | db.t4g.medium, single-AZ | db.t4g.medium, Multi-AZ | **db.m7g.large Multi-AZ**, gp3 100 GB, PITR 14 d |
| ElastiCache Valkey | cache.t4g.micro, 1 node | cache.t4g.small, 1 replica | cache.t4g.small, primary + 1 replica, Multi-AZ |
| S3, CloudFront/Cloudflare, WAF | shared patterns | same | same |
| NAT | 1 gateway | 1 gateway | 2 gateways (one per AZ) |

**Monthly cost band [Estimate]:**
- prod: **USD 600–1,000**, including Multi-AZ RDS, NAT, WAF, observability on a low tier and Sentry team plan;
- staging: about USD 250–400 (scaled down, stopped outside test windows where possible);
- dev: about USD 120–200.

Confirm with the AWS Pricing Calculator in Phase 3. Tenant cost tags (see [terraform-module-map](terraform-module-map.md)) give per-tenant visibility later.

## 6. Delivery flow at a glance

```mermaid
flowchart LR
  dev1["Developer PR"] --> ci["PR checks (lint, types, unit, integration, contract, doc-qa, SCA, secrets, licence, migration dry-run, build)"]
  ci --> merge["Merge to main"]
  merge --> devenv["Deploy dev (by image digest) + smoke"]
  devenv --> rc["Tag rc-*: deploy staging, E2E, DAST, perf, hardware lab"]
  rc --> gate["Stage 9 release approval (GitHub environment protection + APR entry)"]
  gate --> prodenv["Deploy prod outside freeze windows (rolling) + smoke + watch"]
  prodenv --> agent["Edge-agent release: CANARY, then PILOT, then STABLE"]
  prodenv --> bundles["ops PWA bundle published; branches update at safe points"]
```

## 7. Traceability

| Requirement | Where it is designed |
|---|---|
| NFR-AVL-001/002, NFR-UPG-001/002 | [network-and-runtime](network-and-runtime.md), [ci-cd-pipeline](ci-cd-pipeline.md) |
| NFR-SEC-003/004/006/007/008 | [secrets-and-config](secrets-and-config.md), [network-and-runtime](network-and-runtime.md), [edge-agent-appliance](edge-agent-appliance.md) |
| NFR-OBS-001/002, NFR-PERF-001..005, NFR-REL-001..003, NFR-OFF-001/002 | [observability](observability.md) |
| NFR-DR-001/002, NFR-AUD-001 | [backup-restore-dr](backup-restore-dr.md) |
| FR-SYN-011/012 (agent health and updates) | [edge-agent-appliance](edge-agent-appliance.md), [observability](observability.md) |
| NFR-MAINT-002 (module boundaries in CI) | [ci-cd-pipeline](ci-cd-pipeline.md) |

## 8. Open items
| ID | Item |
|---|---|
| Q-313 | Pilot estate: **answered at APR-009** — prod estate with an entitlement-gated pilot cohort (§4) |
| Q-311 | SMS provider: secret slots are reserved in [secrets-and-config](secrets-and-config.md); the provider is chosen in Phase 3 |
| — | Region latency study from BD networks before go-live (deployment §2); swapping primary and DR regions is a variable change in the stacks |

## 9. CR candidates (raised with APR-009; the baseline is not edited here)
| # | Baseline text | Issue | Proposed change |
|---|---|---|---|
| 1 | [deployment §6](../../07-architecture/deployment-and-infrastructure.md) names a migration role `app_migrator`; `000_foundation.sql` defines only app_runtime, app_platform and app_readonly | The migrate task needs a schema-owner role without BYPASSRLS | Add the migration-owner role to the foundation DDL and the role table |
| 2 | Deployment §7 names agent update channels stable/beta/pinned | The contract (`syn.agent_release`, UX-EDG) uses CANARY/PILOT/STABLE | Reword as stages CANARY → PILOT → STABLE plus a per-branch hold ([edge-agent-appliance §6](edge-agent-appliance.md)) |
| 3 | NFR-REL-002 keeps idempotency keys ≥ 72 h | Sync command keys must outlive the offline window (max offline + 7 days, FR-ORD-002) | State both retention rules in NFR-REL-002 ([observability](observability.md) AL-13 checks both) |
| 4 | Tech stack: PostgreSQL 18 | RDS availability of major 18 (and cross-region backup replication for it) in both regions must be verified | Confirm, or pin 17 for the pilot |
| 5 | ADR-011 leaves sticky sessions "to deployment design" | Decided: WebSocket-only transport with the Valkey adapter, no stickiness ([network-and-runtime](network-and-runtime.md)) | Record the decision in ADR-011 |
| 6 | NFR-DR-001 RPO ≤ 5 min | Applies to region loss only if cross-region automated-backup replication is enabled ([backup-restore-dr §1](backup-restore-dr.md)) | Approve the replication cost, or accept a 24 h region RPO for the pilot as a new risk-register entry |
