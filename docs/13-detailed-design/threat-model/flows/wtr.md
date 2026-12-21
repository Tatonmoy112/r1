# Threat model — Waiter service (WTR)

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [threat model](../README.md), [abuse cases](../abuse-cases.md), [security-architecture](../../../07-architecture/security-architecture.md), [FR-WTR](../../../04-requirements/functional/FR-WTR.md), [FR-DIN](../../../04-requirements/functional/FR-DIN.md), [TC-WTR](../../test-cases/TC-WTR.md), [TC-SEC](../../test-cases/TC-SEC.md)

**FRs in scope:** FR-WTR-001, FR-WTR-002, FR-WTR-003, FR-WTR-004, FR-WTR-005, FR-WTR-006, FR-WTR-007, FR-WTR-008, FR-WTR-009, FR-WTR-010, FR-WTR-011, FR-WTR-012, FR-DIN-001, FR-DIN-002, FR-DIN-003, FR-DIN-004, FR-DIN-005, FR-DIN-006, FR-DIN-007, FR-DIN-008, FR-DIN-009, FR-ORD-007, FR-ORD-008, FR-ORD-012, FR-ORD-013, FR-ORD-019, FR-ORD-022, FR-NTF-001, FR-CAT-016

Waiters work on paired phones or tablets (PWA) with a short PIN session on top of the device token. They open and move dining sessions, take and fire rounds, approve QR rounds, receive alerts and hand bills to the cashier. Commands go to the cloud, or to the edge agent when the internet is down.

## Data flow

```mermaid
flowchart LR
  subgraph LAN["Branch LAN: semi-trusted"]
    W["Waiter PWA on paired device"]
    AG["Edge agent"]
    KDS["KDS and printers"]
  end
  subgraph CLOUD["Cloud VPC: trusted"]
    API["API staff realm"]
    RT["Realtime gateway"]
    DB[("PostgreSQL with RLS")]
  end
  W -->|"PIN session on device token"| API
  W -->|"LAN fallback: WSS with device token"| AG
  AG -->|"tickets, alerts"| KDS
  AG -->|"replay on reconnect"| API
  API --> DB
  RT -->|"alerts: ready, service request, QR approval"| W
```

## Assets and entry points

- **Assets:** dining sessions and table state; order rounds and fired items; waiter attribution on items; alerts; device token and staff PIN session.
- **Entry points:** `iam_startDeviceUserSession`, `ord_getFloor`, `ord_submitOrder`, `ord_acceptOrder`, `ord_rejectOrder`, `ord_transferSession`, `ord_voidItem`, `ord_applyItemDiscount`, `bil_generateCheck`, `bil_splitCheck`, `iam_createApproval`, the staff realtime channel, the edge-agent LAN API.

## Threats

| THR | STRIDE | Threat | Entry point / asset | L | I | Risk | Controls | Residual | Verified by |
|---|---|---|---|---|---|---|---|---|---|
| THR-WTR-01 | S | A waiter signs in with a colleague's observed or shared PIN, so voids and sales are attributed to the wrong person | `iam_startDeviceUserSession` · `iam.staff_session` | M | M | Medium | PIN valid only on active devices of an assigned branch (BR-IAM-003); lockout after five failures (BR-IAM-004, `iam.device_pin.locked_out`); auto-lock (FR-IAM-008) | Medium: shared PINs are a people problem; tracked as R-154 | TC-IAM-002-02, TC-IAM-002-06, TC-POS-015-03 |
| THR-WTR-02 | T | A fired item is edited in place to hide a change from the kitchen or the bill | `ord_submitOrder` · fired items | M | M | Medium | Items in FIRED or later are never edited in place (BR-ORD-014); every post-fire change alerts the KDS (BR-KIT-007); append-only `ord.order_event` (BR-ORD-022) | Low | TC-ORD-008-02, TC-KIT-005-04 |
| THR-WTR-03 | T | A stale write from one device silently overwrites another waiter's change | `ord_transferSession` · session version | M | L | Low | Modifying commands carry `expectedVersion` (BR-ORD-027, FR-ORD-019) | Low | TC-ORD-019-01, TC-DIN-004-03 |
| THR-WTR-04 | T | Items are moved onto a paid check or into another branch's session | `ord_transferSession` · checks | L | M | Low | Items on checks with captured payments cannot move (BR-ORD-020); orders stay in one branch (BR-ORD-002) | Low | TC-WTR-008-03, TC-ORD-013-02 |
| THR-WTR-05 | R | A waiter denies accepting or rejecting a QR round, or moving a session | `ord_acceptOrder` · `ord_getOrderTimeline` | M | L | Low | Actor, device and shift on every command (BR-POS-001); order timeline (FR-ORD-015); audit (FR-AUD-001) | Low | TC-ORD-015-01, TC-ORD-004-05 |
| THR-WTR-06 | I | A waiter device shows another branch's floor, orders or alerts | `ord_getFloor` · realtime rooms | L | M | Low | Device bound to one branch (BR-ORG-009); notifications scoped to branch and permissions (BR-NTF-001); RLS (NFR-SEC-001) | Low | TC-DIN-001-04, TC-IAM-005-03 |
| THR-WTR-07 | I | An unattended unlocked phone lets anyone read tables or act as the waiter | waiter PWA | M | M | Medium | Idle auto-lock `device.auto_lock_minutes` (FR-IAM-008); PIN needed to resume | Low | TC-IAM-002-06, TC-POS-015-02 |
| THR-WTR-08 | D | Waiters lose alerts and kitchen flow when the cloud is unreachable | realtime gateway · edge agent | M | M | Medium | LAN delivery of alerts and tickets through the edge agent (FR-NTF-001, FR-WTR-011, ADR-007); offline target NFR-OFF-001 | Low | TC-NTF-001-04, TC-WTR-011-01 |
| THR-WTR-09 | E | A waiter applies a discount or captures a payment beyond the role | `ord_applyItemDiscount` · `pay_recordPayment` | M | M | Medium | Permission `payments.payment.capture` checked server-side; above-limit discounts need an approval token (FR-IAM-006, BR-IAM-009, `iam_createApproval`) | Low | TC-WTR-003-03, TC-WTR-010-01 |
| THR-WTR-10 | E | After a table move, guests holding the old table's code keep ordering into the moved session | `ord_transferSession` · guest tokens | M | M | Medium | Old table's guest tokens are revoked on transfer (BR-DIN-010, `dining.guest_token.revoked`) | Low | TC-WTR-008-02 |
