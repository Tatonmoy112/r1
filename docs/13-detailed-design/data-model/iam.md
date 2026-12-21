# IAM — Identity, access and staff (schema `iam`)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · DDL: [sql/030_iam.sql](sql/030_iam.sql) · Related: [FR-IAM](../../04-requirements/functional/FR-IAM.md), [permissions-matrix](../../04-requirements/permissions-matrix.md), [business-rules](../../04-requirements/business-rules.md) (BR-IAM), [conceptual-erd §4.2](../../06-domain-model/conceptual-erd.md), [ADR-012](../../11-adr/ADR-012-authentication-devices-pin.md), [design-conventions](../design-conventions.md)

`iam` holds:
- tenant staff identities and their credentials;
- staff profiles and branch assignments (the EMP basics);
- the permission catalog, role templates and tenant roles;
- scoped role assignments;
- web and device sessions;
- manager-override approvals.

It is an **anchor** context: other contexts may FK to `iam.app_user` with `(tenant_id, user_id)`. Platform users are in [plt](plt.md), a separate realm (BR-IAM-016).

## 1. ERD

```mermaid
erDiagram
  APP_USER ||--o| PASSWORD_CREDENTIAL : "web login"
  APP_USER ||--o| PIN_CREDENTIAL : "device login"
  APP_USER ||--o| STAFF_PROFILE : has
  APP_USER ||--o{ STAFF_BRANCH_ASSIGNMENT : "works at"
  APP_USER ||--o{ ROLE_ASSIGNMENT : holds
  ROLE ||--o{ ROLE_ASSIGNMENT : "assigned via"
  ROLE_ASSIGNMENT ||--o{ ROLE_ASSIGNMENT_BRANCH : "scoped to"
  ROLE ||--o{ ROLE_PERMISSION : grants
  PERMISSION ||--o{ ROLE_PERMISSION : "granted by"
  ROLE_TEMPLATE ||--o{ ROLE_TEMPLATE_PERMISSION : defaults
  PERMISSION ||--o{ ROLE_TEMPLATE_PERMISSION : ""
  ROLE_TEMPLATE |o--o{ ROLE : "copied into"
  APP_USER ||--o{ STAFF_SESSION : opens
  APP_USER ||--o{ DEVICE_USER_SESSION : "signs in on device"
  APP_USER ||--o{ DEVICE_PIN_LOCKOUT : "locked on device"
  APP_USER ||--o{ USER_ACTION_TOKEN : "invite / reset"
  APP_USER ||--o{ MFA_FACTOR : "TOTP (CR-007)"
  MFA_FACTOR ||--o{ MFA_RECOVERY_CODE : "recovery codes"
  APP_USER ||--o{ LOGIN_CHALLENGE : "MFA login step"
  APP_USER ||--o{ APPROVAL : "approves / requests"
  PERMISSION ||--o{ APPROVAL : "for"
```

## 2. Tables

| Table | Tenant-scoped | Mutability | Purpose |
|---|---|---|---|
| `iam.app_user` | tenant · RLS | mutable, never deleted | Identity: email/phone (each unique per tenant), status, owner flag, web lockout |
| `iam.password_credential` | tenant · RLS | mutable | argon2id password verifier |
| `iam.pin_credential` | tenant · RLS | mutable | argon2id PIN verifier (cached on devices for offline sign-in) |
| `iam.device_pin_lockout` | tenant · RLS | mutable | Failed PIN attempts per user and device |
| `iam.user_action_token` | tenant · RLS | mutable (used_at) | Invite (≤ 7 d) and password reset (≤ 30 min) tokens |
| `iam.mfa_factor` | tenant · RLS | mutable | TOTP factor (KMS-encrypted seed) of an admin-web user; mandatory for OWNER and ORG_ADMIN (FR-IAM-009, CR-007) |
| `iam.mfa_recovery_code` | tenant · RLS | mutable (used_at, revoked_at) | Ten single-use recovery codes per enrolment (argon2id hashes) |
| `iam.login_challenge` | tenant · RLS | mutable | MFA step of a login: 5 minutes, void after 5 wrong codes |
| `iam.staff_profile` | tenant · RLS | mutable | Full and display name, employee code, photo |
| `iam.staff_branch_assignment` | tenant · RLS | mutable | Branches a user works at (PIN sign-in scope) |
| `iam.permission` | PLATFORM-GLOBAL | seeded | Code-defined permission catalog |
| `iam.role_template` | PLATFORM-GLOBAL | seeded | Platform role templates |
| `iam.role_template_permission` | PLATFORM-GLOBAL | seeded | Template default permissions |
| `iam.role` | tenant · RLS | mutable | Tenant roles (copied templates or custom) |
| `iam.role_permission` | tenant · RLS | mutable | Permissions of a tenant role |
| `iam.role_assignment` | tenant · RLS | mutable (revoked_at) | User + role + scope (TENANT, BRAND or BRANCHES) |
| `iam.role_assignment_branch` | tenant · RLS | mutable | Branch list of a BRANCHES scope |
| `iam.staff_session` | tenant · RLS | mutable | Admin-web cookie sessions |
| `iam.device_user_session` | tenant · RLS | mutable | PIN sign-in of a user on a device |
| `iam.approval` | tenant · RLS | **append-only** | Manager override bound to one command |

**Platform-global tables and why.** The permission catalog and the role templates are code-defined and identical for every tenant (FR-IAM-003). Migrations seed them, and `app_runtime` may only read them.

## 3. Mapping from the conceptual model

| Conceptual (§4.2) | Physical | Note |
|---|---|---|
| USER (`pin_hash`) | `iam.app_user` + `iam.password_credential` + `iam.pin_credential` | Secrets are split out, so the reporting role (`app_readonly`) never reads them |
| STAFF_PROFILE | `iam.staff_profile` + `iam.staff_branch_assignment` | FR-IAM-013 branch assignments |
| ROLE (`is_template`) | `iam.role_template` (platform) + `iam.role` (tenant, `source_template_id`) | Templates are platform data; tenants hold copies |
| PERMISSION (`code`) | `iam.permission.code` (unique; FK target by code) | `id` uuid PK kept for the convention |
| ROLE_ASSIGNMENT }o--o{ BRANCH | `iam.role_assignment` (`scope_type`, `brand_id`) + `iam.role_assignment_branch` | FR-IAM-004 scope types |
| SESSION | `iam.staff_session` (web) + `iam.device_user_session` (device) | Different lifecycles and attribution |
| DEVICE_CREDENTIAL | in `org` ([org](org.md)) | Owned next to the device |
| APPROVAL (`action_code`, `at`) | `iam.approval` (`permission_code`, `command_id`, `command_type`, `command_hash`, `is_self_approved`, `occurred_at`) | Bound to the exact command (BR-IAM-010) |
| ATTENDANCE_ENTRY (R2) | — | EMP R2, not in R1 |
| (FR-IAM-009 SMS fallback, R2) | — | Tenant-user TOTP MFA is R1 since CR-007 (`iam.mfa_factor`); SMS OTP as a second factor is R2 (Q-171). Platform MFA is `plt.platform_mfa_factor`. |

## 4. Design notes

- **Tenant context at login.** Admin web runs on the tenant subdomain: `plt.resolve_tenant_by_slug`, then `SET LOCAL app.tenant_id`, then a normal RLS lookup of `app_user` and `password_credential`. Session cookies, invitation links and reset links all carry the subdomain, so IAM needs no pre-tenant resolver of its own. Devices authenticate with the device credential first (`org.resolve_device_credential`), then PIN.
- **Approvals are single-use by construction.**
  - The approval row is inserted in the **same transaction** as the command it authorizes.
  - Its key is `(tenant_id, command_id)`, where `command_id` is the command's Idempotency-Key, so the same approval can never authorize a second command.
  - `command_hash` is the SHA-256 of the canonical request body that was approved.
  - No UPDATE is possible: the trigger `core.forbid_update_delete()` blocks it and no UPDATE privilege is granted.
  - `is_self_approved` must equal `approver = requester` (CHECK).
- **One owner.** `uq_app_user_owner` and `uq_role_owner` allow at most one owner user and one OWNER role per tenant. The service guarantees there is at least one (BR-PLT-001).
- **Offline PIN.** Devices cache `pin_credential.pin_hash` only for users assigned to the device's branch (`staff_branch_assignment`). This is an argon2id verifier tuned for tablets; the PIN itself is never sent or stored. Lockouts that happen offline are enforced on the device and reported on sync.
- **Session caps.** A web session's absolute lifetime has a hard cap of 24 h in a CHECK; the default 12 h is a CFG setting. Device user sessions use client UUIDv7 ids so sessions started offline sync without conflicts.
- **Cross-context FKs to users.** `030_iam.sql` adds composite `(tenant_id, user_id) → iam.app_user` FKs for the `plt`/`org` columns that could not reference `iam` at their load time. These are `support_access_grant.approved_by/revoked_by`, `branch.went_live_by`, `channel_closure.created_by/ended_by`, `zone.default_waiter`, `device.revoked_by` and `device_pairing_code.created_by`.

- **Removing links (integration fix).** `iam.role_permission`, `iam.role_assignment_branch` and `iam.staff_branch_assignment` carry `removed_at`. `app_runtime` has no DELETE, so a link is ended by setting `removed_at`; re-adding it clears the column (upsert on the primary key). See design-conventions §1.4.

## 5. Service-enforced invariants

| # | Invariant | Rule |
|---|---|---|
| SI-IAM-01 | Each tenant has exactly one OWNER user. That user holds the OWNER role at TENANT scope, and ownership transfer needs the platform. | BR-PLT-001 |
| SI-IAM-02 | An ACTIVE user with a password has an email or phone; a PIN-only user has a PIN credential and a staff profile | FR-IAM-013 |
| SI-IAM-03 | Password ≥ 10 characters and not on the blocklist, checked before hashing. Web lockout: 5 failures → 15 min with exponential backoff. | BR-IAM-011 |
| SI-IAM-04 | PIN is 4–6 digits. PIN sign-in only on an ACTIVE device of a branch in `staff_branch_assignment`. | BR-IAM-003 |
| SI-IAM-05 | 5 failed PINs lock that user on that device for 5 minutes and alert the manager | BR-IAM-004 |
| SI-IAM-06 | Deactivating a user, or completing a password reset, revokes all their staff and device sessions in the same transaction | BR-IAM-012 |
| SI-IAM-07 | A user cannot grant a permission or scope they do not hold | BR-IAM-006 |
| SI-IAM-08 | PLATFORM-realm permissions are never added to tenant roles | BR-IAM-016 |
| SI-IAM-09 | The OWNER role cannot be edited away, archived or unassigned from the owner | BR-PLT-001 |
| SI-IAM-10 | `role_assignment_branch` rows exist only for `scope_type = BRANCHES` (≥ 1 branch) | FR-IAM-004 |
| SI-IAM-11 | Effective permissions are the union over live assignments whose scope covers the resource. Endpoints without a declared permission fail closed. | BR-IAM-005, BR-IAM-008 |
| SI-IAM-12 | The approver holds the permission in scope and differs from the requester, unless self-approval is allowed (`approvals.self_approval_allowed`) for OWNER or BRANCH_MANAGER. `command_hash` matches the executed command. | BR-IAM-009, BR-IAM-010 |
| SI-IAM-13 | Session idle and absolute timeouts stay within the configured bounds; device auto-lock follows `device.auto_lock_minutes` | FR-IAM-008 |
| SI-IAM-14 | A `device_user_session` device's branch is one of the user's assigned branches | BR-IAM-003 |
| SI-IAM-15 | Action tokens are single-use: `used_at` is set in the same transaction as the action | FR-IAM-007 |
| SI-IAM-16 | A login for a user with an ACTIVE `mfa_factor` creates a `login_challenge`, never a session; the session gets `mfa_verified_at` only after a valid TOTP or unused recovery code. OWNER and ORG_ADMIN without a factor get `enrolment_only` sessions. A TOTP step is accepted once (`last_used_step`) | FR-IAM-009, BR-IAM-013 |
| SI-IAM-17 | Recovery codes are single-use; regenerating codes or resetting MFA revokes every unused code; a user never resets their own MFA, and a reset revokes all their sessions (`MFA_RESET`) | BR-IAM-020 |
| SI-IAM-18 | Revoking a device sets `pin_credential.must_change` for every user whose verifier was cached on it; approvers need a PIN of ≥ 6 digits | BR-IAM-018, BR-IAM-019 |

## 6. Indexes, retention and partitioning

| Table | Indexes beyond PK/unique | Retention | Partitioning |
|---|---|---|---|
| `app_user` | `uq_app_user_email` (lower, partial), `uq_app_user_phone` (partial), `uq_app_user_owner` (partial) | Life of tenant (deactivated, never deleted, BR-IAM-017) | none |
| `role_assignment` | `uq_role_assignment_live` (partial), `ix_role_assignment_user` (partial) | Life of tenant | none |
| `staff_branch_assignment` | `ix_staff_branch_assignment_branch` | Life of tenant | none |
| `staff_session` | `uq_staff_session_token`, `ix_staff_session_user` (partial) | 90 days after expiry or revocation (`app_platform` purge) | none |
| `device_user_session` | `ix_device_user_session_open`, `ix_device_user_session_user` (partial) | 2 years (attribution evidence) | Candidate for monthly range partitioning on `started_at` at scale |
| `user_action_token` | `uq_user_action_token_hash` | 30 days after expiry | none |
| `mfa_factor` | `uq_mfa_factor_active` (partial) | Life of the user; REVOKED rows 1 year (security evidence) | none |
| `mfa_recovery_code` | `ix_mfa_recovery_code_user` (partial) | Revoked or used codes 1 year | none |
| `login_challenge` | none | 24 h after expiry | none |
| `approval` | `uq_approval_command`, `ix_approval_approver`, `ix_approval_self` (partial) | 6 years (same as financial records it authorizes) | Candidate for yearly partitioning |
