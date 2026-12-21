# CI/CD Pipeline (GitHub Actions)

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [infra README](README.md), [deployment-and-infrastructure](../../07-architecture/deployment-and-infrastructure.md), [test-strategy](../../10-quality/test-strategy.md), [release-checklist](../../12-project-management/templates/release-checklist.md), [delivery-lifecycle](../../12-project-management/delivery-lifecycle.md), [ADR-005](../../11-adr/ADR-005-monorepo-and-app-split.md), [terraform-module-map](terraform-module-map.md)

The pipeline implements [deployment §4–§6](../../07-architecture/deployment-and-infrastructure.md) for the monorepo (ADR-005: `apps/*`, `packages/*`, `infra/`, `tools/doc-qa`). Turborepo decides which packages a change affects. Infrastructure has its own workflow ([terraform-module-map §5](terraform-module-map.md)).

## 1. Workflows by trigger

| Workflow | Trigger | Jobs | Deploys |
|---|---|---|---|
| `pr.yml` | Pull request to `main` | §2 required checks, on affected packages | Nothing (an optional preview of `admin`/`storefront` against dev APIs) |
| `main.yml` | Push to `main` | Build and push images (once), SBOM, sign, then deploy dev by digest, migrations, smoke | `dev` |
| `rc.yml` | Tag `rc-<semver>` | Promote the **same digests** to staging, migrations, E2E (Playwright), offline suite, DAST (ZAP), k6 performance, accessibility (axe) | `staging` |
| `release.yml` | Tag `v<semver>`, which must point to a green `rc` | Environment `prod` (required reviewers = the stage-9 gate), freeze-window check, migrations, rolling deploy, smoke, 30-min watch | `prod` |
| `agent-release.yml` | Tag `agent-v<semver>` | Build the edge-agent bundle, sign, upload to `agent-releases`, register a DRAFT release (`syn.agent_release`), then roll out CANARY → PILOT → STABLE ([edge-agent-appliance](edge-agent-appliance.md)) | Edge agents |
| `infra.yml` | Changes under `infra/` | fmt, validate, tflint, policy, plan; apply per environment | AWS accounts |
| `nightly.yml` | Schedule | Full test suite, dependency audit, infra drift plan, restore smoke on dev | — |
| `docs.yml` | Changes under `docs/` or `tools/doc-qa` | `npm run qa` in `tools/doc-qa` | — |

## 2. Required checks on every PR (branch protection)

| Check | Tool | Gate |
|---|---|---|
| Lint, format, module boundaries | ESLint (boundary rules), Prettier, dependency-cruiser | 0 errors; **0 boundary violations** (NFR-MAINT-002) |
| Typecheck | `tsc --noEmit` per package | 0 errors |
| Unit | Vitest | Pass; domain coverage ≥ 80 % lines and 100 % of pricing/state-machine rules (NFR-MAINT-001) |
| Integration | NestJS testing module + **Testcontainers** (PostgreSQL 18, Valkey). Tests run as `app_runtime` with RLS on. | Pass; includes the tenant-isolation suite |
| Contract | Generated client compiled against `api/openapi.yaml`; responses validated against the OpenAPI schemas; events validated against `events/schemas` (ajv) | Pass; breaking OpenAPI changes (oasdiff) need a new version |
| Design docs QA | `tools/doc-qa`: `npm run qa` | Exit 0 |
| Migration dry-run | All migrations on an ephemeral PostgreSQL, then the D-02 SQL tests (`tests/*.sql`), then the RLS-coverage check (a tenant table without RLS fails) | Pass |
| SCA and licence | `npm audit` / OSV-Scanner, licence allowlist | No high or critical with a fix available; no disallowed licence |
| Secret scan | gitleaks on the diff and history | 0 findings (NFR-SEC-004) |
| SAST | CodeQL (JS/TS) | No new high |
| Build | Turborepo build of the affected apps; Docker build (no push) | Success |

The test-case IDs from D-08 appear in test names (`it('TC-ORD-002-03 …')`), so the traceability matrix can count automated tests later.

## 3. Identity: GitHub OIDC → AWS, no long-lived keys

| Role (per account) | Trust condition | Permissions |
|---|---|---|
| `gha-ecr-push` (shared-services) | `repo:<org>/<repo>:ref:refs/heads/main` and tags `rc-*`, `v*`, `agent-v*` | Push to ECR, sign (KMS key for cosign) |
| `gha-deploy-dev` | `environment:dev` | ECS update-service, run the migrate task, read the named secrets' ARNs (not values) |
| `gha-deploy-staging` | `environment:staging` | Same, in staging |
| `gha-deploy-prod` | `environment:prod` (protected, required reviewers) | Same, in prod |
| `gha-infra-plan-<env>` | PRs touching `infra/` | Read-only plus state read |
| `gha-infra-apply-<env>` | `environment:<env>-infra` (protected) | Scoped admin on that account's resources; no IAM user creation |

The audience is `sts.amazonaws.com`. The `sub` claim is pinned to the repository and the environment, and sessions last at most 1 hour. Repository secrets hold **no cloud credentials**; only non-secret identifiers (role ARNs) live in repository variables.

## 4. Build once, promote by digest

```mermaid
flowchart LR
  b["main: build images api, worker, admin, storefront, web-static"] --> p["push to ECR (shared-services)"]
  p --> sbom["SBOM (CycloneDX via syft) attached as OCI artefact"]
  sbom --> sign["cosign sign with KMS key; SLSA provenance attestation"]
  sign --> d1["dev: deploy digest"]
  d1 --> d2["staging: verify signature + deploy SAME digest"]
  d2 --> d3["prod: verify signature + deploy SAME digest"]
```

- Images are tagged `git-<sha>` for humans, but task definitions reference `@sha256:<digest>`.
- Deploy jobs **verify the cosign signature and provenance** before updating ECS. An unsigned image cannot reach staging or prod.
- ECR has immutable tags and scan on push; critical findings block promotion.
- The release record (release checklist) stores the digests, the SBOM link and the migration list.

## 5. Database migrations (expand / contract)

1. The migration ships with the release that needs it, as a drizzle-kit SQL file plus RLS for new tables.
2. **Expand** in release N: add nullable columns, new tables, dual-write. The old app keeps working.
3. **Contract** in release N+1 or later: drop or rename only after no running version reads the old shape. This includes edge-agent N-1 and device app N-1 (NFR-UPG-002).
4. In each environment, `release.yml` runs the `migrate` ECS task **before** the service rollout. It uses the migration role, `lock_timeout=5s`, retries with backoff on lock contention, and `CREATE INDEX CONCURRENTLY` for big indexes. Backfills are batched worker jobs, not migrations.
5. Verification: the schema checksum is compared with the build's expected checksum, then the smoke tests run. A failure stops the rollout; the old version keeps running against the expanded schema.
6. There are no down-migrations in prod; fixes go forward ([release-rollback](runbooks/release-rollback.md)).

## 6. Static bundles and device apps

- The `ops` PWA is built per release into `web-static` under `/ops/<version>/`. `/ops/manifest.json` names the current and minimum versions.
- Devices check the manifest and update at **safe points** (no open order on screen). A branch can be pinned to the previous version through configuration ([deployment §8](../../07-architecture/deployment-and-infrastructure.md)).
- The server keeps N-1 compatibility for at least 30 days; below the minimum it returns `426 UPGRADE_REQUIRED`, never in the middle of an open shift without warning (NFR-UPG-002).
- The agent keeps the matching bundle only as a recovery path (ADR-006).

## 7. Release gate and freeze windows

- `release.yml` uses the GitHub environment `prod`. Its required reviewers are the release approvers, and approval **is** the stage-9 gate. The approval-log APR ID is entered as a workflow input and recorded in the release.
- A job blocks deploys inside the freeze windows of 12:00–15:00 and 19:00–23:00 Asia/Dhaka (R-308) unless the input `emergency=true` is set with an incident ID.
- After deploy, a 30-minute watch compares error rate, p95 latency, outbox lag and sync backlog against the previous 24 h. Any breach of the alert thresholds pages the release owner, who decides on rollback ([release-rollback](runbooks/release-rollback.md)).

## 8. Example workflow skeletons (illustrative only)

```yaml
# .github/workflows/pr.yml
name: pr
on: { pull_request: { branches: [main] } }
permissions: { contents: read, id-token: write, security-events: write }
jobs:
  checks:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with: { fetch-depth: 0 }
      - uses: actions/setup-node@v4
        with: { node-version-file: .nvmrc, cache: npm }
      - run: npm ci
      - run: npx turbo run lint typecheck test:unit --filter=...[origin/main]
      - run: npx turbo run test:integration --filter=...[origin/main]   # Testcontainers
      - run: npx turbo run test:contract --filter=...[origin/main]
      - run: npm --prefix tools/doc-qa ci && npm --prefix tools/doc-qa run qa
      - run: npx turbo run db:migrate:dry-run
      - uses: gitleaks/gitleaks-action@v2
      - run: npx osv-scanner --lockfile=package-lock.json
```

```yaml
# .github/workflows/release.yml (excerpt)
name: release
on: { push: { tags: ['v*'] } }
permissions: { contents: read, id-token: write }
jobs:
  deploy-prod:
    environment: prod            # required reviewers = stage-9 release approval
    runs-on: ubuntu-latest
    steps:
      - uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: ${{ vars.PROD_DEPLOY_ROLE_ARN }}   # OIDC, no stored keys
          aws-region: ap-southeast-1
      - run: ./ci/check-freeze-window.sh
      - run: ./ci/verify-signatures.sh "${{ needs.resolve.outputs.digests }}"
      - run: ./ci/run-migrate-task.sh prod
      - run: ./ci/deploy-services.sh prod "${{ needs.resolve.outputs.digests }}"
      - run: ./ci/smoke.sh prod && ./ci/watch.sh prod 30m
```

The scripts are written in Phase 3. The names above are placeholders for the steps they describe.
