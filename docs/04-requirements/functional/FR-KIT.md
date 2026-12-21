# FR-KIT — Kitchen & Fulfillment

> Status: Baseline v1.2 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [bounded-contexts](../../06-domain-model/bounded-contexts.md) · [state-machines](../../06-domain-model/state-machines.md) · [FR-ORD](FR-ORD.md) · [FR-INT](FR-INT.md) · [FR-SYN](FR-SYN.md) · [realtime](../../07-architecture/realtime.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | Kitchen & Fulfillment (KIT) |
| Owns | KitchenTicket, TicketItem, StationQueue, ticket print jobs (via Integrations/edge agent) |
| Consumes | Ordering events (`OrderAccepted`, `ItemsFired`, `ItemVoided`, `ItemModified`, `CourseFired`), Organization (stations, devices, printers), Catalog (station routing), Configuration (aging thresholds, KOT/KDS mode) |
| Publishes | `TicketCreated`, `TicketItemStatusChanged` (PREPARING/READY), `TicketDone`, `TicketRecalled`, `OrderKitchenReady` |
| Out of scope | Recipe/stock consumption (INV), delivery dispatch (DLV), customer notifications delivery (NTF) |

The kitchen **does not care which channel** created an order. Channel, table or token, and fulfillment type are shown only as context for the operator. **[Confirmed — vision principle]**

## 2. Requirements

### FR-KIT-001 — Route items to stations by product routing with branch overrides
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a KITCHEN_MANAGER, I want every fired item to go to the right station automatically, so that each station sees only what it prepares.
- **Details:**
  - Input: an `ItemsFired` event with item snapshots (product ID, variant, modifiers, routing snapshot).
  - Resolution order:
    1. Branch override for the product.
    2. Branch override for the category.
    3. The product's default station.
    4. The branch default station.
  - An item may route to **more than one** station (e.g. a burger to GRILL plus fries to FRY) when the product defines component routing. Otherwise it goes to exactly one station.
  - Output: one KitchenTicket per *(order round, station)*, containing TicketItems.
  - Each routing decision is stored on the TicketItem as a snapshot, so later catalog changes do not move live tickets.
- **Acceptance criteria:**
  - AC-1: Given a product routed to GRILL and a branch override to TANDOOR, when it is fired at that branch, then its ticket is created for TANDOOR.
  - AC-2: Given a round with items for GRILL and BAR, when it is fired, then exactly two tickets are created, one per station.
  - AC-3: Given no station resolves, when the item is fired, then it routes to the branch default station and a configuration warning is raised to the KITCHEN_MANAGER.
  - AC-4: Given a station with no active KDS and no printer, when a ticket is routed there, then the ticket is still created, an alert is raised, and the station is shown as unmonitored on the expo view.
- **Business rules:** BR-KIT-001, BR-KIT-002
- **Depends on:** FR-CAT-003, FR-ORG-006, FR-ORD-007

### FR-KIT-002 — KDS ticket shows items, modifiers, notes, seat, course, channel, table/token, elapsed time
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As KITCHEN_STAFF, I want each ticket to show everything I need to prepare the food correctly, so that I don't have to ask front-of-house.
- **Details:**
  - The ticket header shows:
    - order number
    - table or token
    - channel badge
    - fulfillment type
    - course
    - guest count
    - elapsed time since the ticket was created
    - priority flag
  - Each line shows quantity, item name (kitchen display name, falling back to the main name), variant, modifiers (removed ingredients clearly marked "NO …"), item note, seat number and allergen flags.
  - The display language comes from the device configuration (FR-ORG-008).
- **Acceptance criteria:**
  - AC-1: Given an item with modifiers "No onion" and "Extra cheese" and the note "well done", when the ticket renders, then all three appear on the line and "No onion" is visually distinct.
  - AC-2: Given a QR dine-in order for Table 05, when its ticket renders, then the header shows "T05" and the QR channel badge.
  - AC-3: Given an item flagged with an allergen, when it renders, then an allergen marker is shown.
  - AC-4: The elapsed timer keeps updating while the device is offline, using the device clock and the ticket creation time.
- **Business rules:** BR-KIT-003
- **Depends on:** FR-CAT-008, FR-ORD-011, FR-ORD-012, NFR-PERF-003

### FR-KIT-003 — Item-level and ticket-level bump (preparing, ready)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As KITCHEN_STAFF, I want to mark individual items or the whole ticket as preparing or ready, so that service knows exactly what can go out.
- **Details:**
  - Allowed item transitions: FIRED → PREPARING → READY. Bumping the ticket sets every non-voided item to READY.
  - Ticket state: NEW → IN_PROGRESS (the first item reaches PREPARING) → DONE (all items READY or VOIDED).
  - Each change publishes `TicketItemStatusChanged`. Ordering derives the item and order statuses (FR-ORD-023).
- **Acceptance criteria:**
  - AC-1: Given a ticket with 3 items, when 1 item is marked READY, then the ticket stays IN_PROGRESS and only that item shows ready to the waiter.
  - AC-2: Given all items are READY, then the ticket becomes DONE and leaves the active queue.
  - AC-3: Given a ticket that another device already bumped, when a second bump arrives, then the operation is idempotent: no error and no duplicate event.
  - AC-4: Given a user without `kitchen.ticket.bump`, when they try to bump, then the action is rejected server-side.
- **Business rules:** BR-KIT-004, BR-KIT-005
- **Depends on:** FR-ORD-023, FR-IAM-005

### FR-KIT-004 — Recall a bumped ticket
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As KITCHEN_STAFF, I want to recall a ticket I bumped by mistake, so that it is not lost.
- **Details:** A "recent" list shows tickets bumped within the configurable recall window (`kitchen.recall_window_minutes`, default 30 min **[Proposed]**). Recall moves the ticket DONE → RECALLED → IN_PROGRESS and reverts its items to PREPARING. Items already SERVED are not reverted.
- **Acceptance criteria:**
  - AC-1: Given a ticket bumped 5 minutes ago, when it is recalled, then it reappears in the queue with its original elapsed time and a "recalled" marker.
  - AC-2: Given an item already SERVED, when the ticket is recalled, then that item stays SERVED.
  - AC-3: Given the recall window has passed, then the recall action is unavailable.
- **Business rules:** BR-KIT-006
- **Depends on:** FR-KIT-003

### FR-KIT-005 — Modifications/voids highlighted on KDS and reprinted as change KOT
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As KITCHEN_STAFF, I want changes and cancellations to stand out, so that I never cook a voided item.
- **Details:** When Ordering publishes `ItemVoided` or `ItemModified` for an item already FIRED, the matching TicketItem is struck through with a VOID or CHANGED banner. A **change KOT** is printed at that station showing only the delta, with the label "CANCEL" or "CHANGE". The KDS shows an alert that must be acknowledged.
- **Acceptance criteria:**
  - AC-1: Given an item in PREPARING, when it is voided, then the KDS shows it struck through with VOID, an acknowledgement prompt appears, and a CANCEL KOT prints if a printer is bound.
  - AC-2: Given a voided item, then it is excluded from the ticket's "all ready" calculation.
  - AC-3: Given the device is offline, when a void is created on the LAN, then the change reaches the KDS through the edge agent (FR-KIT-015).
- **Business rules:** BR-KIT-007
- **Depends on:** FR-ORD-009, FR-KIT-006

### FR-KIT-006 — KOT printing per station (primary or backup to KDS)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want stations without screens to receive printed tickets, and printing as a backup when a KDS fails, so that kitchen operations never stop.
- **Details:**
  - Each station's mode (`org.station.output_mode`) is set in Configuration: KDS_ONLY, PRINT_ONLY or KDS_AND_PRINT.
  - Print jobs go to the edge agent spooler (FR-SYN-005) and use the KOT template (FR-CFG-009).
  - Each print job has an ID derived from the ticket ID and its version, so a retry never prints a duplicate unless someone explicitly asks for a reprint.
  - Reprints are labelled "REPRINT".
- **Acceptance criteria:**
  - AC-1: Given a PRINT_ONLY station, when a ticket is created, then exactly one KOT is printed.
  - AC-2: Given a printer error, then the job is retried, the POS/KDS shows a printer alert, and the job stays queued until it prints or is cancelled.
  - AC-3: Given a manual reprint, then the KOT is labelled REPRINT and the reprint is recorded in the audit log.
  - AC-4: Given KDS_AND_PRINT mode and the KDS has had no heartbeat for longer than the threshold, then printing continues regardless.
- **Business rules:** BR-KIT-008, BR-KIT-009
- **Depends on:** FR-INT-001, FR-SYN-005, FR-CFG-009, FR-ORG-010

### FR-KIT-007 — Course firing: held courses appear only when fired
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER, I want mains held until I fire them, so that starters and mains reach the table in the right order.
- **Details:** Items in HELD state create no ticket. A `CourseFired` event from Ordering (FR-ORD-007) moves the items HELD → FIRED and creates tickets. The KDS may show a "coming next" preview of held items, configurable and off by default **[Proposed]**.
- **Acceptance criteria:**
  - AC-1: Given mains HELD, when starters are fired, then only starter tickets are created.
  - AC-2: Given the waiter fires mains, then main tickets are created within NFR-PERF-003.
  - AC-3: Given an auto-fire rule (fire mains after N minutes) is configured **[Open Q-200]**, then mains fire automatically when the timer expires.
- **Business rules:** BR-KIT-010
- **Depends on:** FR-ORD-007

### FR-KIT-008 — Priority/rush flags; scheduled orders surface at fire time
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As a SUPERVISOR, I want to mark an order as rush and have scheduled orders appear at the right time, so that the kitchen prioritizes correctly.
- **Details:** A rush flag (permission `kitchen.ticket.prioritize`) moves the ticket to the top and highlights it. Scheduled orders (FR-ORD-018) are fired automatically at `promised_time − prep_time_estimate`.
- **Acceptance criteria:**
  - AC-1: A rush ticket is shown above all non-rush tickets.
  - AC-2: A scheduled 19:00 order with a 20-minute prep estimate creates its ticket at 18:40 (branch time).
- **Business rules:** BR-KIT-011
- **Depends on:** FR-ORD-018, FR-CAT-013

### FR-KIT-009 — Expo view across stations; order ready only when all its items are ready
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As EXPO, I want to see every station's progress per order, so that I send out complete orders only.
- **Details:** The expo view groups tickets by order or round and shows per-station status. The order's kitchen status is READY only when **all non-voided items across all stations** are READY (derived by FR-ORD-023). EXPO may mark items SERVED (dine-in) or hand them over to TKW collection.
- **Acceptance criteria:**
  - AC-1: Given an order with GRILL done and BAR pending, then the expo view shows the order as partially ready and Ordering does not publish `OrderKitchenReady`.
  - AC-2: Given every station is done, then `OrderKitchenReady` is published once.
- **Business rules:** BR-KIT-004
- **Depends on:** FR-ORD-023, FR-ORD-022

### FR-KIT-010 — Configurable ticket-aging thresholds and colors
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a KITCHEN_MANAGER, I want tickets to change color as they age, so that late orders are visible.
- **Details:** Thresholds are configurable per branch and per station. Defaults: normal below 10 min, warning 10–15 min, late above 15 min **[Proposed]**. Colors come from design-system status tokens.
- **Acceptance criteria:**
  - AC-1: A ticket that is 12 minutes old shows the warning style.
  - AC-2: Changing a threshold takes effect on the next sync without a device restart.
- **Business rules:** —
- **Depends on:** FR-CFG-001

### FR-KIT-011 — Duplicate-ticket prevention (idempotent ticket per order round and station)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a KITCHEN_MANAGER, I want each round to produce one ticket per station even under retries, so that food is never prepared twice.
- **Details:** The ticket identity is deterministic: `(order_id, fire_no, station_id)` has a unique constraint. Event consumers are idempotent (they record processed event IDs). Relayed offline commands are deduplicated by command ID (FR-SYN-003).
- **Acceptance criteria:**
  - AC-1: Given the same `ItemsFired` event is delivered twice, then exactly one ticket exists.
  - AC-2: Given an offline-created round that is later replayed to the cloud, then the cloud does not create a second ticket for it.
  - AC-3: Given a duplicate is detected, then it is logged at INFO level with its correlation ID.
- **Business rules:** BR-KIT-012
- **Depends on:** FR-ORD-002, FR-SYN-003, NFR-REL-002

### FR-KIT-012 — Ready notifications to waiter/POS
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER, I want to be notified when my table's food is ready, so that it is served hot.
- **Details:** On item READY (configurable: item-level or order-level), notify the assigned waiter's devices. If no waiter is assigned, notify the section's devices or the POS for takeaway (FR-NTF-001). R1 has no manual re-page from the expo board; the automatic notification and its escalation cover it (CR-005).
- **Acceptance criteria:**
  - AC-1: Given Table 05 is assigned to waiter W1, when its items are ready, then W1's devices receive a notification within NFR-PERF-003.
  - AC-2: Given the notification is not acknowledged within N minutes (configurable), then the supervisor is notified.
- **Business rules:** BR-KIT-013
- **Depends on:** FR-NTF-001, FR-DIN-006

### FR-KIT-013 — Customer order-status display (preparing/ready tokens)
`Release: R2 · Priority: P0 · Status: [Proposed]`
- **Story:** As a GUEST_CUSTOMER waiting for takeaway, I want to see my token on a screen, so that I know when to collect.
- **Details:** A device in ORDER_DISPLAY mode shows two columns, Preparing and Ready, by token. Tokens are removed when COLLECTED or after a timeout. No personal data is shown other than an optional first name **[Proposed]**.
- **Acceptance criteria:**
  - AC-1: A token moves from Preparing to Ready when the order fulfillment status becomes READY.
  - AC-2: A token disappears on COLLECTED.
- **Business rules:** BR-KIT-014
- **Depends on:** FR-TKW-002, FR-ORD-022

### FR-KIT-014 — Kitchen performance metrics (prep time, late tickets)
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As a KITCHEN_MANAGER, I want prep-time and late-ticket metrics per station, so that I can improve throughput.
- **Details:** Prep time is measured from ticket creation (FIRED) to item READY. Projections are fed by ticket events. Reported through FR-RPT-009.
- **Acceptance criteria:**
  - AC-1: Average and 90th-percentile prep time per station per day are available.
  - AC-2: Recalled tickets are counted separately.
- **Depends on:** FR-RPT-009

### FR-KIT-015 — KDS keeps working offline over the branch LAN via the edge agent
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As KITCHEN_STAFF, I want tickets to keep arriving during an internet outage, so that service continues.
- **Details:**
  - KDS devices connect to the cloud realtime channel. When the cloud is unreachable they fall back to the edge-agent LAN channel (FR-SYN-004).
  - While offline, the edge agent builds tickets from relayed `ItemsFired` commands using the **same routing snapshot** carried on the item.
  - After reconnect, tickets are reconciled with the cloud by ticket identity (FR-KIT-011).
- **Acceptance criteria:**
  - AC-1: Given the internet is down and the LAN is up, when POS fires an order, then the KDS shows the ticket within NFR-PERF-003 (LAN target).
  - AC-2: Given the internet returns, then no duplicate tickets appear and bump states made offline are preserved.
  - AC-3: Given both the edge agent and the cloud are unreachable, then the KDS shows a "disconnected" banner and staff follow the branch's handwritten-ticket SOP. There is no direct printing from POS devices in R1 [Confirmed Q-201]; queued KOTs print when the agent returns (FR-SYN-013 covers DEVICE_ONLY degradation in R2).
  - AC-4: Given the edge agent is down but the cloud is up, then KDS keeps receiving tickets from the cloud, KOT printing pauses with a "printer service offline" alert, and queued KOTs print once on recovery with no duplicates.
- **Business rules:** BR-KIT-012
- **Depends on:** FR-SYN-004, FR-SYN-008, NFR-OFF-001

### FR-KIT-016 — Bump-bar input support
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As KITCHEN_STAFF, I want to use a physical bump bar, so that I don't touch screens with greasy hands.
- **Acceptance criteria:**
  - AC-1: Bump-bar keys map to navigate, bump and recall.
- **Detail when planned.**
- **Depends on:** FR-INT-013

### FR-KIT-017 — All-day item counts per station
`Release: R2 · Priority: P2 · Status: [Proposed]`
- **Story:** As KITCHEN_STAFF, I want a running count of pending items (e.g. "12 × Chicken Burger"), so that I can batch preparation.
- **Acceptance criteria:**
  - AC-1: The counts equal the sum of non-voided FIRED/PREPARING quantities per product at that station.

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-KIT-001 | Station resolution order: branch product override → branch category override → product default → branch default | [Proposed] | FR-KIT-001 |
| BR-KIT-002 | Routing is snapshotted on the TicketItem at fire time and never changes afterwards | [Proposed] | FR-KIT-001, 015 |
| BR-KIT-003 | Kitchen display shows no prices or payment data | [Proposed] | FR-KIT-002 |
| BR-KIT-004 | An order is kitchen-READY only when all non-voided items across all stations are READY | [Proposed] | FR-KIT-003, 009 |
| BR-KIT-005 | Bump operations are idempotent; repeating a transition to the same state is a no-op | [Proposed] | FR-KIT-003 |
| BR-KIT-006 | Recall is allowed only within the recall window (default 30 min) and never reverts SERVED items | [Proposed] | FR-KIT-004 |
| BR-KIT-007 | A void or change of a FIRED item always produces a visible KDS alert and, if a printer is bound, a change KOT | [Proposed] | FR-KIT-005 |
| BR-KIT-008 | Every print job has a deterministic job ID; automatic retries never duplicate a printout | [Proposed] | FR-KIT-006 |
| BR-KIT-009 | Manual reprints are labelled REPRINT and audited | [Proposed] | FR-KIT-006 |
| BR-KIT-010 | HELD items never create tickets | [Proposed] | FR-KIT-007 |
| BR-KIT-011 | Scheduled orders fire at promised time minus prep estimate (branch timezone) | [Proposed] | FR-KIT-008 |
| BR-KIT-012 | There is at most one ticket per (order, round, station) | [Proposed] | FR-KIT-011, 015 |
| BR-KIT-013 | Unacknowledged ready notifications escalate to the supervisor after a configurable delay | [Proposed] | FR-KIT-012 |
| BR-KIT-014 | The customer display shows only the token and optionally a first name; no phone numbers or amounts | [Proposed] | FR-KIT-013 |

## 4. Data touched
KitchenTicket (id, tenant_id, branch_id, order_id, fire_no, station_id, status, priority, created_at, version), TicketItem (order_item_id, qty, display snapshot, routing snapshot, status, timestamps), PrintJob (job_id, printer_id, payload ref, status, attempts). Reads Station, Device and Printer from ORG.

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `kitchen.ticket.view` | KITCHEN_MANAGER, KITCHEN_STAFF, BARTENDER, EXPO, BRANCH_MANAGER, SUPERVISOR |
| `kitchen.ticket.bump` | KITCHEN_MANAGER, KITCHEN_STAFF, BARTENDER, EXPO |
| `kitchen.ticket.recall` | KITCHEN_MANAGER, KITCHEN_STAFF, EXPO |
| `kitchen.ticket.prioritize` | KITCHEN_MANAGER, SUPERVISOR, BRANCH_MANAGER |
| `kitchen.ticket.reprint` | KITCHEN_MANAGER, SUPERVISOR, CASHIER |
| `kitchen.item.mark_served` | EXPO, WAITER |
| `kitchen.station.configure` | ORG_ADMIN, BRANCH_MANAGER, KITCHEN_MANAGER |

## 6. Open questions
- **Q-200:** Should mains auto-fire after a configurable delay, or always be fired manually by the waiter, for the pilot?
- **Q-201 — Answered 2026-12-21:** no direct printing from POS devices in R1 (needs a native shell, Q-009 R3); mitigations are UPS, watchdog/auto-restart and a spare appliance (FR-KIT AC-3/AC-4 above) [Confirmed Q-201].

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C17 ticket key `fire_no` (was round_no); CR-C24 station output mode and recall window setting | CR-003 / APR-007 |
| v1.2 | 2026-12-21 | CR-C35 no manual re-page in R1 | CR-005 / APR-008 |
