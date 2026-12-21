# FR-KSK — Self-Service Kiosk (Channel)

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-ORD](FR-ORD.md) · [FR-PAY](FR-PAY.md) · [FR-TKW](FR-TKW.md) · [04-kiosk-order](../../05-workflows/04-kiosk-order.md) · [app-and-screen-inventory](../../09-ui-ux/app-and-screen-inventory.md)

## 1. Scope

| Item | Description |
|---|---|
| Nature | **Channel interface** (`channel = KIOSK`, fulfillment DINE_IN or TAKEAWAY), delivered by `apps/kiosk` as a locked-down, registered device (role mode KIOSK). Business logic lives in ORD/PRC/PAY/KIT. |
| Owns | Kiosk UI session (ephemeral cart), attract content, kiosk device behavior |
| Key policy | **Prepaid before kitchen release** (FR-PAY-013; fire on payment is the kiosk default, [Confirmed Q-107]). **Requires cloud connectivity**: offline shows an out-of-service screen. [Proposed] |
| Release | R2 (all items) |
| Out of scope | Cash acceptance machines; facial recognition or loyalty login (later) |

## 2. Requirements

### FR-KSK-001 — Attract/welcome screen with promotions and language choice
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER, I want an inviting start screen in my language, so that I know I can order here.
- **Acceptance criteria:**
  - AC-1: The attract loop shows configured promo media.
  - AC-2: A touch starts the session.
  - AC-3: The EN/BN choice persists for that session only.
- **Depends on:** FR-CFG-011, NFR-L10N-001

### FR-KSK-002 — Choose dine-in or takeaway
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER, I want to say whether I eat here or take away, so that the order is packed and priced correctly.
- **Acceptance criteria:**
  - AC-1: The choice sets the fulfillment type, which drives the price list, packaging charge and item availability (FR-CAT-009).
  - AC-2: Changing it mid-cart revalidates the cart and lists any removed items.
- **Depends on:** FR-PRC-001, FR-PRC-006

### FR-KSK-003 — Large-touch menu, customization, upsell prompts
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER, I want big pictures and simple customization, so that ordering is easy without help.
- **Acceptance criteria:**
  - AC-1: Touch targets are ≥ 48 px (touch density, ADR-014).
  - AC-2: Modifier rules are enforced.
  - AC-3: Configured upsells (FR-CAT-018) appear at most once per item and once at the cart.
- **Depends on:** FR-CAT-005, FR-CAT-018

### FR-KSK-004 — Cart review with price breakdown
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER, I want to review and edit my order with clear prices, so that I pay what I expect.
- **Acceptance criteria:**
  - AC-1: The breakdown shows subtotal, discounts, charges and VAT from the calculator.
  - AC-2: The server reprices before payment; any difference is shown for confirmation (FR-PRC-014).
- **Depends on:** FR-PRC-012

### FR-KSK-005 — Payment: gateway QR/MFS, card terminal (when integrated), or pay at counter
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER, I want to pay at the kiosk with bKash or a card, or choose to pay at the counter, so that I can use my preferred method.
- **Details:**
  - The order is created as SUBMITTED, not fired.
  - Gateway payment: a QR code or deep link is displayed for the customer's phone (FR-PAY-006). The kiosk shows "waiting for payment" with a timeout.
  - Integrated card: R3, FR-PAY-016.
  - Pay at counter (if enabled): the order waits for payment at the POS ("Awaiting payment" list, FR-POS-016), which then releases it.
- **Acceptance criteria:**
  - AC-1: The kitchen receives the order only after payment is CAPTURED (FR-PAY-013).
  - AC-2: Payment timeout → the order is CANCELLED. A late capture is auto-refunded (FR-PAY-009).
  - AC-3: A pay-at-counter order shows its token and instructions, and appears on the POS "awaiting payment" list.
- **Business rules:** BR-KSK-001
- **Depends on:** FR-PAY-006, FR-PAY-013

### FR-KSK-006 — Order token; optional table-tent number
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER, I want a token number, or to enter my table-tent number, so that I get my food.
- **Acceptance criteria:**
  - AC-1: The token is shown large and printed (FR-TKW-002).
  - AC-2: If table service is enabled, the guest can enter a table-tent number that appears on the KDS.
- **Depends on:** FR-TKW-002

### FR-KSK-007 — Receipt printing
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER, I want a printed receipt with my token, so that I have proof of purchase.
- **Acceptance criteria:**
  - AC-1: The receipt or invoice prints after capture.
  - AC-2: If the printer fails, the token is shown on screen with an "ask staff for a receipt" message, and the reprint is available from POS (FR-BIL-009).
- **Depends on:** FR-INT-001, FR-BIL-005

### FR-KSK-008 — Idle timeout and full reset; abandoned carts discarded
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As the next GUEST_CUSTOMER, I want a fresh kiosk with no previous customer's data, so that my order is private and correct.
- **Acceptance criteria:**
  - AC-1: No interaction for 60 s **[Proposed]** → "Are you still there?" for 15 s → reset.
  - AC-2: The reset clears the cart, language and any personal data, and cancels an unpaid intent.
- **Business rules:** BR-KSK-002

### FR-KSK-009 — Kiosk lockdown and remote device management
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want kiosks locked to the ordering app and manageable remotely, so that customers cannot misuse them.
- **Acceptance criteria:**
  - AC-1: The device runs in OS kiosk mode (Android or Windows assigned access **[Verify]**) and exiting requires a staff PIN.
  - AC-2: Heartbeat, configuration push, remote restart or disable come from admin (FR-ORG-009).
- **Depends on:** FR-ORG-007, FR-ORG-009

### FR-KSK-010 — Failure handling: printer/payment errors; offline → out-of-service screen
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER, I want clear messages when something fails, so that I never pay without getting my order.
- **Acceptance criteria:**
  - AC-1: Loss of cloud connectivity blocks new sessions and shows "Please order at the counter". A session with payment in progress shows its status and token for staff follow-up.
  - AC-2: Paper low or out → an alert goes to staff and the kiosk continues with the on-screen token.
  - AC-3: Every failure is logged with the device ID.
- **Business rules:** BR-KSK-001
- **Depends on:** FR-NTF-001, NFR-OBS-002

### FR-KSK-011 — Accessibility mode (lower reach layout, larger text)
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As a guest using a wheelchair, or with low vision, I want an accessibility mode, so that I can reach and read the controls.
- **Acceptance criteria:**
  - AC-1: The toggle moves the interactive area to the lower half and increases the text size. Meets NFR-A11Y-001 where applicable.

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-KSK-001 | No kitchen release without captured payment, unless "pay at counter" is enabled, in which case release happens on POS payment | [Proposed] | FR-KSK-005, 010 |
| BR-KSK-002 | The kiosk never retains customer data after reset | [Proposed] | FR-KSK-008 |

## 4. Data touched
Uses Order, PaymentIntent and Check via APIs. Kiosk device config (attract media, timeouts, payment options).

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `kiosk.device.manage` | BRANCH_MANAGER, ORG_ADMIN |
| `kiosk.device.exit_lockdown` | SUPERVISOR, BRANCH_MANAGER (staff PIN) |
| Customer actions | DEVICE (KIOSK mode) acting for GUEST_CUSTOMER |

## 6. Open questions
- **Q-214:** Which kiosk hardware or OS (Android vs Windows) will clients use, and will card terminals be integrated? (Affects lockdown and payment design.)
