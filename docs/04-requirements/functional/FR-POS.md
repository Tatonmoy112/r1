# FR-POS — Cashier POS (Channel)

> Status: Baseline v1.2 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-ORD](FR-ORD.md) · [FR-BIL](FR-BIL.md) · [FR-PAY](FR-PAY.md) · [FR-CSH](FR-CSH.md) · [FR-SYN](FR-SYN.md) · [03-pos-dine-in-and-takeaway](../../05-workflows/03-pos-dine-in-and-takeaway.md) · [09-offline-and-resync](../../05-workflows/09-offline-and-resync.md)

## 1. Scope

| Item | Description |
|---|---|
| Nature | **Channel interface** (`channel = POS` or `PHONE`) delivered by `apps/ops` in POS role mode on a registered device. It is the most business-critical staff UI. **Speed, reliability and offline operation are the main goals.** |
| Owns | POS UI state, local held carts, shortcut configuration. All rules come from ORD, PRC, BIL, PAY, CSH, KIT and SYN. |
| Devices | Windows/Android touchscreen terminals or PCs with a browser. Peripherals go through the edge agent (FR-INT-001/002). |
| Out of scope | Retail-only workflows (weighing, serial numbers); integrated card terminals until R3 |

## 2. Requirements

### FR-POS-001 — Fast order entry: category grid, search, favorites, barcode
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to add items in as few taps as possible, so that queues move fast.
- **Details:** Category tabs and a product grid (image optional), type-ahead search (EN/BN names, SKU), a favorites page (in R1 a device-local list kept on each POS; a shared per-branch list is a later option, CR-005), and barcode input via keyboard-wedge scanners (FR-INT-003). A modifier dialog opens only when the product has required groups. Quantity uses a keypad or repeat taps.
- **Acceptance criteria:**
  - AC-1: A product without required modifiers is added in a single tap (NFR-USAB-001).
  - AC-2: The UI response to a tap is within NFR-PERF-004.
  - AC-3: Search returns matches for partial Bangla or English names.
- **Depends on:** FR-CAT-003, FR-CAT-005, NFR-PERF-004, NFR-USAB-001

### FR-POS-002 — Order types: dine-in (table), takeaway, phone; delivery in R2
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to choose the order type, so that pricing, kitchen and fulfillment are correct.
- **Acceptance criteria:**
  - AC-1: DINE_IN requires a table/session (FR-POS-004).
  - AC-2: TAKEAWAY gets a token (FR-TKW-002).
  - AC-3: PHONE sets `channel = PHONE` and requires a customer name or phone (FR-ORD-024).
  - AC-4: DELIVERY is hidden unless entitled and enabled (R2).
  - AC-5: POS TAKEAWAY and PHONE orders fire to the kitchen **on send** by default (`payment.timing.POS_TAKEAWAY = POSTPAY`); "fire on payment" can be configured per channel **[Confirmed Q-107]**.
- **Depends on:** FR-ORD-001, FR-ORD-024, FR-TKW-001, FR-CFG-008

### FR-POS-003 — Park/hold and recall orders
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to park an unfinished order and serve the next customer, so that one indecisive guest doesn't block the queue.
- **Details:** A parked order is persisted as DRAFT (server, or the local outbox when offline). Recall is possible on the same or another POS in the branch, according to permission.
- **Acceptance criteria:**
  - AC-1: Parked orders survive an app restart and power loss (persisted locally before acknowledgement).
  - AC-2: Parked DRAFTs older than the business day are listed at day close (FR-CSH-008).
- **Depends on:** FR-ORD-004, FR-SYN-001

### FR-POS-004 — Table selection from floor view
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to pick a table on the floor map, so that dine-in orders join the right session.
- **Acceptance criteria:**
  - AC-1: The floor view shows live table states (FR-DIN-001).
  - AC-2: Choosing an AVAILABLE table opens a session (guest count prompt). Choosing an OCCUPIED table adds a round to its session (FR-ORD-006).
- **Depends on:** FR-DIN-001, FR-DIN-002

### FR-POS-005 — Discounts within role limits or with manager override
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to apply approved discounts quickly, and ask a manager for larger ones, so that guests are served without abuse.
- **Acceptance criteria:**
  - AC-1: Discounts within the cashier's limit apply with a reason code.
  - AC-2: Above the limit, a manager PIN prompt appears (FR-IAM-006). The approver is recorded on the discount line and in the audit log.
  - AC-3: An offline discount above the offline limit is refused (FR-SYN-007).
- **Depends on:** FR-PRC-008, FR-IAM-006, FR-SYN-007

### FR-POS-006 — Checkout with split payments and change calculation
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want one checkout screen that handles split bills, mixed methods and change, so that payment is quick and accurate.
- **Acceptance criteria:**
  - AC-1: Checkout supports FR-BIL-002 split modes and FR-PAY-002/003/004/005/007.
  - Note **[Pending G-TAX — CR-003]**: an equal split is a split tender on one check; each portion gets a payment slip and the one invoice is issued when the check is fully paid (FR-BIL-002).
  - AC-2: The remaining balance is always visible. Completion prints the receipt/invoice and kicks the drawer for cash.
  - AC-3: A double tap on "Pay" does not create two payments (FR-PAY-008).
- **Depends on:** FR-BIL-002, FR-PAY-002, FR-PAY-004, FR-PAY-008

### FR-POS-007 — Print receipts/KOT and reprint
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to print and reprint receipts and kitchen tickets, so that customers and kitchen get paper when needed.
- **Acceptance criteria:**
  - AC-1: Printing goes through the edge agent.
  - AC-2: The printer status is shown.
  - AC-3: Reprints follow FR-BIL-009 and FR-KIT-006.
- **Depends on:** FR-INT-001, FR-BIL-009, FR-KIT-006

### FR-POS-008 — Attach customer by phone lookup
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to attach a customer by phone number, so that their history is kept and loyalty works later.
- **Acceptance criteria:**
  - AC-1: Enter a BD mobile number (validated format **[Verify]**), then attach the existing profile or create a minimal one with consent capture (FR-CUS-008).
- **Note (CR-005):** lookup and create are online-only in R1. Offline, the cashier types the name and phone, which are stored on the order and matched to a profile after sync.
- **Depends on:** FR-CUS-001, FR-CUS-008

### FR-POS-009 — Keyboard shortcuts and touch-optimized layout
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want shortcuts and large touch targets, so that I work fast with either a keyboard or touch.
- **Acceptance criteria:**
  - AC-1: There are documented shortcuts for search, pay, park, recall, new order, discount and print.
  - AC-2: Touch targets are ≥ 44 px (ADR-014).
- **Depends on:** NFR-USAB-001

### FR-POS-010 — Offline mode: orders, cash payments, KOT printing through the edge agent
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to keep selling during an internet outage, so that the restaurant doesn't stop.
- **Details:** A banner shows OFFLINE. Orders, cash, manual-card and MFS_MANUAL payments (Q-209) and KOTs are allowed. Gateway payments, online-only features and reports are disabled. Offline guardrails apply (FR-SYN-007). Offline order numbers come from the device's range (FR-SYN-006).
- **Acceptance criteria:**
  - AC-1: Given the internet is down and the LAN is up, then a dine-in order with a cash payment completes, the KOT prints, and the KDS receives the ticket.
  - AC-2: Given reconnect, then all offline orders and payments appear in the cloud with no duplicates (FR-SYN-008).
  - AC-3: The maximum offline duration is enforced with warnings (FR-SYN-007).
  - AC-4: Given the register is offline, when a check is paid, then the printed invoice is a **final** Mushak 6.3 numbered from this register's own series (`<branch>-<register>-<sequence>`, BR-BIL-012); no provisional receipt is printed **[Confirmed Q-116 · G-TAX]**.
- **Depends on:** FR-SYN-001…009, FR-BIL-005, NFR-OFF-001

### FR-POS-011 — Sold-out toggle from POS
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a SUPERVISOR, I want to mark an item sold out from the POS, so that no channel sells it.
- **Acceptance criteria:**
  - AC-1: The toggle requires `catalog.availability.toggle_sold_out` and propagates per FR-CAT-010.
- **Depends on:** FR-CAT-010

### FR-POS-012 — Shift and cash controls inside POS
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to open and close my shift and record paid-outs inside the POS, so that I don't need the admin site.
- **Acceptance criteria:**
  - AC-1: FR-CSH-002, 003, 004, 005 and 007 are available in the POS UI with permission checks.
- **Depends on:** FR-CSH-002, FR-CSH-005, FR-CSH-007

### FR-POS-013 — Refund/void flows with approvals
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want guided refund and void flows, so that corrections follow policy.
- **Acceptance criteria:**
  - AC-1: The flows implement FR-ORD-009, FR-ORD-010, FR-PAY-010 and FR-PAY-011, including the reason picker, override prompt and printed refund slip or credit note.
  - AC-2: **No refunds offline (CAND-16)** **[Confirmed Q-160]**. Given the POS is in LAN_ONLY or DEVICE_ONLY mode, when the cashier starts a refund, then the POS records a refund *request* queued for sync, opens no drawer, prints no credit note, and tells the cashier "Refund will be completed when back online". Voids of unpaid items stay available offline within the role limits.
- **Depends on:** FR-PAY-010, FR-PAY-011, FR-ORD-009, FR-SYN-007

### FR-POS-014 — Customer-facing second display
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER at the counter, I want to see my items and total, so that I can check them.
- **Acceptance criteria:**
  - AC-1: The second screen mirrors the cart and total and shows a payment QR when applicable. Detail when planned.

### FR-POS-015 — Staff PIN login/switch and auto-lock
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER sharing a terminal, I want to sign in with my PIN and have the screen lock when idle, so that actions are attributed to me.
- **Acceptance criteria:**
  - AC-1: The PIN switch takes ≤ 2 s.
  - AC-2: Auto-lock after a configurable idle time.
  - AC-3: Every action is attributed to the signed-in user (FR-IAM-002, FR-IAM-008).
- **Depends on:** FR-IAM-002, FR-IAM-008

### FR-POS-016 — "Awaiting payment" list for kiosk/online pay-at-counter orders
`Release: R2 · Priority: P1 · Status: [Confirmed CR-001]`
- **Story:** As a CASHIER, I want one list of kiosk and online orders waiting to be paid at the counter, so that I can find the guest's order by token and take payment quickly.
- **Details:** Lists kiosk orders where the guest chose "pay at counter" (FR-KSK-005) and online pay-at-pickup orders (FR-ONL) that are SUBMITTED and unpaid, newest first, with token, channel, amount, age and expiry countdown. Selecting one opens checkout (FR-POS-006). Paying releases the order to the kitchen (fire on payment is the default for kiosk and online, Q-107). Expired orders follow the kiosk/online expiry policy (Q-259).
- **Acceptance criteria:**
  - AC-1: Given kiosk order token K-042 chose "pay at counter", then it appears on the list within 2 s with its amount and age.
  - AC-2: Given the cashier searches "042", then K-042 is found and opens in checkout.
  - AC-3: Given K-042 is paid, then it leaves the list, is released to the kitchen, and the order-ready display shows its token as in preparation.
  - AC-4: Given an order passes its expiry, then it is marked expired on the list and can no longer be paid without recreating it (policy per Q-259).
- **Depends on:** FR-POS-006, FR-PAY-013, FR-KSK-005, FR-CFG-008

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-POS-001 | Every POS command carries the device ID, user ID, shift ID (if any) and an idempotency key | [Proposed] | all |
| BR-POS-002 | Data entered on the POS is persisted locally before the UI confirms success | [Proposed] | FR-POS-003, 010 |
| BR-POS-003 | Prices and totals displayed are previews; the server or edge-agent calculation is authoritative | [Proposed] | FR-POS-006 |

## 4. Data touched
Local store (IndexedDB): catalog snapshot, config, open orders, outbox. Via APIs: Order, Check, Payment, Shift, CashMovement.

## 5. Permissions introduced
POS has no permissions of its own. It requires the role's ordering, billing, payments and cash permissions (see [permissions-matrix](../permissions-matrix.md)), plus `pos.app.access` (CASHIER, SUPERVISOR, BRANCH_MANAGER).

## 6. Open questions and resolved decisions
- **Q-215 (→ Q-180) — Answered 2026-12-21:** the R1 POS is a Windows 10/11 15.6" touch all-in-one running current Chrome or Edge; Android POS units with built-in printers are not supported in R1 (they need a native bridge). Confirmed at the G-SITE survey.
- **Q-107 — Answered 2026-12-21:** POS takeaway fires on send; fire on payment is configurable per channel and is the default for kiosk and online (R2).

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C25 accepted, pending G-TAX | CR-003 / APR-007 |
| v1.2 | 2026-12-21 | CR-C35 favourites device-local; customer lookup online-only | CR-005 / APR-008 |
