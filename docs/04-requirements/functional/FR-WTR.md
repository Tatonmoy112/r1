# FR-WTR — Waiter App (Channel)

> Status: Baseline v1.2 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-DIN](FR-DIN.md) · [FR-ORD](FR-ORD.md) · [FR-KIT](FR-KIT.md) · [FR-BIL](FR-BIL.md) · [02-waiter-table-service](../../05-workflows/02-waiter-table-service.md) · [12-table-05-cross-channel-scenario](../../05-workflows/12-table-05-cross-channel-scenario.md)

## 1. Scope

| Item | Description |
|---|---|
| Nature | **Channel interface** (`channel = WAITER`, `fulfillment = DINE_IN`) delivered by `apps/ops` in WAITER role mode, installed as a PWA on Android phones or tablets. It reuses the DIN, ORD, KIT, BIL and PAY rules. |
| Owns | Waiter UI state, local cart, notification inbox view |
| Key needs | One-hand mobile use; offline over the LAN (D3); real-time alerts (food ready, QR orders, service requests) |
| Out of scope | Handheld card terminals (R3) |

## 2. Requirements

### FR-WTR-001 — Assigned sections/tables view
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER, I want to see my tables first and their status, so that I focus on my guests.
- **Acceptance criteria:**
  - AC-1: The default filter is "My tables" (FR-DIN-006 assignments), and "All tables" can be toggled.
  - AC-2: The table cards show state, guest count, elapsed time, unbilled amount and alerts (ready items, open requests).
- **Depends on:** FR-DIN-001, FR-DIN-006

### FR-WTR-002 — Open session with guest count
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER, I want to seat guests and open the table in two taps, so that QR ordering and orders can start.
- **Acceptance criteria:**
  - AC-1: Opening sets the session to OPEN with the waiter assigned. It enables QR ordering for the table (FR-QR-004) and optionally shows the session PIN (FR-QR-005).
- **Depends on:** FR-DIN-002

### FR-WTR-003 — Take orders with seats, courses and notes
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER, I want to enter items with seat numbers, courses and notes, so that the kitchen and billing are accurate.
- **Acceptance criteria:**
  - AC-1: Each item can carry seat, course (default from the product, FR-CAT-016) and a note.
  - AC-2: Allergen notes are highlighted on the KDS (FR-KIT-002).
  - AC-3: Waiters **request** discounts; they cannot apply them **[Confirmed Q-228]**. Given a waiter requests a 10% discount with a reason, then a SUPERVISOR or BRANCH_MANAGER approves it (on the waiter's device by PIN override, or from the POS) before it is applied (`pricing.discount.request`).
- **Depends on:** FR-ORD-011, FR-ORD-012, FR-CAT-016, FR-IAM-006

### FR-WTR-004 — Send, hold and fire courses
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER, I want to send starters now and fire mains later, so that courses are timed.
- **Acceptance criteria:**
  - AC-1: The "Send" action fires non-held items. Held courses show a "Fire" button. Firing creates tickets (FR-KIT-007).
- **Depends on:** FR-ORD-007, FR-KIT-007

### FR-WTR-005 — Notifications: food ready, service requests, QR orders awaiting approval
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER, I want instant alerts on my phone, so that I react quickly.
- **Acceptance criteria:**
  - AC-1: Alerts arrive within NFR-PERF-003 timing, with sound and vibration (configurable), and are listed in an inbox.
  - AC-2: Acknowledging an alert updates the source (e.g. the service request becomes ACKNOWLEDGED).
  - AC-3: R1 alerts are **in-app**: during a shift the app keeps the screen awake with the Screen Wake Lock API and plays sound and vibration; web push is best-effort only; a native wrapper is re-evaluated in R3 (Q-009) **[Confirmed Q-304]**.
  - AC-4: Overdue QR approvals re-alert the assigned waiter at 2 minutes (FR-QR-017).
- **Depends on:** FR-NTF-001, FR-KIT-012, FR-DIN-008, FR-QR-017

### FR-WTR-006 — Approve/reject QR orders
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER, I want to confirm QR orders from my tables, so that mistaken or prank orders don't reach the kitchen.
- **Acceptance criteria:**
  - AC-1: Approve → ACCEPTED, then fired per course rules. Reject requires a reason, which is shown to the guest.
  - AC-2: Two waiters acting on the same order: the first wins, and the second sees "already handled by …" (FR-ORD-019).
- **Depends on:** FR-ORD-005, FR-ORD-019

### FR-WTR-007 — Mark items served
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a WAITER, I want to mark items served, so that fulfillment and timing reports are accurate.
- **Acceptance criteria:**
  - AC-1: READY → SERVED per item or per round.
  - AC-2: Served time is recorded.
- **Depends on:** FR-ORD-022

### FR-WTR-008 — Transfer/merge tables
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a WAITER, I want to move guests to another table or join tables, so that the system matches reality.
- **Acceptance criteria:**
  - AC-1: Uses FR-DIN-004 and FR-DIN-005.
  - AC-2: QR tokens of the old table no longer order into the moved session (BR-QR-002).
- **Depends on:** FR-DIN-004, FR-DIN-005

### FR-WTR-009 — Request/print bill and split bill
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER, I want to print the bill and split it at the table, so that guests pay quickly.
- **Acceptance criteria:**
  - AC-1: Uses FR-BIL-001, FR-BIL-002 and FR-BIL-004.
  - AC-2: Printing goes to the configured section printer via the edge agent.
- **Depends on:** FR-BIL-001, FR-BIL-002, FR-BIL-004

### FR-WTR-010 — Collect payment if permitted (cash/MFS record)
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a WAITER with permission, I want to record cash or bKash payments at the table, so that guests don't go to the counter.
- **Details:** **[Confirmed Q-210]** Waiters do **not** take payment in R1 by default: the waiter brings the bill folder to the cashier, who settles it on the POS. `payments.payment.capture` is config-off for WAITER. A tenant may enable it later; cash collected by waiters is then posted to a designated cashier shift (SHARED_DRAWER mode, FR-CSH-002), never held without a shift. **[Pending G-TAX — CR-005]** When enabled, a waiter capture works only ONLINE or LAN_ONLY (never DEVICE_ONLY), because the waiter device has no invoice series: the check's invoice takes the next number of the branch's default register series, issued by the cloud or the edge agent (FR-BIL-005).
- **Acceptance criteria:**
  - AC-1: Without `payments.payment.capture`, the pay button is hidden and the server rejects the action.
  - AC-2: Given the pilot default configuration, then the waiter app shows "Bill sent to cashier" instead of a pay button.
- **Depends on:** FR-PAY-002, FR-PAY-007, FR-CSH-002

### FR-WTR-011 — Works offline over the LAN via the edge agent
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER, I want to keep taking orders when the internet is down, so that service continues.
- **Acceptance criteria:**
  - AC-1: With the LAN up and the internet down, orders reach the KDS and printers. An offline banner is shown.
  - AC-2: QR-originated features are unavailable to guests (cloud-only) and the waiter app says so.
- **Depends on:** FR-SYN-002, FR-SYN-004

### FR-WTR-012 — Runs as installable PWA on Android phones/tablets
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want to install the waiter app on cheap Android phones without an app store, so that rollout is easy.
- **Acceptance criteria:**
  - AC-1: The PWA installs from the browser and is registered via pairing code (FR-ORG-007).
  - AC-2: It works on the supported Android/Chrome versions (NFR-COMP-001): Android 12+ phones, 6" or larger, current Chrome **[Confirmed Q-180 · G-SITE]**.
  - AC-3: It survives backgrounding without losing unsent orders.
- **Depends on:** FR-ORG-007, NFR-COMP-001

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-WTR-001 | A waiter may act on any table in their branch if permitted, but notifications go to the assigned waiter first | [Proposed] | FR-WTR-001, 005 |
| BR-WTR-002 | Unsent waiter orders are kept locally until acknowledged by the cloud or the edge agent | [Proposed] | FR-WTR-011, 012 |

## 4. Data touched
Via APIs: DiningSession, Order, ServiceRequest, Check, Payment. Local: outbox and cached floor/catalog.

## 5. Permissions introduced
`waiter.app.access` (WAITER, SUPERVISOR, BRANCH_MANAGER). Other permissions come from ordering, dining, billing and payments.

## 6. Open questions and resolved decisions
- **Q-210 / Q-105 — Answered 2026-12-21:** waiters do not take payment by default; the cashier settles.
- **Q-228 — Answered 2026-12-21:** waiters request discounts only.
- **Q-304 — Answered 2026-12-21:** in-app alerts with Wake Lock; web push best-effort.
- **Q-216:** Must the waiter app support a "shared device for a section" mode (several waiters on one tablet with PIN switching) in the pilot?

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.2 | 2026-12-21 | CR-C31 waiter capture ONLINE/LAN only, default register series [Pending G-TAX] | CR-005 / APR-008 |
