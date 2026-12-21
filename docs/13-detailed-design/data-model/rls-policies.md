# Row-Level Security & Access Policies (generated)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, D-02) · **Generated** from the DDL in [sql/](sql/) by `tools/doc-qa/gen-data-dictionary.mjs`. Do not edit by hand. The rules are in [design-conventions.md §1.7–1.9](../design-conventions.md); the tests are [tests/00_structure.sql](tests/00_structure.sql) and [tests/10_rls_isolation.sql](tests/10_rls_isolation.sql).

## 1. How tenant isolation works

1. The API resolves the tenant from the staff session, device credential, guest QR session or (for platform staff) an audited support-access grant. It **never** takes the tenant from the request body.
2. Every request runs in one transaction that starts with `SET LOCAL app.tenant_id = '<uuid>'` (and `app.branch_id` where known). `SET LOCAL` ends with the transaction, so a pooled connection never carries one tenant's context into the next request.
3. Every tenant-owned table has RLS **enabled and forced**, with one policy `tenant_isolation`: `USING` and `WITH CHECK` both `tenant_id = core.current_tenant()`. The single variant is `plt.tenant` (policy `tenant_self` on `id`): a tenant session sees only its own tenant row.
4. `core.current_tenant()` returns NULL when the setting is missing, so a request without a tenant sees **no rows** and cannot insert any (fail-closed, test T3).
5. Branch scoping (a cashier sees only their branch) is enforced by the application from role assignments, not by RLS, in R1 (Q-302).

## 2. Database roles

| Role | Superuser | BYPASSRLS | Used by |
|---|---|---|---|
| `app_migrator` | no | no |  |
| `app_platform` | no | yes | Platform console, outbox relay, pre-tenant lookups (QR, device, pairing, slug), retention and training purges. Every use is audited. |
| `app_readonly` | no | no | Reporting replicas and support read-only access (still subject to RLS). |
| `app_runtime` | no | no | API and worker for all tenant requests. Never granted DELETE. |

## 3. Coverage by schema

| Schema | Tables | RLS enabled + forced | Platform-global (no `tenant_id`) |
|---|---|---|---|
| `aud` | 4 | 3 | 1 |
| `bil` | 12 | 12 | 0 |
| `cat` | 19 | 19 | 0 |
| `cfg` | 9 | 6 | 3 |
| `core` | 4 | 4 | 0 |
| `csh` | 9 | 9 | 0 |
| `cus` | 3 | 3 | 0 |
| `iam` | 20 | 17 | 3 |
| `intg` | 3 | 3 | 0 |
| `kit` | 5 | 5 | 0 |
| `ntf` | 3 | 2 | 1 |
| `ord` | 11 | 11 | 0 |
| `org` | 19 | 19 | 0 |
| `pay` | 9 | 9 | 0 |
| `plt` | 13 | 6 | 8 |
| `prc` | 11 | 9 | 2 |
| `rpt` | 14 | 13 | 1 |
| `syn` | 10 | 9 | 1 |
| **Total** | **178** | **159** | **20** |

Policy expressions in use (test T1 rejects any other):

| USING | WITH CHECK | Tables |
|---|---|---|
| `(tenant_id = core.current_tenant())` | `(tenant_id = core.current_tenant())` | 159 |
| `(id = core.current_tenant())` | `(id = core.current_tenant())` | 1 |

## 4. Platform-global tables (allowlist)

These tables have no `tenant_id`. Each must carry `PLATFORM-GLOBAL:` in its table comment explaining why (enforced by test 00_structure).

| Table | RLS | Reason (from the table comment) |
|---|---|---|
| `aud.platform_audit_entry` | no | append-only audit of platform actions that concern no single tenant (platform user login and MFA events, plan and feature catalog edits, platform setting values, business templates, agent releases). Actions on one tenant go to aud.audit_entry of that tenant instead. app_platform only. |
| `cfg.business_template` | no | platform-defined preset bundles per business type (CASUAL_DINING pilot; QSR, CAFE, CLOUD_KITCHEN later; FINE_DINING R3), versioned and shared by all tenants. Content: setting values, role template codes, sample stations and categories, document template defaults, reason codes. Applying one is a starting point, not a live link. |
| `cfg.platform_setting_value` | no | append-only revisions of platform-level overrides of a default (incl. compliance locks) and plan-level values (plan defaults per plt.plan_version). Platform data shared by all tenants; written only by app_platform, audited in aud.platform_audit_entry. The current value per (key, level, plan version) is the latest revision whose effective_from ≤ now(); CLEAR removes the override. |
| `cfg.setting_definition` | no | the code-defined setting registry is identical for every tenant (key, type and schema, platform default, allowed and lockable levels, entitlement, dependencies, sensitivity, offline relevance, effective timing). Seeded by migrations; app_runtime reads only. Every key cites the requirement that needs it (ADR-013 sprawl control). |
| `iam.permission` | no | the code-defined, versioned permission catalog (permissions-matrix) is identical for every tenant and is seeded by migrations. Tenant roles reference it by code. PLATFORM-realm permissions (platform.*) can never be granted to tenant roles. |
| `iam.role_template` | no | platform-maintained role templates (OWNER, ORG_ADMIN, BRANCH_MANAGER, SUPERVISOR, CASHIER, WAITER, HOST, KITCHEN_MANAGER, KITCHEN_STAFF, BARTENDER, EXPO, PACKER, …) shared by all tenants; tenants copy them into iam.role. |
| `iam.role_template_permission` | no | default permissions of each platform role template (the permissions-matrix defaults), shared by all tenants. |
| `ntf.notification_type` | no | code-defined catalog of staff notification types shared by all tenants, with platform default EN/BN texts ({placeholders}), default priority and target, acknowledgement and escalation policy, and whether the edge agent can raise it on the LAN while offline. Seeded by migrations; tenant overrides of texts are R2 (FR-NTF-004). |
| `plt.feature` | no | code-defined catalog of entitlement keys shared by all tenants (modules e.g. kds, channels e.g. channel.qr, limits e.g. limit.branches, limit.devices.pos, limit.users). Seeded by migrations; module dependency rules live in CFG (FR-CFG-006). |
| `plt.plan` | no | the package catalog is defined by the platform and shared by all tenants. Content (features, limits, price) lives in plt.plan_version. |
| `plt.plan_version` | no | immutable versions of a platform plan, shared by all tenants. Editing a published plan creates a new version; subscriptions keep their version until migrated. RETIRED = no longer sold, still valid for existing subscriptions. |
| `plt.plan_version_feature` | no | modules, channels and limits included in a plan version (platform catalog data, no tenant data). |
| `plt.platform_mfa_factor` | no | MFA factors of platform users (platform realm, no tenant). Tenant-user MFA (OWNER and ORG_ADMIN from R1, FR-IAM-009, CR-007) is iam.mfa_factor. |
| `plt.platform_session` | no | platform-console sessions of platform users (platform realm, no tenant). Only the SHA-256 of the opaque cookie token is stored. |
| `plt.platform_user` | no | platform staff (super admin, support, finance) belong to no tenant; they are a separate identity realm with their own login domain. No access for app_runtime/app_readonly. ACTIVE requires MFA enrolment (MFA mandatory for platform users from R1). |
| `plt.tenant` | yes | the tenant registry is the root of tenancy, so it has no tenant_id column (id IS the tenant id). It still has RLS (policy tenant_self: a runtime session sees only its own tenant row); create/suspend/reactivate run as app_platform from the platform console. Tenant lookup by slug before a tenant context exists goes through plt.resolve_tenant_by_slug(). |
| `prc.tax_profile_template` | no | NBR-derived tax profiles maintained by the platform and copied into a tenant at onboarding. [FR-PRC-003, Q-007, Q-153, Q-112, G-TAX] Seeded: RESTAURANT_STANDARD (VAT 5%, default, pilot), HOTEL_BAR_RESTAURANT (VAT 15%, 3★+ hotel / bar restaurant), CATERING (VAT 15%); the SD component exists but is disabled in the pilot profile. Values are [Verify] at gate G-TAX and re-reviewed after each national budget. |
| `prc.tax_profile_template_rule` | no | rules of a platform tax-profile template, keyed by tax-category code; copied to prc.tax_rule when a tenant adopts the template. [FR-PRC-003, Q-112] |
| `rpt.metric_definition` | no | identical published definitions for every tenant, changed only through change control. [FR-RPT-014, Q-221] Versioned definition of every report figure (gross_sales, discounts, net_sales, service_charge, vat, sd, total_billed, refunds, collected, tips, voids, cancellations, order_count, guest_count, aov, revenue_day). A changed definition gets a new version with its effective date; report columns link to it. |
| `syn.agent_release` | no | signed edge-agent releases offered to all tenants' agents through staged rollout (CANARY → PILOT → STABLE, rollout_percent). The agent refuses an artifact whose signature does not verify (FR-SYN-012 AC-2). Written by the platform (app_platform); agents read it. |

## 5. Privileged (SECURITY DEFINER) functions

These are the only paths that read across tenants before a tenant context exists. Each returns the minimum needed to set the context (usually a tenant id and a principal id), is owned by a BYPASSRLS role, and is granted to the roles listed.

| Function | Owner | Executable by | Purpose |
|---|---|---|---|
| `aud.ensure_audit_partitions(p_from date, p_months integer)` | `postgres` | app_platform | Creates the monthly partitions of aud.audit_entry from the month of p_from for p_months months, if missing, with comment, RLS, policy and TRUNCATE guard. Run by the maintenance job (app_platform) on the 1st of each month for 3 months ahead; the DEFAULT partition must stay empty (alert if not). [FR-AUD-005, retention-and-partitioning] |
| `intg.resolve_integration_account(p_provider text, p_mode text, p_merchant_ref text)` | `app_platform` | app_platform, app_runtime | Maps a provider callback's merchant reference to tenant and integration account before any tenant context exists (BR-INT-003). Returns only ids and status; the caller then sets app.tenant_id, verifies the signature and inserts into intg.webhook_inbox. SECURITY DEFINER owned by app_platform. |
| `ord.resolve_guest_token(p_token_sha256 bytea)` | `app_platform` | app_platform, app_runtime | Maps the SHA-256 of a guest cookie token to tenant, branch, session, token and table before any tenant context exists (ADR-012). Returns status facts only, so the API can answer 401 (unknown or expired), 410 SESSION_CLOSED (closed/cancelled session) or proceed; the request then runs in the tenant context. SECURITY DEFINER owned by app_platform. |
| `org.resolve_device_credential(p_token_hash bytea)` | `app_platform` | app_platform, app_runtime | Maps the SHA-256 of a presented device token to tenant, branch, device, role mode and status before any tenant context exists (ADR-012). Unknown, rotated or compromised credentials return no row (401). A credential revoked with the device (device_status = REVOKED, not yet wiped) still resolves so the API can answer DEVICE_REVOKED to everything except the final outbox upload and the wipe acknowledgement (BR-ORG-011); after wiped_at it never resolves again. SECURITY DEFINER owned by app_platform. |
| `org.resolve_pairing_code(p_code_hash bytea)` | `app_platform` | app_platform, app_runtime | Maps the SHA-256 of an entered pairing code to its device slot before any tenant context exists (FR-ORG-007). Only live codes (unused, not invalidated, not expired) resolve; everything else is PAIRING_CODE_INVALID. The exchange itself then runs in the tenant context. SECURITY DEFINER owned by app_platform. |
| `plt.resolve_tenant_by_slug(p_slug text)` | `app_platform` | app_platform, app_runtime | Resolves a tenant slug (admin subdomain or login tenant code, FR-IAM-001) to its id and status before any tenant context exists. Returns only these two columns. SECURITY DEFINER owned by app_platform (BYPASSRLS). |

## 6. Append-only tables

Protected by the trigger `core.forbid_update_delete()`. UPDATE is always rejected. DELETE is allowed only to `app_platform` with `SET LOCAL app.retention_purge = on`, for retention jobs and the training-data purge (FR-PLT-016); each purge writes an audit event.

`aud.audit_entry` · `aud.audit_entry_default` · `aud.platform_audit_entry` · `bil.credit_note` · `bil.credit_note_line` · `bil.invoice` · `bil.invoice_line` · `bil.invoice_tax_line` · `bil.receipt_print_log` · `cfg.dependency_check` · `cfg.platform_setting_value` · `cfg.setting_value` · `cfg.template_application` · `csh.business_day_carry_over` · `csh.cash_count` · `csh.cash_movement` · `csh.denomination_count` · `csh.z_report` · `cus.consent` · `iam.approval` · `kit.ticket_event` · `ord.order_event` · `pay.payment` · `pay.payment_status_event` · `pay.payment_verification` · `pay.refund` · `pay.refund_allocation` · `pay.refund_item` · `pay.refund_status_event` · `plt.entitlement_snapshot` · `syn.device_command_log` · `syn.offline_extension`

## 7. Table privileges by role

Number of tables in each schema on which the role holds each privilege. TRUNCATE, TRIGGER and REFERENCES are never held (990_hardening).

| Schema | `app_runtime` | `app_platform` | `app_readonly` |
|---|---|---|---|
| `aud` | INSERT 3, SELECT 3, UPDATE 2 | DELETE 2, INSERT 4, SELECT 4, UPDATE 2 | SELECT 3 |
| `bil` | INSERT 12, SELECT 12, UPDATE 6 | DELETE 12, INSERT 12, SELECT 12, UPDATE 12 | SELECT 12 |
| `cat` | INSERT 19, SELECT 19, UPDATE 19 | DELETE 19, INSERT 19, SELECT 19, UPDATE 19 | SELECT 19 |
| `cfg` | INSERT 6, SELECT 9, UPDATE 3 | DELETE 9, INSERT 9, SELECT 9, UPDATE 9 | SELECT 9 |
| `core` | INSERT 3, SELECT 3, UPDATE 1 | DELETE 4, INSERT 4, SELECT 4, UPDATE 4 | SELECT 4 |
| `csh` | INSERT 9, SELECT 9, UPDATE 4 | DELETE 9, INSERT 9, SELECT 9, UPDATE 9 | SELECT 9 |
| `cus` | INSERT 3, SELECT 3, UPDATE 2 | DELETE 3, INSERT 3, SELECT 3, UPDATE 3 | SELECT 2 |
| `iam` | INSERT 17, SELECT 20, UPDATE 16 | DELETE 20, INSERT 20, SELECT 20, UPDATE 20 | SELECT 13 |
| `intg` | INSERT 3, SELECT 3, UPDATE 3 | DELETE 3, INSERT 3, SELECT 3, UPDATE 3 | SELECT 2 |
| `kit` | INSERT 5, SELECT 5, UPDATE 4 | DELETE 5, INSERT 5, SELECT 5, UPDATE 5 | SELECT 5 |
| `ntf` | INSERT 2, SELECT 3, UPDATE 2 | DELETE 3, INSERT 3, SELECT 3, UPDATE 3 | SELECT 3 |
| `ord` | INSERT 11, SELECT 11, UPDATE 10 | DELETE 11, INSERT 11, SELECT 11, UPDATE 11 | SELECT 10 |
| `org` | INSERT 19, SELECT 19, UPDATE 19 | DELETE 19, INSERT 19, SELECT 19, UPDATE 19 | SELECT 17 |
| `pay` | INSERT 9, SELECT 9, UPDATE 2 | DELETE 9, INSERT 9, SELECT 9, UPDATE 9 | SELECT 9 |
| `plt` | INSERT 1, SELECT 10, UPDATE 1 | DELETE 13, INSERT 13, SELECT 13, UPDATE 13 | SELECT 10 |
| `prc` | INSERT 9, SELECT 11, UPDATE 9 | DELETE 11, INSERT 11, SELECT 11, UPDATE 11 | SELECT 11 |
| `rpt` | INSERT 13, SELECT 14, UPDATE 13 | DELETE 14, INSERT 14, SELECT 14, UPDATE 14 | SELECT 14 |
| `syn` | INSERT 9, SELECT 10, UPDATE 7 | DELETE 10, INSERT 10, SELECT 10, UPDATE 10 | SELECT 9 |
