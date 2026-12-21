# Engineering Standards

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [delivery-lifecycle](delivery-lifecycle.md), [dor-dod](dor-dod.md), [tech-stack](../08-tech-stack/tech-stack.md), [bounded-contexts](../06-domain-model/bounded-contexts.md), [ADR index](../11-adr/README.md), [security-architecture](../07-architecture/security-architecture.md)

These standards apply from Phase 3 (foundation build). They are **[Proposed]** until the baseline is approved. Tool versions are fixed in [tech-stack](../08-tech-stack/tech-stack.md).

## 1. Version control (guideline §22)

| Topic | Standard |
|---|---|
| Repository | One monorepo (pnpm + Turborepo, [ADR-005](../11-adr/ADR-005-monorepo-and-app-split.md)). `components-reference/` is **not** imported into it; its styles are re-implemented in `packages/ui` ([ADR-014](../11-adr/ADR-014-design-system.md)). |
| Strategy | **Trunk-based**: `main` is always releasable; short-lived branches (≤ 3 days); feature flags/entitlements hide unfinished features |
| Branch names | `feat/<FR-ID>-<slug>` (e.g. `feat/FR-ORD-002-idempotent-intake`) · `fix/<defect-or-EC-ID>-<slug>` · `docs/<scope>-<slug>` · `chore/<slug>` · `hotfix/<incident-id>-<slug>` |
| Protection | `main` protected: PR required, ≥ 1 approving review (2 for changes to pricing/tax, payments, auth, tenancy, migrations), all CI checks green, linear history, no force-push, signed commits recommended |
| Commits | **Conventional Commits** with requirement IDs: `feat(ordering): idempotent order intake [FR-ORD-002]` · `fix(billing): split rounding remainder [EC-044]` · `docs(adr): accept ADR-008`. Small and focused; one logical change per commit |
| Releases | Semantic versioning per deployable (`api`, `worker`, `edge-agent`, apps); git tags `vX.Y.Z`; documentation baselines tagged `baseline-vX.Y` |
| Changelog | `CHANGELOG.md` generated from conventional commits and curated at release; references FR/CR IDs |
| Never commit | Secrets, `.env` files, credentials, production data, customer PII, generated build output |
| Authorization | No push to `main`, merge or deploy without the required approvals ([approval-log](approval-log.md)) |

## 2. Code organization

```
apps/
  api/            NestJS HTTP + WebSocket gateway
  worker/         NestJS worker (outbox relay, jobs, webhooks)
  edge-agent/     Branch Edge Agent (Node)
  admin/          Next.js back office + platform console
  ops/            POS / waiter / KDS / expo / order display (static-export PWA)
  kiosk/          Kiosk (static-export PWA)
  storefront/     QR + online ordering (Next.js SSR)
packages/
  domain/         Shared types, zod schemas, pricing/tax calculator, state machines (pure TS, no I/O)
  ui/             Design system (tokens, admin & touch density components)
  api-client/     Generated from OpenAPI
  config/         ESLint, TS, Tailwind presets
```

**Backend: one folder per bounded context** (`apps/api/src/contexts/<context>/`):

```
ordering/
  public/          ← the ONLY import surface for other contexts (application service interface, DTOs, events)
  application/     commands, queries, handlers, use-case services
  domain/          aggregates, value objects, domain events, policies (no framework imports)
  infrastructure/  repositories (Drizzle), adapters, outbox writers
  interface/       controllers, gateways, request/response mapping
  ordering.module.ts
```

Boundary rules are enforced by lint in CI (see [bounded-contexts §5](../06-domain-model/bounded-contexts.md#5-module-boundary-rules-enforced-in-code-later)).

## 3. Pull requests and review

**PR template (mandatory sections):**
1. Summary, with FR/BR/EC/CR IDs
2. What changed and why
3. Screenshots (UI)
4. Test evidence (TC IDs, suites run)
5. Migration notes, including backward compatibility for devices and offline clients
6. Security/tenancy notes
7. Rollback notes
8. Docs updated

**Review checklist:**

| Area | Check |
|---|---|
| Correctness | Matches the acceptance criteria and state machine; edge cases handled; no hidden behavior change |
| Money | Integer minor units only; shared calculator used; rounding per rule; snapshots stored; no floating point ([ADR-009](../11-adr/ADR-009-money-snapshots-append-only.md)) |
| Tenancy | Every query is tenant-scoped; RLS context is set; no cross-tenant cache keys; tenant ID present on events |
| Authorization | Permission check on the server for every command/query; manager override where specified |
| Idempotency | Commands accept and enforce idempotency keys; callbacks deduped ([ADR-008](../11-adr/ADR-008-uuidv7-idempotency.md)) |
| Concurrency | Optimistic version checks on aggregates that can be edited concurrently |
| Events | State change + outbox row in one transaction ([ADR-010](../11-adr/ADR-010-outbox-domain-events.md)); event schema versioned |
| Offline | Command still replayable from older clients; no breaking contract change without a version strategy |
| Security | Input validated at the boundary; no secrets; no sensitive data in errors or logs; dependencies vetted |
| Tests | TC IDs present; new behavior covered; regression test added for fixes |
| Docs | FR/API/data dictionary/ADR updated if affected |
| UX | Design-system components only; EN/BN strings; accessible; touch targets per density |

## 4. TypeScript and coding conventions (guideline §23)

| Topic | Standard |
|---|---|
| Compiler | `strict: true`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`; **no `any`** in `domain`, `application` or `packages/domain` (lint error); `unknown` + narrowing at boundaries |
| Naming | `PascalCase` types/classes, `camelCase` functions/variables, `UPPER_SNAKE` constants and enum values (matching the canonical enumerations), `kebab-case` file names; commands are imperative (`SubmitOrder`), events past tense (`OrderSubmitted`) |
| Validation | zod schemas at every external boundary (HTTP, WebSocket, edge agent, webhooks, offline replay); schemas shared via `packages/domain` |
| Money | `Money { amountMinor: bigint/integer; currency: 'BDT' }`; arithmetic only through the shared helpers |
| Time | Store UTC; compute business day in branch timezone; never use device time for business-day assignment |
| IDs | UUIDv7 generated by clients and server ([ADR-008](../11-adr/ADR-008-uuidv7-idempotency.md)); human-readable numbers are separate fields |
| Magic values | No hard-coded rates, limits or thresholds; they come from configuration ([ADR-013](../11-adr/ADR-013-configuration-entitlements.md)) |
| Comments | Explain *why*, reference rule IDs (`// BR-PAY-004: …`); public APIs have TSDoc |
| Formatting & lint | Prettier + ESLint (shared config in `packages/config`); enforced in pre-commit and CI |
| Frontend | Next.js App Router conventions as verified for the version in use (`node_modules/next/dist/docs/`, per the reference project's AGENTS.md); server state via a single data-fetching layer; no business rules in components beyond UX validation |

## 5. Error handling standard

- **Domain errors** are typed and have a stable `code`, e.g. `ORDER_VERSION_CONFLICT`, `ITEM_UNAVAILABLE`, `PERMISSION_DENIED`, `IDEMPOTENCY_KEY_REUSED`. They map to HTTP status in one place.
- **Response envelope:** keep the `{ success, data, meta }` shape that the reference API client expects. Errors look like `{ success: false, error: { code, message, details?, correlationId } }`. **[Proposed]**
- **User-facing messages** are localized (EN/BN) and never contain stack traces, SQL, internal IDs of other tenants, or secrets.
- **Retries:** only idempotent operations are retried. Exponential backoff with jitter and a cap. Circuit breakers for external integrations ([integrations-and-hardware](../07-architecture/integrations-and-hardware.md)).
- **Failures never leave partial state:** one transaction per command, plus outbox. Compensation is used for cross-system flows (payments).

## 6. Logging, audit and observability

| Topic | Standard |
|---|---|
| Format | Structured JSON logs with `timestamp, level, service, correlationId, tenantId, branchId, deviceId, userId (pseudonymous ID), event` |
| PII | **No PII in logs:** no phone numbers, names, addresses, payment references in full; mask (e.g. `017****1234`); no tokens or secrets ever |
| Levels | `error` (actionable), `warn` (degraded), `info` (business milestones), `debug` (off in production by default) |
| Audit vs. log | Business-sensitive actions go to the **audit log** (FR-AUD-001), not just application logs |
| Tracing | OpenTelemetry spans across API → DB → outbox → worker → realtime; trace ID returned in error responses as `correlationId` |
| Metrics | RED metrics per endpoint; business metrics (orders/min, payment failures, sync backlog, print failures) |

## 7. Dependencies and secrets

| Topic | Standard |
|---|---|
| Adding a dependency | Needs a justification in the PR: maintenance status, license (MIT/Apache/BSD preferred; no GPL in distributed apps without review), size, security history. Prefer the platform/standard library. |
| Versions | Pinned via lockfile; automated update PRs (Renovate/Dependabot) weekly; security patches within the SLA set in [security-architecture](../07-architecture/security-architecture.md) |
| Scanning | Dependency vulnerability scan and secret scan on every PR; license check on release |
| Secrets | Only in the secrets manager or CI secret store; injected at runtime; rotated; separate per environment; never in git, images, logs or client bundles. `NEXT_PUBLIC_*` variables must never hold secrets |
| Config | 12-factor environment configuration; no hard-coded URLs. The reference project's hard-coded API fallback must not be repeated ([components-reference-analysis](../02-analysis/components-reference-analysis.md)) |

## 8. AI agent skills (guideline §24)

Project-specific skills live in `.claude/skills/` in the monorepo. They will be **created after the baseline is approved** (APR-002), so they encode approved decisions rather than drafts. Each skill must:
- cite the docs as the source of truth
- never introduce standards that conflict with this file
- define mandatory verification steps

| Skill | Purpose | Inputs | Outputs | Limits |
|---|---|---|---|---|
| `requirements-writer` | Write or extend FR specs in house format (story, AC, BR, deps, tags) | Catalog ID, context notes | FR section following the [fr-template](templates/fr-template.md) | Must not invent IDs; new IDs need catalog update + CR after baseline |
| `adr-writer` | Draft ADRs with options and consequences | Decision context | ADR following the [adr-template](templates/adr-template.md) | Status always *Proposed* until approved |
| `test-case-writer` | Derive TCs from AC and ECs | FR spec, EC list | TC specs with all §17 fields | Must cover every AC and linked P0/P1 EC |
| `nestjs-context-module` | Scaffold/extend a bounded-context module in the standard folder layout | Context name, commands/events | Module skeleton, boundary-safe imports, tests | No cross-context table access; must add idempotency + authz + audit hooks |
| `ui-component-from-design-system` | Build screens with `packages/ui` in admin or touch density | Screen spec/wireframe | Components/pages using tokens only | No new colors/fonts outside tokens; EN/BN strings required |
| `migration-reviewer` | Review DB migrations | Migration diff | Findings: expand/contract safety, RLS, indexes, locks | Read-only reviewer |
| `security-reviewer` | Review PRs for OWASP, tenancy, secrets, authz | Diff | Audit findings in the [audit-finding template](templates/audit-finding-template.md) | Reports only; does not auto-fix money/auth code |
| `docs-consistency-checker` | Verify IDs, links, traceability, tags | `docs/` | QA report | Read-only |
