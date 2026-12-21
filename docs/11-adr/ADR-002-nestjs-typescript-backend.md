# ADR-002 — NestJS + TypeScript for the backend

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [ADR index](README.md) · [tech-stack](../08-tech-stack/tech-stack.md) · [components-reference-analysis](../02-analysis/components-reference-analysis.md)

| Field | Value |
|---|---|
| Status | **Accepted** (Baseline v1.0, 2026-12-21, APR-002) (the underlying decision D2 is **[Confirmed]**, 2026-12-21) |
| Date | 2026-12-21 |
| Deciders | Product owner, Tech lead — accepted by the product owner via APR-002; the appointed tech lead re-confirms at Phase 2 kickoff |

## Context
The user confirmed **D2: NestJS + PostgreSQL**. This ADR records why and pins the conventions. The reference frontend's `src/lib/api-client.ts` already expects NestJS conventions: an `X-CSRF-Token` header for a CSRF guard, the `{success, data, meta}` TransformInterceptor envelope, and cookie credentials. The pricing and tax calculator must run identically on the server and on offline devices (FR-PRC-012, FR-SYN-003), which favours one language.

## Decision drivers
D2 · FR-PRC-012 · FR-SYN-003 · NFR-MAINT-001/002 · team skill (TypeScript frontend already) · NFR-PERF-002.

## Considered options
| Option | Pros | Cons |
|---|---|---|
| **A. NestJS (TypeScript) on Node LTS** | Module system matches bounded contexts; guards and interceptors for tenant, permission and idempotency checks; shared TS packages with the frontends and edge agent; mature ecosystem (BullMQ, Socket.IO, OpenAPI) | Decorator-heavy; the v12 ESM migration may break some ecosystem packages |
| B. Laravel (PHP) | Fast CRUD, mature | Two languages; calculator duplicated in PHP and TS (drift risk on money) |
| C. .NET | Excellent performance and typing | Two languages; smaller local hiring pool for this team [Assumption R-359] |
| D. Go | Performance, simple deploys | Two languages; more hand-built infrastructure for modules and validation |

## Decision
**A.** Backend on **NestJS v12** [Verify exact minor], TypeScript strict, Node.js Active LTS ([tech-stack](../08-tech-stack/tech-stack.md)), Fastify adapter.

Conventions (these carry forward what the reference got right and fix what it got wrong):
| Concern | Convention |
|---|---|
| Response envelope | `{ success: true, data, meta? }` / `{ success: false, error: { code, message, details?, correlationId } }`. Error `code` values are stable machine codes and messages are localised (EN/BN). |
| Request pipeline | `CorrelationId` → `Auth` (session/device/QR token) → `TenantContext` (sets `app.tenant_id` for RLS, [ADR-003](ADR-003-postgresql-multitenancy-rls.md)) → `Entitlement` → `Permission` → `Idempotency` ([ADR-008](ADR-008-uuidv7-idempotency.md)) → validation (zod) → handler |
| CSRF | Required for cookie-authenticated browser calls (admin). Not used for device-token or QR-token calls, which are not cookie-based ([ADR-012](ADR-012-authentication-devices-pin.md)). |
| Validation | zod schemas from `packages/domain`, the same ones clients use |
| Module layout | `contexts/<context>/{public,application,domain,infrastructure,api}` |
| Config | Typed config module, no hardcoded URLs. Fixes the reference's hardcoded production API fallback. |

## Consequences
- **Positive:** one language; shared domain package; conventions compatible with the reference client; fast onboarding.
- **Negative:** Node's single-threaded CPU limits. Heavy report or PDF generation runs in the worker.
- **Risks:** NestJS 12 ESM migration issues (R-352). Mitigation: check package compatibility at kickoff.

## Verification / fitness functions
- Contract tests prove that every endpoint returns the envelope and stable error codes.
- Unit tests prove that `packages/domain` calculators run in both Node and a browser test environment (same fixtures, identical results).
- A load test (k6) meets NFR-PERF-002.

## Related
[ADR-001](ADR-001-modular-monolith.md) · [ADR-004](ADR-004-orm-drizzle.md) · [ADR-005](ADR-005-monorepo-and-app-split.md)
