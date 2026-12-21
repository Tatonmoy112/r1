# Wireframes — Ops app, POS mode

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [ux README](../README.md), [screen inventory](../../../09-ui-ux/app-and-screen-inventory.md), [screen-flows](../screen-flows.md)

**Target device.** A Windows 10/11 15.6" touch all-in-one running current Chrome or Edge (Q-180), at landscape 1366×768 CSS px, in `touch` density.
- Touch targets are at least 48 px (design-system §2.6, NFR-A11Y-001).
- A USB keyboard and a keyboard-wedge barcode scanner are optional.
- Receipts, KOTs and the cash drawer go through the edge agent (FR-INT-001 AC-5, FR-INT-002).

**Scope.** These are the 21 R1 POS screens of the [inventory §2.3](../../../09-ui-ux/app-and-screen-inventory.md), in inventory order. Navigation follows [inventory §3.1](../../../09-ui-ux/app-and-screen-inventory.md#31-pos-r1) and [screen-flows](../screen-flows.md).

## Shared frame (every POS screen after pairing)

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│[A] Test Kitchen · Dhanmondi │ Register R1 │ Shift #12 OPEN │ Rahim (CASHIER) │
│    ◀ Home   [B] ● ONLINE  ⟳ 0 pending   [C] 🖨 OK   [D] EN|বাং   [E] 🔒 Lock │
├──────────────────────────────────────────────────────────────────────────────┤
│[F] TRAINING / প্রশিক্ষণ  (only while the branch is in training mode)          │
│[G] LAN ONLY — cloud unreachable for 4 min · last sync 19:42 · 7 pending ›    │
├──────────────────────────────────────────────────────────────────────────────┤
│                              screen body                                     │
└──────────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| A | Context bar | Branch, register, shift number and state, signed-in user and role. Every command carries the device, user, shift and idempotency key (BR-POS-001). | `org_getDeviceProfile` · `iam_getSession` |
| B | `SyncIndicator` | ONLINE / LAN_ONLY / DEVICE_ONLY, pending outbox count. Tap opens SCR-POS-018 (FR-SYN-002). | UI-only (device heartbeat, `syn_reportSyncStatus`) · `sync.agent.mode_changed` |
| C | Printer status | Status of the receipt and kitchen printers as reported by the agent (FR-POS-007 AC-2). It turns red on "Kitchen printer not responding" (FR-SYN-005 AC-1). | `kit_listPrintJobs` · `kitchen.print_job.failed` |
| D | Language toggle | Switches the UI and the receipt language. Product names show both languages where available. | UI-only |
| E | Lock | Ends the user session and returns to SCR-POS-002. Auto-lock after `device.auto_lock_minutes` (default 2 on POS, FR-IAM-008). | `iam_endDeviceUserSession` |
| F | `TrainingBanner` | Non-dismissible while `operating_mode = TRAINING` (FR-PLT-016). Printouts carry a TRAINING watermark. | `org.branch.went_live` · `org.branch.returned_to_training` |
| G | `OfflineBanner` | Persistent, non-dismissible while not ONLINE. Shows minutes offline, last sync and pending count. Turns amber at 80 % of `offline.max_hours` (OFFLINE_LIMIT_APPROACHING). | UI-only · `sync.offline.extended` |

**Keyboard shortcuts** (FR-POS-009 AC-1). The design-system help sheet opens with `?`:

| Key | Action |
|---|---|
| `F2` | Search |
| `F3` | New order |
| `F4` | Park |
| `F5` | Recall parked |
| `F6` | Discount |
| `F8` | Print pre-bill |
| `F9` | Pay |
| `F10` | Print / reprint |
| `Esc` | Close dialog |
| `Enter` | Confirm keypad |

`Ctrl+L` locks the POS. The scanner input is captured anywhere on SCR-POS-005 (FR-INT-003).

**Approval pattern** (FR-IAM-006). When a command answers `APPROVAL_REQUIRED`, the `ApprovalRequestSheet` opens over the current screen:
- It shows the action, the amount and the reason picker.
- A manager enters their PIN, which is verified locally in LAN_ONLY (AC-4).
- The device creates the approval with `iam_createApproval` (`x-offline: device`) and retries the original command with `X-Approval-Token`.
- When an OWNER or BRANCH_MANAGER approves their own action, the sheet shows "Self-approval — will be flagged" (Q-104).
- The sheet always shows the screen's reason picker, which lists reason codes for the action type from `aud_listReasonCodes`. Picking OTHER requires a note (FR-AUD-003).

---

## SCR-POS-001 — Device pairing

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | BRANCH_MANAGER (enters the code issued from SCR-ADM device slots, `org.device.pair`). The call itself is `public` and authenticated by the code. |
| FRs | FR-ORG-007, FR-ORG-009, FR-SYN-012 |
| Edge cases | EC-065, EC-021 |
| Entry | First launch of the installed ops PWA, or after a wipe on revocation (FR-ORG-009, BR-ORG-011 per CR-C02) |
| Exits | SCR-POS-002 (paired), or stays here with an error |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│                         Pair this device                                     │
│                         এই ডিভাইসটি যুক্ত করুন                                 │
│                                                                              │
│      Enter the 8-character code from Back office › Devices                   │
│      ┌───┬───┬───┬───┬───┬───┬───┬───┐                                       │
│  [1] │ K │ 7 │ Q │ 4 │ M │ 2 │ X │ _ │      [2] [ Scan QR code ]             │
│      └───┴───┴───┴───┴───┴───┴───┴───┘                                       │
│  [3] ┌ On-screen keyboard A–Z 0–9 (no 0/O, 1/I ambiguity) ────────────────┐  │
│      └──────────────────────────────────────────────────────────────────────┘  │
│                                   [4] [ Pair ]                               │
│  ─────────────────────────────────────────────────────────────────────────── │
│  [5] Paired: Test Kitchen · Dhanmondi · Mode POS · Register R1               │
│      Allow local network access for the branch agent?  [6] [ Allow ]         │
│      Downloading menu, prices, staff ▓▓▓▓▓▓▓░░░ 70 %   [7]                    │
└──────────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Code input | Eight boxes, upper case, auto-advance. A pasted or scanned code fills them all. | UI-only |
| 2 | Scan QR | Uses the camera if present; the QR encodes the same code | UI-only |
| 3 | Keypad | Large touch keys without ambiguous glyphs | UI-only |
| 4 | Pair | Exchanges the code for the device credential. The device becomes ACTIVE in the slot's mode, branch and register. | `org_pairDevice` · `org.device.paired` |
| 5 | Result | Shows the tenant, branch, mode and bound register from the device profile. A POS slot without a register shows "Ask the manager to bind a register" (needed for cash, PAYMENT_NO_REGISTER). | `org_getDeviceProfile` |
| 6 | Local Network Access | Chrome's LAN permission prompt for the agent host (sync §9.4). DENIED blocks LAN mode and is reported on the go-live checklist. | UI-only (`syn_reportSyncStatus`) |
| 7 | Initial load | Downloads the snapshots for offline use: catalog, pricing, staff verifiers, KDS config. The UI unlocks only when they are complete (FR-SYN-001). | `syn_getSnapshot` · `cat_getDeviceCatalog` · `prc_getDevicePricingSnapshot` · `iam_listDeviceStaff` |

| State | Behaviour |
|---|---|
| Loading | Button spinner while exchanging; progress bar during the snapshot download |
| Empty | Code boxes empty, Pair disabled until 8 characters |
| Error | `PAIRING_CODE_INVALID`: "Code expired or already used. Ask for a new code." After 5 failures, 429: "Too many attempts, try again in 15 minutes." `LIMIT_REACHED`: "Device limit of your plan reached" (EC-065). |
| Offline | Pairing is `online-only`. With no internet: "Pairing needs the internet. Connect, then try again." |
| No permission | Not applicable: the code is the credential. A revoked device lands here after its wipe confirmation (`org_confirmWipe`). |
| Revoked device | On `DEVICE_REVOKED`, the device uploads its final outbox, wipes its local store, confirms the wipe and returns here (EC-021) |

**Notes**
- Codes live 15 minutes (CR-C01) and are never shown again after pairing.
- Bangla: both language lines are shown before a language is chosen.
- Accessibility: the code boxes form one labelled input group; errors go to `aria-live`.

## SCR-POS-002 — PIN lock / user switch

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | CASHIER, SUPERVISOR, BRANCH_MANAGER with `pos.app.access` on this branch. The device itself is authenticated by its token (`device`). |
| FRs | FR-POS-015, FR-IAM-002, FR-IAM-008 |
| Edge cases | EC-069, EC-070, EC-067 |
| Entry | After pairing; auto-lock; `Ctrl+L` / Lock; session revoked |
| Exits | SCR-POS-003 (no OPEN shift on this register for a cashier), SCR-POS-004 |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ Test Kitchen · Dhanmondi · Register R1                 ● ONLINE    19:42     │
├───────────────────────────────────────┬──────────────────────────────────────┤
│ [1] Who is working?                   │  [2]  Rahim (CASHIER)                │
│ ┌────────┐┌────────┐┌────────┐        │        ● ● ● ○ ○ ○                    │
│ │ Rahim  ││ Nasrin ││ Karim  │        │  [3] ┌─────┬─────┬─────┐           │
│ │CASHIER ││SUPERV. ││MANAGER │        │      │  1  │  2  │  3  │           │
│ └────────┘└────────┘└────────┘        │      ├─────┼─────┼─────┤           │
│ ┌────────┐┌────────┐                  │      │  4  │  5  │  6  │           │
│ │ Sumi   ││ Jamal  │  ···             │      ├─────┼─────┼─────┤           │
│ │CASHIER ││CASHIER │                  │      │  7  │  8  │  9  │           │
│ └────────┘└────────┘                  │      ├─────┼─────┼─────┤           │
│                                       │      │  ⌫  │  0  │  ✓  │           │
│ [4] Order on screen: T-047 (parked)   │      └─────┴─────┴─────┘           │
│                                       │  [5] 2 attempts left               │
└───────────────────────────────────────┴──────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Staff tiles | Staff with a role on this branch and app access, from the cached list. Tiles are optional: setting "name + PIN" vs "PIN only" (Q-170 still open). | `iam_listDeviceStaff` · `iam.user.changed` · `iam.user.deactivated` |
| 2 | Selected user, PIN dots | Masked 4–6 digit entry; the PIN is never shown | UI-only |
| 3 | `PinPad` | 64 px keys. Unlock takes ≤ 2 s (FR-POS-015 AC-1). Online: server session. LAN_ONLY/DEVICE_ONLY: the PIN is checked against the cached verifier and the command is queued (FR-IAM-002 AC-3). | `iam_startDeviceUserSession` |
| 4 | Order kept on screen | Shown only if the setting allows keeping the current order on a user switch (FR-IAM-002); otherwise the order is parked first | `ord_saveDraft` |
| 5 | Attempt feedback | After 5 wrong PINs the user is locked on this device for 5 min and the manager is notified (AC-2, EC-069) | `iam.device_pin.locked_out` |

| State | Behaviour |
|---|---|
| Loading | Skeleton tiles while the staff list loads from cache |
| Empty | "No staff can sign in on this branch. Ask the manager to assign roles." |
| Error | `PIN_LOCKED`: "Locked for 5 min — manager notified". `PIN_NOT_ALLOWED_ON_BRANCH`: "You have no role at this branch" (AC-4). |
| Offline | `device`: sign-in works in LAN_ONLY and DEVICE_ONLY against the cached verifiers, which expire at the offline deadline (sync §7) |
| No permission | Users without `pos.app.access` are not listed and their PIN is refused |
| Session revoked | `iam.session.revoked` or `iam.user.deactivated` returns the device here within 60 s online, or at the next sync offline (FR-IAM-008 AC-2, EC-070) |

**Notes**
- Every later action is attributed to the signed-in user (FR-POS-015 AC-3).
- Accessibility: the keypad is reachable by number keys; the lockout message is announced.
- Bangla: role labels come from the role names (EN/BN).

## SCR-POS-003 — Shift open / count

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | CASHIER (`cash.shift.open`). If the business day is not open and auto-open is off, a manager opens it (`cash.business_day.open`). |
| FRs | FR-CSH-002, FR-CSH-001, FR-POS-012 |
| Edge cases | EC-035, EC-072 |
| Entry | Sign-in of a cashier when the register has no OPEN shift; Home › Shift |
| Exits | SCR-POS-004 |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ ◀  Open shift — Register R1 · Business day Sat 12 Dec 2026  [1]             │
├──────────────────────────────────────────────┬───────────────────────────────┤
│ [2] Opening float by denomination            │ [4] Summary                    │
│   Note   │ Count │ Amount                    │   Counted        ৳ 5,000       │
│   ৳1000  │ [ 2 ] │ ৳2,000                    │   Expected float ৳ 5,000       │
│   ৳500   │ [ 4 ] │ ৳2,000                    │   (register setting)           │
│   ৳100   │ [ 8 ] │   ৳800                    │                               │
│   ৳50    │ [ 2 ] │   ৳100                    │ [5] ( ) Enter total only       │
│   ৳20 ৳10 ৳5 ৳2 · coins ৳5 ৳2 ৳1   ···       │                               │
│ [3] NumPad ┌───┬───┬───┐                      │ [6] [  Open shift  ]           │
│            │ 7 │ 8 │ 9 │ ···                  │                               │
└──────────────────────────────────────────────┴───────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Business day | Shows the OPEN business day, or that it opens with this shift when auto-open is configured (AC-2). If auto-open is off and no day is open, the manager button "Open business day" appears. | `csh_listBusinessDays` · `csh_openBusinessDay` · `cash.business_day.opened` |
| 2 | `ShiftCountSheet` | BDT notes 1000, 500, 200, 100, 50, 20, 10, 5, 2 and coins 5, 2, 1 (AC-3, denominations [Verify]); a row total updates live | UI-only |
| 3 | `NumPad` | Count entry for the focused row | UI-only |
| 4 | Summary | Counted vs the register's expected float. The difference is shown, not blocked. | UI-only |
| 5 | Total-only mode | Shown when the setting allows entering a total instead of denominations | UI-only |
| 6 | Open shift | Opens the shift on this device's register with the opening count | `csh_openShift` · `cash.shift.opened` |

| State | Behaviour |
|---|---|
| Loading | Skeleton rows while loading the business day |
| Empty | All counts 0; Open enabled (a zero float is allowed) |
| Error | `SHIFT_ALREADY_OPEN`: "Register R1 already has an open shift by Sumi" with a "Go to shift" link (AC-1). `BUSINESS_DAY_NOT_OPEN`: shows the manager action. `CASH_COUNT_TOTAL_MISMATCH`: highlights the rows. `PAYMENT_NO_REGISTER`: "This device has no register". |
| Offline | `csh_openShift` is `device`, so it works in LAN_ONLY and DEVICE_ONLY and the shift is queued. `csh_openBusinessDay` is `lan`, so DEVICE_ONLY shows "Needs the branch agent". |
| No permission | Users without `cash.shift.open` see "Shift must be opened by a cashier" and continue to Home in view-only mode (no payments) |

**Notes**
- One cashier per drawer per shift by default (`cash.shift_mode = SINGLE_CASHIER`, Q-210).
- Money: whole taka on screen; the API carries minor units.
- Accessibility: each count field is labelled with its denomination ("৳500 notes").

## SCR-POS-004 — Home: order type & floor

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | CASHIER, SUPERVISOR, BRANCH_MANAGER — `pos.app.access`, `ordering.order.view`, `ordering.order.create`, `dining.session.open_close`; balances need `billing.check.view` |
| FRs | FR-POS-002, FR-POS-004, FR-DIN-001, FR-DIN-002, FR-ORD-016, FR-ORD-024, FR-TKW-002 |
| Edge cases | EC-028, EC-015, EC-019 |
| Entry | After sign-in / shift open; ◀ Home from any screen |
| Exits | SCR-POS-005 (new order or add round), SCR-POS-006, SCR-POS-007, SCR-POS-013, SCR-POS-014, SCR-POS-015, SCR-POS-016, SCR-POS-017, SCR-POS-018, SCR-POS-019, SCR-POS-022 |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ shared frame                                                                 │
├───────────────────────┬──────────────────────────────────────────────────────┤
│[1] NEW ORDER          │[2] Floor ▾ Ground   Zone: All ▾    [3] ⌕ order/token │
│ ┌───────────────────┐ │ ┌──────┐┌──────┐┌──────┐┌──────┐┌──────┐┌──────┐     │
│ │ 🍽 Dine-in (F3)    │ │ │ T1   ││ T2   ││ T3   ││ T4   ││ T5 ● ││ T6   │     │
│ └───────────────────┘ │ │AVAIL.││OCCUP.││BILL  ││CLEAN ││OCCUP.││ OUT  │[4]  │
│ ┌───────────────────┐ │ │      ││4 · 35m││REQ ! ││      ││2·12m ││OF SVC│     │
│ │ 🛍 Takeaway        │ │ │      ││Rina  ││৳2,340││      ││🔔 1  ││      │     │
│ └───────────────────┘ │ └──────┘└──────┘└──────┘└──────┘└──────┘└──────┘     │
│ ┌───────────────────┐ │ ┌──────┐┌──────┐  ···                                 │
│ │ ☎ Phone           │ │ │ T7   ││ T8 ✓ │  ✓ = items READY not served         │
│ └───────────────────┘ │ └──────┘└──────┘                                     │
│ [5] Delivery (hidden: │──────────────────────────────────────────────────────│
│     R2 entitlement)   │[6] Open orders  All | Dine-in | Takeaway | Phone     │
│───────────────────────│  #0142 T2 Rina   ACCEPTED   ৳2,340   35m   ›         │
│[7] Parked (2) F5      │  T-047 Takeaway  SUBMITTED  ৳  560    4m   ›         │
│[8] Requests & QR (3)  │  #0145 Phone Mr. A  READY   ৳  880   18m   ›         │
│[9] Takeaway queue (5) │  ···                                                 │
│[10] More ⋮ sold-out · cash · shift close · day close · payments to verify   │
└───────────────────────┴──────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Order type buttons | Dine-in requires a table (FR-POS-002 AC-1). Takeaway gets a token `T-nnn` (AC-2, FR-TKW-002). Phone sets `channel = PHONE` and asks for a name or phone (AC-3, FR-ORD-024). | UI-only (order created on SCR-POS-005) |
| 2 | Floor / zone selectors | Floors and zones from the floor plan | `ord_getFloor` |
| 3 | Search | Finds an order by number, token, table or phone | `ord_listOrders` |
| 4 | `FloorPlan` + `TableTile` | Live derived states. Precedence: OUT_OF_SERVICE > BILL_REQUESTED > OCCUPIED > CLEANING > RESERVED > AVAILABLE. Each tile shows guests, elapsed time, waiter, a service-request badge, a READY marker and the balance (with `billing.check.view`). AVAILABLE → guest-count prompt → session opens → SCR-POS-005 (FR-POS-004 AC-2). OCCUPIED → add a round or open order detail. OUT_OF_SERVICE cannot be selected (FR-DIN-001 AC-3). CLEANING → "Mark available". | `ord_getFloor` · `ord_openSession` · `ord_setTableState` · `dining.table.state_changed` · `dining.session.opened` · `dining.session.bill_requested` · `dining.service_request.raised` · `kitchen.order.readied` |
| 5 | Delivery | Hidden unless entitled and enabled (AC-4, R2) | UI-only |
| 6 | Open orders | Today's orders on this branch, filterable, with state chips and age. Tap opens SCR-POS-007. | `ord_listOrders` · `ordering.order.submitted` · `ordering.order.updated` · `ordering.order.accepted` |
| 7 | Parked | Count of DRAFT orders; opens SCR-POS-006 | `ord_listOrders` |
| 8 | Requests & QR | Count of open service requests and QR rounds awaiting acceptance; the badge turns red at the 4-min escalation (FR-QR-017) | `ord_listServiceRequests` · `ordering.order.escalated` |
| 9 | Takeaway queue | Count READY / preparing; opens SCR-POS-013 | `kit_listPickups` · `fulfillment.pickup.readied` |
| 10 | More menu | Entries shown only with the matching permissions | UI-only |

| State | Behaviour |
|---|---|
| Loading | Skeleton tiles and rows; cached floor first, then refreshed |
| Empty | No tables configured: "No floor plan — set it up in Back office"; no open orders: "No open orders" |
| Error | `TABLE_OCCUPIED` when two staff open the same table at once: "Table 5 was just opened by Rina" and the tile refreshes (EC-028). `TABLE_OUT_OF_SERVICE`. |
| Offline | `ord_openSession` is `device` and `ord_setTableState` is `lan`. LAN_ONLY: the floor updates through the agent's room. DEVICE_ONLY: the floor is the local view, other devices' changes are not seen, and "Floor may be out of date" is shown. |
| No permission | Without `billing.check.view` the balance is hidden. Menu entries without permission are hidden. |
| Stale data | After reconnecting, "Updated 2 min ago" until the refresh completes |
| Training mode | Training banner; orders are flagged `is_training` |

**Notes**
- Long Bangla table or zone names are truncated to one line with a tooltip; table labels are short by design.
- Status is never colour-only: each tile has a word and an icon.
- Open question Q-127 (owner dashboard) does not affect this screen.

## SCR-POS-005 — Order entry

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | CASHIER, SUPERVISOR, BRANCH_MANAGER — `ordering.order.create`, `ordering.order.edit_unsent`, `ordering.order.fire`, `pricing.discount.apply` |
| FRs | FR-POS-001, FR-POS-002, FR-POS-009, FR-POS-010, FR-ORD-001, FR-ORD-002, FR-ORD-003, FR-ORD-006, FR-ORD-007, FR-ORD-011, FR-ORD-012, FR-INT-003, FR-PRC-014 |
| Edge cases | EC-001, EC-010, EC-011, EC-012, EC-034, EC-007, EC-008, EC-061 |
| Entry | Home (new order, table, add round); parked recall; order detail › Add items |
| Exits | Send → SCR-POS-007 or Home; Pay (F9) → SCR-POS-008 / SCR-POS-009; Park (F4) → Home; Discount (F6) → SCR-POS-010 |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ shared frame · Dine-in · T5 · 2 guests · Round 2                             │
├──────────────────────────────────────────────────┬───────────────────────────┤
│[1] ⌕ Search EN/বাংলা/SKU (F2)     [2] ★ Favorites │[6] Cart — T5 round 2       │
│[3] Starters | Mains | Rice & biryani | Desserts | │ 1 Kacchi Biryani (Half)   │
│    Drinks | ▸                                    │   + Extra raita  ৳ 420   ⋮│
│┌────────────┐┌────────────┐┌────────────┐┌──────│   Seat 1 · Course MAIN    │
││▓ Kacchi    ││▓ Beef      ││▓ Chicken   ││▓ Mor │ 2 Borhani        ৳ 240   ⋮│
││  Biryani   ││  Tehari    ││  Roast     ││  Pol │   Seat 0 (shared)         │
││  কাচ্চি     ││  বিফ তেহারি  ││  চিকেন রোস্ট ││  মোরগ │ 1 Firni   ⚠ allergy       │
││  ৳ 380     ││  ৳ 320     ││  ৳ 260     ││  ৳ 4 │   "No nuts"  HOLD ৳ 120  ⋮│
│└────────────┘└────────────┘└────────────┘└──────│───────────────────────────│
│┌────────────┐┌────────────┐┌────────────┐       │[7] Order note ✎            │
││  Plain     ││ SOLD OUT   ││  Shahi     │ [4]   │[8] Subtotal       ৳ 780   │
││  Polao     ││ Jali Kabab ││  Tukra     │ ···   │    Service charge   ৳ 0   │
││  ৳ 120     ││ (disabled) ││  ৳ 150     │       │    VAT 5% (excl.)  ৳ 39   │
│└────────────┘└────────────┘└────────────┘       │    Total (preview) ৳ 819  │
│[5] Qty [ − 1 + ]  Seat [1▾]  Course [MAIN▾]       │[9][Park F4][Send][Pay F9] │
└──────────────────────────────────────────────────┴───────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Search | Type-ahead over EN and BN names, SKU and barcode from the cached device catalog. Partial Bangla matches (FR-POS-001 AC-3). A scanner's keyboard-wedge input adds the product directly (FR-INT-003). | `cat_getDeviceCatalog` |
| 2 | Favorites | A per-branch/device page of frequent items (FR-POS-001). See gap note. | UI-only (device-local list, see Notes) |
| 3 | `MenuCategoryRail` | Categories of the published menu for channel POS and the current fulfillment type | `cat_getDeviceCatalog` · `catalog.version.published` |
| 4 | `ProductCard` grid | One tap adds an item without required modifiers (AC-1, ≤ 100 ms NFR-PERF-004). With required groups, the `ModifierSelector` dialog opens. Sold-out items are disabled with a label (FR-CAT-010). | `cat_getDeviceCatalog` · `catalog.availability.changed` |
| 5 | Line controls | `QuantityStepper`, seat (0 = shared, 1..guest count, FR-ORD-012), course; hold toggle per line (FR-ORD-007) | UI-only |
| 6 | `CartPanel` | Lines with modifiers, seat and course. ⋮ per line: note (≤ 200 characters) and allergy flag (FR-ORD-011), remove (unsent only), discount (F6). For lines already sent, ⋮ shows Void, Remake/comp, Transfer (SCR-POS-007, SCR-POS-023). | `ord_updateItem` · `ord_removeItem` · `ord_addItems` |
| 7 | Order note | ≤ 300 characters; plain text only (AC-3) | UI-only |
| 8 | Totals preview | Calculated on the device from the pricing snapshot. The server or agent figure is authoritative (BR-POS-003). If the price changed since the cart was built, a "price changed" notice is shown (FR-PRC-014, EC-012). | `prc_quote` · `prc_getDevicePricingSnapshot` · `pricing.snapshot.published` |
| 9 | Actions | **Park** saves a DRAFT (FR-POS-003). **Send** submits with client UUIDv7 IDs and an Idempotency-Key, so a double tap is one order (FR-ORD-002, EC-001). Unheld items fire to the kitchen and held ones stay HELD. A dine-in round becomes a new order in the session (FR-ORD-006); POS takeaway/phone fires on send (AC-5). **Pay** generates or opens the check. | `ord_saveDraft` · `ord_submitOrder` · `ord_submitDraft` · `ord_fireItems` · `ordering.order.submitted` · `ordering.item.fired` |

| State | Behaviour |
|---|---|
| Loading | Grid skeleton; the cached catalog shows immediately |
| Empty | Empty cart: "Tap an item to start"; Send and Pay disabled |
| Error | `ITEM_UNAVAILABLE` / `PRICING_ITEM_UNAVAILABLE`: the line is marked and the whole order is not sent (BR-ORD-006, EC-010/011). `MODIFIER_REQUIRED`: the dialog reopens. `NOTE_TOO_LONG`, `INVALID_SEAT`, `SESSION_BILL_REQUESTED`, `SESSION_NOT_OPEN`, `ORDER_PRICE_CHANGED` with the new total for confirmation. |
| Offline | `ord_submitOrder`, `ord_addItems`, `ord_fireItems`, `ord_saveDraft` are `device`. LAN_ONLY: the agent applies them, the KDS gets tickets and KOTs print (FR-POS-010 AC-1). DEVICE_ONLY: the order is queued locally with a number from this device's lease (FR-SYN-006). Firing warns "Kitchen not reachable, tell the kitchen manually" (`offline.require_agent_for_kitchen`). Offline-created orders show the `--status-special` marker until synced. After `offline.max_hours` new orders are blocked until a manager extends (SCR-POS-018). |
| No permission | Without `ordering.order.create` the grid is read-only. Without `ordering.order.fire` Send keeps items HELD. |
| Number lease exhausted | "Order numbers used up — connect to the branch agent" (EC-061); Send is blocked |
| Power loss | Every cart change is persisted locally before the UI confirms it (BR-POS-002, EC-008); the cart is restored at next sign-in |

**Notes**
- Bangla: product names wrap to 2 lines on cards; the cart shows the language chosen at D with the other one as a smaller second line.
- Money: line prices are snapshotted at submission per round (FR-ORD-006 AC-4). VAT-exclusive prices show "Prices exclude 5% VAT" (Q-114).
- Allergy-flagged lines get an icon plus the word "Allergy", never colour alone (EC-034).
- Design gap UX-POS-1: favorites (FR-POS-001) have no contract or setting. Proposed: keep a device-local list in R1, or add a CAT favorites list per branch (CR candidate).

## SCR-POS-006 — Parked orders

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | CASHIER, SUPERVISOR, BRANCH_MANAGER — `ordering.order.create`, `ordering.order.edit_unsent` |
| FRs | FR-POS-003, FR-ORD-004 |
| Edge cases | EC-008, EC-019 |
| Entry | Home › Parked (F5) |
| Exits | SCR-POS-005 (recall), Home |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ ◀ Parked orders (3)           [1] This register | All registers      ⌕       │
├──────────────────────────────────────────────────────────────────────────────┤
│[2] Ref     Type      Customer / table   Items  Total     Parked by  Age      │
│   D-a1f3   Takeaway  Mr. A              3      ৳ 760     Rahim      12m  [Recall]│
│   D-b9c2   Phone     01XXX-XXX123       5      ৳1,240    Sumi       41m  [Recall]│
│   D-c004   Takeaway  —                  1      ৳ 120     Rahim   1d ⚠  [Recall]│
│                                                    [3] [ Discard ] ⋮        │
│  ⚠ Older than the business day — listed at day close (FR-CSH-008)           │
└──────────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Scope filter | This register by default; other registers in the branch only with permission | `ord_listOrders` |
| 2 | Parked list | DRAFT orders with age. Recall opens the cart; drafts survive restart and power loss (AC-1). Drafts older than the business day are flagged (AC-2). | `ord_listOrders` · `ord_getOrder` · `ordering.order.drafted` |
| 3 | Discard | Cancels a DRAFT; no number was consumed and no reason is needed (FR-ORD-010) | `ord_cancelOrder` · `ordering.order.cancelled` |

| State | Behaviour |
|---|---|
| Loading | Skeleton rows |
| Empty | "No parked orders" |
| Error | `ORDER_NOT_DRAFT`: "Already sent by another register" and the row refreshes (EC-009) |
| Offline | Drafts parked on this device are in the local store and always listed. Drafts of other registers need LAN_ONLY (agent mirror); in DEVICE_ONLY only local drafts are shown. |
| No permission | Without `ordering.order.edit_unsent` Recall is disabled with "Ask a cashier" |

**Notes**
- Customer phone numbers are masked unless the user has `customers.profile.view_pii`.

## SCR-POS-007 — Order detail & actions

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | CASHIER, SUPERVISOR, BRANCH_MANAGER — `ordering.order.view`, `ordering.order.view_timeline` (SUPERVISOR+), `ordering.order.void_item`, `ordering.order.void_item_prepared` (override), `ordering.order.cancel`, `ordering.order.transfer`, `ordering.order.merge_split`, `ordering.order.fire` |
| FRs | FR-ORD-009, FR-ORD-010, FR-ORD-013, FR-ORD-014, FR-POS-013, FR-ORD-007, FR-ORD-021, FR-ORD-023, FR-POS-007 |
| Edge cases | EC-013, EC-015, EC-032, EC-009, EC-037 |
| Entry | Open-orders row; table tile; takeaway queue |
| Exits | SCR-POS-005 (add items), SCR-POS-008, SCR-POS-023, approval sheet, Home |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ ◀ Order #0142 · T2 · Dine-in · ACCEPTED · Kitchen: PARTIALLY_READY [1]       │
├──────────────────────────────────────────────────┬───────────────────────────┤
│[2] Round 1 · 19:05 · Rina (WAITER)               │[4] Timeline (SUPERVISOR+) │
│ [■] 2 Beef Tehari    READY      ৳ 640   ⋮        │ 19:05 Submitted · Rina    │
│ [ ] 1 Chicken Roast  PREPARING  ৳ 260   ⋮        │ 19:05 Fired STARTERS      │
│ [ ] 1 Firni          HELD       ৳ 120   ⋮        │ 19:12 Item READY · GRILL  │
│ Round 2 · 19:31 · Rahim (CASHIER)                │ 19:31 Round 2 · Rahim     │
│ [ ] 1 Borhani        SERVED     ৳ 120   ⋮        │ ···                       │
│  ̶1̶ ̶C̶o̶k̶e̶           VOIDED (Wrong item)   ৳ 0  │                           │
├──────────────────────────────────────────────────┤                           │
│[3] [Fire selected] [Void] [Transfer] [Split order] [Merge] [Remake/comp]    │
│    [Add items] [Cancel order] [Reprint KOT] [Check & pay ›]                 │
└──────────────────────────────────────────────────┴───────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Header | Order number/token, table, channel, order state, derived kitchen status (CR-C08), fulfillment state | `ord_getOrder` · `ordering.order.updated` · `kitchen.order.readied` |
| 2 | `OrderTicket` | Grouped by round and course with item-status chips. Select lines with checkboxes for actions. | `ord_getOrder` · `kitchen.item.started` · `kitchen.item.readied` · `ordering.item.served` |
| 3a | Fire selected | HELD → FIRED; a repeat is a no-op (FR-ORD-007 AC-2) | `ord_fireItems` · `ordering.item.fired` |
| 3b | Void | Reason picker. PENDING/HELD: no approval. FIRED: approval if `ordering.void_fired_requires_approval` (default on). PREPARING/READY: manager override. SERVED: refused (FR-ORD-009). The KDS shows the void struck through. | `ord_voidItem` · `iam_createApproval` · `ordering.item.voided` |
| 3c | Transfer | Pick a target table/session; only lines not on a paid check (FR-ORD-013) | `ord_transferItems` · `ordering.item.transferred` |
| 3d | Split / Merge order | Split moves unpaid items to a new order. Merge combines unpaid orders of the same branch and fulfillment type (FR-ORD-014). Bill splitting is on SCR-POS-008. | `ord_splitOrder` · `ord_mergeOrders` · `ordering.order.split` |
| 3e | Remake/comp | Opens SCR-POS-023 | UI-only |
| 3f | Cancel order | State-dependent policy (FR-ORD-010); IN_PROGRESS needs an override; captured payments create a refund request first | `ord_cancelOrder` · `ordering.order.cancelled` |
| 3g | Reprint KOT | Prints "REPRINT n" and is audited (FR-KIT-006) | `kit_reprintTicket` |
| 4 | Timeline | Append-only events with actor and approver (FR-ORD-021); visible with `ordering.order.view_timeline` | `ord_getOrderTimeline` |

| State | Behaviour |
|---|---|
| Loading | Skeleton ticket |
| Empty | Not applicable (an order has at least one line) |
| Error | `APPROVAL_REQUIRED` → approval sheet. `ITEM_ALREADY_SERVED`: "Served items can't be voided — use refund or discount". `ITEM_BILLED`, `CROSS_BRANCH_NOT_ALLOWED`, `ORDER_HAS_PAYMENTS`, `ORDER_NOT_MERGEABLE`, `INVALID_TRANSITION`. 409 version conflict: "Order changed by Rina — reloaded" (FR-ORD-019, EC-009). |
| Offline | Void and cancel are `device` and fire is `device`: available in LAN_ONLY and DEVICE_ONLY, with the approval PIN checked locally. Transfer, split, merge and KOT reprint are `lan`: disabled in DEVICE_ONLY with "Needs the branch agent". |
| No permission | Buttons without permission are hidden. Override-only actions show "Manager PIN needed". |

**Notes**
- Voided lines stay visible with strike-through and the word "VOIDED" (never colour alone).
- The timeline uses the `Money` component for amounts and local time with a date for orders crossing midnight (EC-072).

## SCR-POS-008 — Check & split

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | CASHIER, SUPERVISOR — `billing.check.view`, `billing.check.create`, `billing.check.edit`, `billing.check.split`, `billing.check.merge`, `billing.check.merge_cross_session` (override), `billing.prebill.print`, `billing.check.void` |
| FRs | FR-BIL-001, FR-BIL-002, FR-BIL-003, FR-BIL-004, FR-BIL-010, FR-BIL-012, FR-PAY-005 |
| Edge cases | EC-033, EC-044, EC-017 |
| Entry | Order detail › Check & pay; table tile in BILL_REQUESTED; Pay (F9) on a dine-in order |
| Exits | SCR-POS-009 (pay a check), SCR-POS-010 (discount), back to order |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ ◀ T2 · Session 4 guests · Checks [1]                  ⚠ Unbilled items (1) › │
├──────────────────────────────────────────────────────────────────────────────┤
│[2] Split: ( ) None (•) By item ( ) By seat ( ) Equal N ( ) Custom amounts    │
├─────────────────────────┬─────────────────────────┬──────────────────────────┤
│[3] Check A  OPEN        │ Check B  OPEN           │ + New check              │
│ 2 Beef Tehari   ৳ 640   │ 1 Chicken Roast ৳ 260   │                          │
│ 1 Borhani       ৳ 120   │ 1 Firni         ৳ 120   │   drop / tap lines here  │
│ Subtotal        ৳ 760   │ Subtotal        ৳ 380   │                          │
│ VAT 5%          ৳  38   │ VAT 5%          ৳  19   │                          │
│ Total           ৳ 798   │ Total           ৳ 399   │                          │
│ Paid ৳0 · Due   ৳ 798   │ Paid ৳0 · Due   ৳ 399   │                          │
│[4][Pre-bill F8][Pay ›]  │ [Pre-bill][Pay ›]       │                          │
├─────────────────────────┴─────────────────────────┴──────────────────────────┤
│[5] [Combine checks] [Undo split] [Discount F6] [Buyer BIN] [Void check]      │
└──────────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Check header | Session, guest count. "Unbilled items" appears when a round was added after the check (FR-BIL-001 AC-3); tap allocates them. | `bil_listChecks` · `bil_allocateItems` · `billing.check.updated` |
| 2 | Split mode | **By item / by seat** create separate checks with whole units, only while no payment is captured. **Equal N / custom amounts** are split tenders on one check (Q-251). Fractions are never offered (AC-5). | UI-only |
| 3 | `SplitBillEditor` | Columns per check. Tap or drag whole lines or whole units (1 of 3). Totals are recomputed per check by the calculator (AC-2). | `bil_generateCheck` · `bil_splitCheck` · `bil_getCheck` · `billing.check.opened` · `billing.check.split` |
| 4 | Per-check actions | Pre-bill "Guest check — not a tax invoice" moves the session to BILL_REQUESTED (FR-BIL-004). Reprints are counted. Pay → SCR-POS-009. | `bil_printPreBill` · `dining.session.bill_requested` |
| 5 | Check actions | Combine (FR-BIL-003; across sessions with override). Undo split merges back before payment (AC-4). Buyer name/address/BIN, required above the threshold (FR-BIL-008). Void check needs no payments plus a reason and approval. | `bil_mergeChecks` · `bil_setBuyerDetails` · `bil_voidCheck` · `billing.check.merged` · `billing.check.voided` |

| State | Behaviour |
|---|---|
| Loading | Skeleton columns |
| Empty | `CHECK_NOTHING_TO_BILL`: "Everything is already on a check" (AC-2) |
| Error | `CHECK_HAS_PAYMENTS`: "Check has payments; pay the remaining balance by split tender" and the equal/custom modes are offered (AC-3). `CHECK_SPLIT_INVALID_QUANTITY`, `CHECK_NOT_OPEN`, `CHECK_MERGE_CROSS_SESSION` → approval, `CHECK_BUYER_BIN_INVALID`. |
| Offline | `bil_generateCheck`, `bil_allocateItems`, `bil_setBuyerDetails` are `device`. `bil_splitCheck`, `bil_printPreBill`, `bil_mergeChecks`, `bil_voidCheck` are `lan`: disabled in DEVICE_ONLY with "Needs the branch agent". |
| No permission | Without `billing.check.split` the split modes are hidden; equal/custom tender stays available on SCR-POS-009 |
| Partially paid | Check shows PARTIALLY_PAID with paid/due; item splits are disabled; the session cannot close while any balance remains (FR-PAY-005 AC-2) |

**Notes**
- Rounding remainders in poisha go to the first portion (BR-BIL-004, EC-044); cash rounding appears as a separate line after the total (FR-PRC-011, EC-045).
- Seat split: lines without a seat go to a "Shared" check (FR-BIL-002).

## SCR-POS-009 — Payment

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | CASHIER — `payments.payment.capture`, `billing.check.view`, `billing.receipt.reprint` (override) |
| FRs | FR-POS-006, FR-PAY-002, FR-PAY-003, FR-PAY-004, FR-PAY-005, FR-PAY-007, FR-PAY-008, FR-BIL-005, FR-BIL-002, FR-POS-007, FR-POS-010, FR-INT-002 |
| Edge cases | EC-001, EC-005, EC-007, EC-017, EC-043, EC-044, EC-045, EC-051, EC-074 |
| Entry | Pay (F9) from order entry; Check › Pay; takeaway collection of an unpaid order |
| Exits | Receipt preview → Home (or back to the check while a balance remains) |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ ◀ Pay Check A · T2 · #0142                                                   │
├────────────────────────────────┬─────────────────────────────────────────────┤
│[1] Total            ৳ 798      │[3] Method                                    │
│    Paid             ৳ 300      │ [ 💵 Cash ] [ 💳 Card (terminal) ] [ 📱 MFS ] │
│    ─────────────────────       │ [ Online / QR pay ] (R2, disabled)          │
│    BALANCE          ৳ 498      │──────────────────────────────────────────────│
│[2] Payments                    │[4] Cash  Tendered  ৳ [ 500 ]                │
│  ✓ bKash  TrxID 8N7A…  ৳ 300  │   [Exact] [৳500] [৳1000] [৳100]              │
│    (to verify)            ⋮    │   NumPad ┌───┬───┬───┐                       │
│                                │          │ 7 │ 8 │ 9 │ ···                   │
│[6] Split tender:               │   Change         ৳ 2                        │
│  Equal [ 3 ▾ ] ৳266 ৳266 ৳266  │                                             │
│  or custom amount ৳ [   ]      │[5]          [  Take ৳ 498  ]                │
└────────────────────────────────┴─────────────────────────────────────────────┘
  ── after the last payment ──
┌──────────────────────────────────────────────────────────────────────────────┐
│[7] PAID · Mushak 6.3 invoice DHK1-R1-000853 issued · Change ৳2               │
│    🖨 Printing receipt… ✓   Drawer opened ✓      [Reprint] [Done ›]           │
└──────────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Balance | Total, paid, balance, always visible (FR-POS-006 AC-2) | `bil_getCheck` · `billing.check.partially_paid` · `billing.check.paid` |
| 2 | Payment list | One row per payment, each also listed on the invoice (FR-PAY-004 AC-2). ⋮ Void opens SCR-POS-011. Offline card/MFS rows show "to verify". | `pay_listPayments` · `payments.payment.captured` |
| 3 | Method buttons | Methods enabled for the branch. Offline, only `offline.allowed_payment_methods` stay enabled; others read "Not available offline" (FR-SYN-002 AC-2). | `pay_listPaymentMethods` |
| 4a | Cash | Tendered amount, quick-cash buttons, change = tendered − applied (FR-PAY-002). Needs the OPEN shift of this register. | UI-only |
| 4b | Card (external terminal) | Fields: amount ≤ balance, card type (optional), last 4 digits only, approval code (required if configured) (FR-PAY-003). Full card numbers are rejected. | UI-only |
| 4c | MFS (bKash/Nagad) | Fields: provider, amount, TrxID (required, pattern per provider), optional sender's last digits. A duplicate TrxID shows the original payment (FR-PAY-007, EC-051). | UI-only |
| 5 | Take payment | Disabled after the first tap until the response arrives; the Idempotency-Key is the payment id, so a double tap or retry gives one payment (FR-POS-006 AC-3, EC-001). When the check reaches 0, the invoice is issued in the same transaction. | `pay_recordPayment` · `payments.payment.captured` · `billing.invoice.issued` |
| 6 | Split tender | Equal N portions (remainder poisha to the first, EC-044) or custom amounts against the same check. A guest who leaves after paying a portion gets a payment slip, not an invoice. | `bil_getSplitTenderPlan` · `pay_printPaymentSlip` |
| 7 | Completion | Final Mushak 6.3 number from this register's series `<branch>-<register>-<seq>` (FR-BIL-005); receipt print and drawer kick for cash. Reprint needs override and prints "REPRINT n". | `bil_getInvoice` · `bil_reprintInvoice` · `billing.receipt.printed` |

| State | Behaviour |
|---|---|
| Loading | "Recording payment…" overlay that blocks a second tap |
| Empty | Balance 0: shows the completion panel |
| Error | `PAYMENT_NO_OPEN_SHIFT`: "Open a shift first" with a link to SCR-POS-003 (FR-PAY-002 AC-2). `PAYMENT_EXCEEDS_BALANCE`, `PAYMENT_TENDERED_TOO_LOW`, `PAYMENT_REFERENCE_REQUIRED`, `PAYMENT_CARD_DATA_REJECTED`, `PAYMENT_TXN_ID_INVALID`, `PAYMENT_TXN_ID_DUPLICATE` (shows the original), `PAYMENT_METHOD_NOT_ALLOWED_OFFLINE`, `PAYMENT_CHECK_NOT_PAYABLE`. A 409 when another cashier settled the check first: "Check already paid at Register R2" (EC-043). |
| Offline | `pay_recordPayment` is `device`. LAN_ONLY and DEVICE_ONLY: cash, external card and manual MFS are captured locally, the **final** invoice is numbered from this register's series and printed through the agent (LAN_ONLY), and nothing provisional is printed (FR-POS-010 AC-4). Card/MFS are flagged for verification (SCR-POS-022). DEVICE_ONLY: printing waits for the agent, and "Receipt owed — will print when the agent is back" is shown. |
| No permission | Without `payments.payment.capture` the method area is disabled: "Ask a cashier to take payment" |
| Printer fault | The sale is complete; the print job stays queued with an alert in the frame. Reprint is controlled (EC-005). A drawer that does not open shows "Drawer did not open — check cable" and offers no-sale with a reason (EC-074). |

**Notes**
- Card data rule: only the last 4 digits are accepted; the field is limited to 4 digits (FR-PAY-003 AC-2).
- Bangla receipts are rendered as raster by the agent (FR-INT-001); the screen preview uses the same template.
- Accessibility: the balance is announced after each payment; the change amount is large (24 px bold).

## SCR-POS-010 — Discount & manager override

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | CASHIER (`pricing.discount.apply` within the limit), SUPERVISOR/BRANCH_MANAGER (`pricing.discount.apply_above_limit`, override PIN) |
| FRs | FR-POS-005, FR-IAM-006, FR-AUD-003, FR-PRC-008, FR-SYN-007 |
| Edge cases | EC-016 |
| Entry | Discount (F6) from order entry, cart line ⋮, or the check |
| Exits | Back to the caller with the discount applied |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ Discount — Check A · ৳ 798                                          ✕ Esc    │
├──────────────────────────────────────────────────────────────────────────────┤
│[1] Apply to: (•) Whole check  ( ) Line: 2 Beef Tehari ৳640                   │
│[2] Type: (•) Percent  ( ) Amount      [ 15 ] %   = − ৳ 114                   │
│[3] Reason ▾ Regular customer | Service delay | Staff meal | OTHER (+ note)   │
│    Note [                                         ]                          │
│[4] ⚠ Above your limit (10 %). Manager approval needed.                       │
│    ┌ Approver ▾ Nasrin (SUPERVISOR) ── PIN ● ● ● ● ┐                         │
│    │ Self-approval by a manager will be flagged.    │                         │
│    └────────────────────────────────────────────────┘                         │
│[5] Offline cap 10 % applies while offline                                    │
│                                         [ Cancel ]   [ Apply discount ]      │
└──────────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Target | Check-level or line-level discount | UI-only |
| 2 | Value | Percent or amount with a live preview from the calculator | `prc_quote` |
| 3 | Reason | Reason codes of action type DISCOUNT; OTHER needs a note (FR-AUD-003) | `aud_listReasonCodes` |
| 4 | `ApprovalRequestSheet` | Appears when the value exceeds the role limit (Q-227: CASHIER 10 %). The approver's PIN creates an approval bound to this exact command; the approver is recorded on the line and in the audit (FR-IAM-006 AC-1). | `iam_createApproval` · `iam.approval.recorded` |
| 5 | Offline cap | While offline, anything above `offline.max_discount_percent` is refused even with a manager PIN (FR-POS-005 AC-3) | UI-only |
| — | Apply | Check or line discount | `bil_applyCheckDiscount` · `ord_applyItemDiscount` · `ordering.item.discounted` · `billing.check.updated` |

| State | Behaviour |
|---|---|
| Loading | Apply shows a spinner |
| Empty | Apply disabled until a value and a reason are set |
| Error | `CHECK_DISCOUNT_APPROVAL_REQUIRED` / `ITEM_DISCOUNT_ABOVE_LIMIT` → approval section. `SELF_APPROVAL_NOT_ALLOWED`, `APPROVER_NOT_AUTHORIZED`, `APPROVAL_TOKEN_INVALID`, `REASON_REQUIRED`, `REASON_NOTE_REQUIRED`, `CHECK_DISCOUNT_OFFLINE_LIMIT`. |
| Offline | Both discount operations and `iam_createApproval` are `device`; the PIN is verified locally and again on replay (FR-IAM-006 AC-4) |
| No permission | Without `pricing.discount.apply` the button is hidden; WAITER-style roles would only request (not on POS) |

**Notes**
- Removing a discount uses `bil_removeCheckDiscount` / `ord_removeItemDiscount` from the line ⋮, with the same audit.
- A wrong discount after the invoice is corrected with a credit note, not by editing (EC-016).

## SCR-POS-011 — Refund / void payment

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | CASHIER (`payments.refund.request`, `payments.payment.void` within limit), BRANCH_MANAGER (`payments.refund.approve`, override), list view `payments.refund.view` |
| FRs | FR-PAY-010, FR-PAY-011, FR-POS-013, FR-BIL-006, FR-AUD-003 |
| Edge cases | EC-013, EC-050, EC-054, EC-055 |
| Entry | Payment row ⋮ Void; More › Refunds; invoice search |
| Exits | Back; credit note print |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ ◀ Refunds & voids     [1] ⌕ Invoice no. / order / phone   DHK1-R1-000853     │
├──────────────────────────────────────────────────────────────────────────────┤
│[2] Invoice DHK1-R1-000853 · 12 Dec 19:58 · ৳ 798 · Paid: Cash ৳498, bKash ৳300│
│    [■] 1 Beef Tehari  ৳ 336 (incl. VAT)    [ ] 1 Borhani  ৳ 126              │
│    Refundable left ৳ 798                                                     │
│[3] Refund ৳ 336 to (•) Cash from this shift  ( ) bKash (manual, ref)         │
│    Reason ▾ Quality complaint                                                │
│[4] Status: REQUESTED → needs BRANCH_MANAGER (limit ৳5,000)                   │
│              Approver PIN ● ● ● ●     [ Approve ] [ Reject ]                 │
│[5] Void payment (before invoice, this shift only)                            │
│    bKash ৳300 · 2 min ago · [ Void payment ]                                 │
│[6] Recent refunds: RF-0012 COMPLETED ৳250 · RF-0013 REQUESTED (offline) ···  │
└──────────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Invoice search | By invoice number, order number or customer phone | `bil_listInvoices` · `bil_getInvoice` |
| 2 | Refund selection | Whole invoice, item-based or amount; the amount incl. proportional VAT and charges is computed by the calculator; refundable remainder shown | `bil_getInvoice` |
| 3 | Destination and reason | Cash from the current OPEN shift, or the original manual method with a reference. A reason is mandatory (AC-5). | `aud_listReasonCodes` |
| 4 | Request → approve → complete | Cashier requests. A manager approves within their limit (BRANCH_MANAGER ৳5,000, Q-227); the requester cannot approve their own refund above the threshold. Completion takes cash out of the drawer and issues a credit note (Mushak 6.7). | `pay_requestRefund` · `pay_approveRefund` · `pay_rejectRefund` · `pay_completeRefund` · `payments.refund.requested` · `payments.refund.approved` · `payments.refund.completed` · `billing.credit_note.issued` |
| 5 | Void payment | Only a CAPTURED payment of the current open shift with no invoice issued (FR-PAY-011); otherwise the refund flow is offered | `pay_voidPayment` · `payments.payment.voided` |
| 6 | Recent refunds | Today's refunds with state; reprint credit note (override) | `pay_listRefunds` · `bil_reprintCreditNote` |

| State | Behaviour |
|---|---|
| Loading | Skeleton invoice |
| Empty | "Search an invoice to refund" |
| Error | `REFUND_EXCEEDS_PAID` (EC-050), `REFUND_SELF_APPROVAL_NOT_ALLOWED`, `REFUND_APPROVER_LIMIT_EXCEEDED`, `REFUND_NO_OPEN_SHIFT`, `REFUND_INVOICE_REQUIRED`, `PAYMENT_VOID_NOT_ALLOWED` with "Use a refund instead" (FR-PAY-011 AC-2), `PAYMENT_VOID_APPROVAL_REQUIRED`. |
| Offline | `pay_requestRefund` is `lan`: in LAN_ONLY the refund is stored as REQUESTED and queued; no drawer opens and no credit note prints; the cashier sees "Refund will be completed when back online" (FR-POS-013 AC-2). DEVICE_ONLY: request disabled ("Needs the branch agent"). Approve, complete and void payment are `online-only` and disabled offline. |
| No permission | Approve/Reject appear only to users with `payments.refund.approve` or via the PIN of such a user |

**Notes**
- A refund is never executed offline (Q-160, BR-SYN-010).
- Reprints of invoices days later reproduce the original snapshot with "COPY / REPRINT n" (EC-054).

## SCR-POS-012 — Customer lookup

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | CASHIER — `customers.profile.view`, `customers.profile.edit`; full phone only with `customers.profile.view_pii` |
| FRs | FR-POS-008, FR-CUS-001, FR-CUS-008, FR-ORD-024 |
| Edge cases | none |
| Entry | Cart › Customer; phone order start |
| Exits | Back to SCR-POS-005 with the customer attached |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ Customer                                                            ✕ Esc    │
├──────────────────────────────────────────────────────────────────────────────┤
│[1] Mobile  [ 01712-345678 ]   → +8801712345678   [ Search ]                  │
│[2] Found:  Ayesha R. · 01XXX-XXX678 · 14 visits · last 02 Dec                │
│            Note: "allergic to peanuts" (visible with permission)            │
│                                                   [ Attach to order ]       │
│[3] Not found → Name [            ]                                           │
│    [■] Customer agrees to be contacted by SMS (consent)                      │
│                                         [ Create & attach ]                  │
└──────────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Phone input | BD mobile normalised to E.164; "01712-345678" and "+8801712345678" are the same (FR-CUS-001 AC-1) | `cus_searchCustomers` |
| 2 | Result | Masked phone unless `customers.profile.view_pii`; notes only with permission | `cus_getCustomer` |
| 3 | Create | Minimal profile with consent capture (FR-CUS-008) | `cus_createCustomer` · `cus_recordConsent` · `customers.profile.created` · `customers.consent.changed` |
| — | Attach | Links the profile to the order | `ord_attachCustomer` |

| State | Behaviour |
|---|---|
| Loading | Search spinner |
| Empty | "No customer with this number" → create form |
| Error | `CUSTOMER_PHONE_INVALID`, `CUSTOMER_PHONE_EXISTS` shows the existing profile (AC-2), `CUSTOMER_ANONYMIZED` |
| Offline | Search and create are online reads/`online-only`. Offline, the cashier types name and phone, which are stored on the order only (phone orders keep working, FR-ORD-024); `ord_attachCustomer` (`device`) works only for a customer already cached on the order. |
| No permission | Without `customers.profile.view` only the free-text name/phone on the order is offered |

**Notes**
- Design gap UX-POS-2: no offline customer lookup/create. Proposed: accept in R1 (phone stored on the order, matched to a profile after sync), and document it as a CR note on FR-POS-008.

## SCR-POS-013 — Takeaway queue & collection

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | CASHIER, PACKER — `fulfillment.pickup.view`, `fulfillment.pickup.collect`, `fulfillment.pickup.early_handover` (override) |
| FRs | FR-TKW-002, FR-TKW-006, FR-TKW-001, FR-TKW-003 |
| Edge cases | EC-019 |
| Entry | Home › Takeaway queue |
| Exits | SCR-POS-009 (unpaid order), SCR-POS-007 |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ ◀ Takeaway queue      [1] ⌕ Token / phone / order      All | Preparing | Ready│
├──────────────────────────────────────────────────────────────────────────────┤
│[2] Token  Channel   Customer   Items  Kitchen      Payment   Age             │
│   T-045   POS 🛍     —          2      READY ✓      PAID      14m  [Collected] │
│   T-046   PHONE ☎   Mr. A      4      PREPARING    UNPAID     9m  [Hand over] │
│   T-047   POS 🛍     —          1      READY ✓      UNPAID     6m  [Collect & pay]│
│   ···                                                                        │
│[3] Collected today (18) ›                                                    │
└──────────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Search | Token, phone or order number (FR-TKW-006) | `kit_listPickups` |
| 2 | Queue rows | Ordered by promised time; READY rows highlighted with icon and word. Collected → COLLECTED. Unpaid pay-on-collection → checkout first (AC-1). Not READY → "Hand over early?" confirmation, override and audit (AC-2). | `kit_getPickup` · `kit_collectPickup` · `kit_handOverEarly` · `fulfillment.pickup.created` · `fulfillment.pickup.readied` · `fulfillment.pickup.collected` |
| 3 | Collected list | Today's collected tokens with who and when | `kit_listPickups` |

| State | Behaviour |
|---|---|
| Loading | Skeleton rows |
| Empty | "No takeaway orders waiting" |
| Error | `PICKUP_ALREADY_COLLECTED`: shows who collected it and when (AC-3). `PICKUP_NOT_READY`, `PICKUP_PAYMENT_REQUIRED`, `PICKUP_NOT_COLLECTABLE`. |
| Offline | Collect and early hand-over are `lan`: available in LAN_ONLY; DEVICE_ONLY disables them with "Needs the branch agent" (readiness comes from the KDS through the agent) |
| No permission | Without `fulfillment.pickup.collect` the buttons are hidden |

**Notes**
- Tokens are unique per branch per business day, including offline (FR-TKW-002 AC-1).
- Uncollected takeaway blocks day close until resolved (BR-TKW-005).

## SCR-POS-014 — Sold-out manager

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | CASHIER, SUPERVISOR — `catalog.availability.toggle_sold_out` |
| FRs | FR-POS-011, FR-CAT-010 |
| Edge cases | EC-010, EC-011 |
| Entry | Home › More › Sold-out; long-press a product card |
| Exits | Home |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ ◀ Sold out (86)           ⌕ Search item          [1] Show: All | Sold out (3) │
├──────────────────────────────────────────────────────────────────────────────┤
│[2] Item                    Variant     Status         Until        Reset     │
│   Jali Kabab                —          SOLD OUT  [●]   —            day close │
│   Kacchi Biryani            Full       Available [○]                          │
│   Mutton Rezala             —          SOLD OUT  [●]   21:00        day close │
│   Extra raita (modifier)    —          Available [○]                          │
│[3] Reason (optional) [ Ran out ]   Until [ 21:00 ▾ ]   [■] Reset at day close │
└──────────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Filter | All items or sold-out only | `cat_listSoldOut` |
| 2 | Toggle list | Products, variants and modifiers from the device catalog. A toggle propagates to QR, POS, waiter and kiosk within 5 s online (FR-CAT-010 AC-1). | `cat_getDeviceCatalog` · `cat_setSoldOut` · `catalog.availability.changed` |
| 3 | Options | Optional until-time and reason; reset at day close defaults on (AC-2) | UI-only |

| State | Behaviour |
|---|---|
| Loading | Skeleton rows |
| Empty | "Nothing is sold out" in the sold-out filter |
| Error | `PERMISSION_DENIED` (AC-4); the toggle reverts |
| Offline | `cat_setSoldOut` is `lan`: in LAN_ONLY waiter devices reflect it through the agent (AC-3); in DEVICE_ONLY the change is local to this POS and "Only this device knows" is shown |
| No permission | The screen is read-only with a lock icon |

**Notes**
- Bangla item names in the list; the search matches both languages.

## SCR-POS-015 — Cash movements

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | CASHIER, SUPERVISOR — `cash.movement.paid_in`, `cash.movement.paid_out`, `cash.drawer.no_sale`, `cash.movement.correct` (SUPERVISOR+), view `cash.report.x` |
| FRs | FR-CSH-003, FR-CSH-004, FR-POS-012, FR-AUD-003 |
| Edge cases | EC-053, EC-074 |
| Entry | Home › More › Cash |
| Exits | Home |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ ◀ Cash — Shift #12 · Register R1                                             │
├──────────────────────────────────────┬───────────────────────────────────────┤
│[1] [ Paid-in ] [ Paid-out ] [ No-sale ]│[3] This shift                         │
│                                      │ 19:10 PAID_OUT  ৳ 300  Ice   Rahim    │
│[2] Paid-out                          │ 18:02 PAID_IN   ৳1,000 Change Nasrin  │
│   Amount  ৳ [ 650 ]                  │ 17:55 NO_SALE   —      Coin swap ⋮    │
│   Reason ▾ Market purchase           │ ···                                   │
│   Note    [ vegetables ]             │ No-sale count today: 2                │
│   ⚠ Above ৳500 — manager PIN needed  │                                       │
│                    [ Record ]        │                                       │
└──────────────────────────────────────┴───────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Movement type | Paid-in, paid-out, no-sale drawer open | UI-only |
| 2 | Form | Amount and reason code required; note optional (FR-CSH-003 AC-1). Paid-outs above ৳500 for CASHIER need an override (AC-2). No-sale requires a reason and opens the drawer (FR-CSH-004). | `csh_recordPaidIn` · `csh_recordPaidOut` · `csh_openDrawerNoSale` · `aud_listReasonCodes` · `cash.movement.recorded` |
| 3 | Shift movements | Immutable list; ⋮ Correct records an opposite movement with a reason (AC-3) | `csh_listCashMovements` · `csh_correctCashMovement` |

| State | Behaviour |
|---|---|
| Loading | Skeleton list |
| Empty | "No cash movements in this shift" |
| Error | `CASH_APPROVAL_REQUIRED` → approval sheet; `SHIFT_NOT_OPEN`; `CASH_MOVEMENT_ALREADY_REVERSED`; `CASH_MOVEMENT_NOT_CORRECTABLE`; `REASON_REQUIRED` |
| Offline | Paid-in, paid-out and no-sale are `device` (queued; the drawer kick needs the agent). Correct is `lan`: disabled in DEVICE_ONLY. |
| No permission | Each button is shown only with its permission; no-sale attempts without permission are refused and audited (EC-053) |

**Notes**
- The no-sale count appears on the X/Z report (FR-CSH-004 AC-2).

## SCR-POS-016 — Shift close & X/Z report

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | CASHIER (`cash.shift.close`, `cash.report.x`), BRANCH_MANAGER (`cash.shift.approve_variance`, `cash.report.z`) |
| FRs | FR-CSH-005, FR-CSH-006, FR-CSH-007, FR-POS-012 |
| Edge cases | EC-018, EC-052 |
| Entry | Home › More › Shift close; X report at any time |
| Exits | SCR-POS-002 (locked after close) |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ ◀ Close shift #12 · Rahim · Register R1                 [ X report ] [1]     │
├──────────────────────────────────────────────────────────────────────────────┤
│[2] Open checks (2) · Policy: TRANSFER                                        │
│    T2 Check A ৳498 · T-046 ৳880   → transfer to shift ▾ #13 Sumi (Register R1)│
├───────────────────────────────────────┬──────────────────────────────────────┤
│[3] Count                               │[4] Result                           │
│  Cash by denomination ৳ 12,400 ›       │  Cash   expected ৳12,450            │
│  Card slips total (terminal)  ৳ 6,200  │         counted  ৳12,400  −৳50 ✓    │
│  MFS total (bKash/Nagad)      ৳ 3,100  │  Card   −৳0   MFS  −৳0              │
│                                        │  Within ±৳100 → CLOSED              │
│  Variance note [ coin shortage ]       │  or > ৳100 → PENDING_APPROVAL       │
│                  [ Submit count ]      │  [5] Manager PIN · reason [Approve] │
├───────────────────────────────────────┴──────────────────────────────────────┤
│[6] Z report Z-R1-0158  [ Print ] [ Reprint (COPY) ]                          │
└──────────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | X report | Mid-shift report, resets nothing (FR-CSH-007) | `csh_getXReport` |
| 2 | Open checks | Lists the shift's unpaid checks and the policy: BLOCK (list and stop), TRANSFER (pick a receiving OPEN shift, default), FLAG (leave with the branch for the supervisor) (FR-CSH-006, EC-018) | `csh_getShiftCloseReadiness` |
| 3 | Count | `ShiftCountSheet` by denomination, card-slip total from the terminal settlement (FR-CSH-005 AC-5), MFS total. Blind close (expected hidden until submit) is R2 (FR-CSH-010); in R1 the expected amounts are shown. | `csh_startShiftClose` · `csh_cancelShiftClose` · `cash.shift.closing` · `cash.shift.close_cancelled` |
| 4 | Result | Variance per method. Within ±৳100 → CLOSED; above → PENDING_APPROVAL (AC-2, Q-227). | `csh_closeShift` · `cash.shift.closed` |
| 5 | Variance approval | A user with `cash.shift.approve_variance` other than the cashier approves with a reason | `csh_approveShiftVariance` · `cash.shift.variance_approved` |
| 6 | Z report | Numbered per register; reprints marked COPY (AC-2) | `csh_getZReport` · `csh_reprintZReport` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | No movements: expected = opening float |
| Error | `SHIFT_OPEN_ORDERS` (policy BLOCK, AC-1); `SHIFT_NOT_OPEN`; `SHIFT_NOT_PENDING_APPROVAL`; `SHIFT_SELF_APPROVAL_NOT_ALLOWED`; `CASH_COUNT_TOTAL_MISMATCH` |
| Offline | Start, cancel, close and approve are `lan`: in LAN_ONLY the close is provisional and is recomputed after sync, with any discrepancy going to the conflict queue (AC-4). DEVICE_ONLY: closing is blocked: "Shift close needs the branch agent". |
| No permission | Approve is shown only to holders of `cash.shift.approve_variance`; Z report only with `cash.report.z` |

**Notes**
- After CLOSED, the shift's payments and movements can no longer be voided (AC-3).
- Design gap UX-POS-3: under policy TRANSFER, FR-CSH-006 says "both acknowledging", but the contract has no acknowledgement by the receiving cashier (only `toShiftId` on `csh_closeShift`). Proposed: the receiving cashier confirms with a PIN on the same sheet, recorded as an approval via `iam_createApproval` — CR candidate to clarify.

## SCR-POS-017 — Service requests & QR approvals

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | CASHIER, SUPERVISOR — `dining.service_request.handle`, `ordering.order.accept` |
| FRs | FR-DIN-008, FR-DIN-009, FR-WTR-006, FR-QR-017, FR-QR-008, FR-ORD-005 |
| Edge cases | EC-029, EC-027 |
| Entry | Home › Requests & QR; alert toast |
| Exits | SCR-POS-007 (open the round) |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ ◀ Requests & QR approvals                 [1] QR rounds (2) | Requests (3)   │
├──────────────────────────────────────────────────────────────────────────────┤
│[2] QR round T5 · Round 1 · 3 items · ৳ 940 · waiting 4:20  ⚠ ESCALATED (step 2)│
│    1 Kacchi Biryani (Half) · 1 Borhani · 1 Firni "no nuts" ⚠                  │
│                                   [ Reject ▾ reason ]   [ Accept ]           │
│    QR round T9 · Round 2 · 1 item · ৳ 120 · waiting 0:40                     │
├──────────────────────────────────────────────────────────────────────────────┤
│[3] T5 🔔 Call waiter   1:10  OPEN          [ Acknowledge ] [ Resolve ]       │
│    T3 💧 Water          0:35  ACKNOWLEDGED  · Rina        [ Resolve ]       │
│    T7 🧾 Bill           2:05  ESCALATED     → opens check                    │
└──────────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Tabs | Counts per tab; newest escalations first | UI-only |
| 2 | QR rounds | SUBMITTED QR rounds awaiting acceptance with `EscalationBadge` (neutral < 2 min, warning at 2, danger at 4, with minutes as text). The first wins; the second sees "already handled by …" (FR-WTR-006 AC-2). Reject requires a reason shown to the guest. | `ord_listOrders` · `ord_acceptOrder` · `ord_rejectOrder` · `ordering.order.submitted` · `ordering.order.escalated` · `ordering.order.accepted` · `ordering.order.rejected` |
| 3 | Service requests | `ServiceRequestCard`s with type, table, age, state. A BILL request opens the check (FR-BIL-010). Acknowledge / resolve timestamps feed reports (FR-DIN-009). | `ord_listServiceRequests` · `ord_acknowledgeServiceRequest` · `ord_resolveServiceRequest` · `dining.service_request.raised` · `dining.service_request.escalated` · `dining.service_request.acknowledged` · `dining.service_request.resolved` |

| State | Behaviour |
|---|---|
| Loading | Skeleton cards |
| Empty | "No waiting QR orders" / "No open requests" |
| Error | `ORDER_ACCEPTANCE_NOT_PENDING`: "Already handled by Rina" (AC-2); `REASON_REQUIRED` on reject |
| Offline | Accept/reject are `online-only`; QR ordering is cloud-only, so nothing new arrives while offline (FR-QR-017 AC-4) and the tab shows "QR ordering pauses while offline". Acknowledge/resolve are `lan`. |
| No permission | Without `ordering.order.accept` the QR tab is hidden |

**Notes**
- Alerts: a sound plus a visual badge; the sound can be muted per device but the badge cannot.

## SCR-POS-018 — Sync / offline status

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | CASHIER (own device), BRANCH_MANAGER — `sync.status.view`, `sync.conflict.view`, `sync.offline.extend` |
| FRs | FR-SYN-002, FR-SYN-011, FR-SYN-007, FR-SYN-009, FR-SYN-006 |
| Edge cases | EC-007, EC-024, EC-059, EC-061, EC-063, EC-058 |
| Entry | Tap the `SyncIndicator` or the offline banner |
| Exits | Back |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ ◀ Sync status                                                                │
├───────────────────────────────────────┬──────────────────────────────────────┤
│[1] This device                        │[3] Branch (BRANCH_MANAGER)           │
│   Mode        LAN_ONLY since 19:38    │  Agent  ● LAN_ONLY · v1.4.2 · 0 queue│
│   Cloud sync  last 19:37              │  Device         Mode     Pending     │
│   Pending     7 (oldest 19:38)        │  POS R1         LAN_ONLY  7          │
│   Order numbers  lease 0140–0199 (58) │  Waiter-1       LAN_ONLY  3          │
│   Invoice series DHK1-R1 next 000854  │  KDS-Grill      LAN_ONLY  0          │
│   Catalog v18 · Config v7 · App 2.3.1 │  KDS-Bar  ⚠ Update required          │
│[2] Offline window 12 h · ends 07:38   │[4] Conflicts (1) › PRICE_MISMATCH    │
│   ▓▓▓░░░░░░░ 3 % used                 │                                      │
│   [ Extend (manager) ]                │                                      │
└───────────────────────────────────────┴──────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Device panel | Mode, last cloud sync, outbox size and oldest command, lease range left, invoice counter, versions (FR-SYN-011). On reconnect: "Syncing (n pending)" until empty, then ONLINE (FR-SYN-002 AC-3). | `syn_reportSyncStatus` · `sync.replay.completed` · `sync.replay.stalled` · `sync.command.rejected` |
| 2 | Offline window | Deadline from `offline.max_hours` (12 h); 80 % warning; after it new orders stop until a manager extends with PIN (≤ 24 h per extension) (EC-063) | `syn_extendOfflineWindow` · `sync.offline.extended` |
| 3 | Branch panel | Agent state and every device's mode, backlog and version; "Update required" for apps older than N-1 (AC-2) | `syn_getBranchSyncStatus` · `sync.agent.mode_changed` |
| 4 | Conflicts | Count and kinds of open conflict cases; resolution is in the back office (SCR-ADM) and is online-only | `syn_listConflictCases` · `sync.conflict.raised` · `sync.conflict.resolved` |

| State | Behaviour |
|---|---|
| Loading | Device panel shows immediately from local data; the branch panel shows a skeleton |
| Empty | "All synced" with a check icon |
| Error | `SYNC_OFFLINE_EXTENSION_INVALID`; replay stalled > 30 min after reconnect shows "Sync stuck — support notified" |
| Offline | The device panel is local and always available. The branch panel needs the agent (LAN_ONLY) or the cloud; in DEVICE_ONLY it shows "Branch status unavailable". Extension is `device`. |
| No permission | The branch panel and extension are hidden without `sync.status.view` / `sync.offline.extend` |

**Notes**
- A device whose clock is skewed shows a warning: server time is used for the business day (EC-058).
- Lease low (< 10 numbers) shows a warning before exhaustion (EC-061).

## SCR-POS-019 — Business day close

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | BRANCH_MANAGER — `cash.business_day.close`, `cash.report.z` |
| FRs | FR-CSH-008, FR-POS-003, FR-TKW-006, FR-SYN-011 |
| Edge cases | EC-019, EC-072, EC-035 |
| Entry | Home › More › Day close |
| Exits | Summary print; Home (next business day) |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ ◀ Close business day · Sat 12 Dec 2026 · cutoff 04:00                        │
├──────────────────────────────────────────────────────────────────────────────┤
│[1] Pre-checks                                       [ Refresh ]              │
│   ✓ All shifts closed (3/3)                                                  │
│   ✗ Unpaid takeaway T-046 ৳880          [ Pay ] [ Void ] [ Carry over ▾ reason]│
│   ✓ No PENDING payments                                                      │
│   ⓘ Dine-in T2 session open → carries over automatically                     │
│   ✗ Sync conflict PRICE_MISMATCH (1)    → resolve in Back office              │
│   ✓ Sync backlog empty                                                       │
│   ✓ Parked drafts: 1 older than today   [ Discard ] [ Keep ]                 │
├──────────────────────────────────────────────────────────────────────────────┤
│[2] [ Start close ]   [3] [ Close day ] (enabled when all ✓)  [ Cancel close ]│
│[4] Summary: sales ৳1,84,300 · VAT ৳9,215 · 212 orders · carried over 2  [Print]│
└──────────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Pre-checks | All shifts CLOSED; no PENDING payments; orders settled, voided or carried over with a manager reason; uncollected takeaway resolved; no unresolved sync conflicts (BR-SYN-019); backlog empty | `csh_getBusinessDayCloseReadiness` · `csh_carryOverOrder` |
| 2 | Start close | OPEN → CLOSING | `csh_startBusinessDayClose` · `csh_cancelBusinessDayClose` · `cash.business_day.closing` · `cash.business_day.close_aborted` |
| 3 | Close day | → CLOSED; new orders go to the next business day (AC-2) | `csh_closeBusinessDay` · `cash.business_day.closed` |
| 4 | Summary | Printable and exportable (AC-3); lists carried-over orders (AC-4, AC-6) | `csh_getBusinessDaySummary` |

| State | Behaviour |
|---|---|
| Loading | Each check row shows a spinner |
| Empty | All checks ✓ |
| Error | `BUSINESS_DAY_CLOSE_BLOCKED` with the blocking items listed; `BRANCH_HAS_OPEN_SHIFTS` (AC-1); `BUSINESS_DAY_NOT_CLOSING` |
| Offline | All day-close operations are `online-only`: "Day close needs the internet" (BR-SYN-010). Pre-checks show the last known state. |
| No permission | The screen is hidden without `cash.business_day.close` |

**Notes**
- A business day can cross midnight; the cutoff is `business_day.cutover_time` (EC-072).
- Sold-out items with reset at day close become available again (FR-CAT-010 AC-2).

## SCR-POS-022 — Payments to verify

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | SUPERVISOR, BRANCH_MANAGER — `payments.payment.verify` (or `payments.mfs.verify` for MFS) |
| FRs | FR-PAY-003, FR-PAY-007 |
| Edge cases | EC-051, EC-024 |
| Entry | Home › More › Payments to verify; badge after a sync |
| Exits | Back |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ ◀ Payments to verify (4)          Method: All ▾   Shift: All ▾               │
├──────────────────────────────────────────────────────────────────────────────┤
│[1] Recorded offline  Method        Amount  Reference       Check    Action   │
│   12 Dec 19:41      bKash          ৳ 300   TrxID 8N7A6B5C4D  #0142  [Verify] [Dispute]│
│   12 Dec 19:52      Card (ext.)    ৳ 1,250 Approval 044512  #0150  [Verify] [Dispute]│
│   ···                                                                        │
│[2] Dispute note [ not on merchant statement ]                               │
└──────────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | `VerifyList` | Offline card/MFS payments after sync. Verify against the terminal slip or the bKash/Nagad merchant statement; Dispute opens a case (FR-PAY-003 AC-5, FR-PAY-007 AC-5) | `pay_listPaymentsToVerify` · `pay_verifyPayment` · `payments.payment.verified` · `payments.payment.disputed` |
| 2 | Dispute note | Required for a dispute | UI-only |

| State | Behaviour |
|---|---|
| Loading | Skeleton rows |
| Empty | "Nothing to verify" |
| Error | `PAYMENT_ALREADY_VERIFIED`, `PAYMENT_VERIFICATION_NOT_REQUIRED` |
| Offline | `pay_verifyPayment` is `online-only`: buttons disabled offline with a reason |
| No permission | Hidden without the verify permissions |

**Notes**
- Same data as the back-office list SCR-ADM-044; disputed rows link to the conflict case.

## SCR-POS-023 — Remake / comp dialog

| | |
|---|---|
| App · density | ops POS · touch |
| Roles · permissions | CASHIER requests, SUPERVISOR / BRANCH_MANAGER approve — `ordering.item.remake_comp` (override) |
| FRs | FR-ORD-026, FR-IAM-006, FR-AUD-003 |
| Edge cases | none |
| Entry | Order detail › Remake/comp; cart line ⋮ |
| Exits | Back to SCR-POS-007 |

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ Remake or comp — #0142 T2                                            ✕ Esc   │
├──────────────────────────────────────────────────────────────────────────────┤
│[1] Line: 1 Beef Tehari · SERVED · ৳ 320                                      │
│[2] (•) Remake — new ৳0 line, fired to GRILL with "REMAKE"                    │
│    ( ) Comp — set this line to ৳0 (100 % item discount)                      │
│[3] Reason ▾ Quality — cold                                                   │
│[4] Approver ▾ Nasrin (SUPERVISOR)  PIN ● ● ● ●                               │
│                                         [ Cancel ]  [ Confirm ]             │
└──────────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Line | The selected line with its state and price | `ord_getOrder` |
| 2 | Choice | Remake creates a linked ৳0 line fired at once with a REMAKE flag on KDS and KOT; the original stays billed (AC-1). Comp sets an uninvoiced line to ৳0 with the comped value kept for reports (AC-3). | `ord_remakeItem` · `ord_compItem` · `ordering.item.remade` · `ordering.item.comped` |
| 3 | Reason | Remake/comp reason codes | `aud_listReasonCodes` |
| 4 | Approval | Manager override (AC-2); self-approval is flagged | `iam_createApproval` |

| State | Behaviour |
|---|---|
| Loading | Confirm spinner |
| Empty | Confirm disabled until a reason and PIN are given |
| Error | `APPROVAL_REQUIRED`, `ITEM_INVOICED` → "Already invoiced — use a refund" (AC-4) |
| Offline | Both are `lan`: allowed in LAN_ONLY with cached verifiers; disabled in DEVICE_ONLY |
| No permission | Without an approver with `ordering.item.remake_comp` it cannot be confirmed |

**Notes**
- Every remake and comp writes an audit entry with requester, approver, reason and original line (AC-5).

---

## Not in R1

| ID | Screen | Release |
|---|---|---|
| SCR-POS-020 | Delivery order capture | R2 |
| SCR-POS-021 | Customer-facing display | R3 |
| SCR-POS-024 | Awaiting payment | R2 |
