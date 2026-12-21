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
| Staff user | `staffSession`: HttpOnly session cookie + `X-CSRF-Token` header | `POST /api/v1/auth/login` (`iam_login`, password) or PIN switch on a paired device | Admin web, POS/waiter/KDS after PIN |
| Paired device | `deviceToken`: `Authorization: Bearer <device token>`, plus `X-Staff-Session` for the PIN-signed-in user | Device pairing (`POST /api/v1/device-pairings`, `org_pairDevice`) | POS, waiter, KDS, kiosk, edge agent |
| QR guest | `guestSession`: HttpOnly cookie `__Host-guest` (never in a URL after the first exchange, FR-QR-005) | Scanning a table QR (`POST /api/v1/guest/sessions`, `ord_startGuestSession`) | QR ordering web app |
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

### 3.3 Safe queries sent as POST
A read whose input is too large for a query string (e.g. pricing a cart, `prc_quote`) is a `POST` marked `x-safe: true`: it writes nothing, so it needs no `Idempotency-Key`, has `x-idempotent: false` and no `x-offline`, and can be retried freely.

### 3.4 Commands as actions
Business commands are `POST` sub-resource actions with a `:verb` suffix, e.g. `POST /api/v1/orders/{orderId}:submit`, `POST /api/v1/checks/{checkId}:split`. An action returns the updated resource, or `202 AcceptedCommand` when the work completes asynchronously (e.g. a print job).

## 4. Responses and errors

Success: `{ "success": true, "data": …, "meta": { "traceId": "…", "nextCursor": "…" } }`.
Error: `{ "success": false, "error": { "code": "…", "message": "…", "details": [ … ], "traceId": "…", "currentVersion": 7 } }`.

| HTTP | When |
|---|---|
| 400 | Request validation failed; `details` lists each field. Also `IDEMPOTENCY_KEY_REQUIRED`. A value out of range with no context code is `VALIDATION_FAILED` naming the field, e.g. a pickup time in the past or outside opening hours (FR-TKW-003 AC-1, CR-C26). |
| 401 | Not authenticated or session/token expired. An expired (idle-timed-out) QR guest token is `UNAUTHENTICATED`; the guest rescans the table QR (FR-QR-005, CR-C26). |
| 403 | Missing permission, out-of-scope branch, `NOT_ENTITLED`, `MODULE_NOT_ENABLED`. |
| 404 | Not found. Another tenant's ID gets the same `NOT_FOUND` body as a random ID, so a caller cannot learn that it exists (EC-025, CR-C35). |
| 409 | `VERSION_CONFLICT`, `REQUEST_IN_PROGRESS`, `DUPLICATE_ENTITY`, invalid state transition. |
| 410 | `SESSION_CLOSED`: the dining session is CLOSED (FR-DIN-007 AC-1). |
| 422 | A business rule rejected the request (context code), or `IDEMPOTENCY_KEY_REUSED`. A QR round on a SETTLED session, or with a guest token revoked by a table transfer, is `SESSION_NOT_OPEN` (EC-030, CR-C26, CR-C33). |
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
| `DUPLICATE_ENTITY` | 409 | A new `Idempotency-Key` carries a client-generated ID that already exists (order, payment, …; FR-ORD-002, CR-C26) | Fetch the existing entity; never create it again |
| `MODULE_NOT_ENABLED` | 403 | Module entitled but not switched on here | Hide the feature; show "not enabled at this branch" |
| `NOT_ENTITLED` | 403 | Plan lacks the module (a numeric plan cap is the context code `LIMIT_REACHED`, CR-003) | Show the upgrade message (admin only) |
| `SESSION_CLOSED` | 410 | Dining or staff session closed | QR: rescan or call staff; staff: sign in again |
| `UPGRADE_REQUIRED` | 426 | Device app too old | Install the update at the next safe point |
| `VERSION_CONFLICT` | 409 | Optimistic-concurrency mismatch | Refetch, show the change, retry |
| `INVALID_TRANSITION` | 409 | The resource's current state does not allow this action (state-machines); contexts may use a more specific `<NOUN>_INVALID_TRANSITION` | Refresh; the action is no longer possible |
| `VALIDATION_FAILED` | 400 | Body or parameters invalid | Fix the fields in `details` |
| `UNAUTHENTICATED` | 401 | No valid session or token | Sign in / re-pair |
| `PERMISSION_DENIED` | 403 | Missing permission or branch scope | Ask a manager (approval flow where offered) |
| `NOT_FOUND` | 404 | No such resource for this tenant | Refresh the list |
| `RATE_LIMITED` | 429 | Too many requests | Wait `Retry-After` |
| `SERVICE_UNAVAILABLE` | 503 | Dependency down | Retry with backoff; devices switch to offline mode |

### 4.2 Context error codes
Each context declares its codes in `components/<ctx>.yaml` under `x-error-codes`. The table below is generated from those declarations by `tools/doc-qa/build-openapi.mjs`; do not edit it by hand.

<!-- BEGIN GENERATED: context-error-codes -->
| Context | Code | HTTP | Meaning | FRs |
|---|---|---|---|---|
| aud | `REASON_REQUIRED` | 422 | The action needs a reason code from the list for its action type. Other contexts reuse this code. | FR-AUD-003 |
| aud | `REASON_NOTE_REQUIRED` | 422 | The chosen reason code requires a note (e.g. OTHER). | FR-AUD-003 |
| aud | `REASON_CODE_UNKNOWN` | 422 | The reason code does not exist, is archived, or belongs to another action type. | FR-AUD-003 |
| aud | `REASON_CODE_TAKEN` | 409 | The code already exists for this action type. | FR-AUD-003, FR-PRC-008 |
| aud | `REASON_CODE_SYSTEM` | 422 | System reason codes cannot be archived or have their code changed. | FR-AUD-003 |
| aud | `AUDIT_RANGE_TOO_LARGE` | 422 | The export or archive range is longer than allowed (default 366 days) or exceeds the row cap; narrow the filters. | FR-AUD-002, FR-AUD-005 |
| aud | `AUDIT_EXPORT_NOT_READY` | 409 | The export is not COMPLETED yet. | FR-AUD-002 |
| aud | `AUDIT_EXPORT_EXPIRED` | 410 | The export's download link has expired; request a new export. | FR-AUD-002 |
| bil | `CHECK_NOTHING_TO_BILL` | 422 | Every billable item is already allocated to a check | FR-BIL-001 |
| bil | `CHECK_NOT_OPEN` | 409 | The check is PAID or VOIDED (or PARTIALLY_PAID where only OPEN is allowed) | FR-BIL-001, FR-BIL-003 |
| bil | `CHECK_HAS_PAYMENTS` | 422 | Item/seat split, merge and void need a check without captured payments; pay the remaining balance by split tender | FR-BIL-002, FR-BIL-003 |
| bil | `CHECK_SPLIT_INVALID_QUANTITY` | 422 | Allocations are whole units and cannot exceed the item quantity | FR-BIL-002 |
| bil | `CHECK_ITEM_NOT_BILLABLE` | 422 | The order item is voided, not in this session/order, or already allocated | FR-BIL-001 |
| bil | `CHECK_MERGE_CROSS_SESSION` | 403 | Merging checks of different sessions needs billing.check.merge_cross_session (approval token) | FR-BIL-003 |
| bil | `CHECK_DISCOUNT_APPROVAL_REQUIRED` | 403 | The discount exceeds the role limit; retry with an X-Approval-Token | FR-POS-005 |
| bil | `CHECK_DISCOUNT_OFFLINE_LIMIT` | 422 | The discount exceeds the reduced offline limit (FR-SYN-007) | FR-POS-005 |
| bil | `CHECK_NO_SERVICE_CHARGE` | 422 | The check has no service charge to waive (or it is already waived) (CR-C28) | FR-PRC-005 |
| bil | `ORDER_DISCOUNT_ALREADY_APPLIED` | 422 | The check already has a manual check-level discount and stacking allows at most one (FR-PRC-008 default); remove it first (CR-C26) | FR-PRC-008 |
| bil | `CHECK_BUYER_DETAILS_REQUIRED` | 422 | The check exceeds billing.buyer_details_threshold; buyer name/BIN are needed before the invoice is issued | FR-BIL-008 |
| bil | `CHECK_BUYER_BIN_INVALID` | 422 | The BIN is not 13 digits or fails the checksum ([Verify] G-TAX) | FR-BIL-008 |
| bil | `INVOICE_IMMUTABLE` | 409 | Issued invoices cannot be changed; use a credit note | FR-BIL-006 |
| bil | `INVOICE_ALREADY_REISSUED` | 409 | The invoice was already replaced by a re-issue | FR-BIL-008 |
| bil | `INVOICE_SERIES_ACTIVE` | 409 | A new sub-series needs the current series CLOSED with COUNTER_LOST | FR-BIL-005 |
| bil | `INVOICE_NUMBER_EXCEPTION_NOT_OPEN` | 409 | The exception is already EXPLAINED or AUTO_RESOLVED | FR-BIL-005 |
| bil | `CREDIT_NOTE_EXCEEDS_INVOICE` | 422 | Credit notes of an invoice would exceed its total | FR-BIL-006 |
| cat | `SKU_EXISTS` | 409 | Another non-archived product of the brand has this SKU (case-insensitive). | FR-CAT-003 |
| cat | `CATALOG_VARIANTS_INVALID` | 422 | A product must have 0 or >= 2 active variants with exactly one default, and a price for each. | FR-CAT-004 |
| cat | `CATALOG_MODIFIER_RANGE_INVALID` | 422 | Modifier group min/max (or a per-product override) is inconsistent: min > max, or max below the number of defaults. | FR-CAT-005 |
| cat | `CATALOG_CATEGORY_DEPTH_EXCEEDED` | 422 | Sub-categories are one level deep; the chosen parent already has a parent. | FR-CAT-002 |
| cat | `CATALOG_BRAND_MISMATCH` | 422 | Linked menu, category, product and modifier group must belong to the same brand. | FR-CAT-001 |
| cat | `CATALOG_IMAGE_INVALID` | 422 | Image is larger than 5 MB, not an image type, or the product already has 5 images. | FR-CAT-003 |
| cat | `CATALOG_ARCHIVE_IN_USE` | 409 | Cannot archive: still used by active rows (e.g. a category with active products, a modifier group linked to products, a course used as default). | FR-CAT-002, FR-CAT-005, FR-CAT-016 |
| cat | `CATALOG_ROUTING_STATION_INVALID` | 422 | The routing target station does not belong to the branch or is archived. | FR-KIT-001 |
| cat | `CATALOG_PUBLISH_VALIDATION_FAILED` | 422 | Publish validation failed; nothing was published. error.details lists every failing item (missing tax category or routing, modifier rules, price-list ambiguity, images). | FR-CAT-012, FR-CAT-003, FR-PRC-001 |
| cat | `CATALOG_PUBLISH_IN_PROGRESS` | 409 | Another publication of this brand is running; retry after it completes. | FR-CAT-012 |
| cat | `CATALOG_PUBLICATION_NOT_CANCELLABLE` | 409 | Only a SCHEDULED publication can be cancelled. | FR-CAT-012 |
| cat | `CATALOG_ITEM_NOT_PUBLISHED` | 422 | The sold-out target is not in the branch's published catalog version. | FR-CAT-010 |
| cat | `CATALOG_NOT_PUBLISHED` | 404 | The branch has no published catalog version yet (go-live checklist). | FR-CAT-012 |
| cfg | `SETTING_UNKNOWN` | 404 | No setting definition with this key (or it is not released). | FR-CFG-001 |
| cfg | `SETTING_VALUE_INVALID` | 422 | The value does not match the key's type or range; details carry the JSON-Schema errors (FR-CFG-001 AC-3, FR-CFG-008 AC-2). | FR-CFG-001, FR-CFG-008 |
| cfg | `SETTING_LOCKED` | 422 | A higher level locked the key; lower levels cannot override it. | FR-CFG-002 |
| cfg | `LEVEL_NOT_ALLOWED` | 422 | The key cannot be set at this level. | FR-CFG-002 |
| cfg | `DEPENDENCY_MISSING` | 422 | Enabling needs something that is missing (e.g. tables for QR ordering); details list the failed rules. | FR-CFG-006 |
| cfg | `CHANNEL_DISABLED` | 403 | The channel or module is disabled or draining for this branch; new transactions are refused. Other contexts reuse this code. | FR-CFG-004, FR-CFG-014 |
| cfg | `DRAIN_NOT_ACTIVE` | 409 | The drain operation is no longer DRAINING. | FR-CFG-014 |
| cfg | `TEMPLATE_FIELD_LOCKED` | 422 | The document-template field is legally required and cannot be disabled. | FR-CFG-009 |
| cfg | `BUSINESS_TEMPLATE_NOT_AVAILABLE` | 422 | The business template is not published for this release or plan. | FR-CFG-010 |
| cfg | `ROLLBACK_TARGET_INVALID` | 422 | The revision belongs to another key or scope. | FR-CFG-007 |
| csh | `REGISTER_ALREADY_BOUND` | 409 | The register is bound to another active device; unbind it first | FR-CSH-001 |
| csh | `REGISTER_DEVICE_ALREADY_BOUND` | 409 | The device is already bound to another register | FR-CSH-001 |
| csh | `REGISTER_DEVICE_NOT_POS` | 422 | Only an ACTIVE device in role mode POS of the same branch can be bound | FR-CSH-001 |
| csh | `REGISTER_CODE_LOCKED` | 422 | The register code is part of the invoice prefix and cannot change after its first invoice | FR-CSH-001, FR-BIL-005 |
| csh | `REGISTER_HAS_OPEN_SHIFT` | 409 | The register has a shift that is not CLOSED (unbind/archive refused) | FR-CSH-001 |
| csh | `BUSINESS_DAY_ALREADY_OPEN` | 409 | The branch already has a business day that is not CLOSED | FR-CSH-008 |
| csh | `BUSINESS_DAY_NOT_OPEN` | 422 | No OPEN business day for the branch and auto-open is off; open the day first | FR-CSH-002 |
| csh | `BUSINESS_DAY_CLOSE_BLOCKED` | 422 | Open shifts, pending payments, unresolved orders, open sync conflicts or invoice-number exceptions block the close; details list them | FR-CSH-008 |
| csh | `BUSINESS_DAY_NOT_CLOSING` | 409 | The action needs the business day in CLOSING | FR-CSH-008 |
| csh | `SHIFT_ALREADY_OPEN` | 409 | The register already has a shift that is not CLOSED | FR-CSH-002 |
| csh | `SHIFT_NOT_OPEN` | 409 | The shift is not OPEN (or not CLOSING for close actions) | FR-CSH-005 |
| csh | `SHIFT_CLOSED` | 409 | The shift is CLOSED; movements and payment voids are no longer accepted | FR-CSH-005 |
| csh | `SHIFT_HANDOVER_ACK_REQUIRED` | 403 | A TRANSFER hand-over needs the receiving shift's cashier to acknowledge with their PIN (X-Approval-Token from iam_createApproval by that cashier) (CR-C34) | FR-CSH-006 |
| csh | `SHIFT_OPEN_ORDERS` | 422 | The open-order policy is BLOCK and the shift still owns unpaid checks; details list them | FR-CSH-006 |
| csh | `SHIFT_SELF_APPROVAL_NOT_ALLOWED` | 422 | The cashier cannot approve the variance of their own shift | FR-CSH-005 |
| csh | `SHIFT_NOT_PENDING_APPROVAL` | 409 | Variance approval needs the shift in PENDING_APPROVAL | FR-CSH-005 |
| csh | `CASH_COUNT_TOTAL_MISMATCH` | 422 | The denomination lines do not add up to the counted total | FR-CSH-002, FR-CSH-005 |
| csh | `CASH_APPROVAL_REQUIRED` | 403 | The paid-out exceeds the role threshold; retry with an X-Approval-Token | FR-CSH-003 |
| csh | `CASH_MOVEMENT_ALREADY_REVERSED` | 409 | The movement already has a correction | FR-CSH-003 |
| csh | `CASH_MOVEMENT_NOT_CORRECTABLE` | 422 | Cash sales, sale voids and refunds are corrected through payments/refunds, not by a cash correction | FR-CSH-003 |
| cus | `CUSTOMER_PHONE_INVALID` | 422 | Not a valid mobile number after E.164 normalization (+880…, pattern [Verify]) | FR-CUS-001, FR-POS-008 |
| cus | `CUSTOMER_PHONE_EXISTS` | 409 | An ACTIVE profile with this phone exists; details carry its id | FR-CUS-001 |
| cus | `CUSTOMER_ANONYMIZED` | 409 | The profile was anonymized and cannot be changed | FR-CUS-008 |
| cus | `CUSTOMER_REQUEST_INVALID_TRANSITION` | 409 | The data-subject request is not in a state that allows this action | FR-CUS-008 |
| cus | `CUSTOMER_REQUEST_TYPE_MISMATCH` | 422 | The action does not match the request type (erasure vs export) | FR-CUS-008 |
| iam | `AUTH_ACCOUNT_LOCKED` | 423 | Too many failed logins; the account is locked for 15 minutes (FR-IAM-007 AC-3). | FR-IAM-007 |
| iam | `AUTH_TOKEN_INVALID` | 410 | The invitation or password-reset token is unknown, used or expired. | FR-IAM-007, FR-IAM-013 |
| iam | `PASSWORD_TOO_WEAK` | 422 | The password breaks the policy (length, common-password list). | FR-IAM-007 |
| iam | `PIN_LOCKED` | 423 | Too many wrong PINs on this device; the user is locked on it and the manager is notified. | FR-IAM-002 |
| iam | `PIN_NOT_ALLOWED_ON_BRANCH` | 403 | The user has no role assignment covering this device's branch. | FR-IAM-002, FR-IAM-004 |
| iam | `USER_LOGIN_TAKEN` | 409 | The email or phone already belongs to a user of this tenant. | FR-IAM-013 |
| iam | `USER_OWNER_PROTECTED` | 422 | The last tenant owner cannot be deactivated or lose the owner role. | FR-IAM-003, FR-IAM-013 |
| iam | `ROLE_CODE_TAKEN` | 409 | A role with this code exists. | FR-IAM-003 |
| iam | `ROLE_IN_USE` | 409 | The role has active assignments; revoke them first. | FR-IAM-003 |
| iam | `CANNOT_GRANT_UNHELD_PERMISSION` | 403 | A user can only put permissions they hold themselves into roles or assignments. | FR-IAM-003 |
| iam | `PERMISSION_REALM_INVALID` | 422 | Platform-realm permissions cannot be granted to tenant roles; unknown codes are rejected. | FR-IAM-003, FR-IAM-012 |
| iam | `APPROVAL_REQUIRED` | 403 | The action needs a manager approval: retry with X-Approval-Token from iam_createApproval. details name the permission. | FR-IAM-006 |
| iam | `APPROVAL_TOKEN_INVALID` | 422 | The approval token is expired, already used, or bound to a different command. | FR-IAM-006 |
| iam | `APPROVER_NOT_AUTHORIZED` | 403 | The approver does not hold the permission in scope, or the credential is wrong. | FR-IAM-006 |
| iam | `SELF_APPROVAL_NOT_ALLOWED` | 422 | Approver = requester, and self-approval is not allowed for this role or tenant. | FR-IAM-006 |
| iam | `PIN_TOO_SHORT_FOR_APPROVER` | 422 | A user who can approve sensitive actions needs a PIN of at least 6 digits (BR-IAM-019, CR-007). | FR-IAM-006, FR-IAM-002 |
| iam | `PIN_CHANGE_REQUIRED` | 403 | The PIN was invalidated (its verifier was cached on a revoked device, BR-IAM-018, or the user became an approver with a short PIN); set a new PIN in the admin web or ask a manager to reset it. | FR-IAM-002, FR-ORG-009 |
| iam | `MFA_ENROLMENT_REQUIRED` | 403 | The session is enrolment-only; an OWNER or ORG_ADMIN must enrol a TOTP factor before any other operation (FR-IAM-009 AC-2). | FR-IAM-009 |
| iam | `MFA_CHALLENGE_EXPIRED` | 410 | The login challenge is older than 5 minutes, already used, or void after 5 wrong codes; sign in again. | FR-IAM-009 |
| iam | `MFA_CODE_INVALID` | 422 | The TOTP code is wrong or already used in this 30-second step (enrolment confirmation, recovery-code regeneration). | FR-IAM-009 |
| iam | `MFA_ALREADY_ENROLLED` | 409 | The user already has an active factor; reset or recover it before enrolling again. | FR-IAM-009 |
| iam | `MFA_SELF_RESET_NOT_ALLOWED` | 422 | Nobody resets their own MFA; use a recovery code, or ask the OWNER (BR-IAM-020). | FR-IAM-009 |
| intg | `EDGE_AGENT_REQUIRED` | 422 | The branch has no active edge agent; silent printing and drawer kicks always go through it (FR-INT-001 AC-5). | FR-INT-001, FR-INT-002 |
| intg | `PRINTER_INACTIVE` | 422 | The printer is archived or inactive. | FR-INT-001 |
| intg | `TEMPLATE_PAPER_MISMATCH` | 422 | The template's paper width does not match the printer (CR-C28). | FR-CFG-009 |
| kit | `KITCHEN_TICKET_RECALL_WINDOW_EXPIRED` | 409 | The ticket was bumped longer ago than the station's recall window (kitchen.recall_window_minutes). | FR-KIT-004 |
| kit | `KITCHEN_TICKET_NOT_RECALLABLE` | 409 | Only a DONE ticket can be recalled. | FR-KIT-004 |
| kit | `KITCHEN_TICKET_CANCELLED` | 409 | The ticket was cancelled (all its items voided); it can no longer be bumped. | FR-KIT-003, FR-KIT-005 |
| kit | `KITCHEN_CHANGE_NOT_ACKNOWLEDGED` | 409 | The ticket carries a change or void line that requires acknowledgement before it is bumped (BR-KIT-007). | FR-KIT-005 |
| kit | `KITCHEN_ITEM_FINAL` | 409 | The ticket item is SERVED or VOIDED and cannot change. | FR-KIT-003 |
| kit | `KITCHEN_STATION_NOT_BOUND` | 403 | The KDS device is not bound to the ticket's station (expo devices see all stations of their branch). | FR-KIT-002, FR-KIT-009 |
| kit | `PRINT_JOB_NOT_RETRYABLE` | 409 | Only a FAILED print job can be retried. | FR-KIT-006 |
| kit | `PRINT_JOB_FINAL` | 409 | The print job is PRINTED or CANCELLED; its status can no longer change. | FR-KIT-006 |
| kit | `PICKUP_ALREADY_COLLECTED` | 409 | The order was already handed over; the response tells who and when (FR-TKW-006 AC-3). | FR-TKW-006 |
| kit | `PICKUP_NOT_READY` | 409 | Not every item is READY; hand over early with a reason instead (fulfillment.pickup.early_handover). | FR-TKW-006 |
| kit | `PICKUP_PAYMENT_REQUIRED` | 409 | Balance due is not zero; takeaway orders are paid before handover (BR-TKW-002). | FR-TKW-006, FR-TKW-001 |
| kit | `PICKUP_VERIFICATION_FAILED` | 422 | The token, phone or order number given does not match the pickup task. | FR-TKW-006 |
| kit | `PICKUP_NOT_COLLECTABLE` | 409 | The pickup task is CANCELLED or WRITTEN_OFF. | FR-TKW-006 |
| ntf | `NOTIFICATION_EXPIRED` | 410 | The notification expired before it was acknowledged. | FR-NTF-001 |
| ntf | `NOTIFICATION_NOT_ACKNOWLEDGEABLE` | 409 | The notification does not require acknowledgement or is already dismissed. | FR-NTF-001 |
| ord | `ITEM_UNAVAILABLE` | 422 | A line's product/variant/modifier is sold out or not in the published catalog; details name the lines; nothing is stored | FR-ORD-003, FR-QR-008 |
| ord | `MODIFIER_REQUIRED` | 422 | A required modifier group (min/max) is not satisfied for a line | FR-ORD-003, FR-QR-007 |
| ord | `VARIANT_REQUIRED` | 422 | A line names a product that has variants but no variantId; details name the line; nothing is stored (CR-C26) | FR-CAT-004, FR-ORD-003 |
| ord | `DISCOUNT_EXCEEDS_AMOUNT` | 422 | A fixed manual discount is larger than the line or check amount it applies to; nothing is stored (CR-C26) | FR-PRC-008 |
| ord | `FULFILLMENT_NOT_ALLOWED` | 422 | A product is not allowed for the order's fulfillment type | FR-ORD-003 |
| ord | `MENU_NOT_ACTIVE` | 422 | An item's menu schedule is not active now (override with ordering.order.override_schedule) | FR-ORD-003 |
| ord | `ORDER_PRICE_CHANGED` | 409 | The client quote differs from the server price beyond rounding; details carry the server quote to confirm | FR-QR-007, FR-PRC-014 |
| ord | `ORDER_NOT_DRAFT` | 409 | Only a DRAFT (parked) order can be replaced or submitted this way | FR-POS-003 |
| ord | `ORDER_HAS_PAYMENTS` | 409 | The order has captured payments; merge, split or cancel is refused | FR-ORD-014 |
| ord | `ORDER_NOT_MERGEABLE` | 422 | Orders differ in branch, business day, session or fulfillment type, or one is closed | FR-ORD-014 |
| ord | `ORDER_ACCEPTANCE_NOT_PENDING` | 409 | Accept/reject on an order that is not waiting for acceptance | FR-ORD-005, FR-WTR-006 |
| ord | `CUSTOMER_PHONE_REQUIRED` | 422 | Phone orders need a customer phone number | FR-ORD-024 |
| ord | `CROSS_BRANCH_NOT_ALLOWED` | 422 | The target order/session/table belongs to another branch | FR-ORD-013 |
| ord | `ITEM_ALREADY_SENT` | 409 | The item was fired; edit by void and re-add | FR-ORD-008 |
| ord | `ITEM_ALREADY_SERVED` | 409 | A served item cannot be voided; use remake or comp | FR-ORD-009, FR-ORD-026 |
| ord | `ITEM_BILLED` | 409 | The item is on a check with captured payments | FR-ORD-013 |
| ord | `ITEM_INVOICED` | 409 | The item is on an issued invoice; use a refund instead of a comp | FR-ORD-026 |
| ord | `ITEM_DISCOUNT_ABOVE_LIMIT` | 403 | The discount exceeds the role limit (or the reduced offline limit) and no approval token was given | FR-POS-005, FR-PRC-008 |
| ord | `NOTE_TOO_LONG` | 400 | A note exceeds its maximum length (item 200, order 300) | FR-ORD-011 |
| ord | `INVALID_SEAT` | 422 | Seat number is above the session guest count | FR-ORD-012 |
| ord | `SESSION_NOT_OPEN` | 422 | No OPEN dining session for this guest — none yet under STAFF_OPENS, the session is SETTLED, or the guest token was revoked by a table transfer (CR-C26, CR-C33) | FR-QR-004, FR-DIN-002, FR-DIN-004, FR-DIN-007 |
| ord | `SESSION_BILL_REQUESTED` | 409 | New round on a BILL_REQUESTED session while dining.allow_order_after_bill_request is false | FR-ORD-006 |
| ord | `SESSION_HAS_BALANCE` | 409 | The session cannot close: not every live item is on a PAID check | FR-DIN-007 |
| ord | `SESSION_NOT_EMPTY` | 409 | Only a session without live orders can be cancelled | FR-DIN-007 |
| ord | `TABLE_OCCUPIED` | 409 | The table has an OPEN session and share was not confirmed | FR-DIN-002, FR-DIN-004 |
| ord | `TABLE_SESSION_LIMIT` | 409 | The shared table already has dining.max_sessions_per_table sessions | FR-DIN-005 |
| ord | `TABLE_OUT_OF_SERVICE` | 409 | The table is out of service and cannot be seated | FR-DIN-001 |
| ord | `TABLE_NOT_COMBINABLE` | 422 | A table is not combinable or on another floor | FR-DIN-005 |
| ord | `GUEST_TABLE_TOKEN_INVALID` | 404 | Unknown, tampered or superseded table token: generic 'invalid code' page; the attempt is logged | FR-QR-001 |
| ord | `GUEST_PIN_REQUIRED` | 403 | The session has a PIN that this browser has not verified | FR-QR-005 |
| ord | `GUEST_PIN_INVALID` | 422 | Wrong session PIN; details carry attempts left | FR-QR-005 |
| ord | `GUEST_PIN_LOCKED` | 423 | Five wrong PINs: this browser is locked out and the waiter is alerted | FR-QR-005 |
| ord | `SERVICE_REQUEST_ALREADY_OPEN` | 409 | An OPEN request of this type already exists for the session; details carry its id ('Request already sent') | FR-DIN-008 |
| org | `BRAND_CODE_TAKEN` | 409 | A brand with this code exists in the tenant. | FR-ORG-001 |
| org | `BRAND_HAS_ACTIVE_BRANCHES` | 422 | A brand with active branches cannot be archived. | FR-ORG-001 |
| org | `BRAND_ASSET_INVALID` | 422 | The file is not PNG, SVG or WebP, is too large for its kind, or the SVG has scripts or external references (CR-C28). | FR-ORG-001 |
| org | `CONTRAST_TOO_LOW` | 422 | The theme colour fails the contrast check; details carry a suggested colour. | FR-CFG-011 |
| org | `LEGAL_ENTITY_IN_USE` | 409 | The legal entity still has active branches. | FR-ORG-002 |
| org | `BRANCH_CODE_TAKEN` | 409 | A branch with this code exists in the tenant. | FR-ORG-002 |
| org | `BRANCH_PRIMARY_BRAND_REQUIRED` | 422 | A branch needs exactly one primary brand. | FR-ORG-002 |
| org | `GO_LIVE_CHECKLIST_INCOMPLETE` | 422 | The go-live checklist has failing items, or the check is stale; details list the items. | FR-PLT-016 |
| org | `BRANCH_NOT_IN_TRAINING` | 409 | Go-live or training purge on a branch that is already LIVE. | FR-PLT-016 |
| org | `BRANCH_NOT_LIVE` | 409 | Return to training requested for a branch that is not LIVE. | FR-PLT-016 |
| org | `BRANCH_HAS_OPEN_SHIFTS` | 409 | The branch mode cannot change while a shift is OPEN. | FR-PLT-016 |
| org | `CHANNEL_PAUSED` | 403 | The branch or channel is temporarily closed; customers see 'Ordering paused, please call staff'. Returned by ordering endpoints. | FR-ORG-003 |
| org | `CLOSURE_ALREADY_ACTIVE` | 409 | An open closure already covers this branch/channel. | FR-ORG-003 |
| org | `FLOOR_HAS_TABLES` | 422 | A floor with active tables cannot be archived; deactivate or move the tables first. | FR-ORG-004 |
| org | `ZONE_NOT_ON_FLOOR` | 422 | The zone belongs to a different floor than the table. | FR-ORG-004, FR-ORG-005 |
| org | `TABLE_LABEL_EXISTS` | 409 | The table label is already used in the branch. | FR-ORG-005 |
| org | `TABLE_IN_USE` | 409 | The table has an OPEN dining session. | FR-ORG-005 |
| org | `STATION_TYPE_CODE_TAKEN` | 409 | A station type with this code exists. | FR-ORG-006 |
| org | `STATION_DEVICE_INVALID` | 422 | Only KDS/EXPO devices of the same branch can be bound to a station. | FR-ORG-006 |
| org | `PAIRING_CODE_INVALID` | 422 | The pairing code is unknown, used, invalidated or expired; repeated failures rate-limit the IP. | FR-ORG-007 |
| org | `DEVICE_NOT_PENDING` | 409 | A new pairing code can only be issued for a device in PENDING_PAIRING. | FR-ORG-007 |
| org | `DEVICE_REVOKED` | 403 | The device credential was revoked; only the final outbox upload and the wipe confirmation are accepted. | FR-ORG-009 |
| org | `DEVICE_SUSPENDED` | 403 | The device is suspended. | FR-ORG-009 |
| org | `PRINTER_IN_USE` | 409 | The printer is referenced by a station, register or device; reassign first. | FR-ORG-010 |
| pay | `PAYMENT_METHOD_NOT_ENABLED` | 422 | The method is inactive, not enabled for this branch/channel, or not entitled | FR-PAY-001 |
| pay | `PAYMENT_METHOD_NOT_ALLOWED_OFFLINE` | 422 | The method is not on the offline allow-list (gateway never; card/MFS per setting) | FR-PAY-003, FR-PAY-007 |
| pay | `PAYMENT_NO_REGISTER` | 422 | Cash needs a device bound to a register | FR-CSH-001 |
| pay | `PAYMENT_NO_OPEN_SHIFT` | 422 | Cash needs an OPEN shift on the device's register ('open a shift first') | FR-PAY-002 |
| pay | `PAYMENT_CHECK_NOT_PAYABLE` | 409 | The check is PAID or VOIDED | FR-PAY-004, FR-PAY-005 |
| pay | `PAYMENT_EXCEEDS_BALANCE` | 422 | The applied amount exceeds the check balance (no cash-back, no overpayment) | FR-PAY-003, FR-PAY-005 |
| pay | `PAYMENT_TENDERED_TOO_LOW` | 422 | Tendered cash is below the applied amount | FR-PAY-002 |
| pay | `PAYMENT_REFERENCE_REQUIRED` | 422 | The method requires an approval code / transaction ID | FR-PAY-003, FR-PAY-007 |
| pay | `PAYMENT_CARD_DATA_REJECTED` | 422 | Input looks like a card number; only the last 4 digits and the approval code are accepted | FR-PAY-003 |
| pay | `PAYMENT_TXN_ID_INVALID` | 422 | The MFS transaction ID does not match the provider pattern ([Verify]) | FR-PAY-007 |
| pay | `PAYMENT_TXN_ID_DUPLICATE` | 409 | The MFS transaction ID is already recorded; details carry the original payment id | FR-PAY-007 |
| pay | `PAYMENT_VOID_NOT_ALLOWED` | 409 | The invoice is issued or the shift is CLOSED; use the refund flow | FR-PAY-011 |
| pay | `PAYMENT_VOID_APPROVAL_REQUIRED` | 403 | The void exceeds the role limit; retry with an X-Approval-Token | FR-PAY-011 |
| pay | `PAYMENT_NOT_CAPTURED` | 409 | Only a CAPTURED payment can be voided or verified | FR-PAY-011 |
| pay | `PAYMENT_VERIFICATION_NOT_REQUIRED` | 409 | The payment does not need verification | FR-PAY-003, FR-PAY-007 |
| pay | `PAYMENT_ALREADY_VERIFIED` | 409 | The payment is already VERIFIED | FR-PAY-003, FR-PAY-007 |
| pay | `PAYMENT_INVOICE_FACT_INVALID` | 422 | issuedInvoice is accepted only from an offline replay that makes the check PAID, with a series of the paying register | FR-BIL-005 |
| pay | `REFUND_INVOICE_REQUIRED` | 422 | Refunds need an issued invoice; before issue, void the payment | FR-PAY-010 |
| pay | `REFUND_EXCEEDS_PAID` | 422 | Total refunded would exceed the amount paid (per payment and per invoice) | FR-PAY-010 |
| pay | `REFUND_SELF_APPROVAL_NOT_ALLOWED` | 403 | The requester cannot approve their own refund | FR-PAY-010 |
| pay | `REFUND_APPROVER_LIMIT_EXCEEDED` | 403 | The amount is above the approver's refund limit (pilot: BRANCH_MANAGER ≤ ৳5,000) | FR-PAY-010 |
| pay | `REFUND_INVALID_TRANSITION` | 409 | The refund is not in a state that allows this action | FR-PAY-010 |
| pay | `REFUND_NO_OPEN_SHIFT` | 422 | A cash refund needs an OPEN shift on the device's register | FR-PAY-010 |
| plt | `SUPPORT_STEP_UP_REQUIRED` | 403 | Entering a support grant needs an MFA verification of the platform session within the last 5 minutes (FR-PLT-011 AC-5, CR-007). | FR-PLT-011 |
| plt | `SLUG_TAKEN` | 409 | The tenant slug is already used. | FR-PLT-001 |
| plt | `TENANT_SUSPENDED` | 403 | The tenant is suspended: writes and customer ordering are rejected; reads and exports work. | FR-PLT-002 |
| plt | `TENANT_INVALID_TRANSITION` | 409 | The tenant status does not allow this change (e.g. reactivating an ACTIVE tenant). | FR-PLT-002 |
| plt | `LIMIT_REACHED` | 403 | A plan limit (branches, devices per role, users) is reached; exactly one of two concurrent requests for the last slot succeeds. | FR-PLT-006, FR-ORG-007 |
| plt | `PLAN_CODE_TAKEN` | 409 | A plan with this code exists. | FR-PLT-003 |
| plt | `PLAN_VERSION_NOT_DRAFT` | 409 | Only DRAFT plan versions can be edited or published. | FR-PLT-003 |
| plt | `PLAN_DEPENDENCY_INVALID` | 422 | The plan's modules/channels break a dependency rule (e.g. QR pay without online payments). | FR-PLT-003, FR-CFG-006 |
| plt | `SUBSCRIPTION_INVALID_TRANSITION` | 409 | The subscription status does not allow this change. | FR-PLT-004, FR-PLT-007 |
| plt | `ENTITLEMENT_FEATURE_UNKNOWN` | 422 | The feature code is not in the platform catalog, or the override kind does not match it. | FR-PLT-005 |
| plt | `SUPPORT_GRANT_NOT_ACTIVE` | 403 | No approved, unexpired support grant covers this tenant/branch. | FR-PLT-011, FR-IAM-012 |
| plt | `SUPPORT_GRANT_READ_ONLY` | 403 | The active grant is READ_ONLY; writes are rejected. | FR-PLT-011 |
| plt | `SUPPORT_GRANT_INVALID_TRANSITION` | 409 | The grant is not in a state that allows this decision. | FR-PLT-011 |
| plt | `SUPPORT_EMERGENCY_SAME_APPROVER` | 422 | Emergency access must be approved by a second platform user. | FR-PLT-011 |
| plt | `PLATFORM_MFA_REQUIRED` | 403 | The platform session has not completed MFA. | FR-IAM-012 |
| plt | `PLATFORM_ACCOUNT_LOCKED` | 423 | Too many failed platform logins; locked for a period. | FR-IAM-012, FR-IAM-007 |
| plt | `PLATFORM_USER_EMAIL_TAKEN` | 409 | Another platform user already has this email (CR-C28). | FR-IAM-012 |
| plt | `PLATFORM_USER_LAST_SUPER_ADMIN` | 409 | The change would leave no ACTIVE PLATFORM_SUPER_ADMIN (CR-C28). | FR-IAM-012 |
| plt | `PLATFORM_USER_SELF_ACTION` | 422 | A platform user cannot change their own role, reset their own MFA or deactivate themselves (CR-C28). | FR-IAM-012 |
| prc | `TAX_RULE_OVERLAP` | 422 | Another rule of the same profile, category and tax type is in force in an overlapping [effectiveFrom, effectiveTo) range. | FR-PRC-003 |
| prc | `TAX_RULE_IMMUTABLE` | 409 | A used rate is never edited: only isEnabled and effectiveTo may change; add a new rule for a new rate. | FR-PRC-003, FR-PRC-004 |
| prc | `TAX_EFFECTIVE_DATE_IN_PAST` | 422 | Rate, profile assignment and price-mode changes take effect today or later in the branch time zone; history is never rewritten. | FR-PRC-003 |
| prc | `TAX_PROFILE_NOT_ASSIGNED` | 422 | The branch has no tax profile in force at the pricing time (go-live checklist). | FR-PRC-003 |
| prc | `TAX_CATEGORY_IN_USE` | 409 | The tax category is used by a product or a charge rule and cannot be archived. | FR-PRC-003 |
| prc | `PRICE_LIST_SCOPE_INVALID` | 422 | Scope fields do not match scopeKind (TENANT: none; BRAND: brandId; BRANCH: branchId, and the branch must serve the brand when brandId is set). | FR-PRC-001 |
| prc | `PRICE_LIST_ENTRY_TARGET_INVALID` | 422 | An entry's target does not exist in the catalog with that targetKind, or belongs to a brand outside the list's scope. | FR-PRC-001 |
| prc | `PRICE_LIST_AMBIGUOUS` | 422 | Two price lists with the same specificity, priority and overlapping validity price the same target; resolve before publishing (BR-PRC-002). | FR-PRC-001 |
| prc | `CHARGE_RULE_INVALID` | 422 | Charge rule fields are inconsistent: PERCENT needs ratePercent, FIXED_* needs amount; PACKAGING never applies to DINE_IN (BR-PRC-011); DELIVERY is R2. | FR-PRC-005, FR-PRC-006 |
| prc | `PRICING_SNAPSHOT_NOT_PUBLISHED` | 404 | The branch has no published pricing snapshot yet (it is built by the first catalog publish). | FR-PRC-012 |
| prc | `PRICING_ITEM_UNAVAILABLE` | 422 | A quoted line refers to a product, variant or modifier that is not in the branch's published catalog, or is not allowed for this channel or fulfillment type. | FR-PRC-012 |
| rpt | `REPORT_RANGE_TOO_LARGE` | 422 | The date range exceeds the interactive limit; use an export | FR-RPT-013 |
| rpt | `REPORT_BRANCH_OUT_OF_SCOPE` | 403 | A requested branch is outside the caller's role scope | FR-RPT-001 |
| rpt | `REPORT_PERIOD_INVALID` | 422 | Invalid tax period or date range | FR-RPT-006 |
| rpt | `REPORT_EXPORT_NOT_READY` | 409 | The export is not COMPLETED (or has EXPIRED) | FR-RPT-013 |
| syn | `SYNC_BATCH_TOO_LARGE` | 400 | An upload batch holds more than 100 commands or more than one device's commands out of seq order | FR-SYN-008 |
| syn | `SYNC_DEVICE_MISMATCH` | 403 | A command's deviceId/branchId does not match the authenticated device (or, via the agent, a device of the agent's branch) | FR-SYN-004, BR-SYN-006 |
| syn | `SYNC_DEVICE_REVOKED` | 403 | The device was revoked before the command was created; only the final outbox upload and wipe acknowledgement are accepted until wiped | FR-SYN-001, FR-ORG-009 |
| syn | `SYNC_SEQUENCE_GAP` | 409 | Earlier commands of this device are missing; later commands are DEFERRED until the gap is filled or declared lost | FR-SYN-003, BR-SYN-005 |
| syn | `SYNC_COMMAND_TOO_OLD` | 422 | The command was created after the device's offline deadline (offline.max_hours plus extensions) or is older than the command age limit | FR-SYN-007, BR-SYN-011 |
| syn | `SYNC_STREAM_UNKNOWN` | 404 | No such sync stream | FR-SYN-010 |
| syn | `SYNC_SNAPSHOT_REQUIRED` | 410 | The requested version is older than the retained change history; fetch the stream snapshot and reset the cursor | FR-SYN-010 |
| syn | `SYNC_CURSOR_BACKWARDS` | 409 | A reported cursor is lower than the stored one without a new full snapshot | BR-SYN-015 |
| syn | `SYNC_INVOICE_COUNTER_BACKWARDS` | 409 | A reported invoice counter is lower than the value already mirrored for this reporter | FR-SYN-006, BR-BIL-012 |
| syn | `SYNC_INVOICE_COUNTER_UNRECOVERABLE` | 409 | No counter can be recovered from cloud, agent or device; issuing stays blocked until a manager starts a new sub-series | FR-SYN-006 |
| syn | `LEASE_BUSINESS_DAY_NOT_OPEN` | 409 | Order-number leases are allocated only for an open business day of the branch | FR-SYN-006 |
| syn | `LEASE_RANGE_UNAVAILABLE` | 409 | No free order-number block of the requested size remains for this branch and business day | FR-SYN-006, FR-ORD-016 |
| syn | `LEASE_NOT_WITHIN_PARENT` | 422 | A sub-lease must lie inside the holder agent's active parent lease | FR-SYN-006, BR-SYN-009 |
| syn | `LEASE_LIMIT_REACHED` | 429 | The device already holds 3 outstanding leases for this series (NFR-SEC-006, CR-007) | FR-SYN-006 |
| syn | `LEASE_NOT_ACTIVE` | 409 | The lease is already EXHAUSTED or RELEASED | FR-SYN-006 |
| syn | `SYNC_OFFLINE_EXTENSION_INVALID` | 422 | An offline extension must move the deadline forward by at most 24 hours from the previous deadline | FR-SYN-007, BR-SYN-011 |
| syn | `CONFLICT_ALREADY_RESOLVED` | 409 | The conflict case is already RESOLVED | FR-SYN-009 |
| syn | `CONFLICT_ACK_NOT_ALLOWED` | 422 | Only INFO conflict cases can be acknowledged; REVIEW cases need a resolution with a note | FR-SYN-009, BR-SYN-019 |
| syn | `CONFLICT_NOTE_REQUIRED` | 422 | A resolution other than ACKNOWLEDGED needs a note | FR-SYN-009 |
| syn | `AGENT_NOT_PAIRED` | 403 | The caller is not an active EDGE_AGENT device of this branch | FR-SYN-012 |
| syn | `AGENT_CSR_INVALID` | 422 | The certificate signing request is malformed or names a host other than the agent's <agent-id>.edge.<platform-domain> | FR-SYN-012, NFR-SEC-007 |
| syn | `AGENT_CERTIFICATE_PENDING` | 409 | The ACME DNS-01 order for the agent certificate is still in progress; retry after Retry-After | FR-SYN-012 |
| syn | `AGENT_UPDATE_NOT_ALLOWED` | 409 | An update cannot be scheduled now: another update is live, or the release is withdrawn or not offered to this agent | FR-SYN-012, BR-SYN-017 |
| syn | `AGENT_UPDATE_STATUS_INVALID` | 409 | The reported update status is not a valid next state (PENDING → DOWNLOADING → APPLYING → SUCCEEDED \| ROLLED_BACK, or REFUSED) | FR-SYN-012 |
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
Operations: **461**. Offline: `online-only`, `lan` (also via the edge agent in LAN_ONLY), `device` (also queued on the device in DEVICE_ONLY).

| Method | Path | operationId | Permission | Idem. | Audited | Offline | FRs |
|---|---|---|---|---|---|---|---|
| GET | `/api/v1/audit-entries` | `aud_listAuditEntries` | `audit.log.view` | no | yes |  | FR-AUD-002, FR-AUD-001, FR-AUD-006 |
| GET | `/api/v1/audit-entries/{entryId}` | `aud_getAuditEntry` | `audit.log.view` | no | yes |  | FR-AUD-002 |
| POST | `/api/v1/audit-exports` | `aud_createAuditExport` | `audit.log.export` | yes | yes | online-only | FR-AUD-002 |
| GET | `/api/v1/audit-exports/{exportId}` | `aud_getAuditExport` | `audit.log.export` | no | yes |  | FR-AUD-002 |
| POST | `/api/v1/audit/archive-requests` | `aud_requestArchiveRetrieval` | `audit.log.export` | yes | yes | online-only | FR-AUD-005 |
| GET | `/api/v1/audit/retention-policy` | `aud_getRetentionPolicy` | `audit.log.view` | no | yes |  | FR-AUD-005 |
| POST | `/api/v1/discount-reasons` | `aud_createDiscountReason` | `pricing.discount_reason.manage` | yes | yes | online-only | FR-PRC-008, FR-AUD-003 |
| PATCH | `/api/v1/discount-reasons/{reasonCodeId}` | `aud_updateDiscountReason` | `pricing.discount_reason.manage` | yes | yes | online-only | FR-PRC-008 |
| POST | `/api/v1/discount-reasons/{reasonCodeId}:archive` | `aud_archiveDiscountReason` | `pricing.discount_reason.manage` | yes | yes | online-only | FR-PRC-008 |
| GET | `/api/v1/platform/audit-entries` | `aud_listPlatformAuditEntries` | `platform.ops.view` | no | yes |  | FR-AUD-001, FR-AUD-006, FR-PLT-011 |
| GET | `/api/v1/reason-codes` | `aud_listReasonCodes` | `authenticated` | no | no |  | FR-AUD-003 |
| POST | `/api/v1/reason-codes` | `aud_createReasonCode` | `audit.reason_code.manage` | yes | yes | online-only | FR-AUD-003 |
| PATCH | `/api/v1/reason-codes/{reasonCodeId}` | `aud_updateReasonCode` | `audit.reason_code.manage` | yes | yes | online-only | FR-AUD-003 |
| POST | `/api/v1/reason-codes/{reasonCodeId}:archive` | `aud_archiveReasonCode` | `audit.reason_code.manage` | yes | yes | online-only | FR-AUD-003 |
| GET | `/api/v1/checks` | `bil_listChecks` | `billing.check.view` | no | no |  | FR-BIL-001, FR-BIL-012, FR-PAY-005 |
| POST | `/api/v1/checks` | `bil_generateCheck` | `billing.check.create` | yes | no | device | FR-BIL-001, FR-POS-006 |
| POST | `/api/v1/checks:merge` | `bil_mergeChecks` | `billing.check.merge` | yes | no | lan | FR-BIL-003, FR-BIL-002 |
| GET | `/api/v1/checks/{checkId}` | `bil_getCheck` | `billing.check.view` | no | no |  | FR-BIL-001, FR-BIL-012 |
| POST | `/api/v1/checks/{checkId}:allocateItems` | `bil_allocateItems` | `billing.check.edit` | yes | no | device | FR-BIL-001, FR-BIL-010 |
| POST | `/api/v1/checks/{checkId}:split` | `bil_splitCheck` | `billing.check.split` | yes | no | lan | FR-BIL-002, FR-POS-006 |
| POST | `/api/v1/checks/{checkId}:void` | `bil_voidCheck` | `billing.check.void` | yes | yes | lan | FR-BIL-001, FR-POS-013 |
| POST | `/api/v1/checks/{checkId}:waiveServiceCharge` | `bil_waiveServiceCharge` | `pricing.service_charge.waive` | yes | yes | lan | FR-PRC-005, FR-BIL-001 |
| POST | `/api/v1/checks/{checkId}:writeOff` | `bil_writeOffCheck` | `billing.check.write_off` | yes | yes | online-only | FR-BIL-012, FR-DIN-007, FR-PAY-005, FR-IAM-006 |
| PUT | `/api/v1/checks/{checkId}/buyer` | `bil_setBuyerDetails` | `billing.invoice.edit_buyer` | yes | no | device | FR-BIL-008 |
| POST | `/api/v1/checks/{checkId}/discounts` | `bil_applyCheckDiscount` | `pricing.discount.apply` | yes | yes | device | FR-POS-005, FR-BIL-001, FR-PRC-008 |
| POST | `/api/v1/checks/{checkId}/discounts/{discountId}:remove` | `bil_removeCheckDiscount` | `pricing.discount.apply` | yes | yes | device | FR-POS-005 |
| POST | `/api/v1/checks/{checkId}/pre-bill:print` | `bil_printPreBill` | `billing.prebill.print` | yes | no | lan | FR-BIL-004, FR-BIL-010, FR-POS-007 |
| GET | `/api/v1/checks/{checkId}/split-tender-plan` | `bil_getSplitTenderPlan` | `billing.check.view` | no | no |  | FR-BIL-002, FR-PAY-004 |
| GET | `/api/v1/credit-notes` | `bil_listCreditNotes` | `billing.invoice.view` | no | no |  | FR-BIL-006 |
| GET | `/api/v1/credit-notes/{creditNoteId}` | `bil_getCreditNote` | `billing.invoice.view` | no | no |  | FR-BIL-006 |
| POST | `/api/v1/credit-notes/{creditNoteId}:reprint` | `bil_reprintCreditNote` | `billing.receipt.reprint` | yes | yes | lan | FR-BIL-009 |
| GET | `/api/v1/invoice-number-exceptions` | `bil_listInvoiceNumberExceptions` | `billing.invoice.view` | no | no |  | FR-BIL-005 |
| POST | `/api/v1/invoice-number-exceptions/{exceptionId}:explain` | `bil_explainInvoiceNumberException` | `billing.invoice_number.resolve` | yes | yes | online-only | FR-BIL-005 |
| GET | `/api/v1/invoice-series` | `bil_listInvoiceSeries` | `billing.invoice.view` | no | no |  | FR-BIL-005 |
| POST | `/api/v1/invoice-series/{seriesId}:startSubSeries` | `bil_startInvoiceSubSeries` | `billing.invoice_series.manage` | yes | yes | online-only | FR-BIL-005 |
| GET | `/api/v1/invoices` | `bil_listInvoices` | `billing.invoice.view` | no | no |  | FR-BIL-005, FR-BIL-006 |
| GET | `/api/v1/invoices/{invoiceId}` | `bil_getInvoice` | `billing.invoice.view` | no | no |  | FR-BIL-005, FR-BIL-006, FR-PAY-004 |
| POST | `/api/v1/invoices/{invoiceId}:correctBuyer` | `bil_correctInvoiceBuyer` | `billing.invoice.edit_buyer` | yes | yes | online-only | FR-BIL-008, FR-BIL-006 |
| POST | `/api/v1/invoices/{invoiceId}:reprint` | `bil_reprintInvoice` | `billing.receipt.reprint` | yes | yes | lan | FR-BIL-009, FR-POS-007 |
| GET | `/api/v1/catalog/branches/{branchId}/station-routing` | `cat_getStationRouting` | `kitchen.station.configure` | no | no |  | FR-KIT-001 |
| PUT | `/api/v1/catalog/branches/{branchId}/station-routing` | `cat_setStationRouting` | `kitchen.station.configure` | yes | no | online-only | FR-KIT-001 |
| GET | `/api/v1/catalog/categories` | `cat_listCategories` | `catalog.view` | no | no |  | FR-CAT-002 |
| POST | `/api/v1/catalog/categories` | `cat_createCategory` | `catalog.menu.manage` | yes | no | online-only | FR-CAT-002 |
| GET | `/api/v1/catalog/categories/{categoryId}` | `cat_getCategory` | `catalog.view` | no | no |  | FR-CAT-002 |
| PUT | `/api/v1/catalog/categories/{categoryId}` | `cat_updateCategory` | `catalog.menu.manage` | yes | no | online-only | FR-CAT-002 |
| POST | `/api/v1/catalog/categories/{categoryId}:archive` | `cat_archiveCategory` | `catalog.menu.manage` | yes | no | online-only | FR-CAT-002 |
| GET | `/api/v1/catalog/courses` | `cat_listCourses` | `authenticated` | no | no |  | FR-CAT-016 |
| PUT | `/api/v1/catalog/courses` | `cat_setCourses` | `catalog.menu.manage` | yes | no | online-only | FR-CAT-016 |
| GET | `/api/v1/catalog/menus` | `cat_listMenus` | `catalog.view` | no | no |  | FR-CAT-001, FR-CAT-002 |
| POST | `/api/v1/catalog/menus` | `cat_createMenu` | `catalog.menu.manage` | yes | no | online-only | FR-CAT-001, FR-CAT-002 |
| GET | `/api/v1/catalog/menus/{menuId}` | `cat_getMenu` | `catalog.view` | no | no |  | FR-CAT-001, FR-CAT-002 |
| PUT | `/api/v1/catalog/menus/{menuId}` | `cat_updateMenu` | `catalog.menu.manage` | yes | no | online-only | FR-CAT-001, FR-CAT-002 |
| POST | `/api/v1/catalog/menus/{menuId}:archive` | `cat_archiveMenu` | `catalog.menu.manage` | yes | no | online-only | FR-CAT-001, FR-CAT-002 |
| GET | `/api/v1/catalog/modifier-groups` | `cat_listModifierGroups` | `catalog.view` | no | no |  | FR-CAT-005 |
| POST | `/api/v1/catalog/modifier-groups` | `cat_createModifierGroup` | `catalog.modifier.manage` | yes | no | online-only | FR-CAT-005 |
| GET | `/api/v1/catalog/modifier-groups/{modifierGroupId}` | `cat_getModifierGroup` | `catalog.view` | no | no |  | FR-CAT-005 |
| PUT | `/api/v1/catalog/modifier-groups/{modifierGroupId}` | `cat_updateModifierGroup` | `catalog.modifier.manage` | yes | no | online-only | FR-CAT-005 |
| POST | `/api/v1/catalog/modifier-groups/{modifierGroupId}:archive` | `cat_archiveModifierGroup` | `catalog.modifier.manage` | yes | no | online-only | FR-CAT-005 |
| POST | `/api/v1/catalog/modifier-groups/{modifierGroupId}/modifiers` | `cat_createModifier` | `catalog.modifier.manage` | yes | no | online-only | FR-CAT-005 |
| PUT | `/api/v1/catalog/modifier-groups/{modifierGroupId}/modifiers/{modifierId}` | `cat_updateModifier` | `catalog.modifier.manage` | yes | no | online-only | FR-CAT-005 |
| POST | `/api/v1/catalog/modifier-groups/{modifierGroupId}/modifiers/{modifierId}:archive` | `cat_archiveModifier` | `catalog.modifier.manage` | yes | no | online-only | FR-CAT-005 |
| GET | `/api/v1/catalog/products` | `cat_listProducts` | `catalog.view` | no | no |  | FR-CAT-003, FR-CAT-008, FR-CAT-009, FR-CAT-016, FR-KIT-001, FR-PRC-006 |
| POST | `/api/v1/catalog/products` | `cat_createProduct` | `catalog.product.manage` | yes | no | online-only | FR-CAT-003, FR-CAT-008, FR-CAT-009, FR-CAT-016, FR-KIT-001, FR-PRC-006 |
| GET | `/api/v1/catalog/products/{productId}` | `cat_getProduct` | `catalog.view` | no | no |  | FR-CAT-003, FR-CAT-008, FR-CAT-009, FR-CAT-016, FR-KIT-001, FR-PRC-006 |
| PUT | `/api/v1/catalog/products/{productId}` | `cat_updateProduct` | `catalog.product.manage` | yes | no | online-only | FR-CAT-003, FR-CAT-008, FR-CAT-009, FR-CAT-016, FR-KIT-001, FR-PRC-006 |
| POST | `/api/v1/catalog/products/{productId}:archive` | `cat_archiveProduct` | `catalog.product.manage` | yes | no | online-only | FR-CAT-003, FR-CAT-008, FR-CAT-009, FR-CAT-016, FR-KIT-001, FR-PRC-006 |
| POST | `/api/v1/catalog/products/{productId}/images` | `cat_uploadProductImage` | `catalog.product.manage` | yes | no | online-only | FR-CAT-003 |
| POST | `/api/v1/catalog/products/{productId}/variants` | `cat_createVariant` | `catalog.product.manage` | yes | no | online-only | FR-CAT-004 |
| PUT | `/api/v1/catalog/products/{productId}/variants/{variantId}` | `cat_updateVariant` | `catalog.product.manage` | yes | no | online-only | FR-CAT-004 |
| POST | `/api/v1/catalog/products/{productId}/variants/{variantId}:archive` | `cat_archiveVariant` | `catalog.product.manage` | yes | no | online-only | FR-CAT-004 |
| GET | `/api/v1/catalog/publications` | `cat_listPublications` | `catalog.view` | no | no |  | FR-CAT-012 |
| POST | `/api/v1/catalog/publications` | `cat_publishCatalog` | `catalog.publish` | yes | yes | online-only | FR-CAT-012, FR-CAT-003, FR-CAT-009, FR-PRC-001, FR-PRC-012 |
| POST | `/api/v1/catalog/publications:validate` | `cat_validateCatalog` | `catalog.view` | yes | no | online-only | FR-CAT-012, FR-CAT-003, FR-PRC-001 |
| GET | `/api/v1/catalog/publications/{publicationId}` | `cat_getPublication` | `catalog.view` | no | no |  | FR-CAT-012 |
| POST | `/api/v1/catalog/publications/{publicationId}:cancel` | `cat_cancelPublication` | `catalog.publish` | yes | yes | online-only | FR-CAT-012 |
| GET | `/api/v1/catalog/sold-out` | `cat_listSoldOut` | `authenticated` | no | no |  | FR-CAT-010, FR-POS-011 |
| POST | `/api/v1/catalog/sold-out:set` | `cat_setSoldOut` | `catalog.availability.toggle_sold_out` | yes | no | lan | FR-CAT-010, FR-POS-011 |
| GET | `/api/v1/catalog/tags` | `cat_listTags` | `catalog.view` | no | no |  | FR-CAT-008 |
| POST | `/api/v1/catalog/tags` | `cat_createTag` | `catalog.product.manage` | yes | no | online-only | FR-CAT-008 |
| PUT | `/api/v1/catalog/tags/{tagId}` | `cat_updateTag` | `catalog.product.manage` | yes | no | online-only | FR-CAT-008 |
| POST | `/api/v1/catalog/tags/{tagId}:archive` | `cat_archiveTag` | `catalog.product.manage` | yes | no | online-only | FR-CAT-008 |
| GET | `/api/v1/catalog/versions` | `cat_listVersions` | `catalog.view` | no | no |  | FR-CAT-012 |
| GET | `/api/v1/catalog/versions/{versionId}` | `cat_getVersion` | `catalog.view` | no | no |  | FR-CAT-012 |
| POST | `/api/v1/catalog/versions/{versionId}:rollback` | `cat_rollbackCatalog` | `catalog.publish` | yes | yes | online-only | FR-CAT-012 |
| GET | `/api/v1/devices/catalog` | `cat_getDeviceCatalog` | `device` | no | no |  | FR-CAT-012, FR-CAT-010, FR-CAT-001, FR-CAT-009, FR-KIT-001, FR-POS-001 |
| GET | `/api/v1/guest/menu` | `cat_getGuestMenu` | `public` | no | no |  | FR-CAT-001, FR-CAT-002, FR-CAT-008, FR-CAT-009, FR-CAT-010, FR-PRC-003, FR-QR-002, FR-QR-003, FR-QR-007, FR-QR-014, FR-QR-016 |
| GET | `/api/v1/branches/{branchId}/enablement` | `cfg_getBranchEnablement` | `config.setting.view` | no | no |  | FR-CFG-004, FR-CFG-005, FR-CFG-014 |
| PUT | `/api/v1/branches/{branchId}/enablement/{featureKey}` | `cfg_setEnablement` | `config.module.enable` | yes | yes | online-only | FR-CFG-004, FR-CFG-005, FR-CFG-006, FR-CFG-014 |
| GET | `/api/v1/branches/{branchId}/go-live-checklist` | `cfg_getGoLiveChecklist` | `config.branch.go_live` | no | no |  | FR-PLT-016, FR-CFG-006 |
| PUT | `/api/v1/branches/{branchId}/settings/{settingKey}` | `cfg_setBranchSetting` | `config.settings.edit_branch` | yes | yes | online-only | FR-CFG-001, FR-CFG-002, FR-CFG-007, FR-CFG-008 |
| GET | `/api/v1/config/business-templates` | `cfg_listBusinessTemplates` | `authenticated` | no | no |  | FR-CFG-010, FR-PLT-012 |
| POST | `/api/v1/config/dependency-checks` | `cfg_checkDependencies` | `config.setting.view` | yes | no | online-only | FR-CFG-006 |
| GET | `/api/v1/config/drains` | `cfg_listDrainOperations` | `config.module.enable` | no | yes |  | FR-CFG-014 |
| POST | `/api/v1/config/drains/{drainId}:cancel` | `cfg_cancelDrain` | `config.module.enable` | yes | yes | online-only | FR-CFG-014 |
| POST | `/api/v1/config/drains/{drainId}:confirm` | `cfg_confirmDrain` | `config.module.enable` | yes | yes | online-only | FR-CFG-014 |
| GET | `/api/v1/config/effective` | `cfg_getEffectiveConfig` | `config.setting.view` | no | no |  | FR-CFG-003, FR-CFG-001, FR-CFG-013 |
| GET | `/api/v1/config/revisions` | `cfg_listSettingRevisions` | `config.setting.view` | no | no |  | FR-CFG-007, FR-CFG-003 |
| GET | `/api/v1/config/setting-definitions` | `cfg_listSettingDefinitions` | `config.setting.view` | no | no |  | FR-CFG-001, FR-CFG-002, FR-CFG-008, FR-CFG-013 |
| POST | `/api/v1/config/settings/{settingKey}:lock` | `cfg_lockSetting` | `config.setting.lock` | yes | yes | online-only | FR-CFG-002 |
| POST | `/api/v1/config/settings/{settingKey}:rollback` | `cfg_rollbackSetting` | `config.settings.edit_tenant` | yes | yes | online-only | FR-CFG-007 |
| POST | `/api/v1/config/settings/{settingKey}:unlock` | `cfg_unlockSetting` | `config.setting.lock` | yes | yes | online-only | FR-CFG-002 |
| POST | `/api/v1/config/template-applications` | `cfg_applyBusinessTemplate` | `config.settings.edit_tenant` | yes | yes | online-only | FR-CFG-010, FR-PLT-012 |
| PUT | `/api/v1/config/tenant-settings/{settingKey}` | `cfg_setTenantSetting` | `config.settings.edit_tenant` | yes | yes | online-only | FR-CFG-001, FR-CFG-002, FR-CFG-007, FR-CFG-008, FR-CFG-013 |
| GET | `/api/v1/config/version` | `cfg_getConfigVersion` | `authenticated` | no | no |  | FR-CFG-007 |
| GET | `/api/v1/devices/config` | `cfg_getDeviceConfig` | `device` | no | no |  | FR-CFG-001, FR-CFG-009, FR-CFG-013 |
| GET | `/api/v1/document-templates` | `cfg_listDocumentTemplates` | `authenticated` | no | no |  | FR-CFG-009 |
| POST | `/api/v1/document-templates` | `cfg_createDocumentTemplate` | `config.template.manage` | yes | yes | online-only | FR-CFG-009 |
| POST | `/api/v1/document-templates:preview` | `cfg_previewDocumentTemplate` | `config.template.manage` | no | no |  | FR-CFG-009, FR-BIL-005 |
| PATCH | `/api/v1/document-templates/{templateId}` | `cfg_updateDocumentTemplate` | `config.template.manage` | yes | yes | online-only | FR-CFG-009 |
| POST | `/api/v1/document-templates/{templateId}:archive` | `cfg_archiveDocumentTemplate` | `config.template.manage` | yes | yes | online-only | FR-CFG-009 |
| PUT | `/api/v1/platform/settings/{settingKey}` | `cfg_setPlatformSetting` | `platform.plan.manage` | yes | yes | online-only | FR-CFG-001, FR-CFG-002, FR-AUD-005 |
| GET | `/api/v1/health` | `core_getHealth` | `public` | no | no |  | FR-PLT-010 |
| GET | `/api/v1/business-days` | `csh_listBusinessDays` | `authenticated` | no | no |  | FR-CSH-008 |
| POST | `/api/v1/business-days` | `csh_openBusinessDay` | `cash.business_day.open` | yes | yes | lan | FR-CSH-008, FR-CSH-002 |
| GET | `/api/v1/business-days/{businessDayId}` | `csh_getBusinessDay` | `authenticated` | no | no |  | FR-CSH-008 |
| POST | `/api/v1/business-days/{businessDayId}:cancelClose` | `csh_cancelBusinessDayClose` | `cash.business_day.close` | yes | yes | online-only | FR-CSH-008 |
| POST | `/api/v1/business-days/{businessDayId}:close` | `csh_closeBusinessDay` | `cash.business_day.close` | yes | yes | online-only | FR-CSH-008 |
| POST | `/api/v1/business-days/{businessDayId}:startClose` | `csh_startBusinessDayClose` | `cash.business_day.close` | yes | yes | online-only | FR-CSH-008 |
| POST | `/api/v1/business-days/{businessDayId}/carry-overs` | `csh_carryOverOrder` | `cash.business_day.close` | yes | yes | online-only | FR-CSH-008 |
| GET | `/api/v1/business-days/{businessDayId}/close-readiness` | `csh_getBusinessDayCloseReadiness` | `cash.business_day.close` | no | yes |  | FR-CSH-008 |
| GET | `/api/v1/business-days/{businessDayId}/summary` | `csh_getBusinessDaySummary` | `cash.report.z` | no | no |  | FR-CSH-008, FR-CSH-007 |
| GET | `/api/v1/registers` | `csh_listRegisters` | `cash.register.manage` | no | no |  | FR-CSH-001 |
| POST | `/api/v1/registers` | `csh_createRegister` | `cash.register.manage` | yes | yes | online-only | FR-CSH-001 |
| GET | `/api/v1/registers/{registerId}` | `csh_getRegister` | `cash.register.manage` | no | no |  | FR-CSH-001 |
| PATCH | `/api/v1/registers/{registerId}` | `csh_updateRegister` | `cash.register.manage` | yes | yes | online-only | FR-CSH-001, FR-BIL-005 |
| POST | `/api/v1/registers/{registerId}:archive` | `csh_archiveRegister` | `cash.register.manage` | yes | yes | online-only | FR-CSH-001 |
| POST | `/api/v1/registers/{registerId}:bind` | `csh_bindRegister` | `cash.register.manage` | yes | yes | online-only | FR-CSH-001 |
| POST | `/api/v1/registers/{registerId}:unbind` | `csh_unbindRegister` | `cash.register.manage` | yes | yes | online-only | FR-CSH-001 |
| GET | `/api/v1/shifts` | `csh_listShifts` | `cash.report.x` | no | no |  | FR-CSH-002, FR-POS-012 |
| POST | `/api/v1/shifts` | `csh_openShift` | `cash.shift.open` | yes | no | device | FR-CSH-002, FR-POS-012 |
| GET | `/api/v1/shifts/{shiftId}` | `csh_getShift` | `cash.report.x` | no | no |  | FR-CSH-005, FR-POS-012 |
| POST | `/api/v1/shifts/{shiftId}:approveVariance` | `csh_approveShiftVariance` | `cash.shift.approve_variance` | yes | yes | lan | FR-CSH-005 |
| POST | `/api/v1/shifts/{shiftId}:cancelClose` | `csh_cancelShiftClose` | `cash.shift.close` | yes | no | lan | FR-CSH-005 |
| POST | `/api/v1/shifts/{shiftId}:close` | `csh_closeShift` | `cash.shift.close` | yes | no | lan | FR-CSH-005, FR-CSH-006, FR-CSH-007, FR-POS-012, FR-IAM-006 |
| POST | `/api/v1/shifts/{shiftId}:startClose` | `csh_startShiftClose` | `cash.shift.close` | yes | no | lan | FR-CSH-005 |
| GET | `/api/v1/shifts/{shiftId}/cash-movements` | `csh_listCashMovements` | `cash.report.x` | no | no |  | FR-CSH-003, FR-CSH-005 |
| POST | `/api/v1/shifts/{shiftId}/cash-movements:correct` | `csh_correctCashMovement` | `cash.movement.correct` | yes | yes | lan | FR-CSH-003 |
| POST | `/api/v1/shifts/{shiftId}/cash-movements:noSale` | `csh_openDrawerNoSale` | `cash.drawer.no_sale` | yes | yes | device | FR-CSH-004, FR-POS-012 |
| POST | `/api/v1/shifts/{shiftId}/cash-movements:paidIn` | `csh_recordPaidIn` | `cash.movement.paid_in` | yes | yes | device | FR-CSH-003, FR-POS-012 |
| POST | `/api/v1/shifts/{shiftId}/cash-movements:paidOut` | `csh_recordPaidOut` | `cash.movement.paid_out` | yes | yes | device | FR-CSH-003, FR-POS-012 |
| GET | `/api/v1/shifts/{shiftId}/close-readiness` | `csh_getShiftCloseReadiness` | `cash.shift.close` | no | no |  | FR-CSH-006, FR-CSH-005 |
| GET | `/api/v1/shifts/{shiftId}/x-report` | `csh_getXReport` | `cash.report.x` | no | no |  | FR-CSH-007, FR-POS-012 |
| GET | `/api/v1/shifts/{shiftId}/z-report` | `csh_getZReport` | `cash.report.z` | no | no |  | FR-CSH-007 |
| POST | `/api/v1/shifts/{shiftId}/z-report:reprint` | `csh_reprintZReport` | `cash.report.z` | yes | yes | lan | FR-CSH-007 |
| GET | `/api/v1/customers` | `cus_searchCustomers` | `customers.profile.view` | no | no |  | FR-CUS-001, FR-POS-008 |
| POST | `/api/v1/customers` | `cus_createCustomer` | `customers.profile.edit` | yes | yes | online-only | FR-CUS-001, FR-POS-008, FR-CUS-008 |
| GET | `/api/v1/customers/{customerId}` | `cus_getCustomer` | `customers.profile.view` | no | no |  | FR-CUS-001 |
| PATCH | `/api/v1/customers/{customerId}` | `cus_updateCustomer` | `customers.profile.edit` | yes | yes | online-only | FR-CUS-001 |
| GET | `/api/v1/customers/{customerId}/consents` | `cus_listConsents` | `customers.profile.view` | no | no |  | FR-CUS-008 |
| POST | `/api/v1/customers/{customerId}/consents` | `cus_recordConsent` | `customers.profile.edit` | yes | yes | online-only | FR-CUS-008 |
| GET | `/api/v1/customers/{customerId}/orders` | `cus_listCustomerOrders` | `customers.profile.view_history` | no | no |  | FR-CUS-002 |
| GET | `/api/v1/data-subject-requests` | `cus_listDataSubjectRequests` | `customers.data_request.manage` | no | yes |  | FR-CUS-008 |
| POST | `/api/v1/data-subject-requests:erasure` | `cus_createErasureRequest` | `customers.data_request.manage` | yes | yes | online-only | FR-CUS-008 |
| POST | `/api/v1/data-subject-requests:export` | `cus_createExportRequest` | `customers.data_request.manage` | yes | yes | online-only | FR-CUS-008 |
| GET | `/api/v1/data-subject-requests/{requestId}` | `cus_getDataSubjectRequest` | `customers.data_request.manage` | no | yes |  | FR-CUS-008 |
| POST | `/api/v1/data-subject-requests/{requestId}:executeErasure` | `cus_executeErasure` | `customers.data.erase` | yes | yes | online-only | FR-CUS-008 |
| POST | `/api/v1/data-subject-requests/{requestId}:executeExport` | `cus_executeExport` | `customers.data.export` | yes | yes | online-only | FR-CUS-008 |
| POST | `/api/v1/data-subject-requests/{requestId}:reject` | `cus_rejectDataSubjectRequest` | `customers.data_request.manage` | yes | yes | online-only | FR-CUS-008 |
| POST | `/api/v1/data-subject-requests/{requestId}:verify` | `cus_verifyDataSubjectRequest` | `customers.data_request.manage` | yes | yes | online-only | FR-CUS-008 |
| POST | `/api/v1/approvals` | `iam_createApproval` | `authenticated` | yes | yes | device | FR-IAM-006, FR-AUD-003 |
| POST | `/api/v1/auth/invitations:accept` | `iam_acceptInvitation` | `public` | yes | yes | online-only | FR-IAM-001, FR-IAM-013 |
| POST | `/api/v1/auth/login` | `iam_login` | `public` | yes | yes | online-only | FR-IAM-001, FR-IAM-007, FR-IAM-009 |
| POST | `/api/v1/auth/logout` | `iam_logout` | `authenticated` | yes | yes | online-only | FR-IAM-008 |
| POST | `/api/v1/auth/mfa:verify` | `iam_verifyLoginMfa` | `public` | yes | yes | online-only | FR-IAM-009, FR-IAM-007 |
| POST | `/api/v1/auth/mfa/recovery-codes:regenerate` | `iam_regenerateMfaRecoveryCodes` | `authenticated` | yes | yes | online-only | FR-IAM-009 |
| POST | `/api/v1/auth/mfa/totp:confirm` | `iam_confirmMfaEnrolment` | `authenticated` | yes | yes | online-only | FR-IAM-009 |
| POST | `/api/v1/auth/mfa/totp:start` | `iam_startMfaEnrolment` | `authenticated` | yes | yes | online-only | FR-IAM-009 |
| POST | `/api/v1/auth/password-resets` | `iam_requestPasswordReset` | `public` | yes | yes | online-only | FR-IAM-007 |
| POST | `/api/v1/auth/password-resets:complete` | `iam_completePasswordReset` | `public` | yes | yes | online-only | FR-IAM-007 |
| POST | `/api/v1/auth/password:change` | `iam_changePassword` | `authenticated` | yes | yes | online-only | FR-IAM-007 |
| PUT | `/api/v1/auth/pin` | `iam_setOwnPin` | `authenticated` | yes | yes | online-only | FR-IAM-002, FR-IAM-006 |
| GET | `/api/v1/auth/session` | `iam_getSession` | `authenticated` | no | no |  | FR-IAM-005, FR-IAM-004, FR-IAM-008 |
| GET | `/api/v1/auth/sessions` | `iam_listMySessions` | `authenticated` | no | no |  | FR-IAM-008 |
| POST | `/api/v1/auth/sessions:revokeAll` | `iam_signOutEverywhere` | `authenticated` | yes | yes | online-only | FR-IAM-008 |
| GET | `/api/v1/devices/staff` | `iam_listDeviceStaff` | `device` | no | no |  | FR-IAM-002, FR-IAM-004 |
| POST | `/api/v1/devices/user-sessions` | `iam_startDeviceUserSession` | `device` | yes | yes | device | FR-IAM-002, FR-IAM-004, FR-POS-015 |
| POST | `/api/v1/devices/user-sessions/{sessionId}:end` | `iam_endDeviceUserSession` | `device` | yes | no | device | FR-IAM-002, FR-IAM-008, FR-POS-015 |
| GET | `/api/v1/permissions` | `iam_listPermissions` | `authenticated` | no | no |  | FR-IAM-003, FR-IAM-005 |
| POST | `/api/v1/role-assignments/{assignmentId}:revoke` | `iam_revokeRoleAssignment` | `iam.role.assign` | yes | yes | online-only | FR-IAM-004 |
| PUT | `/api/v1/role-assignments/{assignmentId}/branches` | `iam_setAssignmentBranches` | `iam.role.assign` | yes | yes | online-only | FR-IAM-004 |
| GET | `/api/v1/role-templates` | `iam_listRoleTemplates` | `authenticated` | no | no |  | FR-IAM-003 |
| GET | `/api/v1/roles` | `iam_listRoles` | `authenticated` | no | no |  | FR-IAM-003 |
| POST | `/api/v1/roles` | `iam_createRole` | `iam.role.manage` | yes | yes | online-only | FR-IAM-003 |
| GET | `/api/v1/roles/{roleId}` | `iam_getRole` | `authenticated` | no | no |  | FR-IAM-003 |
| PATCH | `/api/v1/roles/{roleId}` | `iam_updateRole` | `iam.role.manage` | yes | yes | online-only | FR-IAM-003 |
| POST | `/api/v1/roles/{roleId}:archive` | `iam_archiveRole` | `iam.role.manage` | yes | yes | online-only | FR-IAM-003 |
| PUT | `/api/v1/roles/{roleId}/permissions` | `iam_setRolePermissions` | `iam.role.manage` | yes | yes | online-only | FR-IAM-003, FR-IAM-005 |
| GET | `/api/v1/users` | `iam_listUsers` | `iam.user.manage` | no | yes |  | FR-IAM-013 |
| POST | `/api/v1/users` | `iam_createUser` | `iam.user.manage` | yes | yes | online-only | FR-IAM-013, FR-IAM-004, FR-PLT-006 |
| GET | `/api/v1/users/{userId}` | `iam_getUser` | `iam.user.manage` | no | yes |  | FR-IAM-013 |
| PATCH | `/api/v1/users/{userId}` | `iam_updateUser` | `iam.user.manage` | yes | yes | online-only | FR-IAM-013 |
| POST | `/api/v1/users/{userId}:deactivate` | `iam_deactivateUser` | `iam.user.manage` | yes | yes | online-only | FR-IAM-013, FR-IAM-008 |
| POST | `/api/v1/users/{userId}:reactivate` | `iam_reactivateUser` | `iam.user.manage` | yes | yes | online-only | FR-IAM-013 |
| PUT | `/api/v1/users/{userId}/branches` | `iam_setUserBranches` | `iam.user.manage` | yes | yes | online-only | FR-IAM-013 |
| POST | `/api/v1/users/{userId}/invitations` | `iam_sendInvitation` | `iam.user.manage` | yes | yes | online-only | FR-IAM-013, FR-IAM-001 |
| POST | `/api/v1/users/{userId}/mfa:reset` | `iam_resetUserMfa` | `iam.user.reset_mfa` | yes | yes | online-only | FR-IAM-009 |
| POST | `/api/v1/users/{userId}/pin:reset` | `iam_resetPin` | `iam.user.reset_pin` | yes | yes | online-only | FR-IAM-002, FR-IAM-013, FR-IAM-006 |
| GET | `/api/v1/users/{userId}/role-assignments` | `iam_listRoleAssignments` | `iam.role.assign` | no | yes |  | FR-IAM-004 |
| POST | `/api/v1/users/{userId}/role-assignments` | `iam_assignRole` | `iam.role.assign` | yes | yes | online-only | FR-IAM-004 |
| GET | `/api/v1/users/{userId}/sessions` | `iam_listUserSessions` | `iam.session.revoke` | no | yes |  | FR-IAM-008 |
| POST | `/api/v1/users/{userId}/sessions:revokeAll` | `iam_revokeUserSessions` | `iam.session.revoke` | yes | yes | online-only | FR-IAM-008 |
| POST | `/api/v1/printers/{printerId}:testDrawerKick` | `intg_testDrawerKick` | `devices.printer.test` | yes | yes | lan | FR-INT-002 |
| POST | `/api/v1/printers/{printerId}:testPrint` | `intg_testPrint` | `devices.printer.test` | yes | yes | lan | FR-INT-001, FR-CFG-009, FR-ORG-010 |
| GET | `/api/v1/devices/kds-config` | `kit_getKdsConfig` | `device` | no | no |  | FR-KIT-010, FR-KIT-002, FR-KIT-004, FR-KIT-006, FR-KIT-007, FR-KIT-015 |
| GET | `/api/v1/devices/print-jobs` | `kit_pullPrintJobs` | `device` | no | no |  | FR-KIT-006, FR-KIT-005 |
| POST | `/api/v1/devices/print-jobs/{printJobId}:report` | `kit_reportPrintJob` | `device` | yes | no | device | FR-KIT-006 |
| GET | `/api/v1/kitchen/expo` | `kit_getExpoView` | `kitchen.ticket.view` | no | no |  | FR-KIT-009, FR-KIT-001, FR-KIT-010, FR-TKW-001 |
| GET | `/api/v1/kitchen/print-jobs` | `kit_listPrintJobs` | `kitchen.ticket.view` | no | no |  | FR-KIT-006 |
| POST | `/api/v1/kitchen/print-jobs/{printJobId}:cancel` | `kit_cancelPrintJob` | `kitchen.print_queue.manage` | yes | yes | lan | FR-KIT-006 |
| POST | `/api/v1/kitchen/print-jobs/{printJobId}:retry` | `kit_retryPrintJob` | `kitchen.print_queue.manage` | yes | yes | lan | FR-KIT-006 |
| GET | `/api/v1/kitchen/tickets` | `kit_listTickets` | `kitchen.ticket.view` | no | no |  | FR-KIT-001, FR-KIT-002, FR-KIT-007, FR-KIT-010, FR-KIT-015 |
| GET | `/api/v1/kitchen/tickets/{ticketId}` | `kit_getTicket` | `kitchen.ticket.view` | no | no |  | FR-KIT-002 |
| POST | `/api/v1/kitchen/tickets/{ticketId}:acknowledge-changes` | `kit_acknowledgeChanges` | `kitchen.ticket.bump` | yes | no | lan | FR-KIT-005, FR-KIT-015 |
| POST | `/api/v1/kitchen/tickets/{ticketId}:bump` | `kit_bumpTicket` | `kitchen.ticket.bump` | yes | no | device | FR-KIT-003, FR-KIT-005, FR-KIT-015 |
| POST | `/api/v1/kitchen/tickets/{ticketId}:recall` | `kit_recallTicket` | `kitchen.ticket.recall` | yes | no | lan | FR-KIT-004, FR-KIT-015 |
| POST | `/api/v1/kitchen/tickets/{ticketId}:reprint` | `kit_reprintTicket` | `kitchen.ticket.reprint` | yes | yes | lan | FR-KIT-006 |
| POST | `/api/v1/kitchen/tickets/{ticketId}/items/{ticketItemId}:bump` | `kit_bumpTicketItem` | `kitchen.ticket.bump` | yes | no | device | FR-KIT-003, FR-KIT-012, FR-KIT-015 |
| GET | `/api/v1/pickups` | `kit_listPickups` | `fulfillment.pickup.view` | no | no |  | FR-TKW-001, FR-TKW-002, FR-TKW-003, FR-TKW-006 |
| GET | `/api/v1/pickups/{pickupId}` | `kit_getPickup` | `fulfillment.pickup.view` | no | no |  | FR-TKW-002, FR-TKW-004, FR-TKW-006 |
| POST | `/api/v1/pickups/{pickupId}:collect` | `kit_collectPickup` | `fulfillment.pickup.collect` | yes | no | lan | FR-TKW-006, FR-TKW-008, FR-TKW-001, FR-KIT-015 |
| POST | `/api/v1/pickups/{pickupId}:hand-over-early` | `kit_handOverEarly` | `fulfillment.pickup.early_handover` | yes | yes | lan | FR-TKW-006 |
| GET | `/api/v1/notification-types` | `ntf_listNotificationTypes` | `authenticated` | no | no |  | FR-NTF-001 |
| GET | `/api/v1/notifications` | `ntf_listMyNotifications` | `authenticated` | no | no |  | FR-NTF-001 |
| POST | `/api/v1/notifications/{notificationId}:acknowledge` | `ntf_acknowledgeNotification` | `authenticated` | yes | no | lan | FR-NTF-001 |
| POST | `/api/v1/notifications/{notificationId}:dismiss` | `ntf_dismissNotification` | `authenticated` | yes | no | lan | FR-NTF-001 |
| GET | `/api/v1/dining-sessions` | `ord_listSessions` | `ordering.order.view` | no | no |  | FR-DIN-003, FR-WTR-001 |
| POST | `/api/v1/dining-sessions` | `ord_openSession` | `dining.session.open_close` | yes | no | device | FR-DIN-002, FR-DIN-005, FR-WTR-002, FR-POS-004 |
| GET | `/api/v1/dining-sessions/{sessionId}` | `ord_getSession` | `ordering.order.view` | no | no |  | FR-DIN-003, FR-QR-006 |
| PATCH | `/api/v1/dining-sessions/{sessionId}` | `ord_updateSession` | `dining.session.open_close` | yes | no | device | FR-DIN-002, FR-ORD-012, FR-QR-005 |
| POST | `/api/v1/dining-sessions/{sessionId}:cancel` | `ord_cancelSession` | `dining.session.cancel` | yes | no | lan | FR-DIN-007 |
| POST | `/api/v1/dining-sessions/{sessionId}:close` | `ord_closeSession` | `dining.session.open_close` | yes | no | lan | FR-DIN-007, FR-QR-005 |
| POST | `/api/v1/dining-sessions/{sessionId}:combine-tables` | `ord_combineTables` | `dining.session.transfer_combine` | yes | no | lan | FR-DIN-005, FR-WTR-008 |
| POST | `/api/v1/dining-sessions/{sessionId}:reassign-waiter` | `ord_reassignSessionWaiter` | `dining.session.reassign_waiter` | yes | no | lan | FR-DIN-006 |
| POST | `/api/v1/dining-sessions/{sessionId}:release-table` | `ord_releaseTable` | `dining.session.transfer_combine` | yes | no | lan | FR-DIN-005 |
| POST | `/api/v1/dining-sessions/{sessionId}:request-bill` | `ord_requestBill` | `dining.session.request_bill` | yes | no | lan | FR-WTR-009, FR-DIN-001 |
| POST | `/api/v1/dining-sessions/{sessionId}:revoke-guest-access` | `ord_revokeGuestAccess` | `dining.session.open_close` | yes | yes | online-only | FR-QR-005 |
| POST | `/api/v1/dining-sessions/{sessionId}:transfer` | `ord_transferSession` | `dining.session.transfer_combine` | yes | no | lan | FR-DIN-004, FR-WTR-008, FR-ORD-019 |
| GET | `/api/v1/floor` | `ord_getFloor` | `dining.floor.view` | no | no |  | FR-DIN-001, FR-POS-004, FR-WTR-001 |
| POST | `/api/v1/floor/zones/{zoneId}:reassign-waiter` | `ord_reassignSectionWaiter` | `dining.session.reassign_waiter` | yes | no | lan | FR-DIN-006 |
| GET | `/api/v1/guest/bill` | `ord_getGuestBill` | `guest-session` | no | no |  | FR-QR-011 |
| POST | `/api/v1/guest/orders` | `ord_submitGuestOrder` | `guest-session` | yes | no | online-only | FR-QR-004, FR-QR-007, FR-QR-008, FR-QR-014, FR-ORD-001, FR-ORD-002, FR-ORD-003, FR-ORD-005 |
| POST | `/api/v1/guest/service-requests` | `ord_raiseGuestServiceRequest` | `guest-session` | yes | no | online-only | FR-QR-010, FR-DIN-008, FR-QR-014, FR-QR-004 |
| POST | `/api/v1/guest/service-requests/{requestId}:cancel` | `ord_cancelGuestServiceRequest` | `guest-session` | yes | no | online-only | FR-DIN-009, FR-QR-010 |
| GET | `/api/v1/guest/session` | `ord_getGuestSession` | `guest-session` | no | no |  | FR-QR-005, FR-QR-006, FR-QR-009, FR-QR-010 |
| POST | `/api/v1/guest/session:request-bill` | `ord_requestGuestBill` | `guest-session` | yes | no | online-only | FR-QR-011 |
| POST | `/api/v1/guest/session:verify-pin` | `ord_verifyGuestPin` | `guest-session` | yes | no | online-only | FR-QR-005, FR-QR-014 |
| POST | `/api/v1/guest/sessions` | `ord_startGuestSession` | `public` | yes | no | online-only | FR-QR-002, FR-QR-004, FR-QR-005, FR-QR-014, FR-IAM-011 |
| GET | `/api/v1/orders` | `ord_listOrders` | `ordering.order.view` | no | no |  | FR-ORD-020, FR-POS-003 |
| POST | `/api/v1/orders` | `ord_submitOrder` | `ordering.order.create` | yes | no | device | FR-ORD-001, FR-ORD-002, FR-ORD-003, FR-ORD-005, FR-ORD-006, FR-ORD-011, FR-ORD-012, FR-ORD-016, FR-ORD-017, FR-ORD-021, FR-ORD-024, FR-DIN-003, FR-POS-002, FR-POS-004, FR-POS-010, FR-WTR-003, FR-WTR-011 |
| POST | `/api/v1/orders:draft` | `ord_saveDraft` | `ordering.order.create` | yes | no | device | FR-POS-003, FR-ORD-001 |
| GET | `/api/v1/orders/{orderId}` | `ord_getOrder` | `ordering.order.view` | no | no |  | FR-ORD-004, FR-ORD-021, FR-ORD-022, FR-ORD-023 |
| PATCH | `/api/v1/orders/{orderId}` | `ord_updateOrder` | `ordering.order.edit_unsent` | yes | no | device | FR-ORD-011, FR-ORD-019 |
| POST | `/api/v1/orders/{orderId}:accept` | `ord_acceptOrder` | `ordering.order.accept` | yes | no | online-only | FR-ORD-005, FR-QR-008, FR-WTR-006 |
| POST | `/api/v1/orders/{orderId}:attach-customer` | `ord_attachCustomer` | `ordering.order.create` | yes | no | device | FR-POS-008, FR-ORD-024, FR-IAM-011 |
| POST | `/api/v1/orders/{orderId}:cancel` | `ord_cancelOrder` | `ordering.order.cancel` | yes | yes | device | FR-ORD-010, FR-ORD-004 |
| POST | `/api/v1/orders/{orderId}:fire` | `ord_fireItems` | `ordering.order.fire` | yes | no | device | FR-ORD-007, FR-WTR-004, FR-WTR-011 |
| POST | `/api/v1/orders/{orderId}:hold` | `ord_holdItems` | `ordering.order.fire` | yes | no | device | FR-ORD-007, FR-WTR-004 |
| POST | `/api/v1/orders/{orderId}:merge` | `ord_mergeOrders` | `ordering.order.merge_split` | yes | no | lan | FR-ORD-014 |
| POST | `/api/v1/orders/{orderId}:reject` | `ord_rejectOrder` | `ordering.order.accept` | yes | no | online-only | FR-ORD-005, FR-WTR-006, FR-QR-008 |
| POST | `/api/v1/orders/{orderId}:serve-items` | `ord_serveItems` | `kitchen.item.mark_served` | yes | no | lan | FR-WTR-007, FR-ORD-022 |
| POST | `/api/v1/orders/{orderId}:split` | `ord_splitOrder` | `ordering.order.merge_split` | yes | no | lan | FR-ORD-014 |
| POST | `/api/v1/orders/{orderId}:submit` | `ord_submitDraft` | `ordering.order.create` | yes | no | device | FR-POS-003, FR-ORD-001, FR-ORD-002 |
| POST | `/api/v1/orders/{orderId}/items` | `ord_addItems` | `ordering.order.create` | yes | no | device | FR-ORD-006, FR-ORD-003, FR-ORD-019 |
| POST | `/api/v1/orders/{orderId}/items:transfer` | `ord_transferItems` | `ordering.order.transfer` | yes | yes | lan | FR-ORD-013, FR-ORD-021, FR-WTR-008 |
| PATCH | `/api/v1/orders/{orderId}/items/{itemId}` | `ord_updateItem` | `ordering.order.edit_unsent` | yes | no | device | FR-ORD-008, FR-ORD-011, FR-ORD-012, FR-ORD-019, FR-WTR-003 |
| POST | `/api/v1/orders/{orderId}/items/{itemId}:comp` | `ord_compItem` | `ordering.item.remake_comp` | yes | yes | lan | FR-ORD-026 |
| POST | `/api/v1/orders/{orderId}/items/{itemId}:remake` | `ord_remakeItem` | `ordering.item.remake_comp` | yes | yes | lan | FR-ORD-026 |
| POST | `/api/v1/orders/{orderId}/items/{itemId}:remove` | `ord_removeItem` | `ordering.order.edit_unsent` | yes | no | device | FR-ORD-008 |
| POST | `/api/v1/orders/{orderId}/items/{itemId}:void` | `ord_voidItem` | `ordering.order.void_item` | yes | yes | device | FR-ORD-009, FR-POS-013 |
| POST | `/api/v1/orders/{orderId}/items/{itemId}/discounts` | `ord_applyItemDiscount` | `pricing.discount.apply` | yes | yes | device | FR-POS-005, FR-PRC-008 |
| POST | `/api/v1/orders/{orderId}/items/{itemId}/discounts/{discountId}:remove` | `ord_removeItemDiscount` | `pricing.discount.apply` | yes | yes | device | FR-POS-005 |
| GET | `/api/v1/orders/{orderId}/timeline` | `ord_getOrderTimeline` | `ordering.order.view_timeline` | no | no |  | FR-ORD-015 |
| POST | `/api/v1/qr-codes:print` | `ord_printTableQrCodes` | `qr.code.manage` | yes | no | online-only | FR-QR-001 |
| GET | `/api/v1/service-requests` | `ord_listServiceRequests` | `dining.service_request.handle` | no | no |  | FR-DIN-008, FR-WTR-005 |
| POST | `/api/v1/service-requests` | `ord_raiseServiceRequest` | `dining.service_request.handle` | yes | no | lan | FR-DIN-008 |
| POST | `/api/v1/service-requests/{requestId}:acknowledge` | `ord_acknowledgeServiceRequest` | `dining.service_request.handle` | yes | no | lan | FR-DIN-009 |
| POST | `/api/v1/service-requests/{requestId}:cancel` | `ord_cancelServiceRequest` | `dining.service_request.handle` | yes | no | lan | FR-DIN-009 |
| POST | `/api/v1/service-requests/{requestId}:resolve` | `ord_resolveServiceRequest` | `dining.service_request.handle` | yes | no | lan | FR-DIN-009 |
| POST | `/api/v1/tables/{tableId}:set-state` | `ord_setTableState` | `dining.table.set_state` | yes | no | lan | FR-DIN-001, FR-DIN-007 |
| GET | `/api/v1/tables/{tableId}/qr-code` | `ord_getTableQrCode` | `qr.code.manage` | no | no |  | FR-QR-001 |
| POST | `/api/v1/tables/{tableId}/qr-code:regenerate` | `ord_regenerateTableQrCode` | `qr.code.manage` | yes | yes | online-only | FR-QR-001 |
| GET | `/api/v1/branches` | `org_listBranches` | `authenticated` | no | no |  | FR-ORG-002, FR-IAM-004 |
| POST | `/api/v1/branches` | `org_createBranch` | `org.branch.manage` | yes | yes | online-only | FR-ORG-002, FR-PLT-006, FR-PLT-016 |
| GET | `/api/v1/branches/{branchId}` | `org_getBranch` | `authenticated` | no | no |  | FR-ORG-002 |
| PATCH | `/api/v1/branches/{branchId}` | `org_updateBranch` | `org.branch.manage` | yes | yes | online-only | FR-ORG-002 |
| POST | `/api/v1/branches/{branchId}:goLive` | `org_goLive` | `config.branch.go_live` | yes | yes | online-only | FR-PLT-016, FR-PLT-012 |
| POST | `/api/v1/branches/{branchId}:purgeTrainingData` | `org_purgeTrainingData` | `config.training_mode.manage` | yes | yes | online-only | FR-PLT-016 |
| POST | `/api/v1/branches/{branchId}:returnToTraining` | `org_returnToTraining` | `config.training_mode.manage` | yes | yes | online-only | FR-PLT-016 |
| PUT | `/api/v1/branches/{branchId}/brands` | `org_setBranchBrands` | `org.branch.manage` | yes | yes | online-only | FR-ORG-002, FR-ORG-001 |
| GET | `/api/v1/branches/{branchId}/closures` | `org_listClosures` | `authenticated` | no | no |  | FR-ORG-003 |
| POST | `/api/v1/branches/{branchId}/closures` | `org_closeTemporarily` | `org.branch.toggle_open` | yes | yes | online-only | FR-ORG-003, FR-AUD-003 |
| POST | `/api/v1/branches/{branchId}/closures/{closureId}:end` | `org_reopen` | `org.branch.toggle_open` | yes | yes | online-only | FR-ORG-003 |
| GET | `/api/v1/branches/{branchId}/devices` | `org_listDevices` | `org.device.view` | no | no |  | FR-ORG-009, FR-ORG-007 |
| POST | `/api/v1/branches/{branchId}/devices` | `org_createDevice` | `org.device.pair` | yes | yes | online-only | FR-ORG-007, FR-PLT-006 |
| GET | `/api/v1/branches/{branchId}/floors` | `org_listFloors` | `authenticated` | no | no |  | FR-ORG-004 |
| POST | `/api/v1/branches/{branchId}/floors` | `org_createFloor` | `org.floor.manage` | yes | yes | online-only | FR-ORG-004 |
| GET | `/api/v1/branches/{branchId}/holidays` | `org_listHolidays` | `authenticated` | no | no |  | FR-ORG-002 |
| POST | `/api/v1/branches/{branchId}/holidays` | `org_addHoliday` | `org.branch.manage` | yes | yes | online-only | FR-ORG-002 |
| POST | `/api/v1/branches/{branchId}/holidays/{holidayId}:remove` | `org_removeHoliday` | `org.branch.manage` | yes | yes | online-only | FR-ORG-002 |
| GET | `/api/v1/branches/{branchId}/operating-hours` | `org_getOperatingHours` | `authenticated` | no | no |  | FR-ORG-002 |
| PUT | `/api/v1/branches/{branchId}/operating-hours` | `org_setOperatingHours` | `org.branch.manage` | yes | yes | online-only | FR-ORG-002 |
| GET | `/api/v1/branches/{branchId}/printers` | `org_listPrinters` | `authenticated` | no | no |  | FR-ORG-010 |
| POST | `/api/v1/branches/{branchId}/printers` | `org_createPrinter` | `org.printer.manage` | yes | yes | online-only | FR-ORG-010, FR-INT-001 |
| GET | `/api/v1/branches/{branchId}/stations` | `org_listStations` | `authenticated` | no | no |  | FR-ORG-006 |
| POST | `/api/v1/branches/{branchId}/stations` | `org_createStation` | `org.station.manage` | yes | yes | online-only | FR-ORG-006 |
| GET | `/api/v1/branches/{branchId}/tables` | `org_listTables` | `authenticated` | no | no |  | FR-ORG-005 |
| POST | `/api/v1/branches/{branchId}/tables` | `org_createTable` | `org.floor.manage` | yes | yes | online-only | FR-ORG-005 |
| GET | `/api/v1/brands` | `org_listBrands` | `authenticated` | no | no |  | FR-ORG-001 |
| POST | `/api/v1/brands` | `org_createBrand` | `org.brand.manage` | yes | yes | online-only | FR-ORG-001 |
| GET | `/api/v1/brands/{brandId}` | `org_getBrand` | `authenticated` | no | no |  | FR-ORG-001 |
| PATCH | `/api/v1/brands/{brandId}` | `org_updateBrand` | `org.brand.manage` | yes | yes | online-only | FR-ORG-001 |
| POST | `/api/v1/brands/{brandId}:archive` | `org_archiveBrand` | `org.brand.manage` | yes | yes | online-only | FR-ORG-001 |
| POST | `/api/v1/brands/{brandId}/assets` | `org_uploadBrandAsset` | `org.brand.manage` | yes | yes | online-only | FR-ORG-001, FR-CFG-011 |
| PUT | `/api/v1/brands/{brandId}/theme` | `org_setBrandTheme` | `config.theme.manage` | yes | yes | online-only | FR-CFG-011, FR-ORG-001 |
| POST | `/api/v1/device-pairings` | `org_pairDevice` | `public` | yes | yes | online-only | FR-ORG-007 |
| GET | `/api/v1/devices/{deviceId}` | `org_getDevice` | `org.device.view` | no | no |  | FR-ORG-009 |
| PATCH | `/api/v1/devices/{deviceId}` | `org_updateDevice` | `org.device.pair` | yes | yes | online-only | FR-ORG-008 |
| POST | `/api/v1/devices/{deviceId}:reactivate` | `org_reactivateDevice` | `org.device.revoke` | yes | yes | online-only | FR-ORG-009 |
| POST | `/api/v1/devices/{deviceId}:revoke` | `org_revokeDevice` | `org.device.revoke` | yes | yes | online-only | FR-ORG-009, FR-AUD-003 |
| POST | `/api/v1/devices/{deviceId}:suspend` | `org_suspendDevice` | `org.device.revoke` | yes | yes | online-only | FR-ORG-009, FR-AUD-003 |
| POST | `/api/v1/devices/{deviceId}/pairing-codes` | `org_issuePairingCode` | `org.device.pair` | yes | yes | online-only | FR-ORG-007 |
| POST | `/api/v1/devices/heartbeats` | `org_reportHeartbeat` | `device` | yes | no | lan | FR-ORG-009 |
| GET | `/api/v1/devices/profile` | `org_getDeviceProfile` | `device` | no | no |  | FR-ORG-008 |
| POST | `/api/v1/devices/wipe-confirmations` | `org_confirmWipe` | `device` | yes | yes | online-only | FR-ORG-009 |
| PATCH | `/api/v1/floors/{floorId}` | `org_updateFloor` | `org.floor.manage` | yes | yes | online-only | FR-ORG-004 |
| POST | `/api/v1/floors/{floorId}:archive` | `org_archiveFloor` | `org.floor.manage` | yes | yes | online-only | FR-ORG-004 |
| POST | `/api/v1/floors/{floorId}/zones` | `org_createZone` | `org.floor.manage` | yes | yes | online-only | FR-ORG-004 |
| GET | `/api/v1/legal-entities` | `org_listLegalEntities` | `authenticated` | no | no |  | FR-ORG-002 |
| POST | `/api/v1/legal-entities` | `org_createLegalEntity` | `org.branch.manage` | yes | yes | online-only | FR-ORG-002 |
| PATCH | `/api/v1/legal-entities/{legalEntityId}` | `org_updateLegalEntity` | `org.branch.manage` | yes | yes | online-only | FR-ORG-002 |
| POST | `/api/v1/legal-entities/{legalEntityId}:archive` | `org_archiveLegalEntity` | `org.branch.manage` | yes | yes | online-only | FR-ORG-002 |
| PATCH | `/api/v1/printers/{printerId}` | `org_updatePrinter` | `org.printer.manage` | yes | yes | online-only | FR-ORG-010 |
| POST | `/api/v1/printers/{printerId}:archive` | `org_archivePrinter` | `org.printer.manage` | yes | yes | online-only | FR-ORG-010 |
| GET | `/api/v1/station-types` | `org_listStationTypes` | `authenticated` | no | no |  | FR-ORG-006 |
| POST | `/api/v1/station-types` | `org_createStationType` | `org.station.manage` | yes | yes | online-only | FR-ORG-006 |
| PATCH | `/api/v1/stations/{stationId}` | `org_updateStation` | `org.station.manage` | yes | yes | online-only | FR-ORG-006, FR-ORG-010 |
| POST | `/api/v1/stations/{stationId}:archive` | `org_archiveStation` | `org.station.manage` | yes | yes | online-only | FR-ORG-006 |
| PUT | `/api/v1/stations/{stationId}/devices` | `org_setStationDevices` | `org.station.manage` | yes | yes | online-only | FR-ORG-006, FR-ORG-008 |
| PATCH | `/api/v1/tables/{tableId}` | `org_updateTable` | `org.floor.manage` | yes | yes | online-only | FR-ORG-005 |
| POST | `/api/v1/tables/{tableId}:archive` | `org_archiveTable` | `org.floor.manage` | yes | yes | online-only | FR-ORG-005 |
| PATCH | `/api/v1/zones/{zoneId}` | `org_updateZone` | `org.floor.manage` | yes | yes | online-only | FR-ORG-004 |
| POST | `/api/v1/zones/{zoneId}:archive` | `org_archiveZone` | `org.floor.manage` | yes | yes | online-only | FR-ORG-004 |
| POST | `/api/v1/checks/{checkId}/payments` | `pay_recordPayment` | `payments.payment.capture` | yes | yes | device | FR-PAY-002, FR-PAY-003, FR-PAY-004, FR-PAY-005, FR-PAY-007, FR-PAY-008, FR-BIL-005, FR-BIL-012, FR-POS-006, FR-POS-010, FR-WTR-010 |
| POST | `/api/v1/invoices/{invoiceId}/refunds` | `pay_requestRefund` | `payments.refund.request` | yes | yes | lan | FR-PAY-010, FR-POS-013 |
| GET | `/api/v1/payment-methods` | `pay_listPaymentMethods` | `authenticated` | no | no |  | FR-PAY-001 |
| POST | `/api/v1/payment-methods` | `pay_createPaymentMethod` | `payments.method.configure` | yes | yes | online-only | FR-PAY-001, FR-PAY-003, FR-PAY-007 |
| PATCH | `/api/v1/payment-methods/{paymentMethodId}` | `pay_updatePaymentMethod` | `payments.method.configure` | yes | yes | online-only | FR-PAY-001 |
| PUT | `/api/v1/payment-methods/{paymentMethodId}/branches/{branchId}` | `pay_setBranchPaymentMethod` | `payments.method.configure` | yes | yes | online-only | FR-PAY-001 |
| GET | `/api/v1/payments` | `pay_listPayments` | `billing.check.view` | no | no |  | FR-PAY-004, FR-RPT-004 |
| GET | `/api/v1/payments-to-verify` | `pay_listPaymentsToVerify` | `payments.payment.verify` | no | no |  | FR-PAY-003, FR-PAY-007 |
| GET | `/api/v1/payments/{paymentId}` | `pay_getPayment` | `billing.check.view` | no | no |  | FR-PAY-004, FR-PAY-008 |
| POST | `/api/v1/payments/{paymentId}:void` | `pay_voidPayment` | `payments.payment.void` | yes | yes | online-only | FR-PAY-011, FR-BIL-012, FR-POS-013 |
| POST | `/api/v1/payments/{paymentId}/slip:print` | `pay_printPaymentSlip` | `payments.payment.capture` | yes | yes | lan | FR-BIL-002, FR-POS-007 |
| POST | `/api/v1/payments/{paymentId}/verifications` | `pay_verifyPayment` | `payments.payment.verify` | yes | yes | online-only | FR-PAY-003, FR-PAY-007 |
| GET | `/api/v1/refunds` | `pay_listRefunds` | `payments.refund.view` | no | no |  | FR-PAY-010 |
| GET | `/api/v1/refunds/{refundId}` | `pay_getRefund` | `payments.refund.view` | no | no |  | FR-PAY-010 |
| POST | `/api/v1/refunds/{refundId}:approve` | `pay_approveRefund` | `payments.refund.approve` | yes | yes | online-only | FR-PAY-010 |
| POST | `/api/v1/refunds/{refundId}:complete` | `pay_completeRefund` | `payments.refund.request` | yes | yes | online-only | FR-PAY-010, FR-BIL-006, FR-POS-013 |
| POST | `/api/v1/refunds/{refundId}:reject` | `pay_rejectRefund` | `payments.refund.approve` | yes | yes | online-only | FR-PAY-010 |
| GET | `/api/v1/entitlements` | `plt_getEntitlements` | `authenticated` | no | no |  | FR-PLT-005, FR-PLT-006, FR-PLT-007, FR-PLT-002 |
| GET | `/api/v1/onboarding` | `plt_getOnboardingStatus` | `config.setting.view` | no | no |  | FR-PLT-012, FR-PLT-016 |
| POST | `/api/v1/platform/auth/login` | `plt_login` | `public` | yes | yes | online-only | FR-IAM-012, FR-IAM-007 |
| POST | `/api/v1/platform/auth/logout` | `plt_logout` | `authenticated` | yes | yes | online-only | FR-IAM-012 |
| POST | `/api/v1/platform/auth/mfa:verify` | `plt_verifyMfa` | `public` | yes | yes | online-only | FR-IAM-012 |
| GET | `/api/v1/platform/auth/session` | `plt_getSession` | `authenticated` | no | no |  | FR-IAM-012 |
| GET | `/api/v1/platform/features` | `plt_listFeatures` | `platform.ops.view` | no | no |  | FR-PLT-003, FR-PLT-005 |
| GET | `/api/v1/platform/plans` | `plt_listPlans` | `platform.ops.view` | no | no |  | FR-PLT-003 |
| POST | `/api/v1/platform/plans` | `plt_createPlan` | `platform.plan.manage` | yes | yes | online-only | FR-PLT-003 |
| POST | `/api/v1/platform/plans/{planId}/versions` | `plt_createPlanVersion` | `platform.plan.manage` | yes | yes | online-only | FR-PLT-003 |
| PUT | `/api/v1/platform/plans/{planId}/versions/{versionId}` | `plt_updatePlanVersion` | `platform.plan.manage` | yes | yes | online-only | FR-PLT-003 |
| POST | `/api/v1/platform/plans/{planId}/versions/{versionId}:publish` | `plt_publishPlanVersion` | `platform.plan.manage` | yes | yes | online-only | FR-PLT-003 |
| POST | `/api/v1/platform/plans/{planId}/versions/{versionId}:retire` | `plt_retirePlanVersion` | `platform.plan.manage` | yes | yes | online-only | FR-PLT-003 |
| GET | `/api/v1/platform/support-access-grants` | `plt_listSupportAccessGrants` | `platform.ops.view` | no | no |  | FR-PLT-011 |
| POST | `/api/v1/platform/support-access-grants/{grantId}:approveEmergency` | `plt_approveEmergencySupportAccess` | `platform.support.emergency_access` | yes | yes | online-only | FR-PLT-011 |
| POST | `/api/v1/platform/support-access-grants/{grantId}:enter` | `plt_enterSupportAccess` | `platform.support.access` | yes | yes | online-only | FR-PLT-011, FR-IAM-012 |
| POST | `/api/v1/platform/support-access-grants/{grantId}:leave` | `plt_leaveSupportAccess` | `platform.support.access` | yes | yes | online-only | FR-PLT-011 |
| GET | `/api/v1/platform/tenants` | `plt_listTenants` | `platform.ops.view` | no | no |  | FR-PLT-001, FR-PLT-002 |
| POST | `/api/v1/platform/tenants` | `plt_createTenant` | `platform.tenant.manage` | yes | yes | online-only | FR-PLT-001, FR-PLT-004, FR-PLT-012 |
| GET | `/api/v1/platform/tenants/{tenantId}` | `plt_getTenant` | `platform.ops.view` | no | no |  | FR-PLT-001 |
| PATCH | `/api/v1/platform/tenants/{tenantId}` | `plt_updateTenant` | `platform.tenant.manage` | yes | yes | online-only | FR-PLT-001 |
| POST | `/api/v1/platform/tenants/{tenantId}:reactivate` | `plt_reactivateTenant` | `platform.tenant.manage` | yes | yes | online-only | FR-PLT-002 |
| POST | `/api/v1/platform/tenants/{tenantId}:suspend` | `plt_suspendTenant` | `platform.tenant.manage` | yes | yes | online-only | FR-PLT-002 |
| GET | `/api/v1/platform/tenants/{tenantId}/entitlement-overrides` | `plt_listEntitlementOverrides` | `platform.ops.view` | no | no |  | FR-PLT-005 |
| POST | `/api/v1/platform/tenants/{tenantId}/entitlement-overrides` | `plt_createEntitlementOverride` | `platform.subscription.manage` | yes | yes | online-only | FR-PLT-005 |
| POST | `/api/v1/platform/tenants/{tenantId}/entitlement-overrides/{overrideId}:revoke` | `plt_revokeEntitlementOverride` | `platform.subscription.manage` | yes | yes | online-only | FR-PLT-005 |
| GET | `/api/v1/platform/tenants/{tenantId}/entitlements` | `plt_getTenantEntitlements` | `platform.ops.view` | no | no |  | FR-PLT-005, FR-PLT-006 |
| GET | `/api/v1/platform/tenants/{tenantId}/subscription` | `plt_getSubscription` | `platform.ops.view` | no | no |  | FR-PLT-004 |
| PUT | `/api/v1/platform/tenants/{tenantId}/subscription` | `plt_changeSubscription` | `platform.subscription.manage` | yes | yes | online-only | FR-PLT-004, FR-PLT-005, FR-PLT-007 |
| POST | `/api/v1/platform/tenants/{tenantId}/subscription:cancel` | `plt_cancelSubscription` | `platform.subscription.manage` | yes | yes | online-only | FR-PLT-004, FR-PLT-007 |
| POST | `/api/v1/platform/tenants/{tenantId}/support-access-grants` | `plt_requestSupportAccess` | `platform.support.request_access` | yes | yes | online-only | FR-PLT-011, FR-AUD-006 |
| GET | `/api/v1/platform/users` | `plt_listPlatformUsers` | `platform.user.manage` | no | yes |  | FR-IAM-012 |
| POST | `/api/v1/platform/users` | `plt_invitePlatformUser` | `platform.user.manage` | yes | yes | online-only | FR-IAM-012 |
| PATCH | `/api/v1/platform/users/{platformUserId}` | `plt_updatePlatformUser` | `platform.user.manage` | yes | yes | online-only | FR-IAM-012 |
| POST | `/api/v1/platform/users/{platformUserId}:deactivate` | `plt_deactivatePlatformUser` | `platform.user.manage` | yes | yes | online-only | FR-IAM-012, FR-PLT-011 |
| POST | `/api/v1/platform/users/{platformUserId}:resetMfa` | `plt_resetPlatformUserMfa` | `platform.user.manage` | yes | yes | online-only | FR-IAM-012 |
| POST | `/api/v1/platform/users/{platformUserId}:revokeSessions` | `plt_revokePlatformUserSessions` | `platform.user.manage` | yes | yes | online-only | FR-IAM-012, FR-IAM-008 |
| GET | `/api/v1/support-access-grants` | `plt_listTenantSupportAccessGrants` | `audit.log.view` | no | yes |  | FR-PLT-011, FR-AUD-006 |
| POST | `/api/v1/support-access-grants/{grantId}:approve` | `plt_approveSupportAccess` | `tenant.support_access.approve` | yes | yes | online-only | FR-PLT-011 |
| POST | `/api/v1/support-access-grants/{grantId}:reject` | `plt_rejectSupportAccess` | `tenant.support_access.approve` | yes | yes | online-only | FR-PLT-011 |
| POST | `/api/v1/support-access-grants/{grantId}:revoke` | `plt_revokeSupportAccess` | `tenant.support_access.approve` | yes | yes | online-only | FR-PLT-011, FR-AUD-006 |
| GET | `/api/v1/devices/pricing-snapshot` | `prc_getDevicePricingSnapshot` | `device` | no | no |  | FR-PRC-012, FR-PRC-003, FR-PRC-004, FR-PRC-008, FR-PRC-011 |
| POST | `/api/v1/pricing:quote` | `prc_quote` | `authenticated` | no | no |  | FR-PRC-001, FR-PRC-003, FR-PRC-004, FR-PRC-005, FR-PRC-006, FR-PRC-008, FR-PRC-011, FR-PRC-012, FR-PRC-013, FR-PRC-014 |
| GET | `/api/v1/pricing/branches/{branchId}/tax-profiles` | `prc_listBranchTaxProfiles` | `pricing.view` | no | yes |  | FR-PRC-003 |
| POST | `/api/v1/pricing/branches/{branchId}/tax-profiles` | `prc_assignBranchTaxProfile` | `pricing.tax.manage` | yes | yes | online-only | FR-PRC-003 |
| GET | `/api/v1/pricing/charge-rules` | `prc_listChargeRules` | `pricing.view` | no | yes |  | FR-PRC-005, FR-PRC-006, FR-TKW-004 |
| POST | `/api/v1/pricing/charge-rules` | `prc_createChargeRule` | `pricing.charge.manage` | yes | yes | online-only | FR-PRC-005, FR-PRC-006, FR-TKW-004 |
| PUT | `/api/v1/pricing/charge-rules/{chargeRuleId}` | `prc_updateChargeRule` | `pricing.charge.manage` | yes | yes | online-only | FR-PRC-005, FR-PRC-006, FR-TKW-004 |
| POST | `/api/v1/pricing/charge-rules/{chargeRuleId}:archive` | `prc_archiveChargeRule` | `pricing.charge.manage` | yes | yes | online-only | FR-PRC-005, FR-PRC-006 |
| GET | `/api/v1/pricing/price-lists` | `prc_listPriceLists` | `pricing.view` | no | yes |  | FR-PRC-001 |
| POST | `/api/v1/pricing/price-lists` | `prc_createPriceList` | `pricing.price.manage` | yes | yes | online-only | FR-PRC-001 |
| GET | `/api/v1/pricing/price-lists/{priceListId}` | `prc_getPriceList` | `pricing.view` | no | yes |  | FR-PRC-001 |
| PUT | `/api/v1/pricing/price-lists/{priceListId}` | `prc_updatePriceList` | `pricing.price.manage` | yes | yes | online-only | FR-PRC-001 |
| POST | `/api/v1/pricing/price-lists/{priceListId}:archive` | `prc_archivePriceList` | `pricing.price.manage` | yes | yes | online-only | FR-PRC-001 |
| GET | `/api/v1/pricing/price-lists/{priceListId}/entries` | `prc_listPriceListEntries` | `pricing.view` | no | yes |  | FR-PRC-001 |
| POST | `/api/v1/pricing/price-lists/{priceListId}/entries:batch` | `prc_batchUpdatePriceListEntries` | `pricing.price.manage` | yes | yes | online-only | FR-PRC-001 |
| GET | `/api/v1/pricing/price-mode` | `prc_getPriceMode` | `pricing.view` | no | yes |  | FR-PRC-003 |
| POST | `/api/v1/pricing/price-mode-periods` | `prc_schedulePriceMode` | `pricing.tax.manage` | yes | yes | online-only | FR-PRC-003 |
| GET | `/api/v1/pricing/snapshots` | `prc_listPricingSnapshots` | `pricing.view` | no | yes |  | FR-PRC-012 |
| GET | `/api/v1/pricing/tax-categories` | `prc_listTaxCategories` | `pricing.view` | no | yes |  | FR-PRC-003 |
| POST | `/api/v1/pricing/tax-categories` | `prc_createTaxCategory` | `pricing.tax.manage` | yes | yes | online-only | FR-PRC-003 |
| PUT | `/api/v1/pricing/tax-categories/{taxCategoryId}` | `prc_updateTaxCategory` | `pricing.tax.manage` | yes | yes | online-only | FR-PRC-003 |
| POST | `/api/v1/pricing/tax-categories/{taxCategoryId}:archive` | `prc_archiveTaxCategory` | `pricing.tax.manage` | yes | yes | online-only | FR-PRC-003 |
| GET | `/api/v1/pricing/tax-profile-templates` | `prc_listTaxProfileTemplates` | `pricing.view` | no | yes |  | FR-PRC-003 |
| GET | `/api/v1/pricing/tax-profiles` | `prc_listTaxProfiles` | `pricing.view` | no | yes |  | FR-PRC-003, FR-PRC-004 |
| POST | `/api/v1/pricing/tax-profiles` | `prc_createTaxProfile` | `pricing.tax.manage` | yes | yes | online-only | FR-PRC-003 |
| GET | `/api/v1/pricing/tax-profiles/{taxProfileId}` | `prc_getTaxProfile` | `pricing.view` | no | yes |  | FR-PRC-003, FR-PRC-004 |
| POST | `/api/v1/pricing/tax-profiles/{taxProfileId}/rules` | `prc_addTaxRule` | `pricing.tax.manage` | yes | yes | online-only | FR-PRC-003, FR-PRC-004 |
| PATCH | `/api/v1/pricing/tax-profiles/{taxProfileId}/rules/{taxRuleId}` | `prc_updateTaxRule` | `pricing.tax.manage` | yes | yes | online-only | FR-PRC-003 |
| POST | `/api/v1/report-exports` | `rpt_createExport` | `reports.export` | yes | yes | online-only | FR-RPT-013, FR-CSH-008 |
| GET | `/api/v1/report-exports/{exportId}` | `rpt_getExport` | `reports.export` | no | yes |  | FR-RPT-013 |
| GET | `/api/v1/reports/dashboard` | `rpt_getOwnerDashboard` | `reports.dashboard.view` | no | no |  | FR-RPT-011, FR-RPT-014 |
| GET | `/api/v1/reports/metric-definitions` | `rpt_listMetricDefinitions` | `authenticated` | no | no |  | FR-RPT-014 |
| GET | `/api/v1/reports/payments` | `rpt_getPaymentReport` | `reports.financial.view` | no | yes |  | FR-RPT-004, FR-PAY-007 |
| GET | `/api/v1/reports/product-sales` | `rpt_getProductSales` | `reports.sales.view` | no | no |  | FR-RPT-003 |
| GET | `/api/v1/reports/sales-by-channel` | `rpt_getSalesByChannel` | `reports.sales.view` | no | no |  | FR-RPT-002 |
| GET | `/api/v1/reports/sales-summary` | `rpt_getSalesSummary` | `reports.sales.view` | no | no |  | FR-RPT-001, FR-RPT-014 |
| GET | `/api/v1/reports/self-approval-exceptions` | `rpt_listSelfApprovalExceptions` | `reports.financial.view` | no | yes |  | FR-RPT-005 |
| GET | `/api/v1/reports/shifts` | `rpt_listShiftReports` | `reports.financial.view` | no | yes |  | FR-RPT-007, FR-CSH-007 |
| GET | `/api/v1/reports/tax-documents` | `rpt_listTaxDocuments` | `reports.financial.view` | no | yes |  | FR-RPT-006 |
| GET | `/api/v1/reports/value-reductions` | `rpt_listValueReductions` | `reports.sales.view` | no | no |  | FR-RPT-005 |
| GET | `/api/v1/reports/vat` | `rpt_getVatReport` | `reports.financial.view` | no | yes |  | FR-RPT-006 |
| GET | `/api/v1/sync/agent/certificate` | `syn_getAgentCertificate` | `device` | no | no |  | FR-SYN-012, NFR-SEC-007 |
| POST | `/api/v1/sync/agent/certificate:request` | `syn_requestAgentCertificate` | `device` | yes | yes | online-only | FR-SYN-012, NFR-SEC-007 |
| POST | `/api/v1/sync/agent/telemetry` | `syn_reportAgentTelemetry` | `device` | yes | no | online-only | FR-SYN-004, FR-SYN-011, FR-SYN-012 |
| GET | `/api/v1/sync/agent/update` | `syn_getAgentUpdateOffer` | `device` | no | no |  | FR-SYN-012 |
| POST | `/api/v1/sync/agent/updates/{agentUpdateId}:report` | `syn_reportAgentUpdateStatus` | `device` | yes | yes | online-only | FR-SYN-012 |
| POST | `/api/v1/sync/agents/{edgeAgentId}/updates` | `syn_scheduleAgentUpdate` | `sync.edge_agent.manage` | yes | yes | online-only | FR-SYN-012 |
| GET | `/api/v1/sync/branches/{branchId}/status` | `syn_getBranchSyncStatus` | `sync.status.view` | no | no |  | FR-SYN-011 |
| POST | `/api/v1/sync/commands:upload` | `syn_uploadCommands` | `device` | yes | no | lan | FR-SYN-003, FR-SYN-004, FR-SYN-008, FR-SYN-009, FR-ORD-002 |
| GET | `/api/v1/sync/conflicts` | `syn_listConflictCases` | `sync.conflict.view` | no | no |  | FR-SYN-009, FR-CSH-008 |
| POST | `/api/v1/sync/conflicts:acknowledge` | `syn_acknowledgeConflictCases` | `sync.conflict.resolve` | yes | yes | online-only | FR-SYN-009 |
| GET | `/api/v1/sync/conflicts/{conflictCaseId}` | `syn_getConflictCase` | `sync.conflict.view` | no | no |  | FR-SYN-009 |
| POST | `/api/v1/sync/conflicts/{conflictCaseId}:resolve` | `syn_resolveConflictCase` | `sync.conflict.resolve` | yes | yes | online-only | FR-SYN-009, FR-AUD-001 |
| POST | `/api/v1/sync/invoice-counters:report` | `syn_reportInvoiceCounters` | `device` | yes | no | device | FR-SYN-006, FR-BIL-005 |
| POST | `/api/v1/sync/number-leases` | `syn_allocateNumberLease` | `device` | yes | no | lan | FR-SYN-006, FR-ORD-016 |
| POST | `/api/v1/sync/number-leases/{leaseId}:release` | `syn_releaseNumberLease` | `device` | yes | no | lan | FR-SYN-006 |
| POST | `/api/v1/sync/offline-extensions` | `syn_extendOfflineWindow` | `sync.offline.extend` | yes | yes | device | FR-SYN-007 |
| GET | `/api/v1/sync/registers/{registerId}/invoice-counter` | `syn_getInvoiceCounterState` | `device` | no | no |  | FR-SYN-006 |
| POST | `/api/v1/sync/status:report` | `syn_reportSyncStatus` | `device` | yes | no | lan | FR-SYN-002, FR-SYN-010, FR-SYN-011 |
| GET | `/api/v1/sync/streams/{stream}/changes` | `syn_pullChanges` | `device` | no | no |  | FR-SYN-001, FR-SYN-010 |
| GET | `/api/v1/sync/streams/{stream}/snapshot` | `syn_getSnapshot` | `device` | no | no |  | FR-SYN-001, FR-SYN-010, FR-SYN-012 |
<!-- END GENERATED: operation-index -->
