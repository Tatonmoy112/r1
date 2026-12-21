# Retention & Partitioning

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, D-02) · Requirements: [NFR-AUD-001](../../04-requirements/non-functional.md), NFR-REL-002, FR-PLT-016, Q-118 (final period confirmed at gate G-TAX) · Per-table detail: §6 of each context document · Mechanism: [design-conventions §1.8](../design-conventions.md), [rls-policies §6](rls-policies.md#6-append-only-tables)

## 1. Retention classes

Every table belongs to one class. Each context document's §6 gives the class and period per table; this page sets the rules.

| Class | What | Period | How data leaves | Examples |
|---|---|---|---|---|
| **F — Financial & tax** | Anything an invoice, payment or VAT return can be traced to | **≥ 6 years, nothing deleted in R1** (NFR-AUD-001; final statutory period at G-TAX, Q-118). Configurable upward via `retention.financial_years`. | Not at all in R1. After R1, only by a CR-approved job. | `ord.order*`, `bil.*`, `pay.*`, `csh.*`, `iam.approval`, `prc.pricing_snapshot`, `prc.tax_rule`, `cat.catalog_version`, `rpt.tax_document`, `syn.offline_extension` |
| **A — Audit** | Who did what, support access | **≥ 6 years, nothing deleted in R1** (`retention.audit_years`) | Old monthly partitions are **detached** and moved to cold storage (still retrievable), never dropped in R1 | `aud.audit_entry`, `aud.platform_audit_entry`, `plt.support_access_grant`, `cus.data_subject_request` |
| **O — Operational history** | Useful for operations and reports, no legal value | 1–2 years | Retention job deletes in batches | `kit.kitchen_ticket`, `kit.ticket_event`, `syn.conflict_case`, `syn.number_lease`, `org.channel_closure`, `cfg.dependency_check` |
| **E — Ephemeral & security** | Sessions, tokens, queues, dedupe stores | Hours to 90 days | Retention job deletes expired rows | `core.idempotency_record` (≥ 72 h online, ≥ max offline + 7 days for sync commands), `iam.staff_session` (90 d), `org.device_pairing_code` (7 d after expiry), `syn.device_command_log` (90 d), `kit.print_job` (90 d), `ntf.notification` (90 d), `rpt.processed_event` and `core.consumer_inbox` (30 d), export files (24 h) |
| **P — Personal data** | Customer profile fields | Until the data-subject request or the configured inactivity period | **Anonymized**, not deleted: financial records keep the non-identifying reference ([security-architecture](../../07-architecture/security-architecture.md)) | `cus.customer_profile`, guest name/phone snapshots on orders |
| **T — Training** | Rows with `is_training = true` from a branch in TRAINING mode | `training.retention_days` | Training purge (FR-PLT-016), also when the branch goes live | Training orders, checks, receipts, payments |

**Projections** (`rpt.*`) can be rebuilt from events and the source tables. They follow the class of their source: tax and sales summaries are F, export jobs are E.

## 2. How a purge runs

1. A scheduled worker job connects as **`app_platform`**; `app_runtime` never holds DELETE.
2. Per batch it runs `SET LOCAL app.retention_purge = on`. Only then do `core.forbid_update_delete()` and `core.forbid_truncate()` allow deletes on append-only tables.
3. It deletes by primary key in batches (e.g. 5,000 rows) ordered by age, to keep locks and WAL small. It never uses TRUNCATE on live tables.
4. Each run writes one `aud.platform_audit_entry`: table, class, cut-off, rows removed, job id.
5. Classes F and A are **excluded** from the job's table list in R1. The job's configuration is checked by a test in Phase 3: a class F/A table on the list fails CI.

Training purge (class T) uses the same path, filtered on `is_training = true` and the branch. Customer anonymization (class P) is an UPDATE of the profile fields through the data-subject procedure, recorded in `cus.data_subject_request`.

## 3. Partitioning

| Table | R1 | Key | Notes |
|---|---|---|---|
| `aud.audit_entry` | **Monthly range partitions** | `occurred_at` | `aud.ensure_audit_partitions(from, months)` creates partitions ahead of time, with indexes and the TRUNCATE guard. It is called **by every deploy after migrations** and by a monthly job (3 months ahead). The `DEFAULT` partition must stay empty; a row there raises `audit.partition.default_not_empty` (alert). Old partitions are detached for cold storage (class A). |
| All other tables | Not partitioned | — | R1 volumes (one pilot, then tens of branches) fit comfortably in plain tables with the indexes in [index-plan](index-plan.md). |

**Candidates when volume requires** (decided from measured size, not in advance): `ord.order` / `ord.order_item` (range on `created_at`); `bil.invoice`, `pay.payment` (yearly range on issue/occurred time); `kit.ticket_event`, `syn.device_command_log` (monthly); `rpt.processed_event` (daily, dropped). Partitioning a table later is a migration with a CR; primary keys then become `(id, <partition key>)`, which is why no design depends on `id` alone being the PK of those tables.

## 4. Backups vs retention

Retention is about the live database. Backups (point-in-time recovery, snapshots) keep deleted class O/E rows until the backup expires. Backup retention and restore tests are specified in D-09 (Wave C). A purge does not rewrite backups; a data-subject request is satisfied by anonymization in the live database plus backup expiry, which the privacy notice states.

## 5. Settings used

| Key | Default | Meaning |
|---|---|---|
| `retention.financial_years` | 6 | Years for class F; the value schema rejects anything below 6 |
| `retention.audit_years` | 6 | Years for class A; the value schema rejects anything below 6 |
| `training.retention_days` | 30 | Days training rows are kept after go-live before the purge (0–90) |

These are defined in `cfg.setting_definition` ([seed](seed.md)).
