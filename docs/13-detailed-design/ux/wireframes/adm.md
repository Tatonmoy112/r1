# Wireframes — Admin: restaurant back office

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [ux README](../README.md), [screen inventory](../../../09-ui-ux/app-and-screen-inventory.md), [screen-flows](../screen-flows.md)

The restaurant back office is the `admin` app in the **tenant realm**. Users are OWNER, ORG_ADMIN, BRANCH_MANAGER, ACCOUNTANT, AUDITOR, KITCHEN_MANAGER, HR_MANAGER, MARKETING_MANAGER and SUPERVISOR.

**Shared frame**
- Desktop browser at `admin` density (13 px body, 1366–1920 px). Tablet works at 1024 px with the sidebar collapsed.
- **Left sidebar** in the reference style (parent groups, active item in primary): Dashboard · Organization · Menu & pricing · Staff & roles · Operations · Finance · Reports · Settings · Audit. Groups and items without permission are hidden, not disabled.
- **Top bar:**
  - branch switcher (`Branch ▾`, only the branches in the user's role scope, FR-IAM-004);
  - EN / বাংলা switch (`lang` attribute changes, design-system §6);
  - notifications bell (`ntf_listMyNotifications`);
  - user menu (profile, change password, sign out).
- **Banners at the top of the content area:**
  - amber "TRAINING — <branch> — data is not real sales" while the branch is in TRAINING (FR-PLT-016);
  - red "Read-only: subscription suspended" when the tenant is SUSPENDED (FR-PLT-002 AC-2);
  - red "Support session active: <name>, read-only, until 18:00" while a platform support grant is in use (FR-AUD-006).
- **Connectivity.** Admin is online-only. Without a connection a grey `OfflineBanner` reads "No connection: changes are disabled". Lists keep their last data with "Updated hh:mm" (stale state), and every write button is disabled with the reason "Needs connection".
- **Money.** Admin shows ৳ with two decimals (`৳1,250.00`, FR-CFG-013 AC-2), or Bangla digits when `l10n.digits` is set; the API carries minor units. Tables use tabular numerals.
- **Lists.** Every list uses the reference DataTable (search, filters in the URL, cursor pagination at 25 per page, skeleton while loading, empty state with a primary action).
- **Sensitive actions.** Actions marked Sens in the permissions matrix ask for a reason (`aud_listReasonCodes`). When the user lacks the permission, they also ask for a manager approval, which sends `X-Approval-Token` from `iam_createApproval` (FR-IAM-006).

---

## SCR-ADM-001 — Sign-in, MFA, password reset

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | All tenant staff with an admin login · `public` (sign-in, reset, invitation), `authenticated` (session, change password) |
| FRs | FR-IAM-001, FR-IAM-007, FR-IAM-008, FR-IAM-009, FR-IAM-013 |
| Edge cases | EC-025, EC-067, EC-070 |
| Entry | Direct URL; redirect when the session has expired; invitation or reset link from SMS or email |
| Exits | SCR-ADM-002 (OWNER, BRANCH_MANAGER) or the first permitted page; reset flow; invitation flow |

```text
┌──────────────────────────────────────────────────────────────┐
│  [brand logo]                              EN | বাংলা         │[1]
│        ┌────────────────────────────────────────┐            │
│        │ Sign in to <Tenant>                     │            │
│        │ Email or phone [______________________] │ [2]        │
│        │ Password       [______________] (👁)    │ [3]        │
│        │ [            Sign in            ]       │ [4]        │
│        │ Forgot password?                        │ [5]        │
│        │ ⚠ Invalid credentials                   │ [6]        │
│        └────────────────────────────────────────┘            │
│  Reset: Phone/email [_____] [Send code] → Code [____]        │[7]
│         New password [______] Confirm [______] [Save]        │
│  Invitation: Set password [______] Set PIN [____] [Activate] │[8]
│  Privacy notice (BN | EN) · Terms                            │[9]
│ ─ MFA step (OWNER, ORG_ADMIN) ─────────────────────────────  │
│  Code from your authenticator app [______] [Verify]          │[10]
│  Use a recovery code instead                                 │
│ ─ MFA set-up (first sign-in) ──────────────────────────────  │
│  [QR code]  key: ABCD EFGH …   Code [______] [Confirm]       │[11]
│  Recovery codes: 10 × xxxx-xxxx [Download] [I saved them]    │[12]
└──────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Language switch | Changes the UI language before sign-in; stored in a cookie | UI-only |
| 2 | Email or phone | Accepts an email or a BD phone `01XXXXXXXXX` | UI-only |
| 3 | Password | Masked, show/hide toggle | UI-only |
| 4 | Sign in | Sets the HttpOnly session cookie (FR-IAM-001 AC-1). A suspended tenant signs in read-only | `iam_login`, `iam_getSession` |
| 5 | Forgot password | Opens the reset steps (7) | UI-only |
| 6 | Error line | The same generic text for every failure; locked: "Try again in 15 minutes" (AUTH_ACCOUNT_LOCKED, FR-IAM-007 AC-3) | UI-only |
| 7 | Reset steps | Request a code by SMS or email; complete with a new password. Common passwords are rejected (PASSWORD_TOO_WEAK); completing a reset ends all sessions (FR-IAM-007 AC-2) | `iam_requestPasswordReset`, `iam_completePasswordReset` |
| 8 | Invitation | New staff set a password (admin users) and a PIN for devices. An approver role (manager, owner) needs a PIN of at least 6 digits (PIN_TOO_SHORT_FOR_APPROVER, BR-IAM-019) | `iam_acceptInvitation`, `iam_setOwnPin` |
| 9 | Privacy notice | Link to the privacy notice in Bangla and English on the invitation page, where staff data is collected (NFR-PRIV-001, CR-C40). Wording [Pending G-LEGAL] | UI-only |
| 10 | MFA step | Shown when sign-in returns an MFA challenge (OWNER, ORG_ADMIN; FR-IAM-009 AC-1). Accepts a 6-digit TOTP code or one recovery code. The challenge lasts 5 minutes; after 5 wrong codes it ends (MFA_CHALLENGE_EXPIRED) and the account lockout counts the failures (FR-IAM-009 AC-5). A used recovery code can't be used again (AC-3) | `iam_verifyLoginMfa` |
| 11 | MFA set-up | An OWNER or ORG_ADMIN without a factor gets an enrolment-only session: every other call answers MFA_ENROLMENT_REQUIRED (FR-IAM-009 AC-2). Shows the QR code and the text key; the first valid code confirms the factor | `iam_startMfaEnrolment`, `iam_confirmMfaEnrolment` |
| 12 | Recovery codes | 10 single-use codes, shown once after set-up; the user must tick "I saved them". Regenerating them (in the profile menu) voids the old set (FR-IAM-009 AC-3) | `iam_regenerateMfaRecoveryCodes` |

| State | Behaviour |
|---|---|
| Loading | The button shows a spinner; double submission is blocked |
| Empty | Blank form; focus in the first field |
| Error | Generic credentials error; AUTH_TOKEN_INVALID for an expired reset or invitation link ("This link has expired, ask for a new one"); 429 rate limit |
| Offline | "No connection" banner; Sign in disabled |
| No permission | A user with a device-only profile (e.g. a waiter with phone + PIN only) sees "Your account can't use the admin app" (FR-IAM-013 AC-1) |
| Read-only tenant | After sign-in, the suspended banner shows and every write action is disabled |

**Notes**
- The reset request always answers "If the account exists, a code was sent", so it never shows whether an account exists.
- Bangla labels are about 30 % longer: the card is 420 px wide with labels above the fields.
- `autocomplete="username"` and `"current-password"`; the error is announced with `aria-live="assertive"`.
- MFA (CR-007): the code field uses `autocomplete="one-time-code"` and `inputmode="numeric"`. No SMS option in R1 (Q-171 → R2). A user who lost the authenticator and the recovery codes asks the OWNER to reset MFA (SCR-ADM-010); a sole OWNER is recovered through the platform emergency path (FR-PLT-011).

---

## SCR-ADM-002 — Owner dashboard

| | |
|---|---|
| App · density | admin (back office) · admin (responsive to phone width) |
| Roles · permissions | OWNER, BRANCH_MANAGER · `reports.dashboard.view` |
| FRs | FR-RPT-011, FR-RPT-014, FR-NTF-001 |
| Edge cases | EC-072 |
| Entry | Landing page after sign-in for OWNER and BRANCH_MANAGER; sidebar "Dashboard" |
| Exits | SCR-ADM-028 (tile drill-down), SCR-ADM-030 (sync alert), SCR-ADM-044 (payments to verify), SCR-ADM-027 (open shifts) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Dashboard   Branch [All my branches ▾]  Business day: 21 Dec (OPEN)    │[1]
│─────────────────────────────────────────────────────────────────────────│
│ ┌ Net sales ────┐┌ Orders ───────┐┌ Avg check ────┐┌ Open tables ───┐  │[2]
│ │ ৳84,250.00    ││ 132           ││ ৳638.26       ││ 9 / 24         │  │
│ │ ▲ 12% vs last ││ QR 41 POS 70  ││               ││                │  │
│ │ Fri · 14:05   ││ updated 14:05 ││ updated 14:05 ││ updated 14:06  │  │
│ └───────────────┘└───────────────┘└───────────────┘└────────────────┘  │
│ Channel mix  ▇▇▇▇▇ POS 53%  ▇▇▇ QR 31%  ▇▇ Waiter 16%                    │[3]
│ Sales by hour  ▁▂▃▅▇▆▃▂▄▆▇▅▂                                           │[4]
│ Alerts                                                                 │[5]
│  ⚠ 2 payments to verify (offline MFS)                  [Review]        │
│  ⚠ KDS-2 offline since 13:52                            [Devices]       │
│  ⓘ Shift of Cashier R. open since 08:00                [Shifts]         │
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Scope | Branch selector (all branches in scope, or one) and the current business day with its state | `org_listBranches`, `csh_listBusinessDays` |
| 2 | KPI tiles | Net sales, orders, average check, open tables. The definitions come from FR-RPT-014 (an ⓘ shows the definition). Each tile shows the time of its freshest data (FR-RPT-011 AC-2) | `rpt_getOwnerDashboard`, `rpt_listMetricDefinitions` · `billing.invoice.issued`, `payments.payment.captured`, `dining.session.opened`, `dining.session.closed` |
| 3 | Channel mix | Bar with percentage labels | `rpt_getOwnerDashboard` |
| 4 | Sales by hour | Small bar chart; hours follow the business day, which can cross midnight (EC-072) | `rpt_getOwnerDashboard` |
| 5 | Alerts | From the notification centre: payments to verify, devices offline, open conflicts, open shifts. Each has a fix link | `ntf_listMyNotifications`, `ntf_acknowledgeNotification` · `notifications.notification.created`, `sync.conflict.raised`, `org.device.went_offline` |

| State | Behaviour |
|---|---|
| Loading | Tile skeletons; the charts show grey bars |
| Empty | Before the first order of the day: tiles show ৳0.00 with "No sales yet today" |
| Error | Per-tile error with [Retry]; the other tiles still show |
| Offline | Online-only. The last values stay, with "Updated 14:05 — offline" in attention colour |
| No permission | A user without `reports.dashboard.view` lands on their first permitted page instead |
| Stale data | After reconnection "Updated X ago" until the refresh completes |
| Training | Training orders are not counted (FR-PLT-016 AC-1); the training banner explains that the tiles show live data only |

**Notes**
- Q-127 is still open (separate mobile dashboard vs responsive). This wireframe is responsive: at < 600 px the tiles stack in 2 columns and the charts go below.
- Charts follow the dataviz rules: direct labels and values in text, no colour-only meaning.
- Amounts are not rounded on the dashboard; cash rounding applies only to cash tenders.

---

## SCR-ADM-003 — Brands

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | ORG_ADMIN, OWNER · `org.brand.manage`, `config.theme.manage` |
| FRs | FR-ORG-001, FR-CFG-011 |
| Edge cases | none |
| Entry | Sidebar Organization → Brands |
| Exits | SCR-ADM-004 (branches of the brand) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Brands                                                   [+ New brand]  │[1]
│ ┌ Brand list ──────────┐ ┌ Brand: Test Kitchen ───────────────────────┐ │
│ │ ▓ Test Kitchen  ● 2br│ │ Name EN [Test Kitchen]  BN [টেস্ট কিচেন]    │ │[2]
│ │ ▓ Test Café     ● 1br│ │ Code [TK] (locked)   Logo ▓ [Upload]        │ │
│ │                      │ │ Theme                                        │ │[3]
│ │                      │ │  Primary [#486AB8] ■  Accent [#F5A623] ■     │ │
│ │                      │ │  Contrast with white text: 5.21:1 ✓ AA       │ │[4]
│ │                      │ │  Preview: [ Add to cart ] [ Order ] badge    │ │[5]
│ │                      │ │ [Archive brand]              [Save]          │ │[6]
│ └──────────────────────┘ └──────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | New brand | Name EN/BN and code; a duplicate code returns BRAND_CODE_TAKEN | `org_createBrand` · `org.brand.changed` |
| 2 | Profile | Bilingual name; logo upload (PNG, SVG or WebP, ≤ 1 MB; BRAND_ASSET_INVALID otherwise) | `org_listBrands`, `org_getBrand`, `org_updateBrand`, `org_uploadBrandAsset` |
| 3 | Theme | Primary and accent colours; the theme belongs to the brand (CR-C15) | `org_setBrandTheme` |
| 4 | Contrast guard | Computed live. Below 4.5:1 the save is refused with CONTRAST_TOO_LOW and a suggested darker shade (FR-CFG-011 AC-2) | `org_setBrandTheme` |
| 5 | Preview | Storefront button, badge and receipt header with the chosen colours | UI-only |
| 6 | Archive | Blocked while the brand has active branches (BRAND_HAS_ACTIVE_BRANCHES) | `org_archiveBrand` |

| State | Behaviour |
|---|---|
| Loading | Skeleton list and form |
| Empty | "Create your first brand to add branches" (FR-ORG-001 AC-1) |
| Error | Field errors inline; save errors at the top of the form |
| Offline | Disabled writes, stale list |
| No permission | Without `org.brand.manage` the form is read-only; without `config.theme.manage` the theme section is read-only (MARKETING_MANAGER may hold only the theme) |

**Notes**
- Status and danger colours can't be themed (design-system §3).
- The logo is uploaded as a file (`org_uploadBrandAsset`, CR-005); the returned URL is saved on the brand. SVG files are sanitised.
- The colour inputs have a text field (hex) for keyboard users, not only a colour picker.

---

## SCR-ADM-004 — Branches

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | ORG_ADMIN, BRANCH_MANAGER (own branch) · `org.branch.manage`, `org.branch.toggle_open` |
| FRs | FR-ORG-002, FR-ORG-003, FR-PLT-006, FR-PLT-016 |
| Edge cases | EC-065, EC-072 |
| Entry | Sidebar Organization → Branches |
| Exits | SCR-ADM-005 (floor plan), SCR-ADM-043 (go-live), SCR-ADM-021 (branch settings) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Branches   2 of 3 used (plan)                          [+ New branch]   │[1]
│ Branch           Brand         Mode      Status    Today                │[2]
│ Gulshan          Test Kitchen  LIVE      OPEN      12:00–23:30   ⋮      │
│ Dhanmondi        Test Kitchen  TRAINING  SETUP     —             ⋮      │
│─────────────────────────────────────────────────────────────────────────│
│ Gulshan — Tabs [Profile] [Hours] [Holidays] [Closures]                  │[3]
│ Profile: Name EN/BN [__] Address [__] Area [Gulshan ▾] Geo [23.79,90.41]│
│  Legal entity [Test Kitchen Ltd ▾]  BIN [000000000-0101] Phone [__]     │[4]
│  Timezone Asia/Dhaka   Business day cut-over [04:00]                    │
│ Hours: Fri [12:00]–[16:00] + [18:00]–[23:30]   Sat … [Copy to all]      │[5]
│ Closures: Channel [QR ▾] Pause until [20:30] Reason [Kitchen full ▾]    │[6]
│           [Pause]   Active: QR paused until 20:30 [End now]             │
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | New branch | Creates a branch in SETUP + TRAINING. At the plan limit: LIMIT_REACHED with "Upgrade or ask support" (FR-PLT-006 AC-1) | `org_createBranch` · `org.branch.created` |
| 2 | Branch list | Mode TRAINING/LIVE, status and today's hours | `org_listBranches` · `org.branch.changed`, `org.branch.went_live` |
| 3 | Profile | Bilingual name, address, geo, contact, brands served (one primary) | `org_getBranch`, `org_updateBranch`, `org_setBranchBrands` |
| 4 | Legal and tax | Legal entity (create inline) and BIN, validated by format ([Verify] rules, FR-ORG-002 AC-3) | `org_listLegalEntities`, `org_createLegalEntity`, `org_updateLegalEntity` |
| 5 | Hours and holidays | Several periods per day, overnight periods allowed (EC-072); holidays add closed dates | `org_getOperatingHours`, `org_setOperatingHours`, `org_listHolidays`, `org_addHoliday`, `org_removeHoliday` |
| 6 | Closures | Pause the whole branch or one channel until a time, with a reason. Reopens automatically (FR-ORG-003 AC-2); audited | `org_listClosures`, `org_closeTemporarily`, `org_reopen` · `org.channel.closed`, `org.channel.reopened` |

| State | Behaviour |
|---|---|
| Loading | Skeleton list and tabs |
| Empty | "No branches yet" with [+ New branch] |
| Error | BRANCH_CODE_TAKEN, BRANCH_PRIMARY_BRAND_REQUIRED, CLOSURE_ALREADY_ACTIVE shown inline |
| Offline | Disabled writes, stale list |
| No permission | BRANCH_MANAGER sees only their branches; [+ New branch] is hidden; the Closures tab needs `org.branch.toggle_open` |

**Notes**
- A SETUP branch is hidden from customer channels; paired devices and staff-preview QR codes still reach it in TRAINING (CR-C03).
- The business-day cut-over (`business_day.cutover_time`) explains why 00:30 sales belong to the previous day.
- Bangla address lines wrap; the geo field has a "Pick on map" link (online map tile, optional).

---

## SCR-ADM-005 — Floor plan editor

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | BRANCH_MANAGER, ORG_ADMIN · `org.floor.manage` |
| FRs | FR-ORG-004, FR-ORG-005, FR-DIN-001 |
| Edge cases | none |
| Entry | Sidebar Organization → Floor plan; link from SCR-ADM-004 |
| Exits | SCR-ADM-006 (QR codes for the tables) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Floor plan — Gulshan   Floor [Ground ▾] [+ Floor]   [+ Zone] [+ Table]  │[1]
│ ┌ Canvas (grid 20 px) ───────────────────────────────┐┌ Table 05 ──────┐ │
│ │  Zone: Window ┄┄┄┄┄┄┄┄┄┄┄┄┄                        ││ Label [05]     │ │[3]
│ │   ┌──┐ ┌──┐ ┌────┐                                 ││ Seats [4]      │ │
│ │   │01│ │02│ │ 05 │◀ selected                       ││ Zone [Window ▾]│ │
│ │   └──┘ └──┘ └────┘                                 ││ Shape (•)□ ( )○│ │
│ │  Zone: Family ┄┄┄┄┄┄┄┄┄┄┄┄┄                        ││ [■] Combinable │ │
│ │   ┌──────┐ ┌──────┐                                ││ [■] Active     │ │
│ │   │  10  │ │  11  │                                ││ [Archive]      │ │
│ └────────────────────────────────────────────────────┘└────────────────┘ │
│ Unsaved changes: 2 tables moved            [Discard]  [Save layout]      │[4]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Floor and zone tools | Select, add, rename and archive floors and zones. A floor with tables can't be archived (FLOOR_HAS_TABLES, FR-ORG-004 AC-1) | `org_listFloors`, `org_createFloor`, `org_updateFloor`, `org_archiveFloor`, `org_createZone`, `org_updateZone`, `org_archiveZone` |
| 2 | Canvas | Drag tables on a grid; arrow keys move the selected table by one grid step (keyboard alternative) | `org_listTables` · `org.table.changed`, `org.floor.changed` |
| 3 | Table panel | Label (unique per branch: TABLE_LABEL_EXISTS), seats, optional zone on the same floor (ZONE_NOT_ON_FLOOR; CR-C05), shape, combinable, active. A table with an open session can't be deactivated (TABLE_IN_USE) | `org_createTable`, `org_updateTable`, `org_archiveTable` |
| 4 | Save layout | Saves moved positions as one batch of table updates; the floor views on POS and waiter update by realtime (FR-ORG-005 AC-3) | `org_updateTable` · `org.table.changed` |

| State | Behaviour |
|---|---|
| Loading | Grey canvas skeleton |
| Empty | "No floors yet: add a floor, then tables" with [+ Floor] |
| Error | Per-table error badge on the canvas; the save reports which tables failed |
| Offline | Canvas read-only, stale |
| No permission | Read-only canvas without tools |
| Conflict | Another manager changed the layout: "Layout changed by <name>. Reload?" (412 on version) |

**Notes**
- A table belongs to a floor; its zone is optional (CR-C05).
- The canvas has a list view alternative (table of tables) for screen-reader users and quick bulk edits.
- Table labels are short codes; Bangla digits follow `l10n.digits` on guest screens only.

---

## SCR-ADM-006 — Table QR codes

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | BRANCH_MANAGER · `qr.code.manage` |
| FRs | FR-QR-001 |
| Edge cases | EC-025 |
| Entry | Sidebar Organization → Table QR codes; link from SCR-ADM-005 |
| Exits | Download or print the PDF |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Table QR codes — Gulshan      Floor [All ▾]    [Print selected] [Print all]│[1]
│ [■] Table   Zone     QR                Last generated     Actions        │[2]
│ [■] 01      Window   ▓▓ (preview)      02 Dec 10:14       [Regenerate]   │[3]
│ [ ] 02      Window   ▓▓                02 Dec 10:14       [Regenerate]   │
│ [■] 05      Window   ▓▓                21 Dec 09:02 ●new  [Regenerate]   │
│ ···                                                                      │
│ Print layout: (•) A4, 6 per page  ( ) Table tent  Language [EN+BN ▾]     │[4]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Print selected / all | Produces a PDF with one labelled code per table (FR-QR-001 AC-1) | `ord_printTableQrCodes` |
| 2 | Table list | All active tables with their QR | `org_listTables`, `ord_getTableQrCode` |
| 3 | Regenerate | Issues a new signed token; the old QR stops resolving at once (AC-2). This is how a QR is revoked (CR-C24). Confirmation: "Printed codes for table 05 will stop working" | `ord_regenerateTableQrCode` · `dining.table.qr_regenerated` |
| 4 | Print layout | A4 sheet or table tent; bilingual caption "Scan to order / অর্ডার করতে স্ক্যান করুন" and the table label | UI-only |

| State | Behaviour |
|---|---|
| Loading | Row skeletons |
| Empty | "No tables yet" with a link to SCR-ADM-005 |
| Error | Per-row error; PDF generation errors with [Retry] |
| Offline | Online-only: actions disabled |
| No permission | The menu item is hidden without `qr.code.manage` |

**Notes**
- QR codes carry only a signed table token; a tampered token shows the generic "invalid code" page and is logged (FR-QR-001 AC-3).
- Each code has a human-readable short URL under it as a fallback.
- The QR preview has `alt="QR code for table 05"`.

---

## SCR-ADM-007 — Stations & routing

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | KITCHEN_MANAGER, BRANCH_MANAGER · `org.station.manage`, `kitchen.station.configure` |
| FRs | FR-ORG-006, FR-KIT-001, FR-ORG-010, FR-CFG-006 |
| Edge cases | EC-041 |
| Entry | Sidebar Organization → Stations & routing |
| Exits | SCR-ADM-008 (devices), SCR-ADM-009 (printers), SCR-ADM-013 (product routing) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Stations — Gulshan                                       [+ Station]    │[1]
│ Station   Type     Output        KDS devices   Printer       Status     │[2]
│ KITCHEN   HOT      KDS+PRINT     KDS-1         KOT-Kitchen   ● ok       │
│ GRILL     HOT      KDS           KDS-2         —             ● ok       │
│ BAR       DRINKS   PRINT         —             KOT-Bar       ● ok       │
│ EXPO      EXPO     KDS           KDS-3         —             ● ok       │
│ DESSERT   COLD     —             —             —             ⚠ unmonitored│[3]
│─────────────────────────────────────────────────────────────────────────│
│ Routing overrides (this branch)                         [+ Override]    │[4]
│ Category/product        Default station   Branch station                │
│ Grills ▸ Chicken tikka  GRILL             TANDOOR ▾                     │
│ Default station for unrouted items: [KITCHEN ▾]                         │[5]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | New station | Name EN/BN, station type (or create a type), output mode | `org_listStationTypes`, `org_createStationType`, `org_createStation` · `org.station.changed` |
| 2 | Station table | Output mode KDS / PRINT / KDS+PRINT (`org.station.output_mode`, CR-C24), bound KDS devices and printer | `org_listStations`, `org_updateStation`, `org_setStationDevices`, `org_listDevices`, `org_listPrinters` |
| 3 | Unmonitored warning | A station with no KDS and no printer: tickets are still created but an alert is raised (FR-KIT-001 AC-4); activating KDS fails the dependency check (FR-ORG-006 AC-1) | `cfg_checkDependencies` |
| 4 | Routing overrides | Per category or product, the branch station that replaces the default (FR-KIT-001 AC-1) | `cat_getStationRouting`, `cat_setStationRouting` |
| 5 | Default station | Fallback for items with no route; a config warning goes to the KITCHEN_MANAGER (AC-3) | `cat_setStationRouting` |

| State | Behaviour |
|---|---|
| Loading | Table skeleton |
| Empty | Template stations exist (KITCHEN, GRILL, BAR, EXPO); otherwise "Add your first station" |
| Error | STATION_TYPE_CODE_TAKEN, STATION_DEVICE_INVALID (the device is not a KDS of this branch), CATALOG_ROUTING_STATION_INVALID inline |
| Offline | Disabled writes, stale |
| No permission | KITCHEN_MANAGER without `org.station.manage` can edit routing only |
| Archive with open tickets | Open tickets stay until done; new items go to the fallback station (FR-ORG-006 AC-2) |

**Notes**
- Routing changes take effect for devices only after the next catalog publish (SCR-ADM-015). The page says so in a hint.
- A shared printer between stations is allowed with a warning (FR-ORG-010 AC-2).
- Station names show on KDS headers: keep them short (≤ 12 characters recommended).

---

## SCR-ADM-008 — Devices

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | BRANCH_MANAGER · `org.device.view`, `org.device.pair`, `org.device.revoke`, `cash.register.manage` |
| FRs | FR-ORG-007, FR-ORG-008, FR-ORG-009, FR-PLT-006, FR-CSH-001 |
| Edge cases | EC-021, EC-065, EC-067 |
| Entry | Sidebar Organization → Devices |
| Exits | SCR-ADM-007 (station binding), SCR-ADM-030 (device sync detail) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Devices — Gulshan   11 of 12 (plan)          [+ Add device] [Registers] │[1]
│ Name       Type     Mode     Station  Status   Last seen   App   ⋮      │[2]
│ POS-1      POS      POS      —        ACTIVE   now         1.4.2 ⋮      │
│ Waiter-A   PHONE    WAITER   —        ACTIVE   2 min       1.4.2 ⋮      │
│ KDS-2      TABLET   KDS      GRILL    OFFLINE  13:52       1.4.1 ⋮      │[3]
│ Agent-01   AGENT    —        —        ACTIVE   now         2.0.0 ⋮      │
│─────────────────────────────────────────────────────────────────────────│
│ Add device: Name [Waiter-B] Mode [WAITER ▾] → [Create & get code]       │[4]
│   Pairing code  4 8 2 7 1 9   expires in 14:32   [New code]             │
│ Profile (POS-1): Language [bn ▾] Receipt printer [Receipt-1 ▾]          │[5]
│   Auto-lock [2 min]  Register [Register 1 ▾]                            │
│ [Suspend] [Revoke device…]                                              │[6]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Add device / limit | Shows usage against the plan limit; at the limit: LIMIT_REACHED (FR-ORG-007 AC-3, EC-065) | `org_createDevice`, `plt_getEntitlements` |
| 2 | Device list | Type, mode, station, status, last seen, app version (old versions flagged "Update required") | `org_listDevices`, `org_getDevice` · `org.device.paired`, `org.device.changed`, `org.device.went_offline` |
| 3 | Offline status | No heartbeat for 10 min in opening hours → OFFLINE with the last-seen time (FR-ORG-009 AC-2) | `org_listDevices` · `org.device.went_offline` |
| 4 | Pairing code | 6-digit code, valid **15 minutes** (CR-C01), single use; countdown shown | `org_issuePairingCode` |
| 5 | Profile | Mode, station, printers, language, auto-lock; applied without re-pairing within 60 s (FR-ORG-008 AC-2). POS devices bind to a register | `org_updateDevice`, `csh_listRegisters`, `csh_bindRegister`, `csh_unbindRegister` · `cash.register.bound`, `cash.register.unbound` |
| 6 | Suspend / Revoke | Both need a reason and are audited. Revoke: the device may upload its outbox and confirm the wipe, then nothing more (CR-C02) | `org_suspendDevice`, `org_reactivateDevice`, `org_revokeDevice` · `org.device.suspended`, `org.device.revoked` |
| — | Registers drawer | Create registers, set the invoice prefix, bind to a POS device; a register with an open shift can't be unbound (REGISTER_HAS_OPEN_SHIFT) | `csh_createRegister`, `csh_updateRegister`, `csh_archiveRegister` |

| State | Behaviour |
|---|---|
| Loading | Table skeleton |
| Empty | "No devices yet. Add one and enter the pairing code on the device" |
| Error | DEVICE_NOT_PENDING (code requested for an active device), REGISTER_ALREADY_BOUND, REGISTER_DEVICE_NOT_POS inline |
| Offline | Disabled writes, stale list |
| No permission | `org.device.view` only: no add, profile or revoke actions |
| Lost device | Revoke dialog explains: "Unsynced orders on this device will upload first if it reconnects; then it is wiped" (EC-021) |

**Notes**
- The pairing code is shown large (monospace, tabular digits) so it can be read across a counter.
- The edge agent appears as an AGENT device; its certificate and update state are on SCR-ADM-030.
- The revoke dialog needs a reason code and a typed device name.

---

## SCR-ADM-009 — Printers & peripherals

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | BRANCH_MANAGER · `org.printer.manage`, `devices.printer.test`, `kitchen.ticket.reprint` |
| FRs | FR-ORG-010, FR-INT-001, FR-INT-002, FR-KIT-006 |
| Edge cases | EC-005, EC-040, EC-071 |
| Entry | Sidebar Organization → Printers |
| Exits | SCR-ADM-007 (station binding), SCR-ADM-022 (templates) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Printers — Gulshan                                       [+ Printer]    │[1]
│ Name         Connection        Width  Role       Station   Status        │[2]
│ Receipt-1    LAN 192.168.1.50  80 mm  RECEIPT    —         ● ready       │
│ KOT-Kitchen  LAN 192.168.1.51  80 mm  KOT        KITCHEN   ⚠ paper out   │[3]
│ KOT-Bar      USB @ Agent-01    58 mm  KOT        BAR       ● ready       │
│ Actions: [Test print] [Test drawer kick] [Edit] [Archive]               │[4]
│─────────────────────────────────────────────────────────────────────────│
│ Print queue (last 2 h)   Filter: Failed ▾                               │[5]
│ 13:58 KOT #A-112 → KOT-Kitchen  FAILED (paper out)  [Retry] [Cancel]    │
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Add printer | Connection (LAN IP and port, or USB through the agent), paper width 58/80 mm, role (RECEIPT, KOT, LABEL), code page / bitmap mode for Bangla | `org_createPrinter` · `org.printer.changed` |
| 2 | Printer list | Status from the agent: ready, offline, paper out, cover open | `org_listPrinters` |
| 3 | Fault | A fault keeps jobs queued; the job retries without a duplicate printout (FR-INT-001 AC-3) | `org_listPrinters` · `kitchen.print_job.failed` |
| 4 | Test print / drawer kick | Prints a test page with Bangla and English text, or reports the error (FR-ORG-010 AC-1); kicks the drawer on a receipt printer | `intg_testPrint`, `intg_testDrawerKick` |
| 5 | Print queue | Failed and pending jobs; retry or cancel with a reason. A retried job is marked REPRINT on paper (EC-040, CR-C22) | `kit_listPrintJobs`, `kit_retryPrintJob`, `kit_cancelPrintJob` |
| — | Edit / archive | A printer bound to a station or a device profile can't be archived (PRINTER_IN_USE) | `org_updatePrinter`, `org_archivePrinter` |

| State | Behaviour |
|---|---|
| Loading | Table skeleton |
| Empty | "No printers yet. Every branch that prints needs the edge agent" (FR-INT-001 AC-5) |
| Error | Test print failure shows the agent's reason ("Printer not reachable at 192.168.1.51") |
| Offline | The admin is online-only, but test print runs through the agent (`lan`): when the cloud is down the button is disabled here and available on the edge status page |
| No permission | Without `devices.printer.test` the test buttons are hidden |

**Notes**
- The go-live checklist needs a successful Bangla + English test print for every printer (FR-PLT-016 item 5). The last successful test time shows per printer.
- Long Bangla names on 58 mm paper wrap per template rules (EC-071).
- Printer status uses icon + text (never colour alone).

---

## SCR-ADM-010 — Users & staff

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | ORG_ADMIN, HR_MANAGER, OWNER, BRANCH_MANAGER (own branch) · `iam.user.manage`, `iam.user.reset_pin`, `iam.session.revoke`, `iam.user.reset_mfa` (OWNER) |
| FRs | FR-IAM-013, FR-IAM-002, FR-IAM-008, FR-IAM-009, FR-PLT-006 |
| Edge cases | EC-069, EC-070 |
| Entry | Sidebar Staff & roles → Staff |
| Exits | SCR-ADM-011 (role assignment) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Staff   38 of 40 users (plan)                            [+ Add staff]  │[1]
│ ⌕ [name, code, phone]   Branch ▾   Role ▾   Status ▾                    │
│ Code   Name            Phone          Roles            Branches  Status │[2]
│ E-014  Rahim Uddin     01X-XXXX-1234  CASHIER          Gulshan   ACTIVE │
│ E-022  Sumi Akter      01X-XXXX-5678  WAITER           Gulshan   ACTIVE │
│ E-031  Karim Hossain   01X-XXXX-9012  SUPERVISOR       2 branches LOCKED│[3]
│─────────────────────────────────────────────────────────────────────────│
│ Drawer: Sumi Akter                                                      │[4]
│  Code [E-022] Name EN [__] BN [__] Phone [__] Email (optional) [__]     │
│  Admin login [ ] (device PIN only)   Branches [■] Gulshan [ ] Dhanmondi  │
│  [Send invitation] [Reset PIN] [Sign out all sessions] [Deactivate]     │[5]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Add staff | Name, phone, optional email, employee code, branches. At the user limit: LIMIT_REACHED | `iam_createUser` · `iam.user.created` |
| 2 | Staff list | Filters by branch, role, status | `iam_listUsers` · `iam.user.changed`, `iam.user.deactivated` |
| 3 | PIN lockout | A user locked on a device after 5 wrong PINs shows LOCKED with the device (EC-069) | `iam_getUser` · `iam.device_pin.locked_out` |
| 4 | Profile drawer | Edit profile and branch assignment. "Admin login" off = device PIN only (FR-IAM-013 AC-1). Duplicate phone or email: USER_LOGIN_TAKEN | `iam_getUser`, `iam_updateUser`, `iam_setUserBranches` |
| 5 | Actions | Invitation by SMS or email; Reset PIN (the user sets a new one at next device sign-in); sign out all sessions; Reset MFA for an OWNER or ORG_ADMIN who lost the authenticator (OWNER only, needs a reason; the user sets up MFA again at next sign-in; not for yourself, MFA_SELF_RESET_NOT_ALLOWED; FR-IAM-009 AC-4); deactivate (ends sessions at once, history keeps the name, FR-IAM-013 AC-2). The owner can't be deactivated (USER_OWNER_PROTECTED) | `iam_sendInvitation`, `iam_resetPin`, `iam_resetUserMfa`, `iam_listUserSessions`, `iam_revokeUserSessions`, `iam_deactivateUser`, `iam_reactivateUser` · `iam.user.pin_changed`, `iam.session.revoked` |

| State | Behaviour |
|---|---|
| Loading | Table skeleton |
| Empty | Only the owner: "Add your staff so they can use the POS and waiter apps" |
| Error | Field errors inline |
| Offline | Disabled writes, stale list |
| No permission | BRANCH_MANAGER sees and edits only staff of their branches; without `iam.user.reset_pin` the Reset PIN button is hidden |

**Notes**
- Phone numbers are masked in the list (last 4 digits); the full value shows in the drawer.
- Q-170 (is a PIN unique per branch?) is still open; the UI doesn't depend on it.
- PINs are never shown or set by an admin; only a reset is possible.

---

## SCR-ADM-011 — Roles & permissions

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | OWNER, ORG_ADMIN · `iam.role.manage`, `iam.role.assign` |
| FRs | FR-IAM-003, FR-IAM-004, FR-IAM-005, FR-IAM-006 |
| Edge cases | EC-025 |
| Entry | Sidebar Staff & roles → Roles |
| Exits | SCR-ADM-010 (users with this role), SCR-ADM-019 (role limits) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Roles                                    [+ Custom role from template ▾] │[1]
│ ┌ Roles ──────────────┐ ┌ Senior Cashier (custom, from CASHIER) ───────┐ │
│ │ OWNER        system │ │ Name EN/BN [__]                              │ │[2]
│ │ BRANCH_MANAGER      │ │ Permissions  ⌕ [filter]   Sens  Reason        │ │[3]
│ │ CASHIER             │ │ ▸ Ordering                                   │ │
│ │ Senior Cashier ●    │ │   [■] ordering.order.create                  │ │
│ │ WAITER              │ │ ▸ Pricing                                    │ │
│ │ ···                 │ │   [■] pricing.discount.apply_above_limit  S  R│ │
│ │                     │ │ Holders (4)  Rahim U. · Gulshan  [+ Assign]  │ │[4]
│ │                     │ │ [Archive role]                 [Save]        │ │
│ └─────────────────────┘ └──────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | New role | Copy from a role template or an existing role (FR-IAM-003) | `iam_listRoleTemplates`, `iam_createRole` · `iam.role.changed` |
| 2 | Role list | System templates (copied at tenant creation) and custom roles | `iam_listRoles`, `iam_getRole` |
| 3 | Permission tree | Grouped by area, with the Sens / Reason / Ovr flags of the matrix. You can only grant permissions you hold (CANNOT_GRANT_UNHELD_PERMISSION, FR-IAM-003 AC-3); platform permissions never appear (PERMISSION_REALM_INVALID) | `iam_listPermissions`, `iam_updateRole`, `iam_setRolePermissions` |
| 4 | Holders and assignment | Assign the role to a user with a scope: whole tenant, a brand or chosen branches (FR-IAM-004) | `iam_listRoleAssignments`, `iam_assignRole`, `iam_setAssignmentBranches`, `iam_revokeRoleAssignment` · `iam.role_assignment.changed` |
| — | Archive | Blocked while the role has holders (ROLE_IN_USE) | `iam_archiveRole` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | Never empty after onboarding (templates exist) |
| Error | ROLE_CODE_TAKEN, CANNOT_GRANT_UNHELD_PERMISSION inline next to the permission |
| Offline | Disabled writes |
| No permission | Read-only without `iam.role.manage`; the assign button needs `iam.role.assign` |
| Separation of duties | Warning when a role combines refund request and approve (permissions-matrix §4) |

**Notes**
- Discount and paid-out limits per role are settings (SCR-ADM-019), linked from here.
- Each permission shows its plain-language description from the catalog; the code is secondary text.
- The tree is a list of checkboxes with group headings, usable by keyboard.

---

## SCR-ADM-012 — Menus & categories

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | ORG_ADMIN · `catalog.menu.manage` |
| FRs | FR-CAT-001, FR-CAT-002, FR-CAT-016 |
| Edge cases | none |
| Entry | Sidebar Menu & pricing → Menus |
| Exits | SCR-ADM-013 (products in a category), SCR-ADM-015 (publish) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Menus & categories   Brand [Test Kitchen ▾]   DRAFT (unpublished: 3)    │[1]
│ ┌ Menus ───────────────┐ ┌ Menu: All day ─────────────────────────────┐ │
│ │ All day      ●       │ │ Name EN [All day] BN [সারাদিন]              │ │[2]
│ │ Lunch set            │ │ Schedule: Sat–Thu 11:00–23:00, Fri 14:00–23 │ │
│ │ [+ Menu]             │ │ Channels [■] POS [■] Waiter [■] QR           │ │
│ └──────────────────────┘ │ Categories (drag ⠿ to order)                │ │[3]
│                          │  ⠿ Starters / স্টার্টার      12 items  ⋮     │ │
│                          │  ⠿ Rice & biryani / ভাত ও বিরিয়ানি 9 items ⋮ │ │
│                          │  ⠿ Drinks / পানীয়          15 items  ⋮     │ │
│                          │ [+ Category]                                 │ │
│                          │ Courses: Starter · Main · Dessert · Drink [Edit]│[4]
│                          └──────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Draft indicator | Changes are drafts until published (FR-CAT-012 AC-1); a link opens SCR-ADM-015 | `cat_listPublications` |
| 2 | Menu editor | Bilingual name, day/time schedule, channels | `cat_listMenus`, `cat_createMenu`, `cat_getMenu`, `cat_updateMenu`, `cat_archiveMenu` |
| 3 | Categories | Order by drag or ▲▼ buttons; image; optional schedule; sub-categories to the allowed depth (CATALOG_CATEGORY_DEPTH_EXCEEDED) | `cat_listCategories`, `cat_createCategory`, `cat_getCategory`, `cat_updateCategory`, `cat_archiveCategory` |
| 4 | Courses | Default courses for firing (FR-CAT-016) | `cat_listCourses`, `cat_setCourses` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | "No menus yet" with [+ Menu]; the template already created the 5 sample categories |
| Error | Inline; archiving a category with products: CATALOG_ARCHIVE_IN_USE |
| Offline | Disabled writes |
| No permission | Hidden without `catalog.menu.manage`; read-only with the CR-C19 `catalog.view` permission |

**Notes**
- A missing Bangla name falls back to English with an "EN" marker in the editor (FR-CFG-013 AC-1).
- Schedules in Asia/Dhaka; an overnight end (02:00) is shown as "02:00 (next day)".

---

## SCR-ADM-013 — Products

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | ORG_ADMIN · `catalog.product.manage`, `catalog.availability.toggle_sold_out` |
| FRs | FR-CAT-003, FR-CAT-004, FR-CAT-008, FR-CAT-009, FR-CAT-016, FR-CAT-010, FR-KIT-001 |
| Edge cases | EC-010, EC-011, EC-034 |
| Entry | Sidebar Menu & pricing → Products; category on SCR-ADM-012 |
| Exits | SCR-ADM-014 (modifier groups), SCR-ADM-017 (prices), SCR-ADM-015 (publish) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Products   ⌕ [name/SKU]  Category ▾  Tag ▾  Status ▾          [+ Product]│[1]
│ ▓ Kacchi biryani / কাচ্চি বিরিয়ানি   SKU KB-01  ৳450   Rice  ● SOLD OUT  │[2]
│ ▓ Chicken tikka / চিকেন টিক্কা      SKU CT-02  ৳380   Grill  ● on        │
│─────────────────────────────────────────────────────────────────────────│
│ Edit: Kacchi biryani                                                    │
│ Tabs [Basics] [Variants] [Modifiers] [Availability] [Kitchen] [Tags]   │[3]
│ Basics: Name EN/BN [__] Description EN/BN [__] Images ▓ [Upload]        │
│   SKU [KB-01]  Base price ৳[450.00]  Tax category [Food VAT ▾]          │
│ Variants: Half ৳450 · Full ৳850  [+ Variant]                            │[4]
│ Modifiers: Extra (optional, 0–3) · Spice level (required, 1)  [Attach]  │[5]
│ Availability: Branch [■] Gulshan  Channel [■] POS [■] QR  Fulfil [■] Dine-in [■] Takeaway│[6]
│ Kitchen: Station [Rice ▾] (branch overrides: 1)  Course [Main ▾]        │[7]
│ Tags: [Spicy] [Contains: nuts] [+]                                      │[8]
│ Sold out today [■]  reset next business day [■]       [Archive] [Save] │[9]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Product list | Filters by category, tag, status | `cat_listProducts` |
| 2 | Row | Thumbnail, bilingual name, SKU, base price, category, availability | `cat_listProducts` · `catalog.availability.changed` |
| 3 | Basics | Bilingual name and description, images (CATALOG_IMAGE_INVALID), unique SKU (SKU_EXISTS), base price, tax category | `cat_getProduct`, `cat_createProduct`, `cat_updateProduct`, `cat_uploadProductImage`, `prc_listTaxCategories` |
| 4 | Variants | Size or portion with its own price; at least one active (CATALOG_VARIANTS_INVALID) | `cat_createVariant`, `cat_updateVariant`, `cat_archiveVariant` |
| 5 | Modifier groups | Attach reusable groups and order them | `cat_listModifierGroups`, `cat_updateProduct` |
| 6 | Availability | Branch × channel × fulfillment matrix (FR-CAT-009) | `cat_updateProduct` |
| 7 | Kitchen | Default station and course; branch overrides from SCR-ADM-007 | `cat_updateProduct`, `org_listStations`, `cat_listCourses` |
| 8 | Tags | Allergen and dietary tags shown on every channel (FR-CAT-008); the allergen tags drive the KDS allergy highlight (EC-034) | `cat_listTags`, `cat_createTag` |
| 9 | Sold out | Immediate, no publish needed; optional auto-reset next business day (FR-CAT-010) | `cat_setSoldOut`, `cat_listSoldOut` · `catalog.availability.changed` |
| — | Archive | Archived products leave the next published version; an item in open orders stays on those orders | `cat_archiveProduct` |

| State | Behaviour |
|---|---|
| Loading | Skeleton list and form |
| Empty | "No products yet: add one or import (R2)" |
| Error | Inline per tab; tab titles show an error dot |
| Offline | Disabled writes |
| No permission | KITCHEN_MANAGER, SUPERVISOR: only the sold-out switch (`catalog.availability.toggle_sold_out`) |
| Unsaved changes | Leaving asks "Discard changes?" |

**Notes**
- Prices shown here are the base price. Branch, channel and fulfillment prices are on SCR-ADM-017.
- Images get alt text from the product name; uploads are resized on the server.
- Long Bangla names: the list allows two lines; the editor shows a 2-line POS tile preview (R-108).

---

## SCR-ADM-014 — Modifier groups

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | ORG_ADMIN · `catalog.modifier.manage` |
| FRs | FR-CAT-005 |
| Edge cases | EC-034 |
| Entry | Sidebar Menu & pricing → Modifier groups; "Attach" on SCR-ADM-013 |
| Exits | SCR-ADM-013 (products using the group) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Modifier groups                                          [+ Group]      │[1]
│ ┌ Groups ───────────────┐ ┌ Spice level / ঝালের মাত্রা ───────────────┐ │
│ │ Spice level   req 1–1 │ │ Required [■]  Min [1]  Max [1]            │ │[2]
│ │ Extras        opt 0–3 │ │ Modifiers (drag to order)                 │ │[3]
│ │ Drink choice  req 1–1 │ │  ⠿ Mild / কম ঝাল      +৳0   (•) default   │ │
│ └───────────────────────┘ │  ⠿ Medium / মাঝারি    +৳0                  │ │
│                           │  ⠿ Hot / বেশি ঝাল     +৳0                  │ │
│                           │  [+ Modifier]  Tags on modifier [Contains nuts]│
│                           │ Used by 14 products         [Archive][Save]│ │[4]
│                           └───────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | New group | Bilingual name and rules | `cat_createModifierGroup` |
| 2 | Rules | Required, min, max; min ≤ max ≤ number of modifiers (CATALOG_MODIFIER_RANGE_INVALID) | `cat_getModifierGroup`, `cat_updateModifierGroup` |
| 3 | Modifiers | Bilingual name, price delta in ৳, default, allergen tags (EC-034) | `cat_createModifier`, `cat_updateModifier`, `cat_archiveModifier` |
| 4 | Usage | Number of products; archiving a used group is blocked (CATALOG_ARCHIVE_IN_USE) | `cat_listModifierGroups`, `cat_archiveModifierGroup` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | "No modifier groups yet" |
| Error | Rule errors next to the fields |
| Offline | Disabled writes |
| No permission | Hidden without `catalog.modifier.manage` |

**Notes**
- Nested modifiers (FR-CAT-006) are R3 and not shown.
- A preview shows how the group looks on the POS modifier sheet and the QR item sheet.

---

## SCR-ADM-015 — Catalog publish

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | ORG_ADMIN, BRANCH_MANAGER (matrix grant, CR-C12) · `catalog.publish`; view `catalog.menu.manage` |
| FRs | FR-CAT-012, FR-PRC-012, FR-SYN-010 |
| Edge cases | EC-041, EC-060 |
| Entry | Sidebar Menu & pricing → Publish; draft indicator on the menu pages |
| Exits | SCR-ADM-013 / 017 / 007 (fix links from validation errors) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Publish catalog   Brand [Test Kitchen ▾]   Current: v14 (18 Dec 22:10)  │[1]
│ Changes since v14                                     [Validate]        │[2]
│  + Product  Beef tehari / বিফ তেহারি                                     │
│  ~ Price    Kacchi biryani  Half ৳420 → ৳450 (Gulshan, all channels)    │
│  − Product  Lemon soda (archived)                                       │
│ Validation: ✗ 1 error  ⚠ 1 warning                                      │[3]
│  ✗ Beef tehari has no tax category                        [Fix]         │
│  ⚠ Dessert station is unmonitored (no KDS or printer)     [Fix]         │
│ Publish to [■] Gulshan [■] Dhanmondi   When (•) now ( ) at [__:__]      │[4]
│ [ Publish v15 ]                                                         │
│ History: v14 published by Owner · v13 · v12  [View] [Roll back to v12]  │[5]
│ Devices on v14: 10/11 · KDS-2 offline (will sync on reconnect)          │[6]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Current version | Latest published version per brand and branch | `cat_listVersions`, `cat_getVersion` |
| 2 | Changes | Draft versus published, grouped by type, from the `changes` list of the validation result (added, changed with field names, removed; branches reached) | `cat_validateCatalog` |
| 3 | Validation | Every error is listed with a fix link; publishing with errors publishes nothing (FR-CAT-012 AC-2, CATALOG_PUBLISH_VALIDATION_FAILED); routing to an unmonitored station is a warning (EC-041) | `cat_validateCatalog` |
| 4 | Publish | Branch selection and optional schedule; one publication at a time (CATALOG_PUBLISH_IN_PROGRESS); a scheduled one can be cancelled. Also publishes the pricing snapshot (FR-PRC-012) | `cat_publishCatalog`, `cat_listPublications`, `cat_getPublication`, `cat_cancelPublication` · `catalog.version.published`, `catalog.publication.failed`, `pricing.snapshot.published` |
| 5 | History and rollback | Rollback creates a new version with the old content (FR-CAT-012 AC-4) | `cat_rollbackCatalog` |
| 6 | Device sync | Devices on the new version; offline ones sync on reconnect (EC-060) | `syn_getBranchSyncStatus` |

| State | Behaviour |
|---|---|
| Loading | Skeleton; validation shows a progress line |
| Empty | "No changes since v14" and Publish disabled |
| Error | Publication failure shows its reason and leaves the previous version live |
| Offline | Disabled |
| No permission | Without `catalog.publish`: Validate only, with "Ask an admin to publish" |
| In progress | Progress per branch; the page can be left and the result arrives as a notification |

**Notes**
- The diff is the `changes` list on the `cat_validateCatalog` result (CR-005); an empty list means nothing to publish.
- Price changes take effect at publish; open carts keep their snapshot price (EC-012).
- The Publish button repeats the version number and branch count: "Publish v15 to 2 branches".

---

## SCR-ADM-017 — Price lists

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | ORG_ADMIN · `pricing.price.manage` |
| FRs | FR-PRC-001, FR-PRC-012, FR-PRC-013, FR-PRC-014 |
| Edge cases | EC-012 |
| Entry | Sidebar Menu & pricing → Price lists |
| Exits | SCR-ADM-015 (publish to apply) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Price lists                                            [+ Price list]   │[1]
│ Name               Scope                               Priority Status  │[2]
│ Base               all branches · all channels         0        ACTIVE  │
│ QR dine-in         Gulshan · QR · dine-in              20       ACTIVE  │
│ Takeaway           all branches · POS · takeaway       10       ACTIVE  │
│─────────────────────────────────────────────────────────────────────────│
│ QR dine-in — entries   ⌕ [product]   [Bulk: +5% ▾]                      │[3]
│ Product / variant          Base     This list   Δ                       │
│ Kacchi biryani · Half      ৳450.00  [৳480.00]   +6.7%                   │
│ Chicken tikka              ৳380.00  [   —   ]   (falls back to base)    │[4]
│ [Save entries]     Effective after next publish                         │
│ Price check: Product [Kacchi · Half ▾] Branch [Gulshan] Channel [QR] Fulfil [Dine-in] → ৳480.00 (QR dine-in)│[5]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | New price list | Name, scope (branches, channels, fulfillment types) and priority | `prc_createPriceList` |
| 2 | Lists | Scope summary, priority, status; two lists with the same scope and priority are refused (PRICE_LIST_AMBIGUOUS) | `prc_listPriceLists`, `prc_getPriceList`, `prc_updatePriceList`, `prc_archivePriceList` |
| 3 | Entries | Price per product or variant; bulk adjust by % or ৳ with preview | `prc_listPriceListEntries`, `prc_batchUpdatePriceListEntries` |
| 4 | Fallback | An empty entry falls back to the base price (FR-PRC-001) | UI-only |
| 5 | Price check | Shows the resolved price and which list won | `prc_quote` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | Only the base list: "Prices come from the product base price" |
| Error | PRICE_LIST_SCOPE_INVALID, PRICE_LIST_ENTRY_TARGET_INVALID inline |
| Offline | Disabled writes |
| No permission | Hidden without `pricing.price.manage` (read-only with the CR-C19 `pricing.view`) |

**Notes**
- New prices reach devices only with the next publish (pricing snapshot, FR-PRC-012). Open carts keep their snapshot (EC-012).
- Prices entered in taka with 2 decimals; stored in poisha.

---

## SCR-ADM-018 — Taxes & charges

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | ORG_ADMIN, ACCOUNTANT · `pricing.tax.manage`, `pricing.charge.manage`, `config.settings.edit_tenant` |
| FRs | FR-PRC-003, FR-PRC-004, FR-PRC-005, FR-PRC-006, FR-PRC-011, FR-TKW-004 |
| Edge cases | EC-044, EC-045 |
| Entry | Sidebar Menu & pricing → Taxes & charges |
| Exits | SCR-ADM-013 (tax category on products), SCR-ADM-043 (checklist item 2) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Taxes & charges   Tabs [Tax categories] [Tax profiles] [Charges] [Rounding]│[1]
│ Tax profile: Restaurant VAT (from template)   Branches: Gulshan, Dhanmondi│[2]
│  Rule  Category      Tax   Rate      From         To      Mode          │
│        Food          VAT   [ 5.000]% 2026-07-01   —       inclusive     │[3]
│        Soft drinks   VAT   [ 5.000]% 2026-07-01   —       inclusive     │
│        Soft drinks   SD    [10.000]% 2026-07-01   —       inclusive     │
│  [+ Rule (new effective date)]                                         │
│ Price mode: (•) Tax-inclusive ( ) Tax-exclusive  from [2026-07-01]      │[4]
│ Calculation order: discount → service charge → tax (fixed by profile)   │[5]
│ Charges: Service charge  dine-in  0%  [Edit] · Packaging takeaway ৳10   │[6]
│ Rounding (cash): [Off ▾]  (G-TAX)                                       │[7]
│ Preview: 1 × Kacchi ৳450, 1 × Soda ৳60 → VAT ৳24.29 · SD ৳5.45 · Total ৳510.00│[8]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Tax categories | Food, soft drinks, etc.; a category in use can't be archived (TAX_CATEGORY_IN_USE) | `prc_listTaxCategories`, `prc_createTaxCategory`, `prc_updateTaxCategory`, `prc_archiveTaxCategory` |
| 2 | Tax profile | Created from a template; assigned to branches | `prc_listTaxProfileTemplates`, `prc_listTaxProfiles`, `prc_createTaxProfile`, `prc_getTaxProfile`, `prc_listBranchTaxProfiles`, `prc_assignBranchTaxProfile` |
| 3 | Rules | Rate as a percent with 3 decimals (CR-C06), effective dates; a used rule is never edited, a new rule with a new date replaces it (TAX_RULE_IMMUTABLE, TAX_RULE_OVERLAP, TAX_EFFECTIVE_DATE_IN_PAST) | `prc_addTaxRule`, `prc_updateTaxRule` |
| 4 | Price mode | Inclusive or exclusive from a date | `prc_getPriceMode`, `prc_schedulePriceMode` |
| 5 | Calculation order | Read-only explanation of the profile's order and taxable bases (FR-PRC-004) | `prc_getTaxProfile` |
| 6 | Charges | Service charge by channel, fulfillment and guest count; packaging charge for takeaway (FR-PRC-006, FR-TKW-004) | `prc_listChargeRules`, `prc_createChargeRule`, `prc_updateChargeRule`, `prc_archiveChargeRule` |
| 7 | Rounding | Cash rounding unit `pricing.cash_rounding_unit` (default off) | `cfg_getEffectiveConfig`, `cfg_setTenantSetting` · `config.settings.changed` |
| 8 | Preview | Sample check calculated by the same engine as the POS | `prc_quote` |

| State | Behaviour |
|---|---|
| Loading | Skeleton per tab |
| Empty | No profile: "Apply the Bangladesh restaurant VAT template" (a template, values to confirm at G-TAX) |
| Error | Rule errors inline next to the row |
| Offline | Disabled writes |
| No permission | ACCOUNTANT sees taxes; charges need `pricing.charge.manage` |
| Branch without profile | Banner "Gulshan has no tax profile: ordering is blocked" (TAX_PROFILE_NOT_ASSIGNED) |

**Notes**
- The rates shown are examples. The tax defaults are confirmed at the G-TAX gate (APR-003); the screen marks template rates "to confirm".
- The preview shows each amount to the poisha and the rounding line separately (EC-044, EC-045).
- Percent inputs accept up to 3 decimals and show them in tabular numerals.

---

## SCR-ADM-019 — Discount reasons & limits

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | ORG_ADMIN · `pricing.discount_reason.manage`, `audit.reason_code.manage`, `config.settings.edit_tenant`, `config.settings.edit_branch` |
| FRs | FR-PRC-008, FR-AUD-003, FR-CFG-008 |
| Edge cases | EC-016 |
| Entry | Sidebar Menu & pricing → Discounts & reasons |
| Exits | SCR-ADM-011 (roles) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Discounts & reasons   Tabs [Discount reasons] [Other reasons] [Limits]  │[1]
│ Discount reasons                                       [+ Reason]       │[2]
│  Code       EN / BN                       Customer text   Note req.     │
│  REGULAR    Regular guest / নিয়মিত অতিথি     —               [ ]         │
│  COMPLAINT  Service complaint / অভিযোগ     "Sorry for…"    [■]         │
│ Other reasons: Void, Refund, Cancel, Paid-out, Write-off …  (filter ▾)  │[3]
│ Limits by role (branch: Gulshan, inherited from tenant)                 │[4]
│  Role             Max discount %   Paid-out ৳   Refund ৳                │
│  CASHIER          [10]             [500]        —                       │
│  SUPERVISOR       [ 0] ⚠ set       [ 0]         [ 0]                    │
│  BRANCH_MANAGER   [ 0] ⚠ set       [ 0]         [5,000]                 │
│  Offline discount cap: [10] %                                           │[5]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Tabs | Discount reasons, other reason codes, limits | UI-only |
| 2 | Discount reasons | Bilingual label, optional customer message, "note required" flag; system codes can't be archived (REASON_CODE_SYSTEM) | `aud_listReasonCodes`, `aud_createDiscountReason`, `aud_updateDiscountReason`, `aud_archiveDiscountReason` · `audit.reason_code.changed` |
| 3 | Other reasons | One reason list for every action type (void, refund, cancel, paid-out, write-off), with waste and comp flags | `aud_createReasonCode`, `aud_updateReasonCode`, `aud_archiveReasonCode` |
| 4 | Limits | Per-role limits as settings, tenant value with branch override; the source level is shown | `cfg_getEffectiveConfig`, `cfg_setTenantSetting`, `cfg_setBranchSetting` · `config.settings.changed` |
| 5 | Offline cap | `offline.max_discount_percent` | `cfg_setTenantSetting` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | The template's 16 codes exist; empty only after archiving all |
| Error | REASON_CODE_TAKEN, SETTING_VALUE_INVALID, SETTING_LOCKED inline |
| Offline | Disabled writes |
| No permission | The limits tab needs the config edit permissions; reasons need the reason permissions |
| Unset limits | SUPERVISOR and BRANCH_MANAGER limits are 0 until set at onboarding (CR-C16): an attention badge says "Set before go-live" |

**Notes**
- Limits apply at the time the action was created, also for offline replays (FR-SYN-009 AC-4).
- The ৳ limits are whole taka inputs.

---

## SCR-ADM-021 — Configuration

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | ORG_ADMIN, BRANCH_MANAGER · `config.setting.view`, `config.settings.edit_tenant`, `config.settings.edit_branch`, `config.setting.lock`, `config.module.enable` |
| FRs | FR-CFG-001, FR-CFG-002, FR-CFG-003, FR-CFG-004, FR-CFG-005, FR-CFG-006, FR-CFG-007, FR-CFG-008, FR-CFG-014, FR-PLT-005 |
| Edge cases | EC-023, EC-066 |
| Entry | Sidebar Settings → Configuration |
| Exits | SCR-ADM-033 (not entitled → plan), dependency fix links |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Configuration   Level [Branch: Gulshan ▾]   ⌕ [setting]   Tabs:         │[1]
│ [Channels & modules] [Business rules] [Offline] [Devices] [History]     │
│ Channels & modules                                                      │[2]
│  POS        [on ]                     source: template                  │
│  Waiter     [on ]                                                       │
│  QR         [on ] mode [ORDER ▾]      ⚠ requires tables + sessions ✓    │[3]
│  Kiosk      [off] 🔒 not in plan [See plan]                              │
│  KDS module [on ]                                                       │
│ Business rules                                                          │[4]
│  Setting                           Effective   Source     Override      │
│  ordering.acceptance_timeout_minutes 5        tenant     [__] 🔓       │
│  payment.timing.qr                  POSTPAY    template   [▾]           │
│  dining.qr_auto_open_session        off        tenant 🔒  locked by owner│[5]
│  Effective from: (•) now ( ) [2026-12-24 04:00]       [Save]            │[6]
│ History: 21 Dec 14:02 Owner set ordering.acceptance… 3 → 5 [Roll back]  │[7]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Level selector | Tenant, brand or branch; each value shows its source level (FR-CFG-003) | `cfg_listSettingDefinitions`, `cfg_getEffectiveConfig` |
| 2 | Channels and modules | Toggle within entitlements; a feature outside the plan shows a lock and a plan link | `cfg_getBranchEnablement`, `cfg_setEnablement`, `plt_getEntitlements` · `config.enablement.enabled`, `config.enablement.disabled` |
| 3 | Dependency check | Live check before enabling (FR-CFG-006); missing parts are listed with fix links (DEPENDENCY_MISSING) | `cfg_checkDependencies` |
| 4 | Business rules | Every FR-CFG-008 parameter with its effective value, source and an override field; values are validated by type (SETTING_VALUE_INVALID) | `cfg_setTenantSetting`, `cfg_setBranchSetting` · `config.settings.changed` |
| 5 | Lock | A higher level can lock a setting; lower levels see it read-only (SETTING_LOCKED, EC-066) | `cfg_lockSetting`, `cfg_unlockSetting` |
| 6 | Schedule | Optional effective-from time (FR-CFG-007) | `cfg_setTenantSetting`, `cfg_setBranchSetting` |
| 7 | History | Versioned changes with who, when, before/after; roll back creates a new revision | `cfg_listSettingRevisions`, `cfg_rollbackSetting` |
| — | Disabling with open work | Disabling a channel with open transactions starts a drain: new ones are refused (CHANNEL_DISABLED), open ones finish; the drain is confirmed or cancelled (FR-CFG-014, EC-023) | `cfg_listDrainOperations`, `cfg_confirmDrain`, `cfg_cancelDrain` · `config.enablement.draining` |

| State | Behaviour |
|---|---|
| Loading | Skeleton per tab |
| Empty | Never empty (definitions are seeded) |
| Error | LEVEL_NOT_ALLOWED when a setting can't be set at the chosen level; inline |
| Offline | Disabled writes; devices keep their last config |
| No permission | BRANCH_MANAGER: branch level only; tenant level read-only |
| Draining | Attention banner: "QR is draining: 3 open orders. [View] [Confirm disable]" |

**Notes**
- Setting keys are shown with a plain-language label first and the key second (keys from the seed registry, CR-C13).
- `[Proposed]` defaults (CR-C16) show a "Confirm with the client" marker until onboarding sets them.
- Devices pick up changes within 60 s (`cfg_getConfigVersion`).

---

## SCR-ADM-022 — Templates (receipt/KOT/invoice)

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | ORG_ADMIN · `config.template.manage`, `devices.printer.test` |
| FRs | FR-CFG-009, FR-BIL-005, FR-INT-001 |
| Edge cases | EC-071 |
| Entry | Sidebar Settings → Templates |
| Exits | SCR-ADM-009 (printers) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Document templates   Branch [Gulshan ▾]                                 │[1]
│ Kind: RECEIPT · KOT · VAT_INVOICE · CREDIT_NOTE · PRE_BILL · X · Z · TEST│[2]
│ ┌ Fields ─────────────────────┐ ┌ Preview 80 mm ─────────────────────┐   │
│ │ Header logo        [■]      │ │      TEST KITCHEN — Gulshan        │   │[3]
│ │ Branch address     [■]      │ │   BIN 000000000-0101 (Mushak 6.3)  │   │
│ │ BIN                [■] 🔒   │ │ Inv GUL1-000123   21/12/26 14:05   │   │
│ │ Language     [EN+BN ▾]      │ │ কাচ্চি বিরিয়ানি (Half)   ৳450.00   │   │
│ │ Footer EN [Thank you]       │ │ VAT 5% incl.            ৳21.43     │   │
│ │ Footer BN [ধন্যবাদ]          │ │ Total                   ৳450.00    │   │
│ │ Paper [80 ▾]                │ │          ধন্যবাদ                   │   │
│ └─────────────────────────────┘ └────────────────────────────────────┘   │
│ [Test print on: Receipt-1 ▾]                           [Save]           │[4]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Branch | Templates per branch | `cfg_listDocumentTemplates` |
| 2 | Kind | The 8 kinds (CR-C15 adds CREDIT_NOTE and TEST) | `cfg_listDocumentTemplates` |
| 3 | Fields and preview | Toggle fields, footer EN/BN, language, paper width; legal fields on the VAT invoice can't be removed (TEMPLATE_FIELD_LOCKED, FR-CFG-009 AC-2). The preview is rendered by the server from the unsaved state, as the agent would print it | `cfg_createDocumentTemplate`, `cfg_updateDocumentTemplate`, `cfg_archiveDocumentTemplate`, `cfg_previewDocumentTemplate` · `config.document_template.changed` |
| 4 | Test print | Prints this template (`templateId`) with sample data on a chosen printer; a paper-width mismatch shows TEMPLATE_PAPER_MISMATCH | `intg_testPrint` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | Template defaults exist for every kind |
| Error | Inline; locked fields show a lock and the reason "Required by Mushak 6.3" |
| Offline | Disabled writes |
| No permission | Hidden without `config.template.manage` |

**Notes**
- The preview comes from `cfg_previewDocumentTemplate` (CR-005) with the agent's renderer, Bangla as bitmap (R-106); the test print on paper is still the real check.
- Long Bangla item names wrap to the next line with the price kept right-aligned (EC-071).
- Invoice numbering format and sub-series suffix follow CR-C10 (pending G-TAX).

---

## SCR-ADM-023 — Localization

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | ORG_ADMIN · `config.settings.edit_tenant`, `config.settings.edit_branch` |
| FRs | FR-CFG-013 |
| Edge cases | none |
| Entry | Sidebar Settings → Localization |
| Exits | — |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Localization   Level [Tenant ▾]                                         │[1]
│ Enabled languages [■] English [■] বাংলা                                  │[2]
│ Default language (tenant profile): বাংলা                                 │
│ Digits (•) Latin 0–9 ( ) Bangla ০–৯                                      │[3]
│ Date format [DD/MM/YYYY ▾]   Time format (•) 12 h ( ) 24 h              │[4]
│ Preview: ৳1,250.00 · 21/12/2026 · 2:05 PM   /   ৳১,২৫০.০০ · ২১/১২/২০২৬   │[5]
│                                                       [Save]            │
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Level | Tenant or branch (where the definition allows) | `cfg_listSettingDefinitions`, `cfg_getEffectiveConfig` |
| 2 | Languages | `l10n.enabled_languages`; at least one | `cfg_setTenantSetting` · `config.settings.changed` |
| 3 | Digits | `l10n.digits` | `cfg_setTenantSetting`, `cfg_setBranchSetting` |
| 4 | Formats | `l10n.date_format`, `l10n.time_format` | `cfg_setTenantSetting` |
| 5 | Preview | Money, date and time with the chosen settings (FR-CFG-013 AC-2) | UI-only |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | Defaults EN + BN, Latin digits, DD/MM/YYYY |
| Error | SETTING_VALUE_INVALID inline |
| Offline | Disabled writes |
| No permission | Read-only without the edit permissions |

**Notes**
- The default language is part of the tenant profile, set at creation (SCR-PLT-004).
- Products missing a translation fall back to the other language (FR-CFG-013 AC-1).

---

## SCR-ADM-024 — Orders explorer

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | BRANCH_MANAGER, ACCOUNTANT, AUDITOR · `ordering.order.view`, `ordering.order.view_timeline` |
| FRs | FR-ORD-015, FR-ORD-020, FR-ORD-004 |
| Edge cases | EC-019, EC-072 |
| Entry | Sidebar Operations → Orders; links from reports and invoices |
| Exits | SCR-ADM-025 (invoice of the order), SCR-ADM-026 (payments) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Orders   ⌕ [number / table / token / phone]  Status ▾  Channel ▾  Date [21 Dec ▾]│[1]
│ No.     Time   Channel  Table  Status      Total      Training          │[2]
│ A-112   14:02  QR       05     SERVED      ৳1,240.00                    │
│ A-111   13:55  POS      TA     COLLECTED   ৳380.00                      │
│ T-004   13:40  POS      02     CANCELLED   ৳0.00      TRAINING          │
│─────────────────────────────────────────────────────────────────────────│
│ A-112 — QR · Table 05 · 3 guests · Waiter Sumi                          │[3]
│ Items: 2× Kacchi (Half) SERVED · 1× Borhani SERVED · 1× Firni VOIDED    │
│ Timeline                                                                │[4]
│  14:02:10 submitted   guest (QR) · device —                              │
│  14:02:40 accepted    Sumi · Waiter-A                                    │
│  14:03:05 fired       Sumi · Waiter-A · KOT Kitchen #K-77                │
│  14:20:11 item voided Firni · Karim (SUPERVISOR) · reason WRONG_ITEM     │
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Search | By number, table, QR token, customer phone, status, date (FR-ORD-020); the date filter uses business days (EC-072) | `ord_listOrders` |
| 2 | Results | Status badge, channel, table, total; training orders are marked and excluded by default | `ord_listOrders` · `ordering.order.submitted`, `ordering.order.closed` |
| 3 | Order detail | Items with status, guests, staff | `ord_getOrder` |
| 4 | Timeline | Every event with actor, device, channel and time (FR-ORD-015) | `ord_getOrderTimeline` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | "No orders match" with [Clear filters] |
| Error | Inline |
| Offline | Online-only; stale results |
| No permission | Timeline hidden without `ordering.order.view_timeline`; BRANCH_MANAGER sees only their branches |
| Offline-created | Orders created offline and not yet synced to the cloud are not listed; synced ones show an "offline" marker (`--status-special`) |

**Notes**
- The explorer is read-only. Changes are made in the ops apps.
- Phone search matches the full number only and masks it in the results.

---

## SCR-ADM-025 — Invoices & credit notes

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | ACCOUNTANT, BRANCH_MANAGER · `billing.invoice.view`, `billing.receipt.reprint`, `billing.invoice.edit_buyer`, `billing.invoice_series.manage`, `billing.invoice_number.resolve` |
| FRs | FR-BIL-005, FR-BIL-006, FR-BIL-008, FR-BIL-009 |
| Edge cases | EC-054, EC-055 |
| Entry | Sidebar Finance → Invoices |
| Exits | SCR-ADM-026 (refund → credit note), SCR-ADM-024 (order) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Invoices   Tabs [Invoices] [Credit notes] [Series] [Number exceptions ●2]│[1]
│ ⌕ [number / BIN]  Register ▾  Date ▾                                    │
│ Number         Date       Register  Buyer          Total      Reprints  │[2]
│ GUL1-000123    21/12 14:05 Reg 1    —              ৳450.00    1         │
│ GUL1-000124    21/12 14:10 Reg 1    ABC Ltd (BIN)  ৳2,300.00  0         │
│─────────────────────────────────────────────────────────────────────────│
│ GUL1-000124  ISSUED  [Reprint…] [Correct buyer…]  Credit notes: —       │[3]
│ Series: Reg 1  prefix GUL1-  next 000125  [Start sub-series…]           │[4]
│ Exception: Reg 2 duplicate 000088 (offline)  [Explain…]                 │[5]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Tabs | Invoices, credit notes, register series, number exceptions | `bil_listInvoices`, `bil_listCreditNotes` |
| 2 | Invoice list | Number, date, register, buyer, total, reprint count | `bil_listInvoices` · `billing.invoice.issued` |
| 3 | Detail and actions | Reprint needs a reason, prints "REPRINT n" and is counted and audited (FR-BIL-009). Correct buyer issues a credit note and a new invoice; the original never changes (INVOICE_IMMUTABLE, FR-BIL-006) | `bil_getInvoice`, `bil_reprintInvoice`, `bil_correctInvoiceBuyer`, `bil_getCreditNote`, `bil_reprintCreditNote` · `billing.credit_note.issued`, `billing.receipt.printed` |
| 4 | Series | Per-register series and the next number; start an audited sub-series after an unrecoverable counter | `bil_listInvoiceSeries`, `bil_startInvoiceSubSeries` |
| 5 | Number exceptions | Offline duplicate or gap numbers stored flagged; explain with a note to resolve | `bil_listInvoiceNumberExceptions`, `bil_explainInvoiceNumberException` · `billing.invoice_number.exception_raised`, `billing.invoice_number.exception_resolved` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | "No invoices yet for this period" |
| Error | INVOICE_ALREADY_REISSUED, CREDIT_NOTE_EXCEEDS_INVOICE, INVOICE_NUMBER_EXCEPTION_NOT_OPEN inline |
| Offline | Online-only list; reprint runs through the POS when the cloud is down |
| No permission | AUDITOR read-only; reprint, correct and series actions hidden without their permissions |

**Notes**
- Training receipts are never invoices and are not listed (FR-PLT-016).
- The sub-series suffix and flagged duplicates follow CR-C10, accepted pending the G-TAX confirmation.
- Refund credit notes are created through the refund flow (SCR-ADM-026).

---

## SCR-ADM-026 — Payments & refunds

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | ACCOUNTANT, BRANCH_MANAGER · `payments.refund.view`, `payments.refund.request`, `payments.refund.approve`, `payments.payment.void`, `billing.check.view` |
| FRs | FR-PAY-010, FR-PAY-011, FR-PAY-004, FR-BIL-006 |
| Edge cases | EC-013, EC-050 |
| Entry | Sidebar Finance → Payments & refunds; notification "Refund awaiting approval" |
| Exits | SCR-ADM-025 (credit note), SCR-ADM-024 (order) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Payments & refunds   Tabs [Payments] [Refunds ●1]                       │[1]
│ Payments: Date ▾ Method ▾ Status ▾                                      │[2]
│  14:05 Reg 1  CASH       ৳450.00    CAPTURED   GUL1-000123              │
│  14:10 Reg 1  MFS bKash  ৳2,300.00  CAPTURED   TrxID 8N7A…  [Void…]     │
│ Refunds                                                                 │[3]
│  RF-009 GUL1-000118  ৳380.00 of ৳1,240.00  Reason COLD_FOOD  REQUESTED  │
│         by Rahim (CASHIER) 13:40          [Approve] [Reject]            │
│  Approve dialog: Amount ৳380.00 (max refundable ৳1,240.00)              │[4]
│   Refund method [Cash ▾]  Note [__]                    [Approve]        │
│  After approval: [Complete refund] → credit note issued                 │[5]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Tabs | Payments, refunds (badge = waiting for approval) | UI-only |
| 2 | Payments | List and detail; void before settlement or shift close with a reason and approval (FR-PAY-011; PAYMENT_VOID_NOT_ALLOWED after close) | `pay_listPayments`, `pay_getPayment`, `pay_voidPayment` · `payments.payment.captured`, `payments.payment.voided` |
| 3 | Refunds | Requested refunds with amount, reason and requester; approve or reject. The requester can't approve their own refund (REFUND_SELF_APPROVAL_NOT_ALLOWED); approver limits apply (REFUND_APPROVER_LIMIT_EXCEEDED; BRANCH_MANAGER ৳5,000 in the pilot) | `pay_listRefunds`, `pay_getRefund`, `pay_approveRefund`, `pay_rejectRefund` · `payments.refund.requested`, `payments.refund.approved`, `payments.refund.rejected` |
| 4 | Amount check | At most the remaining refundable amount (REFUND_EXCEEDS_PAID, EC-050) | `pay_approveRefund` |
| 5 | Complete | Executes the refund and issues the credit note; online-only | `pay_completeRefund` · `payments.refund.completed`, `billing.credit_note.issued` |
| — | New refund | From an invoice: full, partial or by item, with a reason | `pay_requestRefund` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | "No refunds waiting" |
| Error | Inline in the dialog with the code |
| Offline | Refunds are never allowed offline (BR-SYN-008): all refund actions disabled with that reason |
| No permission | ACCOUNTANT: view; approval needs `payments.refund.approve` |

**Notes**
- A cash refund needs an open shift on the register that pays it out (REFUND_NO_OPEN_SHIFT).
- Amounts show both refunded and remaining values.

---

## SCR-ADM-027 — Shifts & business days

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | BRANCH_MANAGER, ACCOUNTANT · `cash.report.x`, `cash.report.z`, `cash.shift.approve_variance`, `cash.movement.correct`, `cash.business_day.open`, `cash.business_day.close` |
| FRs | FR-CSH-005, FR-CSH-007, FR-CSH-008, FR-CSH-003, FR-SYN-009 |
| Edge cases | EC-019, EC-052, EC-072 |
| Entry | Sidebar Finance → Shifts & days; dashboard alert |
| Exits | SCR-ADM-030 (blocking conflicts), SCR-ADM-044 (payments to verify), SCR-ADM-028 (shift report) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Shifts & business days — Gulshan   Business day 21 Dec  OPEN [Close day…]│[1]
│ Shifts                                                                  │[2]
│  Register  Cashier   Opened  Closed  Expected   Counted    Variance St. │
│  Reg 1     Rahim     08:00   —       —          —          —     OPEN   │
│  Reg 2     Sumi      08:05   15:10   ৳12,450    ৳12,300   −৳150 PENDING_APPROVAL│[3]
│  [View X] [View Z] [Approve variance…] [Movements]                      │
│ Close day — readiness                                                   │[4]
│  ✗ 1 shift open (Reg 1 · Rahim)                       [Go to shift]     │
│  ✗ 1 unpaid takeaway T-004                [Carry over…]                 │
│  ✗ 2 unresolved sync conflicts                        [Review]          │
│  ✓ Dine-in sessions open: 2 (carry over automatically)                  │
│  [Start close] (disabled)                                               │
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Business day | State OPEN / CLOSING / CLOSED; open a day; the cut-over time decides which day an order belongs to (EC-072) | `csh_listBusinessDays`, `csh_getBusinessDay`, `csh_openBusinessDay` · `cash.business_day.opened` |
| 2 | Shifts | Per register; X report (running) and Z report (closed) | `csh_listShifts`, `csh_getShift`, `csh_getXReport`, `csh_getZReport`, `csh_reprintZReport` · `cash.shift.opened`, `cash.shift.closed` |
| 3 | Variance approval | Above `cash.shift_variance_approval_threshold` (৳100 in the template) the shift waits for approval; not by the same cashier (SHIFT_SELF_APPROVAL_NOT_ALLOWED, EC-052) | `csh_approveShiftVariance` · `cash.shift.variance_approved` |
| 4 | Day close readiness | Lists blockers with fix links: open shifts, unpaid orders, open conflicts (FR-CSH-008 AC-1, AC-4, AC-5); carry over needs a reason | `csh_getBusinessDayCloseReadiness`, `csh_carryOverOrder` |
| — | Close flow | Start close → confirm → summary (printable and exportable, AC-3); cancel while CLOSING | `csh_startBusinessDayClose`, `csh_cancelBusinessDayClose`, `csh_closeBusinessDay`, `csh_getBusinessDaySummary`, `rpt_createExport` · `cash.business_day.closing`, `cash.business_day.closed`, `cash.business_day.close_aborted` |
| — | Movements | Paid-in, paid-out and no-sale per shift; corrections need a reason | `csh_listCashMovements`, `csh_correctCashMovement` · `cash.movement.recorded` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | "No shifts today" |
| Error | BUSINESS_DAY_CLOSE_BLOCKED lists the blockers; SHIFT_NOT_PENDING_APPROVAL, CASH_MOVEMENT_NOT_CORRECTABLE inline |
| Offline | Day close is online-only: disabled with "Needs connection"; shift close happens on the POS (LAN) |
| No permission | ACCOUNTANT: view and reports; approval and close need their permissions |

**Notes**
- Variance amounts show sign and colour plus the word "short" or "over".
- Denomination counts on the Z report use BDT notes and coins (1000, 500, 200, 100, 50, 20, 10, 5, 2, 1).

---

## SCR-ADM-028 — Reports

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | OWNER, BRANCH_MANAGER, ACCOUNTANT · `reports.sales.view`, `reports.financial.view`, `reports.export` |
| FRs | FR-RPT-001, FR-RPT-002, FR-RPT-003, FR-RPT-004, FR-RPT-005, FR-RPT-006, FR-RPT-007, FR-RPT-013, FR-RPT-014 |
| Edge cases | EC-072 |
| Entry | Sidebar Reports; dashboard tile drill-down |
| Exits | SCR-ADM-024 (order), SCR-ADM-025 (invoice) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Reports   Report [Sales summary ▾]  Branch [Gulshan ▾]  Period [This month ▾]  Group [Day ▾]│[1]
│ Sales summary · business days 01–21 Dec · ⓘ definitions                 │[2]
│ Date      Orders  Gross        Discounts   Net          VAT        Collected│
│ 21 Dec    132     ৳86,900.00  ৳2,650.00   ৳84,250.00   ৳4,012.00  ৳84,250.00│
│ 20 Dec    148     ···                                                    │
│ Total     2,840   ···                                                    │
│ [Export ▾ CSV · XLSX · PDF]   Export ready: sales-dec.xlsx [Download]   │[3]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Report picker | Sales summary (day/hour/branch), by channel and fulfillment, product/category/modifier, payments and cash, discounts/voids/refunds/cancellations, VAT, shifts | `rpt_getSalesSummary`, `rpt_getSalesByChannel`, `rpt_getProductSales`, `rpt_getPaymentReport`, `rpt_listValueReductions`, `rpt_listSelfApprovalExceptions`, `rpt_getVatReport`, `rpt_listTaxDocuments`, `rpt_listShiftReports` |
| 2 | Definitions | Each column links to its published definition (FR-RPT-014) | `rpt_listMetricDefinitions` |
| 3 | Export | Async export; notification when ready (FR-RPT-013) | `rpt_createExport`, `rpt_getExport` · `reporting.export.completed`, `reporting.export.failed` |

| State | Behaviour |
|---|---|
| Loading | Table skeleton |
| Empty | "No sales in this period" |
| Error | REPORT_RANGE_TOO_LARGE ("Choose up to 12 months"), REPORT_BRANCH_OUT_OF_SCOPE, REPORT_PERIOD_INVALID |
| Offline | Online-only; last result stays with its time |
| No permission | Financial reports (payments, VAT, shifts) need `reports.financial.view`; export needs `reports.export` |

**Notes**
- Periods use business days (cut-over time), so a night that crosses midnight is one day (EC-072).
- Training data never appears in reports.
- The VAT report supports filing but the format is [Verify] at G-TAX.

---

## SCR-ADM-029 — Audit log

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | OWNER, AUDITOR · `audit.log.view`, `audit.log.export` |
| FRs | FR-AUD-002, FR-AUD-006, FR-AUD-001, FR-AUD-005 |
| Edge cases | EC-025, EC-068 |
| Entry | Sidebar Audit |
| Exits | SCR-ADM-032 (grant detail) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Audit log   Date [Last 7 days ▾]  Branch ▾  Actor ▾  Action ▾  [■] Support only│[1]
│ Time        Actor                 Action            Target       Reason   │[2]
│ 14:20:11    Karim (SUPERVISOR)    order.item.void   A-112/Firni  WRONG_ITEM│
│ 14:05:00    Support S (grant G-7) order.view        Order 42     #4411     │[3]
│ 13:58:02    Owner                 setting.change    acceptance…  —         │
│ Detail: before {…} after {…}  device POS-1  IP 10.0.0.12                │[4]
│ [Export…]  Retention: 6 years · older data archived [Request retrieval] │[5]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Filters | Date range (AUDIT_RANGE_TOO_LARGE above the limit), branch, actor, action, support-only | `aud_listAuditEntries` |
| 2 | Entries | Append-only entries with who, what, when, where and reason | `aud_listAuditEntries` |
| 3 | Support actions | Platform support actions with the grant and reason (FR-AUD-006 AC-1) | `aud_listAuditEntries`, `plt_listTenantSupportAccessGrants` |
| 4 | Detail | Before and after values, device, IP | `aud_getAuditEntry` |
| 5 | Export and retention | Async export; retention policy; archive retrieval request | `aud_createAuditExport`, `aud_getAuditExport`, `aud_getRetentionPolicy`, `aud_requestArchiveRetrieval` · `audit.export.completed` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | "No entries for these filters" |
| Error | AUDIT_EXPORT_NOT_READY, AUDIT_EXPORT_EXPIRED inline |
| Offline | Online-only |
| No permission | Export hidden without `audit.log.export` (CR-C12: ORG_ADMIN export follows the FRs) |

**Notes**
- Personal data in before/after values is masked for roles without PII rights.
- Entries can't be edited or deleted; the page has no edit actions.

---

## SCR-ADM-030 — Sync & conflicts

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | BRANCH_MANAGER · `sync.status.view`, `sync.conflict.view`, `sync.conflict.resolve`, `sync.edge_agent.manage` |
| FRs | FR-SYN-009, FR-SYN-011, FR-SYN-012, FR-SYN-002 |
| Edge cases | EC-024, EC-062, EC-021 |
| Entry | Sidebar Operations → Sync & conflicts; dashboard alert; day-close blocker |
| Exits | SCR-ADM-008 (device), SCR-ADM-044 (payment cases), SCR-ADM-027 (day close) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Sync & conflicts — Gulshan   Agent-01 ONLINE · cert valid to 03 Feb     │[1]
│ Devices                                                                 │[2]
│  Device   Mode       Pending  Oldest     Last sync   App     Flag        │
│  POS-1    ONLINE     0        —          now         1.4.2               │
│  Waiter-A LAN_ONLY   30       13:20      13:19       1.4.2               │
│  KDS-2    OFFLINE    —        —          13:52       1.3.0   Update req. │[3]
│ Conflict cases (open 3)      Kind ▾                                     │[4]
│  LIMIT_EXCEEDED      Discount 25% by Cashier 02 (10%) A-098   [ View ] │
│  UNVERIFIED_PAYMENT  bKash ৳2,300 TrxID 8N7A… (offline)        [ View ] │
│  REVOKED_ACTOR       3 orders by Waiter X after role revoked   [ View ] │
│ Case: resolution (•) Accept ( ) Reverse… Note [required] [Resolve]      │[5]
│ Agent update: v2.0.1 available [Schedule for 03:00]                     │[6]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Agent | Mode, certificate validity | `syn_getBranchSyncStatus` · `sync.agent.mode_changed` |
| 2 | Devices | Pending commands with the oldest time (FR-SYN-011 AC-1); connectivity mode | `syn_getBranchSyncStatus`, `org_listDevices` · `sync.replay.completed`, `sync.replay.stalled` |
| 3 | Version flag | Older than N-1 → "Update required" (AC-2) | `syn_getBranchSyncStatus` |
| 4 | Conflict queue | Every kind incl. REVOKED_ACTOR, SESSION_CONFLICT, NUMBER_COLLISION, SHIFT_RECONCILIATION (CR-C14) | `syn_listConflictCases`, `syn_getConflictCase` · `sync.conflict.raised`, `sync.conflict.resolved` |
| 5 | Resolve | Resolution with a required note, audited; bulk acknowledge for info-only cases | `syn_resolveConflictCase`, `syn_acknowledgeConflictCases` |
| 6 | Agent update | Schedule outside service hours | `syn_scheduleAgentUpdate` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | "All devices in sync. No open cases" |
| Error | CONFLICT_NOTE_REQUIRED, CONFLICT_ALREADY_RESOLVED, CONFLICT_ACK_NOT_ALLOWED inline |
| Offline | The admin needs the cloud; when the cloud is reachable but the branch is not, devices show their last report time |
| No permission | `sync.status.view` only: no resolve or update actions |

**Notes**
- Open cases block the business-day close (FR-SYN-009 AC-2); the page links back to SCR-ADM-027.
- Each case shows what happened offline in plain words, with the original device time and the receive time.

---

## SCR-ADM-031 — Customers

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | BRANCH_MANAGER, MARKETING_MANAGER · `customers.profile.view`, `customers.profile.edit`, `customers.profile.view_history`, `customers.profile.view_pii`, `customers.data.export`, `customers.data.erase` |
| FRs | FR-CUS-001, FR-CUS-002, FR-CUS-008 |
| Edge cases | none |
| Entry | Sidebar Customers |
| Exits | SCR-ADM-024 (order) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Customers   ⌕ [phone or name]                         [+ Customer]      │[1]
│ Phone           Name          Orders  Last visit  Marketing consent     │[2]
│ 01X-XXXX-4321   Nadia R.      12      20 Dec      ✓ SMS                 │
│─────────────────────────────────────────────────────────────────────────│
│ Nadia R.  [Show phone]                                                  │[3]
│ Tabs [Profile] [Orders] [Consent] [Data requests]                       │
│ Consent: SMS marketing ✓ since 01 Dec (POS, Rahim)  [Withdraw]          │[4]
│ Data requests: [Export data…] [Erase data…]                             │[5]
│  DSR-3 ERASURE RECEIVED 21 Dec → [Verify identity] [Execute] [Reject]   │
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Search and create | Phone is the key (CUSTOMER_PHONE_INVALID, CUSTOMER_PHONE_EXISTS) | `cus_searchCustomers`, `cus_createCustomer` · `customers.profile.created` |
| 2 | List | Masked phone, name, order count, consent | `cus_searchCustomers` |
| 3 | Profile | View and edit; full phone only with `customers.profile.view_pii` | `cus_getCustomer`, `cus_updateCustomer` · `customers.profile.updated` |
| — | Orders tab | Order history (FR-CUS-002) | `cus_listCustomerOrders` |
| 4 | Consent | Record or withdraw marketing consent with channel and source | `cus_listConsents`, `cus_recordConsent` · `customers.consent.changed` |
| 5 | Data requests | Export or erase: received → verified → executed, or rejected; erasure anonymises the profile and keeps financial records (FR-CUS-008) | `cus_listDataSubjectRequests`, `cus_createExportRequest`, `cus_createErasureRequest`, `cus_getDataSubjectRequest`, `cus_verifyDataSubjectRequest`, `cus_rejectDataSubjectRequest`, `cus_executeExport`, `cus_executeErasure` · `customers.data_request.received`, `customers.data_request.completed`, `customers.profile.anonymized` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | "No customers yet. They are added at the POS by phone" |
| Error | CUSTOMER_ANONYMIZED ("This customer was erased"), CUSTOMER_REQUEST_INVALID_TRANSITION inline |
| Offline | Online-only |
| No permission | MARKETING_MANAGER: consent and profile without full phone; data requests need the data permissions (CR-C19 `customers.data_request.manage`) |

**Notes**
- PDPO 2025 handling (G-LEGAL) applies: the erase dialog explains what is kept for tax law.
- Phone format BD `01XXXXXXXXX`; display masked.

---

## SCR-ADM-032 — Support access approvals

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | OWNER (and ORG_ADMIN where granted) · `tenant.support_access.approve`, `audit.log.view` |
| FRs | FR-PLT-011, FR-AUD-006 |
| Edge cases | EC-068 |
| Entry | Sidebar Settings → Support access; notification "Support requests access" |
| Exits | SCR-ADM-029 (actions under a grant) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Support access                                                          │
│ Requests                                                                │[1]
│  Support One · Read-only · Gulshan · 4 h · "Printer issue" #4411        │
│  requested 13:30                        [Reject] [Approve]              │
│ Active grants                                                           │[2]
│  G-7 Support One · Read-only · until 18:00 (3 h 10 min)   [Revoke]      │
│ History                                                                 │[3]
│  G-5 · 02 Dec · 2 h · 14 actions [View actions]  EMERGENCY G-6 ⚠        │
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Requests | Scope, branches, duration, reason, ticket; approve or reject | `plt_listTenantSupportAccessGrants`, `plt_approveSupportAccess`, `plt_rejectSupportAccess` · `platform.support_access.requested`, `platform.support_access.approved`, `platform.support_access.rejected` |
| 2 | Active grants | Countdown; revoke at any time | `plt_revokeSupportAccess` · `platform.support_access.revoked` |
| 3 | History | Past grants incl. emergency ones, with a link to their actions | `plt_listTenantSupportAccessGrants`, `aud_listAuditEntries` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | "No support requests" |
| Error | SUPPORT_GRANT_INVALID_TRANSITION inline (already expired) |
| Offline | Online-only |
| No permission | Hidden without `tenant.support_access.approve`; AUDITOR sees history only |

**Notes**
- Emergency grants (approved by two platform staff) show an attention badge and notify the owner at once.
- Approving repeats the scope in the button: "Approve read-only access to Gulshan for 4 h".

---

## SCR-ADM-033 — Subscription & plan

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | OWNER · `authenticated` |
| FRs | FR-PLT-005, FR-PLT-006, FR-PLT-007, FR-PLT-002 |
| Edge cases | EC-022, EC-064, EC-065 |
| Entry | Sidebar Settings → Subscription; "not in plan" links |
| Exits | — (plan changes go through platform support in R1) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Subscription & plan                                                     │
│ Plan Growth (v2) · ACTIVE · renews 31 Dec 2026                          │[1]
│ ⚠ Trial ends in 3 days — contact us to continue                         │[2]
│ Usage                                                                   │[3]
│  Branches  2 of 3   ▓▓▓▓▓▓░░░                                           │
│  Devices  11 of 12  ▓▓▓▓▓▓▓▓▓░  (+2 until 01 Mar)                        │
│  Users    38 of 40  ▓▓▓▓▓▓▓▓▓░                                           │
│ Modules: POS ✓ Waiter ✓ KDS ✓ QR ✓ · Kiosk ✗ · Online ✗                 │[4]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Plan | Plan, version, state and term (`subscriptionStatus`, `subscriptionTerm`) | `plt_getEntitlements` · `platform.subscription.changed` |
| 2 | Expiry notice | Trial or expiry warnings from `trialEndsAt` and `graceEndsAt`; grace period and restricted mode explained (FR-PLT-007, EC-064) | `plt_getEntitlements` |
| 3 | Usage | Usage against limits with overrides and their end dates | `plt_getEntitlements` · `platform.entitlements.changed` |
| 4 | Modules | Included modules and channels | `plt_getEntitlements` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | Not applicable |
| Error | Inline |
| Offline | Online-only |
| No permission | Only the OWNER sees this page |
| Suspended | Red banner: read-only mode, exports still work (FR-PLT-002 AC-2) |

**Notes**
- R1 has no self-service plan change or billing (R2, SCR-PLT-008); the page offers "Contact support".
- Usage bars show the numbers as text.

---

## SCR-ADM-035 — Payment methods & gateways

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | OWNER, ORG_ADMIN · `payments.method.configure`, `config.settings.edit_tenant` |
| FRs | FR-PAY-001, FR-PAY-003, FR-PAY-007 |
| Edge cases | EC-051 |
| Entry | Sidebar Settings → Payment methods |
| Exits | SCR-ADM-044 (payments to verify) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Payment methods   (gateways: R2)                        [+ Method]      │[1]
│ Method          Type         Reference rule        Branches   Channels  │[2]
│ Cash            CASH         —                     all        POS, Waiter│
│ Card (terminal) CARD_EXT.    approval code + last 4  all      POS       │
│ bKash           MFS_MANUAL   TrxID pattern          Gulshan   POS       │
│ Nagad           MFS_MANUAL   TrxID pattern          Gulshan   POS       │
│ Branch Gulshan: bKash [on] · merchant number [01X-XXXXXXXX]             │[3]
│ Offline MFS allowed [■]  (payments.mfs_manual_offline_allowed)          │[4]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | New method | Type CASH, CARD_EXTERNAL, MFS_MANUAL with label EN/BN | `pay_createPaymentMethod` |
| 2 | Methods | Reference rules: card approval code and at most 4 digits (FR-PAY-003); MFS TrxID pattern per provider (FR-PAY-007 AC-2, [Verify]) | `pay_listPaymentMethods`, `pay_updatePaymentMethod` |
| 3 | Per branch | Enable per branch and channel | `pay_setBranchPaymentMethod` |
| 4 | Offline MFS | Tenant setting, default on (FR-PAY-007 AC-4) | `cfg_setTenantSetting` · `config.settings.changed` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | Template methods exist (cash, card terminal, bKash, Nagad) |
| Error | Inline |
| Offline | Online-only |
| No permission | Hidden without `payments.method.configure` |

**Notes**
- Gateway credentials (FR-INT-004) are R2. The section shows "Online payments: coming in R2" and no credential fields.
- COD, GIFT_CARD and CARD_INTEGRATED are reserved for R2/R3 (CR-C11) and are not offered.

---

## SCR-ADM-043 — Training mode & go-live checklist

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | BRANCH_MANAGER, OWNER · `config.branch.go_live`, `config.training_mode.manage` |
| FRs | FR-PLT-016, FR-PLT-012, FR-CFG-006 |
| Edge cases | none |
| Entry | Sidebar Settings → Go-live; onboarding link; training banner |
| Exits | Fix links to SCR-ADM-015, 018, 022, 008, 009, 010, 027 |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Go-live — Gulshan        Mode: TRAINING (since 15 Dec)                  │[1]
│ Onboarding: 9 of 10 steps done                                          │[2]
│ Checklist                                                               │[3]
│  ✓ 1 Catalog published to this branch (v14)                             │
│  ✓ 2 Tax profile and price mode set                                     │
│  ✓ 3 Invoice template with BIN; register series configured              │
│  ✓ 4 Devices paired; edge agent online with LAN certificate             │
│  ✗ 5 Printers: not tested (KOT-Bar)                       [Fix]         │
│  ✓ 6 Users with PINs; roles and limits reviewed                         │
│  ✓ 7 Opening float counted on every register                            │
│  ✓ 8 Test order done in TRAINING (A-T-004)                              │
│  ✓ 9 Site survey recorded (G-SITE)                                      │
│ Training data: 42 orders  (•) Purge on go-live ( ) Keep 30 days         │[4]
│ [ Go live ] (disabled until all items pass)                             │[5]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | Mode | TRAINING or LIVE | `org_getBranch` · `org.branch.went_live`, `org.branch.returned_to_training` |
| 2 | Onboarding progress | The FR-PLT-012 steps | `plt_getOnboardingStatus` |
| 3 | Checklist | The 9 items with status and fix links (FR-PLT-016) | `cfg_getGoLiveChecklist` |
| 4 | Training data | Purge on go-live or keep 30 days (`training.retention_days`) | `org_purgeTrainingData` |
| 5 | Go live | Enabled when all pass; confirmation; audited; devices drop the banner within 10 s (AC-4). Incomplete: GO_LIVE_CHECKLIST_INCOMPLETE | `org_goLive` |
| — | Return to training | From LIVE: needs OWNER approval (X-Approval-Token) and no open shift (BRANCH_HAS_OPEN_SHIFTS, AC-5) | `org_returnToTraining`, `iam_createApproval` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | Not applicable |
| Error | BRANCH_NOT_IN_TRAINING, BRANCH_NOT_LIVE inline |
| Offline | Online-only |
| No permission | Without `config.branch.go_live` the checklist is visible and the button hidden |

**Notes**
- Training invoices never use real invoice numbers (FR-PLT-016 AC-2); the page repeats that.
- Each item's text says what is missing, not just ✗ (colour is not the only signal).

---

## SCR-ADM-044 — Payments to verify

| | |
|---|---|
| App · density | admin (back office) · admin |
| Roles · permissions | SUPERVISOR, BRANCH_MANAGER, ACCOUNTANT · `payments.payment.verify`, `payments.mfs.verify` |
| FRs | FR-PAY-003, FR-PAY-007, FR-SYN-009 |
| Edge cases | EC-051, EC-024 |
| Entry | Sidebar Finance → Payments to verify; dashboard alert; day-close blocker |
| Exits | SCR-ADM-030 (conflict case), SCR-ADM-027 (day close) |

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ Payments to verify — Gulshan   4 open                                   │
│ Time   Register  Method      Amount     Reference          Check        │[1]
│ 13:22  Reg 1     bKash       ৳2,300.00  TrxID 8N7A6B5C4D   A-098        │
│ 13:25  Reg 1     Card term.  ৳1,100.00  Appr 123456 ••4242 A-099        │
│ Verify: matched against (•) MFS statement ( ) terminal slip ( ) other   │[2]
│  Note [__________]                       [Dispute…] [Mark verified]     │[3]
└─────────────────────────────────────────────────────────────────────────┘
```

| # | Element | Behaviour | Contract |
|---|---|---|---|
| 1 | List | Offline card and MFS payments waiting for verification (FR-PAY-003 AC-5, FR-PAY-007 AC-5) | `pay_listPaymentsToVerify` |
| 2 | Evidence | What the payment was matched against | `pay_verifyPayment` |
| 3 | Verify or dispute | Creates an append-only verification record; a dispute raises a case. Already verified: PAYMENT_ALREADY_VERIFIED | `pay_verifyPayment` · `payments.payment.verified`, `payments.payment.disputed`, `sync.conflict.resolved` |

| State | Behaviour |
|---|---|
| Loading | Skeleton |
| Empty | "Nothing to verify" |
| Error | Inline |
| Offline | Online-only |
| No permission | Hidden without a verify permission |

**Notes**
- Open items block the business-day close (UNVERIFIED_PAYMENT cases, FR-SYN-009 AC-2).
- A duplicate TrxID is rejected at capture and shows the original payment (EC-051).

---

## Not in R1

| ID | Screen | Release |
|---|---|---|
| SCR-ADM-016 | Combos | R2 |
| SCR-ADM-020 | Coupons & promotions | R2 |
| SCR-ADM-034 | Storefront settings | R2 |
| SCR-ADM-036 | Notifications templates | R2 |
| SCR-ADM-037 | Attendance & timesheets | R2 |
| SCR-ADM-038 | Feedback | R2 |
| SCR-ADM-039 | Inventory (suite) | R3 |
| SCR-ADM-040 | Reservations & waitlist | R3 |
| SCR-ADM-041 | Loyalty & campaigns | R3/R4 |
| SCR-ADM-042 | Data import/export | R2 |

SCR-ADM-035 is R1 for payment methods only; its gateway part is R2.
