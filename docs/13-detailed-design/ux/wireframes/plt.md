# Wireframes — Admin: platform console

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [ux README](../README.md), [screen inventory](../../../09-ui-ux/app-and-screen-inventory.md), [screen-flows](../screen-flows.md)

The platform console is the `admin` app in the **platform realm** (FR-IAM-012). Platform users have their own login, session cookie and permissions. They never use a tenant session, and they reach tenant data only through an active support grant (FR-PLT-011).

**Shared frame.** Desktop browser at `admin` density, 1366–1920 px wide. The frame has:
- a left sidebar: Tenants, Plans & modules, Support access, Platform users;
- a top bar with the environment badge (PROD / STAGING), the platform user's name and Sign out;
- a red "Support session — <tenant> — expires 18:00" bar across every page while a grant is entered.

The sidebar shows only the items the platform role allows (permissions come from code: permissions-matrix §2.10, CR-C12).

---

## SCR-PLT-001 — Platform sign-in with MFA (R1, CR-003)

| | |
|---|---|
| App · density | admin (platform console) · admin |
| Roles · permissions | PLATFORM_SUPER_ADMIN, PLATFORM_SUPPORT, PLATFORM_FINANCE · `public` (sign-in), `authenticated` (session) |
| FRs | FR-IAM-001, FR-IAM-009, FR-IAM-012, FR-IAM-007 |
| Edge cases | EC-025, EC-067 |
| Entry | Direct URL `/platform/sign-in`; redirect from any platform page without a valid session |
| Exits | SCR-PLT-002 (default landing); MFA step (CR-C04: platform staff MFA is R1) |

```text
┌──────────────────────────────────────────────────────────────┐
│                     [logo]  Platform console                 │
│           ┌──────────────────────────────────────┐           │
│           │ Sign in                               │           │
│           │ Email      [________________________] │ [1]       │
│           │ Password   [________________] (👁)    │ [2]       │
│           │ [        Sign in        ]             │ [3]       │
│           │ ⚠ Invalid credentials                 │ [4]       │
│           ├──────────────────────────────────────┤           │
│           │ Verification code  [_ _ _ _ _ _]      │ [5]       │
│           │ [ Verify ]   Use a recovery code       │           │
│           └──────────────────────────────────────┘           │
│   This console is for platform staff only. Restaurant staff  │
│   sign in at the restaurant admin.                    [6]    │
└──────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Email | Email only (platform users have no phone login) | UI-only |
| 2 | Password | Masked, with a show/hide toggle | UI-only |
| 3 | Sign in | Submits the credentials. Locked accounts get the generic message; after 5 failures the account is locked for 15 min | `plt_login` |
| 4 | Error line | The same text for a wrong password, an unknown user or a deactivated user (FR-IAM-001 AC-2). Announced through `aria-live` | UI-only |
| 5 | Verification code | Shown when the login returns `PLATFORM_MFA_REQUIRED`; a TOTP code of 6 digits | `plt_verifyMfa` |
| 6 | Realm note | Explains that tenant credentials do not work here (FR-IAM-012 AC-1) | UI-only |
| — | Session check | Run on load; a valid session redirects to the tenant list | `plt_getSession` |

| State | Behaviour |
|---|---|
| Loading | The Sign in button shows a spinner and is disabled; the fields stay editable |
| Empty | The form is blank; the email field has focus |
| Error | Generic "Invalid credentials" or "Account locked, try again in 15 minutes" (PLATFORM_ACCOUNT_LOCKED). Rate limit (429): "Too many attempts". No hint about which part was wrong |
| Offline | The console is online-only: a banner reads "No connection: the platform console needs internet" and Sign in is disabled |
| No permission | A tenant user's credentials fail with the same generic message (different realm) |
| MFA required | Step 5 replaces the password step; going back starts again |

**Notes**
- CR-C04 (accepted, CR-003): platform staff MFA is required in R1, so the MFA step is part of R1.
- Accessibility: labels sit above the fields; the error is linked with `aria-describedby`; the code field uses `autocomplete="one-time-code"`.
- The console is English only (platform staff); the copy still comes from message catalogs.

---

## SCR-PLT-002 — Tenants list

| | |
|---|---|
| App · density | admin (platform console) · admin |
| Roles · permissions | PLATFORM_SUPER_ADMIN, PLATFORM_SUPPORT · `platform.ops.view`; create: `platform.tenant.manage` |
| FRs | FR-PLT-001, FR-PLT-002, FR-PLT-005 |
| Edge cases | EC-022, EC-064 |
| Entry | Sidebar "Tenants"; landing after sign-in |
| Exits | SCR-PLT-003 (row click), SCR-PLT-004 (New tenant), SCR-PLT-006 (Request access from the row menu) |

```text
┌ Sidebar ┐┌─────────────────────────────────────────────────────────────────┐
│Tenants ●││ Tenants                                          [+ New tenant] │[1]
│Plans    ││ ⌕ Search name, slug, phone [__________]  Status ▾  Plan ▾  [2]  │
│Support  ││─────────────────────────────────────────────────────────────────│
│Users    ││ Tenant          Slug        Status      Plan        Br  Dev  … │[3]
│         ││ Tenant A        tenant-a    ACTIVE      Growth v2   2   11   ⋮ │
│         ││ Tenant B        tenant-b    SUSPENDED   Starter v1  1    3   ⋮ │[4]
│         ││ Tenant C        tenant-c    SETUP       Trial       1    0   ⋮ │
│         ││ ···                                                            │
│         ││ ◀ 1 2 3 ▶                          Showing 1–25 of 61          │[5]
└─────────┘└─────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | New tenant | Opens the onboarding wizard; hidden without `platform.tenant.manage` (PLATFORM_SUPPORT) | UI-only → SCR-PLT-004 |
| 2 | Search and filters | Free text on name, slug and owner phone; status filter (SETUP, ACTIVE, SUSPENDED, …); plan filter. The filters live in the URL query | `plt_listTenants`, `plt_listPlans` |
| 3 | Table | Columns: name, slug, status badge, plan and version, number of branches and devices against their limits, subscription end, health dot | `plt_listTenants` · refreshed by `platform.tenant.created`, `platform.tenant.suspended`, `platform.tenant.reactivated`, `platform.subscription.changed` |
| 4 | Row menu ⋮ | Open, Suspend / Reactivate (SUPER_ADMIN only), Request support access | `plt_suspendTenant`, `plt_reactivateTenant` |
| 5 | Pagination | Cursor pagination, 25 per page | `plt_listTenants` |

| State | Behaviour |
|---|---|
| Loading | Table skeleton with 8 rows |
| Empty | "No tenants yet" with a [+ New tenant] button; with filters on: "No tenants match" and [Clear filters] |
| Error | Inline error with the code and [Retry] |
| Offline | Online-only console: offline banner, the list keeps its last data marked "Updated hh:mm" and actions are disabled |
| No permission | PLATFORM_FINANCE sees the list read-only with no row actions; any user without `platform.ops.view` gets a 403 page |

**Notes**
- The status badges use design-system §2.3: ACTIVE success, SUSPENDED danger, SETUP neutral, PAST_DUE attention.
- Suspending asks for a reason and shows the effect: "Ordering stops; owners keep read-only access and exports" (FR-PLT-002).
- Counts use tabular numerals. Tenant names may be Bangla, so allow two lines.

---

## SCR-PLT-003 — Tenant detail

| | |
|---|---|
| App · density | admin (platform console) · admin |
| Roles · permissions | PLATFORM_SUPER_ADMIN (edit), PLATFORM_SUPPORT (view) · `platform.ops.view`, `platform.tenant.manage`, `platform.subscription.manage` |
| FRs | FR-PLT-002, FR-PLT-004, FR-PLT-005, FR-PLT-001, FR-PLT-006 |
| Edge cases | EC-022, EC-064, EC-065 |
| Entry | Row on SCR-PLT-002 |
| Exits | SCR-PLT-006 (Request access), SCR-PLT-005 (plan link), back to SCR-PLT-002 |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ ◀ Tenants   Tenant A  ACTIVE                  [Suspend] [Request access]│[1]
│ Tabs: [Profile] [Subscription] [Entitlements] [Branches] [Support log]  │[2]
│─────────────────────────────────────────────────────────────────────────│
│ Profile                                    [Edit]                       │[3]
│  Legal name  Tenant A Ltd.     Country BD   Currency BDT   TZ Asia/Dhaka│
│  Slug tenant-a   Default language bn   Owner  o***@example.test         │
│ Subscription                                                            │[4]
│  Plan Growth v2 · ACTIVE · term monthly · 2027-01-01 → 2027-12-31       │
│  [Change plan ▾]  [Cancel subscription]                                 │
│ Entitlements (effective)                                                │[5]
│  Module      Source        Limit    Used                                │
│  QR          plan          —        on                                  │
│  Devices     plan + ovr    12       11 ▓▓▓▓▓▓▓▓▓▓░                       │
│  Branches    plan          3        2                                   │
│  [+ Add override]   Overrides: +2 devices until 2027-03-01  [Revoke]    │[6]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Header actions | Suspend or Reactivate, each with a required reason and confirmation; Request access opens a dialog (see SCR-PLT-006) | `plt_suspendTenant`, `plt_reactivateTenant`, `plt_requestSupportAccess` |
| 2 | Tabs | Deep-linkable (`?tab=`) | UI-only |
| 3 | Profile | View and edit legal name, country, currency, timezone and language; the slug can't be edited after creation | `plt_getTenant`, `plt_updateTenant` |
| 4 | Subscription | Shows the state (TRIAL, ACTIVE, PAST_DUE, CANCELLED). Change plan sets the plan version, term and dates; changes are audited and entitlements are recomputed (FR-PLT-004 AC-2) | `plt_getSubscription`, `plt_changeSubscription`, `plt_cancelSubscription` · `platform.subscription.changed` |
| 5 | Entitlements | The effective modules, channels and limits, with source (plan, add-on, override) and usage. A limit at 100 % shows an attention badge | `plt_getTenantEntitlements` · `platform.entitlements.changed` |
| 6 | Overrides | Add an override with feature, value and end date, or revoke one; reason required | `plt_listEntitlementOverrides`, `plt_createEntitlementOverride`, `plt_revokeEntitlementOverride`, `plt_listFeatures` |
| — | Branches tab | Read-only list of the tenant's branches with mode (TRAINING / LIVE) and status, from the tenant summary. Opening branch data needs a support grant | `plt_getTenant` |
| — | Support log tab | The grants for this tenant and the actions under them | `plt_listSupportAccessGrants`, `aud_listPlatformAuditEntries` |

| State | Behaviour |
|---|---|
| Loading | Skeleton per tab |
| Empty | No overrides: "No overrides". No branches: "No branches yet (tenant in SETUP)" |
| Error | Per-section error with [Retry]; PLAN_DEPENDENCY_INVALID and SUBSCRIPTION_INVALID_TRANSITION shown inline in the dialog |
| Offline | Online-only; actions disabled with the reason "Needs connection" |
| No permission | PLATFORM_SUPPORT: Edit, Suspend, Change plan and override actions are hidden; the view stays |
| Suspended | Red banner: "Suspended since <date> — reason". Reactivate is the primary action |

**Notes**
- The owner email is masked for PLATFORM_SUPPORT. Tenant PII is not shown on the platform side without a grant.
- Usage bars have a text value ("11 of 12"), never colour alone.
- Suspending needs a typed confirmation of the tenant slug.

---

## SCR-PLT-004 — Create tenant / onboarding wizard

| | |
|---|---|
| App · density | admin (platform console) · admin |
| Roles · permissions | PLATFORM_SUPER_ADMIN · `platform.tenant.manage` |
| FRs | FR-PLT-001, FR-PLT-012, FR-PLT-004, FR-CFG-010 |
| Edge cases | none |
| Entry | [+ New tenant] on SCR-PLT-002 |
| Exits | SCR-PLT-003 of the new tenant. The owner receives an invitation, and steps 2–10 of the onboarding continue in the restaurant admin (SCR-ADM-043 checklist) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ New tenant                                       Step 2 of 4  ● ● ○ ○   │[1]
│─────────────────────────────────────────────────────────────────────────│
│ 1 Legal info  │  Legal name   [_______________________]                 │[2]
│ 2 Owner       │  Slug         [tenant-a_____]  ✓ available              │
│ 3 Plan        │  Country [BD ▾] Currency [BDT ▾] TZ [Asia/Dhaka ▾]      │
│ 4 Template    │  Default language ( ) English (•) বাংলা                  │
│               │─────────────────────────────────────────────────────────│
│               │  Owner name   [_____________]  Phone [01X-XXXXXXXX]     │[3]
│               │  Owner email  [_____________]                           │
│               │  Plan [Growth ▾] version 2 · Trial [14] days            │[4]
│               │  Business template (•) Casual dining ( ) QSR ( ) Café   │[5]
│               │                                                         │
│               │                    [ Back ]   [ Next ] / [ Create ]     │[6]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Stepper | 4 platform-side steps; the progress is kept in the page until Create | UI-only |
| 2 | Legal info | Slug is checked when the field loses focus. A duplicate returns SLUG_TAKEN, shown inline | `plt_createTenant` (validation on create) |
| 3 | Owner | Name, phone (BD format), email. If the email exists in another tenant, creation is allowed and the email is flagged (FR-PLT-001 AC-4) | `plt_createTenant` |
| 4 | Plan | Published plan versions only; optional trial length | `plt_listPlans` |
| 5 | Business template | CASUAL_DINING is the default for the pilot. It is applied to the tenant on creation | `cfg_listBusinessTemplates` |
| 6 | Create | Creates the tenant, subscription and owner in one idempotent call; writes an audit entry; sends the owner invitation | `plt_createTenant` · `platform.tenant.created` |

| State | Behaviour |
|---|---|
| Loading | Create shows a progress state: "Creating tenant…" |
| Empty | Defaults: country BD, BDT, Asia/Dhaka, language bn, template CASUAL_DINING |
| Error | Field errors inline (SLUG_TAKEN, VALIDATION_FAILED); a server error keeps the entered data and offers Retry with the same Idempotency-Key |
| Offline | Online-only: Create disabled with "Needs connection" |
| No permission | Without `platform.tenant.manage` the route returns a 403 page |

**Notes**
- The FR-PLT-012 wizard steps 2–10 (brand, branch, floors, stations, menu, staff, devices, test order) are done by the owner in the restaurant admin, guided by the checklist on SCR-ADM-043. This screen covers step 1 and the template.
- Phone numbers are validated as `01[3-9]XXXXXXXX`.
- An exact retry after a timeout returns the original result (Idempotency-Key kept for the wizard instance).

---

## SCR-PLT-005 — Plans & modules

| | |
|---|---|
| App · density | admin (platform console) · admin |
| Roles · permissions | PLATFORM_SUPER_ADMIN · `platform.plan.manage`; view `platform.ops.view` |
| FRs | FR-PLT-003, FR-PLT-008, FR-PLT-005 |
| Edge cases | none |
| Entry | Sidebar "Plans & modules" |
| Exits | Plan version editor (same screen, right panel) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Plans & modules                                         [+ New plan]    │[1]
│ ┌ Plans ─────────────┐ ┌ Growth · version 3 (DRAFT) ──────────────────┐ │
│ │ Starter  v1 PUBL.  │ │ Modules & channels                           │ │[2]
│ │ Growth   v2 PUBL.  │ │  [■] POS  [■] WAITER  [■] KDS  [■] QR        │ │
│ │          v3 DRAFT ●│ │  [ ] QR_PAY  [ ] ONLINE_PAYMENTS  [ ] KIOSK  │ │
│ │ Chain    v1 PUBL.  │ │ Limits                                        │ │[3]
│ │                    │ │  Branches [3]  Devices [12]  Users [40]      │ │
│ │                    │ │ Price (info) ৳[4,500] / month                 │ │
│ │                    │ │ ⚠ QR_PAY requires ONLINE_PAYMENTS             │ │[4]
│ │                    │ │ [Save draft] [Publish] [Retire v2]            │ │[5]
│ └────────────────────┘ └───────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | New plan | Creates the plan with a code and first draft version; a duplicate gives PLAN_CODE_TAKEN | `plt_createPlan` |
| 2 | Modules and channels | Feature toggles from the feature catalogue | `plt_listFeatures`, `plt_listPlans` |
| 3 | Limits | Numeric limits per plan version | `plt_updatePlanVersion` |
| 4 | Dependency warnings | Shown live; saving fails with PLAN_DEPENDENCY_INVALID (FR-PLT-003 AC-2) | `plt_updatePlanVersion` |
| 5 | Version actions | Save draft; New version (copy of the published one); Publish; Retire. A published version is read-only (PLAN_VERSION_NOT_DRAFT). Tenants keep their version until migrated (FR-PLT-003 AC-1) | `plt_createPlanVersion`, `plt_publishPlanVersion`, `plt_retirePlanVersion` · `platform.entitlements.changed` |

| State | Behaviour |
|---|---|
| Loading | Skeleton list and panel |
| Empty | "No plans yet. Plans wait for Q-168 pricing" with [+ New plan] |
| Error | Inline per field; save errors at the panel top |
| Offline | Online-only; editing disabled |
| No permission | PLATFORM_SUPPORT and FINANCE see read-only; the action buttons are hidden |

**Notes**
- R1 add-ons are entitlement overrides (SCR-PLT-003). The add-on catalogue of FR-PLT-008 is R2; the plan editor only shows modules.
- The price is informational in R1. Subscription billing is R2 (SCR-PLT-008).
- Publishing asks for confirmation: "Tenants on version 2 stay on version 2 until migrated."

---

## SCR-PLT-006 — Support access requests

| | |
|---|---|
| App · density | admin (platform console) · admin |
| Roles · permissions | PLATFORM_SUPPORT (request, enter), PLATFORM_SUPER_ADMIN (emergency) · `platform.support.request_access`, `platform.support.access`, `platform.support.emergency_access`, `platform.ops.view` |
| FRs | FR-PLT-011, FR-AUD-006, FR-IAM-012 |
| Edge cases | EC-068 |
| Entry | Sidebar "Support access"; "Request access" from SCR-PLT-002 or SCR-PLT-003 |
| Exits | Enter a grant → tenant view in support mode (with the red support bar); Leave → back here |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Support access                                      [+ Request access]  │[1]
│ Filter: Status ▾  Tenant ⌕ [________]                                    │
│─────────────────────────────────────────────────────────────────────────│
│ Tenant     Scope            Reason / ticket      Status     Expires  …  │[2]
│ Tenant A   Read · Br 1      Printer issue #4411  APPROVED   18:00  [Enter]│[3]
│ Tenant B   Read-write · all Menu import #4420    PENDING    —      ⋮    │
│ Tenant C   Read · all       Sync stuck #4402     EXPIRED    —      ⋮    │
│─────────────────────────────────────────────────────────────────────────│
│ Request access (dialog)                                                 │[4]
│  Tenant [Tenant A ▾]  Scope (•) Read-only ( ) Read-write                │
│  Branches [■] Branch 1 [ ] Branch 2   Duration [4 h ▾] (max 24 h)       │
│  Reason [______________]  Ticket ref [_____]   [Cancel] [Send request]  │
│ Emergency: [Approve as second approver] (SUPER_ADMIN, not the requester)│[5]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Request access | Opens dialog 4 | UI-only |
| 2 | Grants list | The user's own requests, or all for SUPER_ADMIN; status PENDING, APPROVED, REJECTED, EXPIRED, REVOKED | `plt_listSupportAccessGrants` · `platform.support_access.requested`, `platform.support_access.approved`, `platform.support_access.rejected`, `platform.support_access.revoked` |
| 3 | Enter / Leave | Enters the tenant context under the grant. Every action is tagged with the grant ID. After expiry or revocation the next request fails and the user returns here | `plt_enterSupportAccess`, `plt_leaveSupportAccess` |
| 4 | Request dialog | Scope, branches, duration ≤ 24 h, reason and ticket reference are all required | `plt_requestSupportAccess` |
| 5 | Emergency approval | Only a SUPER_ADMIN other than the requester (SUPPORT_EMERGENCY_SAME_APPROVER otherwise); the tenant owner is notified immediately | `plt_approveEmergencySupportAccess` |

| State | Behaviour |
|---|---|
| Loading | Table skeleton |
| Empty | "No access requests. Request access when a tenant needs help." |
| Error | Inline; SUPPORT_GRANT_NOT_ACTIVE when entering an expired grant |
| Offline | Online-only; actions disabled |
| No permission | Without a grant, any tenant data page shows "No active support grant for this tenant" (FR-PLT-011 AC-1); a read-only grant hides write actions (SUPPORT_GRANT_READ_ONLY) |
| Support mode | A red top bar on every page: "Support session — Tenant A — read-only — expires 18:00 — [Leave]" |

**Notes**
- The tenant sees every action in its audit log (SCR-ADM-029, FR-AUD-006 AC-1).
- The expiry is shown as a time and as a countdown under 15 minutes.
- A colour-blind safe support bar: red with the text "Support session", not colour alone.

---

## SCR-PLT-009 — Platform users & roles

| | |
|---|---|
| App · density | admin (platform console) · admin |
| Roles · permissions | PLATFORM_SUPER_ADMIN · `platform.user.manage` (CR-C19) |
| FRs | FR-IAM-012 |
| Edge cases | EC-070 |
| Entry | Sidebar "Platform users" |
| Exits | User drawer (same screen) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Platform users                                        [+ Invite user]   │[1]
│ ⌕ [__________]  Role ▾  Status ▾                                        │
│─────────────────────────────────────────────────────────────────────────│
│ Name            Email               Role                MFA   Status  ⋮ │[2]
│ Support One     s1@platform.test    PLATFORM_SUPPORT    ✓     ACTIVE  ⋮ │
│ Finance One     f1@platform.test    PLATFORM_FINANCE    ✗     INVITED ⋮ │
│─────────────────────────────────────────────────────────────────────────│
│ Drawer: Support One                                                     │[3]
│  Role [PLATFORM_SUPPORT ▾]   MFA enrolled ✓ [Reset MFA]                 │
│  Sessions 2 active [Sign out everywhere]   [Deactivate]                 │
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Invite user | Email and platform role; the invitee sets a password and enrols MFA (CR-C04) | UI-only until the contract adds platform-user operations (gap, see notes) |
| 2 | Users list | Name, email, platform role, MFA status, status | UI-only until the contract adds platform-user operations (gap, see notes) |
| 3 | User drawer | Change role, reset MFA, sign out sessions, deactivate. You can't deactivate yourself or the last SUPER_ADMIN | UI-only until the contract adds platform-user operations (gap, see notes) |
| — | Own session | Signed-in platform user and sign-out | `plt_getSession`, `plt_logout` |

| State | Behaviour |
|---|---|
| Loading | Table skeleton |
| Empty | Never empty (the signed-in SUPER_ADMIN exists) |
| Error | Inline with [Retry] |
| Offline | Online-only; actions disabled |
| No permission | PLATFORM_SUPPORT and FINANCE: the sidebar item is hidden; the URL shows a 403 page |

**Notes**
- **Design gap (new CR candidate):** the D-03 contract has no platform-user management operations (list, invite, update role, reset MFA, deactivate, revoke sessions), although CR-C19 adds the `platform.user.manage` permission and `plt.platform_user` exists in the data model. Proposed: add list, invite, update-role, reset-MFA, deactivate and revoke-sessions operations for platform users (plt context) before build.
- Platform roles map to permissions in code (CR-C12). The role select shows a read-only list of what each role can do.
- Deactivating a user ends their sessions at once (EC-070).

---

## Not in R1

| ID | Screen | Release |
|---|---|---|
| SCR-PLT-007 | Platform operations dashboard | R2 |
| SCR-PLT-008 | Subscription billing | R2 |
| SCR-PLT-010 | Announcements | R3 |
| SCR-PLT-011 | Dead-letter queue & event replay | R2 |
