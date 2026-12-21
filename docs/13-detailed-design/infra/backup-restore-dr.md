# Backup, Restore & Disaster Recovery

> Status: Approved v1.0 (Wave C, APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [infra README](README.md), [deployment-and-infrastructure](../../07-architecture/deployment-and-infrastructure.md), [retention-and-partitioning](../data-model/retention-and-partitioning.md), [offline-sync-protocol](../sync/offline-sync-protocol.md), [ADR-015](../../11-adr/ADR-015-hosting-region.md), [restore-drill](runbooks/restore-drill.md), [region-failover](runbooks/region-failover.md)

## 1. Objectives

| Objective | Target | How it is met |
|---|---|---|
| RPO, single-AZ or instance failure | ~0 | RDS Multi-AZ synchronous standby; automatic failover in 1–2 min |
| RPO, data corruption or bad migration | ≤ 5 min (NFR-DR-001) | RDS PITR (transaction logs every 5 min) kept 14 days |
| RPO, region loss | ≤ 5 min (NFR-DR-001 v1.3, CR-007) | Cross-region automated-backup replication to ap-south-1 (continuous, PITR in the DR region), approved at APR-009; daily snapshot copies stay as a second line (≤ 24 h). Offline queues cover branch-side orders (§4) |
| RTO, cloud | ≤ 4 h (NFR-DR-001) | AZ failure: automatic. Corruption: PITR restore + cut-over in ≤ 2 h. Region loss: rebuild from IaC in ap-south-1 in ≤ 4 h ([region-failover](runbooks/region-failover.md)) |
| Branch continuity | Trading never stops | Branches switch to LAN_ONLY (or DEVICE_ONLY) for up to `offline.max_hours` (NFR-OFF-001) |

**Why the region RPO has two values.** RDS cross-region automated-backup replication keeps PITR in the destination region with minutes of lag, which meets the 5-min RPO. It costs more, so it is **recommended for prod from go-live** [Verify engine-version support for PostgreSQL 18 in ap-south-1 — E0 step, CR-C45].

**Cost note (CR-007, CR-C47) [Estimate]:** replication bills the copied transaction logs and backup storage in ap-south-1 plus inter-region transfer. At pilot size (one small Multi-AZ instance, a few GB of data) this is a small monthly line next to the instance cost; it is tracked in the cost dashboard and re-estimated before scaling beyond the pilot (R-310). If it is not available, daily snapshot copies give a 24 h data RPO.
- Orders taken by branches during a regional outage are not lost: they sit in agent and device queues until a cloud is reachable again (NFR-REL-001).
- Orders accepted by the cloud in the last minutes before a region failure can still be lost in the snapshot-copy-only case. **Decided at APR-009:** cross-region automated-backup replication is approved for prod from go-live, so this loss is limited to the replication lag (R-514, CR-C47).

## 2. What is backed up

| Data | Mechanism | Schedule | Retention | Cross-region |
|---|---|---|---|---|
| PostgreSQL (all schemas) | RDS automated backups + PITR | Continuous; daily snapshot window 20:00–21:00 UTC (02:00–03:00 BST, after trading) | PITR 14 days | Automated-backup replication to ap-south-1 (target), or daily copy |
| PostgreSQL | AWS Backup plan (snapshots) | Daily; monthly on the 1st | Daily 35 days; monthly 12 months | Copied to the **backup-vault account** in ap-south-1, vault lock in compliance mode |
| PostgreSQL logical export (financial and audit schemas) | `pg_dump` job (worker task, app_readonly) → `audit-cold` bucket, encrypted | Monthly | ≥ 6 years (Object Lock, NFR-AUD-001, Q-356) | Bucket replication |
| S3 `media` | Versioning + replication | Continuous | Non-current versions 30 days | CRR to ap-south-1 |
| S3 `exports` | None (regenerable) | — | 30 days lifecycle | — |
| S3 `audit-cold` | Object Lock (compliance) | Continuous | ≥ 6 years | CRR to ap-south-1 |
| S3 `agent-releases` | Versioning | Continuous | Indefinite (signed releases kept for rollback) | CRR |
| Valkey | AOF + daily snapshot | Daily | 7 days | Not copied: rebuildable. Queues are recreated from the outbox (`core.outbox_event` is the source of truth). |
| Secrets Manager | Replica secrets in ap-south-1 | Continuous | — | Yes (multi-region secrets) |
| KMS | Multi-Region keys for the data keys | — | — | Yes |
| Terraform state | S3 versioning + replication | Continuous | 90 days of versions | CRR |
| ECR images | Replication rule | On push | Last 50 releases | ap-south-1 |
| Edge agent | SQLite WAL on an encrypted disk; nightly local backup of the SQLite DB to a second partition; **cloud is the system of record** after sync | Nightly local | 7 days local | n/a (the cloud copy is the backup) |

Nothing tenant-specific is kept only in Valkey or only on an agent past its acknowledgement.

## 3. Restore types

| Scenario | Procedure | Target |
|---|---|---|
| Single row or tenant data error (operator mistake) | Restore PITR to a **new** instance (`r1-prod-rds-restore-<date>`), extract the rows with a reviewed SQL script, apply through an audited admin procedure. Never overwrite prod. | ≤ 4 h, ticketed |
| Bad migration or corruption | Stop writes (maintenance mode; branches continue in LAN_ONLY), PITR to just before the event, cut over the service connection to the restored instance, replay agent queues | ≤ 2 h |
| Region loss | [region-failover](runbooks/region-failover.md) | ≤ 4 h |
| Agent loss | [edge-agent-replacement](runbooks/edge-agent-replacement.md); no cloud restore needed | ≤ 30 min (hardware-lab E6) |

**Tenant purge interaction.** Restores can bring back data of tenants purged after the backup was taken. A restored instance used for cut-over must re-run the purge log (`plt` purge records) before it serves traffic ([retention-and-partitioning](../data-model/retention-and-partitioning.md)).

## 4. Region failure: branch behaviour

```mermaid
sequenceDiagram
  autonumber
  participant B as Branch (agent + devices)
  participant P as Primary region (ap-southeast-1)
  participant DR as DR region (ap-south-1)
  participant O as On-call
  P--xB: unreachable
  B->>B: LAN_ONLY after detection, orders, KDS, printing and cash continue
  O->>O: AL-21 page, declare DR incident at T+15 min if not recovering
  O->>DR: apply DR stacks, restore DB from replicated backup
  O->>DR: verify, switch DNS (Cloudflare origin) to DR ALB
  B->>DR: reconnect (same hostnames), replay upstream queue
  DR-->>B: accept / reject per command, numbering reconciled
  O->>O: compare replayed orders with agent records (AL-10)
```

- Branches do not need to know which region serves them; hostnames stay the same.
- The `edge.` DNS zone in Route 53 is a global service. If Route 53 itself is impaired, agents keep their existing certificates, which are valid for at least 14 days, and LAN DNS overrides apply.
- Device tokens and agent certificates stay valid, because the signing key sets are multi-region secrets.
- If the restored data is older than an agent's last acknowledged watermark, the agent re-uploads commands from its event log. Idempotency keys make the replay safe (NFR-REL-002).

## 5. Restore drills (NFR-DR-002)

| Item | Rule |
|---|---|
| Frequency | Quarterly in staging using a **prod snapshot copy** (masked by a scrub job before any human access); a monthly automated restore smoke in dev |
| Procedure | [restore-drill](runbooks/restore-drill.md) |
| Success criteria | Restore completes within the RTO; integrity checks pass (row counts per schema vs. source, invoice sequence continuity, outbox consistent, RLS enabled on every tenant table); the app boots against the restored DB and smoke tests pass; measured RPO ≤ 5 min |
| Region drill | Twice a year, a game-day restore into ap-south-1 from the backup-vault account, with no production traffic switch |
| Evidence | §6 record, attached to the quarter's quality report and linked from AL-22 |

## 6. Evidence record (template)

| Field | Value |
|---|---|
| Drill ID / date / environment | `DR-<yyyy>-Q<n>` / … / staging |
| Backup source and timestamp | Snapshot ARN or PITR time (no account IDs in shared documents) |
| Restore started / completed | … / … (elapsed = measured RTO) |
| Latest transaction in restore vs. source | … (difference = measured RPO) |
| Integrity checks | Pass/fail per check in §5 |
| Smoke tests | Run link |
| Issues and follow-ups | Ticket links |
| Performed by / reviewed by | Names |
