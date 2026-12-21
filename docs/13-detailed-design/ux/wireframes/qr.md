# Wireframes — Storefront QR

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [ux README](../README.md), [screen inventory](../../../09-ui-ux/app-and-screen-inventory.md), [screen-flows](../screen-flows.md)

**Platform and performance.** The QR storefront is the `storefront` app opened from a table QR in the guest's phone browser. Nothing is installed (FR-QR-002). It renders in portrait with `touch` density (targets ≥ 44 px) and is themed per **brand** ([design-system §3](../../../09-ui-ux/design-system.md)). It targets low-end Android phones on slow networks:
- first meaningful render within NFR-PERF-001;
- at most 200 KB of gzipped JS on the menu route (FR-QR-016).

**Accessibility.** WCAG 2.2 AA applies to every screen (NFR-A11Y-001): usable at 200 % zoom, screen-reader labels on every control, and `lang` switching between `en` and `bn`.

**Privacy notice (CR-007).** Every QR page has a "Privacy" link in the footer (above the bottom nav on menu pages). It opens the tenant's privacy notice in the selected language, BN or EN, before the guest enters a name or phone (FR-QR-002 AC-5, NFR-PRIV-001). The wording is [Pending G-LEGAL].

**Online only.** QR is online-required (inventory §1). Guests reach the cloud only, never the branch LAN. When the branch is offline, guests see SCR-QR-010.

**Guest session.** After the first exchange (`ord_startGuestSession`), the guest token lives in an HttpOnly cookie `__Host-guest` and is never put in a URL (FR-QR-005 AC-3). Guest operations use the pseudo-permissions `public` or `guest-session` ([design-conventions §2](../../design-conventions.md)).

**Live updates.** Status arrives on the session room `t:b:sess`. If WebSocket is blocked, the page polls `ord_getGuestSession` (FR-QR-009 AC-2).

**Scenario data.** The examples follow [workflow 01](../../../05-workflows/01-qr-dine-in.md) and [workflow 12](../../../05-workflows/12-table-05-cross-channel-scenario.md): Table 05, Guest A and Guest B.

---

## SCR-QR-001 — Landing (scan result)

| | |
|---|---|
| App · density | storefront QR · touch (phone portrait, guest) |
| Roles · permissions | GUEST_CUSTOMER · `public` (scan), `guest-session` |
| FRs | FR-QR-002, FR-QR-003, FR-QR-004, FR-QR-005, FR-QR-014, FR-DIN-002 |
| Edge cases | EC-014, EC-030 |
| Entry | Camera scan of the table QR (URL with the signed table token) |
| Exits | SCR-QR-002 (menu); SCR-QR-010 (invalid, closed or paused) |

```text
┌────────────────────────────┐
│ ▓▓▓▓ Brand logo ▓▓▓▓        │ [1]
│ Test Kitchen · Gulshan      │
├────────────────────────────┤
│  Welcome to Table 05        │ [2]
│  টেবিল ০৫-এ স্বাগতম          │
│  [ English ] [ বাংলা ]       │ [3]
├────────────────────────────┤
│  You can order from your    │ [4]
│  phone. Staff confirm your  │
│  first order.               │
│  Session PIN  [ _ _ _ _ ]   │ [5]
├────────────────────────────┤
│  [   View menu  ▶   ]       │ [6]
│  [ Call waiter ]            │
└────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Brand header | Brand logo, name and branch, from the brand theme | `cat_getGuestMenu` · `org.brand.changed` |
| 2 | Table greeting | Table name in the chosen language | `ord_startGuestSession` |
| 3 | Language | EN or BN; sets `lang` and remembers the choice in the browser | UI-only |
| 4 | Mode message | MENU_ONLY: "Browse our menu. Order with staff." ORDER or ORDER_AND_PAY with an open session: ordering enabled. Under STAFF_OPENS with no session: "Please ask staff to seat you" (FR-DIN-002 AC-3, FR-QR-004 AC-1). Under AUTO_OPEN the first submit opens the session (AC-2). | `ord_startGuestSession` |
| 5 | Session PIN | Shown only when `qr.session_pin_enabled`. 5 wrong PINs lock this browser and alert the waiter (FR-QR-005 AC-2). | `ord_verifyGuestPin` |
| 6 | Actions | View menu; call waiter (opens SCR-QR-006, needs a session) | `cat_getGuestMenu`, `ord_raiseGuestServiceRequest` |

| State | Behaviour |
|---|---|
| Loading | A brand-coloured splash with the logo for at most 1 s, then a skeleton |
| Empty | Not applicable |
| Error | `GUEST_TABLE_TOKEN_INVALID` (tampered or regenerated QR): the generic "This code is not valid" page with no detail, and the attempt is logged (FR-QR-001 AC-3, EC-014). `GUEST_PIN_INVALID`: "PIN not correct (n tries left)". `GUEST_PIN_LOCKED`: "Ask your waiter for help". |
| Offline | The guest is offline: the browser shows a friendly "You're offline. Check your connection." with [Try again]. The branch is offline or the channel is paused: SCR-QR-010. |
| No permission | MENU_ONLY mode hides the cart everywhere (FR-QR-003 AC-1) |
| Rate limited | `RATE_LIMITED` (429): "Too many tries. Wait a minute." and the event is logged (FR-QR-014 AC-1) |

- An old photo of the QR scanned after the session closed shows menu-only until staff open a new session (FR-QR-005 AC-1, EC-014, EC-030).
- Accessibility: the language buttons are a labelled toggle group; the PIN field uses `inputmode="numeric"` with `autocomplete="one-time-code"`.

## SCR-QR-002 — Menu

| | |
|---|---|
| App · density | storefront QR · touch |
| Roles · permissions | GUEST_CUSTOMER · `public` / `guest-session` |
| FRs | FR-QR-002, FR-QR-016, FR-CAT-001, FR-CAT-002, FR-CAT-008, FR-CAT-009, FR-CAT-010 |
| Edge cases | EC-010 |
| Entry | [View menu] on SCR-QR-001; back from item or cart |
| Exits | SCR-QR-003 (item); SCR-QR-004 (cart bar); SCR-QR-005 (Orders tab); SCR-QR-006 (bell) |

```text
┌────────────────────────────┐
│ T05  ⌕ Search      EN|বাং 🔔│ [1]
│ Prices exclude 5% VAT       │ [2]
├────────────────────────────┤
│ Starters Mains Rice Drinks ▸│ [3]
├────────────────────────────┤
│ ▓▓▓  Chicken Burger         │ [4]
│ ▓▓▓  চিকেন বার্গার            │
│      🌶 · contains: gluten   │
│      ৳250          [ + ]    │
│ ▓▓▓  Beef Tehari            │
│      SOLD OUT  ░░░░░░░      │ [5]
│ ···                         │
├────────────────────────────┤
│ 🛒 3 items · ৳750  View ▶   │ [6]
│ Menu | My orders | Bill     │ [7]
└────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Top bar | Table, search, language, service-request bell | `cat_getGuestMenu` |
| 2 | VAT notice | In VAT-exclusive price mode (the default) the configured notice is shown on every menu page and in the cart, in the selected language (FR-QR-002 AC-4, pending G-TAX wording) | `cat_getGuestMenu` |
| 3 | Category tabs | Categories of the menu active now (schedule, FR-CAT-001) | `cat_getGuestMenu` · `catalog.version.published` |
| 4 | Item row | Image (lazy-loaded, responsive), bilingual name with fallback to the other language, tags (veg, spicy, allergens), price. [+] opens the item detail when the item has modifiers, otherwise adds it directly. | `cat_getGuestMenu` |
| 5 | Sold out | Shown as unavailable and cannot be added (FR-QR-002 AC-2); updated live | `cat_getGuestMenu` · `catalog.availability.changed` |
| 6 | Cart bar | Item count and preview total; hidden in MENU_ONLY | UI-only |
| 7 | Bottom nav | Menu · My orders · Bill | UI-only |
| 8 | Privacy link | Footer link to the privacy notice in the selected language (FR-QR-002 AC-5, CR-007) | UI-only |

| State | Behaviour |
|---|---|
| Loading | Skeleton rows with image placeholders; text appears before images |
| Empty | "The menu is not available right now" when no menu is active (`MENU_NOT_ACTIVE`) |
| Error | "Could not load the menu" with [Try again] |
| Offline | Guest offline: the cached menu stays readable, the cart bar shows "You're offline". Branch offline: SCR-QR-010. |
| No permission | MENU_ONLY: no [+], no cart bar |
| Channel paused | Ordering paused by staff (`CHANNEL_PAUSED`): a banner "Ordering is paused, please ask staff"; the menu stays browsable |

- Bangla: names wrap onto 2 lines; conjuncts must render with the Bengali font (FR-QR-002 AC-3, Q-124).
- Accessibility: tags have text equivalents ("spicy", "vegetarian"); sold-out is a word, not only grey; the tabs are a `tablist` with arrow-key support.

## SCR-QR-003 — Item detail

| | |
|---|---|
| App · density | storefront QR · touch (bottom sheet / full page at 200 % zoom) |
| Roles · permissions | GUEST_CUSTOMER · `public` / `guest-session` |
| FRs | FR-QR-007, FR-CAT-004, FR-CAT-005, FR-CAT-008, FR-ORD-011 |
| Edge cases | EC-034 |
| Entry | Tap an item on SCR-QR-002 |
| Exits | SCR-QR-002 (after add, or close) |

```text
┌────────────────────────────┐
│ ▓▓▓▓▓▓ image ▓▓▓▓▓▓      ✕ │
│ Chicken Burger · ৳250       │ [1]
│ Juicy grilled chicken…      │
│ ⚠ Contains: gluten, egg     │ [2]
├────────────────────────────┤
│ Size (required)          ⚠ │ [3]
│ (•) Regular  ( ) Large +৳60 │
│ Add-ons (up to 2)           │
│ [ ] Extra cheese +৳40       │
│ [ ] No onion                │
├────────────────────────────┤
│ Note for kitchen            │ [4]
│ [ e.g. well done        ]   │
├────────────────────────────┤
│ [ − ] 1 [ + ]  [Add ৳250 ▶] │ [5]
└────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Header | Name, description, base price | `cat_getGuestMenu` |
| 2 | Allergens | Allergen list for the item and its selected modifiers (EC-034) | `cat_getGuestMenu` |
| 3 | Variants / modifiers | Groups with min and max rules. An unsatisfied required group blocks Add and is highlighted (FR-QR-007 AC-1). | `cat_getGuestMenu` |
| 4 | Note | Free text up to the contract limit; the counter shows remaining characters | UI-only |
| 5 | Quantity / Add | The price updates with the selections (client calculator from the menu payload) | UI-only |

| State | Behaviour |
|---|---|
| Loading | Not applicable: the data comes from the loaded menu |
| Empty | Not applicable |
| Error | Missing required choice: the group header turns red with "Choose 1", and focus moves to the group |
| Offline | Works from the loaded menu; adding to the cart is local |
| No permission | MENU_ONLY: the Add button is replaced by "Order with staff" |
| Sold out | If the item becomes sold out while the sheet is open, Add is disabled with "Just sold out" (`catalog.availability.changed`) |

- Accessibility: each group is a `fieldset` with a `legend` that states the rule ("Choose 1", "Up to 2"); the price change is announced.

## SCR-QR-004 — Cart & submit

| | |
|---|---|
| App · density | storefront QR · touch |
| Roles · permissions | GUEST_CUSTOMER · `guest-session` |
| FRs | FR-QR-007, FR-QR-008, FR-QR-004, FR-QR-014, FR-ORD-002, FR-ORD-003, FR-PRC-014 |
| Edge cases | EC-001, EC-010, EC-027, EC-031 |
| Entry | Cart bar on SCR-QR-002 |
| Exits | SCR-QR-005 (after submit); SCR-QR-002 (add more) |

```text
┌────────────────────────────┐
│ ◀ Your order · Table 05     │
├────────────────────────────┤
│ 2× Chicken Burger    ৳500   │ [1]
│    Regular · No onion  ✎ 🗑 │
│ 1× Lemon Soda         ৳90   │
│ Seat (optional) ▾           │ [2]
├────────────────────────────┤
│ Subtotal             ৳590   │ [3]
│ Service charge 0%     ৳0    │
│ VAT 5%               ৳30    │
│ Estimated total      ৳620   │
│ Prices exclude 5% VAT       │
├────────────────────────────┤
│ [   Place order  ▶   ]      │ [4]
│ Staff confirm the first     │
│ order of your table.        │
└────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Lines | Edit (reopens the item sheet), remove, change quantity | UI-only |
| 2 | Seat | Optional seat pick for split-by-seat later ([workflow 12 step 2](../../../05-workflows/12-table-05-cross-channel-scenario.md), R-252) | UI-only |
| 3 | Breakdown | Preview computed with the shared calculator from the menu payload (charges, VAT, rounding). The server price at submit is authoritative; if it differs, the response explains why (FR-QR-007 AC-2, FR-PRC-014). | UI-only (preview) |
| 4 | Place order | Sends one order with a client order ID and an Idempotency-Key, so a double tap creates one order (FR-QR-008 AC-1, EC-001). The button locks while sending. | `ord_submitGuestOrder` · `ordering.order.submitted`, `ordering.order.accepted` |

| State | Behaviour |
|---|---|
| Loading | The button shows "Sending…" and is disabled |
| Empty | "Your cart is empty" with [Back to menu] |
| Error | `ITEM_UNAVAILABLE`: that line is marked "No longer available" and the rest of the cart is kept (FR-QR-008 AC-3, EC-010). `MODIFIER_REQUIRED`: the line is highlighted. `ORDER_PRICE_CHANGED`: the new total is shown, with [Confirm]. `SESSION_NOT_OPEN` under STAFF_OPENS: "Please ask staff to seat you" plus [Call waiter] (FR-QR-004 AC-1). `SESSION_CLOSED`: go to SCR-QR-010. `CHANNEL_DISABLED` / `CHANNEL_PAUSED`: "Ordering is paused". `RATE_LIMITED`: "Please wait a moment before ordering again" (EC-031). |
| Offline | Guest offline: Place order is disabled with "You're offline"; the cart is kept in the browser. Branch offline: SCR-QR-010. |
| No permission | MENU_ONLY: the cart is not reachable |
| Above value cap | Orders above the QR value cap always wait for staff approval, even under auto-accept (FR-QR-014 AC-2); the guest sees the normal "Waiting for confirmation" |

- Two guests ordering at the same moment both succeed; each sees both rounds on SCR-QR-005 (EC-027).
- The VAT notice wording is configurable and pending G-TAX (Q-114).
- Accessibility: the total is in a live region; errors are listed at the top and linked to the affected lines.

## SCR-QR-005 — Table orders & status

| | |
|---|---|
| App · density | storefront QR · touch |
| Roles · permissions | GUEST_CUSTOMER · `guest-session` |
| FRs | FR-QR-006, FR-QR-009, FR-QR-017, FR-QR-008, FR-DIN-003 |
| Edge cases | EC-027, EC-029 |
| Entry | After submit; bottom-nav "My orders" |
| Exits | SCR-QR-002 (order more); SCR-QR-006; SCR-QR-007 |

```text
┌────────────────────────────┐
│ Table 05 · orders           │
├────────────────────────────┤
│ Round 3 · You · 19:00       │ [1]
│ ⏳ Waiting for confirmation  │ [2]
│ "We're confirming your      │ [3]
│  order with staff"  (5 min) │
│ 2× Chicken Burger           │
├────────────────────────────┤
│ Round 2 · Staff · 18:52     │ [4]
│ 2× French Fries  ✓ Ready    │ [5]
├────────────────────────────┤
│ Round 1 · Guest · 18:50     │
│ 4× Lemon Soda   ✓ Served    │
│ Rejected: "Out of mint" ✕   │ [6]
├────────────────────────────┤
│ [Order more] [Call] [Bill]  │
└────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Round header | Every round of the session from all guests and staff; the source is shown as "You", "Guest" or "Staff" (FR-QR-006 AC-1, AC-2) | `ord_getGuestSession` · `ordering.order.submitted` |
| 2 | Round status | SUBMITTED shows "Waiting for confirmation", then "Accepted" or "Rejected: <reason>" (FR-QR-008 AC-2) | `ord_getGuestSession` · `ordering.order.accepted`, `ordering.order.rejected` |
| 3 | Escalation message | After 5 minutes waiting: "We're confirming your order with staff" (FR-QR-017 AC-1) | `ord_getGuestSession` · `ordering.order.escalated` |
| 4 | Staff rounds | Rounds entered by the waiter or POS for the same session | `ord_getGuestSession` |
| 5 | Item status | Preparing, ready or served per item, updated within 5 s p95 (FR-QR-009 AC-1) | `ord_getGuestSession` · `ordering.item.fired`, `kitchen.item.readied`, `kitchen.order.readied`, `ordering.item.served`, `ordering.item.voided` |
| 6 | Rejected round | Shows the staff's reason; the items can be re-added to the cart | UI-only |

| State | Behaviour |
|---|---|
| Loading | Skeleton rounds |
| Empty | "No orders yet" with [Order now] |
| Error | Refresh failed: "Status may be out of date" with [Refresh] |
| Offline | Guest offline: "You're offline. Status will update when you're back." Branch offline: a banner "The restaurant's system is offline. Staff will serve you as usual" (QR is cloud-only, FR-WTR-011 AC-2). |
| No permission | Without a valid guest session: SCR-QR-010 |
| Polling fallback | When WebSocket is blocked, the page polls every 10 s while visible (FR-QR-009 AC-2) |

- Accessibility: status changes are announced politely; status icons always have text.

## SCR-QR-006 — Service request

| | |
|---|---|
| App · density | storefront QR · touch (bottom sheet) |
| Roles · permissions | GUEST_CUSTOMER · `guest-session` |
| FRs | FR-QR-010, FR-QR-011, FR-DIN-008, FR-DIN-009, FR-QR-014 |
| Edge cases | EC-031 |
| Entry | Bell icon on any QR screen; [Call] on SCR-QR-005 |
| Exits | Closes back to the calling screen; "Bill" goes to SCR-QR-007 |

```text
┌────────────────────────────┐
│ How can we help?          ✕│
├────────────────────────────┤
│ [ 🙋 Call waiter ]          │ [1]
│ [ 💧 Water       ] Requested│ [2]
│ [ 🍴 Cutlery     ]          │
│ [ 🧾 Bill        ]          │ [3]
├────────────────────────────┤
│ Water · On the way ✓        │ [4]
│              [ Cancel ]     │ [5]
└────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Request buttons | Each creates an OPEN request routed to the table's waiter, or the section when unassigned (FR-DIN-008) | `ord_raiseGuestServiceRequest` · `dining.service_request.raised` |
| 2 | Duplicate guard | An OPEN request of the same type is not duplicated: "Request already sent" (FR-DIN-008 AC-3). A rate limit per type applies (FR-QR-010 AC-2). | `ord_raiseGuestServiceRequest` |
| 3 | Bill | Requests the bill, then opens SCR-QR-007 | `ord_requestGuestBill` · `dining.session.bill_requested` |
| 4 | Request status | "Requested", then "On the way" when ACKNOWLEDGED, then cleared when RESOLVED (FR-QR-010 AC-1, FR-DIN-009) | `ord_getGuestSession` · `dining.service_request.acknowledged`, `dining.service_request.resolved`, `dining.service_request.cancelled` |
| 5 | Cancel | The guest cancels an open request | `ord_cancelGuestServiceRequest` |

| State | Behaviour |
|---|---|
| Loading | The tapped button shows a spinner |
| Empty | No open requests: the status area is hidden |
| Error | `SERVICE_REQUEST_ALREADY_OPEN`: "Request already sent". `RATE_LIMITED`: "Please wait a moment" (EC-031). |
| Offline | Guest offline: the buttons are disabled with "You're offline". Branch offline: "Please wave to staff — our system is offline". |
| No permission | No session (STAFF_OPENS and not seated): only [Call waiter] is offered, using the table token |

- Call waiter before a session (STAFF_OPENS): `ord_raiseGuestServiceRequest` accepts CALL_WAITER with the table cookie set by `ord_startGuestSession` (CR-005, CR-C32); the request is attached to the session when staff open it.
- Accessibility: the buttons are at least 56 px high, each with an icon and a text label.

## SCR-QR-007 — Bill view

| | |
|---|---|
| App · density | storefront QR · touch |
| Roles · permissions | GUEST_CUSTOMER · `guest-session` |
| FRs | FR-QR-011, FR-BIL-010, FR-BIL-002 |
| Edge cases | EC-017, EC-030 |
| Entry | Bottom-nav "Bill"; [Bill] on SCR-QR-006 |
| Exits | SCR-QR-005; SCR-QR-002 (order more, which reopens the session, FR-BIL-010 AC-2) |

```text
┌────────────────────────────┐
│ ◀ Bill · Table 05           │
├────────────────────────────┤
│ Status: Bill requested ✓    │ [1]
├────────────────────────────┤
│ Check 1 (seats 1–2)         │ [2]
│ 2× Chicken Burger   ৳500    │
│ 4× Lemon Soda       ৳360    │
│ Service charge      ৳ 43    │
│ VAT 5%              ৳ 45    │
│ Total               ৳948    │
│ Paid ৳500 · Due ৳448        │ [3]
│ Check 2 (seats 3–4)  ···    │
├────────────────────────────┤
│ How will you pay?           │ [4]
│ ( ) Together ( ) Split equal│
│ ( ) Pay my items            │
│ [ Request bill ]            │ [5]
│ Pay at the counter or to    │
│ your waiter.                │ [6]
└────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Status | OPEN, BILL_REQUESTED or SETTLED | `ord_getGuestSession` · `dining.session.bill_requested`, `dining.session.settled` |
| 2 | Checks | Current check(s), or a running total before a check exists, computed server-side (FR-QR-011 AC-1) | `ord_getGuestBill` · `billing.check.partially_paid`, `billing.check.paid` |
| 3 | Paid / due | Partial payments show the remaining balance (EC-017) | `ord_getGuestBill` |
| 4 | Split preference | A request note for staff ("split equally" / "pay my items"); staff perform the split (FR-QR-011 AC-3) | UI-only |
| 5 | Request bill | Sets BILL_REQUESTED and notifies the waiter (AC-2) | `ord_requestGuestBill` · `dining.session.bill_requested` |
| 6 | Payment note | R1: guests pay staff (cash, card on the terminal, bKash/Nagad with a reference). Online pay is R2 (SCR-QR-008). | UI-only |

| State | Behaviour |
|---|---|
| Loading | Skeleton check |
| Empty | "Nothing to pay yet" |
| Error | "Could not load the bill" with [Try again] |
| Offline | Guest offline: the last loaded bill is shown, marked "may be out of date". Branch offline: "Ask your waiter for the bill". |
| No permission | Session SETTLED or CLOSED: "Thank you! Your bill is settled." and no further actions (EC-030) |

- Money: totals come from the server and are never recomputed in the browser; amounts are in whole taka with ৳.
- Accessibility: the bill is a semantic table; the "Due" amount is emphasised by weight and label, not only colour.

## SCR-QR-010 — Unavailable / expired

| | |
|---|---|
| App · density | storefront QR · touch |
| Roles · permissions | GUEST_CUSTOMER · `public` |
| FRs | FR-QR-005, FR-QR-014, FR-QR-001, FR-QR-004, FR-DIN-007 |
| Edge cases | EC-014, EC-030, EC-031 |
| Entry | Any QR call that fails with a closed or invalid session, a paused channel, or an offline branch |
| Exits | SCR-QR-002 (menu-only browse); none otherwise |

```text
┌────────────────────────────┐
│ ▓▓ Brand logo ▓▓            │
├────────────────────────────┤
│        (icon)               │
│  This table's session has   │ [1]
│  ended.                     │
│  এই টেবিলের সেশন শেষ হয়েছে।    │
│                             │
│  Ask staff to seat you, or  │ [2]
│  browse the menu.           │
│  [ Browse menu ]            │ [3]
└────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Reason message | One plain message per cause (see the States table); no codes or technical detail shown to guests | `ord_getGuestSession`, `ord_startGuestSession` · `dining.session.closed`, `dining.guest_token.revoked`, `dining.table.qr_regenerated`, `org.channel.closed` |
| 2 | Guidance | What to do next, in the selected language | UI-only |
| 3 | Browse menu | Menu-only browsing when the branch is open | `cat_getGuestMenu` |

| State | Behaviour |
|---|---|
| Loading | Not applicable |
| Empty | Not applicable |
| Error | Session closed (`SESSION_CLOSED`): "This table's session has ended" (FR-QR-005 AC-1, EC-030). Token revoked or QR regenerated (`GUEST_TABLE_TOKEN_INVALID`): "This code is not valid" (EC-014). Channel paused or closed (`CHANNEL_PAUSED`, `CHANNEL_DISABLED`): "Ordering by phone is paused right now". Blocked by abuse limits (`RATE_LIMITED`): "Please try again later" (EC-031). |
| Offline | Branch offline (the cloud sees the branch in LAN_ONLY): "The restaurant's system is offline. Please order with staff." (FR-WTR-011 AC-2) |
| No permission | Not applicable: this is the fallback screen |

- Security: the page never reveals whether a token was tampered with, expired or revoked beyond these generic messages (FR-QR-001 AC-3).
- Accessibility: the message is the page's `h1`; there is no auto-redirect.

## Not in R1

| ID | Screen | Release |
|---|---|---|
| SCR-QR-008 | Pay online | R2 |
| SCR-QR-009 | Feedback | R2 |
