# Test Cases — WTR (Waiter app, ops WAITER mode)

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [test-cases README](README.md), [FR-WTR](../../04-requirements/functional/FR-WTR.md), [edge-cases](../../10-quality/edge-cases.md), [workflow 02](../../05-workflows/02-waiter-table-service.md)

Execution fields for every row: Actual result: — · Status: Not run · Last run: —

Device: Android 12+ phone, 6", current Chrome, installed PWA (NFR-COMP-001).

### FR-WTR-001 — Assigned sections/tables view
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-WTR-001-01 | FR-WTR-001 AC-1 | none | The default filter is "My tables" and "All tables" can be toggled | E2E | Positive | `fx-open-service`; waiter W1 assigned to section A (T1–T6) | 1. Sign in as W1. 2. Toggle "All tables". | Step 1: only T1–T6; step 2: all 12 tables | `ord_getFloor` · `ord_listSessions` | P0 | S3 | To automate (e2e) | Test |
| TC-WTR-001-02 | FR-WTR-001 AC-2 | none | Table cards show state, guests, elapsed time, unbilled amount and alerts | E2E | Positive | T2 OCCUPIED 4 guests 35 min, ৳1,240 unbilled, 1 READY item, 1 open service request | 1. Look at T2's card. | State OCCUPIED (text and icon), 4 guests, 35 min, ৳1,240, ready and request badges | `ord_getFloor` · `kitchen.item.readied` · `dining.service_request.raised` | P0 | S2 | To automate (e2e) | Test |

### FR-WTR-002 — Open session with guest count
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-WTR-002-01 | FR-WTR-002 AC-1 | none | Opening a session sets OPEN with the waiter assigned, enables QR ordering and shows the PIN when enabled | Integration | Positive | `fx-open-service`; T8 AVAILABLE; `qr.session_pin_enabled` on | 1. W1 opens T8 with 3 guests. 2. Guest scans T8's QR. | Session OPEN, waiter W1, PIN shown on the phone; `dining.session.opened`; the guest can order after entering the PIN | `ord_openSession` · `ord_startGuestSession` · `dining.session.opened` | P0 | S2 | To automate (integration) | CI |
| TC-WTR-002-02 | FR-WTR-002 AC-1 | none | Opening an occupied table needs share confirmation | Integration | Negative | T2 already OPEN | 1. Open T2 without share confirmation. | 409 `TABLE_OCCUPIED` | `ord_openSession` | P0 | S3 | To automate (integration) | CI |

### FR-WTR-003 — Take orders with seats, courses and notes
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-WTR-003-01 | FR-WTR-003 AC-1 | none | Items carry seat, course (default from product) and note | Integration | Positive | T8 with 3 guests | 1. Add "Chicken Soup" (default course Starter) to seat 1 with note "less salt". 2. Add an item to seat 4. | Step 1: stored with seat 1, course Starter, note; step 2: 422 `INVALID_SEAT` | `ord_submitOrder` · `ord_updateItem` | P0 | S2 | To automate (integration) | CI |
| TC-WTR-003-02 | FR-WTR-003 AC-2 | none | Allergen notes are highlighted on the KDS | E2E | Positive | Item with allergen tag "nuts" and note "nut allergy" | 1. Send the item. 2. Look at the KDS ticket. | Ticket shows the allergen with icon and highlighted text (not colour only) | `ord_fireItems` · `kitchen.ticket.created` | P0 | S1 | To automate (e2e) | Test |
| TC-WTR-003-03 | FR-WTR-003 AC-3 | none | Waiters request discounts; a supervisor or manager approves before it applies | Security | Negative | W1 holds `pricing.discount.request` only; SUPERVISOR PIN | 1. W1 applies 10 % directly via the API. 2. W1 requests 10 % with reason. 3. Supervisor approves by PIN on W1's phone. | Step 1: 403 `PERMISSION_DENIED`; step 3: discount applied with requester W1 and approver; `ordering.item.discounted` | `ord_applyItemDiscount` · `iam_createApproval` · `ordering.item.discounted` · `iam.approval.recorded` | P0 | S1 | To automate (security) | CI |

### FR-WTR-004 — Send, hold and fire courses
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-WTR-004-01 | FR-WTR-004 AC-1 | none | Send fires non-held items; held courses show Fire; firing creates tickets | Integration | State transition | Order with Starters and Mains; Mains held | 1. Send. 2. Fire Mains. | Step 1: Starters fired, tickets created, Mains HELD with a Fire button; step 2: Mains tickets created; `ordering.item.held`, `ordering.item.fired`, `kitchen.ticket.created` | `ord_submitOrder` · `ord_holdItems` · `ord_fireItems` · `ordering.item.held` · `ordering.item.fired` · `kitchen.ticket.created` | P0 | S1 | To automate (integration) | CI |
| TC-WTR-004-02 | FR-WTR-004 AC-1 | none | Firing the same course twice creates tickets once | Idempotency | Negative | Held Mains | 1. Tap Fire twice quickly. 2. Replay the command. | One set of tickets per station; replay returns the original response | `ord_fireItems` · `kitchen.ticket.created` | P0 | S1 | To automate (idem) | CI |

### FR-WTR-005 — Notifications: food ready, service requests, QR orders awaiting approval
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-WTR-005-01 | FR-WTR-005 AC-1 | none | Ready, service-request and QR-approval alerts arrive within NFR-PERF-003 with sound and vibration and are listed in the inbox | Performance | Positive | `fx-open-service`; W1 phone foreground | 1. Bump an item ready for T2. 2. Guest raises "Water" on T3. 3. Guest submits a QR order on T4. | Each alert ≤ 2 s p95 online with sound and vibration; inbox lists 3 entries | `ntf_listMyNotifications` · `kitchen.item.readied` · `dining.service_request.raised` · `ordering.order.submitted` · `notifications.notification.created` | P0 | S2 | To automate (perf) | Test |
| TC-WTR-005-02 | FR-WTR-005 AC-2 | none | Acknowledging an alert updates its source | Integration | State transition | Open service request on T3 | 1. Acknowledge the alert. | Service request ACKNOWLEDGED; `dining.service_request.acknowledged`; `notifications.notification.acknowledged` | `ntf_acknowledgeNotification` · `ord_acknowledgeServiceRequest` · `dining.service_request.acknowledged` · `notifications.notification.acknowledged` | P0 | S2 | To automate (integration) | CI |
| TC-WTR-005-03 | FR-WTR-005 AC-3 | none | During a shift the app keeps the screen awake and alerts in-app | Hardware | Positive | Reference waiter phone; screen timeout 30 s | 1. Leave the app idle 10 min. 2. Trigger an alert. | Screen stays on (Wake Lock active); alert plays sound and vibration | `ntf_listMyNotifications` | P0 | S2 | Manual by design | Hardware lab |
| TC-WTR-005-04 | FR-WTR-005 AC-4 | none | An overdue QR approval re-alerts the assigned waiter at 2 minutes | Integration | Boundary | QR order awaiting approval; clock control | 1. Wait 1 min 59 s. 2. Wait to 2 min 1 s. | No escalation at 1:59; re-alert at 2:00; `ordering.order.escalated`, `notifications.notification.escalated` | `ordering.order.escalated` · `notifications.notification.escalated` | P0 | S2 | To automate (integration) | CI |

### FR-WTR-006 — Approve/reject QR orders
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-WTR-006-01 | FR-WTR-006 AC-1 | none | Approve makes the order ACCEPTED and fires per course rules; reject needs a reason shown to the guest | E2E | Positive | Two QR orders pending on T4 and T5 | 1. Approve T4's order. 2. Reject T5's order without a reason. 3. Reject with reason "Kitchen closing". | T4 ACCEPTED and fired; step 2: 400 `VALIDATION_FAILED`; step 3: REJECTED and the guest sees the reason's customer message; `ordering.order.accepted`, `ordering.order.rejected` | `ord_acceptOrder` · `ord_rejectOrder` · `ordering.order.accepted` · `ordering.order.rejected` | P0 | S1 | To automate (e2e) | Test |
| TC-WTR-006-02 | FR-WTR-006 AC-2 | none | Two waiters acting on the same order: the first wins | Concurrency | Negative | Pending QR order; W1 and W2 | 1. W1 and W2 approve in parallel. | One ACCEPTED; the other gets 409 `ORDER_ACCEPTANCE_NOT_PENDING` and the UI shows "already handled by W1" | `ord_acceptOrder` | P0 | S2 | To automate (race) | CI |

### FR-WTR-007 — Mark items served
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-WTR-007-01 | FR-WTR-007 AC-1 AC-2 | none | READY items become SERVED per item or per round with the served time recorded | Integration | State transition | Round with 3 READY items and 1 PREPARING | 1. Serve one item. 2. Serve the round. | Step 1: one SERVED with time; step 2: the other 2 READY items SERVED, the PREPARING item unchanged; `ordering.item.served` | `ord_serveItems` · `ordering.item.served` · `ordering.order.served` | P1 | S3 | To automate (integration) | CI |

### FR-WTR-008 — Transfer/merge tables
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-WTR-008-01 | FR-WTR-008 AC-1 | none | Transfer a session and combine tables per FR-DIN-004/005 | Integration | Positive | T2 OPEN; T9 AVAILABLE; T10, T11 combinable on the same floor | 1. Transfer T2 to T9. 2. Combine T10 and T11. | T9 holds the session, T2 CLEANING, KDS tickets show T9; `dining.session.transferred`; combine gives one session on both tables, `dining.session.tables_changed` | `ord_transferSession` · `ord_combineTables` · `dining.session.transferred` · `dining.session.tables_changed` | P1 | S2 | To automate (integration) | CI |
| TC-WTR-008-02 | FR-WTR-008 AC-2 | none | QR tokens of the old table no longer order into the moved session | Security | Negative | Guest on T2 with a guest session before the transfer | 1. Transfer T2 to T9. 2. Guest submits an order from the T2 page. | The order is refused (`SESSION_CLOSED` or `SESSION_NOT_OPEN` for T2); nothing is added to the session on T9 | `ord_transferSession` · `ord_submitGuestOrder` | P1 | S1 | To automate (security) | CI |
| TC-WTR-008-03 | FR-WTR-008 AC-1 | none | Moving items between orders is refused across branches and for billed items | Integration | Negative | Item on a check with captured payment | 1. Transfer the item to another table's order. | 409 `ITEM_BILLED` | `ord_transferItems` | P1 | S3 | To automate (integration) | CI |

### FR-WTR-009 — Request/print bill and split bill
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-WTR-009-01 | FR-WTR-009 AC-1 | none | The waiter requests the bill, generates and splits the check and prints the pre-bill | E2E | Positive | T5 with seats 1–2 | 1. Request bill. 2. Generate the check. 3. Split by seat. 4. Print pre-bills. | Session BILL_REQUESTED; 2 checks; 2 pre-bills; `dining.session.bill_requested`, `billing.check.split` | `ord_requestBill` · `bil_generateCheck` · `bil_splitCheck` · `bil_printPreBill` · `dining.session.bill_requested` | P0 | S2 | To automate (e2e) | Test |
| TC-WTR-009-02 | FR-WTR-009 AC-2 | none | Pre-bill goes to the section printer through the edge agent | Hardware | Positive | Section A printer configured; printer emulator and one physical 80 mm printer | 1. Print a pre-bill for a section-A table. | Job routed to the section-A printer via the agent; printed legibly with Bangla raster | `bil_printPreBill` · `kit_pullPrintJobs` · `billing.receipt.printed` | P0 | S3 | Manual by design | Hardware lab |

### FR-WTR-010 — Collect payment if permitted (cash/MFS record)
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-WTR-010-01 | FR-WTR-010 AC-1 | none | Without `payments.payment.capture` the pay button is hidden and the server rejects payment | Security | Negative | Pilot config: `payments.waiter_capture_enabled` off | 1. Open T5's bill on the waiter app. 2. Call payment capture directly. | No pay button; 403 `PERMISSION_DENIED` | `pay_recordPayment` | P1 | S1 | To automate (security) | CI |
| TC-WTR-010-02 | FR-WTR-010 AC-2 | none | With the pilot default the app shows "Bill sent to cashier" | E2E | Positive | Pilot config | 1. Finish the bill flow on the waiter app. | Message "Bill sent to cashier"; the check appears in the POS queue | `ord_requestBill` · `bil_listChecks` | P1 | S3 | To automate (e2e) | Test |

### FR-WTR-011 — Works offline over the LAN via the edge agent
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-WTR-011-01 | FR-WTR-011 AC-1 | none | In LAN_ONLY waiter orders reach the KDS and printers and an offline banner shows | Offline | Positive | `fx-offline-branch` | 1. Take and send an order on T3. | Offline banner; ticket on the KDS ≤ 1 s p95; KOT printed; command queued for the cloud | `ord_submitOrder` · `ord_fireItems` · `kitchen.ticket.created` | P0 | S1 | To automate (offline) | Test |
| TC-WTR-011-02 | FR-WTR-011 AC-2 | none | QR features are unavailable to guests while offline and the waiter app says so | Offline | Negative | `fx-offline-branch`; guest scans a QR | 1. Guest scans. 2. Look at the waiter app. | Guest sees the unavailable page; waiter app shows "QR ordering unavailable: offline" | `ord_startGuestSession` · `sync.agent.mode_changed` | P0 | S2 | To automate (offline) | Test |

### FR-WTR-012 — Runs as installable PWA on Android phones/tablets
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-WTR-012-01 | FR-WTR-012 AC-1 | none | The PWA installs from the browser and registers via pairing code | Hardware | Positive | New Android 12 phone; pairing code from admin | 1. Open the ops URL, install. 2. Enter the pairing code; choose WAITER mode. | App installed on the home screen; device ACTIVE; `org.device.paired` | `org_issuePairingCode` · `org_pairDevice` · `org.device.paired` | P0 | S2 | Manual by design | Hardware lab |
| TC-WTR-012-02 | FR-WTR-012 AC-2 | none | Runs on the supported Android/Chrome versions | Hardware | Equivalence | Android 12, 13, 14 phones (6"+), current Chrome; one Android 11 phone | 1. Run the waiter smoke suite on each. | Pass on 12–14; Android 11 shows an unsupported-device notice | UI-only | P0 | S2 | Manual by design | Hardware lab |
| TC-WTR-012-03 | FR-WTR-012 AC-3 | none | Backgrounding does not lose unsent orders | Offline | Negative | Order with 3 unsent items | 1. Switch to another app for 10 min (OS may kill the tab). 2. Return. | The 3 unsent items are restored from local storage; sending works | `ord_submitOrder` | P0 | S1 | To automate (offline) | Test |
