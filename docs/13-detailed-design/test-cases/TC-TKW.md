# Test Cases — TKW (Takeaway & pickup)

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [test-cases README](README.md), [FR-TKW](../../04-requirements/functional/FR-TKW.md), [edge-cases](../../10-quality/edge-cases.md)

Execution fields for every row: Actual result: — · Status: Not run · Last run: —

Scope: the 6 R1 takeaway requirements.
- In R1, takeaway orders come from the POS and PHONE channels. KIOSK and ONLINE are R2.
- Pickup tasks are owned by the fulfillment part of the kitchen contract: `kit_listPickups`, `kit_collectPickup` and `kit_handOverEarly`.

### FR-TKW-001 — Takeaway orders from POS, phone, kiosk and online all use the common engine

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-TKW-001-01 | FR-TKW-001 AC-1 | none | POS and phone takeaway orders share one pickup queue ordered by promised time | Integration · E2E | Positive | `fx-open-service`; POS takeaway promised 13:30; PHONE takeaway (synthetic customer phone) promised 13:15 | 1. Submit both. 2. Open the pickup queue on POS and on expo. | Both listed with channel badges POS and PHONE; the phone order is first (13:15); `fulfillment.pickup.created` for each. | `ord_submitOrder` `fulfillment.pickup.created` `kit_listPickups` `kit_getExpoView` | P0 | S2 | To automate (integration, e2e) | CI · Test |
| TC-TKW-001-02 | FR-TKW-001 AC-2 | none | A dine-in-only product is rejected on a takeaway order with the item named | Integration | Negative | `fx-pilot`; "Sizzling platter" restricted to DINE_IN | 1. Submit a POS TAKEAWAY order with the platter and a Borhani. | 422 `FULFILLMENT_NOT_ALLOWED` naming the platter line; nothing is stored. | `ord_submitOrder` | P0 | S2 | To automate (integration) | CI |
| TC-TKW-001-03 | FR-TKW-001 AC-1 | none | Takeaway and dine-in orders go through the same intake, pricing and kitchen path | Integration | Equivalence | `fx-open-service`; the same cart as DINE_IN and as TAKEAWAY | 1. Submit both. 2. Compare the pricing and the tickets. | Same validation and line prices (except fulfillment-specific charges); tickets carry fulfillment TAKEAWAY or DINE_IN. | `ord_submitOrder` `prc_quote` `kitchen.ticket.created` | P0 | S3 | To automate (integration) | CI |

### FR-TKW-002 — Token/reference number and optional customer name/phone

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-TKW-002-01 | FR-TKW-002 AC-1 | none | Tokens are unique per branch and business day, including tokens made offline | Offline · Concurrency | Boundary | `fx-offline-branch`; two POS registers with order-number leases; token format `T-nnn` | 1. Create 20 takeaway orders across both registers offline. 2. Reconnect and create 5 online. 3. Close the day and open the next. | 1, 2: 25 distinct tokens; no collision after replay. 3: the sequence restarts on the new business day without clashing with an open order from the previous day. | `syn_allocateNumberLease` `ord_submitOrder` `syn_uploadCommands` `csh_openBusinessDay` | P0 | S1 | To automate (offline, race) | Test |
| TC-TKW-002-02 | FR-TKW-002 AC-2 | none | The token is printed on the receipt and the KOT | Hardware · Integration | Positive | `fx-open-service`; takeaway order T-047 | 1. Fire and settle it. 2. Inspect the KOT and the receipt. | Both show "T-047" prominently; the KOT print job carries the token. | `kit_pullPrintJobs` `bil_getInvoice` | P0 | S2 | To automate (integration) | Hardware lab |
| TC-TKW-002-03 | FR-TKW-002 | none | Customer name and phone are optional for POS takeaway | Integration | Equivalence | `fx-open-service` | 1. Submit a POS takeaway with no customer. 2. Submit one with name and a synthetic phone. | 1, 2: accepted; 2 stores the customer details with data-protection masking in lists. | `ord_submitOrder` `ord_getOrder` | P0 | S4 | To automate (integration) | CI |

### FR-TKW-003 — Pickup time ASAP or scheduled

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-TKW-003-01 | FR-TKW-003 AC-1 | none | A pickup time in the past or outside opening hours is rejected | Integration | Boundary | `fx-open-service`; branch opens 12:00–23:00; now 14:00 | 1. Submit SCHEDULED_PICKUP for 13:59. 2. For 23:01. 3. For 14:30 and for 23:00. | 1, 2: rejected (400 `VALIDATION_FAILED` on promisedAt; no specific code in the contract yet: CR candidate from D-08). 3: accepted. | `ord_submitOrder` `org_getOperatingHours` | P1 | S3 | To automate (integration) | CI |
| TC-TKW-003-02 | FR-TKW-003 AC-2 | none | The promised time is shown on the queue and printed on the KOT | E2E · Hardware | Positive | `fx-open-service`; scheduled pickup for 18:30 | 1. Submit; staff fire it manually. 2. Check the queue and the KOT. | Queue and KOT show "Pickup 18:30". | `kit_listPickups` `ord_fireItems` `kit_pullPrintJobs` | P1 | S3 | To automate (e2e) | Test · Hardware lab |

### FR-TKW-004 — Packaging instructions and charges

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-TKW-004-01 | FR-TKW-004 AC-1 | none | A per-order packaging charge appears on takeaway checks only | Integration | Equivalence | `fx-open-service`; PACKAGING ৳10 per order for TAKEAWAY | 1. Generate a check for a takeaway order. 2. Generate one for a dine-in order. | 1: a packaging line of ৳10.00. 2: none. | `prc_createChargeRule` `bil_generateCheck` `bil_getCheck` | P1 | S3 | To automate (integration) | CI |
| TC-TKW-004-02 | FR-TKW-004 AC-2 | none | Packaging follows the taxability configured in pricing | Unit · Integration | Decision table | Packaging rule with and without a tax category | 1. Price a takeaway check under both. | VAT on packaging only when the rule has a tax category; the invoice shows the packaging as a CHARGE line in the VAT base only then. | `prc_updateChargeRule` `prc_quote` | P1 | S2 | To automate (unit, integration) | CI |
| TC-TKW-004-03 | FR-TKW-004 | none | The packing note prints on the packing slip | Hardware · Integration | Positive | `fx-open-service`; takeaway with packingNote "separate sauces" | 1. Fire and print. | The note appears on the packing slip and on the pickup task. | `ord_submitOrder` `kit_getPickup` `kit_pullPrintJobs` | P1 | S4 | To automate (integration) | Hardware lab |

### FR-TKW-006 — Collection verification and "collected" status

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-TKW-006-01 | FR-TKW-006 AC-1 | none | Handing over an unpaid pay-on-collection order opens checkout first | Integration · E2E | Negative | `fx-open-service`; PHONE takeaway, PAY_ON_COLLECTION, READY, unpaid | 1. Mark it collected through the API. 2. Start handover on POS. | 1: 409 `PICKUP_PAYMENT_REQUIRED`. 2: POS opens checkout; after payment the order is COLLECTED, then FULFILLED → CLOSED. | `kit_collectPickup` `pay_recordPayment` `fulfillment.pickup.collected` `ordering.order.closed` | P0 | S1 | To automate (integration, e2e) | CI · Test |
| TC-TKW-006-02 | FR-TKW-006 AC-2 | none | Handing over before READY needs confirmation and is audited | Integration | State transition | `fx-open-service`; paid takeaway with one item still PREPARING; SUPERVISOR has `fulfillment.pickup.early_handover` | 1. Collect it. 2. Hand over early with a reason after "hand over early?" | 1: 409 `PICKUP_NOT_READY`. 2: COLLECTED; audit entry with user, reason and time. | `kit_collectPickup` `kit_handOverEarly` `aud_listAuditEntries` | P0 | S2 | To automate (integration) | CI |
| TC-TKW-006-03 | FR-TKW-006 AC-3 | none | A second collect is rejected and says who collected and when | Integration · Concurrency | Negative | `fx-open-service`; order collected by cashier C1 at 13:20 | 1. Cashier C2 collects the same order. 2. Two collects race on another order. | 1: 409 `PICKUP_ALREADY_COLLECTED` naming C1 and 13:20. 2: one succeeds, the other gets the same error; one `fulfillment.pickup.collected`. | `kit_collectPickup` `fulfillment.pickup.collected` | P0 | S2 | To automate (integration, race) | CI |
| TC-TKW-006-04 | FR-TKW-006 | none | Handover is found by token, phone or order number and must match | Integration | Equivalence | `fx-open-service`; takeaway T-047 with synthetic phone | 1. Search by T-047, by phone and by order number. 2. Collect giving a non-matching token. 3. Collect a CANCELLED pickup. | 1: the same pickup each time. 2: 422 `PICKUP_VERIFICATION_FAILED`. 3: 409 `PICKUP_NOT_COLLECTABLE`. | `kit_listPickups` `kit_collectPickup` | P0 | S3 | To automate (integration) | CI |
| TC-TKW-006-05 | FR-TKW-006 AC-1 | none | Collection works in LAN_ONLY and replays once | Offline | Positive | `fx-offline-branch`; paid READY takeaway | 1. Collect it on POS. 2. Reconnect. | Collected locally; the cloud has one collect and the order CLOSED; no conflict case. | `kit_collectPickup` `syn_uploadCommands` `fulfillment.pickup.collected` | P0 | S2 | To automate (offline) | Test |

### FR-TKW-008 — Prepaid vs pay-on-collection policy per channel

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-TKW-008-01 | FR-TKW-008 AC-1 | none | Under PREPAID_BEFORE_FIRE nothing fires until the check is paid | Integration | State transition | `fx-open-service`; branch switched POS takeaway to PREPAID_BEFORE_FIRE | 1. Submit a POS takeaway. 2. Pay it in full. | 1: accepted, items not fired, no ticket. 2: check PAID, then items fire and tickets are created. | `ord_submitOrder` `pay_recordPayment` `billing.check.paid` `ordering.item.fired` | P0 | S1 | To automate (integration) | CI |
| TC-TKW-008-02 | FR-TKW-008 AC-2 | none | Under PAY_ON_COLLECTION items fire on acceptance and the order stays unpaid until collection | Integration | State transition | `fx-open-service`; PHONE default PAY_ON_COLLECTION | 1. Submit a phone takeaway. 2. Read the order before collection. | 1: items fire on acceptance; tickets created. 2: payment status UNPAID until collection. | `ord_submitOrder` `ordering.item.fired` `ord_getOrder` | P0 | S1 | To automate (integration) | CI |
| TC-TKW-008-03 | FR-TKW-008 AC-1 AC-2 | none | Channel defaults and the override permission follow the policy table | Unit · Integration | Decision table | Settings per channel POS, PHONE (R1 defaults PAY_ON_COLLECTION, Q-107); SUPERVISOR with `fulfillment.pickup.override_payment_timing` | 1. Evaluate fire timing per channel and setting. 2. SUPERVISOR releases a prepaid order before payment. | 1: matches the policy table. 2: the order fires; audit entry with the override reason. | `ord_submitOrder` `cfg_getEffectiveConfig` `ord_fireItems` `aud_listAuditEntries` | P0 | S2 | To automate (unit, integration) | CI |
