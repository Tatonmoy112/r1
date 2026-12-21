# FR-AUD — Audit

> Status: Baseline v1.2 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [security-architecture](../../07-architecture/security-architecture.md) · [FR-IAM](FR-IAM.md) · [FR-PLT](FR-PLT.md) · [ADR-009](../../11-adr/ADR-009-money-snapshots-append-only.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | **Audit** |
| Owns | AuditEntry (append-only), AuditChainCheckpoint (R2), ReasonCode catalog (shared reference data) |
| Inputs | Audit events emitted by every context for security, configuration and financial actions (sync write inside the same transaction for financial events, or via outbox) |
| Out of scope | Operational logs and traces (observability, NFR-OBS-001). The order timeline (FR-ORD-015) is business history; AUD is the cross-context security/compliance trail. |

**What must be audited [Proposed]:**
- Authentication events (login, failure, lockout, PIN lock).
- Permission and role changes.
- Support access (FR-PLT-011).
- Configuration and catalog publishing.
- Price, tax and discount changes.
- Discounts applied above zero.
- Voids, cancellations, refunds, payment voids.
- Cash drawer no-sale opens, paid-in/out, shift close variance.
- Device pairing and revocation.
- Data exports.
- Offline extensions and conflict resolutions.
- Invoice reprints.

## 2. Requirements

### FR-AUD-001 — Append-only audit log of security, configuration and financial events (who, what, when, where, before/after)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an AUDITOR, I want a trustworthy record of sensitive actions, so that I can investigate fraud and disputes.
- **Details:**
  - AuditEntry fields: id (UUIDv7), tenantId, branchId?, occurredAt (server), clientTime?, actor (user / device / platform user / system / integration), approver?, `self_approved` flag (actor = approver; allowed by default for OWNER and BRANCH_MANAGER and listed in the daily exceptions report, FR-RPT-005) [Confirmed Q-104], supportGrantId?, action (`context.resource.action`), resource type and ID, before/after (field diff with sensitive values masked), reasonCode and note, correlationId, IP / device ID, offline flag.
  - Writes are insert-only: the database role used by the application has no UPDATE or DELETE on audit tables.
  - Financial actions are audited in the **same transaction** as the change.
- **Acceptance criteria:**
  - AC-1: Given a refund executed, then exactly one audit entry exists with actor, approver, amount before/after and reason, committed atomically with the refund.
  - AC-2: Given the application DB role, when an UPDATE on audit entries is attempted, then the database denies it.
  - AC-3: Given a password change, then the audit entry does not contain the password or hash.
- **Business rules:** BR-AUD-001, BR-AUD-002, BR-AUD-003
- **Depends on:** NFR-SEC-001, NFR-AUD-001

### FR-AUD-002 — Audit viewer with filters and export
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want to search the audit log by user, action, date and branch.
- **Details:** Filters for date range, branch, actor, action group, resource and reason. Paginated. Export to CSV (the export itself is audited). Scope is limited by role.
- **Acceptance criteria:**
  - AC-1: Given a filter "voids by cashier X last week", then matching entries are listed with links to the orders.
  - AC-2: Given a BRANCH_MANAGER scoped to Branch A, then entries for Branch B are not visible.
- **Business rules:** BR-AUD-004
- **Depends on:** FR-IAM-004, FR-RPT-013

### FR-AUD-003 — Mandatory reason codes for sensitive actions
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want staff to choose a reason for voids, discounts and refunds, so that patterns can be analysed.
- **Details:** Tenant-configurable reason lists per action type (void, cancel, discount, refund, no-sale, paid-out, price override), with an optional free-text note. "OTHER" requires a note.
- **Acceptance criteria:**
  - AC-1: Given a void without a reason, then a validation error.
  - AC-2: Given reason OTHER without a note, then a validation error.
- **Business rules:** BR-AUD-005
- **Depends on:** FR-ORD-009, FR-PRC-008, FR-PAY-010, FR-CSH-004

### FR-AUD-004 — Tamper evidence (hash chaining)
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As an AUDITOR, I want proof that audit entries were not altered or removed.
- **Details:** Each entry stores `hash = H(prevHash ‖ canonical(entry))` per tenant chain. Periodic checkpoints are stored separately (e.g. a separate store or account). A verification job reports breaks. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given a modified entry in the database, when the verification job runs, then it reports the break location.
- **Business rules:** BR-AUD-006
- **Depends on:** FR-AUD-001

### FR-AUD-005 — Audit retention policy
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want audit and financial records kept as long as the law requires.
- **Details:**
  - Retention is a platform setting per record class. The default is **at least 6 years**, configurable upward; **nothing financial or audit-related is deleted in R1**. The final period is set at G-TAX, before any purge feature is built [Confirmed Q-173 · G-TAX] (NFR-AUD-001).
  - Old entries move to cold storage, stay queryable on request, and are never deleted before retention ends.
- **Acceptance criteria:**
  - AC-1: Given an entry older than the hot-storage window, then it is still retrievable through the archive request within 24 h.
  - AC-2: In R1 no deletion job exists: audit and financial entries older than the retention period stay stored and retrievable, and the database role used by the application cannot delete them. *(R3, after the G-TAX period is confirmed: a deletion job removes entries past retention and logs a summary (count, range), not the content.)*
- **Business rules:** BR-AUD-007
- **Depends on:** NFR-AUD-001

### FR-AUD-006 — Tenant can see all platform-support access to its data
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want to see exactly what platform support viewed or changed.
- **Details:** Every request under a support grant creates an audit entry (including reads of sensitive resources). Grant lifecycle events are shown too. A dedicated "Support access" filter.
- **Acceptance criteria:**
  - AC-1: Given support viewed order 42 under a grant, then the owner sees "Support user S viewed Order 42 at 14:05 (grant G, reason …)".
- **Business rules:** BR-AUD-008
- **Depends on:** FR-PLT-011

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-AUD-001 | Audit entries are insert-only at the database permission level. | [Proposed] | FR-AUD-001 |
| BR-AUD-002 | Financial audit entries commit atomically with the financial change. | [Proposed] | FR-AUD-001 |
| BR-AUD-003 | Secrets, passwords, PINs, tokens and card data are never written to audit entries. | [Proposed] | FR-AUD-001 |
| BR-AUD-004 | Audit visibility follows role scope; exporting audit data is itself audited. | [Proposed] | FR-AUD-002 |
| BR-AUD-005 | Sensitive actions require a reason code; OTHER requires a note. | [Proposed] | FR-AUD-003 |
| BR-AUD-006 | Hash chain per tenant; checkpoints stored outside the primary database. | [Proposed] | FR-AUD-004 |
| BR-AUD-007 | No audit or financial record is deleted before its retention period ends (default ≥ 6 years); nothing is deleted in R1. | [Confirmed Q-173 · G-TAX] | FR-AUD-005 |
| BR-AUD-008 | All support-grant activity is visible to the tenant owner. | [Proposed] | FR-AUD-006 |

## 4. Data touched

| Entity | Owned / read |
|---|---|
| AuditEntry, AuditChainCheckpoint, ReasonCode | Owned |
| All contexts | Emit audit events |

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `audit.log.view` | OWNER, ORG_ADMIN, AUDITOR, BRANCH_MANAGER (own scope), ACCOUNTANT (financial actions) |
| `audit.log.export` | OWNER, AUDITOR |
| `audit.reason_code.manage` | ORG_ADMIN |

## 6. Open questions and resolved decisions

| ID | Question |
|---|---|
| Q-173 | **Answered 2026-12-21 (primary Q-118):** default ≥ 6 years, configurable upward; nothing deleted in R1; final period set at G-TAX before any purge feature exists. |

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.2 | 2026-12-21 | CR-C30 FR-AUD-005 AC-2 R1 wording, R3 part tagged | CR-005 / APR-008 |
