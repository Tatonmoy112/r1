# Security test plan

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [threat model](README.md), [abuse cases](abuse-cases.md), [TC-SEC](../test-cases/TC-SEC.md), [test-cases README](../test-cases/README.md), [CI/CD pipeline](../infra/ci-cd-pipeline.md), [test-strategy](../../10-quality/test-strategy.md), [non-functional](../../04-requirements/non-functional.md), [rls-policies](../data-model/rls-policies.md)

This plan says how the controls named in the [threat model](README.md) are proven, and by which tool, at which stage and against which gate. It covers R1. It complements the [test strategy](../../10-quality/test-strategy.md): the strategy defines test levels in general, and this plan defines the security families and their gates. All test data is synthetic. No real personal data, card data or production credentials are used in any environment below production.

## 1. Families and where they run

| # | Family | Tool | Runs in | Gate |
|---|---|---|---|---|
| 1 | SAST | CodeQL (JS/TS) | `pr.yml`, every pull request | No new high finding |
| 2 | SCA and licences | `npm audit` and OSV-Scanner; licence allowlist; SBOM (CycloneDX via syft) on `main` | `pr.yml`, `nightly.yml`, `main.yml` | No high or critical with a fix available; no disallowed licence |
| 3 | Secret scanning | gitleaks on the diff and the history | `pr.yml` | 0 findings (NFR-SEC-004) |
| 4 | Authorization matrix | Generated Vitest/Supertest suite (§3) | `pr.yml` integration job | 100 % of operations × role templates pass |
| 5 | Tenant isolation | Testcontainers suite as `app_runtime` with RLS on, plus API probes (§4) | `pr.yml` integration job; migration dry-run RLS-coverage check | 0 cross-tenant rows or responses |
| 6 | Web application tests | Supertest and Playwright security specs (`To automate (security)` rows) | `pr.yml`, `rc.yml` | All P0 pass |
| 7 | DAST | OWASP ZAP (§2) | `rc.yml` on staging | 0 open high; mediums triaged before release |
| 8 | Offline, LAN and agent | Hardware-lab harness and manual site checks (§5) | Hardware lab per agent release; pilot site before go-live | All P0 pass; site checks signed in the site survey |
| 9 | Rate limits | k6 and Supertest boundary scripts (§7) | `pr.yml` (CI limits), `rc.yml` (staging limits) | Limits as in NFR-SEC-006 |
| 10 | Penetration test | External vendor (§8) | Staging and the pilot site, before go-live | No open high or critical |

Test-case IDs appear in test names (`it('TC-NFR-SEC-002-51 …')`), as the [CI/CD pipeline](../infra/ci-cd-pipeline.md#2-required-checks-on-every-pr-branch-protection) requires, so the results can be counted per threat.

## 2. DAST scope (staging)

- **In scope:**
  - the QR storefront and guest API (`/api/v1/guest/*`);
  - admin web and admin operations;
  - auth endpoints (`iam_login`, `iam_requestPasswordReset`, `iam_completePasswordReset`);
  - device pairing (`org_pairDevice`);
  - report and audit exports.
- **Authenticated scans** use synthetic users of `fx-pilot`, one per role template, and a guest session.
- **Out of scope for ZAP:** the edge-agent LAN API and printers. These are covered by §5 and the pen test.
- **Rules:**
  - active scan with the API definition imported from `api/openapi.yaml`;
  - the CSP, CORS and cookie-flag passive rules are set to fail;
  - rate limits are raised for the scanner's IP only on staging.

## 3. Generated authorization-matrix tests

- **Generator.** The suite is generated from `api/openapi.yaml`. For every operation it reads `x-permission` and `x-offline`. For every role template in the [permissions matrix](../../04-requirements/permissions-matrix.md), it calls the operation:
  - once with a user who holds the permission;
  - once with a user who does not.
- **Pseudo-permissions:**

  | Pseudo-permission | Accepted | Refused |
  |---|---|---|
  | `public` | without credentials | — |
  | `guest-session` | only with a guest cookie | staff, device and admin credentials (THR-QR-13) |
  | `device` | only with a device token of the same branch | user sessions; revoked or suspended devices |
  | `authenticated` | any signed-in user of the tenant | anonymous calls |

- **Scope.** Branch-scoped permissions are also called against another branch (THR-AUTH-12).
- **Build-time checks:**
  - an operation without `x-permission` fails the build (BR-IAM-008, TC-IAM-005-01);
  - a role template that grants a permission missing from the matrix fails the build.
- **Covering test cases:** TC-IAM-003-06, TC-ORD-001-06, TC-IAM-005-02, TC-IAM-012-01, TC-IAM-012-02.

## 4. Tenant-isolation suite

**RLS (database level):**
- every tenant table has RLS enabled and forced, which the migration dry-run checks;
- without a tenant set, `app_runtime` sees nothing (fail-closed);
- with tenant A set, B's rows are invisible and inserts for B are rejected;
- `app_runtime` cannot DELETE or TRUNCATE, and append-only tables refuse UPDATE;
- only the platform module uses the `app_platform` pool.

**API probes:**
- every operation is called with tenant B's credentials and tenant A's IDs;
- cache keys are probed with forged Host and forwarded headers;
- realtime rooms and the agent fan-out are checked;
- idempotency keys are reused across tenants;
- export links are opened across tenants and users.

**Covering test cases:** TC-NFR-SEC-001-01, TC-NFR-SEC-001-02, TC-NFR-SEC-001-51..55, TC-IAM-005-04, TC-IAM-005-05, TC-ORD-020-04.

## 5. Offline, LAN and edge-agent tests

These run in the [hardware lab](../hardware-lab.md) for every agent release before CANARY, and again at the pilot site before go-live.

| Area | Checks | Test cases |
|---|---|---|
| WSS certificate | Plain HTTP and WS refused; publicly trusted certificate for the agent hostname; renewal ≥ 14 days before expiry; CSR only, the key never leaves the box; a new key on replacement | TC-NFR-SEC-007-01, TC-NFR-SEC-008-01, TC-NFR-SEC-008-02 |
| Local Network Access and DNS rebinding | LNA granted at pairing and re-granted after reset; the router's rebinding protection detected by the site probe; the agent refuses a foreign Host or Origin | TC-NFR-SEC-007-02, TC-NFR-SEC-007-51 |
| Rogue LAN host | Impersonation of the agent fails TLS; unauthenticated agent endpoints refused; guest Wi-Fi cannot reach printers, the drawer or the agent | TC-NFR-SEC-007-52, TC-NFR-SEC-007-53, TC-NFR-SEC-007-54, TC-SYN-004-03 |
| Device token revoke | A revoked device is refused by the cloud and by the agent; outbox upload, then wipe; commands after revocation quarantined; a revoked agent cannot sync or get a certificate | TC-ORG-009-01, TC-ORG-009-02, TC-ORG-009-03, TC-NFR-SEC-008-52 |
| Agent updates | Bad signature refused; downgrade refused; rollback on failed health check | TC-SYN-012-02, TC-NFR-SEC-008-51 |
| Offline data | No plaintext PIN or card data in the local store; verifiers only for branch staff; tampered commands rejected on sync | TC-SYN-001-03, TC-NFR-SEC-005-51, TC-SYN-003-51, TC-SYN-003-05 |
| Printing | Branch-bound print jobs; printer control bytes stripped | TC-KIT-006-51, TC-KIT-006-52 |

## 6. Webhooks and callbacks

R1 has no gateway callbacks: card terminals and MFS are recorded manually. When online payments arrive in R2, this family is added:
- signature or server-side verification of every callback (BR-INT-003, BR-PAY-006);
- amount and currency matched to the intent (BR-PAY-007);
- deduplication through `intg.webhook_inbox` (BR-PAY-009);
- replay and flood tests;
- a generic response body.

The R1 test for duplicate internal events (TC-PAY-008-02) already covers the inbox deduplication path.

## 7. Rate-limit tests

| Limit (NFR-SEC-006) | Test cases |
|---|---|
| QR submit, service requests and login per minute | TC-NFR-SEC-006-01, TC-QR-014-01 |
| Menu and session start per IP; menu scraping | TC-QR-014-03, TC-NFR-SEC-006-51 |
| Password reset per account and IP | TC-NFR-SEC-006-52 |
| Pairing code failures | TC-ORG-007-02 |
| Sync uploads and number leases per device | TC-NFR-SEC-006-53 |
| Exports per tenant | TC-NFR-SEC-006-54 |
| Session PIN across browsers | TC-NFR-SEC-006-55, TC-QR-005-02 |
| Login and PIN lockouts | TC-IAM-007-03, TC-IAM-002-02 |

Every limit returns 429 `RATE_LIMITED` with `Retry-After`. Tests also assert that a limit on one tenant does not slow another tenant.

## 8. Penetration test before go-live

- **When:**
  - on staging, on the release candidate that will go to the pilot;
  - then at the pilot site after installation.

  Both must finish before the go-live gates are signed. The site part runs after the G-SITE survey, so its findings feed G-SITE (APR-005). The data-protection findings feed G-LEGAL (APR-004).
- **Scope:**
  - the QR storefront and guest API;
  - admin and platform web, including support access grants;
  - the device pairing and revocation flow;
  - the edge agent on the LAN: certificate, rebinding, rogue host, token handling and update channel;
  - the branch network: printers, drawer and guest Wi-Fi segmentation;
  - tenant isolation with two synthetic tenants;
  - the abuse cases in [abuse-cases](abuse-cases.md).
- **Out of scope:**
  - denial-of-service load against shared provider infrastructure;
  - social engineering of real staff;
  - production data.
- **Exit:**
  - no open high or critical finding;
  - each medium finding has an owner and a date;
  - each finding is added to the relevant flow file as a threat row with its fix and a verifying test case (README §7).

## 9. Mapping: test family to test cases

| Family | Test cases |
|---|---|
| SAST, SCA, secrets, licences | TC-NFR-SEC-002-01, TC-NFR-SEC-004-01 |
| Web application (ASVS L2) | TC-NFR-SEC-002-51, TC-NFR-SEC-002-52, TC-NFR-SEC-002-53, TC-NFR-SEC-002-54, TC-NFR-SEC-002-55, TC-NFR-SEC-002-56, TC-NFR-SEC-002-57, TC-ORD-011-03, TC-PRC-012-01 |
| Authentication and sessions | TC-IAM-001-01, TC-IAM-001-02, TC-IAM-007-03, TC-IAM-007-04, TC-IAM-008-02, TC-IAM-008-04, TC-IAM-012-03, TC-NFR-SEC-005-01 |
| Approvals and separation of duties | TC-IAM-006-02, TC-IAM-006-03, TC-IAM-006-06, TC-PAY-010-02, TC-CSH-005-02, TC-RPT-005-03 |
| Authorization matrix | TC-IAM-003-06, TC-ORD-001-06, TC-IAM-005-01, TC-IAM-005-02, TC-IAM-003-03, TC-IAM-004-01 |
| Tenant isolation | TC-NFR-SEC-001-01, TC-NFR-SEC-001-02, TC-NFR-SEC-001-51, TC-NFR-SEC-001-52, TC-NFR-SEC-001-53, TC-NFR-SEC-001-54, TC-NFR-SEC-001-55, TC-IAM-005-04, TC-IAM-005-05 |
| Guest and QR | TC-QR-001-03, TC-QR-004-04, TC-QR-005-02, TC-QR-005-03, TC-QR-011-51 |
| Financial integrity | TC-PAY-007-51, TC-PAY-008-03, TC-PAY-011-02, TC-BIL-006-01, TC-CSH-003-03, TC-AUD-001-02, TC-AUD-001-51 |
| Privacy and secrets | TC-NFR-PRIV-001-01, TC-CUS-008-51, TC-RPT-013-03, TC-NFR-SEC-004-51, TC-AUD-001-03 |
| Platform support | TC-PLT-011-01, TC-PLT-011-03, TC-PLT-011-04, TC-PLT-011-06, TC-PLT-011-51 |
| Offline, LAN, agent | See §5 |
| Rate limits | See §7 |
| Encryption in transit and at rest | TC-NFR-SEC-003-01 |

## 10. CI gates summary

| Stage | Workflow | Security gates |
|---|---|---|
| Pull request | `pr.yml` | SAST, SCA and licences, secret scan, generated authorization suite, tenant-isolation suite, RLS coverage on migrations, `docs.yml` threat coverage |
| Merge to main | `main.yml` | SBOM and image signing |
| Release candidate | `rc.yml` | DAST (ZAP), staging rate limits, Playwright security specs, offline suite |
| Agent release | `agent-release.yml` | Hardware-lab §5 checks before CANARY; signature verified at every stage |
| Release | `release.yml` | All the gates above green on the same digests; for R1 go-live, the pen-test exit criteria (§8) met and G-SITE, G-LEGAL signed |
| Nightly | `nightly.yml` | Full dependency audit and full security suite |
