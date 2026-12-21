# Terraform / OpenTofu Module Map

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [infra README](README.md), [network-and-runtime](network-and-runtime.md), [ci-cd-pipeline](ci-cd-pipeline.md), [ADR-015](../../11-adr/ADR-015-hosting-region.md), [engineering-standards](../../12-project-management/engineering-standards.md)

All cloud resources are code. Nothing is created by hand in staging or prod; the console is read-only for humans there.

**Tool choice.** OpenTofu is the default (open licence, [tech-stack](../../08-tech-stack/tech-stack.md) "[Verify licence/provider support]"). The modules stay compatible with Terraform ≥ 1.6 syntax, so either binary works. One version is pinned in `.opentofu-version`.

## 1. Repository layout

```text
infra/
├── modules/                    reusable, versioned with the monorepo, no provider config inside
│   ├── org-baseline/           Organizations OUs, SCPs, Identity Center permission sets, CloudTrail org trail, Config, GuardDuty, Security Hub
│   ├── network/                VPC, subnets, NAT, VPC endpoints, flow logs
│   ├── ecs-cluster/            cluster, capacity providers, service-linked roles, log routing (OTel sidecar config)
│   ├── ecs-service/            one service (task definition from an image digest, autoscaling, ALB target group, alarms)
│   ├── alb-waf/                ALB, listeners, WAF web ACL and rate rules, origin-header rule, Cloudflare prefix list job
│   ├── rds-postgres/           RDS instance, parameter group, KMS key, role secrets + rotation lambdas, backup plan
│   ├── valkey/                 ElastiCache replication group, auth secret
│   ├── s3-bucket/              bucket with BPA, SSE-KMS, TLS-only policy, versioning, replication, lifecycle
│   ├── media-cdn/              CloudFront distribution with OAC for the media bucket
│   ├── dns-edge-zone/          Route 53 zone edge.<platform-domain>, IAM role for the certificate job
│   ├── secrets/                Secrets Manager entries (names, KMS key, rotation schedule); no values in code
│   ├── observability/          OTel collector config, dashboards, alarms from the alert catalog
│   ├── backup/                 AWS Backup plans, vault lock, cross-region copy to ap-south-1
│   ├── github-oidc/            OIDC provider + per-environment deploy roles with repository/environment conditions
│   └── cloudflare-zone/        Cloudflare DNS records, proxied hosts, WAF and cache rules (Cloudflare provider)
├── stacks/                     one root module per account × concern; small blast radius
│   ├── management/org/
│   ├── shared/ecr/  shared/dns/  shared/ci-oidc/  shared/agent-releases/
│   ├── log-archive/  security-tooling/  backup-vault/
│   └── {dev,staging,prod}/
│       ├── network/
│       ├── data/               rds-postgres, valkey, s3 buckets
│       ├── runtime/            ecs-cluster, services, alb-waf, media-cdn
│       └── observability/
└── policies/                   OPA/conftest (or checkov) rules run in CI on every plan
```

**Stack dependencies.** Stacks read each other's outputs through `terraform_remote_state` with read-only access, or through SSM parameters. The order is network → data → runtime → observability.

## 2. State and locking

| Item | Design |
|---|---|
| Backend | S3 bucket per account, `tfstate-<account>-<region>`: versioned, SSE-KMS, Block Public Access, TLS-only, access logged |
| Locking | S3 native lock file (`use_lockfile = true`) where the tool version supports it; otherwise a DynamoDB lock table [Verify at Phase 3 for the pinned version] |
| Keys | `<stack-path>/terraform.tfstate` |
| Who can write | Only the CI deploy role of that account. Humans have read access to state in dev, and no access in prod (state can hold sensitive attributes). |
| Sensitive values | Never as variables in code or tfvars. Secrets are created empty and populated by rotation lambdas or a one-time operator procedure ([key-and-secret-rotation](runbooks/key-and-secret-rotation.md)). |

## 3. Environments as variables

Each `stacks/<env>/*` root module calls the same modules with an `env.auto.tfvars` holding sizes, counts, CIDRs, retention and alarm thresholds. Environments differ only in these variables; a CI check diffs the variable sets so drift between staging and prod is deliberate.

The region swap (ADR-015) is two variables, `primary_region` and `dr_region`.

## 4. Naming and tagging

**Name pattern:** `r1-<env>-<component>[-<qualifier>]`, for example `r1-prod-api` or `r1-staging-rds`. Buckets add the account suffix for global uniqueness.

| Tag (required, enforced by policy) | Example | Purpose |
|---|---|---|
| `project` | `r1` | Cost allocation |
| `env` | `prod` | Cost and access conditions |
| `component` | `api`, `rds`, `waf` | Cost per component |
| `owner` | `platform-team` | Accountability |
| `data-class` | `F`, `A`, `O`, `E`, `P`, `none` | Retention class of the stored data (NFR-PRIV-003) |
| `managed-by` | `opentofu` | Drift detection |
| `cost-center` | `platform` (shared) | Finance |

**Per-tenant cost visibility.** Shared infrastructure cannot be tagged per tenant. The application meters per-tenant usage instead (orders, storage, SMS, exports) as metrics with a `tenant_id` dimension (bounded, see [observability](observability.md)). Monthly allocation is a report job, as the deployment cost section describes.

## 5. Policy and review

| Check (CI, on every plan) | Fails when |
|---|---|
| `fmt`, `validate`, `tflint` | Formatting or provider errors |
| checkov / conftest policies | A public S3 bucket, an unencrypted volume or DB, security groups with `0.0.0.0/0` inbound except ALB 443 from the Cloudflare list, a missing required tag, a wildcard IAM action on `*` resources, RDS without Multi-AZ in prod, or deletion protection off on prod data stores |
| Plan summary | Posted to the PR. **Any destroy or replace of a data store needs a second approver** and a linked change ticket. |
| Cost diff (Infracost or equivalent) | Informational; above +20 % per month the PR needs the tech lead's approval |

**Applies:**
- `dev`: on merge.
- `staging` and `prod`: through the GitHub environment with required reviewers. The plan output is reviewed in the PR; the apply uses the **saved plan file** of that run, so nothing changes between review and apply.

## 6. Drift detection

- A nightly scheduled workflow runs `plan -detailed-exitcode` for every stack, read-only.
- Any drift opens an issue labelled `infra-drift` and alerts the platform channel.
- Manual changes made with BreakGlass must be codified or reverted within 2 working days. The incident record links the commit that does it.
