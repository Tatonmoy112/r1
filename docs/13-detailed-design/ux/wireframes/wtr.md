# Wireframes — Ops WAITER mode

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [ux README](../README.md), [screen inventory](../../../09-ui-ux/app-and-screen-inventory.md), [screen-flows](../screen-flows.md)

**Platform.** The waiter app is the `ops` PWA in mode WAITER. It runs on Android 12+ phones of 6" or larger, in portrait, with `touch` density (targets ≥ 48 px) (FR-WTR-012). It is installed from the browser and registered with a pairing code (SCR-POS-001 flow, FR-ORG-007).

**Offline.** The app works over the branch LAN through the edge agent (FR-WTR-011). The connectivity rules come from the [offline-sync protocol §1](../../sync/offline-sync-protocol.md#1-connectivity-modes), and each action follows its operation's `x-offline` flag.

**Status bar.** Every screen carries the same top bar ([design-system §5](../../../09-ui-ux/design-system.md)):
- the connection badge: ONLINE · LAN_ONLY · DEVICE_ONLY · "Syncing (n)";
- the unread-alert bell;
- the signed-in staff name.

**Scenario data.** The examples follow [workflow 12](../../../05-workflows/12-table-05-cross-channel-scenario.md): Table 05, waiter Rahim.

**Wake lock.** While a shift is active, the app keeps the screen awake (Screen Wake Lock API) and plays alert sound and vibration (FR-WTR-005 AC-3).

---

## SCR-WTR-001 — PIN sign-in

| | |
|---|---|
| App · density | ops WAITER · touch (6" portrait) |
| Roles · permissions | WAITER, HOST, SUPERVISOR · `waiter.app.access`; device credential (`device`) |
| FRs | FR-IAM-002, FR-IAM-008, FR-WTR-012 |
| Edge cases | none |
| Entry | App start on a paired device; auto-lock after idle; "Switch user" in the menu |
| Exits | SCR-WTR-002 (success); SCR-WTR-010 (status link) |

```text
┌──────────────────────────────┐
│ ● LAN_ONLY      Branch Gulshan│ [1]
├──────────────────────────────┤
│  Who is signing in?           │
│ ┌──────┐┌──────┐┌──────┐     │ [2]
│ │Rahim ││Nadia ││Karim │ ··· │
│ └──────┘└──────┘└──────┘     │
│  PIN for Rahim                │
│        ● ● ○ ○                │ [3]
│ ┌────┐┌────┐┌────┐            │
│ │ 1  ││ 2  ││ 3  │            │ [4]
│ ├────┤├────┤├────┤            │
│ │ 4  ││ 5  ││ 6  │            │
│ ├────┤├────┤├────┤            │
│ │ 7  ││ 8  ││ 9  │            │
│ ├────┤├────┤├────┤            │
│ │ ⌫  ││ 0  ││ ✓  │            │
│ └────┘└────┘└────┘            │
│  [ EN | বাংলা ]               │ [5]
└──────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Status bar | Connection mode and branch name. Tapping it opens SCR-WTR-010. | UI-only (local health checks) |
| 2 | Staff tiles | Staff allowed on this device: display name and avatar initial. The list is cached for offline use. | `iam_listDeviceStaff` |
| 3 | PIN dots | 4–6 digits. Digits are never displayed. | UI-only |
| 4 | Keypad | Large keys. On ✓ the app starts a device user session. Offline, the PIN is verified against the cached verifier ([sync §2.1](../../sync/offline-sync-protocol.md#21-device-indexeddb-packagesoffline-fr-syn-001-br-syn-001002)). | `iam_startDeviceUserSession` |
| 5 | Language toggle | Switches UI language; the preference is kept per staff member. | UI-only |

| State | Behaviour |
|---|---|
| Loading | Skeleton tiles while the staff list loads |
| Empty | "No staff assigned to this device. Ask your manager." with a link to SCR-WTR-010 |
| Error | Wrong PIN: shake plus "PIN not correct". After the lockout threshold, the tile is locked with a countdown (FR-IAM-002). |
| Offline | LAN_ONLY and DEVICE_ONLY: sign-in works against cached verifiers (`iam_startDeviceUserSession` is `device`). Past the offline deadline the verifiers expire and sign-in shows "Offline too long, connect to continue" ([sync §7](../../sync/offline-sync-protocol.md#7-offline-guardrails-fr-syn-007-br-syn-010011-ec-063)). |
| No permission | Staff without `waiter.app.access` do not appear in the tile list |
| Revoked device | When the device is revoked, a full-screen "Device removed" message is shown and the app wipes after the final outbox upload (FR-ORG-009, CR-C02) |

- Bangla: names may be in Bangla script; tiles wrap names onto 2 lines.
- Accessibility: keypad keys at least 64 px; each key has an `aria-label`; no time-out while typing.
- On auto-lock, unsent drafts stay on the device (FR-WTR-012 AC-3).

## SCR-WTR-002 — My tables

| | |
|---|---|
| App · density | ops WAITER · touch |
| Roles · permissions | WAITER, SUPERVISOR · `ordering.order.view`, `dining.session.open_close` |
| FRs | FR-WTR-001, FR-DIN-001, FR-DIN-006, FR-WTR-005 |
| Edge cases | EC-028 |
| Entry | After sign-in; bottom-nav "Tables" |
| Exits | SCR-WTR-003 (tap AVAILABLE table); SCR-WTR-004 (tap OCCUPIED/BILL_REQUESTED table); SCR-WTR-006 (bell); SCR-WTR-010 (status badge) |

```text
┌──────────────────────────────┐
│ ● ONLINE   🔔3   Rahim ▾      │
├──────────────────────────────┤
│ (•) My tables  ( ) All tables │ [1]
│ Floor ▾ Ground   Zone ▾ All   │ [2]
├──────────────────────────────┤
│ ┌───────────┐ ┌───────────┐  │
│ │ T05  OCCUP│ │ T06 AVAIL │  │ [3]
│ │ 👥4  42m  │ │           │  │
│ │ ৳1,370    │ │           │  │
│ │ 🍽2 ready │ │           │  │ [4]
│ │ 🔔 water  │ │           │  │
│ └───────────┘ └───────────┘  │
│ ┌───────────┐ ┌───────────┐  │
│ │ T07 BILL_ │ │ T08 CLEAN │  │
│ │ REQUESTED │ │ ING  [✓]  │  │ [5]
│ └───────────┘ └───────────┘  │
│ ···                           │
├──────────────────────────────┤
│ Tables | Alerts(3) | Menu ⋮   │ [6]
└──────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Filter | "My tables" (default, FR-DIN-006 assignment) or "All tables" (FR-WTR-001 AC-1) | `ord_getFloor`, `ord_listSessions` |
| 2 | Floor / zone select | Filters the grid. The last choice is kept per device. | `ord_getFloor` |
| 3 | Table card | Shows state (canonical, with label and colour), guest count, elapsed time and unbilled amount (FR-WTR-001 AC-2). Two sessions on a shared table show as two stacked chips (FR-DIN-005). | `ord_getFloor` · `dining.session.opened`, `dining.session.updated`, `dining.session.closed`, `dining.session.transferred`, `dining.session.tables_changed`, `dining.session.bill_requested`, `dining.table.state_changed`, `billing.check.updated` |
| 4 | Alert chips | Ready items, open service requests and QR rounds awaiting approval, each with an icon and a count | `ord_listServiceRequests` · `kitchen.item.readied`, `dining.service_request.raised`, `dining.service_request.acknowledged`, `ordering.order.submitted`, `ordering.order.accepted` |
| 5 | Mark clean | On a CLEANING table, sets it to AVAILABLE (FR-DIN-007 AC-3) | `ord_setTableState` · `dining.table.state_changed` |
| 6 | Bottom nav | Tables · Alerts (badge) · Menu (sign out, switch user, status, language) | `iam_endDeviceUserSession` |

| State | Behaviour |
|---|---|
| Loading | Grid of skeleton cards |
| Empty | "No tables assigned to you." with an [All tables] button |
| Error | Inline banner "Could not load the floor" plus [Retry] and the error code |
| Offline | LAN_ONLY: the floor comes from the edge-agent mirror and live updates continue over the LAN. DEVICE_ONLY: the cached floor shows the banner "Updated X ago". Table states changed by other devices are not visible until reconnect. Mark clean is `lan`, so it is disabled in DEVICE_ONLY with "Needs branch connection". |
| No permission | A user scoped to another branch never sees it (FR-DIN-001 AC-4). Without `dining.session.open_close`, AVAILABLE tables are not tappable. |
| Stale data | After reconnect, "Updated X ago" shows until `ord_getFloor` refreshes |
| Conflict | A table with two OPEN sessions created offline shows a `SESSION_CONFLICT` marker; only a manager resolves it (EC-028, sync §6 row 10) |

- Status never relies on colour alone: each card shows the state word and an icon ([design-system §2.3](../../../09-ui-ux/design-system.md)).
- Money is shown in whole taka with ৳ and tabular figures.
- Bangla: table names may be long ("বারান্দা ৩"); the card truncates with an ellipsis and shows the full name on long press.

## SCR-WTR-003 — Open session

| | |
|---|---|
| App · density | ops WAITER · touch (bottom sheet) |
| Roles · permissions | WAITER, HOST · `dining.session.open_close` |
| FRs | FR-WTR-002, FR-DIN-002, FR-DIN-005, FR-QR-004, FR-QR-005 |
| Edge cases | EC-028 |
| Entry | Tap an AVAILABLE table on SCR-WTR-002 |
| Exits | SCR-WTR-004 (opened); SCR-WTR-002 (cancel) |

```text
┌──────────────────────────────┐
│ Open table T05             ✕ │
├──────────────────────────────┤
│ Guests                        │
│  [ − ]     4      [ + ]       │ [1]
│ Tables                        │
│  [■] T05  [ ] T06 (combinable)│ [2]
│ Waiter  Rahim ▾               │ [3]
│ ┌──────────────────────────┐ │
│ │ QR ordering: ON           │ │ [4]
│ │ Session PIN:  4 7 2 9     │ │
│ └──────────────────────────┘ │
│ [ Open and take order ]       │ [5]
│ [ Open only ]                 │
└──────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Guest count | Stepper from 1 to the table capacity plus 50 %. Above capacity it warns but allows. | UI-only |
| 2 | Tables | Adds combinable neighbours (FR-DIN-005). OUT_OF_SERVICE tables are disabled (FR-DIN-001 AC-3). | `ord_getFloor` |
| 3 | Waiter | Defaults to the section waiter. A SUPERVISOR may pick another. | `iam_listDeviceStaff` |
| 4 | QR info | Shows whether QR ordering is enabled for the table and, when `qr.session_pin_enabled`, the session PIN to tell guests (FR-WTR-002 AC-1, FR-QR-005) | `ord_getSession` |
| 5 | Open | Opens the session with a client UUIDv7. A shared table needs the explicit "share table" confirmation (FR-DIN-002 AC-2). | `ord_openSession` · `dining.session.opened` |

| State | Behaviour |
|---|---|
| Loading | The button shows a spinner (action under 1 s); the sheet stays open |
| Empty | Not applicable: the sheet always has the tapped table |
| Error | `TABLE_OCCUPIED`: "Table 5 was just opened by Nadia" with [View session] (EC-028). `TABLE_SESSION_LIMIT`: "This table already has 2 sessions". `TABLE_OUT_OF_SERVICE`: the table is disabled. |
| Offline | `ord_openSession` is `device`. In LAN_ONLY it opens through the agent. In DEVICE_ONLY it opens locally and shows the `--status-special` "not synced" marker. A clash on replay becomes `SESSION_CONFLICT` (sync §6 row 10). QR ordering is unavailable offline, so the QR box reads "Guests cannot order by QR right now" (FR-WTR-011 AC-2). |
| No permission | Without `dining.session.open_close` the sheet is not reachable |

- Auto-open: under the default `dining.qr_auto_open_session` a guest's first QR round can also open the session (FR-DIN-002 AC-5). The waiter then sees the table become OCCUPIED with an approval alert, without using this sheet.
- Accessibility: the stepper buttons have labels "Fewer guests" and "More guests"; the PIN is announced digit by digit.

## SCR-WTR-004 — Table session

| | |
|---|---|
| App · density | ops WAITER · touch |
| Roles · permissions | WAITER, SUPERVISOR · `ordering.order.view`, `kitchen.item.mark_served`, `ordering.order.accept`, `ordering.order.fire`, `ordering.order.void_item`, `dining.session.open_close`, `dining.session.cancel` |
| FRs | FR-WTR-007, FR-DIN-003, FR-WTR-006, FR-WTR-004, FR-ORD-005, FR-ORD-009, FR-ORD-019, FR-ORD-022, FR-DIN-007, FR-QR-006 |
| Edge cases | EC-009, EC-027, EC-029, EC-032 |
| Entry | Tap an OCCUPIED or BILL_REQUESTED table; tap a table-related alert |
| Exits | SCR-WTR-005 (+ Add items); SCR-WTR-007 (Move); SCR-WTR-008 (Bill); SCR-WTR-002 (back) |

```text
┌──────────────────────────────┐
│ ◀ T05 · 👥4 · 42m   Rahim  ⋮ │ [1]
├──────────────────────────────┤
│ ┌ Awaiting approval ───────┐ │
│ │ QR · Guest A · 19:00 ⏱2m │ │ [2]
│ │ 2× Chicken Burger  ৳500  │ │
│ │ [ Reject… ]  [ Accept ]  │ │
│ └──────────────────────────┘ │
│ Round 1 · QR · Guest B        │ [3]
│  4× Lemon Soda  Bar   READY  │ [4]
│      [ Served ✓ ]             │
│ Round 2 · Staff · Rahim       │
│  2× French Fries Grill PREP. │
│  Mains (held)   [ Fire ]      │ [5]
│ ···                           │
├──────────────────────────────┤
│ Unbilled ৳1,370               │
│ [+ Add items] [Move] [Bill]   │ [6]
└──────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Header | Table, guests, elapsed time, waiter. ⋮ opens: edit guest count, cancel empty session (with reason, FR-DIN-007 AC-4), close session, reassign waiter (SUPERVISOR). | `ord_getSession`, `ord_updateSession`, `ord_cancelSession`, `ord_closeSession`, `ord_reassignSessionWaiter` · `dining.session.updated`, `dining.session.cancelled`, `dining.session.closed`, `dining.session.waiter_reassigned` |
| 2 | Approval card | QR rounds in SUBMITTED, oldest first, with a waiting timer. Accept fires non-held items. Reject needs a reason from the reason list; the guest sees the reason (FR-WTR-006 AC-1). If someone else acted first, the card shows "Already handled by Nadia" (AC-2). | `ord_acceptOrder`, `ord_rejectOrder` · `ordering.order.submitted`, `ordering.order.accepted`, `ordering.order.rejected`, `ordering.order.escalated` |
| 3 | Rounds | All rounds of the session from QR, waiter and POS, with source shown (FR-DIN-003 AC-1, FR-QR-006 AC-2) | `ord_listOrders`, `ord_getOrder` · `ordering.order.submitted`, `ordering.item.added`, `ordering.item.updated`, `ordering.item.removed` |
| 4 | Item row | Quantity, name, modifiers, seat, station, status. "Served" moves READY to SERVED per item, or per round with "Serve all ready" (FR-WTR-007). Swipe to void: before firing no approval is needed; after preparation starts a manager PIN and reason are needed (FR-ORD-009, EC-032). | `ord_serveItems`, `ord_voidItem`, `iam_createApproval` · `kitchen.item.started`, `kitchen.item.readied`, `ordering.item.served`, `ordering.item.voided` |
| 5 | Course fire | Held courses show [Fire] (FR-WTR-004) | `ord_fireItems` · `ordering.item.fired` |
| 6 | Action bar | Unbilled total; add items; move/merge; bill | `ord_getSession` · `billing.check.updated` |

| State | Behaviour |
|---|---|
| Loading | Skeleton rounds; header from the cached floor |
| Empty | "No orders yet" with [Add items] and the QR hint "Guests can scan the table QR to order" |
| Error | `VERSION_CONFLICT`: "This order changed. Showing the latest." The screen reloads with the new data and nothing is applied (FR-ORD-019, EC-009). `ORDER_ACCEPTANCE_NOT_PENDING`: "Already handled". `SESSION_HAS_BALANCE` on close: "৳200 still unpaid" (FR-DIN-007 AC-2). |
| Offline | LAN_ONLY: serve, fire, void and session changes go through the agent (`lan`/`device`). Accept and reject are `online-only`, but QR ordering is cloud-only, so no QR round can be waiting (FR-QR-017 AC-4). DEVICE_ONLY: fire and void are queued; with `offline.require_agent_for_kitchen` the app warns "Kitchen not reachable, tell the kitchen manually". Serve and close are disabled with "Needs branch connection". |
| No permission | Without `ordering.order.accept` the approval card is read-only ("Waiting for staff"). The void swipe is hidden without `ordering.order.void_item`. Above-limit actions open the approval PIN pad (FR-IAM-006). |
| Approval needed | Void after preparation (`ordering.order.void_item_prepared`) opens the manager PIN pad; the approval token is sent as `X-Approval-Token` |
| Bill requested | A yellow BILL_REQUESTED banner. A new round reverts the session to OPEN and flags unbilled items (FR-BIL-010 AC-2). |

- Allergen notes and modifiers in red text with an allergen icon, as on the KDS (FR-WTR-003 AC-2).
- Two guests' rounds that arrive at the same moment both appear (EC-027, FR-ORD-019 AC-2).
- Accessibility: swipe actions also exist as buttons in the item's long-press menu.

## SCR-WTR-005 — Take order

| | |
|---|---|
| App · density | ops WAITER · touch |
| Roles · permissions | WAITER, SUPERVISOR · `ordering.order.create`, `ordering.order.edit_unsent`, `ordering.order.fire`, `pricing.discount.request` |
| FRs | FR-WTR-003, FR-WTR-004, FR-ORD-006, FR-ORD-007, FR-ORD-011, FR-ORD-012, FR-ORD-002, FR-ORD-003, FR-CAT-010, FR-CAT-016 |
| Edge cases | EC-001, EC-010, EC-034 |
| Entry | "+ Add items" on SCR-WTR-004; "Open and take order" on SCR-WTR-003 |
| Exits | SCR-WTR-004 (after Send / Hold); back keeps the draft |

```text
┌──────────────────────────────┐
│ ◀ T05 · New round      🛒 3  │
├──────────────────────────────┤
│ ⌕ Search menu / মেনু খুঁজুন  │ [1]
│ Starters│Mains│Rice│Drinks ▸ │ [2]
├──────────────────────────────┤
│ Chicken Burger        ৳250   │ [3]
│ চিকেন বার্গার        [ + ]   │
│ Beef Tehari           ৳320   │
│ বিফ তেহারি   SOLD OUT  ░░░   │
│ ···                           │
├──────────────────────────────┤
│ Cart (3)                 ▴    │ [4]
│ 2× Chicken Burger  S1 S2  ৳500│
│    No onion · "well done"     │
│ 1× Lemon Soda  S3  Drinks ৳90 │
│ Course: Mains (held) ▾        │ [5]
├──────────────────────────────┤
│ [Hold]            [Send ▶]    │ [6]
└──────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Search | Searches EN and BN names on the cached catalog; works offline | `cat_getDeviceCatalog` |
| 2 | Category tabs | From the published menu that is active now (schedule) | `cat_getDeviceCatalog` · `catalog.version.published` |
| 3 | Product row | Bilingual name, price, tags (veg, spicy, allergen). Sold-out items are greyed with a label and cannot be added (FR-CAT-010). Tapping opens the modifier sheet: required groups are highlighted until satisfied. | `cat_getDeviceCatalog`, `cat_listSoldOut` · `catalog.availability.changed` |
| 4 | Cart | Lines with seat chips (S1–S4), course, note (max length per contract) and modifiers. Line actions: change quantity, remove (unsent only), request discount. | `prc_quote` (preview; computed locally offline) |
| 5 | Course | Defaults from the product's course (FR-CAT-016). Courses marked held are not fired on Send. | `cat_listCourses` |
| 6 | Send / Hold | Send creates or extends the order with a client order ID and an Idempotency-Key; a double tap sends once (FR-ORD-002). Non-held items are fired (FR-WTR-004). Hold keeps everything unfired. | `ord_submitOrder`, `ord_addItems`, `ord_holdItems`, `ord_fireItems` · `ordering.order.submitted`, `ordering.item.fired`, `ordering.item.held` |
| 7 | Discount request | The waiter requests a discount with a reason. A SUPERVISOR or BRANCH_MANAGER approves with a PIN on this device; the approval token is then used to apply it (FR-WTR-003 AC-3). | `iam_createApproval`, `ord_applyItemDiscount` · `ordering.item.discounted` |

| State | Behaviour |
|---|---|
| Loading | Category skeleton; the cart stays usable |
| Empty | Empty cart: "Add items to start a round"; Send disabled |
| Error | `ITEM_UNAVAILABLE`: the named line is marked red, "Sold out just now", and the rest of the cart is kept (EC-010). `MODIFIER_REQUIRED`: the sheet reopens with the group highlighted. `ORDER_PRICE_CHANGED`: the server price is shown with the reason. `NOTE_TOO_LONG` and `INVALID_SEAT` show inline. `SESSION_BILL_REQUESTED`: per `dining.allow_order_after_bill_request`. |
| Offline | `ord_submitOrder`, `ord_addItems` and `ord_fireItems` are `device`, so ordering continues in LAN_ONLY (tickets reach KDS through the agent, FR-WTR-011 AC-1) and in DEVICE_ONLY (queued, "Kitchen not reachable" warning). Discounts are capped at `offline.max_discount_percent` even with a manager PIN. After the offline deadline, Send is blocked until a manager extends the window (sync §7). |
| No permission | Without `ordering.order.create` the screen is not reachable. The discount action is hidden without `pricing.discount.request`. |
| Sold out | Changes from KDS or POS arrive within 5 s online, or over the LAN (FR-CAT-010 AC-1, AC-3) |

- Allergen tags stay visible on the cart line; a note that names an allergen in a selected modifier shows a warning chip (EC-034).
- Bangla: product names wrap onto 2 lines; the price column is fixed width.
- Accessibility: [+] buttons have the label "Add <product>"; the cart sheet traps focus while open.

## SCR-WTR-006 — Notifications

| | |
|---|---|
| App · density | ops WAITER · touch |
| Roles · permissions | WAITER, SUPERVISOR · `authenticated` (own notifications), `dining.service_request.handle`, `ordering.order.accept` |
| FRs | FR-WTR-005, FR-WTR-006, FR-NTF-001, FR-QR-017, FR-DIN-008, FR-DIN-009, FR-KIT-012 |
| Edge cases | EC-029 |
| Entry | Bell or bottom-nav "Alerts"; heads-up toast with sound/vibration |
| Exits | SCR-WTR-004 (tap an alert); stays on the list after acknowledge |

```text
┌──────────────────────────────┐
│ Alerts                  ⋮    │
│ (•)Open 4 ( )Done            │ [1]
├──────────────────────────────┤
│ ⚠ QR order waiting 2m · T07  │ [2]
│   Re-alert · Guest round 1    │
│   [ Open ]                    │
│ 🍽 Ready · T05 · 2× Fries     │ [3]
│   Grill · 1m                  │
│   [ Ack ]  [ Served ]         │
│ 🔔 Water · T05 · 40s          │ [4]
│   [ On my way ]  [ Done ]     │
│ ···                           │
└──────────────────────────────┘
  ┌───────────── toast ────────┐
  │ 🔔 T05 Call waiter  [Ack]  │ [5]
  └────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Filter | Open vs done; the badge count equals open alerts | `ntf_listMyNotifications` · `notifications.notification.created`, `notifications.notification.acknowledged` |
| 2 | QR approval alert | Rounds waiting for acceptance. Re-alerted at 2 min; the supervisor and POS are alerted at 4 min; the guest message appears at 5 min (`qr.approval_escalation`, FR-QR-017 AC-1). Open goes to the approval card on SCR-WTR-004. | `ord_acceptOrder`, `ord_rejectOrder` · `ordering.order.escalated`, `notifications.notification.escalated` |
| 3 | Ready alert | Items or orders ready at a station. Ack stops escalation (FR-KIT-012 AC-2); Served marks them SERVED. | `ntf_acknowledgeNotification`, `ord_serveItems` · `kitchen.item.readied`, `kitchen.order.readied` |
| 4 | Service request | "On my way" acknowledges, so the guest sees it (FR-DIN-009); "Done" resolves. Response times are stored. | `ord_acknowledgeServiceRequest`, `ord_resolveServiceRequest` · `dining.service_request.raised`, `dining.service_request.escalated`, `dining.service_request.acknowledged`, `dining.service_request.resolved` |
| 5 | Heads-up toast | Shown on any screen with sound and vibration (configurable). Acknowledging on one device clears it on the user's other devices (FR-NTF-001 AC-2). | `ntf_acknowledgeNotification`, `ntf_dismissNotification` |

| State | Behaviour |
|---|---|
| Loading | Skeleton list |
| Empty | "All caught up" |
| Error | Acknowledge failed: the row stays open with [Retry]; the source state is not changed locally |
| Offline | LAN_ONLY: ready and service-request alerts come through agent fan-out; acknowledge and resolve are `lan`. There are no QR alerts, because QR is cloud-only. DEVICE_ONLY: "Alerts paused, no branch connection" banner. Missed alerts are fetched on reconnect (FR-NTF-001 AC-3). |
| No permission | Service-request buttons are hidden without `dining.service_request.handle`; approval opens read-only without `ordering.order.accept` |
| Background | Web push is best-effort only; the wake lock keeps the app in the foreground during a shift (FR-WTR-005 AC-3) |

- Sound and vibration follow the device settings and are set per alert type in the menu. Silent mode shows a persistent "Sound off" chip.
- Accessibility: alerts use `aria-live="assertive"` for new arrivals; the icon is always paired with text.

## SCR-WTR-007 — Transfer / merge

| | |
|---|---|
| App · density | ops WAITER · touch |
| Roles · permissions | WAITER, SUPERVISOR · `dining.session.transfer_combine`, `ordering.order.transfer`, `dining.session.reassign_waiter` |
| FRs | FR-WTR-008, FR-DIN-004, FR-DIN-005, FR-DIN-006, FR-ORD-013, FR-QR-005 |
| Edge cases | EC-015, EC-033 |
| Entry | [Move] on SCR-WTR-004 |
| Exits | SCR-WTR-004 of the target session |

```text
┌──────────────────────────────┐
│ ◀ Move T05                    │
├──────────────────────────────┤
│ What to move?                 │
│ (•) Whole table session       │ [1]
│ ( ) Some items                │ [2]
│ ( ) Add another table         │ [3]
│ ( ) Release a combined table  │
├──────────────────────────────┤
│ To table:                     │
│ [T06 AVAIL] [T08 AVAIL]       │ [4]
│ [T09 OCCUPIED ⚠ share?]       │
├──────────────────────────────┤
│ Reason ▾ (items only)         │
│ [ Cancel ]      [ Move ▶ ]    │ [5]
└──────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Whole session | Moves the session. KDS tickets show the new table, the old table becomes CLEANING, and the timeline records it (FR-DIN-004 AC-1). Old QR tokens no longer order into the moved session (FR-WTR-008 AC-2). | `ord_transferSession` · `dining.session.transferred`, `dining.table.state_changed` |
| 2 | Some items | Pick items, then the target session; needs a reason (`ordering.order.transfer` is sensitive) | `ord_transferItems` · `ordering.item.transferred` |
| 3 | Combine / release | Adds a combinable table to the session, or releases one (FR-DIN-005) | `ord_combineTables`, `ord_releaseTable` · `dining.session.tables_changed` |
| 4 | Target picker | Shows table states. An OCCUPIED target needs "share table" confirmation, otherwise `TABLE_OCCUPIED` (FR-DIN-004 AC-2). | `ord_getFloor` |
| 5 | Move | Sends with the expected version (If-Match) | `ord_transferSession`, `ord_transferItems`, `ord_combineTables`, `ord_releaseTable` |

| State | Behaviour |
|---|---|
| Loading | Target grid skeleton |
| Empty | "No free tables": only the share option is offered |
| Error | `VERSION_CONFLICT`: "Table changed. Review and try again" (FR-DIN-004 AC-3). `TABLE_NOT_COMBINABLE`. `TABLE_OCCUPIED`. |
| Offline | All moves are `lan`: they work in LAN_ONLY through the agent and are disabled in DEVICE_ONLY with "Needs branch connection" |
| No permission | Item transfer is hidden without `ordering.order.transfer`; waiter reassignment (SUPERVISOR) is hidden without `dining.session.reassign_waiter` |

- When a combined group splits back, bills are re-split on SCR-WTR-008 (EC-033).
- Accessibility: the radio list is a native radio group; the target buttons have labels with the table state.

## SCR-WTR-008 — Bill & split

| | |
|---|---|
| App · density | ops WAITER · touch |
| Roles · permissions | WAITER (own tables), SUPERVISOR · `billing.check.view`, `billing.check.create`, `billing.check.split`, `billing.prebill.print`, `dining.session.open_close` |
| FRs | FR-WTR-009, FR-BIL-001, FR-BIL-002, FR-BIL-003, FR-BIL-004, FR-BIL-010 |
| Edge cases | EC-017, EC-033 |
| Entry | [Bill] on SCR-WTR-004; a "bill requested" alert |
| Exits | SCR-WTR-009 (if waiter capture is enabled); SCR-WTR-004 |

```text
┌──────────────────────────────┐
│ ◀ Bill · T05                  │
├──────────────────────────────┤
│ Guest note: "split equally"   │ [1]
│ Split: (•)None ( )Seat        │ [2]
│        ( )Items ( )Equal [2]  │
├──────────────────────────────┤
│ Check C2 · seats 1–2          │ [3]
│  2× Chicken Burger    ৳500    │
│  4× Lemon Soda        ৳360    │
│  Service charge 5%    ৳ 43    │
│  VAT 5%               ৳ 45    │
│  Total              ৳948      │
│ Check C3 · seats 3–4 ···      │
├──────────────────────────────┤
│ [Print pre-bill] [Send to     │ [4]
│                   cashier ▶]  │ [5]
└──────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Guest request | Shows a QR bill request and its split note ("split equally" / "pay my items", FR-QR-011 AC-3) | `ord_getSession` · `dining.session.bill_requested` |
| 2 | Split mode | None, by seat, by items, or equal parts. An equal split is a split tender on one check (CR-C25). | `bil_splitCheck`, `bil_allocateItems`, `bil_getSplitTenderPlan`, `bil_mergeChecks` · `billing.check.split`, `billing.check.merged` |
| 3 | Check card | Lines, discounts, charges, VAT breakdown and total, computed by the server (FR-BIL-004 AC-1). The check is created on first open. | `bil_generateCheck`, `bil_listChecks`, `bil_getCheck` · `billing.check.opened`, `billing.check.updated` |
| 4 | Print pre-bill | Prints on the section printer through the edge agent (FR-WTR-009 AC-2). Reprints are counted. | `bil_printPreBill` |
| 5 | Request bill / send to cashier | Sets the session to BILL_REQUESTED and notifies the cashier (pilot default: the waiter carries the folder to the cashier, Q-210) | `ord_requestBill` · `dining.session.bill_requested` |

| State | Behaviour |
|---|---|
| Loading | Skeleton check cards |
| Empty | "Nothing to bill yet" when the session has no billable items |
| Error | A split that does not cover every line is blocked with "Allocate all items" (FR-BIL-002). `VERSION_CONFLICT` reloads the check. |
| Offline | `bil_generateCheck` and `bil_allocateItems` are `device`; split, merge, print and request bill are `lan`. In DEVICE_ONLY, splits and printing are disabled with "Needs branch connection"; the waiter can still view the cached total. |
| No permission | Split controls are hidden without `billing.check.split`; print is hidden without `billing.prebill.print` |
| Partly paid | A check with payments shows PARTIALLY_PAID and the remaining balance (EC-017) |

- Money: totals are computed server-side; the app never recomputes VAT. Cash rounding is shown per FR-PRC-011.
- Bangla: the receipt-style card uses tabular figures; long product names wrap.

## SCR-WTR-009 — Collect payment

| | |
|---|---|
| App · density | ops WAITER · touch |
| Roles · permissions | WAITER (only if enabled) · `payments.payment.capture` |
| FRs | FR-WTR-010, FR-PAY-002, FR-PAY-003, FR-PAY-007 |
| Edge cases | EC-043 |
| Entry | [Collect payment] on SCR-WTR-008, shown only when `payments.waiter_capture_enabled` is on and the waiter holds the permission |
| Exits | SCR-WTR-008 (paid or partly paid); SCR-WTR-004 |

```text
┌──────────────────────────────┐
│ ◀ Pay C2 · ৳948               │
├──────────────────────────────┤
│ Method: (•)Cash ( )bKash ref  │ [1]
│         ( )Card (ext.) ref    │
│ Amount  [   948 ]             │ [2]
│ Received[ 1,000 ] Change ৳52  │
│ Ref/TrxID [__________]        │ [3]
├──────────────────────────────┤
│ [ Record payment ]            │ [4]
└──────────────────────────────┘
  Default (pilot):
┌──────────────────────────────┐
│  Bill sent to cashier ✓       │ [5]
└──────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Method | Methods enabled for the branch and the waiter channel | `pay_listPaymentMethods` |
| 2 | Amount / change | Partial amounts are allowed (split tender); cash shows change | UI-only |
| 3 | Reference | Required for MFS and external card; the payment is flagged for verification (FR-PAY-003, FR-PAY-007) | UI-only |
| 4 | Record | Records the payment with an Idempotency-Key. When the check is fully paid, the invoice is issued (Mushak 6.3). | `pay_recordPayment` · `payments.payment.captured`, `billing.check.paid`, `billing.check.partially_paid` |
| 5 | Default message | With the pilot default the pay button is hidden and the app shows "Bill sent to cashier" (FR-WTR-010 AC-2) | UI-only |

| State | Behaviour |
|---|---|
| Loading | Button spinner |
| Empty | Not applicable |
| Error | The check was paid on another device: "Already paid by Nusrat" (EC-043) |
| Offline | `pay_recordPayment` is `device`; offline methods are limited to `offline.allowed_payment_methods`; MFS needs a TrxID. The waiter device has no invoice series of its own, so it settles only in ONLINE or LAN_ONLY; DEVICE_ONLY shows "Ask the cashier" (see Notes). |
| No permission | Without `payments.payment.capture`, the screen is hidden and the server rejects the action (FR-WTR-010 AC-1) |

- **[Pending G-TAX — CR-005, CR-C31]** The waiter device has no invoice series, so a waiter capture works only in ONLINE or LAN_ONLY. The invoice takes the next number of the branch's default register series (the active POS register with the lowest code), issued by the cloud or the edge agent; after a lost counter that series continues as `-S<n>` ([sync §5.2](../../sync/offline-sync-protocol.md#52-invoice-numbers-per-register-series-fr-syn-006-ac-46-br-bil-012-q-116--g-tax)).
- Accessibility: numeric inputs use `inputmode="decimal"`; change due is announced.

## SCR-WTR-010 — Offline status

| | |
|---|---|
| App · density | ops WAITER · touch |
| Roles · permissions | WAITER · `device`, `sync.status.view` (details) |
| FRs | FR-WTR-011, FR-SYN-002, FR-SYN-007, FR-SYN-011 |
| Edge cases | EC-038 |
| Entry | Tap the connection badge on any screen |
| Exits | Back to the previous screen |

```text
┌──────────────────────────────┐
│ ◀ Connection                  │
├──────────────────────────────┤
│  ● LAN_ONLY                   │ [1]
│  Internet down since 19:12    │
│  Branch server: connected     │
├──────────────────────────────┤
│  Pending to send     3        │ [2]
│  Last cloud sync  19:11       │
│  Offline limit    07:12 left  │ [3]
├──────────────────────────────┤
│  What works now               │ [4]
│  ✓ Orders, fire, void         │
│  ✓ Serve, move tables, bill   │
│  ✗ QR guest ordering          │
│  ✗ Accept/reject QR rounds    │
├──────────────────────────────┤
│  [ Retry now ]                │ [5]
└──────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Mode | ONLINE, LAN_ONLY or DEVICE_ONLY. The mode changes after 3 failed heartbeats or one 15 s timeout, and returns online after 30 s of good checks (sync §1.1). | `org_reportHeartbeat`, `syn_reportSyncStatus` · `sync.agent.mode_changed` |
| 2 | Pending | Outbox count. After reconnect it shows "Syncing (n pending)" until empty (FR-SYN-002 AC-3). | `syn_uploadCommands` · `sync.replay.completed`, `sync.command.rejected` |
| 3 | Offline limit | Time left before new orders are blocked (`offline.max_hours`). At 80 % the warning shows on every screen. | UI-only (device `meta`) · `sync.offline.extended` |
| 4 | Capabilities | Generated from the operations' `x-offline` flags | UI-only |
| 5 | Retry | Runs a health check immediately | UI-only |

| State | Behaviour |
|---|---|
| Loading | Not applicable: the screen reads local state |
| Empty | Pending 0: "Everything is sent" |
| Error | A rejected command shows a row "1 action was not accepted, your manager will review it" (`sync.command.rejected`) |
| Offline | This screen is the offline explanation. DEVICE_ONLY adds: "Kitchen not reachable, tell the kitchen manually". |
| No permission | Detailed queue items are visible only with `sync.status.view`; waiters see counts only |

- Accessibility: the mode is shown as text, not only colour; changes are announced politely.

## Not in R1

| ID | Screen | Release |
|---|---|---|
| — | All WAITER screens are R1. Reservations and waitlist (FR-DIN-010, FR-DIN-011) are back-office screens in R3 (SCR-ADM-040). | — |
