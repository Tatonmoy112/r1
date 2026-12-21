# Test Cases — AUD (Audit: append-only log, viewer, reason codes, retention, support visibility)

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [test-cases README](README.md), [FR-AUD](../../04-requirements/functional/FR-AUD.md), [edge-cases](../../10-quality/edge-cases.md)

Execution fields for every row: Actual result: — · Status: Not run · Last run: —

### FR-AUD-001 — Append-only audit log of security, configuration and financial events (who, what, when, where, before/after)

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-AUD-001-01 | FR-AUD-001 AC-1 | none | A refund writes exactly one audit entry atomically with the refund | Integration | Positive | `fx-open-service` · paid check · BRANCH_MANAGER approver | 1. Request, approve and complete a refund. 2. Inject a failure after the audit insert in a second run. | 1. One entry with actor, approver, amount before/after, reason in the same transaction. 2. Neither refund nor audit row persisted | `pay_requestRefund` `pay_approveRefund` `pay_completeRefund` `aud_listAuditEntries` `payments.refund.completed` | P0 | S1 | To automate (integration) | CI |
| TC-AUD-001-02 | FR-AUD-001 AC-2 | none | The application DB role cannot UPDATE, DELETE or TRUNCATE audit entries | Security | Negative | Data-model tests (T5, T6, T9) · role `app_runtime` | 1. UPDATE an audit row. 2. DELETE it. 3. TRUNCATE the table. | All denied (42501 or the append-only trigger P0001); rows unchanged | UI-only | P0 | S1 | To automate (security) | CI |
| TC-AUD-001-03 | FR-AUD-001 AC-3 | none | Secrets never enter audit entries | Security | Negative | Password change, PIN reset, device pairing | 1. Perform each. 2. Search audit before/after fields for the password, hash, PIN, token. | Entries exist; sensitive fields masked; no secret or hash present | `iam_changePassword` `iam_resetPin` `org_pairDevice` `aud_getAuditEntry` | P0 | S1 | To automate (security) | CI |
| TC-AUD-001-04 | FR-AUD-001 AC-1 | none | An audit entry carries the full context | Integration | Positive | Offline void replayed with an approver | 1. Replay a void made offline. 2. Read the entry. | Fields: id, tenant, branch, server time, client time, actor, approver, `self_approved`, action, resource, before/after, reason, correlation ID, device ID, offline flag | `syn_uploadCommands` `aud_getAuditEntry` | P0 | S2 | To automate (integration) | CI |

### FR-AUD-002 — Audit viewer with filters and export

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-AUD-002-01 | FR-AUD-002 AC-1 | none | Filtering "voids by cashier X last week" lists matching entries with order links | E2E | Positive | Voids by cashiers X and Y over two weeks | 1. Filter action group voids, actor X, last 7 days. | Only X's voids of last week; each links to its order; paginated | `aud_listAuditEntries` | P0 | S3 | To automate (e2e) | Test |
| TC-AUD-002-02 | FR-AUD-002 AC-2 | none | A Branch A manager does not see Branch B entries | Security | Negative | Entries in A and B · manager scoped to A | 1. List entries without a branch filter. 2. Get a Branch B entry by ID. | 1. Only A. 2. 404 `NOT_FOUND` or 403 `PERMISSION_DENIED` | `aud_listAuditEntries` `aud_getAuditEntry` | P0 | S1 | To automate (security) | CI |
| TC-AUD-002-03 | FR-AUD-002 AC-1 | none | CSV export works and is itself audited | Integration | Positive | AUDITOR with `audit.log.export` | 1. Request an export for one month. 2. Download when ready. 3. Request a range above the maximum. | 1–2. `audit.export.completed`; CSV matches the filter; export audited. 3. `AUDIT_RANGE_TOO_LARGE` | `aud_createAuditExport` `aud_getAuditExport` `audit.export.completed` | P0 | S2 | To automate (integration) | CI |
| TC-AUD-002-04 | FR-AUD-002 AC-1 | none | Export links expire | Integration | Boundary | Completed export past its link lifetime | 1. Download. | `AUDIT_EXPORT_EXPIRED` | `aud_getAuditExport` | P1 | S3 | To automate (integration) | CI |

### FR-AUD-003 — Mandatory reason codes for sensitive actions

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-AUD-003-01 | FR-AUD-003 AC-1 | none | A void without a reason is rejected | Integration | Negative | `fx-open-service` · fired item | 1. Void without a reason code. 2. With an unknown reason code. | 1. 422 `REASON_REQUIRED`. 2. 422 `REASON_CODE_UNKNOWN`; item unchanged | `ord_voidItem` | P0 | S2 | To automate (integration) | CI |
| TC-AUD-003-02 | FR-AUD-003 AC-2 | none | Reason OTHER requires a note | Integration | Negative | Discount, paid-out, refund, no-sale actions | 1. Each with OTHER and no note. 2. With OTHER and a note. | 1. 422 `REASON_NOTE_REQUIRED`. 2. Accepted | `ord_applyItemDiscount` `csh_recordPaidOut` `pay_requestRefund` `csh_openDrawerNoSale` | P0 | S2 | To automate (integration) | CI |
| TC-AUD-003-03 | FR-AUD-003 AC-1 | none | Tenants manage reason lists; system codes are protected | Integration | Negative | ORG_ADMIN · system OTHER code | 1. Create a void reason "Guest changed mind". 2. Archive system OTHER. 3. Create a duplicate code. | 1. Created; `audit.reason_code.changed`. 2. `REASON_CODE_SYSTEM`. 3. `REASON_CODE_TAKEN` | `aud_createReasonCode` `aud_archiveReasonCode` `audit.reason_code.changed` | P0 | S3 | To automate (integration) | CI |

### FR-AUD-005 — Audit retention policy

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-AUD-005-01 | FR-AUD-005 AC-1 | none | Entries older than the hot window are retrievable through an archive request within 24 h | Integration | Positive | Entries in a monthly partition moved to cold storage | 1. Request archive retrieval for that month. 2. Wait for completion. | Request accepted; entries retrievable ≤ 24 h; request audited | `aud_requestArchiveRetrieval` `aud_getRetentionPolicy` | P0 | S2 | To automate (integration) | Staging |
| TC-AUD-005-02 | FR-AUD-005 AC-2 | none | No deletion job exists in R1 and the default retention is at least 6 years | Integration | Negative | Retention policy · job registry | 1. Read the policy. 2. List scheduled jobs. 3. Try a purge as `app_runtime`. | 1. ≥ 6 years per class. 2. No audit/financial purge job. 3. Denied | `aud_getRetentionPolicy` | P0 | S1 | To automate (integration) | CI |

### FR-AUD-006 — Tenant can see all platform-support access to its data

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-AUD-006-01 | FR-AUD-006 AC-1 | EC-068 | The owner sees each support read under a grant | Integration | Positive | Active grant G · support views order 42 at 14:05 | 1. OWNER opens the audit with the "Support access" filter. | Entry "Support user S viewed Order 42 at 14:05 (grant G, reason …)"; grant lifecycle entries listed too | `aud_listAuditEntries` `plt_listTenantSupportAccessGrants` | P0 | S1 | To automate (integration) | CI |
| TC-AUD-006-02 | FR-AUD-006 AC-1 | none | Platform-side audit records the same access | Integration | Positive | Same as TC-AUD-006-01 | 1. Platform super admin lists platform audit entries. | Matching entry with `supportGrantId` | `aud_listPlatformAuditEntries` | P0 | S2 | To automate (integration) | CI |
