# API Guide (D-03)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · Contract: [openapi.yaml](openapi.yaml) (generated from [openapi.root.yaml](openapi.root.yaml) + [paths/](paths/) + [components/](components/)) · Rules: [design-conventions §2](../design-conventions.md) · Baseline: [architecture-overview §7](../../07-architecture/architecture-overview.md)

This guide explains how client teams use the HTTP API: POS, waiter, KDS, kiosk, QR guest, admin web, platform console and the edge agent. The OpenAPI file is the contract; this guide covers the rules that apply to every operation, plus the error-code catalog.

## 1. Basics

| Topic | Rule |
|---|---|
| Base URL | Cloud: `https://api.<env>.<domain>/api/v1`. Branch edge agent (LAN mode): `https://<agent-host>.<branch>.<domain>:8443/api/v1`, same paths for the subset the agent serves ([offline-sync-protocol](../sync/offline-sync-protocol.md)). |
| Format | JSON (UTF-8). Field names camelCase. Timestamps ISO-8601 UTC (`2026-12-21T08:15:00Z`); business dates `YYYY-MM-DD` in the branch time zone (Asia/Dhaka). |
| Language | `Accept-Language: bn` or `en` localizes `error.message` and server-built texts. Catalog texts come as `{ "en": "…", "bn": "…" }` (`I18nText`) so devices can switch language offline. |
| Money | Always `{ "amount": 25000, "currency": "BDT" }`, `amount` in minor units (poisha, integer). Never floats; never computed by the client for the official total. |
| IDs | UUIDv7. A client creating an aggregate supplies its id (`orderId`, `checkId`, …) so offline-created records keep their id after sync (ADR-008). |

## 2. Authentication and tenant context

| Principal | Scheme (`securitySchemes`) | Obtained by | Used by |
|---|---|---|---|
| Staff user | `staffSession`: HttpOnly session cookie + `X-CSRF-Token` header | `POST /api/v1/auth/login` (password) or PIN switch on a paired device | Admin web, POS/waiter/KDS after PIN |
| Paired device | `deviceToken`: `Authorization: Device <token>` | Device pairing (`/api/v1/devices:pair`) | POS, waiter, KDS, kiosk, edge agent |
| QR guest | `guestSession`: `Authorization: Guest <token>` | Scanning a table QR (`/api/v1/guest/sessions`) | QR ordering web app |
| Platform staff | `platformSession`: separate cookie on the console domain, MFA required | Platform console login | Platform console (`/api/v1/platform/...`) |

The tenant and branch are **always** derived from the principal, never from the request body or a header the client sets. On every request the API opens a transaction with `SET LOCAL app.tenant_id` ([rls-policies](../data-model/rls-policies.md)). A resource ID from another tenant returns **404**, never 403, so that existence is not revealed.

Permissions: each operation's `x-permission` names one permission from the [permissions matrix](../../04-requirements/permissions-matrix.md), or `public`, `guest-session` or `device`. The API checks the permission and the branch scope of the user's role assignment. Manager approval (PIN override) is a separate `X-Approval-Token` obtained from `POST /api/v1/approvals`: single-use, bound to the command hash, valid 60 s (FR-IAM-006, BR-IAM-010).

## 3. Writes: idempotency, concurrency, commands

### 3.1 Idempotency (ADR-008, NFR-REL-002)
- Every mutating operation (`x-idempotent: true`) **requires** an `Idempotency-Key` header (UUID). Without it: 400 `IDEMPOTENCY_KEY_REQUIRED`.
- The server stores the key, the SHA-256 of the canonical body and the response for at least **72 hours**, per principal (`core.idempotency_record`).
- The same key with the same body returns the **stored response** (same status and body), even if the first attempt's response was lost.
- The same key with a different body returns 422 `IDEMPOTENCY_KEY_REUSED`.
- While the first request is still running: 409 `REQUEST_IN_PROGRESS` with `Retry-After`.
- Offline: the command envelope's `commandId` is the Idempotency-Key, so a command replayed by the edge agent is processed exactly once.

### 3.2 Optimistic concurrency (FR-ORD-019)
- Mutable aggregates (order, check, table, product, config, …) carry `version`.
- Updates send `If-Match: <version>` (or `baseVersion` in an action body). On mismatch: 409 `VERSION_CONFLICT` with `error.currentVersion`. The client refetches, shows the change and lets the user retry.
- Append-only records (payments, invoices, refunds, cash movements, audit) have no version; corrections are new reversing records.

### 3.3 Commands as actions
Business commands are `POST` sub-resource actions with a `:verb` suffix, e.g. `POST /api/v1/orders/{orderId}:submit`, `POST /api/v1/checks/{checkId}:split`. An action returns the updated resource, or `202 AcceptedCommand` when the work completes asynchronously (e.g. a print job).

## 4. Responses and errors

Success: `{ "success": true, "data": …, "meta": { "traceId": "…", "nextCursor": "…" } }`.
Error: `{ "success": false, "error": { "code": "…", "message": "…", "details": [ … ], "traceId": "…", "currentVersion": 7 } }`.

| HTTP | When |
|---|---|
| 400 | Request validation failed; `details` lists each field. Also `IDEMPOTENCY_KEY_REQUIRED`. |
| 401 | Not authenticated or session/token expired. |
| 403 | Missing permission, out-of-scope branch, `NOT_ENTITLED`, `MODULE_NOT_ENABLED`. |
| 404 | Not found, including another tenant's ID. |
| 409 | `VERSION_CONFLICT`, `REQUEST_IN_PROGRESS`, invalid state transition. |
| 410 | `SESSION_CLOSED`. |
| 422 | A business rule rejected the request (context code), or `IDEMPOTENCY_KEY_REUSED`. |
| 426 | `UPGRADE_REQUIRED` (device app below the supported minimum). |
| 429 | Rate limited; `Retry-After` given. |
| 503 | A dependency (database, payment provider, …) is unavailable. |

### 4.1 Platform error codes
These are stable across every API version ([architecture-overview §7.1](../../07-architecture/architecture-overview.md)).

| Code | HTTP | Meaning | Client action |
|---|---|---|---|
| `IDEMPOTENCY_KEY_REQUIRED` | 400 | Mutating request without `Idempotency-Key` | Client bug: always send a key |
| `IDEMPOTENCY_KEY_REUSED` | 422 | Same key, different body | Client bug: new intent needs a new key |
| `REQUEST_IN_PROGRESS` | 409 | Same key still processing | Retry with the **same** key after `Retry-After` |
| `MODULE_NOT_ENABLED` | 403 | Module entitled but not switched on here | Hide the feature; show "not enabled at this branch" |
| `NOT_ENTITLED` | 403 | Plan lacks the module, or a cap is reached | Show the upgrade message (admin only) |
| `SESSION_CLOSED` | 410 | Dining or staff session closed | QR: rescan or call staff; staff: sign in again |
| `UPGRADE_REQUIRED` | 426 | Device app too old | Install the update at the next safe point |
| `VERSION_CONFLICT` | 409 | Optimistic-concurrency mismatch | Refetch, show the change, retry |
| `VALIDATION_FAILED` | 400 | Body or parameters invalid | Fix the fields in `details` |
| `UNAUTHENTICATED` | 401 | No valid session or token | Sign in / re-pair |
| `PERMISSION_DENIED` | 403 | Missing permission or branch scope | Ask a manager (approval flow where offered) |
| `NOT_FOUND` | 404 | No such resource for this tenant | Refresh the list |
| `RATE_LIMITED` | 429 | Too many requests | Wait `Retry-After` |
| `SERVICE_UNAVAILABLE` | 503 | Dependency down | Retry with backoff; devices switch to offline mode |

### 4.2 Context error codes
Each context declares its codes in `components/<ctx>.yaml` under `x-error-codes`. The table below is generated from those declarations by `tools/doc-qa/build-openapi.mjs`; do not edit it by hand.

<!-- BEGIN GENERATED: context-error-codes -->
_No context codes declared yet._
<!-- END GENERATED: context-error-codes -->

## 5. Lists and pagination
- Cursor-based: `?limit=50&cursor=<opaque>`; `meta.nextCursor` is absent on the last page. `limit` is 1–200, default 50.
- Results are in a stable order (usually `createdAt`, then `id`). Filters are plain query parameters named after fields (`status`, `branchId`, `from`, `to`).
- Small admin lists (roles, stations, printers) return everything in one page.

## 6. Realtime and events
Clients do not poll. State changes are pushed over Socket.IO rooms (`t:{tenant}:b:{branch}…`, [realtime §2.1](../../07-architecture/realtime.md)) carrying the domain event envelope ([event catalog](../events/event-catalog.md)). After a reconnect the client refetches the affected resources; events tell clients *what* changed and the REST resource is the source of truth.

## 7. Versioning and compatibility
- URI major version (`/api/v1`). Additive changes (new fields, new optional parameters, new operations, new error codes within an existing status) do not change the version; clients must ignore unknown fields.
- Device apps send `X-App-Version`. N-1 device releases stay supported (NFR-UPG-002). Below the minimum supported version the server answers 426 `UPGRADE_REQUIRED`; the app updates at the next shift boundary, never mid-shift without warning.

## 8. Operation index
Generated from the contract by `tools/doc-qa/build-openapi.mjs`: one row per operation with method, path, operationId, permission and FRs.

<!-- BEGIN GENERATED: operation-index -->
Operations: **1**. Offline: `online-only`, `lan` (also via the edge agent in LAN_ONLY), `device` (also queued on the device in DEVICE_ONLY).

| Method | Path | operationId | Permission | Idem. | Audited | Offline | FRs |
|---|---|---|---|---|---|---|---|
| GET | `/api/v1/health` | `core_getHealth` | `public` | no | no |  | FR-PLT-010 |
<!-- END GENERATED: operation-index -->
