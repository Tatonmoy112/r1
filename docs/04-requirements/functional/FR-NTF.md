# FR-NTF — Notifications

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-INT](FR-INT.md) · [realtime](../../07-architecture/realtime.md) · [FR-CUS](FR-CUS.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | Notifications |
| Owns | NotificationTemplate (per tenant, language, channel), NotificationMessage, DeliveryAttempt, staff notification inbox |
| Channels | In-app realtime to staff devices (R1), SMS (R2), email (R2), web push (R3) |
| Depends on | Realtime gateway ([realtime](../../07-architecture/realtime.md)), Integrations (SMS provider FR-INT-007, email provider), Customers (consent FR-CUS-008) |
| Out of scope | Marketing campaign logic (FR-CUS-007 uses this context only to deliver) |

## 2. Requirements

### FR-NTF-001 — Real-time in-app notifications to staff devices
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER, I want alerts for ready food, service requests and QR orders, so that I respond quickly.
- **Details:**
  - Producers publish notification intents (type, target: user / role-in-branch / device / station, payload ref, priority).
  - Delivery goes over the realtime channel. Over the edge-agent LAN while offline, for the types the edge agent can produce (ready, service request from staff devices).
  - Notifications are persisted in an inbox with acknowledge state. Unacknowledged high-priority notifications escalate (e.g. FR-KIT-012).
- **Acceptance criteria:**
  - AC-1: A targeted user receives the notification on all their active devices within NFR-PERF-003 timing.
  - AC-2: Acknowledging on one device marks it acknowledged on the others.
  - AC-3: A device reconnecting after a disconnect receives the missed unacknowledged notifications (resync by version).
- **Business rules:** BR-NTF-001
- **Depends on:** NFR-PERF-003, FR-SYN-004

### FR-NTF-002 — SMS to customers (OTP, order ready, digital receipt) via local SMS gateway
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want SMS for my login code and order status, so that I stay informed without an app.
- **Details:** SMS goes through the SMS adapter (FR-INT-007), with Bangla (Unicode) and English templates. The cost per segment matters: Unicode SMS has fewer characters per segment **[Verify provider pricing]**. OTP: 6 digits, 5-minute expiry, rate limits per phone and IP.
- **Acceptance criteria:**
  - AC-1: The OTP SMS is sent within 10 s at P95 **[Proposed]** of the request.
  - AC-2: A marketing-type SMS is never sent without consent (BR-CUS-002). Transactional SMS are allowed.
  - AC-3: A failed SMS is retried per FR-NTF-006 and visible in the delivery log.
- **Depends on:** FR-INT-007, FR-CUS-008

### FR-NTF-003 — Email notifications (admin, reports)
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want email for account events and report deliveries, so that I don't miss important information.
- **Acceptance criteria:**
  - AC-1: Transactional email goes through a provider adapter with SPF/DKIM-aligned sending domains **[Proposed]**.

### FR-NTF-004 — Notification templates per tenant in EN/BN
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As a MARKETING_MANAGER, I want to customize message wording in Bangla and English, so that it matches the brand.
- **Acceptance criteria:**
  - AC-1: The templates have variables with validation. A preview shows the SMS segment count.
  - AC-2: Platform default templates are used when there is no tenant override (FR-CFG-001).

### FR-NTF-005 — Web push notifications
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want browser push for order updates, so that I don't need SMS.
- **Acceptance criteria:**
  - AC-1 (key): Given a customer who granted browser push permission, when their order status changes, then a push notification is delivered within the guest-facing latency target, and revoked permission stops further pushes. Full criteria detailed when planned (R3).

### FR-NTF-006 — Delivery status tracking and retries
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As PLATFORM_SUPPORT, I want to see whether messages were delivered, so that I can troubleshoot complaints.
- **Acceptance criteria:**
  - AC-1: The states QUEUED → SENT → DELIVERED / FAILED come from provider receipts where available.
  - AC-2: Exponential backoff retries, with a maximum number of attempts.
  - AC-3: An OTP is not retried after expiry.
- **Business rules:** BR-NTF-002

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-NTF-001 | Staff notifications are scoped to the tenant/branch and the recipient's permissions; no cross-branch leakage | [Proposed] | FR-NTF-001 |
| BR-NTF-002 | Message sending is idempotent per (message type, business entity, recipient) to avoid duplicate SMS | [Proposed] | FR-NTF-002, 006 |

## 4. Data touched
NotificationTemplate, NotificationMessage (type, recipient, channel, payload ref, status), DeliveryAttempt, InboxEntry (ack state).

## 5. Permissions introduced
`notifications.template.manage` (ORG_ADMIN, MARKETING_MANAGER), `notifications.log.view` (ORG_ADMIN, PLATFORM_SUPPORT with support access).

## 6. Open questions
- **Q-222:** Which SMS provider(s) will be used (sender ID/masking approval, Unicode pricing), and who pays for SMS: the platform (bundled) or the tenant (pass-through)?
