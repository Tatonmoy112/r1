# Edge Cases & Failure Scenarios

> Status: Baseline v1.2 · Lifecycle stage: 2 — Document · Related: [test-strategy](test-strategy.md), [requirements catalog](../04-requirements/README.md), [state-machines](../06-domain-model/state-machines.md), [offline-and-sync](../07-architecture/offline-and-sync.md), [security-architecture](../07-architecture/security-architecture.md), [traceability-matrix](../12-project-management/traceability-matrix.md)

Each scenario has an `EC-nnn` ID that is never reused. Expected behaviors are **[Proposed]** until the baseline is approved. When a feature reaches stage 2, every linked EC becomes at least one test case (`TC-…`) ([test-strategy](test-strategy.md#3-test-first-rule-and-test-case-identification)).

**Origin:** EC-001 to EC-026 cover all 26 scenarios in section 18 of the superseded demo plan; their wording was refined and requirement links added. EC-027 onward are new.

**Test level:**
- U = unit
- I = integration
- C = contract
- E = E2E
- O = offline/sync suite
- S = security
- P = performance
- H = hardware
- M = manual/exploratory

## 1. Scenarios carried over from the demo plan (EC-001 – EC-026)

| EC ID | Scenario | Expected behavior | Linked FR/NFR | Test level | Pri | Rel |
|---|---|---|---|---|---|---|
| EC-001 | Customer or staff submits the same order twice (double tap, retry after timeout) | The client sends the same client order ID + idempotency key; the server returns the original result; exactly one order exists | FR-ORD-002, NFR-REL-002 | U, I, E | P0 | R1 |
| EC-002 | Online/QR payment succeeds at the gateway but the customer's connection drops before the redirect | The payment is confirmed through the verified callback or the reconciliation job; the UI on return shows status from the server; the customer is never asked to pay again while the payment is PENDING | FR-PAY-006, FR-PAY-008, FR-PAY-009 | I, C, E | P0 | R2 |
| EC-003 | Payment is captured but order creation fails (prepaid kiosk/online flow) | The payment intent is created *after* the order exists in a pending-payment state, so this order of events is prevented by design; if an orphan payment appears, a reconciliation case is raised automatically and the order is restored or the payment refunded, with an audit trail | FR-PAY-013, FR-PAY-009, NFR-REL-001 | I, C | P0 | R2 |
| EC-004 | Gateway callback arrives multiple times | Deduplicated by provider transaction ID + our intent ID; the financial effect is applied once; later duplicates return 200 with no side effect | FR-PAY-008, NFR-REL-003 | I, C | P0 | R2 |
| EC-005 | Printer fails after payment is captured | The sale is complete and persisted; the print job stays queued in the edge-agent spooler with an alert; controlled reprint, counted and audited | FR-SYN-005, FR-BIL-009, FR-INT-001 | I, H | P0 | R1 |
| EC-006 | Kitchen ticket would be sent twice (retry, replay, two devices) | Ticket creation is idempotent per order round and station; KOT reprints are marked "REPRINT" | FR-KIT-011, FR-KIT-006 | I, O | P0 | R1 |
| EC-007 | Internet fails during POS checkout | The POS switches to offline mode; checkout continues with offline-allowed methods (cash, manually recorded card); commands are queued in the outbox | FR-SYN-002, FR-SYN-003, FR-SYN-007, FR-POS-010 | O, E | P0 | R1 |
| EC-008 | Power fails on a POS device mid-order or mid-payment | On restart, the local store restores the draft/parked order and unsent outbox commands; a payment recorded locally is not lost or duplicated | FR-SYN-001, FR-SYN-003, NFR-REL-001 | O, H | P0 | R1 |
| EC-009 | Two users edit the same order at the same time | Optimistic version check; the second write is rejected with a clear "order changed" message and the client refreshes; no silent overwrite | FR-ORD-019 | I, E | P0 | R1 |
| EC-010 | Two customers order the last available unit of an item | The policy is applied at submission (first accepted wins; the second gets "sold out" at validation); a sold-out toggle propagates in real time | FR-CAT-010, FR-ORD-003 | I | P1 | R1 |
| EC-011 | Item becomes unavailable while it sits in a cart | Revalidated at submission; the customer/staff sees which line is unavailable and can remove or replace it; the rest of the cart is kept | FR-ORD-003, FR-CAT-009 | I, E | P0 | R1 |
| EC-012 | Price changes during an open cart or checkout | The server re-prices at submission, shows any difference and requires confirmation; already-submitted lines keep their snapshot. In an open dine-in session each round uses the price at its own submission, not the price at session open [Confirmed Q-405] | FR-PRC-014, FR-PRC-012, FR-PRC-013 | U, I | P0 | R1 |
| EC-013 | Customer cancels after preparation has started | Cancellation needs approval; prepared items are recorded as waste (when inventory is on); refunds follow the refund policy; the kitchen is notified | FR-ORD-009, FR-ORD-010, FR-PAY-010, FR-INV-011 | I, E | P0 | R1 |
| EC-014 | Customer scans an old photo of a table QR from outside the restaurant | The signed table token identifies the table, but ordering requires a valid, short-lived dining-session token; with no open session (or after close), ordering is refused and menu-only is shown | FR-QR-004, FR-QR-005, FR-QR-014 | S, I, E | P0 | R1 |
| EC-015 | Waiter transfers an occupied table | The session, its orders, open checks and pending service requests all move; the KDS shows the new table number; the old table becomes AVAILABLE/CLEANING | FR-DIN-004, FR-ORD-013 | I, E | P0 | R1 |
| EC-016 | Cashier applies an incorrect discount | Corrected by removing/replacing the discount before payment, or via credit note/refund after invoicing; every step audited with a reason | FR-PRC-008, FR-BIL-006, FR-AUD-003 | I | P0 | R1 |
| EC-017 | Customer pays only part of a bill | The check moves to PARTIALLY_PAID with an accurate outstanding balance; the session cannot close until it is PAID or an authorized write-off is made (`bil_writeOffCheck`, `billing.check.write_off`) | FR-PAY-005, FR-BIL-012, FR-DIN-007 | U, I | P0 | R1 |
| EC-018 | Shift closes while it still has unpaid orders | The policy applies: block the close, or transfer the open orders/checks to the next shift/cashier with an audit record | FR-CSH-006 | I, E | P0 | R1 |
| EC-019 | Restaurant (business day) closes with active orders | Day close lists the open orders and forces a resolution: settle, void, or carry over with a manager reason. Open dine-in sessions crossing the business-day cutoff (default 04:00) carry over automatically; unpaid takeaway must be resolved or explicitly carried over; unresolved sync conflicts block close (BR-SYN-019); carried-over revenue falls on the settlement day [Confirmed Q-404 · G-ACCT] | FR-CSH-008, FR-ORD-017 | I, E | P0 | R1 |
| EC-020 | Kiosk customer abandons an order | After the idle timeout and a warning, the cart is discarded and the kiosk resets; no order or payment intent remains open | FR-KSK-008 | E | P0 | R2 |
| EC-021 | A staff member loses a device | An admin revokes the device; the device token and sessions are invalidated immediately; the local store is wiped on next contact; unsynced commands from a revoked device are quarantined for manager review | FR-ORG-009, FR-IAM-008, FR-SYN-009 | S, I | P0 | R1 |
| EC-022 | Tenant subscription expires | Grace period, then restricted mode as defined; no data is deleted or corrupted; open orders can still be settled | FR-PLT-007 | I | P0 | R1 |
| EC-023 | A module or channel is disabled while transactions are active | Disablement drains: no new transactions start, active ones are allowed to finish (or are migrated), and the admin sees the active count before confirming | FR-CFG-014 | I, E | P0 | R1 |
| EC-024 | A branch is offline for several hours | All POS/waiter/KDS work continues over the LAN via the edge agent; on reconnect the ordered replay completes with no duplicates and conflicts go to the review queue | FR-SYN-004, FR-SYN-008, FR-SYN-009, NFR-OFF-001, NFR-OFF-002 | O, P | P0 | R1 |
| EC-025 | A user tries to access another tenant's data (ID guessing, tampered token) | Denied by the application tenant check and by RLS; the response is the same 404 `NOT_FOUND` as for a random ID, so it does not reveal whether the resource exists; a security event is logged | NFR-SEC-001, FR-IAM-005, FR-AUD-001 | S, I | P0 | R1 |
| EC-026 | A system update (deployment or migration) fails | Automated rollback to the previous release; DB migrations are backward compatible (expand/contract); devices keep working against the compatible API | NFR-UPG-001, NFR-UPG-002 | I, M | P0 | R1 |

## 2. Ordering, QR and dining (EC-027 – EC-036)

| EC ID | Scenario | Expected behavior | Linked FR/NFR | Test level | Pri | Rel |
|---|---|---|---|---|---|---|
| EC-027 | Two guests at the same table submit orders at the same moment from different phones | Both are accepted as separate rounds in the same dining session; no cart overwrite; both are visible to all guests and the waiter | FR-QR-006, FR-DIN-003 | I, E | P0 | R1 |
| EC-028 | Two waiters open a session on the same table at the same time | One OPEN session per table unless a shared table is configured; the second waiter gets "table already open by X" and can join it | FR-DIN-002, FR-DIN-005, FR-ORD-019 | I, E | P0 | R1 |
| EC-029 | A QR order waits for staff approval and no one responds | Escalation (configurable): at 2 min the assigned waiter is re-alerted; at 4 min supervisor/manager devices and the POS are alerted; at 5 min the guest sees "We're confirming your order with staff"; no kitchen ticket until accepted [Confirmed Q-403] | FR-ORD-005, FR-WTR-006, FR-NTF-001 | I, E | P1 | R1 |
| EC-030 | A guest scans the QR after the session is BILL_REQUESTED or SETTLED | Further ordering is blocked (`SESSION_BILL_REQUESTED`, or `SESSION_NOT_OPEN` once SETTLED) or needs staff reopening per configuration; the bill view stays available | FR-QR-004, FR-DIN-007 | I | P1 | R1 |
| EC-031 | A bot or malicious user floods QR orders or service requests | Per-session and per-IP rate limits, staff approval for anomalous volume, and alerting | FR-QR-014, NFR-SEC-006 | S, P | P0 | R1 |
| EC-032 | An item is voided after the kitchen has started preparing it | Approval required (manager override); the KDS shows the void prominently; a change KOT is printed; the item is excluded from the check | FR-ORD-009, FR-KIT-005, FR-IAM-006 | I, E | P0 | R1 |
| EC-033 | Two tables are combined, then the group splits back | Combination and separation keep each order's original table and items; checks can be split by seat or by item | FR-DIN-005, FR-BIL-002 | I, E | P1 | R1 |
| EC-034 | A guest with an allergy note orders an item whose modifier contains that allergen | Allergen tags are shown before submission; the note and allergen are highlighted on the KDS and KOT | FR-CAT-008, FR-ORD-011, FR-KIT-002 | E | P0 | R1 |
| EC-035 | The order number sequence resets at business-day start while orders from the previous day are still open | Numbers are unique per branch + business day; open carried-over orders keep their original number and business-day reference | FR-ORD-016, FR-ORD-017 | U, I | P1 | R1 |
| EC-036 | A scheduled pre-order falls on a holiday or temporary closure | Slot validation rejects it at checkout; already-accepted orders affected by a new closure are flagged for staff contact | FR-ORD-018, FR-ONL-003, FR-ORG-003 | I | P1 | R2 |

## 3. Kitchen & fulfillment (EC-037 – EC-042)

| EC ID | Scenario | Expected behavior | Linked FR/NFR | Test level | Pri | Rel |
|---|---|---|---|---|---|---|
| EC-037 | An order has items for three stations and only one station has finished | Order kitchen status stays IN_PROGRESS/partial; expo shows which station is pending; the order is READY only when all non-voided items are READY | FR-ORD-023, FR-KIT-009 | U, I | P0 | R1 |
| EC-038 | A KDS screen crashes or loses power | Tickets live server-side/edge-side; on reboot the KDS reloads its station queue; affected stations fall back to KOT printing automatically | FR-KIT-006, FR-KIT-015 | O, H | P0 | R1 |
| EC-039 | A ticket is bumped by mistake | Recall restores it to IN_PROGRESS with its history; the waiter is notified if a "ready" notification was already sent | FR-KIT-004, FR-KIT-012 | I, E | P1 | R1 |
| EC-040 | A station's KOT printer runs out of paper mid-ticket | The edge agent detects the printer status/failure; the job is retried after the paper fault clears and printed in full with a "REPRINT" marker (marked, but not a counted reprint, BR-SYN-008); an alert appears on POS/KDS | FR-SYN-005, FR-INT-001 | H | P0 | R1 |
| EC-041 | Product routing points to a station that was deleted or has no device or printer | Publishing the catalog is blocked by validation; at runtime an unroutable item goes to a configured fallback station with an alert | FR-KIT-001, FR-CFG-006, FR-CAT-012 | U, I | P0 | R1 |
| EC-042 | A takeaway order is never collected | After the configured time it is flagged as late/uncollected; the payment policy applies (prepaid stays sold, food logged as waste) | FR-TKW-007, FR-INV-011 | I | P2 | R2 |

## 4. Billing, payments & cash (EC-043 – EC-055)

| EC ID | Scenario | Expected behavior | Linked FR/NFR | Test level | Pri | Rel |
|---|---|---|---|---|---|---|
| EC-043 | Two cashiers settle the same check at the same time | Version check on the check; the second payment is rejected if it would overpay; no double capture of cash | FR-ORD-019, FR-PAY-004, FR-PAY-008 | I, E | P0 | R1 |
| EC-044 | A split check leaves a 1-poisha rounding remainder | The deterministic allocation rule puts the remainder on a defined part (e.g. the first); split totals always equal the check total | FR-BIL-002, FR-PRC-011 | U | P0 | R1 |
| EC-045 | Cash rounding to the nearest taka on a VAT invoice | The invoice shows exact VAT and total; cash rounding to the nearest ৳1 is a separate "Rounding" line after the invoice total, outside the VAT base [Confirmed Q-155 · G-TAX] | FR-PRC-011, FR-BIL-005 | U | P0 | R1 |
| EC-046 | The gateway stays in PENDING or times out | Status shown as pending; the reconciliation job polls the provider; no second payment allowed for the same intent until the outcome is final; the guest/cashier can pick a different method only after cancelling the intent | FR-PAY-009, FR-PAY-006 | I, C | P0 | R2 |
| EC-047 | The gateway callback arrives before the browser redirect returns | The callback is authoritative; the redirect landing page reads the server state, which is already CAPTURED | FR-PAY-006, FR-PAY-008 | C, E | P0 | R2 |
| EC-048 | Callback amount or currency does not match the intent | The payment is not captured; it is marked for manual review; security event and alert | FR-PAY-008, NFR-REL-003 | C, S | P0 | R2 |
| EC-049 | A callback with an invalid signature or a replayed old callback | Rejected; logged as a security event; no state change | FR-PAY-008, NFR-SEC-006 | S, C | P0 | R2 |
| EC-050 | A refund is requested for more than the remaining refundable amount | Rejected; refundable amount = captured minus completed refunds per payment | FR-PAY-010 | U, I | P0 | R1 |
| EC-051 | An MFS payment is recorded with a transaction ID already used on another check | Duplicate warning blocks it unless a supervisor overrides with a reason (audited) | FR-PAY-007, FR-IAM-006 | I | P1 | R1 |
| EC-052 | Counted cash differs from expected at shift close | Variance is recorded by denomination; above the threshold the shift goes to PENDING_APPROVAL; manager approval with a reason | FR-CSH-005 | I, E | P0 | R1 |
| EC-053 | Someone tries to open the cash drawer without a sale | Requires permission (or override); every no-sale open is audited and shown in the shift report | FR-CSH-004, FR-AUD-001 | I | P0 | R1 |
| EC-054 | A reprint of an invoice is requested days later | The original immutable invoice is reproduced with a "COPY/REPRINT n" marker and its original totals/taxes even if prices or tax rates have changed since | FR-BIL-006, FR-BIL-009, FR-PRC-013 | I | P0 | R1 |
| EC-055 | A correction is needed after the invoice is issued | A credit note references the original invoice; no edit or delete of the issued invoice | FR-BIL-006, FR-AUD-001 | I | P0 | R1 |

## 5. Offline & synchronization (EC-056 – EC-063)

| EC ID | Scenario | Expected behavior | Linked FR/NFR | Test level | Pri | Rel |
|---|---|---|---|---|---|---|
| EC-056 | The edge agent machine is down while the cloud is reachable | Devices work directly with the cloud; KDS keeps receiving tickets; printing pauses with an alert and the queue drains on recovery, with no silent loss and no duplicates. No direct printing in R1 [Confirmed Q-201] | FR-SYN-013, FR-SYN-005 | O, H | P1 | R2 |
| EC-057 | Both the cloud and the edge agent are unreachable | Each device continues in device-local mode within guardrails (POS takes orders and cash and issues final invoice numbers from its own series; KDS cannot receive new tickets, so the POS shows tickets for manual handoff; no printing in R1 [Confirmed Q-266]); a clear banner shows | FR-SYN-002, FR-SYN-007, FR-SYN-013 | O | P1 | R2 |
| EC-058 | A device clock is wrong (skewed by hours) | Ordering uses server/edge sequence + client UUIDv7 only for identity, never for business-day assignment; business timestamps come from edge/server time; large skew raises a device warning | FR-SYN-008, FR-ORD-017 | O, U | P0 | R1 |
| EC-059 | The same offline command batch is replayed twice (retry after a partial upload) | The server dedupes by command ID/idempotency key; acknowledged commands are skipped; the result is identical | FR-SYN-003, FR-SYN-008, NFR-REL-002 | O, I | P0 | R1 |
| EC-060 | The catalog or prices changed in the cloud while the branch was offline | Offline orders keep the price snapshot they were taken with; replay revalidates and flags differences for review instead of silently re-pricing settled checks | FR-SYN-008, FR-SYN-010, FR-PRC-013 | O | P0 | R1 |
| EC-061 | A device exhausts its offline order-number range | The edge agent allocates a new block; if unavailable, the device uses an overflow prefix that is guaranteed unique; staff are warned before exhaustion. Invoice numbers are not affected: they come from the register's own invoice series (FR-SYN-006 AC-4..AC-6) | FR-SYN-006, FR-ORD-016 | O, U | P0 | R1 |
| EC-062 | The same table was modified offline on one device and online on another | Conflict detection on replay; non-financial conflicts are auto-merged by rule; financial or state conflicts go to the manager review queue | FR-SYN-009 | O | P0 | R1 |
| EC-063 | Maximum offline duration is exceeded | The manager is alerted before the limit is reached. At the limit, new orders are blocked until the device syncs or a manager extends the window (audited); open orders can still be completed and paid in cash; discounts above the offline limit and refunds stay blocked (FR-SYN-007 AC-3, BR-SYN-011) [CR-003] | FR-SYN-007, NFR-OFF-001 | O | P1 | R1 |

## 6. Tenancy, configuration & security (EC-064 – EC-070)

| EC ID | Scenario | Expected behavior | Linked FR/NFR | Test level | Pri | Rel |
|---|---|---|---|---|---|---|
| EC-064 | Subscription expires during service hours | No hard cut mid-service; grace or restricted mode starts at business-day close or after the configured grace period, whichever is defined | FR-PLT-007 | I | P0 | R1 |
| EC-065 | An entitlement limit is reached (e.g. max devices) while pairing a new device | Pairing is refused with a clear message; existing devices are unaffected | FR-PLT-006, FR-ORG-007 | I | P1 | R1 |
| EC-066 | A higher-level locked setting conflicts with a branch override | Lower-level override is rejected or ignored; the effective configuration view shows the locked source | FR-CFG-002, FR-CFG-003 | U | P1 | R1 |
| EC-067 | A device or session token is replayed from another device | Device-bound tokens fail binding checks; session revoked; security event logged | FR-IAM-008, NFR-SEC-006 | S | P0 | R1 |
| EC-068 | Platform support accesses tenant data without an active approval | Access denied; only time-boxed, tenant-approved access works, and the tenant sees it in the audit | FR-PLT-011, FR-AUD-006 | S, I | P0 | R1 |
| EC-069 | Staff PIN brute force on a shared device | Lockout after N failures; manager unlock; alert | FR-IAM-002, FR-IAM-007 | S | P0 | R1 |
| EC-070 | A deleted or deactivated staff user has an active session on a device | Session is invalidated on the next command; the device returns to PIN screen | FR-IAM-008, FR-IAM-013 | I | P1 | R1 |

## 7. Localization, time & hardware (EC-071 – EC-075)

| EC ID | Scenario | Expected behavior | Linked FR/NFR | Test level | Pri | Rel |
|---|---|---|---|---|---|---|
| EC-071 | A long Bangla product name on a 58 mm receipt or KOT | Text wraps at word boundaries with a Bengali-capable font or a bitmap rendering path; prices stay aligned; no clipped conjuncts | NFR-L10N-001, FR-CFG-009, FR-INT-001 | H, M | P1 | R1 |
| EC-072 | A business day crosses midnight (open 12:00–02:00) | Orders after midnight belong to the same business day until day close; reports use business day, not calendar date | FR-ORD-017, FR-CSH-008, FR-RPT-001 | U, I | P0 | R1 |
| EC-073 | Daylight-saving or timezone differences (future international tenants) | All storage is in UTC; the business day is computed in the branch timezone | FR-ORD-017, NFR-L10N-002 | U | P2 | R3 |
| EC-074 | The cash drawer does not open (cable or printer fault) | Payment stays recorded; the alert tells the cashier to open the drawer manually with a key; the event is logged | FR-INT-002, FR-CSH-004 | H | P1 | R1 |
| EC-075 | The kiosk payment terminal or gateway is unavailable | Kiosk offers only the remaining configured methods (e.g. pay at counter) or shows out-of-service; no order released to the kitchen unpaid when prepayment is required | FR-KSK-010, FR-PAY-013 | E, H | P0 | R2 |

## 8. Coverage summary

| Area | EC IDs | Count |
|---|---|---|
| Demo-plan carry-over | EC-001 – EC-026 | 26 |
| Ordering, QR, dining | EC-027 – EC-036 | 10 |
| Kitchen & fulfillment | EC-037 – EC-042 | 6 |
| Billing, payments, cash | EC-043 – EC-055 | 13 |
| Offline & sync | EC-056 – EC-063 | 8 |
| Tenancy, config, security | EC-064 – EC-070 | 7 |
| Localization, time, hardware | EC-071 – EC-075 | 5 |
| **Total** | | **75** |

R1 P0 edge cases must each have at least one automated test before R1 can pass stage 8 (Verify). Hardware-only cases (H) can be manual with a signed checklist.

## 9. Resolved items (2026-12-21)

| Tag | Item |
|---|---|
| [Confirmed Q-403] | QR approval escalation (EC-029): 2 min re-alert waiter → 4 min supervisor/manager devices and POS → 5 min guest message; configurable. |
| [Confirmed Q-404 · G-ACCT] | Business-day close (EC-019): settle, void or carry over with a manager reason; dine-in sessions across the cutoff carry over automatically; unpaid takeaway resolved or explicitly carried over; conflicts block close. |
| [Confirmed Q-405] | Price change during an open dine-in session (EC-012): price at each round's submission (line snapshot). |

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C22 EC-063 aligned to FR-SYN-007; EC-040 reprint marker | CR-003 / APR-007 |
| v1.2 | 2026-12-21 | CR-C26 EC-030 codes; CR-C35 EC-025 same 404; CR-C28 EC-017 write-off operation | CR-005 / APR-008 |
