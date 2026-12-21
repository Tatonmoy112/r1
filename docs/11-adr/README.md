# Architecture Decision Records

> Status: Baseline v1.0. All ADRs were **accepted** with Baseline v1.0 on 2026-12-21 (APR-002, [approval-log](../12-project-management/approval-log.md)); ADR-015 is accepted on condition of the G-LEGAL go-live gate. Template: [templates/adr-template.md](../12-project-management/templates/adr-template.md).

An ADR records **one** significant decision: its context, the options considered, the decision, its consequences and how to verify it. Accepted ADRs are never edited to reverse a decision. A new ADR supersedes the old one and the old one is marked `Superseded by ADR-nnn`.

| ID | Title | Status | Drives |
|---|---|---|---|
| [ADR-001](ADR-001-modular-monolith.md) | Modular monolith (NestJS) with separate worker process | Accepted | NFR-MAINT-002, NFR-SCAL-001 |
| [ADR-002](ADR-002-nestjs-typescript-backend.md) | NestJS + TypeScript for the backend (D2) | Accepted (D2) | D2 |
| [ADR-003](ADR-003-postgresql-multitenancy-rls.md) | PostgreSQL, shared schema with `tenant_id` + Row-Level Security | Accepted | NFR-SEC-001 |
| [ADR-004](ADR-004-orm-drizzle.md) | Drizzle ORM + SQL migrations (vs Prisma, TypeORM, MikroORM) | Accepted | ADR-003 |
| [ADR-005](ADR-005-monorepo-and-app-split.md) | pnpm + Turborepo monorepo; apps admin/ops/kiosk/storefront/api/worker/edge-agent | Accepted | NFR-MAINT-* |
| [ADR-006](ADR-006-nextjs-frontends-static-pwa.md) | Next.js for all frontends; ops & kiosk as static-export PWAs [Verify against Next 16 docs] | Accepted | FR-SYN-001, NFR-COMP-001 |
| [ADR-007](ADR-007-offline-edge-agent.md) | Offline strategy: device-local outbox + Branch Edge Agent (D3) | Accepted | FR-SYN-*, NFR-OFF-* |
| [ADR-008](ADR-008-uuidv7-idempotency.md) | Client-generated UUIDv7 IDs and idempotency keys on all commands | Accepted | FR-ORD-002, NFR-REL-002 |
| [ADR-009](ADR-009-money-snapshots-append-only.md) | Money in integer minor units; price/tax snapshots; append-only financial records | Accepted | FR-PRC-013, FR-BIL-006 |
| [ADR-010](ADR-010-outbox-domain-events.md) | Transactional outbox, domain events, BullMQ on Redis | Accepted | NFR-REL-001 |
| [ADR-011](ADR-011-realtime-websocket.md) | Realtime via WebSocket (Socket.IO + Redis adapter), versioned events | Accepted | NFR-PERF-003 |
| [ADR-012](ADR-012-authentication-devices-pin.md) | HttpOnly cookie sessions (web), device tokens, staff PIN, QR session tokens | Accepted | FR-IAM-*, FR-QR-005 |
| [ADR-013](ADR-013-configuration-entitlements.md) | Hierarchical configuration & entitlement resolution | Accepted | FR-CFG-001..006 |
| [ADR-014](ADR-014-design-system.md) | Design system from components-reference + touch density + Bengali font | Accepted | NFR-A11Y-001, NFR-L10N-001 |
| [ADR-015](ADR-015-hosting-region.md) | Cloud hosting region near Bangladesh: AWS Singapore, backups Mumbai [Confirmed Q-350], [Confirmed Q-351 · G-LEGAL] | Accepted — conditional on G-LEGAL (AWS ap-southeast-1, Q-350) | NFR-PERF-*, NFR-AVL-001 |
