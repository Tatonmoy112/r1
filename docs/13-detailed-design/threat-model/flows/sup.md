# Threat model — Platform support access (SUP)

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [threat model](../README.md), [abuse cases](../abuse-cases.md), [security-architecture](../../../07-architecture/security-architecture.md), [FR-PLT](../../../04-requirements/functional/FR-PLT.md), [rls-policies](../../data-model/rls-policies.md), [TC-PLT](../../test-cases/TC-PLT.md), [TC-SEC](../../test-cases/TC-SEC.md)

**FRs in scope:** FR-PLT-011, FR-IAM-012, FR-AUD-006, FR-CFG-003

Platform staff sign in to a separate realm with mandatory MFA (CR-C04). They have no standing access to tenant data: support requests a grant, the tenant owner approves it (or two platform approvers approve an emergency grant and the owner is notified at once), and support enters it for a limited time, read-only by default. Every action under a grant shows in the tenant's audit viewer and in the platform audit.

## Data flow

```mermaid
flowchart LR
  subgraph INET["Internet: untrusted"]
    P["Platform support browser"]
    O["Tenant owner browser"]
  end
  subgraph CLOUD["Cloud VPC: trusted"]
    PR["Platform realm with MFA"]
    GR["Grant service"]
    API["Tenant API under grant context"]
    DB[("Tenant data with RLS")]
    PA[("Platform audit")]
  end
  P -->|"login and MFA"| PR
  PR -->|"request grant"| GR
  O -->|"approve or revoke"| GR
  PR -->|"enter grant"| API
  API --> DB
  API --> PA
  GR --> PA
```

## Assets and entry points

- **Assets:** platform users and MFA factors (`plt.platform_user`, `plt.platform_mfa_factor`); platform sessions (`plt.platform_session`); support grants (`plt.support_access_grant`); tenant data reachable under a grant; both audit trails (`aud.audit_entry`, `aud.platform_audit_entry`).
- **Entry points:** `plt_login`, `plt_verifyMfa`, `plt_requestSupportAccess`, `plt_approveSupportAccess` (tenant side), `plt_approveEmergencySupportAccess`, `plt_enterSupportAccess`, `plt_revokeSupportAccess`, `plt_suspendTenant`, `aud_listPlatformAuditEntries`.

## Threats

| THR | STRIDE | Threat | Entry point / asset | L | I | Risk | Controls | Residual | Verified by |
|---|---|---|---|---|---|---|---|---|---|
| THR-SUP-01 | S | An attacker takes over a platform support account | `plt_login` · `plt_verifyMfa` | M | H | High | Separate platform realm (BR-IAM-016); MFA mandatory (BR-IAM-013); lockout on repeated failures | Medium: phishing-resistant factors are not required in R1 | TC-IAM-012-03, TC-IAM-012-04 |
| THR-SUP-02 | S | Support talks an owner into approving a broader or longer grant than needed | `plt_approveSupportAccess` | M | M | Medium | Grant shows requester, scope and expiry; owner can revoke at any time (`plt_revokeSupportAccess`); all grant activity visible to the owner (BR-AUD-008) | Medium: relies on the owner's judgement | TC-PLT-011-07, TC-PLT-011-05 |
| THR-SUP-03 | T | Support changes tenant data under a read-only grant | `plt_enterSupportAccess` · tenant writes | L | H | Medium | Read-only by default; writes need an explicit write grant (BR-PLT-012); configuration viewable only under an audited grant (BR-CFG-004) | Low | TC-PLT-011-03, TC-CFG-003-02 |
| THR-SUP-04 | R | Support denies having looked at or changed tenant data | `aud.platform_audit_entry` · `platform.support_access.approved` | M | M | Medium | Every action under a grant is written to the tenant audit and the platform audit with the grant ID (FR-AUD-006) | Low | TC-AUD-006-01, TC-AUD-006-02, TC-PLT-011-51 |
| THR-SUP-05 | I | Platform staff read tenant data without any grant | tenant API · RLS context | M | H | High | No standing access; tenant context only from an approved grant (BR-PLT-012, FR-PLT-011 AC-1) | Low | TC-PLT-011-01, TC-IAM-012-02 |
| THR-SUP-06 | I | A grant is used after expiry or beyond its branch scope | `plt_enterSupportAccess` · `plt.support_access_grant` | M | M | Medium | Expiry enforced per request (FR-PLT-011 AC-3); fresh MFA to enter; scope checked per request | Low | TC-PLT-011-04, TC-PLT-011-51 |
| THR-SUP-07 | D | A tenant is suspended by mistake or on purpose, stopping service | `plt_suspendTenant` · `platform.tenant.suspended` | L | H | Medium | Reason and valid state required; suspension never deletes data (BR-PLT-003); open sessions can settle in the grace window (BR-PLT-004) | Low | TC-PLT-002-05, TC-PLT-002-04, TC-PLT-002-03 |
| THR-SUP-08 | E | One insider uses emergency access alone | `plt_approveEmergencySupportAccess` | L | H | Medium | Two different platform approvers and immediate owner notification (BR-PLT-013) | Low | TC-PLT-011-06 |
| THR-SUP-09 | E | A platform account signs in to tenant admin | `iam_login` · tenant realm | L | H | Medium | Platform and tenant identities are separate realms (BR-IAM-016) | Low | TC-IAM-012-01 |
| THR-SUP-10 | E | A code path serves tenant requests through the RLS-bypassing platform role | `app_platform` database role | L | H | Medium | RLS enabled and forced on every tenant table (ADR-003); only the platform module may use the bypass pool; uses are audited | Low: tracked as R-353 | TC-NFR-SEC-001-53, TC-IAM-005-05 |
