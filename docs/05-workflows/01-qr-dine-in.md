# 01 — QR Dine-in Ordering

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [FR-QR](../04-requirements/functional/FR-QR.md), [FR-DIN](../04-requirements/functional/FR-DIN.md), [state-machines](../06-domain-model/state-machines.md#dining-session), [security-architecture](../07-architecture/security-architecture.md), [ADR-012](../11-adr/ADR-012-authentication-devices-pin.md)

## Purpose
Guests order from their own phones by scanning the table QR code, with no app install. Orders land in the table's **dining session** alongside waiter and POS orders. The kitchen, billing and payment flows are exactly the ones every other channel uses.

## Actors
GUEST_CUSTOMER (one or more per table) · WAITER (approves orders, serves, handles requests) · KITCHEN_STAFF/BARTENDER · CASHIER · SYSTEM.

## Preconditions
- The branch has QR mode `order-enabled` (or `pay-enabled` in R2) (FR-QR-003, FR-CFG-004). The business day is OPEN.
- The table has an active QR code carrying a **signed table token** (FR-QR-001).
- A published catalog is available for channel QR and fulfillment DINE_IN (FR-CAT-009, 012).

## Trigger
A guest scans the table's QR code.

## Main flow

```mermaid
sequenceDiagram
  autonumber
  actor G as Guest (QR web)
  participant API
  participant ORD as Ordering
  participant PRC as Pricing
  participant OB as Outbox/Worker
  participant RT as Realtime
  actor W as Waiter app
  participant KIT as Kitchen
  participant KDS as KDS / Edge printer

  G->>API: GET /qr/{tableToken}
  API->>ORD: resolve table, branch, QR mode, session
  alt session OPEN or AUTO_OPEN (default)
    ORD-->>API: session + new SessionGuestToken (short TTL)
  else branch set to STAFF_OPENS and no session
    ORD-->>API: menu-only + "ask staff to seat you"
  end
  API-->>G: branded menu (EN/BN), guest token cookie
  G->>API: POST /orders (items, idempotencyKey, guestToken)
  API->>ORD: SubmitOrder(channel=QR, DINE_IN, sessionId)
  ORD->>PRC: calculate(items, branch, QR, DINE_IN)
  PRC-->>ORD: priced lines + tax snapshot
  ORD->>ORD: validate availability/modifiers, persist SUBMITTED + outbox
  ORD-->>API: order no., status SUBMITTED
  API-->>G: "Sent - waiting for confirmation"
  OB->>RT: ordering.order.submitted
  RT-->>W: approval request (table 05)
  opt not accepted in time (FR-QR-017)
    RT-->>W: re-alert at 2 min
    RT-->>API: supervisor and POS alert at 4 min
    RT-->>G: "confirming with staff" at 5 min
  end
  W->>API: AcceptOrder
  API->>ORD: ACCEPTED, auto-fire non-held items
  OB->>KIT: ordering.item.fired
  KIT->>KIT: create ticket per station (fire_key)
  KIT-->>KDS: ticket NEW (+KOT print job)
  RT-->>G: status ACCEPTED -> QUEUED
  KDS->>API: bump READY
  RT-->>W: food ready (table 05)
  W->>API: MarkServed
  RT-->>G: status SERVED
```

### Steps
1. The guest scans the QR code. The API verifies the table token's signature and that the token is still active (not regenerated or revoked).
2. The session is resolved:
   - If an OPEN session exists, a **SessionGuestToken** is issued, bound to this browser (cookie) with a short TTL renewed on activity (FR-QR-005).
   - If no session exists, under the default **AUTO_OPEN** policy (`dining.qr_auto_open_session=true`) the guest's first scan opens a session and the section's waiter is notified **[Confirmed Q-213]**. If the branch has switched to STAFF_OPENS, the menu is shown in browse-only mode with a "please ask staff to seat you" prompt (FR-QR-004). No session PIN is asked by default.
3. The guest browses the menu (EN/BN toggle, allergens, dietary tags, images) and builds a cart with modifiers and notes (FR-QR-002, 007; FR-CAT-008).
4. The guest submits. The order carries a client-generated order ID and an **idempotency key** (FR-ORD-002).
5. The server revalidates the order. It checks availability, sold-out status, modifier min/max, and channel/fulfillment rules, then recomputes price and tax (FR-ORD-003, FR-PRC-012). Any difference from the client preview is returned for the guest to confirm (FR-PRC-014).
6. The order is stored as SUBMITTED in the session, with each item attributed to `source_channel=QR` and the guest token (FR-ORD-021).
7. Acceptance runs per configuration (FR-ORD-005, FR-QR-008):
   - **The first round of every session always needs staff approval**, whatever the branch setting (BR-QR-005). This confirms the guest is physically at the table.
   - **Staff approval** (pilot default for later rounds): the waiter receives a realtime approval request and accepts or rejects (FR-WTR-006). If nobody accepts in time, the round escalates: re-alert the waiter at 2 min, alert supervisor/manager devices and the POS at 4 min, and show the guest "We're confirming your order with staff" at 5 min (FR-QR-017) **[Confirmed Q-403]**.
   - **Auto-accept** (if the branch enables it, from the second round on): the order moves straight to ACCEPTED.
8. On ACCEPTED, items that are not held fire to their stations. Kitchen creates **one ticket per station per fire**, and KOTs print through the edge agent if configured (FR-KIT-001, 006).
9. The guest sees live status: SUBMITTED → ACCEPTED → QUEUED → PREPARING → READY → SERVED (FR-QR-009).
10. More rounds: any guest at the table can submit again. Each submission is a new order in the same session, and all guests see every round (FR-QR-006, FR-ORD-006).
11. Service requests (call waiter, water, cutlery) are routed to the assigned waiter (FR-QR-010, FR-DIN-008).
12. The guest taps "Request bill". The session moves to BILL_REQUESTED, the table shows bill requested and the waiter is notified (FR-QR-011, FR-BIL-010). Billing then continues as in [06 — split bill & payment](06-split-bill-and-payment.md).
13. **R2, pay-enabled:** the guest pays their check online through the gateway (FR-QR-012). See workflow 06, online payment branch.
14. When all checks are PAID, the session is SETTLED, then CLOSED. Closing **revokes all guest tokens**, so the QR code reverts to "menu / ask staff" for the next party.

## Alternative flows

| ID | Condition | Behavior |
|---|---|---|
| A1 | QR mode = menu-only | Browse only. Cart and order buttons are hidden. Service requests remain available if enabled. |
| A2 | Waiter rejects the order (e.g. item unavailable, suspicious) | Order REJECTED with reason; the guest sees the reason and can edit and resubmit |
| A3 | Item went sold-out between cart and submit | Submission returns `ITEM_UNAVAILABLE` with the affected lines; the guest removes or replaces them ([workflow 11](11-catalog-publish-and-sold-out.md)) |
| A4 | Price changed since the menu loaded | Server returns repriced totals; the guest must confirm before acceptance (FR-PRC-014) |
| A5 | Waiter adds items to the same table | Waiter order joins the same session; guests see it in the round list ([workflow 12](12-table-05-cross-channel-scenario.md)) |
| A6 | Guest wants a separate bill | Waiter or cashier splits the checks (workflow 06); in R2 a guest can pay "my items" from the QR page |
| A7 | Party moves to another table | Waiter transfers the session; the old QR code no longer resolves to the session and guest tokens are re-issued on the new table's scan (FR-DIN-004) |

## Failure points & recovery

| Point | Failure | Recovery |
|---|---|---|
| Submit | Guest double-taps or network retry | Same idempotency key returns the original order; no duplicate (FR-ORD-002) |
| Submit | Remote ordering from an old QR photo | No valid SessionGuestToken (session closed or token expired) → ordering refused; menu-only (FR-QR-005) |
| Submit | Abuse / flooding | Rate limit per token, table and IP; waiter approval mode as a further safeguard (FR-QR-014) |
| Approval | Waiter offline / no one approves | Escalation per FR-QR-017: waiter re-alert at 2 min, supervisor/manager devices and POS at 4 min, guest message at 5 min (configurable) [Confirmed Q-255] |
| Kitchen | KDS or printer down | Edge agent retries the print; the ticket stays visible on other KDS/expo; alert to the manager (FR-SYN-005) |
| Branch internet down | QR requires the cloud | QR page shows "ordering temporarily unavailable, please call staff"; waiters continue offline ([workflow 09](09-offline-and-resync.md)) |

## Postconditions
- Every QR order belongs to the table's dining session and keeps its source attribution.
- Kitchen tickets exist per station per fire with no duplicates.
- After session close, guest tokens are revoked and the table is CLEANING.

## Requirements covered
FR-QR-001…FR-QR-017, FR-DIN-002, FR-DIN-003, FR-DIN-008, FR-ORD-001…FR-ORD-006, FR-ORD-021, FR-KIT-001, FR-KIT-006, FR-BIL-010, FR-PRC-012, FR-PRC-014, FR-WTR-006, NFR-PERF-001, NFR-SEC-006.

## Open points
- [Confirmed Q-255] Escalation timings and targets are decided (→ Q-403, FR-QR-017).
- [Confirmed Q-213] AUTO_OPEN with first-round staff acceptance; no session PIN by default.
- [Open Q-256] Should QR guests see the items other guests ordered (shared table view) or only the totals? Proposed: show all rounds, with item names but no guest identity.
