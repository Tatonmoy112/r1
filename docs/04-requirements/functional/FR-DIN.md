# FR-DIN — Dining Sessions & Table Service

> Status: Baseline v1.2 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-ORD](FR-ORD.md) · [FR-ORG](FR-ORG.md) · [FR-QR](FR-QR.md) · [FR-WTR](FR-WTR.md) · [FR-BIL](FR-BIL.md) · [state-machines](../../06-domain-model/state-machines.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | **Ordering**, Dining sub-area |
| Owns | DiningSession, SessionTable (link), ServiceRequest, Reservation (R3), WaitlistEntry (R3) |
| Depends on | Organization (floors, zones, tables), IAM (waiter assignment), Configuration (QR/session policies), Billing (check settlement status), Notifications |
| Publishes events | `SessionOpened`, `SessionTransferred`, `SessionBillRequested`, `SessionSettled`, `SessionClosed`, `ServiceRequestRaised`, `ServiceRequestResolved` |
| Out of scope | Table master data (FR-ORG-004/005), checks and payments (FR-BIL, FR-PAY) |

**Key concepts [Proposed]:**
- A **dining session** is one party's visit. It is the parent of every order (round) placed for that party, from any channel, and of its service requests and checks.
- A table can host **more than one** session (a shared long table), and a session can span **several** tables (combined tables).
- The **table state is derived**, never stored independently:
  - from sessions (OCCUPIED, BILL_REQUESTED);
  - from reservations (RESERVED, R3);
  - from housekeeping (CLEANING);
  - from the admin flag (OUT_OF_SERVICE).

## 2. Requirements

### FR-DIN-001 — Live floor view with table states (available, occupied, reserved, bill requested, cleaning, out of service)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a HOST or WAITER, I want a live floor map, so that I can seat guests and see which tables need attention.
- **Details:**
  - The floor plan comes from FR-ORG-004/005.
  - Each table shows:
    - derived state (AVAILABLE, OCCUPIED, RESERVED, BILL_REQUESTED, CLEANING, OUT_OF_SERVICE)
    - guest count and session duration
    - assigned waiter
    - open service-request badge
    - kitchen readiness (any READY items not served)
    - outstanding amount (for users with `billing.check.view`)
  - Precedence when several apply: OUT_OF_SERVICE > BILL_REQUESTED > OCCUPIED > CLEANING > RESERVED > AVAILABLE.
  - Updates arrive in real time (ADR-011), and over the LAN when offline (FR-SYN-004).
- **Acceptance criteria:**
  - AC-1: Given Table 5 with an OPEN session, then it shows OCCUPIED with guest count and elapsed time.
  - AC-2: Given a guest requests the bill on QR, when the request is raised, then Table 5 shows BILL_REQUESTED on all floor views within NFR-PERF-003.
  - AC-3: Given a table marked OUT_OF_SERVICE, then it can't be selected for a new session.
  - AC-4: Given a user scoped to Branch A, then they can't load Branch B's floor.
- **Business rules:** BR-DIN-001
- **Depends on:** FR-ORG-004, FR-ORG-005, NFR-PERF-003

### FR-DIN-002 — Open a dining session: table(s), guest count, assigned waiter
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER or HOST, I want to open a session when guests sit down, so that all their orders and bills are linked.
- **Details:**
  - Command `openSession(sessionId, tableIds[], guestCount, waiterId?, reservationId?)`.
  - Validation:
    - tables are active and not OUT_OF_SERVICE;
    - guest count is 1–99;
    - if a table already has an OPEN session, the user must explicitly choose "share table" (FR-DIN-005).
  - The session gets state OPEN and a session code used for the QR token (FR-QR-005).
  - Auto-open by QR is controlled by `dining.qr_auto_open_session`, **default true (AUTO_OPEN)** **[Confirmed Q-213]**: the guest's first valid scan opens the session and the waiter is assigned by section. The **first QR round of every session always requires staff acceptance** (confirms the guest is physically at the table and defeats an old photographed QR, FR-QR-008). No session PIN by default (optional, FR-QR-005). A branch may switch to STAFF_OPENS.
- **Acceptance criteria:**
  - AC-1: Given an AVAILABLE Table 5, when a waiter opens a session for 4 guests, then the session is OPEN, Table 5 is OCCUPIED and the waiter is assigned.
  - AC-2: Given Table 5 already has an OPEN session, when another session is opened without the share flag, then `TABLE_OCCUPIED`.
  - AC-3: Given the branch has switched QR auto-open off (STAFF_OPENS) and no session exists, when a guest scans, then they can browse the menu but can't order, and they see "Please ask staff to seat you" (FR-QR-004).
  - AC-5: Given the default AUTO_OPEN and no session on Table 7, when a guest scans and submits a first round, then a session opens, the section's waiter is assigned and alerted, and the round waits for staff acceptance (FR-QR-008).
  - AC-4: Given a user without `dining.session.open_close`, then `PERMISSION_DENIED`.
- **Business rules:** BR-DIN-002, BR-DIN-003
- **Depends on:** FR-ORG-005, FR-QR-004, FR-CFG-008

### FR-DIN-003 — A dining session aggregates orders from QR, waiter and POS
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want one place to see and bill everything a table ordered, whatever the channel.
- **Details:**
  - Orders with `fulfillmentType=DINE_IN` and `diningSessionId` belong to the session.
  - The session view lists rounds with source channel, item states and totals.
  - Checks are generated from the session (FR-BIL-001).
- **Acceptance criteria:**
  - AC-1: Given rounds from QR (2 burgers), QR (drinks) and WAITER (fries), when the session is viewed, then all three rounds and their items appear with their source channels.
  - AC-2: Given the session bill is generated, then it includes all non-voided items from all rounds.
- **Business rules:** BR-DIN-004
- **Depends on:** FR-ORD-006, FR-BIL-001, FR-ORD-021

### FR-DIN-004 — Transfer a session to another table
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a WAITER, I want to move a party to another table without losing their orders.
- **Details:**
  - Command `transferSession(sessionId, toTableIds[], expectedVersion)`.
  - The target must be AVAILABLE (or shared, with explicit confirmation).
  - The previous table becomes CLEANING (configurable) or AVAILABLE.
  - The guest tokens issued on the old table's QR are revoked in the same transaction (CR-005). A guest using one gets `SESSION_NOT_OPEN` with the message that the table moved, and rescans the QR on the new table.
  - KDS tickets for unserved items show the new table number.
- **Acceptance criteria:**
  - AC-1: Given a session on Table 5 with fired items, when transferred to Table 8, then KDS tickets show Table 8, Table 5 becomes CLEANING, and the timeline records the transfer.
  - AC-2: Given Table 8 is OCCUPIED, when transferring without share confirmation, then `TABLE_OCCUPIED`.
  - AC-3: Given concurrent edits, when the expectedVersion is stale, then `VERSION_CONFLICT`.
- **Business rules:** BR-DIN-005
- **Depends on:** FR-ORD-019, FR-KIT-002, FR-QR-005

### FR-DIN-005 — Combine tables into one session; allow multiple sessions at one shared table
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a HOST, I want to push two tables together for a large party, or seat two separate couples at a long table.
- **Details:**
  - Combine: a session may link several tables (tables must be `combinable`).
  - Share: a table may have up to `dining.max_sessions_per_table` OPEN sessions (default 1, max 10). Each gets a suffix label (5-A, 5-B).
  - With multiple sessions on one table, scanning the table QR asks the guest to pick a session; an optional staff PIN can be enabled per branch; it is off by default **[Confirmed Q-157]** (first-round staff acceptance protects shared tables).
- **Acceptance criteria:**
  - AC-1: Given Tables 5 and 6 combinable, when combined into one session, then both show OCCUPIED, linked to the same session.
  - AC-2: Given max sessions per table = 2 and two OPEN sessions on Table 10, when a third is opened, then `TABLE_SESSION_LIMIT`.
  - AC-3: Given shared Table 10 with sessions 10-A and 10-B, then orders and bills of A and B never mix.
- **Business rules:** BR-DIN-006, BR-DIN-007
- **Depends on:** FR-ORG-005, FR-QR-005

### FR-DIN-006 — Reassign waiter for a session or section
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a SUPERVISOR, I want to reassign tables when a waiter's shift ends.
- **Details:** Reassign one session or a whole section. Notifications are re-routed to the new waiter. Earlier orders keep their original attribution.
- **Acceptance criteria:**
  - AC-1: Given sessions of waiter A reassigned to waiter B, then new service requests go to B, and the reports still credit A's earlier items to A.
- **Business rules:** BR-DIN-008
- **Depends on:** FR-ORD-021, FR-NTF-001

### FR-DIN-007 — Close session only when all checks are settled; table moves to cleaning → available
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to close a table only when everything is paid, so that no revenue is lost.
- **Details:**
  - Session lifecycle: OPEN → BILL_REQUESTED → SETTLED (all checks PAID, or VOIDED with approval) → CLOSED (staff confirms guests left, or automatic on settlement when `dining.auto_close_on_settle=true`).
  - Closing:
    - invalidates the QR session token (FR-QR-005);
    - closes the session's orders (FR-ORD-004);
    - moves the table to CLEANING (or AVAILABLE if cleaning tracking is disabled).
  - A session with no orders can be CANCELLED.
  - Closing with an outstanding balance is not allowed. The R1 alternative is an approved write-off of the balance (FR-BIL-012, `billing.check.write_off`, CR-005); a manager-approved open check transfer stays policy-limited ([Open Q-158]).
- **Acceptance criteria:**
  - AC-1: Given all checks PAID, when the session is closed, then the session is CLOSED, the table is CLEANING, and further QR orders with the old token fail with `SESSION_CLOSED`.
  - AC-2: Given an outstanding balance of ৳200, when close is attempted, then `SESSION_HAS_BALANCE`.
  - AC-3: Given a table in CLEANING, when staff marks it clean, then it becomes AVAILABLE.
  - AC-4: Given a session with no orders, when cancelled with a reason, then it becomes CANCELLED.
- **Business rules:** BR-DIN-009, BR-DIN-010
- **Depends on:** FR-BIL-012, FR-QR-005, FR-ORD-004

### FR-DIN-008 — Service requests (call waiter, water, cutlery, bill) routed to assigned waiter or section
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a guest, I want to call a waiter from my phone without waving.
- **Details:**
  - Request types are configurable (default: CALL_WAITER, WATER, CUTLERY, BILL, OTHER with a note ≤ 100 characters).
  - Routing: the assigned waiter, then the section's waiters, then all floor staff after the escalation timeout `dining.service_request_escalation_seconds`.
  - BILL also triggers FR-BIL-010.
  - Rate limit: at most 1 open request per type per session, and one per type per `dining.service_request_rate_limit_seconds` (NFR-SEC-006).
  - Before a session exists (STAFF_OPENS), a guest may raise CALL_WAITER with the table-token cookie only; it goes to the table's section and is attached to the session when staff open it (CR-005).
- **Acceptance criteria:**
  - AC-1: Given Table 5 assigned to waiter A, when a guest taps "Call waiter", then waiter A's device gets a notification within NFR-PERF-003, with the table number.
  - AC-2: Given no acknowledgement within the escalation time, then all section waiters are notified.
  - AC-3: Given an OPEN "Water" request, when the guest taps "Water" again, then no duplicate is created and the guest sees "Request already sent".
- **Business rules:** BR-DIN-011, BR-DIN-012
- **Depends on:** FR-QR-010, FR-NTF-001, FR-BIL-010

### FR-DIN-009 — Acknowledge/resolve service requests with response-time tracking
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want to know how fast staff respond to guests.
- **Details:** OPEN → ACKNOWLEDGED (guest sees "Waiter is coming") → RESOLVED; CANCELLED by the guest or staff. Timestamps feed the reports (FR-RPT-010).
- **Acceptance criteria:**
  - AC-1: Given a request acknowledged after 40 s and resolved after 2 min, then both durations are stored and the guest's page shows the acknowledgement.
- **Business rules:** BR-DIN-013
- **Depends on:** FR-RPT-010

### FR-DIN-010 — Reservations: create, confirm, assign table, no-show, deposit
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As a HOST, I want to manage bookings, so that reserved tables are held and no-shows are tracked.
- **Details:**
  - Reservation states: REQUESTED → CONFIRMED → SEATED (opens a session) | NO_SHOW | CANCELLED.
  - Tables are held from `start − hold buffer`.
  - Optional deposit (FR-PAY-014).
  - Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given a confirmed reservation for Table 5 at 20:00 with a 30-minute buffer, then Table 5 shows RESERVED from 19:30 and the seat action opens a session linked to the reservation.
- **Business rules:** BR-DIN-014
- **Depends on:** FR-PAY-014

### FR-DIN-011 — Walk-in waitlist with SMS/notification when table is ready
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As a HOST, I want to add walk-ins to a waitlist and notify them by SMS.
- **Details:** Entry: name, phone, party size, quoted wait. Notify via FR-NTF-002. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given a waitlist entry, when the host taps "Notify", then an SMS is sent and the entry shows NOTIFIED.
- **Business rules:** BR-DIN-015
- **Depends on:** FR-NTF-002

### FR-DIN-012 — Idle open-session warnings
`Release: R2 · Priority: P2 · Status: [Proposed]`
- **Story:** As a SUPERVISOR, I want warnings for sessions open far longer than usual or with no activity, to catch forgotten tables.
- **Details:** Thresholds are configurable (e.g. no activity for 60 min, open for more than 4 h). A warning on the floor view plus a notification.
- **Acceptance criteria:**
  - AC-1: Given a session with no activity for 60 minutes, then the table shows an idle badge and supervisors are notified once.
- **Business rules:** BR-DIN-016
- **Depends on:** FR-NTF-001

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-DIN-001 | Table display state is derived with precedence OUT_OF_SERVICE > BILL_REQUESTED > OCCUPIED > CLEANING > RESERVED > AVAILABLE. | [Proposed] | FR-DIN-001 |
| BR-DIN-002 | A session must have ≥1 active table and a guest count between 1 and 99. | [Proposed] | FR-DIN-002 |
| BR-DIN-003 | QR auto-open of sessions is enabled by default (AUTO_OPEN); the first QR round of every session requires staff acceptance; no session PIN by default. A branch may switch to STAFF_OPENS. | [Confirmed Q-213] | FR-DIN-002, FR-QR-004, FR-QR-008 |
| BR-DIN-004 | Dine-in orders must reference an OPEN or BILL_REQUESTED session; ordering after bill request is configurable (default allowed for staff, blocked for QR). | [Proposed] | FR-DIN-003, FR-ORD-006 |
| BR-DIN-005 | Transfer keeps orders, checks and attribution; only table links change. | [Proposed] | FR-DIN-004 |
| BR-DIN-006 | Only tables flagged `combinable` can be combined. | [Proposed] | FR-DIN-005 |
| BR-DIN-007 | Max concurrent sessions per table is configurable (default 1). | [Proposed] | FR-DIN-005 |
| BR-DIN-008 | Waiter reassignment does not change historic item attribution. | [Proposed] | FR-DIN-006 |
| BR-DIN-009 | A session can be CLOSED only when its outstanding balance is zero. | [Proposed] | FR-DIN-007 |
| BR-DIN-010 | Closing a session invalidates its QR token immediately. | [Proposed] | FR-DIN-007, FR-QR-005 |
| BR-DIN-011 | At most one OPEN service request per type per session. | [Proposed] | FR-DIN-008 |
| BR-DIN-012 | Unacknowledged requests escalate from waiter → section → all floor staff. | [Proposed] | FR-DIN-008 |
| BR-DIN-013 | Service-request timestamps are immutable once recorded. | [Proposed] | FR-DIN-009 |
| BR-DIN-014 | Reserved tables are held from start time minus hold buffer. | [Proposed] | FR-DIN-010 |
| BR-DIN-015 | Waitlist SMS requires the guest's consent at entry. | [Proposed] | FR-DIN-011 |
| BR-DIN-016 | Idle-session warnings are informational only; they never auto-close sessions. | [Proposed] | FR-DIN-012 |
| BR-DIN-017 | A dine-in session still OPEN when the business day closes carries over automatically to the next business day and is listed on the day-close summary; its revenue falls on the business day its check is settled. | [Confirmed Q-404 · G-ACCT] | FR-DIN-007, FR-CSH-008 |

## 4. Data touched

| Entity | Owned / read |
|---|---|
| DiningSession (id, branchId, tables, guestCount, waiterId, state, sessionCode/token ref, version, openedAt, closedAt) | Owned |
| ServiceRequest, Reservation, WaitlistEntry | Owned |
| Table, Floor, Zone | Read (ORG) |
| Order | Read/linked (ORD) |
| Check balance | Read (BIL) |

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `dining.session.open_close`, `dining.session.transfer_combine` | WAITER, HOST, CASHIER, SUPERVISOR |
| `dining.session.open_close` | CASHIER, WAITER, SUPERVISOR |
| `dining.session.cancel` | SUPERVISOR, BRANCH_MANAGER |
| `dining.session.reassign_waiter` | SUPERVISOR, BRANCH_MANAGER |
| `dining.table.set_state` (cleaning/out of service) | WAITER, HOST, SUPERVISOR |
| `dining.service_request.handle` | WAITER, SUPERVISOR |
| `dining.reservation.manage` (R3) | HOST, BRANCH_MANAGER |

## 6. Open questions and resolved decisions

| ID | Question |
|---|---|
| Q-157 | **Answered 2026-12-21 (→ Q-213):** self-seating (AUTO_OPEN) is the default; the first QR round always needs staff acceptance; no staff PIN by default (optional per branch). |
| Q-158 | When a party leaves without paying in full (walk-out), what is the policy: write-off with approval, or charge to a staff/house account? |

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C20 ACs aligned to the error catalog | CR-003 / APR-007 |
| v1.2 | 2026-12-21 | CR-C32 pre-session call waiter; CR-C33 transfer revokes old tokens; CR-C28 write-off | CR-005 / APR-008 |
