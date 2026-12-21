# Runbook: Region Failover (ap-southeast-1 → ap-south-1)

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [backup-restore-dr](../backup-restore-dr.md), [terraform-module-map](../terraform-module-map.md), [network-and-runtime](../network-and-runtime.md), [ADR-015](../../../11-adr/ADR-015-hosting-region.md), [incident-response](incident-response.md)

| Field | Value |
|---|---|
| Purpose | Restore cloud service in the DR region within RTO ≤ 4 h (NFR-DR-001) when the primary region is unusable |
| Owner | Incident commander (decides); platform on-call (executes); tech lead (approves the DNS switch) |
| Triggered by | AL-21 (primary unhealthy > 15 min) plus AWS Health confirming a regional event, and no recovery estimate under 2 h |
| Branch impact | Branches run LAN_ONLY or DEVICE_ONLY throughout and keep trading (NFR-OFF-001) |

## Decision (T+15 min to T+30 min)
- Declare a **DR incident** ([incident-response](incident-response.md)), SEV-1.
- **Fail over** if the AWS estimate is above 2 h, or unknown at T+30 min.
- **Wait** if recovery is expected sooner: branches are safe offline, and a failover adds a later fail-back.
- Tell tenants: "Cloud services are degraded; your branch continues offline."

## Preconditions (checked quarterly in the region drill)
- [ ] The DR stacks (`stacks/prod-dr/*`) exist in the repository with `primary_region = ap-south-1`. The network and data stacks may already be pre-applied (warm standby of VPC only).
- [ ] ECR replication to ap-south-1 holds the current release digests.
- [ ] Multi-region secrets and KMS keys are replicated.
- [ ] Cross-region automated backups or snapshot copies are current (AL-20 green).
- [ ] The DR deploy role is assumable via OIDC from the `prod-dr` environment.

## Steps
1. **Freeze.** Set maintenance mode in the Cloudflare edge rule, which serves a static "branches continue offline" page to guests. Stop the CI release workflows.
2. **Apply infrastructure** in ap-south-1, in order:
   ```sh
   tofu -chdir=infra/stacks/prod-dr/network apply
   tofu -chdir=infra/stacks/prod-dr/data apply -var restore_from=<latest-replicated-recovery-point>
   tofu -chdir=infra/stacks/prod-dr/runtime apply -var image_digests_file=release/<current>.json
   tofu -chdir=infra/stacks/prod-dr/observability apply
   ```
   The data stack restores RDS from the replicated automated backup (PITR to the latest time) or the latest snapshot copy, and creates Valkey empty.
3. **Purge replay and checks.** Run the purge-replay job and the integrity checks from the [restore-drill](restore-drill.md) step 6. Record the latest transaction time: this is the region RPO.
4. **Smoke test** directly against the DR ALB (temporary hostname): `./ci/smoke.sh prod-dr`.
5. **Switch traffic.** With the tech lead's approval, change the Cloudflare origin for `api.`, `app.` and the storefront hosts to the DR ALB, and update the WAF origin-header secret in the DR region. The `edge.` Route 53 zone is global, so agent records need no change.
6. **Lift maintenance mode.** Agents and devices reconnect and replay their queues. Watch AL-10, AL-17 and AL-27.
7. **Reconcile.** Compare the cloud orders with the agent-reported accepted orders per branch (the AL-10 reconciliation job). Any order missing because it was accepted in the cloud after the restore point is listed per tenant, and support contacts the branches.

## Verification
- Synthetic checks green for 30 min.
- All branches back ONLINE with replays complete.
- Error rate under 1 %.
- RTO (declaration → traffic on DR) ≤ 4 h is recorded.

## Rollback / fail-back
- **If DR validation fails before the DNS switch:** keep branches offline, fix forward, and re-run from step 2.
- **Fail-back** to ap-southeast-1 is planned, outside trading hours, once the primary region is stable:
  1. take a fresh snapshot in DR;
  2. restore it in the primary region;
  3. run the same steps in reverse, with maintenance mode during the switch (≤ 30 min, branches offline).

## Evidence
Incident record including the timeline (declaration, infra applied, smoke pass, DNS switch, replay complete), measured RPO and RTO, the reconciliation output and a post-incident review within 5 working days.
