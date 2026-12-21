# Wireframes — Ops KDS and EXPO modes

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [ux README](../README.md), [screen inventory](../../../09-ui-ux/app-and-screen-inventory.md), [screen-flows](../screen-flows.md)

**Platform.** KDS and EXPO are the `ops` PWA in modes KDS and EXPO. The target is a 10–13" Android 12+ tablet in landscape, or a 15–22" display with an Android box, running Chrome in kiosk mode (inventory §1).

**Visual style.** Density is `kds`: 18 px base text, bump targets ≥ 56 px, readable from about 2 m. The **dark theme** is the default: background `#0f172a`, text `#ffffff`. Aging colours ([design-system §2.3](../../../09-ui-ux/design-system.md)):

| Aging state | Colour |
|---|---|
| Normal | `#93c5fd` |
| Warning | `#facc15` |
| Late | `#f87171` |
| Ready | `#4ade80` |

**Device and sessions.**
- The device is paired to one **station** (KDS) or to the branch expo (EXPO). Its configuration comes from `kit_getKdsConfig`.
- Staff sign in with a PIN (as SCR-POS-002) when the branch requires named bumps. Otherwise bumps are attributed to the device.

**Connectivity.** Tickets arrive by realtime: the cloud room `t:b:st`, or the agent's local fan-out in LAN_ONLY ([sync §9.2](../../sync/offline-sync-protocol.md#92-local-realtime-fan-out)).

**Scenario data.** The examples follow [workflow 12](../../../05-workflows/12-table-05-cross-channel-scenario.md): Grill and Bar stations, Table 05.

---

## SCR-KDS-001 — Station queue

| | |
|---|---|
| App · density | ops KDS · kds (10–13" landscape, dark) |
| Roles · permissions | KITCHEN_STAFF, BARTENDER · `kitchen.ticket.view`, `kitchen.ticket.bump`, `kitchen.ticket.reprint` |
| FRs | FR-KIT-002, FR-KIT-003, FR-KIT-010, FR-KIT-005, FR-KIT-006, FR-KIT-007, FR-KIT-011, FR-KIT-015, FR-WTR-003 |
| Edge cases | EC-006, EC-032, EC-034, EC-038 |
| Entry | Device start (paired as KDS for a station); bottom tab "Queue" |
| Exits | SCR-KDS-002 (Recall tab); SCR-KDS-003 (Sold out tab, manager) |

```text
┌──────────────────────────────────────────────────────────────────────┐
│ GRILL · 6 open   ● ONLINE   19:24        [Queue][Recall][86][⋮]      │ [1]
├────────────────┬────────────────┬────────────────┬───────────────────┤
│ T05  QR   #1042│ T07 STAFF #1043│ TOKEN A17 TAKE │ T02 QR    #1045   │ [2]
│ Guest A  04:12 │ Rahim     06:40│ AWAY      12:05│ Nadia     01:10   │ [3]
│────────────────│────────────────│────────────────│───────────────────│
│ 2 Chicken      │ 1 Beef Tehari  │ 3 Fries        │ ~~1 Burger~~ VOID │ [4]
│   Burger  S1 S2│ ⚠ PEANUT       │                │  [ Acknowledge ]  │ [5]
│   NO ONION     │ 2 Fries   READY│                │ 1 Grilled Chicken │
│   + Extra chs  │                │                │                   │
│   "well done"  │                │                │                   │
│ [ ✓ item ]     │ [ ✓ item ]     │ [ ✓ item ]     │                   │
│────────────────│────────────────│────────────────│───────────────────│
│ [  BUMP  ▶ ]   │ [  BUMP  ▶ ]   │ [  BUMP  ▶ ]   │ [  BUMP  ▶ ]      │ [6]
└────────────────┴────────────────┴────────────────┴───────────────────┘
  card border = aging colour (normal / warning ≥ 10 min / late ≥ 15 min)
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Header | Station name, open count, connection badge, clock. ⋮ opens printer status, reprint and sign out. | `kit_getKdsConfig` · `sync.agent.mode_changed` |
| 2 | Ticket header | Table ("T05") or token, channel badge (QR, STAFF, TAKEAWAY), order number (FR-KIT-002 AC-2), round or course label. REPRINT or RECALLED markers when they apply. | `kit_listTickets` · `kitchen.ticket.created`, `kitchen.ticket.recalled` |
| 3 | Timer | Elapsed time from ticket creation. It keeps running offline on the device clock (AC-4). The card border shows the aging colour from `kitchen.ticket_aging_thresholds_min` (FR-KIT-010); a changed threshold applies on the next sync (AC-2). | `kit_getKdsConfig` · `org.station.changed` |
| 4 | Item lines | Quantity, name, seat and course. Modifiers are listed, and negative modifiers ("NO ONION") are styled differently (FR-KIT-002 AC-1). The note is in quotes. An allergen shows a ⚠ marker with its name (AC-3, EC-034). Only fired courses appear (FR-KIT-007). | `kit_getTicket` · `kitchen.ticket.changed` |
| 5 | Change / void | A modified or voided item is struck through with VOID or CHANGED and needs [Acknowledge]. Voided items are excluded from "all ready" (FR-KIT-005). | `kit_acknowledgeChanges` · `kitchen.ticket.change_acknowledged`, `ordering.item.voided` |
| 6 | Bump | Item bump: ✓ marks one item READY, and the ticket stays IN_PROGRESS (FR-KIT-003 AC-1). Ticket bump: all items READY, the ticket becomes DONE and leaves the queue (AC-2). A repeated bump is idempotent (AC-3). | `kit_bumpTicket`, `kit_bumpTicketItem` · `kitchen.item.started`, `kitchen.item.readied`, `kitchen.ticket.bumped` |
| 7 | Reprint (⋮) | Reprints the KOT, labelled REPRINT and audited (FR-KIT-006 AC-3) | `kit_reprintTicket` |

| State | Behaviour |
|---|---|
| Loading | Column skeletons; tickets already cached render immediately |
| Empty | "No open tickets" in large, low-contrast text; a clock stays visible |
| Error | Bump rejected (for example `KITCHEN_TICKET_CANCELLED`): the card flashes and shows the reason; a refresh follows |
| Offline | LAN_ONLY: tickets arrive from the edge agent within the LAN target and bumps go through the agent (FR-KIT-015 AC-1). After reconnect there are no duplicate tickets (EC-006, FR-KIT-011). DEVICE_ONLY: a red "Disconnected — use handwritten tickets" banner; bumping works only on cached tickets (`kit_bumpTicket` is `device`); new tickets need the agent (AC-3). |
| No permission | Without `kitchen.ticket.bump` the bump buttons are disabled with "View only" (FR-KIT-003 AC-4); reprint is hidden without `kitchen.ticket.reprint` |
| Agent down, cloud up | Tickets keep arriving from the cloud; a "Printer service offline" alert shows; queued KOTs print once the agent recovers (AC-4) |
| Printer alert | A failed KOT shows a yellow strip "KOT not printed — Grill printer" with a link to the print queue (FR-KIT-006 AC-2) |

- Readability: item text 20–24 px bold, modifiers 18 px. Status never relies on colour alone: VOID, READY and RECALLED are words.
- Long Bangla item names wrap onto 2 lines; the ticket grows vertically, and columns scroll horizontally when full.
- Motion: a new ticket pulses for at most 1 s, with an optional chime (design-system §7).
- A KDS that crashes reloads its cached queue on restart; KOT printing continues independently (EC-038).

## SCR-KDS-002 — Recall & history

| | |
|---|---|
| App · density | ops KDS · kds |
| Roles · permissions | KITCHEN_STAFF · `kitchen.ticket.view`, `kitchen.ticket.recall` |
| FRs | FR-KIT-004, FR-KIT-012 |
| Edge cases | EC-039 |
| Entry | "Recall" tab on SCR-KDS-001 |
| Exits | SCR-KDS-001 (after recall, the ticket is back in the queue) |

```text
┌──────────────────────────────────────────────────────────────────────┐
│ GRILL · Recently bumped (last 15 min)                [Queue][Recall] │
├──────────────────────────────────────────────────────────────────────┤
│ 19:21  T05 #1042  2 Chicken Burger · 2 Fries   bumped by Karim  [↺]  │ [1]
│ 19:18  A16 #1039  1 Grilled Chicken            bumped by Karim  [↺]  │
│ 19:05  T03 #1031  3 Kebab        (recall window passed)   ░░░        │ [2]
│ ···                                                                  │
└──────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | History row | Bumped tickets of this station, newest first, with time, order and who bumped. [↺] recalls: the ticket reappears with its original elapsed time and a RECALLED marker (FR-KIT-004 AC-1). Items already SERVED stay SERVED (AC-2). | `kit_listTickets`, `kit_recallTicket` · `kitchen.ticket.bumped`, `kitchen.ticket.recalled` |
| 2 | Expired row | After `kitchen.recall_window_minutes` the recall action is unavailable (AC-3) | `kit_getKdsConfig` |

| State | Behaviour |
|---|---|
| Loading | Row skeletons |
| Empty | "Nothing bumped in the last 15 minutes" |
| Error | `KITCHEN_TICKET_RECALL_WINDOW_EXPIRED` or `KITCHEN_TICKET_NOT_RECALLABLE`: the row greys out with the reason |
| Offline | `kit_recallTicket` is `lan`: it works through the agent in LAN_ONLY and is disabled in DEVICE_ONLY with "Needs branch connection" |
| No permission | The [↺] button is hidden without `kitchen.ticket.recall` |

- A recall after a mistaken bump also cancels the pending "ready" notification to the waiter, so the waiter sees the items as not ready again (EC-039, FR-KIT-012).
- Accessibility: [↺] has the label "Recall ticket <number>".

## SCR-KDS-003 — Sold-out quick toggle

| | |
|---|---|
| App · density | ops KDS · kds |
| Roles · permissions | KITCHEN_MANAGER (and KITCHEN_STAFF / BARTENDER where the tenant grants it) · `catalog.availability.toggle_sold_out` |
| FRs | FR-CAT-010 |
| Edge cases | EC-010 |
| Entry | "86" tab on SCR-KDS-001 |
| Exits | SCR-KDS-001 |

```text
┌──────────────────────────────────────────────────────────────────────┐
│ 86 · Sold out              ⌕ Search item                [Queue][86]  │ [1]
├──────────────────────────────────────────────────────────────────────┤
│ Beef Tehari / বিফ তেহারি          [ SOLD OUT ■ ]   since 19:02 Karim │ [2]
│ Chicken Burger / চিকেন বার্গার    [ Available □ ]                    │
│ Mutton Kacchi / মাটন কাচ্চি       [ SOLD OUT ■ ]   auto-reset ✓      │ [3]
│ ···                                                                  │
└──────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Search | Filters this station's items in the device catalog | `cat_getDeviceCatalog` |
| 2 | Toggle | Marks sold out or available. QR, POS and waiter menus update within 5 s online (FR-CAT-010 AC-1) and over the LAN in LAN_ONLY (AC-3). | `cat_setSoldOut`, `cat_listSoldOut` · `catalog.availability.changed` |
| 3 | Auto-reset | Shows when the item returns automatically at business-day close (AC-2) | `cat_listSoldOut` |

| State | Behaviour |
|---|---|
| Loading | List skeleton |
| Empty | "No items routed to this station" |
| Error | The toggle reverts and shows "Not saved" with the error code |
| Offline | `cat_setSoldOut` is `lan`. In DEVICE_ONLY the change is local only, with a banner "Only this screen knows. Tell the floor." |
| No permission | Without `catalog.availability.toggle_sold_out` the tab is hidden (FR-CAT-010 AC-4) |

- Accessibility: the toggles are switches with the state as text ("Sold out" / "Available").

## SCR-EXP-001 — Expo board

| | |
|---|---|
| App · density | ops EXPO · kds (landscape display, dark) |
| Roles · permissions | EXPO, KITCHEN_MANAGER · `kitchen.ticket.view`, `kitchen.item.mark_served` |
| FRs | FR-KIT-009, FR-KIT-012, FR-KIT-001, FR-ORD-023, FR-WTR-007 |
| Edge cases | EC-037, EC-041 |
| Entry | Device start in EXPO mode |
| Exits | Order detail drawer (same screen) |

```text
┌──────────────────────────────────────────────────────────────────────┐
│ EXPO · Gulshan   ● ONLINE   19:26     Filter: (•)All ( )Dine ( )Take │ [1]
├──────────────────────┬──────────────────────┬────────────────────────┤
│ T05 #1042  06:40     │ T07 #1043  09:10     │ A17 TAKEAWAY  12:05    │ [2]
│ PARTIALLY READY 2/3  │ READY ✓              │ PREPARING              │
│ Grill  ✓ DONE        │ Grill ✓  Bar ✓       │ Grill  … 1/3           │ [3]
│ Bar    … PREPARING   │                      │                        │
│                      │ [ Served ✓ ]         │                        │ [4]
├──────────────────────┴──────────────────────┴────────────────────────┤
│ ⚠ Station TANDOOR unmonitored (no KDS, no printer)                   │ [5]
└──────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Header / filter | All, dine-in or takeaway; the connection badge | `kit_getExpoView` |
| 2 | Order card | One card per order across stations, with the derived kitchen status (partially ready, ready) and the oldest-item timer | `kit_getExpoView` · `kitchen.ticket.created`, `kitchen.ticket.bumped`, `kitchen.item.readied` |
| 3 | Station rows | Status per station. The order is READY only when every station is done; `kitchen.order.readied` is published once (FR-KIT-009 AC-1, AC-2, EC-037). | `kit_getExpoView` · `kitchen.order.readied` |
| 4 | Served | Marks the order's ready items SERVED; dine-in cards then leave the board | `ord_serveItems` · `ordering.item.served`, `ordering.order.served` |
| 5 | Station warning | A station with no active KDS and no printer is shown as unmonitored (FR-KIT-001 AC-4, EC-041) | `kit_getExpoView` · `org.station.changed` |

| State | Behaviour |
|---|---|
| Loading | Card skeletons |
| Empty | "Nothing in the kitchen" |
| Error | Refresh failed: a banner with [Retry]; the cards keep their last state, marked stale |
| Offline | LAN_ONLY: the board is fed by the agent's fan-out; `ord_serveItems` is `lan`. DEVICE_ONLY: the "Disconnected" banner and a frozen board marked "Updated X ago". |
| No permission | [Served] is hidden without `kitchen.item.mark_served` |

- The waiter is called automatically: the ready notification goes to the assigned waiter and escalates to the supervisor after `kitchen.ready_escalation_minutes` (FR-KIT-012).
- **Design gap (W3-2):** the inventory lists "call waiter" on the expo board, but the contract has no manual page-waiter operation. R1 relies on the automatic ready notification and its escalation. Proposal: keep it automatic in R1 and record a CR candidate for a manual "re-page" (`ntf` command) if the pilot asks for it.

## SCR-EXP-002 — Packing view

| | |
|---|---|
| App · density | ops EXPO · kds (or a POS tablet at the packing counter) |
| Roles · permissions | PACKER · `fulfillment.pickup.view`, `fulfillment.pickup.collect`, `fulfillment.pickup.early_handover` |
| FRs | FR-TKW-004, FR-TKW-006, FR-TKW-001, FR-TKW-002, FR-TKW-003 |
| Edge cases | none |
| Entry | EXPO device in packing layout; "Packing" tab |
| Exits | SCR-POS-013 (the cashier completes payment at collection when the order is unpaid) |

```text
┌──────────────────────────────────────────────────────────────────────┐
│ PACKING · Takeaway & phone           sort: promised time ▾           │ [1]
├──────────────────────────────┬───────────────────────────────────────┤
│ A17 · Promised 19:35 · PAID  │ A18 · Promised 19:40 · PAY ON COLLECT │ [2]
│ Customer: Tania · 017XX…     │                                       │
│ [■] 3 Fries                  │ [ ] 2 Chicken Burger                  │ [3]
│ [■] 2 Chicken Burger         │ [ ] 2 Lemon Soda                      │
│ [ ] 2 Lemon Soda (Bar ✓)     │ Packaging: 1 box · ৳10                │ [4]
│ Packaging: 2 boxes · ৳10     │                                       │
│ Note: "extra sauce"          │                                       │
│ [ Handed over ✓ ]            │ [ Hand over early… ]                  │ [5]
└──────────────────────────────┴───────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Queue | Takeaway and phone orders from every source, sorted by promised time (FR-TKW-001 AC-1, FR-TKW-003 AC-2) | `kit_listPickups` · `fulfillment.pickup.created`, `fulfillment.pickup.readied` |
| 2 | Card header | Token, promised time, payment state, and the optional customer name with a masked phone (FR-TKW-002) | `kit_getPickup` |
| 3 | Bag checklist | Per-line tick list while packing. It is a local aid and is not stored. | UI-only |
| 4 | Packaging | Packaging instructions and the charge line (FR-TKW-004) | `kit_getPickup` |
| 5 | Hand over | Marks the order COLLECTED. If the order is not READY, "Hand over early?" needs a reason and is audited (FR-TKW-006 AC-2). An unpaid pay-on-collection order goes to the POS checkout first (AC-1). | `kit_collectPickup`, `kit_handOverEarly` · `fulfillment.pickup.collected` |

| State | Behaviour |
|---|---|
| Loading | Card skeletons |
| Empty | "No takeaway orders waiting" |
| Error | `PICKUP_ALREADY_COLLECTED`: "Collected by Nusrat at 19:36" (AC-3). `PICKUP_PAYMENT_REQUIRED`: "Send to cashier for payment". `PICKUP_NOT_READY`: the early hand-over dialog opens. |
| Offline | `kit_collectPickup` and `kit_handOverEarly` are `lan`: they work in LAN_ONLY and are disabled in DEVICE_ONLY |
| No permission | Hand-over buttons are hidden without `fulfillment.pickup.collect`; early hand-over needs `fulfillment.pickup.early_handover` or a manager approval |

- **Design note (W3-3):** the bag checklist is UI-only. A persisted packing state is not required by any R1 FR.
- Phone numbers are masked except the last 3 digits (privacy, Q-159).

## Not in R1

| ID | Screen | Release |
|---|---|---|
| SCR-KDS-004 | All-day counts | R2 |
| SCR-ODS-001 | Customer order display | R2 |
