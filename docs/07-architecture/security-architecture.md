# Security Architecture

> Status: Baseline v1.3 · Lifecycle stage: 2 — Document · Related: [ADR-003](../11-adr/ADR-003-postgresql-multitenancy-rls.md), [ADR-012](../11-adr/ADR-012-authentication-devices-pin.md), [multi-tenancy-and-config](multi-tenancy-and-config.md), [offline-and-sync](offline-and-sync.md), [integrations-and-hardware](integrations-and-hardware.md), [permissions-matrix](../04-requirements/permissions-matrix.md), [non-functional](../04-requirements/non-functional.md), [components-reference-analysis](../02-analysis/components-reference-analysis.md)

All content is **[Proposed]**. Security is designed in from stage 2, not added at audit (stage 6).

## 1. Assets and trust boundaries

| Asset | Why it matters |
|---|---|
| Tenant business data (orders, sales, menus, prices) | Confidential to each tenant; cross-tenant leakage is the top platform risk (NFR-SEC-001) |
| Financial records (payments, refunds, cash, invoices) | Fraud target; tax-relevant; must be complete and tamper-evident |
| Customer PII (phones, addresses) | Privacy obligations (NFR-PRIV-001) |
| Staff credentials, PINs, device tokens | Lead to fraud (voids, refunds, discounts) |
| Gateway/SMS credentials | Direct financial and cost abuse |
| Platform support access | Privileged path into every tenant |

```mermaid
flowchart LR
  subgraph Internet["Untrusted: Internet"]
    guest["Guest phones: QR / storefront"]
    attacker["Attacker"]
    gw["Gateways (semi-trusted, signed)"]
  end
  subgraph BranchLAN["Semi-trusted: Branch LAN"]
    dev["Registered devices"]
    edge["Edge agent"]
    prn["Printers"]
  end
  subgraph CloudZone["Trusted: Cloud VPC"]
    lb["Load balancer + WAF"]
    api["API / realtime"]
    wk["Worker"]
    db[("PostgreSQL")]
    rd[("Redis")]
    sec["Secrets manager"]
  end
  guest --> lb
  attacker -.-> lb
  gw --> lb
  dev --> lb
  edge --> lb
  dev --> edge
  edge --> prn
  lb --> api
  api --> db
  api --> rd
  wk --> db
  api --> sec
  wk --> sec
```

## 2. Threat model (STRIDE per surface)

| Surface | S — Spoofing | T — Tampering | R — Repudiation | I — Info disclosure | D — Denial of service | E — Elevation of privilege |
|---|---|---|---|---|---|---|
| **QR / storefront (public)** | Ordering from home with an old QR photo → session token bound to an open dining session; short TTL; sessions AUTO_OPEN, but the **first QR round of every session always needs staff acceptance**, which confirms the guest is physically present (FR-QR-004, FR-QR-005) [Confirmed Q-213] | Price tampering in the cart → server recomputes (FR-PRC-012) | Guest denies the order → order timeline with session/device fingerprint | Enumerating other tables/orders → opaque IDs; room isolation; 404 on foreign IDs | Order spam / OTP SMS pumping → rate limits per IP/session/phone; CAPTCHA on OTP after threshold; per-tenant SMS caps (FR-QR-014) | Guest calling staff APIs → separate `/guest` realm; staff endpoints reject guest tokens |
| **Staff devices** | Stolen device / cloned token → device token bound to device ID + branch; rotation; revoke (FR-ORG-009) | Local store tampering → signed commands; server revalidation | "I didn't void that" → per-staff PIN session; actor on every command; audit (FR-AUD-001) | Shoulder-surfing PINs → masking; auto-lock (FR-IAM-008) | Device flooding API → per-device rate limits | Cashier performing manager actions → server-side permission + approval override (FR-IAM-006) |
| **Admin web** | Credential stuffing → lockout, MFA for owners (FR-IAM-007, FR-IAM-009) | CSRF → SameSite cookies + CSRF token | Config changes denied → versioned config + audit (FR-CFG-007) | XSS stealing data → HttpOnly cookies, CSP, output encoding | Heavy report abuse → async exports, per-tenant limits | Role escalation via custom roles → only `iam.role.manage` holders; cannot grant permissions they lack |
| **API** | Forged tenant context → tenant from credentials only ([multi-tenancy-and-config](multi-tenancy-and-config.md#21-tenant-resolution-per-app)) | Mass assignment → explicit DTO schemas (zod), deny unknown fields | Missing trace → traceId everywhere | IDOR across tenants → RLS + 404 | Payload bombs → size limits, timeouts | Broken function-level auth → permission guard on every handler, default deny, test per endpoint |
| **Edge agent** | Rogue LAN device → device token required on LAN API; WSS with a publicly trusted certificate, so devices verify the agent's identity (NFR-SEC-007) | Spool tampering → jobs signed by cloud or authenticated device | Local actions → forwarded with actor IDs | Local cache theft → branch-scoped, minimal PII, OS disk encryption | LAN flood → local rate limits | Agent credential reuse elsewhere → bound to agent ID + branch; revocable |
| **Webhooks / callbacks** | Fake "payment success" → signature/credential verification + server-side transaction validation [Verify per provider] | Altered amount → amount/currency matched to intent | — | Verbose errors → generic 200/400 only | Replay storms → inbox dedupe, rate limits | Callback creating arbitrary state → only state transitions on the matched intent |
| **Platform support** | Impersonating support → separate platform realm, MFA mandatory | — | Support actions → audited and visible to tenant (FR-AUD-006) | Over-broad access → tenant-approved, time-boxed grant, read-only by default (FR-PLT-011) | — | Support performing financial actions → not allowed without explicit write grant |

## 3. Authentication flows ([ADR-012](../11-adr/ADR-012-authentication-devices-pin.md))

| Principal | Flow | Credential storage | Lifetime |
|---|---|---|---|
| **Admin / back-office user** | Email or phone + password → server session. MFA (TOTP + recovery codes) mandatory for OWNER and ORG_ADMIN from R1, optional for other roles (FR-IAM-009, CR-007). | **HttpOnly, Secure, SameSite=Lax** session cookie (opaque ID; server-side session in Redis/DB). **CSRF token** for unsafe methods (double submit), compatible with the reference client's `X-CSRF-Token` header | Idle 30 min, absolute 12 h [Proposed] |
| **Platform user** | Separate login realm + **mandatory MFA** | Separate cookie name/domain | Idle 15 min |
| **Device** | Admin creates device → one-time **pairing code** (8 chars, 15 min TTL, BR-ORG-008) → device exchanges code + generated device key pair → receives **device token** (opaque, hashed server-side) bound to device ID, tenant and branch | Token in device storage. Public key registered for command signing. Pairing also grants Chrome's **Local Network Access** permission for the agent's LAN host [Confirmed Q-357]. Managed devices must have OS disk encryption on (Android FBE, BitLocker) [Confirmed Q-159]. | Rotated every 30 days and on demand; revocable instantly; revocation wipes the local store on next connection |
| **Staff on shared device** | Staff enters a **PIN** (4–6 digits; ≥ 6 for managers [Proposed]) on a paired device → short **staff session** layered on the device token | PIN stored as argon2id hash server-side; offline verifier cached per [offline-and-sync](offline-and-sync.md#10-security-of-offline-data) | Auto-lock after inactivity (configurable, default 2 min on POS) |
| **Manager override** | Second user enters PIN/credentials for one specific action → single-use **approval token** referencing action + amount + reason (FR-IAM-006) | Not stored; recorded in audit | Single use, 60 s |
| **Customer** | Phone + **OTP** via SMS (FR-IAM-010) → customer session (HttpOnly cookie on storefront domain) | OTP hashed, 5 min TTL, max 5 attempts, resend throttling | 30 days rolling [Proposed] |
| **QR guest** | URL contains signed **table token** (tenant, branch, table, key version; HMAC; does not expire by itself; revocable by regeneration, FR-QR-001) → server checks an OPEN dining session for that table, or opens one (default policy AUTO_OPEN, no session PIN; PIN available as an option [Confirmed Q-213]) → issues a **QR session token** bound to that dining session (cookie + memory) | Session token HttpOnly cookie | Expires after **30 min** of inactivity (sliding) and ends when the session is settled or closed (FR-QR-005, ADR-012) [CR-003] |
| **Edge agent** | Pairing like a device (type EDGE_AGENT). Its LAN TLS certificate for `<agent-id>.edge.<platform-domain>` is obtained by the cloud via ACME DNS-01 and delivered over the authenticated agent channel; the DNS record points to the agent's LAN IP [Confirmed Q-357] | OS-protected credential store | Rotated every 30 days; certificate renewed before expiry by the cloud |
| **Integrations (inbound)** | Provider signature / credentials verification | Secrets manager | Per provider |

**Password and PIN policy:** argon2id [Verify parameters against current OWASP guidance]; minimum length 10 for passwords; breached-password check optional; lockout and backoff (FR-IAM-007). PINs are unique per tenant, so a PIN identifies the user. Trivial PINs (1234, 0000) are rejected.

## 4. Authorization model

```mermaid
flowchart LR
  P["Principal: user / device / customer / system"] --> R["Role assignments with scope: tenant / brand / branches"]
  R --> PM["Permissions: context.resource.action"]
  PM --> C["Conditions: business rules (e.g. discount <= limit, own shift only)"]
  C --> D{"Decision"}
  D -->|allow| X["Execute"]
  D -->|needs approval| A["APPROVAL_REQUIRED: manager override"]
  D -->|deny| N["403 / 404"]
```

- **RBAC + scope + conditions.** Roles are templates plus custom roles (FR-IAM-003). Assignments are scoped (FR-IAM-004). Conditions are evaluated in the domain/application layer from configuration parameters (e.g. `pricing.discount.maxWithoutApproval.percent`).
- **Default deny.** Each command and query handler declares its permission. A CI test fails any handler without a declaration.
- **Device as a constraint.** A cashier PIN on a KDS device cannot perform POS actions: the effective permission is the user's permissions ∩ the device role mode's allowed actions.
- **Server-side always** (FR-IAM-005). The UI hides features as a convenience only.
- **RLS as a second layer** ([ADR-003](../11-adr/ADR-003-postgresql-multitenancy-rls.md)) catches application bugs that omit tenant filters.
- The permission catalog and role templates live in [permissions-matrix](../04-requirements/permissions-matrix.md).

## 5. Secrets and encryption

| Item | Control |
|---|---|
| Transport | TLS 1.2+ everywhere (NFR-SEC-003); HSTS on web domains; WebSocket over TLS. **On the branch LAN too:** devices reach the agent only over `wss://`/`https://` with a publicly trusted certificate (no plain HTTP/WS, no local CA) (NFR-SEC-007) [Confirmed Q-357]. Site survey checks the router does not block public DNS answers with private IPs (DNS-rebinding protection); if it does, a router DNS exception is added (R-504) |
| At rest | Managed Postgres/Redis/object-storage encryption; encrypted backups. Staff devices: no native shell in R1; minimal data on devices (no card data, no customer PII beyond open orders, closed orders purged after sync), OS disk encryption required, WebCrypto non-extractable keys for sensitive fields (PIN verifiers) as defence in depth [Confirmed Q-159] |
| Field-level | Customer phone/email and gateway account credentials encrypted with an application key (envelope encryption via cloud KMS) **[Proposed]**; searchable phone via keyed hash |
| Secrets | Cloud secrets manager; injected at runtime; never in repo, images or logs; rotation runbook (NFR-SEC-004) |
| Tenant integration credentials | Stored encrypted per tenant (each tenant may have its own merchant account); access only by the Integrations context |
| Keys | QR table-token HMAC keys versioned (`kid`) so they can rotate without reprinting all QRs immediately; device signing keys per device |

## 6. Payment security

- **No card data is ever stored or transmitted through our systems.** Card payments use hosted gateway pages (online/QR, R2) or standalone terminals (R1, manual reference), which keeps PCI DSS scope minimal [Verify scope classification with the chosen gateway].
- Gateway callbacks: verify signature/hash or credentials **and** perform a server-side transaction validation call before `CAPTURED` [Verify exact mechanism per SSLCommerz / bKash / Nagad documentation].
- Amount, currency and merchant reference must match the payment intent.
- Refunds require `payments.refund.request` permission + reason + approval above a threshold, and are audited (FR-PAY-010).
- Callback URLs are not guessable and include no secrets. Allowed provider IP ranges are enforced where providers publish them [Verify].

## 7. Platform support access (FR-PLT-011, FR-AUD-006)

1. Support requests access with a reason and ticket reference.
2. The tenant owner/admin approves it (or a contractual break-glass with post-notification for P1 incidents **[Open Q-309]**).
3. The grant is time-boxed (default 4 h), read-only by default, and scoped to the tenant (optionally branch).
4. Every request under the grant carries `supportGrantId`, is written to the audit log, and appears in the tenant's audit view.

## 8. Audit

- Append-only `audit.audit_entry` (FR-AUD-001): actor (user/device/support/system), tenant, branch, action, target, before/after diff of sensitive fields, reason, approval token ID, IP/device, traceId, timestamp.
- The application DB role can INSERT only (no UPDATE/DELETE). Hash chaining comes in R2 (FR-AUD-004).
- Audited events include login failures and lockouts, permission and role changes, config changes (financial/security), voids, refunds, discounts above limit, no-sale drawer opens, reprints, price changes, support access, exports of customer data, device pairing and revocation.

## 9. Privacy (NFR-PRIV-001, NFR-PRIV-002, FR-CUS-008)

- **Minimize:** phone is optional for dine-in guests and required only for online/OTP/SMS. In R1, QR guests are anonymous, there are no customer accounts (R2), and the only personal data is an optional name and phone for takeaway and an optional buyer name/BIN on invoices [Confirmed Q-351 · G-LEGAL].
- **Classify:** every table/entity carries a data-classification tag (`public`, `internal`, `personal`, `financial`, `restricted` candidate) so a future localisation obligation can be met by relocating specific stores (NFR-PRIV-003, [ADR-015](../11-adr/ADR-015-hosting-region.md)).
- **Cross-border hosting:** primary region AWS Singapore with backups in Mumbai; DPA template and privacy notice; legal sign-off at G-LEGAL before R1 go-live and before R2 customer accounts (R-501) [Confirmed Q-351 · G-LEGAL].
- **Purpose & consent:** marketing consent is captured separately with timestamp and source. Transactional SMS does not need marketing consent [Verify BD regulatory position — see [bangladesh-context](../03-business-domain/bangladesh-context.md)].
- **Deletion:** customer data deletion is done by anonymization of profile fields. Financial records keep non-identifying references for statutory retention [Verify].
- **Logs:** PII scrubbing middleware masks phones (`01XXXXXX123`), emails and tokens.
- **Exports** of customer data need a specific permission and are audited.

## 10. OWASP mapping

| OWASP Top 10 (2021) [Verify latest edition] | Primary controls here |
|---|---|
| A01 Broken access control | Default-deny permission guards, scope checks, RLS, 404 for foreign IDs, guest/staff realm separation |
| A02 Cryptographic failures | TLS, managed encryption, KMS envelope encryption, argon2id, no card data |
| A03 Injection | Parameterized queries (ORM/SQL builder), zod validation, output encoding, CSP |
| A04 Insecure design | This threat model; state machines; idempotency; approval flows; abuse cases in [edge-cases](../10-quality/edge-cases.md) |
| A05 Security misconfiguration | IaC baselines, security headers, no default credentials, least-privilege DB roles |
| A06 Vulnerable components | SCA in CI, Renovate/Dependabot, SBOM |
| A07 Identification & auth failures | Lockout, MFA, session rotation, OTP throttling, short-lived tokens |
| A08 Software & data integrity | Signed edge-agent updates, locked dependency versions, CI provenance, signed device commands |
| A09 Logging & monitoring failures | Audit log, security events → alerts (NFR-OBS-002) |
| A10 SSRF | No user-supplied URL fetching except image upload via presigned URLs; egress allowlist for integrations |

Target verification level: **OWASP ASVS Level 2** for API and admin, with Level 3 controls for payment and support-access flows (NFR-SEC-002) [Verify ASVS version].

## 11. Reference-project weaknesses explicitly addressed

| Weakness in `components-reference` | Our control |
|---|---|
| Hardcoded production API URL fallback (`src/lib/api-client.ts`) | Required env config per environment; build fails if missing |
| Session + permissions in a non-HttpOnly JSON cookie (`src/store/slices/auth-slice.ts`) | Opaque HttpOnly session; the client receives a *display* profile from `/me`, never trusted for decisions |
| Client-only route guard (`src/components/auth/auth-guard.tsx`), no-op `middleware.ts` | Server-side authorization on every endpoint; Next.js middleware/server checks for page access as UX only |
| Global GET cache keyed only by URL | Tenant/user-scoped caches; cleared on identity switch |
| Automatic retry of POST on timeout without idempotency | Mandatory `Idempotency-Key` on all mutations |
| Mock-data fallback when backend fails | No silent fallback in production builds; explicit error/offline states |

## 12. Security testing in the pipeline

| Stage | Activity |
|---|---|
| Every PR | Lint security rules, SCA, secret scanning, unit tests for permission guards, RLS tests (cross-tenant query must return 0 rows) |
| Nightly | DAST baseline (e.g. OWASP ZAP) against staging; dependency audit |
| Each release (stage 6 Audit) | Permission matrix tests per role; abuse-case tests (QR spam, OTP pumping, replayed webhooks); manual review of new endpoints |
| Before pilot and yearly | External penetration test **[Proposed]** |

## 13. Open items

- **[Open Q-309]** Is break-glass support access (without prior tenant approval, notified afterwards) acceptable for P1 incidents during service hours?
- **Q-310 — Answered 2026-12-21 (CR-007):** OWNER and ORG_ADMIN must use TOTP MFA from R1 (FR-IAM-009); other admin users may enrol; no SMS fallback in R1 (Q-171).

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C01 pairing code 15 min; CR-C07 QR guest token 30 min idle | CR-003 / APR-007 |
| v1.3 | 2026-12-21 | CR-C51 Q-310 answered: owner and org-admin MFA in R1 | CR-007 / APR-009 |
