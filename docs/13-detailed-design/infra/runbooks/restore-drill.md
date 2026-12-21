# Runbook: Database Restore Drill

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [backup-restore-dr](../backup-restore-dr.md), [observability](../observability.md), [non-functional](../../../04-requirements/non-functional.md), [retention-and-partitioning](../../data-model/retention-and-partitioning.md)

| Field | Value |
|---|---|
| Purpose | Prove that the prod database can be restored within RTO ≤ 4 h and RPO ≤ 5 min (NFR-DR-001); quarterly (NFR-DR-002) |
| Owner | Platform on-call engineer (performs); tech lead (reviews) |
| Environment | Restore **into staging** from a prod backup copy. Prod is never touched. |
| Triggered by | Calendar (first week of each quarter), AL-22, or after any change to the backup plan |
| Duration | ~3 h |

## Preconditions
- [ ] A change ticket is open; the staging owner is told that staging will be unavailable for about 3 h.
- [ ] The operator has the `Operator` permission set in staging and in the backup-vault account (read and copy only).
- [ ] The scrub job image (masks names, phones and e-mails) is available for the current schema version.
- [ ] The staging `migrate` task is at the same release as prod.

## Steps
Generic commands; `<…>` are placeholders. Do not paste account IDs or ARNs into tickets: use the snapshot name.

1. **Pick the restore point.** Note the time T (UTC) of the latest restorable point on prod:
   ```sh
   aws rds describe-db-instances --db-instance-identifier r1-prod-rds \
     --query 'DBInstances[0].LatestRestorableTime' --profile prod-readonly
   ```
   Record T and the clock time now (start of the RTO clock).
2. **Copy the backup to staging.** Share the latest snapshot copy from the backup vault with the staging account and copy it with the staging KMS key:
   ```sh
   aws backup start-copy-job --recovery-point-arn <recovery-point> \
     --source-backup-vault-name r1-backup-vault --destination-backup-vault-arn <staging-vault> \
     --iam-role-arn <copy-role> --profile backup-operator
   ```
   For a PITR drill, restore to time T with `restore-db-instance-to-point-in-time` in a recovery copy instead.
3. **Restore to a new instance**, `r1-staging-rds-drill-<yyyymmdd>`, in the staging data subnets and security group, with deletion protection on:
   ```sh
   aws rds restore-db-instance-from-db-snapshot --db-instance-identifier r1-staging-rds-drill-<yyyymmdd> \
     --db-snapshot-identifier <copied-snapshot> --db-subnet-group-name r1-staging-data \
     --vpc-security-group-ids <sg-rds> --multi-az --profile staging-operator
   aws rds wait db-instance-available --db-instance-identifier r1-staging-rds-drill-<yyyymmdd>
   ```
4. **Scrub before any human query.** Run the scrub task (`r1-staging-scrub`) against the drill instance and wait for it to exit 0.
5. **Re-apply purges.** Run the purge-replay job so that tenants purged after the backup are purged again ([retention-and-partitioning](../../data-model/retention-and-partitioning.md)).
6. **Integrity checks** (`r1-staging-drill-checks` task). It checks:
   - row counts per schema against the source snapshot's metrics (±0);
   - invoice sequence continuity per register series;
   - no orphan outbox rows;
   - RLS enabled on every tenant table;
   - the `aud` partition chain is complete;
   - the latest transaction timestamp. The difference to T is the measured RPO.
7. **Boot the app** against the drill instance: point a staging api task set at it through a temporary secret, then run the smoke suite (`./ci/smoke.sh staging`).
8. **Stop the RTO clock** when the smoke suite passes.

## Verification
- Measured RTO ≤ 4 h and measured RPO ≤ 5 min.
- All integrity checks and smoke tests pass.

## Rollback / clean-up
- Point staging back to `r1-staging-rds` (restore the original secret version).
- Snapshot the drill instance (`final-snapshot`, kept 7 days), then delete it.
- Delete the copied snapshot after 7 days.

## Evidence
- Fill the evidence record in [backup-restore-dr §6](../backup-restore-dr.md) under drill ID `DR-<yyyy>-Q<n>`, attach the check output and the smoke-run link, and link it to the quarter's quality report.
- A failed drill opens a P2 incident, and the drill is repeated within 30 days.
