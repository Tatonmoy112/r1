# Threat model — Staff authentication, PIN and approvals (AUTH)

> Status: Approved v1.0 (Wave C, APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [threat model](../README.md), [abuse cases](../abuse-cases.md), [security-architecture](../../../07-architecture/security-architecture.md), [ADR-012](../../../11-adr/ADR-012-authentication-devices-pin.md), [FR-IAM](../../../04-requirements/functional/FR-IAM.md), [TC-IAM](../../test-cases/TC-IAM.md), [TC-SEC](../../test-cases/TC-SEC.md)

**FRs in scope:** FR-IAM-001, FR-IAM-002, FR-IAM-003, FR-IAM-004, FR-IAM-005, FR-IAM-006, FR-IAM-007, FR-IAM-008, FR-IAM-009, FR-IAM-013, FR-AUD-003

Back-office users sign in with a password to an HttpOnly session cookie with CSRF protection. Floor staff use a PIN on a paired device. Sensitive actions need an approval token from a second user, single-use and bound to the command. Roles and branch scopes decide every permission check.

## Data flow

```mermaid
flowchart LR
  subgraph INET["Internet: untrusted"]
    B["Admin browser"]
    ATK["Attacker"]
  end
  subgraph LAN["Branch LAN: semi-trusted"]
    D["Paired device with PIN pad"]
  end
  subgraph CLOUD["Cloud VPC: trusted"]
    AUTH["Auth and permission guard"]
    DB[("iam schema with RLS")]
  end
  B -->|"password, session cookie, CSRF token"| AUTH
  ATK -.->|"credential stuffing, CSRF"| AUTH
  D -->|"PIN session, approval token"| AUTH
  AUTH --> DB
```

## Assets and entry points

- **Assets:** password and PIN credentials (`iam.password_credential`, `iam.pin_credential`); sessions (`iam.staff_session`, `iam.device_user_session`); approval tokens (`iam.approval`); reset tokens (`iam.user_action_token`); roles and assignments (`iam.role_permission`).
- **Entry points:** `iam_login`, `iam_requestPasswordReset`, `iam_completePasswordReset`, `iam_startDeviceUserSession`, `iam_createApproval`, `iam_setRolePermissions`, `iam_assignRole`, `iam_revokeUserSessions`, `iam_resetPin`, `iam_signOutEverywhere`.

## Threats

| THR | STRIDE | Threat | Entry point / asset | L | I | Risk | Controls | Residual | Verified by |
|---|---|---|---|---|---|---|---|---|---|
| THR-AUTH-01 | S | Credential stuffing against admin login | `iam_login` | H | H | High | Lockout after five failures (BR-IAM-011); 10 logins per minute per IP (NFR-SEC-006); generic errors (BR-IAM-001); Argon2id (NFR-SEC-005); TOTP MFA mandatory for OWNER and ORG_ADMIN from R1, recovery codes single-use, 5 wrong codes void the challenge (FR-IAM-009, BR-IAM-013, CR-007) | Low: a stuffed password alone no longer opens an OWNER or ORG_ADMIN session; other admin users keep lockout, rate limits and least privilege | TC-IAM-007-03, TC-IAM-001-02, TC-NFR-SEC-006-01, TC-IAM-009-01, TC-IAM-009-09 |
| THR-AUTH-02 | S | Account enumeration through login or password reset | `iam_requestPasswordReset` | M | L | Low | Same answer and similar timing for known and unknown accounts (BR-IAM-001); reset throttling (NFR-SEC-006) | Low | TC-NFR-SEC-006-52, TC-IAM-001-02 |
| THR-AUTH-03 | S | A reset token is reused or used after expiry | `iam_completePasswordReset` · `iam.user_action_token` | L | H | Medium | Single-use expiring tokens; a completed reset ends all sessions (FR-IAM-007) | Low | TC-IAM-007-04, TC-IAM-007-02 |
| THR-AUTH-04 | S | A deactivated user's sessions keep working | `iam_revokeUserSessions` · `iam.session.revoked` | M | M | Medium | Deactivation revokes all sessions (BR-IAM-012); devices end them within 60 s online or at next sync (FR-IAM-008) | Low | TC-IAM-008-02, TC-IAM-008-03 |
| THR-AUTH-05 | T | An approval token is replayed or used for a different amount or action | `iam_createApproval` · `iam.approval` | M | H | High | Single-use token bound to the command hash, 60 s lifetime (BR-IAM-010) | Low | TC-IAM-006-03 |
| THR-AUTH-06 | T | Cross-site request forgery changes settings or roles with an owner's cookie | `iam_assignRole` · `cfg_setTenantSetting` | M | H | High | SameSite cookie plus double-submit CSRF token (NFR-SEC-002, BR-IAM-002) | Low | TC-NFR-SEC-002-51 |
| THR-AUTH-07 | R | A user denies a role change or an approval they gave | `iam.role_assignment.changed` · `iam.approval.recorded` | L | M | Low | Audit with actor and approver (FR-AUD-001); reason codes (BR-AUD-005) | Low | TC-AUD-001-01, TC-IAM-006-01 |
| THR-AUTH-08 | I | A session cookie is stolen through script injection | session cookie | M | H | High | HttpOnly Secure cookies (BR-IAM-002); CSP and output encoding (NFR-SEC-002) | Low | TC-IAM-001-01, TC-NFR-SEC-002-52 |
| THR-AUTH-09 | I | Passwords, PINs or tokens are written to logs or audit entries | `aud.audit_entry` · logs | L | H | Medium | Secrets never written to audit (BR-AUD-003); log redaction | Low | TC-AUD-001-03, TC-NFR-SEC-005-01 |
| THR-AUTH-10 | D | Someone locks staff out on purpose with wrong PINs or passwords during service | `iam_startDeviceUserSession` · `iam_login` | M | M | Medium | PIN lock is per user per device for five minutes (BR-IAM-004); manager alert `iam.device_pin.locked_out`; manager can reset (`iam_resetPin`) | Medium: lockout is the chosen trade-off against guessing | TC-IAM-002-02, TC-IAM-007-03 |
| THR-AUTH-11 | E | A custom role grants permissions its creator does not hold | `iam_setRolePermissions` · `iam_assignRole` | M | H | High | A user cannot grant a permission or scope they do not hold (BR-IAM-006); `iam.role.changed` audited | Low | TC-IAM-003-03 |
| THR-AUTH-12 | E | A branch-scoped manager acts on another branch | any scoped operation | M | H | High | Scopes resolved to branch IDs at authorization time (BR-ORG-014); effective permissions per scope (BR-IAM-005) | Low | TC-IAM-004-01, TC-IAM-004-03 |
| THR-AUTH-13 | E | An endpoint ships without a declared permission | API contract | L | H | Medium | Endpoints without `x-permission` fail closed and fail the build (BR-IAM-008) | Low | TC-IAM-005-01, TC-IAM-003-06 |
