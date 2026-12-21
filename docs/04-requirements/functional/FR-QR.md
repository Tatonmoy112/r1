# FR-QR — QR Table Ordering (Channel)

> Status: Baseline v1.3 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-ORD](FR-ORD.md) · [FR-DIN](FR-DIN.md) · [FR-BIL](FR-BIL.md) · [FR-PAY](FR-PAY.md) · [security-architecture](../../07-architecture/security-architecture.md) · [01-qr-dine-in](../../05-workflows/01-qr-dine-in.md) · [ADR-012](../../11-adr/ADR-012-authentication-devices-pin.md)

## 1. Scope

| Item | Description |
|---|---|
| Nature | **Channel interface** (`channel = QR`, `fulfillment = DINE_IN`) delivered by `apps/storefront` in the guest's mobile browser. Contains **no business rules of its own**. Validation, pricing, acceptance, kitchen and billing are done by ORD, PRC, DIN, KIT, BIL and PAY. |
| Owns | QR code issuance (TableQrCode, signed table token), guest dining-session token issuance and binding |
| Modes (per branch, FR-QR-003; setting `channel.qr.mode`) | MENU_ONLY · ORDER · ORDER_AND_PAY (requires ORDER; R2) |
| Out of scope | Native app; ordering from outside the restaurant without a valid session |

### Security model summary [Proposed]
- **Table token:** printed in the QR URL. It is long-lived, signed (HMAC with a per-tenant key) and identifies tenant/branch/table. It can be **revoked or regenerated** (FR-QR-001). On its own it allows **only menu browsing**.
- **Dining-session token:** issued to a browser only when the table has an OPEN dining session (auto-opened by the guest's first scan under the default AUTO_OPEN policy, or opened by staff under STAFF_OPENS; Q-213). It is short-lived and sliding: it expires when the session closes, or after N minutes of inactivity. It is stored as an HttpOnly cookie scoped to the storefront domain. Every order and service request requires a valid session token. Details: [ADR-012](../../11-adr/ADR-012-authentication-devices-pin.md).

## 2. Requirements

### FR-QR-001 — Generate, print, download, regenerate and revoke per-table QR codes (signed table token)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want to print a QR code for every table and replace it if it is damaged or misused, so that guests always land on the right table.
- **Details:** Generate per table: a URL `https://<brand-domain>/t/<signed-token>`. Download as PNG/SVG/PDF in printable table-tent templates with brand logo, table number and short instructions in EN/BN. Regenerate creates a new token version and invalidates the old one, which then shows a "this code is no longer valid — please ask staff" page. **Revoking** a code is done by regenerating it; there is no separate revoke action [CR-003].
- **Acceptance criteria:**
  - AC-1: Given 20 tables, when "print all" is used, then a PDF with 20 labelled codes is produced.
  - AC-2: Given a table's QR is regenerated, then the old QR URL no longer resolves to the table.
  - AC-3: Given a tampered token (signature invalid), then the server returns a generic "invalid code" page and logs the attempt.
- **Business rules:** BR-QR-001
- **Depends on:** FR-ORG-005, FR-CFG-011

### FR-QR-002 — Scan opens the branded menu in the browser without installing an app; EN/BN toggle
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER, I want to scan and see the menu immediately in my language, so that I can choose food easily.
- **Details:** It shows the brand theme, table number, menu filtered by current availability (FR-CAT-009, FR-CAT-001 schedules, sold-out FR-CAT-010), images, prices (QR/DINE_IN price list FR-PRC-001), allergens and dietary tags (FR-CAT-008). The language defaults to the browser language if enabled, otherwise the branch default, and can be toggled.
- **Acceptance criteria:**
  - AC-1: The first meaningful menu render meets NFR-PERF-001.
  - AC-2: A sold-out item is shown as unavailable and cannot be added.
  - AC-3: Bangla text renders with the Bengali-capable font (ADR-014).
  - AC-4: Given the tenant's price mode is VAT-exclusive (the default), then the menu shows the configured notice "Prices exclude 5% VAT" in the selected language on every menu page and in the cart **[Confirmed Q-114 · G-TAX]**.
  - AC-5: Given any QR page, then a "Privacy" link in the footer opens the tenant's privacy notice in the selected language (BN or EN) before the guest enters a name or phone (NFR-PRIV-001, CR-007) [Pending G-LEGAL wording].
- **Depends on:** FR-CAT-008, FR-CAT-009, FR-CAT-010, FR-PRC-003, NFR-PERF-001, NFR-L10N-001

### FR-QR-003 — QR mode per branch: menu-only, order-enabled, pay-enabled
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want to choose whether QR is a digital menu, an ordering tool, or full self-service, so that it fits each restaurant's service style.
- **Acceptance criteria:**
  - AC-1: In MENU_ONLY mode, there is no cart and the order API rejects QR orders for that branch.
  - AC-2: ORDER_AND_PAY can only be set when ORDER is allowed and a gateway is configured (FR-CFG-006).
  - AC-3: A mode change takes effect for new page loads; open carts are revalidated at submit.
- **Depends on:** FR-CFG-004, FR-CFG-006

### FR-QR-004 — Ordering requires an active dining session (staff-opened or auto-opened per policy)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want QR orders accepted only for tables that are actually seated, so that pranks and remote orders don't reach the kitchen.
- **Details:** Session-open policy, set per branch with `dining.qr_auto_open_session` (FR-CFG-008; true = AUTO_OPEN) **[Confirmed Q-213]**:
  - AUTO_OPEN (**default**): guests scan and order immediately. The first valid scan opens a session and notifies the section's waiter. The **first QR round of every session always requires staff acceptance**, whatever the auto-accept setting (FR-QR-008); this confirms the guest is physically at the table and defeats ordering from an old photographed QR.
  - STAFF_OPENS (optional): the guest sees "please wait for staff to seat you"; they can browse but not order until the waiter opens the session.
- **Acceptance criteria:**
  - AC-1: Under STAFF_OPENS with no OPEN session, then "add to cart" is allowed but "submit" is blocked with a message, and a "call waiter" button is offered. The call-waiter request is accepted with the table-token cookie alone (rate-limited) and is attached to the session when staff open it (CR-005).
  - AC-2: Under AUTO_OPEN, the first scan creates a session and notifies the section's waiter.
  - AC-3: Under AUTO_OPEN, given the branch sets QR auto-accept, then the session's first round still waits for staff acceptance and later rounds are auto-accepted.
- **Business rules:** BR-QR-002
- **Depends on:** FR-DIN-002, FR-CFG-008

### FR-QR-005 — Short-lived dining-session token; scanning an old photo cannot order after the session closes
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want old QR photos and shared links to be useless for ordering, so that nobody orders to a table remotely.
- **Details:** The session token is bound to the dining session ID. It expires when the session closes, or after idle timeout (30 min sliding **[Confirmed CR-003]**). Each browser gets its own token. Optional session PIN: the waiter tells the guests a 4-digit code that must be entered once. It is **off by default** **[Confirmed Q-213]** and can be enabled per branch.
- **Acceptance criteria:**
  - AC-1: Given the session for Table 05 was CLOSED, when a guest uses a token from it, then ordering is refused (`SESSION_CLOSED`), and a new scan shows menu-only until a new session is opened. A token that expired after the idle timeout gets 401 `UNAUTHENTICATED` and the guest rescans (CR-005).
  - AC-2: Given the session PIN is enabled, then a wrong PIN 5 times triggers a lockout for that browser and alerts the waiter.
  - AC-3: The token is never exposed in URLs after the first exchange (an HttpOnly cookie is used).
- **Business rules:** BR-QR-002, BR-QR-003
- **Depends on:** FR-DIN-007, NFR-SEC-006

### FR-QR-006 — Several guests at one table share the session and see all its rounds
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER in a group, I want to order from my own phone and see what my table has ordered, so that we don't duplicate orders.
- **Details:** Each browser has its own cart. Submitted orders are visible to every browser in the session (items, status, who ordered: "Guest 1/2", or a name if entered). Carts are not shared before submission **[Proposed]**.
- **Acceptance criteria:**
  - AC-1: Two phones submit separately, and both see 2 orders under "Table orders" within NFR-PERF-003 timing.
  - AC-2: Orders from waiter or POS for the same session also appear (source shown as "Staff").
- **Depends on:** FR-DIN-003, FR-ORD-021

### FR-QR-007 — Cart with modifiers, notes, allergens and price breakdown
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER, I want to customize items and see the price before ordering, so that there are no surprises.
- **Details:** Modifier rules (min/max/required) are enforced in the UI and re-validated server-side (FR-ORD-003). The price preview uses the shared calculator (FR-PRC-012) and shows subtotal, service charge, VAT and an estimated total, with "final bill may differ if discounts apply".
- **Acceptance criteria:**
  - AC-1: A required modifier group that is not satisfied blocks "add to cart" with a highlighted group.
  - AC-2: The preview total equals the server price at submission, or the server response explains the difference (FR-PRC-014).
- **Depends on:** FR-CAT-005, FR-PRC-012, FR-PRC-014

### FR-QR-008 — Submit order; staff approval or auto-accept per configuration
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER, I want my order confirmed quickly, so that I know it is being prepared.
- **Details:** Submit calls the order intake API with an idempotency key (FR-ORD-002). The acceptance policy (FR-ORD-005): AUTO_ACCEPT, or WAITER_APPROVAL (waiter notified, FR-WTR-006). The **first round of a session always uses WAITER_APPROVAL**; later rounds follow the branch setting, and the pilot default is WAITER_APPROVAL ("require acceptance") **[Confirmed Q-213]**. An overdue approval escalates as specified in FR-QR-017.
- **Acceptance criteria:**
  - AC-1: A double tap on "Place order" creates one order.
  - AC-2: Under WAITER_APPROVAL, the guest sees "Waiting for confirmation", then "Accepted" or "Rejected: <reason>".
  - AC-3: An item that became unavailable during submission is rejected with that item named, and the rest of the cart is preserved.
  - AC-4: Given branch auto-accept is on, when the first round of a new session is submitted, then it still waits for staff acceptance (BR-QR-005).
- **Business rules:** BR-QR-005
- **Depends on:** FR-ORD-001, FR-ORD-002, FR-ORD-003, FR-ORD-005, FR-QR-017

### FR-QR-009 — Live order status tracking
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER, I want to see whether my food is being prepared or is ready, so that I know what to expect.
- **Details:** Status labels map from order and item states: Accepted → Preparing → Ready → Served. Updates arrive over realtime (SSE/WebSocket) with polling fallback.
- **Acceptance criteria:**
  - AC-1: When the kitchen marks an item READY, the guest view updates within 5 s p95 (guest-facing status latency, NFR-PERF-003, CAND-13).
  - AC-2: The page works with polling if WebSocket is blocked.
- **Depends on:** FR-ORD-022, FR-ORD-023

### FR-QR-010 — Service requests from the QR page
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER, I want to call the waiter or ask for water or cutlery from my phone, so that I don't have to wave.
- **Acceptance criteria:**
  - AC-1: The request requires a valid session token; before a session opens, only CALL_WAITER is accepted with the table-token cookie (CR-005). It creates a ServiceRequest OPEN and shows the guest "Requested", then "On the way" when ACKNOWLEDGED.
  - AC-2: The same type of request can be made at most once per N seconds per session or, before a session, per table (`dining.service_request_rate_limit_seconds`, default 60 [Proposed]).
- **Depends on:** FR-DIN-008, FR-DIN-009

### FR-QR-011 — Request and view the bill
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER, I want to see the bill and ask for it from my phone, so that paying is faster.
- **Acceptance criteria:**
  - AC-1: "View bill" shows the current check(s) or a running total, computed server-side.
  - AC-2: "Request bill" sets BILL_REQUESTED (FR-BIL-010) and notifies the waiter.
  - AC-3: Guests can choose "split equally" or "pay my items" as a request note; staff perform the split (FR-BIL-002) **[Proposed]**.
- **Depends on:** FR-BIL-001, FR-BIL-010

### FR-QR-012 — Pay online (MFS/card via gateway)
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER, I want to pay my bill on my phone, so that I can leave without waiting.
- **Acceptance criteria:**
  - AC-1: Payment uses FR-PAY-006. On capture, the check balance updates on staff devices.
  - AC-2: A guest can pay a full check or a check assigned to them after a split.
- **Depends on:** FR-PAY-006

### FR-QR-013 — Feedback/rating after the session
`Release: R2 · Priority: P2 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER, I want to rate my visit, so that the restaurant hears my opinion.
- **Acceptance criteria:**
  - AC-1: The feedback form is available after payment or session close, for a limited time window.
- **Depends on:** FR-CUS-005

### FR-QR-014 — Rate limiting and abuse prevention
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want automated abuse of QR pages blocked, so that the kitchen and the system are protected.
- **Details:** Limits per IP, session token and table: order submissions, service requests, token exchanges. Bot protection is triggered on anomalies **[Proposed]**. Order caps: maximum quantity per line and maximum value per order without waiter approval (configurable).
- **Acceptance criteria:**
  - AC-1: Exceeding the limit returns 429 with a friendly message and is logged.
  - AC-2: An order above the value cap or a line above the quantity cap (`qr.order_caps`) is forced to WAITER_APPROVAL even under AUTO_ACCEPT.
- **Business rules:** BR-QR-004
- **Depends on:** NFR-SEC-006

### FR-QR-015 — Optional presence check (branch Wi-Fi/geofence) [Open Q-212]
`Release: R2 · Priority: P2 · Status: [Open Q-212]`
- **Story:** As an OWNER, I want to optionally confirm the guest is physically at the restaurant, so that remote ordering is even harder.
- **Acceptance criteria:**
  - AC-1: When enabled, ordering requires either the branch's public IP range or browser geolocation within X m. The method is still to be decided.

### FR-QR-016 — Accessible, fast on low-end phones and slow networks
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER with an older phone, I want the menu to load and work smoothly, so that I can order without frustration.
- **Acceptance criteria:**
  - AC-1: Meets NFR-PERF-001 and NFR-A11Y-001.
  - AC-2: Images are lazy-loaded and responsive. The JS budget for the menu route is ≤ 200 KB gzipped **[Proposed]**.
  - AC-3: The page is usable at 200% zoom and with screen readers (labels on buttons and modifiers).
- **Depends on:** NFR-PERF-001, NFR-A11Y-001, NFR-COMP-001

### FR-QR-017 — Escalation when a QR order waits too long for staff acceptance
`Release: R1 · Priority: P1 · Status: [Confirmed CR-001]`
- **Story:** As a GUEST_CUSTOMER, I want my order confirmed even if my waiter is busy, and as a BRANCH_MANAGER I want overdue QR orders escalated, so that no guest waits unnoticed.
- **Details:** Applies to every QR round in SUBMITTED state awaiting staff acceptance (FR-QR-008). Timers start at submission and use the server clock. Default timeline **[Confirmed Q-403]**, configurable per branch (`qr.approval_escalation`, FR-CFG-008):
  1. **2 min:** re-alert the assigned waiter (sound and vibration, FR-WTR-005).
  2. **4 min:** alert the SUPERVISOR/BRANCH_MANAGER devices and the POS ("QR orders awaiting acceptance" list).
  3. **5 min:** the guest's page shows "We're confirming your order with staff" in the selected language.
  - Any user with `ordering.order.accept` can accept or reject an escalated round. Acceptance stops all timers.
  - Escalations are recorded on the order timeline (FR-ORD-021) and reported as QR approval wait (OSC-02, median ≤ 2 min).
- **Acceptance criteria:**
  - AC-1: Given a QR round submitted at 19:00:00 and not accepted, then the assigned waiter is re-alerted at 19:02:00, the supervisor devices and POS are alerted at 19:04:00, and the guest message appears at 19:05:00.
  - AC-2: Given the waiter accepts at 19:03:10, then no supervisor alert or guest message is sent.
  - AC-3: Given the branch changes the timings to 1/3/4 minutes, then new rounds use the new timings; rounds already waiting keep their timers.
  - AC-4: Given the cloud is unreachable (LAN_ONLY), then no escalation is needed, because QR ordering is cloud-only (FR-WTR-011 AC-2).
  - AC-5: Each escalation step writes a timeline event with the step and the alerted users.
- **Business rules:** BR-QR-006
- **Depends on:** FR-QR-008, FR-WTR-005, FR-WTR-006, FR-NTF-001, FR-CFG-008, FR-ORD-021

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-QR-001 | A table token alone grants only menu browsing; a revoked token version resolves to an "invalid code" page | [Proposed] | FR-QR-001 |
| BR-QR-002 | QR orders and service requests require a valid dining-session token for an OPEN session of that table. Exception: before a session opens, a CALL_WAITER request needs only the table-token cookie (CR-005). A transfer revokes the old table's tokens; they then get `SESSION_NOT_OPEN` (CR-005) | [Proposed] | FR-QR-004, 005, 010; FR-DIN-004 |
| BR-QR-003 | Session tokens expire at session close or after idle timeout and are never placed in URLs after exchange | [Proposed] | FR-QR-005 |
| BR-QR-004 | Orders above the configured value/quantity cap require waiter approval regardless of auto-accept | [Proposed] | FR-QR-014 |
| BR-QR-005 | The first QR round of every dining session requires staff acceptance, regardless of the branch auto-accept setting | [Confirmed Q-213] | FR-QR-004, 008 |
| BR-QR-006 | A QR round awaiting acceptance escalates on the configured timeline (default 2 min waiter, 4 min supervisor/POS, 5 min guest message); escalation never auto-accepts or auto-rejects | [Confirmed Q-403] | FR-QR-017 |

## 4. Data touched
TableQrCode (table_id, token_version, issued_at, revoked_at), GuestSessionToken (session_id, browser fingerprint hash, expires_at), plus Ordering, DiningSession, ServiceRequest and Check via their APIs.

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `qr.code.manage` (generate/regenerate/revoke/print) | ORG_ADMIN, BRANCH_MANAGER |
| `qr.mode.configure` | ORG_ADMIN |
| Guest actions | GUEST_CUSTOMER with a valid session token (not role-based) |

## 6. Open questions and resolved decisions
- **Q-212:** Is a presence check (Wi-Fi IP / geofence) wanted, and is it acceptable for privacy (location permission prompt)?
- **Q-213 — Answered 2026-12-21:** AUTO_OPEN is the default; the first QR round of every session always needs staff acceptance; later rounds follow the branch auto-accept setting (pilot default: require acceptance); no session PIN by default.
- **Q-403 / Q-255 — Answered 2026-12-21:** escalation at 2 min (waiter), 4 min (supervisor/manager devices and POS), 5 min (guest message); configurable (FR-QR-017).
- **Q-114 — Answered 2026-12-21:** VAT-exclusive prices by default with a "Prices exclude 5% VAT" notice on the menu (FR-QR-002 AC-4).

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C13 QR mode names; CR-C24 revoke = regenerate; CR-C07 30 min idle | CR-003 / APR-007 |
| v1.2 | 2026-12-21 | CR-C26 token codes; CR-C27 caps and rate-limit keys; CR-C32 call waiter before a session; CR-C33 BR-QR-002 | CR-005 / APR-008 |
| v1.3 | 2026-12-21 | CR-C40 privacy-notice link on QR pages (FR-QR-002 AC-5) | CR-007 / APR-009 |
