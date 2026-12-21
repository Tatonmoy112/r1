# ADR-005 — pnpm + Turborepo monorepo and application split

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [ADR index](README.md) · [architecture-overview](../07-architecture/architecture-overview.md) · [app-and-screen-inventory](../09-ui-ux/app-and-screen-inventory.md)

| Field | Value |
|---|---|
| Status | **Accepted** (Baseline v1.0, 2026-12-21, APR-002) |
| Date | 2026-12-21 |
| Deciders | Tech lead — accepted by the product owner via APR-002; the appointed tech lead re-confirms at Phase 2 kickoff |

## Context
We ship several deployables (API, worker, edge agent, four frontends) that must share types, zod schemas, the pricing/tax calculator, the design system and the generated API client. Duplicating any of these would break the "one engine" principle and risk money calculations drifting between client and server (FR-PRC-012).

## Decision drivers
FR-PRC-012 · FR-SYN-003 · NFR-MAINT-001/002 · NFR-UPG-002 · consistent UI ([ADR-014](ADR-014-design-system.md)).

## Considered options
| Option | Pros | Cons |
|---|---|---|
| **A. One monorepo (pnpm workspaces + Turborepo)** | Atomic cross-package changes; one CI; shared lint/config; cached builds | Larger repo; CI needs affected-only builds |
| B. Polyrepo with published internal packages | Independent release cadence | Version skew between client and server calculators; publish overhead; harder refactors |
| C. Nx monorepo | Rich generators, graph tooling | Heavier and more opinionated; Turborepo is enough for our size |

## Decision
**A.** Layout:

```
apps/
  api/            NestJS (HTTP + WebSocket); entrypoint "api"
  worker/         same NestJS codebase, entrypoint "worker" (or apps/api with two mains)
  edge-agent/     Node service for branch LAN relay, print spooler, sync queue (ADR-007)
  admin/          Next.js – platform console + restaurant back office (SSR)
  ops/            Next.js static-export PWA – POS, WAITER, KDS, EXPO, ORDER_DISPLAY modes
  kiosk/          Next.js static-export PWA – customer self-service
  storefront/     Next.js SSR – QR table ordering + online store, tenant by host
packages/
  domain/         types, enums, zod schemas, pricing/tax calculator, state-machine guards (isomorphic, no I/O)
  ui/             design system (from components-reference) – admin + touch densities
  api-client/     generated from OpenAPI + RTK Query endpoints
  config/         eslint, tsconfig, tailwind preset, prettier
  i18n/           EN/BN message catalogs, formatters (BDT, dates)
  offline/        Dexie schema, outbox, sync client (used by ops, kiosk)
  test-utils/     fixtures, factories, Testcontainers helpers
```

Rules:
- `packages/domain` must not import Node-only or browser-only APIs (it runs in api, worker, edge-agent and browsers).
- Apps never import other apps. Packages never import apps.
- Turborepo pipelines: `lint`, `typecheck`, `test`, `build`, `e2e`, with affected-only runs in CI.
- `components-reference/` stays **outside** the monorepo as a read-only reference. Its components are re-implemented in `packages/ui` and fixed (accessibility, typing), not linked.

## Consequences
- **Positive:** one change updates the calculator in server, offline POS and kiosk at once; consistent tooling.
- **Negative:** CI time grows. Mitigated by the Turborepo cache and affected-only runs.
- **Risks:** accidental coupling between apps. Mitigated by boundary lint rules.

## Verification / fitness functions
- Dependency-graph check in CI: no `apps/* → apps/*` edges; `packages/domain` has no Node or DOM globals (lint `env` restrictions).
- The calculator golden-fixture test suite runs in `domain` (Node) and in a browser runner. Results must be identical.
- CI on an unchanged PR completes from cache in under 5 minutes [Proposed target].

## Related
[ADR-001](ADR-001-modular-monolith.md) · [ADR-006](ADR-006-nextjs-frontends-static-pwa.md) · [ADR-007](ADR-007-offline-edge-agent.md) · [engineering-standards](../12-project-management/engineering-standards.md)
