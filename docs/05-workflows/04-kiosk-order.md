# 04 — Kiosk Order (R2)

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [FR-KSK](../04-requirements/functional/FR-KSK.md), [FR-PAY](../04-requirements/functional/FR-PAY.md), [integrations-and-hardware](../07-architecture/integrations-and-hardware.md)

## Purpose
Customers order and pay at a self-service touchscreen without a cashier. The kiosk has its own UX, but it uses the same Ordering, Pricing, Kitchen and Payments services. **Kitchen release only happens after payment**, or after counter payment when that option is chosen.

## Actors
Customer · SYSTEM · CASHIER (counter payment, exceptions) · KITCHEN_STAFF.

## Preconditions
- The kiosk device is registered, ACTIVE, in KIOSK role mode, and locked down (FR-KSK-009).
- The branch is online. The kiosk requires the cloud (D3 **[Confirmed]**).
- The kiosk channel is enabled and the published catalog is cached on the device.

## Main flow — prepaid via gateway QR/MFS

```mermaid
sequenceDiagram
  autonumber
  actor CU as Customer
  participant K as Kiosk app
  participant API
  participant ORD as Ordering
  participant PRC as Pricing
  participant PAY as Payments
  participant GW as Gateway
  participant KIT as Kitchen

  CU->>K: touch to start, language, Dine-in/Takeaway
  CU->>K: build cart (upsell prompts)
  K->>API: SubmitOrder(KIOSK, prepay=true, idemKey)
  API->>ORD: validate + price
  ORD->>PRC: calculate
  ORD-->>K: SUBMITTED (awaiting payment), total
  K->>API: CreatePaymentIntent(check)
  API->>PAY: INITIATED->PENDING
  PAY->>GW: create session
  GW-->>K: payment QR / redirect
  CU->>GW: pays in bKash/card app
  GW-->>PAY: callback (signed)
  PAY->>PAY: verify, dedupe, CAPTURED, check PAID
  PAY-->>ORD: billing.check.paid
  ORD->>ORD: ACCEPTED, fire items
  ORD->>KIT: item.fired
  K-->>CU: token K-112, receipt printed
  K->>K: reset to attract screen
```

### Steps
1. Attract screen shows promotions and a language choice (FR-KSK-001). Touching it starts a session.
2. The customer chooses DINE_IN or TAKEAWAY (FR-KSK-002). DINE_IN can ask for a table-tent number (FR-KSK-006).
3. Large-touch menu, customization and upsell prompts (FR-KSK-003, FR-CAT-018).
4. Cart review with the full price breakdown (FR-KSK-004).
5. The order is submitted with `prepay=true`. It stays SUBMITTED until payment, with no kitchen release (FR-PAY-013).
6. Payment options (FR-KSK-005):
   - **Gateway QR/MFS:** the gateway's signed callback moves the payment to CAPTURED.
   - **Integrated card terminal** (R3, FR-PAY-016).
   - **Pay at counter:** see A1.
7. On check PAID the order auto-accepts, items fire, and the invoice is issued (FR-BIL-005).
8. The token is shown and the receipt printed (FR-KSK-006, 007). The kiosk resets to the attract screen.
9. Fulfillment follows the takeaway/dine-in paths: the ready display shows the token (FR-KIT-013), then collection (FR-TKW-006).

## Alternative flows

| ID | Condition | Behavior |
|---|---|---|
| A1 | Pay at counter selected | Order stays SUBMITTED with token "PAY AT COUNTER"; the cashier recalls it by token, takes payment and then the order is released to the kitchen. Unpaid orders expire after N minutes [Open Q-259] |
| A2 | Customer idle | Warning, then a full reset after the timeout; the unpaid DRAFT/SUBMITTED order is cancelled with reason `abandoned` (FR-KSK-008) |
| A3 | Item sold out during browse | Item greyed out in real time; at submit, server revalidation removes it with a message |
| A4 | Accessibility mode | Lower-reach layout and larger text toggle (FR-KSK-011) |

## Failure points & recovery

| Point | Failure | Recovery |
|---|---|---|
| Payment | Callback delayed; customer walks away | Payment PENDING; the reconciliation job resolves it (FR-PAY-009). If CAPTURED later, the order is released and staff alerted to call the token, or it is refunded per policy [Open Q-259] |
| Payment | Paid but order creation failed | Not possible by design: the order exists (SUBMITTED) **before** the payment intent; the payment links to the existing check |
| Payment | Duplicate callbacks | WebhookInbox dedupes on provider event ID → one capture (FR-PAY-008) |
| Payment | Declined | Payment FAILED; the customer can retry another method or choose counter payment |
| Printer | Out of paper after payment | Token shown on screen with "take a photo"; digital receipt by SMS in R2 (FR-BIL-007); device alert (FR-KSK-010) |
| Network | Kiosk loses internet | Kiosk switches to an "out of service" screen; any in-flight paid order is resolved by reconciliation (FR-KSK-010) |

## Postconditions
Paid kiosk orders are ACCEPTED and fired, with the invoice issued. Unpaid ones are cancelled with a reason. The kiosk session is fully reset, with no customer data left on the screen.

## Requirements covered
FR-KSK-001…FR-KSK-011, FR-PAY-006, FR-PAY-008, FR-PAY-009, FR-PAY-013, FR-BIL-005, FR-KIT-013, FR-TKW-006.

## Open points
- [Open Q-259] Expiry time for counter-pay kiosk orders, and the policy for late-captured payments (release vs auto-refund).
