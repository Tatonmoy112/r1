# FR-IAM — Identity & Access

> Status: Baseline v1.3 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [permissions-matrix](../permissions-matrix.md) · [stakeholders-and-roles](../../03-business-domain/stakeholders-and-roles.md) · [security-architecture](../../07-architecture/security-architecture.md) · [ADR-012](../../11-adr/ADR-012-authentication-devices-pin.md) · [FR-EMP](FR-EMP.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | **Identity & Access** (Workforce sub-area in [FR-EMP](FR-EMP.md)) |
| Owns | User (staff), PlatformUser, StaffProfile, Credential (password hash, PIN hash), Role, RoleTemplate, Permission (catalog), RoleAssignment (role + scope), Session, DeviceCredential, Approval (override record), CustomerIdentity (R2 OTP), LoginAttempt |
| Depends on | Platform (tenant state, support grants), Organization (brands, branches, devices), Notifications (password reset, OTP) |
| Out of scope | HR records, payroll (out of scope; see [scope](../../01-overview/scope-and-mvp.md#out-of-scope)) |

**Authorization model [Proposed]:**
- RBAC with **scoped role assignments**: a user holds role R at scope S, where S is the tenant, a brand, a set of branches, or (R4) a branch group.
- A permission check is `can(user, permission, resource.branchId)`. It runs **server-side on every command and query** (FR-IAM-005). UI hiding is cosmetic only.
- Platform users are a separate population and have no tenant roles.
- Permission names follow `<context>.<resource>.<action>`. Defaults per role are in the [permissions-matrix](../permissions-matrix.md).

## 2. Requirements

### FR-IAM-001 — Staff sign in to admin web with email or phone + password
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want to sign in to the back office securely from a browser.
- **Details:**
  - Login identifier: email or phone (normalised E.164), unique within the tenant.
  - On success, an HttpOnly, Secure, SameSite session cookie is issued with CSRF protection ([ADR-012](../../11-adr/ADR-012-authentication-devices-pin.md)). Permissions are **never** stored in a client-readable cookie (finding from the [reference analysis](../../02-analysis/components-reference-analysis.md)).
  - Error messages are generic (no user enumeration).
  - Tenant resolution comes from the admin subdomain or the login form's tenant code.
- **Acceptance criteria:**
  - AC-1: Given valid credentials, then the session cookie is set with HttpOnly, Secure and SameSite=Lax/Strict, and `document.cookie` can't read it.
  - AC-2: Given a wrong password or an unknown user, then the same message "Invalid credentials" appears with similar response timing.
  - AC-3: Given a deactivated user, then login fails with the same generic message and an audit entry is written.
  - AC-4: Given the tenant is SUSPENDED, then login succeeds in read-only mode (FR-PLT-002).
- **Business rules:** BR-IAM-001, BR-IAM-002
- **Depends on:** NFR-SEC-005, FR-AUD-001

### FR-IAM-002 — Staff sign in / switch user on a registered shared device with a personal PIN
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER sharing a POS terminal, I want to unlock it with my 4–6 digit PIN, so that every action is attributed to me.
- **Details:**
  - PIN login works only on ACTIVE registered devices (device credential + PIN = two factors).
  - PIN: 4–6 digits, unique per user, not unique across users ([Open Q-170]: per-branch uniqueness).
  - Stored as a slow salted hash. Offline verification uses the cached verifier (FR-SYN-001).
  - 5 failed attempts lock that user on that device for 5 min and alert the manager.
  - **Lost or stolen device [CR-007]:** revoking a device (FR-ORG-009) forces a PIN reset for every user whose verifier was cached on it; the old PIN stops working on every device of the tenant (BR-IAM-018).
  - Users who can approve sensitive actions use a PIN of **at least 6 digits** (BR-IAM-019, FR-IAM-006).
  - Auto-lock after `device.auto_lock_minutes` of inactivity. Switching user keeps the current order on screen only if the setting allows it.
- **Acceptance criteria:**
  - AC-1: Given the POS is locked, when cashier A enters their PIN, then the POS unlocks as A and subsequent orders record A.
  - AC-2: Given 5 wrong PINs, then that user is locked on the device and the manager is notified.
  - AC-3: Given LAN_ONLY, when a PIN is entered, then it is verified locally against the cached verifier.
  - AC-4: Given a user without any role on this branch, then the PIN is rejected.
  - AC-5: Given a waiter tablet revoked as lost, then every user whose verifier was cached on it must set a new PIN at their next device sign-in, and their old PIN is refused on every other device (`PIN_CHANGE_REQUIRED`).
- **Business rules:** BR-IAM-003, BR-IAM-004, BR-IAM-018
- **Depends on:** FR-ORG-007, FR-SYN-001, FR-POS-015

### FR-IAM-003 — Role templates per business type plus custom roles with granular permissions
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER of a small café, I want to give myself and one staff member several roles; as a large restaurant, I want separate custom roles.
- **Details:**
  - The platform maintains role templates (OWNER, ORG_ADMIN, BRANCH_MANAGER, SUPERVISOR, CASHIER, WAITER, HOST, KITCHEN_MANAGER, KITCHEN_STAFF, BARTENDER, EXPO, PACKER, DISPATCHER, RIDER, INVENTORY_MANAGER, STOREKEEPER, PURCHASER, ACCOUNTANT, MARKETING_MANAGER, HR_MANAGER, AUDITOR).
  - Tenants copy templates into tenant roles and may create custom roles from the permission catalog.
  - The permission catalog is code-defined and versioned. New permissions default to OFF for custom roles and ON for templates only where specified.
  - Users may hold several roles; their effective permissions are the union.
  - Constraint: OWNER can't be deleted. Users can't grant permissions they don't hold themselves (BR-IAM-006).
- **Acceptance criteria:**
  - AC-1: Given the CASUAL_DINING template, then the default roles exist with matrix permissions.
  - AC-2: Given a custom role "Senior Cashier" with `pricing.discount.apply_above_limit`, then its holders can approve discounts.
  - AC-3: Given an ORG_ADMIN without `payments.refund.approve`, when creating a role that contains it, then `CANNOT_GRANT_UNHELD_PERMISSION`.
- **Business rules:** BR-IAM-005, BR-IAM-006
- **Depends on:** FR-CFG-010

### FR-IAM-004 — Role assignments scoped to tenant, brand or specific branches
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want a branch manager to manage only their branch.
- **Details:**
  - RoleAssignment(user, role, scopeType ∈ {TENANT, BRAND, BRANCHES}, scopeIds[]).
  - Authorization resolves permission ∧ scope.
  - Queries are automatically filtered to scope (BR-IAM-007), and RLS adds a defense in depth by tenant.
- **Acceptance criteria:**
  - AC-1: Given a BRANCH_MANAGER scoped to Branch A, when they request Branch B's orders or settings, then `PERMISSION_DENIED`, and Branch B data is absent from list endpoints.
  - AC-2: Given a user with CASHIER at Branches A and B, then their PIN works on devices of A and B only.
- **Business rules:** BR-IAM-007
- **Depends on:** FR-IAM-005, NFR-SEC-001

### FR-IAM-005 — All permissions enforced server-side on every command and query
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want security that can't be bypassed by calling the API directly.
- **Details:**
  - A central authorization guard runs on every endpoint and WebSocket subscription. Endpoints declare their required permission; an undeclared endpoint fails closed (build/test check).
  - Resource-level checks (branch, ownership) happen in the application service.
  - Denials return 403 and are logged; repeated denials are flagged.
- **Acceptance criteria:**
  - AC-1: Given an endpoint without a declared permission, then the automated architecture test fails the build.
  - AC-2: Given a WAITER's token, when they call the refund API directly, then 403 and an audit/security log entry.
  - AC-3: Given a realtime subscription to another branch's room, then it is refused.
- **Business rules:** BR-IAM-008
- **Depends on:** NFR-SEC-002, FR-AUD-001

### FR-IAM-006 — Manager override: a sensitive action is authorized by another user's PIN/credentials with a reason
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want my supervisor to approve a large discount on my screen without logging me out.
- **Details:**
  - When a command returns `APPROVAL_REQUIRED` (with the needed permission), the UI prompts for an approver PIN (on a device) or password (web), plus a reason.
  - The command is retried with an `approval` block: approver ID, verification proof, reason.
  - The server checks that the approver holds the permission in scope and isn't the requester (BR-IAM-009). **Exception [Confirmed Q-104]:** an OWNER or BRANCH_MANAGER may approve their own sensitive action by default (small restaurants often have one manager on shift), controlled by `approvals.self_approval_allowed` (FR-CFG-008). Each self-approval is audited, flagged `self_approved` and listed in the daily exceptions report (FR-RPT). The tenant can switch the exception off to enforce SoD-1 strictly.
  - An Approval record is linked to the action and audited. It is single-use and bound to the exact command hash.
- **Acceptance criteria:**
  - AC-1: Given a 20% discount requiring approval, when the SUPERVISOR enters their PIN and the reason "Regular customer", then the discount is applied and the audit lists the cashier as actor and the supervisor as approver.
  - AC-2: Given the approver is the same user as the requester and that user is not an OWNER or BRANCH_MANAGER (or the tenant has switched self-approval off), then `SELF_APPROVAL_NOT_ALLOWED`.
  - AC-3: Given an approval token reused for a different command, then it is rejected.
  - AC-4: Given LAN_ONLY, then the approval is verified locally (cached verifier) and re-verified on sync.
  - AC-5: Given a BRANCH_MANAGER on a shift alone applies a 25% discount above the cashier limit, then they may approve it with their own PIN and a reason; the approval is flagged `self_approved` and appears in the next daily exceptions report.
  - AC-6: Given a user who holds `iam.override.grant` or any permission an approval can be asked for, when they set or are given a PIN shorter than 6 digits, then it is refused with `PIN_TOO_SHORT_FOR_APPROVER`; a user who gains such a role with a shorter PIN must set a 6-digit PIN at the next device sign-in (CR-007).
- **Business rules:** BR-IAM-009, BR-IAM-010, BR-IAM-019
- **Depends on:** FR-AUD-003, FR-SYN-001

### FR-IAM-007 — Password policy, reset via verified channel, lockout after failed attempts
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want strong passwords and a safe reset process.
- **Details:**
  - Password: minimum 10 characters, checked against a common-password list, no forced periodic rotation (NIST-aligned).
  - Reset: single-use link or OTP to verified email/phone, valid 30 min. All sessions are revoked after a reset.
  - Lockout: 5 failures → 15-minute lock with exponential backoff; the owner is notified for owner accounts.
- **Acceptance criteria:**
  - AC-1: Given the password "password123", then it is rejected as too common.
  - AC-2: Given a reset completed, then existing sessions are invalidated.
  - AC-3: Given 5 failed logins, then the account is locked for 15 minutes.
- **Business rules:** BR-IAM-011
- **Depends on:** NFR-SEC-005, FR-NTF-003

### FR-IAM-008 — Session expiry, idle auto-lock on devices, revoke sessions
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want sessions to expire and to be able to log someone out everywhere.
- **Details:**
  - Admin web session: idle timeout 30 min, absolute timeout 12 h (configurable within bounds).
  - Device: device credential long-lived (rotated every 30 days); user PIN session idle-locked after `device.auto_lock_minutes` (default 2 for POS).
  - "Sign out everywhere" per user; deactivating a user revokes all their sessions immediately.
- **Acceptance criteria:**
  - AC-1: Given an admin session idle for 31 min, then the next request returns 401 and the UI redirects to login.
  - AC-2: Given a user deactivated, then their active device sessions end within 60 s (online) or at the next sync (offline).
- **Business rules:** BR-IAM-012
- **Depends on:** FR-ORG-009

### FR-IAM-009 — Multi-factor authentication for tenant owners and platform users
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want MFA on my account, because it controls money and data.
- **Details [CR-007, CR-C51]:**
  - **Mandatory in R1** for OWNER and ORG_ADMIN, and for platform users (FR-IAM-012). Any other admin-web user may enrol voluntarily; once enrolled, MFA is always asked.
  - Factor: TOTP authenticator app (RFC 6238, 6 digits, 30 s, ±1 step), plus **10 single-use recovery codes** shown once at enrolment. SMS OTP is not offered in R1 (Q-171, answered with Q-310); R2 may add it.
  - Login: password first (FR-IAM-001); if MFA is enrolled the server returns a short-lived challenge (5 min) instead of a session, and the session cookie is set only after a valid code. Five wrong codes void the challenge and count towards the account lockout (FR-IAM-007).
  - A mandatory user without MFA gets an **enrolment-only session**: every other operation returns `MFA_ENROLMENT_REQUIRED` until the factor is confirmed.
  - Lost authenticator: sign in with a recovery code, then re-enrol. An OWNER resets another user's MFA (`iam.user.reset_mfa`, reason). A sole OWNER without a factor or codes is recovered by platform support under the emergency path of FR-PLT-011 (second platform approver, owner notified).
  - The TOTP seed is stored encrypted (KMS envelope); recovery codes are stored as slow hashes. Enrolment, use of a recovery code and resets are audited and notify the user.
- **Acceptance criteria:**
  - AC-1: Given an OWNER with MFA enrolled and a correct password, then no session is issued until a valid TOTP code or an unused recovery code is entered; a wrong code returns the generic `UNAUTHENTICATED`.
  - AC-2: Given an ORG_ADMIN without MFA, when they sign in, then they get an enrolment-only session; every other operation returns `MFA_ENROLMENT_REQUIRED` until they confirm a TOTP code and receive 10 recovery codes.
  - AC-3: Given a recovery code used once, then it is refused the second time; regenerating the codes (with a valid TOTP code) invalidates all earlier codes.
  - AC-4: Given an OWNER resets the MFA of an ORG_ADMIN with a reason, then that user's factor and recovery codes are removed, all their sessions end and they must enrol at the next sign-in; a user cannot reset their own MFA (`MFA_SELF_RESET_NOT_ALLOWED`).
  - AC-5: Given five wrong codes on one login challenge, then the challenge is void (`MFA_CHALLENGE_EXPIRED` on the next attempt) and the failures count towards the FR-IAM-007 lockout.
- **Business rules:** BR-IAM-013, BR-IAM-020
- **Depends on:** FR-IAM-001, FR-IAM-007, FR-AUD-001

### FR-IAM-010 — Customer accounts via phone OTP (online, QR)
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want to log in with my phone number and an SMS code.
- **Details:**
  - Customer identity is per tenant (Q-167 applies to customers too).
  - OTP: 6 digits, valid 5 min, max 3 verify attempts, max N sends per hour per phone/IP (NFR-SEC-006).
  - Long-lived customer session on the storefront (refresh token, HttpOnly).
- **Acceptance criteria:**
  - AC-1: Given an OTP entered within 5 min, then the customer is logged in and linked to their profile (FR-CUS-001).
  - AC-2: Given 4 wrong attempts, then the OTP is invalidated.
- **Business rules:** BR-IAM-014
- **Depends on:** FR-NTF-002, FR-CUS-001

### FR-IAM-011 — Guest customers identified optionally by name/phone without an account
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER at a table, I want to order without signing up.
- **Details:**
  - The QR guest is identified by the dining-session token plus a random guest key per browser (FR-QR-005). An optional nickname is shown to the table group.
  - Takeaway/phone guests: optional name and phone stored on the order.
  - No account is created unless the guest explicitly opts in (R2).
- **Acceptance criteria:**
  - AC-1: Given a guest without a phone, then they can order by QR in an OPEN session.
  - AC-2: Given a takeaway order with a phone number, then the phone is stored on the order with purpose "order contact" only (consent, FR-CUS-008).
- **Business rules:** BR-IAM-015
- **Depends on:** FR-QR-005, FR-CUS-008

### FR-IAM-012 — Platform users (super admin, support, finance) separated from tenant users
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a PLATFORM_SUPER_ADMIN, I want platform staff accounts managed separately, so that they can never accidentally act as tenant users.
- **Details:**
  - Separate user store and login domain (platform console). Roles: PLATFORM_SUPER_ADMIN, PLATFORM_SUPPORT, PLATFORM_FINANCE.
  - MFA (TOTP) mandatory for every platform user from R1 [Confirmed CR-003]; tenant OWNER and ORG_ADMIN also use MFA from R1 (FR-IAM-009, CR-007).
  - No tenant data access without a support grant (FR-PLT-011).
  - A PLATFORM_SUPER_ADMIN lists, invites, changes the role of, resets the MFA of, deactivates and signs out platform users (`platform.user.manage`, audited; CR-005). Nobody acts on their own account, and the last active PLATFORM_SUPER_ADMIN cannot be demoted or deactivated.
- **Acceptance criteria:**
  - AC-1: Given a platform user, when they try to log into a tenant admin, then it fails (different realm).
  - AC-2: Given PLATFORM_SUPPORT without a grant, when requesting tenant data, then `PERMISSION_DENIED`.
- **Business rules:** BR-IAM-013, BR-IAM-016
- **Depends on:** FR-PLT-011

### FR-IAM-013 — Staff profile (employee code, contact, branch assignments, active status)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want to add staff with their code, contact and which branches they work at.
- **Details:**
  - StaffProfile: full name, display name (for KDS/receipts), employee code (unique per tenant), phone, email, photo (optional), branch assignments, active flag, PIN set/reset.
  - Deactivated users keep their history. Users are counted against limits (FR-PLT-006).
  - Users who log in only with a PIN (no email) are allowed.
- **Acceptance criteria:**
  - AC-1: Given a new waiter with only phone and PIN, then they can use waiter devices in assigned branches but can't log into admin web.
  - AC-2: Given a deactivated staff member, then their name still appears on historic orders.
- **Business rules:** BR-IAM-017
- **Depends on:** FR-PLT-006, FR-IAM-002

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-IAM-001 | Authentication errors never reveal whether a user exists. | [Proposed] | FR-IAM-001 |
| BR-IAM-002 | Session tokens are only in HttpOnly cookies (web) or secure device storage; permissions are never trusted from the client. | [Proposed] | FR-IAM-001, 005 |
| BR-IAM-003 | PIN login is only accepted from ACTIVE registered devices of a branch the user is assigned to. | [Proposed] | FR-IAM-002 |
| BR-IAM-004 | 5 failed PIN attempts lock the user on that device for 5 minutes. | [Proposed] | FR-IAM-002 |
| BR-IAM-005 | Effective permissions = union of permissions of all role assignments valid for the resource's scope. | [Proposed] | FR-IAM-003, 004 |
| BR-IAM-006 | A user cannot grant a permission or scope they do not hold. | [Proposed] | FR-IAM-003 |
| BR-IAM-007 | Every query is filtered to the caller's tenant and scope. | [Proposed] | FR-IAM-004 |
| BR-IAM-008 | Endpoints without a declared permission fail closed. | [Proposed] | FR-IAM-005 |
| BR-IAM-009 | Approver must hold the required permission in scope and differ from the requester, except OWNER/BRANCH_MANAGER self-approval, which is allowed by default, audited and flagged `self_approved`, and can be switched off per tenant. | [Confirmed Q-104] | FR-IAM-006 |
| BR-IAM-010 | Approvals are single-use and bound to the command hash. | [Proposed] | FR-IAM-006 |
| BR-IAM-011 | Password: ≥10 chars, blocklist check, lockout after 5 failures. | [Proposed] | FR-IAM-007 |
| BR-IAM-012 | Deactivating a user revokes all their sessions. | [Proposed] | FR-IAM-008 |
| BR-IAM-013 | MFA (TOTP) mandatory from R1 for platform users (FR-IAM-012) and for tenant OWNER and ORG_ADMIN accounts (FR-IAM-009); other admin users may enrol. | [Confirmed CR-007] | FR-IAM-009, FR-IAM-012 |
| BR-IAM-014 | OTP: 6 digits, 5-minute validity, 3 attempts, send rate-limited. | [Proposed] | FR-IAM-010 |
| BR-IAM-015 | Guest identity is limited to the session/order; no account without opt-in. | [Proposed] | FR-IAM-011 |
| BR-IAM-016 | Platform and tenant identities are separate realms. | [Proposed] | FR-IAM-012 |
| BR-IAM-017 | Staff records are deactivated, never deleted, once referenced by transactions. | [Proposed] | FR-IAM-013 |
| BR-IAM-018 | Revoking a device forces a PIN reset for every user whose PIN verifier was cached on it; their old PIN is refused tenant-wide. | [Confirmed CR-007] | FR-IAM-002, FR-ORG-009 |
| BR-IAM-019 | A user who can approve sensitive actions (manager PIN) has a PIN of at least 6 digits. | [Confirmed CR-007] | FR-IAM-002, FR-IAM-006 |
| BR-IAM-020 | MFA recovery codes are single-use; nobody resets their own MFA; a reset ends all the user's sessions. | [Confirmed CR-007] | FR-IAM-009 |

## 4. Data touched

| Entity | Owned / read |
|---|---|
| User, PlatformUser, StaffProfile, Credential, Role, Permission, RoleAssignment, Session, DeviceCredential, Approval, CustomerIdentity, LoginAttempt | Owned |
| Tenant state, SupportAccessGrant | Read (PLT) |
| Branch, Device | Read (ORG) |

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `iam.user.manage` (scope-bound) | OWNER, ORG_ADMIN, BRANCH_MANAGER (own branch), HR_MANAGER |
| `iam.role.manage` | OWNER, ORG_ADMIN |
| `iam.user.reset_pin` | BRANCH_MANAGER, SUPERVISOR |
| `iam.user.reset_mfa` | OWNER (CR-007) |
| `iam.session.revoke` | OWNER, ORG_ADMIN, BRANCH_MANAGER |
| `iam.audit.view_security` | OWNER, ORG_ADMIN, AUDITOR |

## 6. Open questions

| ID | Question |
|---|---|
| Q-170 | Must staff PINs be unique within a branch (enables "PIN-only" login without selecting a name), or do staff select their name first and then enter a PIN? |
| Q-171 | **Answered 2026-12-21 with Q-310 (CR-007):** authenticator app plus recovery codes only in R1; SMS OTP may be added in R2. |

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C04 platform-staff MFA in R1; CR-C20 ACs aligned to the error catalog | CR-003 / APR-007 |
| v1.2 | 2026-12-21 | CR-C29 FR-IAM-006 AC order; CR-C28 platform-user operations (FR-IAM-012) | CR-005 / APR-008 |
| v1.3 | 2026-12-21 | CR-C51 FR-IAM-009 owner and org-admin MFA in R1 (BR-IAM-013, BR-IAM-020, `iam.user.reset_mfa`); CR-C48 PIN reset after device revoke (FR-IAM-002 AC-5, BR-IAM-018) and 6-digit approver PIN (FR-IAM-006 AC-6, BR-IAM-019) | CR-007 / APR-009 |
