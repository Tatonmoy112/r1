# 02 — Waiter Table Service

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [FR-WTR](../04-requirements/functional/FR-WTR.md), [FR-DIN](../04-requirements/functional/FR-DIN.md), [FR-KIT](../04-requirements/functional/FR-KIT.md), [state-machines](../06-domain-model/state-machines.md#order-item-preparation)

## Purpose
Waiters seat guests, take orders at the table with seats and courses, control course firing, react to kitchen and guest events, and move parties between tables. The pilot client is casual dining (D4 **[Confirmed]**), so this is the core R1 flow.

## Actors
HOST or WAITER · WAITER · KITCHEN_STAFF / BARTENDER / EXPO · SUPERVISOR (approvals) · guests.

## Preconditions
- The waiter is signed in on a registered device (Android PWA) with a PIN (FR-WTR-012, FR-IAM-002).
- Sections and tables are assigned (FR-WTR-001). The business day is OPEN.

## Trigger
A party arrives and is seated.

## Main flow

```mermaid
sequenceDiagram
  autonumber
  actor W as Waiter app
  participant API
  participant ORD as Ordering
  participant PRC as Pricing
  participant OB as Outbox/Worker
  participant KIT as Kitchen
  participant KDS as KDS (grill / bar)
  participant RT as Realtime

  W->>API: OpenSession(table 12, guests 4)
  API->>ORD: session OPEN, table OCCUPIED
  W->>API: SubmitOrder(items with seat no. and course - starters fire, mains HOLD)
  API->>ORD: validate + price
  ORD->>PRC: calculate
  ORD-->>API: ACCEPTED (staff order auto-accepts)
  OB->>KIT: item.fired (starters, drinks)
  KIT-->>KDS: tickets per station
  KDS->>API: bump READY (starters)
  RT-->>W: starters ready
  W->>API: MarkServed(starters)
  W->>API: FireCourse(mains)
  OB->>KIT: item.fired (mains)
  KIT-->>KDS: main tickets NEW
  KDS->>API: bump READY
  RT-->>W: mains ready
  W->>API: MarkServed(mains)
```

### Steps
1. **Floor view:** the waiter sees their section with live table states (FR-DIN-001).
2. **Open session:** the waiter selects the table(s) and enters the guest count. The session opens and the table becomes OCCUPIED (FR-WTR-002, FR-DIN-002).
3. **Take order:** for each item the waiter sets the seat number, course (default from the product, FR-CAT-016), modifiers and notes (allergy notes are highlighted) (FR-WTR-003, FR-ORD-011, FR-ORD-012).
4. **Send with hold/fire:** drinks and starters fire immediately and mains are HELD (FR-WTR-004, FR-ORD-007). Staff orders auto-accept (configurable).
5. Kitchen routes items: drinks go to the bar, starters and mains to their stations. Tickets show seat, course, table and elapsed time (FR-KIT-001, 002).
6. The KDS bumps items READY. The waiter receives a "food ready" notification (FR-WTR-005, FR-KIT-012).
7. The waiter serves and marks items SERVED (FR-WTR-007).
8. **Fire next course** when the table is ready. Held mains move to FIRED and appear on the KDS (FR-KIT-007).
9. **Notifications** throughout: service requests from QR guests, QR orders waiting for approval, ready items (FR-WTR-005, 006).
10. **Additional rounds** use the same steps and join the same session (FR-ORD-006).
11. **Bill:** the waiter requests or prints the pre-bill and splits it if needed (FR-WTR-009). By default the waiter takes the bill folder to the cashier, who settles it on the POS; waiter payment capture is off unless the tenant enables it (FR-WTR-010, [Confirmed Q-210]) → [workflow 06](06-split-bill-and-payment.md).
12. After settlement the session closes, the table becomes CLEANING, and the waiter or host marks it clean → AVAILABLE.

## Alternative flows

| ID | Condition | Behavior |
|---|---|---|
| A1 | Party moves table | `TransferSession` to an AVAILABLE table: orders, checks and guest tokens move with the session, and the old table becomes CLEANING (FR-DIN-004, FR-WTR-008) |
| A2 | Tables combined for a large party | Session spans tables via SessionTable; all combined tables show OCCUPIED (FR-DIN-005) |
| A3 | Two unrelated parties at one large shared table | Two sessions on the same table; QR scan asks which party to join (only if both sessions allow QR) [Open Q-257] |
| A4 | Waiter shift ends | `ReassignWaiter` moves the section or session to another waiter; history keeps both (FR-DIN-006) |
| A5 | Guest changes order after firing | Void the fired item (needs approval if preparation started) and add the new item → [workflow 07](07-refund-void-cancel.md) |
| A6 | Rush on a delayed table | Supervisor flags the ticket as priority (R2, FR-KIT-008) |
| A7 | Waiter approves a QR order with an item the guest shouldn't have (e.g. allergy concern) | Waiter rejects the specific order with a reason and re-enters a corrected order |

## Failure points & recovery

| Point | Failure | Recovery |
|---|---|---|
| Send | Waiter loses Wi-Fi mid-send | Command queued in the device outbox; resent with the same idempotency key on reconnect; UI shows "pending sync" (FR-SYN-003) |
| Send | Internet down, LAN up | Command goes to the edge agent; KDS receives it over the LAN; cloud sync later (FR-WTR-011, [workflow 09](09-offline-and-resync.md)) |
| Concurrent edit | Waiter and cashier edit the same order | Version check fails for the second actor, who sees the latest state and retries (FR-ORD-019) |
| Ready notification missed | Device asleep | Ready state is persistent on the floor view and expo; KDS escalates aged ready items (FR-KIT-010) |
| Device lost | Phone stolen | Manager revokes the device; un-synced commands are flagged for review (FR-ORG-009) |

## Postconditions
All items are SERVED or VOIDED, every void has its reason and approver, courses fired in the order the waiter chose, and session history shows each actor.

## Requirements covered
FR-WTR-001…FR-WTR-012, FR-DIN-001…FR-DIN-007, FR-ORD-006, FR-ORD-007, FR-ORD-011, FR-ORD-012, FR-ORD-019, FR-KIT-001, FR-KIT-002, FR-KIT-007, FR-KIT-012, FR-CAT-016, FR-SYN-003.

## Open points
- [Open Q-257] Do shared tables with multiple independent parties need QR support in R1, or are they waiter-only?
