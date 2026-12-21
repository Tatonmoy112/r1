# ADR-012 — Authentication: HttpOnly cookie sessions (web), device tokens, staff PIN, QR session tokens

> Status: Baseline v1.3 · Lifecycle stage: 2 — Document · Related: [ADR index](README.md) · [security-architecture](../07-architecture/security-architecture.md) · [FR-IAM](../04-requirements/functional/FR-IAM.md) · [FR-QR](../04-requirements/functional/FR-QR.md)

| Field | Value |
|---|---|
| Status | **Accepted** (Baseline v1.0, 2026-12-21) |
| Date | 2026-12-21 |
| Deciders | Product owner (APR-002), Tech lead, Security engineer |

## Context
The platform has very different principals: platform staff, tenant admins on the web, shared restaurant devices used by many staff through a shift, anonymous guests at a table, online customers, and machine callers (gateways, edge agent). The reference implementation stores the session **and the permissions list** in a non-HttpOnly JSON cookie (`portal_session`) and authorizes only in the browser ([components-reference-analysis](../02-analysis/components-reference-analysis.md)). That design must not be carried forward. Old QR photos must not allow remote ordering (FR-QR-005).

## Decision drivers
FR-IAM-001/002/005/006/007/008/009/010/012 · FR-ORG-007/009 · FR-QR-005/014 · NFR-SEC-002/005/006 · offline operation (FR-SYN-007).

## Considered options (web admin session)
| Option | Pros | Cons |
|---|---|---|
| **A. Opaque server-side session ID in HttpOnly, Secure, SameSite=Lax cookie; session in Valkey; CSRF token for unsafe methods** | Instant revocation (FR-IAM-008); nothing sensitive reaches JS; matches the reference CSRF flow | Session store lookup per request (cheap) |
| B. JWT access + refresh tokens in JS storage | Stateless | XSS can steal tokens; revocation is hard; permission claims go stale |
| C. JWT in HttpOnly cookie | No JS access | Still hard to revoke and stale-claims; token-size issues |

## Decision
| Principal | Mechanism | Lifetime / rules |
|---|---|---|
| **Admin web users** (platform & tenant) | **Option A**: opaque session cookie (`__Host-` prefix), server-side session with user, tenant, roles and **permission version**. CSRF double-submit token (`X-CSRF-Token`, compatible with the reference client). | Idle timeout 30 min, absolute 12 h [Proposed]; MFA for platform roles (FR-IAM-012) and for OWNER and ORG_ADMIN (FR-IAM-009) from R1 [CR-003, CR-007]; lockout after N failed attempts (FR-IAM-007); argon2id hashes (NFR-SEC-005) |
| **Registered devices** (POS, waiter, KDS, expo, order display, kiosk) | Pairing: an admin generates a one-time **pairing code** (FR-ORG-007), the device exchanges it for a **device credential**: a long-lived, device-bound refresh secret stored in IndexedDB plus non-extractable WebCrypto key material where available [Verify], which mints short-lived **device access tokens** (opaque, server-validated). Sent as `Authorization` header, not a cookie, so the cloud and the edge agent (`wss://<agent-id>.edge.<platform-domain>`) accept the same credential. Pairing also grants Chrome's Local Network Access permission for the agent host [Confirmed Q-357]. **No native shell in R1** [Confirmed Q-159]: devices hold minimal data, must have OS disk encryption on (Android FBE, BitLocker), are wiped on next connection after revocation, and keep PIN verifiers under non-extractable WebCrypto keys as defence in depth. | Access token 15 min [Proposed]; device revocable instantly (FR-ORG-009); bound to tenant + branch + role mode |
| **Staff on shared devices** | Device token **plus** a **staff PIN session** (FR-IAM-002). The PIN (4–6 digits, per-tenant unique per staff [Proposed]) is verified by the server online. Offline, the device verifies against a **salted, slow-hashed PIN verifier** cached on the device for active staff of that branch only. Auto-lock after inactivity (FR-IAM-008). | PIN lockout after 5 failures per device [Proposed]; offline cached verifiers expire with the offline window (FR-SYN-007) |
| **Manager override** | Second-principal approval: the approver enters their PIN or credentials on the same device. The server records both actor and approver with a reason (FR-IAM-006, FR-AUD-003). | Offline overrides are queued and flagged for review |
| **QR guests** | The QR encodes a **signed, revocable table token** (`branch`, `table`, `key version`; FR-QR-001). Scanning yields a **dining-session token** only if the table has an OPEN session, or auto-opens one per policy (FR-QR-004; default `AUTO_OPEN` with no session PIN, and the first QR round of every session needs staff acceptance [Confirmed Q-213]). The session token is short-lived (30 min sliding idle timeout [CR-003]), bound to the session ID, and **invalid once the session is CLOSED** (FR-QR-005). Optional presence check (FR-QR-015, R2) is decided in the QR requirements. | Rate limits per token, IP and session (FR-QR-014); revoking or regenerating the QR rotates the key version |
| **Online customers** | Phone **OTP** (FR-IAM-010, R2) → opaque session cookie on the storefront domain; guest checkout gets an order-tracking token | OTP attempt and resend limits (NFR-SEC-006) |
| **Edge agent** | Device credential of role `EDGE_AGENT` + mutual TLS to the cloud where feasible [Verify]; LAN clients authenticate to the agent with their device tokens over WSS; the agent's LAN certificate is publicly trusted and issued by the cloud via ACME DNS-01 [Confirmed Q-357] | Revocable like any device |
| **Gateways / integrations** | Signature verification on webhooks (HMAC or provider signature) + IP allow-list where provided [Verify per provider] | Secrets in the secret manager (NFR-SEC-004) |
| **Platform support** | Normal platform login + time-boxed, tenant-approved **support grant** (FR-PLT-011) | Every action audited and visible to the tenant (FR-AUD-006) |

**Authorization is always server-side** (FR-IAM-005). Clients receive a permission list **only for UI rendering**, never as proof. The permission version in the session lets role changes take effect immediately.

## Consequences
- **Positive:** revocable, XSS-resistant web sessions; shared-device workflow that fits restaurants; QR abuse limited by design.
- **Negative:** several token types to implement and test; offline PIN verifiers add a small risk on a stolen device (mitigated by device revocation, short validity and slow hashing).
- **Risks:** weak PINs (mitigated by rate limits and lockout plus banned trivial PINs); Local Network Access permission reset on a device (R-505; re-grant at pairing) ([ADR-006](ADR-006-nextjs-frontends-static-pwa.md), [Confirmed Q-357]).

## Verification / fitness functions
- Security tests: session cookie flags (`HttpOnly`, `Secure`, `SameSite`, `__Host-`), CSRF enforced, session revoked on logout or role change.
- A QR token for a closed session returns `410 SESSION_CLOSED`. A regenerated QR invalidates old codes.
- A revoked device is rejected within one access-token lifetime (≤ 15 min) and immediately for socket connections.
- PIN brute-force tests hit lockout. An offline verifier cache contains only the branch's active staff.
- OWASP ASVS L2 authentication and session sections pass (NFR-SEC-002).

## Related
[ADR-003](ADR-003-postgresql-multitenancy-rls.md) · [ADR-007](ADR-007-offline-edge-agent.md) · [ADR-011](ADR-011-realtime-websocket.md) · [security-architecture](../07-architecture/security-architecture.md) · [permissions-matrix](../04-requirements/permissions-matrix.md)

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C04 platform-staff MFA in R1; CR-C07 QR guest token 30 min idle | CR-003 / APR-007 |
| v1.3 | 2026-12-21 | CR-C51 owner and org-admin MFA in R1 | CR-007 / APR-009 |
