# Non-Functional Requirements

> Status: Baseline v1.3 · Lifecycle stage: 2 — Document · Related: [catalog](README.md) · [architecture-overview](../07-architecture/architecture-overview.md) · [test-strategy](../10-quality/test-strategy.md) · [deployment-and-infrastructure](../07-architecture/deployment-and-infrastructure.md)

All targets are **[Proposed]**. They must be confirmed at baseline approval, because they drive architecture, infrastructure cost and test effort. Unless stated otherwise:
- **p95/p75** are measured over a rolling 7-day window during trading hours (10:00–24:00 branch time).
- The **reference device** is a mid-range Android phone (4 GB RAM, Chrome current) for customer UIs, and a 10" Android tablet or entry Windows PC for staff UIs.
- The **reference network** is mobile 4G (~10 Mbps down, ~80 ms RTT) and branch broadband (~20 Mbps).

## Summary

| ID | Requirement | Target | Release |
|---|---|---|---|
| NFR-PERF-001 | QR/online menu first load | FCP ≤ 2.5 s p75; menu interactive ≤ 4 s p75 | R1 |
| NFR-PERF-002 | Order submission API latency | p95 ≤ 500 ms; p99 ≤ 1.5 s (server-side) | R1 |
| NFR-PERF-003 | Ticket on KDS after submission; guest-facing status | ≤ 2 s p95 online; ≤ 1 s p95 LAN_ONLY; guest status ≤ 5 s p95; fire → printed KOT ≤ 5 s p95 | R1 |
| NFR-PERF-004 | POS UI response to tap | ≤ 100 ms p95 | R1 |
| NFR-PERF-005 | Standard report generation | ≤ 5 s p95 for 1 branch × 1 month | R1 |
| NFR-AVL-001 | Cloud availability | ≥ 99.9 % monthly (core ordering/payment APIs) | R1 |
| NFR-AVL-002 | Maintenance windows | outside trading hours; ≤ 4 h/month planned | R1 |
| NFR-REL-001 | No lost accepted orders | 0 lost orders | R1 |
| NFR-REL-002 | No duplicate financial transactions | 0 duplicates; idempotency keys retained ≥ 72 h online, ≥ max offline window + 7 days for sync commands | R1 |
| NFR-REL-003 | Exactly-once callback effect | 0 double-applied callbacks | R2 (R1 for internal events) |
| NFR-OFF-001 | Offline operating duration | ≥ 8 h (config max 12–48 h) | R1 |
| NFR-OFF-002 | Resync time | 1,000 commands ≤ 5 min | R1 |
| NFR-SCAL-001 | Capacity horizon | 1,000 tenants / 3,000 branches / 15,000 devices | R1 design, validated R2 |
| NFR-SCAL-002 | Peak branch throughput | 60 orders/min/branch; 30 KOTs/min per kitchen printer; 300 concurrent devices per tenant | R1 |
| NFR-SEC-001 | Tenant isolation | 0 cross-tenant data exposures | R1 |
| NFR-SEC-002 | Security verification level | OWASP ASVS 4.x/5.x Level 2 [Verify version] | R1 |
| NFR-SEC-003 | Encryption | TLS 1.2+ in transit; AES-256 at rest | R1 |
| NFR-SEC-004 | Secrets management | 0 secrets in code/repo; rotation ≤ 90 days | R1 |
| NFR-SEC-005 | Credential storage | Argon2id (or bcrypt cost ≥ 12) | R1 |
| NFR-SEC-006 | Abuse/rate limiting | per-IP/per-token/per-tenant/per-device limits on public endpoints, guest PINs, exports, sync uploads and number leases | R1 |
| NFR-SEC-007 | Secure context on the branch LAN | 100 % of device↔agent traffic over WSS/HTTPS with a publicly trusted certificate; 0 plain HTTP/WS; guest Wi-Fi isolated from printers, drawer and agent | R1 |
| NFR-SEC-008 | Edge-agent key custody | agent TLS private key generated on the agent; 0 private keys leave it; no downgrade to an older signed release | R1 |
| NFR-PRIV-001 | Data minimization | only documented purposes; PII masked by default; privacy notice shown where data is collected | R1 |
| NFR-PRIV-002 | Data subject requests | fulfilled ≤ 30 days | R1 |
| NFR-PRIV-003 | Data classification | 100 % of tables/entities tagged with a data class | R1 |
| NFR-AUD-001 | Retention | nothing deleted in R1; default ≥ 6 years, configurable upward | R1 |
| NFR-OBS-001 | Correlated telemetry | 100 % of requests with trace + tenant/branch/device IDs | R1 |
| NFR-OBS-002 | Alerting | critical alerts ≤ 5 min to on-call | R1 |
| NFR-DR-001 | RPO / RTO | RPO ≤ 5 min (also for region loss, cross-region backup replication); RTO ≤ 4 h | R1 |
| NFR-DR-002 | Restore drills | quarterly, documented | R1 |
| NFR-A11Y-001 | Accessibility | WCAG 2.2 AA customer UIs; AA-aligned staff UIs | R1 |
| NFR-L10N-001 | Bangla + English | 100 % of UI strings and printed documents | R1 |
| NFR-L10N-002 | Formatting | BDT, Asia/Dhaka, locale-aware dates/numbers | R1 |
| NFR-L10N-003 | Bangla on receipt/KOT printers | legible on 100 % of supported printers; ≤ 2 s per 30-line 80 mm receipt p95 | R1 |
| NFR-COMP-001 | Supported platforms | see matrix | R1 |
| NFR-USAB-001 | POS speed and learnability | ≤ 3 taps per simple item; new cashier productive ≤ 1 h | R1 |
| NFR-MAINT-001 | Domain test coverage | ≥ 80 % line, 100 % of pricing/state-machine rules | R1 |
| NFR-MAINT-002 | Module boundaries | 0 boundary violations in CI | R1 |
| NFR-UPG-001 | Zero-downtime deploys | 0 planned downtime for routine releases | R1 |
| NFR-UPG-002 | Backward compatibility | server supports device app N-1 for ≥ 30 days; below minimum → `426 UPGRADE_REQUIRED` | R1 |
| NFR-PORT-001 | Data export | full tenant export in open formats (CSV/JSON) | R2 |

---

## Performance

### NFR-PERF-001 — QR/online menu first load on mid-range Android over 4G
- **Target:** First Contentful Paint ≤ 2.5 s p75; menu with images (above the fold) interactive ≤ 4 s p75; transferred JS for the menu route ≤ 200 KB compressed; images served responsive (WebP/AVIF) and lazy-loaded.
- **Measurement:** Real-user monitoring (Web Vitals) from storefront/QR in production; Lighthouse CI on every release with mobile throttling.
- **Scope:** `apps/storefront` (QR and online), kiosk first load (on LAN/WiFi, target ≤ 2 s).
- **Rationale:** Guests scan at the table on mobile data. Slow menus reduce QR adoption.
- **Release:** R1 (QR), R2 (online).

### NFR-PERF-002 — Order submission API latency
- **Target:** Server-side p95 ≤ 500 ms, p99 ≤ 1.5 s for order submission (validation, pricing, persistence and outbox). Read APIs used on POS screens: p95 ≤ 300 ms. Config resolution p95 ≤ 5 ms from cache.
- **Measurement:** APM traces per endpoint; load tests in staging at NFR-SCAL-002 load.
- **Scope:** API (cloud) and edge agent (LAN target: p95 ≤ 200 ms).
- **Rationale:** Waiters and cashiers can't wait. Customer channels need confirmation feedback.
- **Release:** R1.

### NFR-PERF-003 — Kitchen ticket appears on KDS after submission (online and LAN)
- **Target:** From accepted/fired command commit to ticket rendered on the KDS: ≤ 2 s p95 online; ≤ 1 s p95 in LAN_ONLY via edge agent. The same budget applies to service-request and ready notifications to staff devices.
- **Fire → printed KOT [CR-007]:** from the fire command commit to the KOT fully printed at the station printer (cloud or edge-agent spooler): ≤ 5 s p95 at peak (NFR-SCAL-002 load), measured in the hardware lab (P7) and at site acceptance.
- **Guest-facing order status** (QR order tracking, FR-QR-009; order-ready display): a state change (accepted, preparing, ready) is visible on the guest's screen ≤ 5 s p95 after the commit (CAND-13, accepted at baseline approval).
- **Measurement:** Synthetic end-to-end probe per environment, plus timestamps (commit time, delivered time, rendered ack) logged by the KDS.
- **Scope:** Realtime pipeline (outbox relay → WebSocket), edge agent, KDS app.
- **Rationale:** Kitchen latency directly affects food timing.
- **Release:** R1.

### NFR-PERF-004 — POS UI response to item tap
- **Target:** Visual feedback ≤ 100 ms p95 for adding an item, opening a modifier dialog, or switching category, offline or online. Cart totals are calculated locally with the shared calculator.
- **Measurement:** In-app performance marks reported via telemetry; automated UI perf test on the reference device.
- **Scope:** `apps/ops` POS and waiter modes; kiosk ≤ 150 ms.
- **Rationale:** Speed at the counter is the core value of a POS.
- **Release:** R1.

### NFR-PERF-005 — Standard report generation time
- **Target:** ≤ 5 s p95 for standard reports covering 1 branch × 1 month; ≤ 15 s for 20 branches × 1 month; larger exports run asynchronously with notification.
- **Measurement:** APM on report endpoints with production-like data volumes (seeded at NFR-SCAL-002 rates).
- **Scope:** Reporting read models.
- **Rationale:** Owners check reports daily; reports must not load the transactional DB (read replica or projections).
- **Release:** R1.

## Availability

### NFR-AVL-001 — Cloud service availability
- **Target:** ≥ 99.9 % monthly for core APIs (ordering, payment callbacks, realtime, device sync), which is about 43 min/month of downtime. Admin back office ≥ 99.5 %.
- **Measurement:** External uptime probes from Bangladesh plus SLO burn-rate monitoring.
- **Scope:** Cloud services. Branch-local continuity is covered by NFR-OFF-001.
- **Rationale:** Restaurants trade 12+ hours a day, 7 days a week. The offline design reduces the impact of cloud downtime on staff channels, but customer channels depend on the cloud.
- **Release:** R1. 99.95 % is considered for R3 based on cost ([Open Q-174]).

### NFR-AVL-002 — Planned maintenance windows outside trading hours
- **Target:** Planned maintenance that affects availability only between 03:00 and 06:00 Asia/Dhaka; ≤ 4 h per month; announced ≥ 72 h ahead (FR-PLT-015 in R3, by email before that).
- **Measurement:** Change calendar, status page.
- **Rationale:** Peak lunch and dinner service must never be interrupted.
- **Release:** R1.

## Reliability

### NFR-REL-001 — No accepted order is ever lost
- **Target:** 0 orders lost after the client has received an acceptance (cloud or edge agent). Durable write before acknowledgement; device outbox survives restart and power loss.
- **Measurement:** Reconciliation job comparing device/agent command logs with cloud orders daily; chaos tests (kill processes, cut network mid-submit).
- **Scope:** Devices, edge agent, API, database.
- **Rationale:** A lost order means a hungry guest and lost revenue.
- **Release:** R1.

### NFR-REL-002 — No duplicate financial transaction from retries/duplicates
- **Target:** 0 duplicate orders, payments, refunds or kitchen tickets caused by retries, double taps, replays or concurrent submissions (idempotency, FR-ORD-002, FR-PAY-008).
- **Idempotency-key retention:** the server keeps each key, request hash and response for **≥ 72 h** for online requests (CAND-18, [ADR-008](../11-adr/ADR-008-uuidv7-idempotency.md)). **Sync command keys** (offline outbox, FR-ORD-002) are kept for **≥ the maximum offline window + 7 days**, so a late replay still deduplicates [CR-007].
- **Measurement:** Automated idempotency test suite (concurrent duplicate submissions, replay after timeout, replay at 71 h); daily duplicate-detection query in production.
- **Rationale:** Financial correctness.
- **Release:** R1.

### NFR-REL-003 — Exactly-once business effect for external callbacks
- **Target:** Gateway/MFS callbacks, aggregator webhooks and outbox events are applied with exactly-once *effect* (at-least-once delivery + idempotent consumers keyed by external ID).
- **Measurement:** Contract tests replaying callbacks 2–5×; production inbox dedupe metrics.
- **Release:** R1 for internal events; R2 for gateway callbacks.

## Offline

### NFR-OFF-001 — Offline operating duration for POS/waiter/KDS
- **Target:** POS, waiter and KDS keep operating in LAN_ONLY for ≥ 8 h with typical branch volume (≈ 600 orders) without data loss or a performance drop beyond NFR-PERF-004. The configurable maximum (FR-SYN-007) defaults to 12 h. Device storage must hold ≥ 2 business days of the branch's data.
- **Measurement:** Offline soak test in staging/lab with recorded production-like traffic.
- **Scope:** `apps/ops`, edge agent.
- **Rationale:** Internet outages in Bangladesh can last hours ([Assumption R-150]). Decision D3.
- **Release:** R1.

### NFR-OFF-002 — Resync time after reconnect
- **Target:** 1,000 queued commands from one branch are synced (applied or recorded as conflicts) in ≤ 5 min after connectivity returns, without degrading other tenants' p95 latency by more than 10 %.
- **Measurement:** Resync load test.
- **Release:** R1.

## Scalability

### NFR-SCAL-001 — Capacity horizon (tenants, branches, devices)
- **Target:** The architecture supports 1,000 tenants, 3,000 branches and 15,000 devices (≈ 5 per branch) without redesign; the first-year expectation is ≤ 100 tenants ([Assumption Q-175]). Horizontal scaling of stateless API/worker/realtime nodes; database vertical scaling and read replicas before partitioning.
- **Measurement:** Capacity model reviewed per release; load test at 2× the current production peak.
- **Release:** Design in R1; validated in R2.

### NFR-SCAL-002 — Peak branch throughput
- **Target:** Per branch: 60 order submissions per minute peak (e.g. food-court kiosks), 300 realtime events per minute, 50 concurrently connected devices. **Per kitchen printer: 30 KOTs per minute** sustained [CR-007]; branches that need more add a printer per station. Per tenant: 300 devices. Platform peak (Friday dinner): 5,000 orders/min ([Assumption R-309]).
- **Measurement:** Load test profile derived from these numbers.
- **Release:** R1.

## Security

### NFR-SEC-001 — Tenant data isolation
- **Target:** 0 cross-tenant data access. Enforced at application level (tenant context on every query) **and** database level (PostgreSQL RLS with tenant session variable). Caches, files, search indexes and realtime rooms are tenant-namespaced.
- **Measurement:** Automated isolation test suite (every endpoint called with another tenant's IDs must return 404/403); RLS policy tests; external penetration test before R1 go-live.
- **Release:** R1. See [ADR-003](../11-adr/ADR-003-postgresql-multitenancy-rls.md).

### NFR-SEC-002 — Application security verification level
- **Target:** OWASP ASVS Level 2 controls for all apps and APIs ([Verify] current ASVS version); OWASP Top 10 and API Security Top 10 addressed; no High/Critical findings open at release.
- **Measurement:** Security checklist per release; SAST, dependency scanning and DAST in CI; annual third-party pentest.
- **Release:** R1.

### NFR-SEC-003 — Encryption in transit and at rest
- **Target:** TLS 1.2+ (TLS 1.3 preferred) everywhere, including device↔edge agent on the LAN, which is **mandatory in R1** (publicly trusted certificate via ACME DNS-01, see NFR-SEC-007) [Confirmed Q-176]; HSTS on web domains. AES-256 encryption at rest for database, backups and object storage; field-level encryption for integration secrets.
- **Release:** R1.

### NFR-SEC-004 — Secrets management
- **Target:** No secrets in source code or images; secrets in a managed vault; rotation ≤ 90 days (or on staff change); per-tenant gateway credentials encrypted with a key-management service.
- **Measurement:** Secret scanning in CI (blocking); vault audit logs.
- **Release:** R1.

### NFR-SEC-005 — Credential storage
- **Target:** Passwords and PINs hashed with Argon2id (memory ≥ 19 MiB, iterations ≥ 2, per current OWASP guidance [Verify]) or bcrypt cost ≥ 12; device PIN verifiers use the same algorithm with device-appropriate parameters; tokens are random ≥ 128 bits.
- **Release:** R1.

### NFR-SEC-006 — Abuse/rate limiting
- **Target:** Rate limits per IP, per token, per tenant and per phone on public endpoints. Proposed defaults:
  - QR order submit: 10 per minute per session.
  - Service requests: 6 per minute per session.
  - OTP send: 3 per hour per phone.
  - Login: 10 per minute per IP.
  - Coupon validation: 10 per minute per customer.
  - **[CR-007, Proposed]** Optional QR session PIN: 5 wrong guesses per dining session across all browsers, then the PIN is locked for 15 minutes and the waiter is alerted.
  - **[CR-007, Proposed]** Exports (reports, audit, data-subject): 2 running and 10 started per tenant per hour; more are queued or refused with 429.
  - **[CR-007, Proposed]** Sync upload: 120 commands per minute per device (bursts after reconnect are paced with `Retry-After`, nothing is dropped).
  - **[CR-007, Proposed]** Number leases: at most 3 outstanding leases per device and series.
- **Measurement:** Limits verified by automated tests; 429 rates monitored.
- **Release:** R1.

### NFR-SEC-007 — Secure context on the branch LAN
- **Target:** All device↔edge-agent traffic uses `https://` / `wss://` to `<agent-id>.edge.<platform-domain>` with a **publicly trusted certificate** obtained by the cloud via ACME DNS-01 and delivered to the agent; a public DNS record points to the agent's LAN IP. No plain HTTP/WS and no local CA on the LAN. PWAs keep one origin (the cloud HTTPS origin, service-worker cache for offline start). Device pairing grants Chrome's Local Network Access permission [Confirmed Q-357].
- **Network segmentation [CR-007]:** guest Wi-Fi cannot reach printers, the cash-drawer port or the edge agent. This is a **G-SITE condition** checked at site acceptance.
- **Measurement:** Automated check that the agent refuses non-TLS connections; site test from guest Wi-Fi (no staff host reachable, nothing prints, no drawer opens); certificate expiry monitoring (renewal ≥ 14 days before expiry); site-survey test that the router resolves the agent hostname to the private IP (DNS-rebinding protection off or excepted, R-504); pairing test grants LNA permission (R-505).
- **Rationale:** Service workers and secure-context browser APIs require HTTPS; device tokens and PIN sessions must not travel in clear text on restaurant Wi-Fi.
- **Release:** R1 (CAND-08).

### NFR-SEC-008 — Edge-agent key custody
- **Target:** The edge agent generates its TLS key pair on the appliance and sends only a certificate signing request to the cloud. The private key never leaves the agent: it is not in the cloud, in backups or in logs. A replaced appliance gets a new key.
- **Anti-rollback [CR-007]:** the agent refuses a validly signed release older than the installed one. A downgrade happens only as the local auto-rollback after a failed health check, or through a platform-signed rollback instruction naming the target release.
- **Measurement:** Certificate-request test (the cloud receives only the CSR); secret scan of agent backups, support bundles and logs; penetration-test check.
- **Release:** R1 (CR-003; [offline sync protocol §13](../13-detailed-design/sync/offline-sync-protocol.md#13-design-decisions-and-cr-candidates)).

## Privacy & retention

### NFR-PRIV-001 — Personal-data minimization and purpose limitation
- **Target:** Personal data is collected only for documented purposes (order contact, account, marketing with consent). Phone numbers are masked in UIs unless the role has `customers.profile.view_pii`. No customer PII in logs. Card data is never stored (hosted gateways only).
- **Measurement:** Data inventory reviewed per release; log scanning for PII patterns.
- **Privacy notice [CR-007, Pending G-LEGAL wording]:** shown in BN and EN where personal data is collected: a footer link on every QR page (FR-QR-002 AC-5), next to the optional name/phone on takeaway orders (read out or printed on the token slip by the cashier), and in staff onboarding (invitation page, SCR-ADM-001).
- **R1 scope** [Confirmed Q-351 · G-LEGAL]: QR guests are anonymous; no customer accounts until R2; the only customer personal data is an optional name and phone for takeaway and an optional buyer name/BIN on invoices.
- **Rationale:** Bangladesh Personal Data Protection Ordinance 2025; cross-border hosting proceeds with DPA, privacy notice and legal sign-off at G-LEGAL [Confirmed Q-177 · G-LEGAL]; good practice regardless.
- **Release:** R1.

### NFR-PRIV-002 — Data subject requests (access/deletion)
- **Target:** Access and deletion requests fulfilled within 30 days. Deletion anonymises customer PII on historic orders while keeping financial records.
- **Release:** R1 (manual process supported by tools), R2 automated.

### NFR-PRIV-003 — Data classification tags
- **Target:** Every table/entity carries a data-classification tag: `public`, `internal`, `personal`, `financial`, or `restricted` (candidate class pending G-LEGAL). Tags drive log scrubbing, export permissions and backup/region placement, so a future localisation obligation can be met by relocating specific stores ([ADR-015](../11-adr/ADR-015-hosting-region.md) option D, R-501).
- **Measurement:** CI check fails if a migration adds a table without a classification tag; data inventory generated from the tags each release.
- **Release:** R1 (CAND-09).

### NFR-AUD-001 — Retention of financial and audit records
- **Target:** Financial records (orders, invoices, payments, VAT data) and audit entries are kept for at least the Bangladesh statutory retention period. **Nothing financial or audit-related is deleted in R1**; default retention ≥ 6 years, configurable upward only; the final period is set at G-TAX before any purge feature exists [Confirmed Q-173 · G-TAX]. Hot storage 13 months; archive afterwards.
- **Release:** R1.

## Observability & recovery

### NFR-OBS-001 — Logs, metrics, traces with tenant/branch/device correlation
- **Target:** Every request and event carries a trace ID plus tenant, branch and device IDs. Structured JSON logs; RED metrics per endpoint; business metrics (orders per minute, payment failures, sync backlog). PII redaction applies.
- **Measurement:** Sampling audit; dashboards exist for every R1 workflow.
- **Release:** R1.

### NFR-OBS-002 — Alerting on business-critical failures
- **Target:** On-call is alerted within 5 min for:
  - API error rate > 2 % for 5 min;
  - payment callback failures;
  - outbox lag > 60 s;
  - realtime delivery failures;
  - DB replication lag;
  - edge agent offline during trading hours (tenant-visible plus support dashboard).
- **Release:** R1.

### NFR-DR-001 — Recovery point / recovery time objectives
- **Target:** RPO ≤ 5 min (continuous WAL archiving / point-in-time recovery), **also for region loss** through cross-region automated-backup replication to the DR region (approved at APR-009, CR-007); RTO ≤ 4 h for full regional recovery; ≤ 30 min for single-node failure (managed failover). Branch operations continue offline during cloud recovery (NFR-OFF-001).
- **Release:** R1.

### NFR-DR-002 — Restore drills
- **Target:** Quarterly restore drill of production backups into an isolated environment, with documented results and measured RTO; annual regional failover exercise (R2+).
- **Release:** R1.

## Usability, accessibility, localization, compatibility

### NFR-A11Y-001 — Accessibility level of customer-facing UIs
- **Target:**
  - WCAG 2.2 AA for QR, online and kiosk.
  - Staff UIs follow AA contrast and touch-target guidance: touch targets ≥ 44 × 44 px (≥ 48 px on kiosk/POS); no information conveyed by colour alone (KDS states use icon and text plus colour).
  - Kiosk accessibility mode (FR-KSK-011).
- **Measurement:** Automated axe checks in CI; manual audit per release.
- **Release:** R1.

### NFR-L10N-001 — Bangla and English across customer and staff UIs
- **Target:**
  - All UI strings externalised.
  - EN and BN complete for customer UIs and printed customer documents at R1; staff UIs EN plus BN for POS/waiter/KDS at R1 ([Open Q-178] priority of BN for admin).
  - A Bengali-capable font is paired with the brand font ([ADR-014](../11-adr/ADR-014-design-system.md)).
  - Thermal printers render Bangla correctly: always rasterized by the edge agent (NFR-L10N-003) [Confirmed Q-169].
- **Measurement:** Missing-translation check in CI; visual test of receipts.
- **Release:** R1.

### NFR-L10N-002 — Currency, number, date and time formatting
- **Target:** BDT with the ৳ symbol and South-Asian digit grouping option (e.g. ৳1,25,000 vs ৳125,000; [Open Q-179]); dates in the branch timezone (default Asia/Dhaka); 12/24 h per setting; optional Bengali numerals (Q-163). The server stores UTC; business-day logic uses branch time.
- **Release:** R1.

### NFR-L10N-003 — Bangla prints legibly on supported receipt/KOT printers
- **Target:** All Bangla text on receipts, Mushak 6.3 invoices and KOTs is rendered by the edge agent as raster images (`GS v 0`), so it is legible on every printer on the supported list regardless of built-in fonts [Confirmed Q-312 · G-SITE]. A 30-line 80 mm receipt prints in ≤ 2 s p95 [Proposed].
- **Measurement:** Hardware-lab validation per printer model ([integrations-and-hardware](../07-architecture/integrations-and-hardware.md) checklist item 2); visual regression of rendered receipt images.
- **Rationale:** Many low-cost thermal printers lack Bengali fonts (R-106).
- **Release:** R1 (CAND-07).

### NFR-COMP-001 — Supported browsers, OS and devices
- **Target (R1):**

  | App | Supported |
  |---|---|
  | QR / online (customer) | Chrome Android last 2 major versions, Samsung Internet last 2, Safari iOS 16+, desktop Chrome/Edge/Firefox/Safari last 2 |
  | POS (`apps/ops`) | Windows 10/11 15.6" touch all-in-one, current Chrome or Edge [Confirmed Q-180 · G-SITE] |
  | Waiter (`apps/ops`) | Android 12+ phones (6"+), current Chrome [Confirmed Q-180] |
  | KDS / expo (`apps/ops`) | 10–13" Android 12+ tablet, or 15–22" display with an Android box, current Chrome in kiosk mode [Confirmed Q-180] |
  | Kiosk (R2) | Chrome kiosk mode on Android 11+ / Windows 10+; portrait 21–32" |
  | Admin | Chrome/Edge/Firefox/Safari desktop last 2 |
  | Edge agent | Ubuntu Server LTS x64 on a dedicated fanless mini-PC appliance [Confirmed Q-161 · G-SITE] |
  | Printers | 80 mm thermal, ESC/POS, Ethernet, `GS v 0` raster; USB only on the agent host [Confirmed Q-312] |

- **Release:** R1. Not supported in R1: Android POS units with built-in printers (need a native bridge). Pilot-owned devices are validated at the site survey (G-SITE).

### NFR-USAB-001 — POS speed and learnability
- **Target:** ≤ 3 taps to add a simple item (no required modifiers); a full takeaway order of 3 items with cash payment in ≤ 30 s by a trained cashier; a new cashier completes standard tasks unassisted after ≤ 1 h of training.
- **Measurement:** Moderated usability tests with pilot staff before R1 go-live (stage 8 Verify).
- **Release:** R1.

## Maintainability & upgradeability

### NFR-MAINT-001 — Automated test coverage of domain logic
- **Target:** ≥ 80 % line coverage for domain/application layers; 100 % rule coverage (every branch) for the pricing calculator, the state machines and permission policies; shared calculator test vectors run on server and browser builds.
- **Measurement:** CI coverage gate.
- **Release:** R1.

### NFR-MAINT-002 — Enforced module boundaries
- **Target:** 0 violations of bounded-context import rules ([bounded-contexts §5](../06-domain-model/bounded-contexts.md#5-module-boundary-rules-enforced-in-code-later)); each context owns its DB schema namespace.
- **Measurement:** Dependency-rule linting and architecture tests in CI (blocking).
- **Release:** R1.

### NFR-UPG-001 — Zero-downtime deployments
- **Target:** Routine releases cause no downtime: rolling/blue-green deploys, backward-compatible DB migrations (expand → migrate → contract), realtime reconnect within 10 s.
- **Release:** R1.

### NFR-UPG-002 — Backward compatibility window for device apps and offline clients
- **Target:** The server accepts commands from device app version N-1 for ≥ 30 days after release N; command and event schemas are versioned; devices more than one version behind must update before going ONLINE (BR-SYN-016). An offline device that reconnects with an old version can always upload its outbox.
- **Version gate:** devices send `X-App-Version` on every request; below the minimum supported version the server returns `426 UPGRADE_REQUIRED` (error code `UPGRADE_REQUIRED`), never mid-shift without prior warning (CAND-19, [deployment-and-infrastructure](../07-architecture/deployment-and-infrastructure.md)).
- **Release:** R1.

### NFR-PORT-001 — Tenant data export format
- **Target:** Full tenant export as CSV and JSON per entity with a documented schema and manifest; produced ≤ 24 h for tenants up to 5 years of data.
- **Release:** R2 (FR-PLT-013).

## Open questions and resolved decisions

| ID | Question |
|---|---|
| Q-174 | Is 99.9 % cloud availability acceptable commercially, or do enterprise clients require 99.95 % (higher cost: multi-AZ everything, more redundancy)? |
| Q-175 | What is the realistic tenant/branch growth for years 1–3 (sales forecast)? |
| Q-176 | **Answered 2026-12-21:** yes, TLS on the LAN is mandatory in R1, using a publicly trusted certificate via ACME DNS-01 (NFR-SEC-007) [Confirmed Q-176]. |
| Q-177 | **Answered 2026-12-21:** PDPO 2025 applies; cross-border hosting proceeds with R1 data minimization, classification tags (NFR-PRIV-003), DPA and privacy notice; legal sign-off at G-LEGAL [Confirmed Q-177 · G-LEGAL]. |
| Q-178 | Is a Bangla admin back office needed at R1, or English-only admin acceptable for the pilot? |
| Q-179 | Which digit grouping should amounts use: South-Asian lakh/crore grouping or international thousands grouping? |
| Q-180 | **Answered 2026-12-21:** R1 supported hardware matrix in NFR-COMP-001; pilot devices checked at G-SITE [Confirmed Q-180 · G-SITE]. |

**Risk noted:** [R-150] Prolonged internet/power outages in pilot branches may exceed the default offline window; branches may need UPS for the edge agent and router.

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C22 new NFR-SEC-008 edge-agent key custody | CR-003 / APR-007 |
| v1.3 | 2026-12-21 | CR-C36 per-printer throughput (NFR-SCAL-002); CR-C37 fire → printed KOT (NFR-PERF-003); CR-C40 privacy-notice placement (NFR-PRIV-001); CR-C44 sync-command key retention (NFR-REL-002); CR-C47 region-loss RPO (NFR-DR-001); CR-C49 LAN segmentation (NFR-SEC-007); CR-C50 security limits (NFR-SEC-006) and agent anti-rollback (NFR-SEC-008) | CR-007 / APR-009 |
