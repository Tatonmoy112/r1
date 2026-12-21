# Threat model — QR dine-in (QR)

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [threat model](../README.md), [abuse cases](../abuse-cases.md), [security-architecture](../../../07-architecture/security-architecture.md), [FR-QR](../../../04-requirements/functional/FR-QR.md), [TC-QR](../../test-cases/TC-QR.md), [TC-SEC](../../test-cases/TC-SEC.md)

**FRs in scope:** FR-QR-001, FR-QR-002, FR-QR-003, FR-QR-004, FR-QR-005, FR-QR-006, FR-QR-007, FR-QR-008, FR-QR-009, FR-QR-010, FR-QR-011, FR-QR-014, FR-QR-016, FR-QR-017, FR-IAM-011, FR-CAT-001, FR-CAT-002, FR-CAT-008, FR-CAT-009, FR-BIL-010, FR-ORD-005, FR-ORD-006, FR-CFG-011, FR-CFG-013, FR-DIN-002, FR-DIN-003

A guest scans the printed table code, browses the menu, joins or opens the table's dining session and sends rounds, service requests and bill requests. QR ordering is cloud-only: the branch LAN and the edge agent are not on this path.

## Data flow

```mermaid
flowchart LR
  subgraph INET["Internet: untrusted"]
    G["Guest phone browser"]
    X["Scraper or attacker"]
  end
  subgraph CLOUD["Cloud VPC: trusted"]
    CDN["CDN and WAF"]
    API["API guest realm"]
    STAFF["API staff realm"]
    RT["Realtime gateway"]
    DB[("PostgreSQL with RLS")]
  end
  subgraph LAN["Branch LAN: semi-trusted"]
    W["Waiter device"]
  end
  G -->|"scan: signed table token"| CDN
  X -.->|"menu scraping, floods"| CDN
  CDN -->|"menu, session start"| API
  G -->|"orders, requests: guest cookie"| API
  API --> DB
  API -->|"round awaiting acceptance"| RT
  RT -->|"alert"| W
  W -->|"accept or reject: device token and PIN session"| STAFF
  STAFF --> DB
  RT -->|"status updates"| G
```

## Assets and entry points

- **Assets:** signed table token (tenant, branch, table, key version); guest session cookie `__Host-guest` and `ord.session_guest_token`; the dining session, its rounds and bill; the published guest menu; staff attention (alerts, acceptance queue).
- **Entry points (public or guest-session):** `cat_getGuestMenu`, `ord_startGuestSession`, `ord_getGuestSession`, `ord_verifyGuestPin`, `ord_submitGuestOrder`, `ord_raiseGuestServiceRequest`, `ord_requestGuestBill`, `ord_getGuestBill`, the guest realtime channel.
- **Entry points (staff, on this flow):** `ord_acceptOrder`, `ord_rejectOrder`, `ord_revokeGuestAccess`, `ord_regenerateTableQrCode`, `ord_getTableQrCode`.

## Threats

| THR | STRIDE | Threat | Entry point / asset | L | I | Risk | Controls | Residual | Verified by |
|---|---|---|---|---|---|---|---|---|---|
| THR-QR-01 | S | Someone orders from outside the restaurant with an old photo of a table code (prank or nuisance orders) | `ord_startGuestSession` · table token | M | M | Medium | Session token bound to an OPEN session (BR-QR-002, FR-QR-005); first QR round of every session needs staff acceptance (BR-QR-005, `ord_acceptOrder`) | Low: staff reject unknown first rounds; tracked as R-205 | TC-QR-004-04, TC-QR-005-01, TC-QR-004-03 |
| THR-QR-02 | S | A guest at one table scans another table's code and adds rounds to that party's bill | `ord_submitGuestOrder` · dining session | M | M | Medium | Optional session PIN `ord_verifyGuestPin` (FR-QR-005); value cap sends large rounds to waiter approval (BR-QR-004); rounds visible to the session and the waiter (FR-QR-006); `ord_revokeGuestAccess` | Medium: with the default AUTO_OPEN and no PIN, only staff and the table party notice it; tracked as R-205 | TC-QR-005-05, TC-QR-014-02, TC-QR-006-02 |
| THR-QR-03 | S | Brute force of the optional session PIN, spread across many browsers to dodge the per-browser lock | `ord_verifyGuestPin` | M | M | Medium | Per-browser lock after five failures and waiter alert (FR-QR-005); session-wide failure limit (NFR-SEC-006) | Low | TC-QR-005-02, TC-NFR-SEC-006-55 |
| THR-QR-04 | T | Cart prices, discounts or totals changed in the browser before submission | `ord_submitGuestOrder` · order lines | H | M | High | Client totals are informational (BR-ORD-003); server calculator is authoritative (BR-PRC-019, FR-PRC-012, `prc_quote`) | Low | TC-PRC-012-01, TC-QR-007-02 |
| THR-QR-05 | T | Forged or edited table token (other table, branch or tenant) | table token · `ord_startGuestSession` | M | H | High | HMAC-signed token with key version (FR-QR-001, BR-QR-001); regeneration revokes old codes (`ord_regenerateTableQrCode`, `dining.table.qr_regenerated`) | Low | TC-QR-001-03, TC-QR-001-02 |
| THR-QR-06 | T | Script or printer-control payload in a guest note or name reaches staff screens or printers | `ord_submitGuestOrder` · item notes | M | H | High | Notes are length-limited and rendered as plain text (BR-ORD-018); CSP and output encoding (NFR-SEC-002); print sanitizer strips control bytes | Low | TC-ORD-011-03, TC-NFR-SEC-002-52, TC-KIT-006-52 |
| THR-QR-07 | R | A guest denies having placed a round ("we never ordered that") | `ord.order_event` | M | L | Low | Append-only order timeline with source channel and session (BR-ORD-022, FR-ORD-015); first round confirmed by staff (BR-QR-005) | Low | TC-ORD-015-03, TC-QR-006-02 |
| THR-QR-08 | I | A guest reads another session's bill or status by changing IDs (IDOR) | `ord_getGuestBill` · `ord_getGuestSession` | M | M | Medium | Guest-session scope comes from the cookie only; opaque IDs; foreign IDs give 404 (NFR-SEC-001) | Low | TC-QR-011-51, TC-NFR-SEC-001-01 |
| THR-QR-09 | I | The session token leaks through a URL, Referer header or shared screenshot | `__Host-guest` cookie | M | M | Medium | After the first exchange the token lives only in an HttpOnly cookie (BR-QR-003); 30-minute idle expiry and end at settle (FR-QR-005) | Low | TC-QR-005-03, TC-QR-005-04 |
| THR-QR-10 | I | A competitor scrapes menus and prices of many tenants | `cat_getGuestMenu` | H | L | Medium | Per-IP limits and bot alerting (NFR-SEC-006); non-enumerable table tokens and branch slugs | Low: published prices are public by nature; scraping is slowed, not prevented | TC-NFR-SEC-006-51, TC-QR-014-03 |
| THR-QR-11 | D | Order or service-request flooding from one session or IP | `ord_submitGuestOrder` · `ord_raiseGuestServiceRequest` | M | M | Medium | Rate limits per session and IP (FR-QR-014, NFR-SEC-006); one open request per type (BR-DIN-011) | Low | TC-QR-014-01, TC-NFR-SEC-006-01, TC-QR-010-02 |
| THR-QR-12 | D | Volumetric or application-layer flood of the public QR endpoints during service | `cat_getGuestMenu` · `ord_startGuestSession` | L | H | Medium | CDN and WAF in front of public routes; per-IP limits (NFR-SEC-006); staff fall back to waiter ordering (FR-WTR-011); channel drain (FR-CFG-014) | Medium: large volumetric attacks depend on the provider's protection | TC-QR-014-03, TC-WTR-011-02 |
| THR-QR-13 | E | A guest token is used to call staff operations (accept own round, discount, pay) | staff realm · `ord_acceptOrder` | M | H | High | Separate guest realm; the `guest-session` pseudo-permission is accepted only by guest operations; default deny (BR-IAM-008) | Low | TC-IAM-003-06, TC-ORD-001-06 |
| THR-QR-14 | E | A guest submits orders while the branch runs MENU_ONLY or the channel is disabled | `ord_submitGuestOrder` | M | M | Medium | Enablement enforced server-side on every command (BR-CFG-006, FR-CFG-004) | Low | TC-CFG-004-03, TC-QR-003-01 |
