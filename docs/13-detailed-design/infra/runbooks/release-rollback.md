# Runbook: Release Rollback

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [ci-cd-pipeline](../ci-cd-pipeline.md), [release-checklist](../../../12-project-management/templates/release-checklist.md), [edge-agent-appliance](../edge-agent-appliance.md), [incident-response](incident-response.md), [observability](../observability.md)

| Field | Value |
|---|---|
| Purpose | Return production to the previous known-good release within 10 min, for cloud services, static bundles, edge agents and infrastructure |
| Owner | Release owner (decides); on-call engineer (executes) |
| Triggered by | A post-deploy watch breach (error rate, p95, outbox lag, sync backlog); AL-25 (agent update failures); AL-38 (unexpected `426`); AL-09 (deploy in a freeze window); an incident decision |

## Preconditions
- The previous release record (digests, migration list) is available from the [release checklist](../../../12-project-management/templates/release-checklist.md).
- **Schema compatibility:** expand/contract means release N-1 runs on release N's schema. If release N contained a **contract** step, do not roll back the application below the release that stopped using the old shape; fix forward instead.

## A. Cloud services (api, worker, admin, storefront, web-static)
1. Run `release.yml` with the input `rollback_to=<previous-version>`. It re-deploys the **previous signed digests**; nothing is rebuilt. It needs `prod` environment approval, and inside freeze windows `emergency=true` with the incident ID.
   ```sh
   gh workflow run release.yml -f rollback_to=v<previous> -f emergency=true -f incident=<id>
   ```
   Manual equivalent: `aws ecs update-service --cluster r1-prod --service <svc> --task-definition <previous-revision>` for each service.
2. ECS rolls out with minimum healthy 100 %. Watch until every service is steady (about 5–8 min).
3. **Migrations are not reversed.** The expanded schema stays. If the migration itself is faulty, apply a forward-fix migration through the normal pipeline. Restoring from backup is the last resort ([backup-restore-dr](../backup-restore-dr.md)).

## B. Ops / kiosk static bundles
Set `/ops/manifest.json` back to the previous version (part of the `web-static` rollback in A). Devices switch at their next safe point. To hold a branch, pin it to the version in the branch configuration.

## C. Edge agent release
1. In the platform admin console, **halt** the release: set its stage back to DRAFT, which stops new offers.
2. Agents that failed their health check have already rolled back automatically (`ROLLED_BACK`).
3. For agents running the bad version: promote the previous signed release as a new offer with `syn_scheduleAgentUpdate` (targeted at the affected branches). The agent installs it side by side under the normal install conditions.
4. Watch `sync.agent_update.failed` and the version distribution on the Releases dashboard.

## D. Infrastructure change
Revert the commit and apply through `infra.yml` (saved plan, environment approval). Stateful resources (RDS, buckets) are never replaced by a rollback: if a plan shows a replace or destroy, stop and escalate.

## Verification
- Error rate, p95 and outbox lag back to the pre-release baseline for 30 min.
- Synthetic checks green.
- For agents: no branch on the halted version, unless it is held on purpose.

## Evidence
- Release record updated with the rollback time, reason, incident ID and digests.
- The failed release is marked **withdrawn**: it cannot be re-promoted without a new rc.
- Post-incident review per [incident-response](incident-response.md).
