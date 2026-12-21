# Template — Release Checklist

> Status: Baseline v1.3 · Lifecycle stage: 2 — Document · Related: [delivery-lifecycle](../delivery-lifecycle.md) (stage 9 Deploy), [dor-dod](../dor-dod.md), [deployment-and-infrastructure](../../07-architecture/deployment-and-infrastructure.md)

Release: `vX.Y.Z` · Scope: R? / hotfix · Date: YYYY-MM-DD · Release owner: role

## A. Before deploy (stage 8 complete)
- [ ] Release-level Definition of Done met ([dor-dod §2.3](../dor-dod.md#23-release-level))
- [ ] Traceability: all in-scope P0/P1 FRs *Verified*
- [ ] No open S1/S2 defects; S3/S4 triaged
- [ ] Security review, DAST, dependency and license scans done; findings closed or accepted (R-IDs)
- [ ] Performance results meet NFR targets (report link)
- [ ] Hardware lab certification for supported devices (printers, tablets, kiosk, edge-agent host)
- [ ] Release approval recorded in the [approval-log](../approval-log.md) (APR-ID)
- [ ] **R1 pilot only, if G-TAX / G-LEGAL confirm it is required [CR-007]:** registration or notification to NBR (VAT system in use, EFD/SDC status) and to the data-protection authority done; reference numbers recorded in the release record
- [ ] **R1 pilot only:** go-live gates signed: G-TAX (APR-003), G-LEGAL (APR-004), G-SITE (APR-005, with a completed [site-survey checklist](site-survey-checklist.md)), G-ACCT (APR-006)

## B. Compatibility
- [ ] DB migrations are expand/contract; old app/edge-agent versions keep working during rollout (NFR-UPG-002)
- [ ] Offline clients with queued commands from the previous version can still replay
- [ ] API and event contract changes versioned; generated client updated
- [ ] Edge-agent and device app update channels configured (staged rollout percentage)

## C. Deploy
- [ ] Backup taken and restore verified for this release's migrations
- [ ] Deploy to staging → smoke tests green
- [ ] Deploy to pilot tenant(s) via entitlements/feature flags → smoke tests green
- [ ] Deploy to production (outside trading peaks, NFR-AVL-002)
- [ ] Post-deploy health checks: API, worker, queues, WebSocket, outbox lag, sync backlog, print success rate

## D. Rollback readiness
- [ ] Rollback procedure rehearsed on staging for this release
- [ ] Rollback trigger criteria and decision owner defined
- [ ] Feature flags can disable new features without a redeploy

## E. Communication & support
- [ ] Release notes (EN; BN for client-facing changes) and changelog published
- [ ] Client staff informed and training material updated
- [ ] Support/on-call briefed; dashboards and alerts for new features active
- [ ] Hypercare period and owner defined

## F. After release (enter stage 10 — Maintain)
- [ ] Monitor for 24–72 h; incidents logged
- [ ] Release retrospective; improvements logged as new Plan items

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.3 | 2026-12-21 | CR-C38 NBR and data-protection regulator notification step | CR-007 / APR-009 |
