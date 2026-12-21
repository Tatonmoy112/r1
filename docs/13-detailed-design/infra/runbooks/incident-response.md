# Runbook: Incident Response

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [observability](../observability.md), [release-rollback](release-rollback.md), [region-failover](region-failover.md), [security-architecture](../../../07-architecture/security-architecture.md), [delivery-lifecycle](../../../12-project-management/delivery-lifecycle.md)

| Field | Value |
|---|---|
| Purpose | One way to run every production incident, from page to post-incident review |
| Owner | On-call engineer (first responder); incident commander (IC, for SEV-1/2) |
| Triggered by | Any P1/P2 alert in the [alert catalog](../observability.md), a tenant report, or a security finding |

## Severity

| SEV | Definition | Examples | Response |
|---|---|---|---|
| SEV-1 | Ordering or payment unavailable for multiple tenants; data loss or duplicate money (NFR-REL-001/002); suspected cross-tenant data exposure; region down | AL-08, AL-10, AL-12, AL-21, AL-30, AL-31 | IC named in 15 min; status update every 30 min; tenants told within 1 h |
| SEV-2 | Degraded for many tenants, or down for one branch with no workaround | AL-02 fast burn, AL-11, AL-14 (payments), AL-15 > 2 h | Updates every hour |
| SEV-3 | Limited impact, with a workaround | Most P3 alerts | Handle in working hours |

## Steps
1. **Acknowledge** the page (within 15 min for P1). Open the incident channel `#inc-<yyyymmdd>-<short-name>` and an incident record.
2. **Assess.** Use the dashboard linked from the alert. Ask: which tenants and branches? Is it since a release (the `release` label)? Are branches safe offline?
3. **Set the severity**, and name an IC for SEV-1/2. The IC coordinates; the on-call engineer works the problem.
4. **Mitigate first:**

   | Cause | Mitigation |
   |---|---|
   | Recent release | Roll back ([release-rollback](release-rollback.md)) |
   | Capacity | Scale ECS out (`aws ecs update-service --desired-count <n>`) or scale RDS up (Multi-AZ failover adds 1–2 min) |
   | Abusive traffic | Tighten the WAF rate rule |
   | Bad integration | Disable it by feature flag or entitlement |
   | Region | [region-failover](region-failover.md) |

5. **Security incidents** (AL-30, AL-31, leaked credentials, suspected breach):
   - preserve evidence (snapshot the logs; do not delete resources);
   - rotate the affected secrets ([key-and-secret-rotation](key-and-secret-rotation.md));
   - involve the security owner;
   - assess the notification duty for affected tenants and customers under the applicable data-protection rules (G-LEGAL).
6. **Communicate.** Post a tenant-facing status (in-app banner and e-mail to tenant admins) for SEV-1/2. Branch staff are told that branches continue offline where that applies.
7. **Resolve.** The alert has cleared for 30 min and the impact has ended. Record the time to detect, acknowledge, mitigate and resolve.
8. **Data repair**, if any (missing or duplicate orders, payments): use audited admin procedures only, never ad-hoc SQL in prod. Every change goes through the audit log (NFR-AUD-001).

## Verification
- Alert cleared.
- The SLO burn back under 1×.
- For data incidents: the reconciliation re-run (AL-10 and AL-12 jobs) shows zero differences.

## Rollback
Each mitigation has its own rollback: redeploy the newer digest, scale back in, relax the WAF rule after 24 h quiet.

## Evidence and follow-up
- **Incident record:** timeline, impact (tenants, branches, orders), root cause, actions.
- **Post-incident review:** within 5 working days for SEV-1/2. It is blameless and its actions are tracked as tickets with owners.
- **Lifecycle:** review actions that change the baseline go through change control (lifecycle stages 7 Correct and 8 Verify).
