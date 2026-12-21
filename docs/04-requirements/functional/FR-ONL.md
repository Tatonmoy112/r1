# FR-ONL — Online Storefront (Channel)

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-ORD](FR-ORD.md) · [FR-PAY](FR-PAY.md) · [FR-DLV](FR-DLV.md) · [FR-TKW](FR-TKW.md) · [05-online-pickup-and-delivery](../../05-workflows/05-online-pickup-and-delivery.md)

## 1. Scope

| Item | Description |
|---|---|
| Nature | **Channel interface** (`channel = ONLINE`; fulfillment SCHEDULED_PICKUP, TAKEAWAY (ASAP pickup) or DELIVERY) delivered by `apps/storefront` (SSR, multi-tenant by host). Business rules come from ORD, PRC, PAY, DLV, TKW and CUS. |
| Owns | Storefront presentation, customer cart session, checkout flow |
| Release | R2 |
| Out of scope | Native mobile apps; marketplace listing of multiple tenants |

## 2. Requirements

### FR-ONL-001 — Branded storefront per brand (subdomain; custom domain)
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want my own branded ordering website, so that customers order directly from me without aggregator commissions.
- **Acceptance criteria:**
  - AC-1: The `<brand>.<platform-domain>` subdomain works on activation.
  - AC-2: A custom domain is supported with automated TLS after DNS verification (FR-CFG-012).
  - AC-3: The brand theme and logo are applied (FR-CFG-011).
- **Depends on:** FR-CFG-011, FR-CFG-012

### FR-ONL-002 — Branch selection manually or by location/service area
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want the nearest branch that delivers to me chosen for me, so that I order from the right kitchen.
- **Acceptance criteria:**
  - AC-1: For delivery, the branch is chosen by zone coverage (FR-DLV-001). For pickup, it is chosen from a list or map.
  - AC-2: Changing the branch revalidates the cart.
- **Depends on:** FR-DLV-001

### FR-ONL-003 — Store hours, holidays, temporary closure; pre-orders while closed
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want to know when the store is open and to pre-order for later, so that I am not disappointed.
- **Acceptance criteria:**
  - AC-1: When closed (hours, holiday, FR-ORG-003 temporary closure), ASAP ordering is disabled. Scheduled slots in open periods are offered if pre-orders are enabled.
  - AC-2: A closure while a cart is in progress blocks checkout with a message.
- **Depends on:** FR-ORG-002, FR-ORG-003, FR-ORD-018

### FR-ONL-004 — Menu with online-specific availability and pricing
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want online prices and availability to differ from dine-in where needed, so that I cover packaging and platform costs.
- **Acceptance criteria:**
  - AC-1: The price list resolution for ONLINE + fulfillment applies (FR-PRC-001).
  - AC-2: Items unavailable for ONLINE are hidden.
- **Depends on:** FR-PRC-001, FR-CAT-009

### FR-ONL-005 — Customer account by phone OTP; guest checkout
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want to log in with my phone number, so that I don't need a password.
- **Acceptance criteria:**
  - AC-1: OTP via SMS (FR-IAM-010, FR-NTF-002), with rate limits and expiry.
  - AC-2: Guest checkout requires only a name and phone (OTP verification for COD is configurable **[Proposed]**).
- **Depends on:** FR-IAM-010, FR-NTF-002

### FR-ONL-006 — Address book and delivery-area validation
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want saved addresses that the restaurant validates, so that checkout is quick.
- **Acceptance criteria:**
  - AC-1: Addresses are stored with a geo pin and landmark note. Validation is per FR-DLV-001.
- **Depends on:** FR-DLV-001, FR-CUS-001

### FR-ONL-007 — Pickup ASAP or scheduled slot with capacity limits
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want to choose a pickup time, so that my food is ready when I arrive.
- **Acceptance criteria:**
  - AC-1: Slots (e.g. 15 min) have a maximum number of orders and/or items per slot per branch. Full slots are disabled.
  - AC-2: Slot capacity is reserved atomically at submission (no overbooking under concurrency).
- **Business rules:** BR-ONL-001
- **Depends on:** FR-ORD-018, FR-TKW-003

### FR-ONL-008 — Delivery fee, minimum order and zones
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want to see the delivery fee and minimum order before paying, so that I can decide.
- **Acceptance criteria:**
  - AC-1: The fee and minimum come from FR-PRC-007 and FR-DLV-001 and are shown before payment.
- **Depends on:** FR-PRC-007, FR-DLV-001

### FR-ONL-009 — Coupons at checkout
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want to apply a coupon code, so that I get the promised discount.
- **Acceptance criteria:**
  - AC-1: Validation per FR-PRC-010 (validity, usage limits, minimum order).
  - AC-2: Invalid codes show the reason.
- **Depends on:** FR-PRC-010

### FR-ONL-010 — Payment via gateway (SSLCommerz/bKash/Nagad) or cash on delivery/pickup
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want to pay with bKash, Nagad, a card, or cash on delivery, so that I can use my usual method.
- **Acceptance criteria:**
  - AC-1: Online payment follows FR-PAY-006. The order is fired only after capture (FR-PAY-013; fire on payment is the online default, [Confirmed Q-107]) unless COD. Pay-at-pickup orders appear on the POS "Awaiting payment" list (FR-POS-016).
  - AC-2: COD availability is configurable per branch and order value.
- **Depends on:** FR-PAY-006, FR-PAY-013

### FR-ONL-011 — Order tracking and SMS notifications
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want to track my order and get SMS updates, so that I know when it is ready or arriving.
- **Acceptance criteria:**
  - AC-1: The tracking page shows the statuses Received → Accepted → Preparing → Ready / Out for delivery → Delivered/Collected.
  - AC-2: SMS is sent on key transitions (configurable).
- **Depends on:** FR-ORD-022, FR-NTF-002

### FR-ONL-012 — Reorder a previous order
`Release: R2 · Priority: P2 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want to repeat a past order, so that ordering my favorites is quick.
- **Acceptance criteria:**
  - AC-1: Items are re-added with current prices and availability. Unavailable items are reported.

### FR-ONL-013 — Customer cancellation request before acceptance
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want to cancel if the restaurant hasn't accepted yet, so that I can fix mistakes.
- **Acceptance criteria:**
  - AC-1: Self-cancel is allowed while SUBMITTED. After ACCEPTED it becomes a request that staff decide on.
  - AC-2: Prepaid cancellations trigger a refund (FR-PAY-010).
- **Depends on:** FR-ORD-010, FR-PAY-010

### FR-ONL-014 — SEO-friendly, shareable menu pages
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As an OWNER, I want my menu to be findable on search engines and shareable, so that I attract customers.
- **Acceptance criteria:**
  - AC-1: Pages are server-rendered with metadata, structured data for the menu **[Proposed]**, and canonical URLs per brand domain.

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-ONL-001 | Pickup slot capacity is reserved atomically at order submission and released on cancellation or expiry | [Proposed] | FR-ONL-007 |
| BR-ONL-002 | Online orders are subject to branch acceptance (auto or manual) within a configured time; unaccepted orders auto-reject and refund | [Proposed] | FR-ONL-010, 013 |

## 4. Data touched
Customer profile and addresses (CUS), PickupSlotCapacity, Order, PaymentIntent, Coupon redemption.

## 5. Permissions introduced
`storefront.settings.manage` (ORG_ADMIN, MARKETING_MANAGER); `ordering.order.accept` (CASHIER, SUPERVISOR, BRANCH_MANAGER). Customer actions use REGISTERED_CUSTOMER / GUEST_CUSTOMER.

## 6. Open questions
- **Q-217:** Should guest COD orders require phone OTP verification to reduce fake orders?
