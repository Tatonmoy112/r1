# Threat model — Back-office configuration and catalog publish (ADM)

> Status: Approved v1.0 (Wave C, APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [threat model](../README.md), [abuse cases](../abuse-cases.md), [security-architecture](../../../07-architecture/security-architecture.md), [FR-CFG](../../../04-requirements/functional/FR-CFG.md), [FR-CAT](../../../04-requirements/functional/FR-CAT.md), [FR-RPT](../../../04-requirements/functional/FR-RPT.md), [TC-CFG](../../test-cases/TC-CFG.md), [TC-SEC](../../test-cases/TC-SEC.md)

**FRs in scope:** FR-CFG-001, FR-CFG-002, FR-CFG-003, FR-CFG-004, FR-CFG-005, FR-CFG-006, FR-CFG-007, FR-CFG-008, FR-CFG-009, FR-CFG-010, FR-CFG-011, FR-CFG-013, FR-CFG-014, FR-CAT-003, FR-CAT-004, FR-CAT-005, FR-CAT-010, FR-CAT-012, FR-ORG-001, FR-ORG-002, FR-ORG-003, FR-ORG-004, FR-ORG-005, FR-ORG-006, FR-ORG-010, FR-RPT-001, FR-RPT-002, FR-RPT-003, FR-RPT-004, FR-RPT-005, FR-RPT-006, FR-RPT-007, FR-RPT-011, FR-RPT-013, FR-RPT-014, FR-AUD-002, FR-AUD-003, FR-AUD-005, FR-PRC-001, FR-PRC-003, FR-IAM-003

Owners and managers use the admin web to configure settings and enablement, edit the catalog and prices, publish catalog versions to branches, run reports and exports, and read the audit log. The tenant admin is trusted with their own tenant's data, so the main concerns here are account takeover, insiders inside the tenant, harm to guests through published content, and leaks across branches or tenants.

## Data flow

```mermaid
flowchart LR
  subgraph INET["Internet: untrusted"]
    A["Owner or manager browser"]
  end
  subgraph CLOUD["Cloud VPC: trusted"]
    API["API admin operations"]
    PUB["Catalog publish and validation"]
    EXP["Export worker"]
    DB[("PostgreSQL with RLS")]
    OBJ[("Object storage: exports, images")]
    SM["Secret manager"]
  end
  subgraph LAN["Branch LAN: semi-trusted"]
    DEV["Staff devices"]
  end
  A -->|"session cookie, CSRF token"| API
  API --> DB
  API --> PUB
  PUB -->|"published version"| DEV
  API --> EXP
  EXP --> OBJ
  OBJ -->|"expiring link"| A
  API -->|"secret references only"| SM
```

## Assets and entry points

- **Assets:** settings and their versions (`cfg.setting_value`, `cfg.config_version`); catalog versions (`cat.catalog_version`); price lists and tax rates; document templates; report and audit exports (`rpt.export_job`); audit entries (`aud.audit_entry`); integration secrets held as references.
- **Entry points:** `cfg_setTenantSetting`, `cfg_setBranchSetting`, `cfg_lockSetting`, `cfg_setEnablement`, `cfg_confirmDrain`, `cfg_createDocumentTemplate`, `cat_validateCatalog`, `cat_publishCatalog`, `cat_rollbackCatalog`, `prc_batchUpdatePriceListEntries`, `rpt_createExport`, `aud_listAuditEntries`, `aud_createAuditExport`.

## Threats

| THR | STRIDE | Threat | Entry point / asset | L | I | Risk | Controls | Residual | Verified by |
|---|---|---|---|---|---|---|---|---|---|
| THR-ADM-01 | S | A phished or reused owner password is used to change prices, settings or roles | `iam_login` · admin session | M | H | High | Lockout (BR-IAM-011); 30-minute idle timeout (FR-IAM-008); every change audited with old and new value (`config.settings.changed`, FR-CFG-007); TOTP MFA mandatory for OWNER and ORG_ADMIN from R1 (FR-IAM-009, BR-IAM-013, CR-007) | Low: the password alone is not enough for the roles that change prices, settings and roles; a real-time phishing proxy remains possible and is caught by the audit trail | TC-IAM-008-01, TC-CFG-007-02, TC-IAM-009-03 |
| THR-ADM-02 | T | A malicious or compromised admin puts script into product names or images served to guests | `cat_publishCatalog` · `cat_getGuestMenu` | M | M | Medium | Output encoding and CSP on every app (NFR-SEC-002); image type, size and count checks | Low | TC-NFR-SEC-002-52, TC-CAT-003-03 |
| THR-ADM-03 | T | Legally required invoice fields are removed from a template | `cfg_createDocumentTemplate` | L | H | Medium | Mandatory fields cannot be removed (BR-CFG-009) | Low | TC-CFG-009-02 |
| THR-ADM-04 | T | A catalog is published without tax category or routing to dodge validation | `cat_publishCatalog` · `cat_validateCatalog` | L | M | Low | Publish is atomic and blocked by validation errors (BR-CAT-003, BR-CAT-014) | Low | TC-CAT-003-01, TC-CAT-012-02 |
| THR-ADM-05 | R | An admin denies a price, setting or catalog change | `cfg.config_version` · `catalog.version.published` | M | M | Medium | Versioned and audited configuration (BR-CFG-008, FR-CFG-007); immutable catalog versions with rollback as a new version (BR-CAT-013) | Low | TC-CFG-007-02, TC-CAT-012-04 |
| THR-ADM-06 | R | Audit entries are changed or deleted by someone with database access | `aud.audit_entry` | L | H | Medium | Insert-only at the database permission level (BR-AUD-001, `core.forbid_update_delete()`); per-tenant hash chain with external checkpoints (BR-AUD-006) | Low | TC-AUD-001-02, TC-AUD-001-51 |
| THR-ADM-07 | I | Bulk export of customer personal data by an admin or a hijacked admin session | `rpt_createExport` · `cus_executeExport` | M | H | High | Personal-data columns need `customers.data.export` (FR-RPT-013 AC-3); exports audited, links expire and are user-bound (BR-PLT-015) | Medium: an owner may legitimately export their own customers; audit deters but does not prevent | TC-RPT-013-03, TC-RPT-013-02, TC-NFR-SEC-001-51 |
| THR-ADM-08 | I | Integration secrets are shown in configuration screens or revisions | `cfg_getEffectiveConfig` · secret manager | L | H | Medium | Secrets only in the secret manager, referenced by ID (BR-INT-002, NFR-SEC-004) | Low | TC-NFR-SEC-004-51 |
| THR-ADM-09 | I | A branch manager reads other branches' reports or audit entries | `rpt_getSalesSummary` · `aud_listAuditEntries` | M | M | Medium | Report and audit data filtered by branch scope on the server (BR-RPT-003, BR-AUD-004) | Low | TC-RPT-001-03, TC-AUD-002-02 |
| THR-ADM-10 | D | Heavy reports or exports slow the tenant or the platform | `rpt_createExport` · `aud_createAuditExport` | M | M | Medium | Background exports (FR-RPT-013); per-tenant export caps (NFR-SEC-006) | Low | TC-NFR-SEC-006-54, TC-RPT-013-01 |
| THR-ADM-11 | D | Disabling a channel mid-service orphans open orders | `cfg_setEnablement` · `cfg_confirmDrain` | L | M | Low | Disabling drains in-flight transactions (BR-CFG-014) | Low | TC-CFG-014-01 |
| THR-ADM-12 | E | A branch admin overrides a setting the tenant locked | `cfg_setBranchSetting` · `cfg_lockSetting` | M | M | Medium | Writes only at allowed levels (BR-CFG-003); locks need `config.setting.lock` | Low | TC-CFG-002-01, TC-CFG-002-04 |
| THR-ADM-13 | E | A module or channel is enabled beyond the plan's entitlement | `cfg_setEnablement` | M | M | Medium | Enablement never exceeds entitlement (BR-CFG-005) | Low | TC-CFG-004-02, TC-CFG-005-02 |
| THR-ADM-14 | E | A manager without the permission edits prices or products | `prc_batchUpdatePriceListEntries` · `cat_publishCatalog` | M | M | Medium | Permissions `pricing.price.manage` and `catalog.product.manage` checked server-side (BR-IAM-008) | Low | TC-PRC-001-04, TC-CAT-003-04 |
