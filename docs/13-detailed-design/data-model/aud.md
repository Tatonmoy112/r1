# AUD — Audit (schema `aud`)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · DDL: [sql/050_aud.sql](sql/050_aud.sql) · Related: [FR-AUD](../../04-requirements/functional/FR-AUD.md), [security-architecture](../../07-architecture/security-architecture.md), [conceptual-erd §4.8](../../06-domain-model/conceptual-erd.md), [ADR-009](../../11-adr/ADR-009-money-snapshots-append-only.md), [design-conventions](../design-conventions.md)

`aud` is the cross-context security and compliance trail: who did what, when, where and why. It is separate from the business timeline (`ord` order events). The application role may only insert. Partitions by month allow cheap retention later; nothing is deleted in R1 (BR-AUD-007).

## 1. ERD

```mermaid
erDiagram
  TENANT ||--o{ AUDIT_ENTRY : records
  BRANCH |o--o{ AUDIT_ENTRY : "where"
  APP_USER |o--o{ AUDIT_ENTRY : "actor / approver"
  PLATFORM_USER |o--o{ AUDIT_ENTRY : "support actor"
  SUPPORT_ACCESS_GRANT |o--o{ AUDIT_ENTRY : "under grant"
  APPROVAL |o--o{ AUDIT_ENTRY : "override"
  DEVICE |o--o{ AUDIT_ENTRY : "from device"
  REASON_CODE |o--o{ AUDIT_ENTRY : "why"
  TENANT ||--o{ REASON_CODE : configures
  TENANT ||--o{ AUDIT_EXPORT : exports
  PLATFORM_USER |o--o{ PLATFORM_AUDIT_ENTRY : "platform-only actions"
```

## 2. Tables

| Table | Tenant-scoped | Mutability | Purpose |
|---|---|---|---|
| `aud.audit_entry` (partitioned) | tenant · RLS | **append-only** | Tenant audit trail; parent of the monthly partitions |
| `aud.audit_entry_default` | tenant · RLS | **append-only** | Safety-net partition; must stay empty |
| `aud.audit_entry_yYYYYmMM` | tenant · RLS | **append-only** | Monthly partitions created by `aud.ensure_audit_partitions()` |
| `aud.platform_audit_entry` | PLATFORM-GLOBAL | **append-only** | Platform actions that concern no single tenant |
| `aud.reason_code` | tenant · RLS | mutable (archive) | Reason lists per sensitive action type |
| `aud.audit_export` | tenant · RLS | mutable (job state) | CSV export jobs, filters, scope, file reference |

`platform_audit_entry` is platform-global because its rows concern the platform itself: plan catalog, platform users, releases. Every action that concerns one tenant is written to that tenant's `audit_entry`, so the owner can see it (FR-PLT-002, FR-AUD-006).

## 3. Mapping from the conceptual model

| Conceptual (§4.8) | Physical | Note |
|---|---|---|
| AUDIT_ENTRY (`action`, `actor_id`, `device_id`, `before`, `after`, `reason`, `prev_hash`) | `aud.audit_entry` | Adds actor kind, approver and approval, `is_self_approved`, support grant, outcome, resource, client time, offline and training flags. Hash-chain columns are reserved (R2). |
| ReasonCode (FR-AUD §1) | `aud.reason_code` | |
| AuditChainCheckpoint (R2) | — | Stored outside the primary database (BR-AUD-006); not modelled in R1 |
| (FR-AUD-002 export) | `aud.audit_export` | |

## 4. Design notes

- **Insert-only by privilege and trigger** (FR-AUD-001 AC-2).
  - `app_runtime` has SELECT and INSERT on the parent only.
  - `core.forbid_update_delete()` and, via `990_hardening.sql`, the TRUNCATE guard are cloned to every partition.
  - Partitions get **no** direct grants: rows are reached through the parent, where RLS applies. Partitions also carry RLS and a policy, as defence in depth.
- **Atomic with the change.** Financial actions write their entry in the same transaction (BR-AUD-002), through the shared audit writer in the request pipeline. Security events that are not part of a business transaction (failed login, denied approval) are written in their own transaction with `outcome` DENIED or FAILED.
- **Partitioning.** Range partitions by `occurred_at` month. The primary key is `(id, occurred_at)` because a partitioned table's keys must include the partition key; nothing references audit rows.
  - **Partition maintenance.** `aud.ensure_audit_partitions(from, months)` is `SECURITY DEFINER` and owned by the migration owner, so partitions are never owned by an application role. The deploy pipeline calls it right after migrating, and the maintenance job calls it monthly for 3 months ahead. The DDL itself creates only the DEFAULT partition, which keeps the schema and the generated data dictionary date-independent.
  - **Default partition.** A non-empty DEFAULT partition raises an alert and blocks creating the overlapping month, so the job must never lag.
- **Retention.** At least 6 years (`retention.audit_years`, platform setting, configurable upward). Old partitions move to cold storage by DETACH and are never deleted before the retention end; R1 has no deletion job (FR-AUD-005).
- **Masking.** `before` and `after` hold field diffs with sensitive values masked. Secrets, passwords, PINs, tokens and card data are never written (BR-AUD-003).
- **Support access.** Every request under a grant writes an entry with `support_grant_id`, including reads of sensitive resources (`is_sensitive_read`). The owner's "Support access" filter uses the partial index (FR-AUD-006, BR-AUD-008).
- **Reason codes** are tenant lists per action type, seeded from the business template. Each list has the system code OTHER, which requires a note.
  - **Single reason list (integration decision).** `aud.reason_code` replaces the per-context lists G2 had drafted (`prc.discount_reason`, `ord.reason_code`). Kind-specific attributes: `customer_message` (REJECT_ORDER), `is_waste` (voids of prepared items, remakes, write-offs), `is_comp` and `applies_to` (DISCOUNT). Discount reasons are managed with `pricing.discount_reason.manage`; all other lists use `audit.reason_code.manage`.
  - The entry stores both the id and a snapshot of the code.
- **Hash chain (R2).** `chain_seq`, `prev_hash` and `entry_hash` are reserved and NULL in R1. R2 fills them per tenant chain, with checkpoints stored outside the primary database (BR-AUD-006).

## 5. Service-enforced invariants

| # | Invariant | Rule |
|---|---|---|
| SI-AUD-01 | Every action listed in FR-AUD §1 writes exactly one entry, in the same transaction for financial actions | FR-AUD-001 AC-1, BR-AUD-002 |
| SI-AUD-02 | `before`/`after` never contain secrets, passwords, PINs, tokens or card data; PII is masked | BR-AUD-003, FR-AUD-001 AC-3 |
| SI-AUD-03 | A sensitive action without a reason, or OTHER without a note, is rejected before the change | BR-AUD-005, FR-AUD-003 |
| SI-AUD-04 | Audit queries are filtered to the viewer's role scope (branches); ACCOUNTANT sees financial actions only | BR-AUD-004, FR-AUD-002 AC-2 |
| SI-AUD-05 | Requesting and downloading an export each write an audit entry; links expire ≤ 24 h | FR-AUD-002, BR-PLT-015 |
| SI-AUD-06 | Every request under a support grant is audited, including sensitive reads | FR-AUD-006, BR-AUD-008 |
| SI-AUD-07 | Partitions exist 3 months ahead; the DEFAULT partition stays empty (alert otherwise) | FR-AUD-005 |
| SI-AUD-08 | No audit row is deleted before `retention.audit_years`; partitions are detached, not dropped, in R1–R2 | BR-AUD-007 |
| SI-AUD-09 | `is_self_approved` is copied from `iam.approval`, and self-approvals are listed in the daily exceptions report | Q-104, FR-RPT-005 |

## 6. Indexes, retention and partitioning

| Table | Indexes beyond PK | Retention | Partitioning |
|---|---|---|---|
| `audit_entry` | `ix_audit_entry_tenant_time`, `_branch_time`, `_actor` (partial), `_resource` (partial), `_action`, `_support` (partial); all propagate to partitions | ≥ 6 years (`retention.audit_years`), then detach to cold storage; no deletion in R1 | RANGE (`occurred_at`) monthly + DEFAULT |
| `platform_audit_entry` | `ix_platform_audit_entry_time`, `_actor` | ≥ 6 years | none (low volume) |
| `reason_code` | `uq_reason_code_code` | Life of tenant (archived, never deleted) | none |
| `audit_export` | `ix_audit_export_tenant` | Job rows 2 years; files expire after 24 h | none |

## 7. Events (input to D-04)

AUD is a consumer, not a producer: it writes entries synchronously through the audit writer. It emits:
- `audit.export.completed`, to notify the requester.
- `audit.partition.default_not_empty`, an operations alert (platform-level).
