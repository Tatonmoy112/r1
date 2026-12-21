# Threat model (D-11)

> Status: Approved v1.0 (Wave C, APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [security-architecture](../../07-architecture/security-architecture.md), [non-functional](../../04-requirements/non-functional.md), [abuse cases](abuse-cases.md), [security test plan](security-test-plan.md), [TC-SEC](../test-cases/TC-SEC.md), [risk register](../../12-project-management/risk-register.md), [ADR-003](../../11-adr/ADR-003-postgresql-multitenancy-rls.md), [ADR-007](../../11-adr/ADR-007-offline-edge-agent.md), [ADR-012](../../11-adr/ADR-012-authentication-devices-pin.md)

This is the R1 threat model of the restaurant POS. [security-architecture §2](../../07-architecture/security-architecture.md) lists threats per surface. This model goes one level deeper: it walks each R1 business flow, names the concrete operations, events and tables involved, rates each threat, names the controls already in the design, and links every threat to a test case that proves the control works.

## 1. Method

1. **One file per data flow.** Each of the 11 R1 flows in §4 has a file under [flows/](flows/). Each file has:
   - the FRs it covers;
   - a data-flow diagram with trust boundaries;
   - its assets and entry points;
   - one threat table.

   Together, the flows cover every R1 FR.
2. **STRIDE per flow.** Every flow is checked for Spoofing, Tampering, Repudiation, Information disclosure, Denial of service and Elevation of privilege. A flow needs at least one threat per letter, or a `## Not applicable` line that explains why. All 11 flows have all six letters.
3. **Rating: likelihood × impact.** Each threat is rated **before** the controls are counted:

   | L × I | I = L (1) | I = M (2) | I = H (3) |
   |---|---|---|---|
   | **L = H (3)** | Medium (3) | High (6) | High (9) |
   | **L = M (2)** | Low (2) | Medium (4) | High (6) |
   | **L = L (1)** | Low (1) | Low (2) | Medium (3) |

   Score ≥ 6 is High, 3–4 is Medium and ≤ 2 is Low, the same bands as the [risk register](../../12-project-management/risk-register.md).
   - *Likelihood* means how easily a realistic adversary in Bangladesh casual dining could do it: a guest, a staff member, a thief, a LAN host, a tenant admin, platform staff or an internet attacker.
   - *Impact* means harm to money, tax compliance, personal data, tenant isolation or service.
4. **Controls cite real IDs.** Every control names at least one requirement or design element, and the checker below verifies that each one exists:
   - an FR, NFR, BR or ADR;
   - an `operationId` with its `x-permission` and `x-offline`;
   - an event, or a `schema.table`.
5. **Residual risk.** This is the risk left after the controls, rated Low, Medium or High, with a note on why. Medium and High residuals feed the risk register (§6).
6. **Verified by.** Every threat names at least one existing test case. Where no test case covered a control, a new one was added to [TC-SEC](../test-cases/TC-SEC.md), numbered from 51 in each section.
7. **Checked by tooling.** `tools/doc-qa/threat-coverage.mjs` checks every flow file:
   - the table format;
   - STRIDE completeness;
   - that every cited ID and test case exists;
   - FR coverage.

   It also writes the coverage table in §4.

## 2. Assets

| Asset | Where it lives | Worst outcome |
|---|---|---|
| Tenant business data (orders, checks, invoices, payments, cash) | PostgreSQL, shared schema with RLS ([ADR-003](../../11-adr/ADR-003-postgresql-multitenancy-rls.md)) | Another tenant reads or changes it |
| Money and tax records (invoice series, credit notes, cash movements, Z reports) | `bil.invoice`, `bil.invoice_series`, `csh.cash_movement` | Theft hidden by edited or missing records; NBR non-compliance |
| Personal data (customer phone and name, staff identity) | `cus.customer_profile`, `iam` schema | Leak, or misuse beyond its purpose (NFR-PRIV-001) |
| Credentials (passwords, PINs, device tokens, approval tokens, guest session cookie) | `iam` and `org` schemas, device store, browser cookie | Impersonation of staff, devices or guests |
| Edge-agent identity (private key, certificate) and its mirror | Agent appliance (`org.edge_agent`) | LAN impersonation; branch data exposure |
| Audit trail | `aud.audit_entry`, `aud.platform_audit_entry` | Actions that cannot be proven or denied |
| Printers and cash drawer | Branch LAN | Fake KOTs and receipts; drawer opened without a sale |
| Service availability during trading hours | Cloud, branch LAN, edge agent | Lost sales, kitchen stoppage |

## 3. Trust boundaries

```mermaid
flowchart LR
  subgraph INET["Internet: untrusted"]
    GUEST["Guest phones: QR"]
    ADMIN["Owner and manager browsers"]
    PLAT["Platform staff browsers"]
    ATT["Attackers, scrapers"]
  end
  subgraph LAN["Branch LAN: semi-trusted"]
    DEV["Paired staff devices: POS, waiter, KDS"]
    AGENT["Edge agent"]
    PRN["Printers and cash drawer"]
    GW["Guest Wi-Fi, isolated"]
  end
  subgraph CLOUD["Cloud VPC: trusted"]
    EDGE["CDN, WAF, load balancer"]
    API["API: guest, staff, admin, platform realms"]
    DB[("PostgreSQL with RLS forced")]
    SM["Secret manager"]
    AUD[("Audit and hash-chain checkpoints")]
  end
  GUEST -->|"HTTPS: table token, guest cookie"| EDGE
  ADMIN -->|"HTTPS: session cookie, CSRF"| EDGE
  PLAT -->|"HTTPS: platform realm, MFA"| EDGE
  ATT -.-> EDGE
  EDGE --> API
  API --> DB
  API --> AUD
  API --> SM
  DEV -->|"HTTPS: device token, PIN session"| EDGE
  DEV -->|"WSS on LAN: device token"| AGENT
  AGENT -->|"HTTPS: replay, leases, updates"| EDGE
  AGENT -->|"ESC/POS"| PRN
  GW -.->|"blocked by segmentation"| PRN
```

**Internet: untrusted.** Every request is authenticated per realm (guest, staff, admin or platform) or is one of the few `public` operations, which are rate-limited (NFR-SEC-006).

**Branch LAN: semi-trusted.** Devices must still prove who they are with device tokens. The agent proves its identity with a publicly trusted certificate (NFR-SEC-007). Printers cannot authenticate, which is why segmentation is a go-live condition ([KIT](flows/kit.md)).

**Cloud VPC: trusted.** The tenant is taken from credentials only. RLS is the second line of defence.

## 4. Flows

| Code | Flow | File | Main adversaries |
|---|---|---|---|
| QR | QR dine-in | [flows/qr.md](flows/qr.md) | Guest, prankster, scraper |
| WTR | Waiter service | [flows/wtr.md](flows/wtr.md) | Insider waiter |
| POS | POS order and pay | [flows/pos.md](flows/pos.md) | Insider cashier |
| KIT | Kitchen and printing | [flows/kit.md](flows/kit.md) | Rogue LAN host, kitchen staff |
| SYN | Offline sync and edge agent | [flows/syn.md](flows/syn.md) | Rogue LAN host, thief, insider offline |
| DEV | Device pairing and revocation | [flows/dev.md](flows/dev.md) | Thief, rogue device |
| AUTH | Staff auth, PIN and approvals | [flows/auth.md](flows/auth.md) | Internet attacker, insider |
| ADM | Back-office configuration and catalog publish | [flows/adm.md](flows/adm.md) | Malicious or hijacked tenant admin |
| SUP | Platform support access | [flows/sup.md](flows/sup.md) | Platform insider, account takeover |
| PAY | Payments: manual MFS, refunds, voids | [flows/pay.md](flows/pay.md) | Insider cashier |
| TEN | Tenant onboarding and isolation | [flows/ten.md](flows/ten.md) | Other tenants, code defects |

Coverage, generated by `threat-coverage.mjs`:

<!-- threat-coverage:start -->
Threat flows: 11 · threats: 128 · High residual: 2 · R1 FRs in a flow's scope: 217/217.

| Flow | Threats | S | T | R | I | D | E | High risk | High residual |
|---|---|---|---|---|---|---|---|---|---|
| [ADM](flows/adm.md) | 14 | 1 | 3 | 2 | 3 | 2 | 3 | 2 | 0 |
| [AUTH](flows/auth.md) | 13 | 4 | 2 | 1 | 2 | 1 | 3 | 6 | 0 |
| [DEV](flows/dev.md) | 9 | 2 | 1 | 1 | 2 | 1 | 2 | 1 | 1 |
| [KIT](flows/kit.md) | 10 | 2 | 2 | 2 | 2 | 1 | 1 | 2 | 1 |
| [PAY](flows/pay.md) | 13 | 2 | 3 | 2 | 1 | 1 | 4 | 5 | 0 |
| [POS](flows/pos.md) | 11 | 2 | 3 | 1 | 2 | 1 | 2 | 5 | 0 |
| [QR](flows/qr.md) | 14 | 3 | 3 | 1 | 3 | 2 | 2 | 4 | 0 |
| [SUP](flows/sup.md) | 10 | 2 | 1 | 1 | 2 | 1 | 3 | 2 | 0 |
| [SYN](flows/syn.md) | 13 | 3 | 3 | 1 | 2 | 2 | 2 | 3 | 0 |
| [TEN](flows/ten.md) | 11 | 2 | 2 | 1 | 2 | 2 | 2 | 2 | 0 |
| [WTR](flows/wtr.md) | 10 | 1 | 3 | 1 | 2 | 1 | 2 | 0 | 0 |
<!-- threat-coverage:end -->

**Totals by STRIDE:**

| Letter | Count |
|---|---|
| S | 24 |
| T | 26 |
| R | 14 |
| I | 23 |
| D | 15 |
| E | 26 |

**Totals by rating:**

| Rating | Before controls | Residual |
|---|---|---|
| High | 32 | 2 |
| Medium | 70 | 14 |
| Low | 26 | 112 |

After CR-007 (Baseline v1.3) THR-AUTH-01 and THR-ADM-01 moved from Medium to Low residual: owner and org-admin MFA is in R1 (FR-IAM-009).

## 5. What the model found

- **Most high-rated threats come from insiders at the till.** These are self-approval, voids after the invoice, fake MFS transaction IDs and observed manager PINs. They are controlled by:
  - server-side permissions;
  - approvals that are single-use and bound to the command hash;
  - immutable financial records;
  - the "Payments to verify" list;
  - exception reports.

  The residual risk is detection after the fact, not prevention ([PAY](flows/pay.md), [POS](flows/pos.md)).
- **The branch LAN is the weakest boundary.**
  - Printers and the cash drawer on the printer port accept raw ESC/POS from any LAN host (THR-KIT-01).
  - A stolen device carries PIN verifiers from a small key space (THR-DEV-05).
  - Both residuals are High, and neither can be fixed by software alone (§6).
- **Tenant isolation holds in depth.** Isolation relies on four layers: the tenant from credentials, RLS forced and fail-closed, the cache and realtime keyed per tenant, and idempotency scoped per tenant. New TCs cover the gaps that were missing: export links, cache poisoning, the bypass role, idempotency scope and fan-out.
- **Gaps closed by new test cases.** The model added 33 test cases in [TC-SEC](../test-cases/TC-SEC.md). They cover:
  - CSRF, stored XSS and CSP, mass assignment, payload limits, error leakage, security headers and log injection;
  - secret exposure and cached PIN verifiers;
  - menu scraping, reset throttling, sync and lease flooding, export caps, and session-PIN brute force;
  - DNS rebinding, rogue agents, agent endpoint authentication, guest Wi-Fi segmentation, agent downgrade and revoked agents;
  - the audit hash chain, data-subject request execution, print-job isolation, printer control-byte injection, MFS verification, support grant entry, guest bill IDOR and replay of tampered offline commands.

## 6. Residual risks and the risk register

Residual ratings feed [risk-register](../../12-project-management/risk-register.md) as follows. The entries below were registered with APR-009 (R-507..R-513):

- **High residual.** This becomes a new risk-register entry, proposed at the wave approval (APR-009). It is added through `tools/doc-qa/register-source.md` and the generator, never by hand-editing the register. The entry needs an owner, a trigger and a mitigation plan before go-live.
- **Medium residual.** If an existing register entry already covers it, the threat cites that R-ID. Otherwise the threat is proposed as a new entry in the same way.
- **Low residual.** It is accepted, and the control's verifying test case is enough.
- **Review.** Ratings are reviewed before the pen test (see [security test plan §8](security-test-plan.md#8-penetration-test-before-go-live)) and after any change request that adds an operation, a permission or a trust boundary.

| Threat | Residual | Register |
|---|---|---|
| THR-KIT-01: any LAN host can drive printers and the cash drawer | High | R-507 (site network segmentation as a G-SITE condition, CR-C49) |
| THR-DEV-05: stolen device, offline guessing of cached PIN verifiers | High | R-508 (CR-C48); related R-154 |
| THR-QR-02, THR-QR-12 | Medium | R-205 for QR-02; R-509 for QR-12 |
| THR-WTR-01, THR-POS-01 | Medium | R-154 |
| THR-POS-09, THR-KIT-09 | Medium | R-001, R-306 |
| THR-SYN-06: physical compromise of the agent | Medium | R-510 |
| THR-AUTH-01, THR-ADM-01: no owner MFA in R1 | Low since CR-007 (was Medium) | R-511, mitigated: owner and org-admin MFA in R1 (CR-C51, FR-IAM-009) |
| THR-AUTH-10: deliberate lockout | Medium | Accepted trade-off; no entry |
| THR-ADM-07: legitimate owner export of customer data | Medium | Covered by the privacy controls (NFR-PRIV-001); no entry |
| THR-SUP-01, THR-SUP-02 | Medium | R-512 |
| THR-PAY-01, THR-PAY-02 | Medium | R-202 for PAY-01; R-513 for PAY-02 |
| THR-TEN-08 | Medium | R-358 |

## 7. Keeping the model current

- Update the flow file in the same pull request whenever any of these change:
  - an operation (`x-permission` or `x-offline`);
  - an event;
  - a table with tenant data;
  - a trust boundary.
- The `docs.yml` workflow runs `threat-coverage.mjs`. It fails on a missing STRIDE letter, an unknown ID or an unknown test case.
- After the pen test, add each finding as a threat row with its fix and the test case that proves the fix.
