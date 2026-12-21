# FR-ORG — Organization

> Status: Baseline v1.3 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-PLT](FR-PLT.md) · [FR-CFG](FR-CFG.md) · [FR-DIN](FR-DIN.md) · [FR-SYN](FR-SYN.md) · [integrations-and-hardware](../../07-architecture/integrations-and-hardware.md) · [ADR-012](../../11-adr/ADR-012-authentication-devices-pin.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | **Organization** |
| Owns | Brand, Branch, OperatingHours, Holiday, ChannelClosure, Floor, Zone (section), Table, Station, Device, DeviceProfile, PairingCode, Printer/Peripheral, BranchGroup (R4) |
| Depends on | Platform (limits), Configuration (settings at brand/branch/device level), IAM (device credentials) |
| Publishes | `BranchOpened/Closed`, `ChannelClosedTemporarily`, `TableChanged`, `DevicePaired`, `DeviceRevoked` |
| Out of scope | Operational table occupancy (DIN), station queues (KIT) |

**Organizational levels [Proposed]:** Platform → Tenant → Brand → Branch → Floor → Zone → Table. Within a branch there are also Stations and Devices. A tenant may own one brand with one branch, or many brands across many branches. The same model covers both, with no special cases.

## 2. Requirements

### FR-ORG-001 — Tenant admin manages brands (name, logo, theme reference)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want to define our restaurant brand(s), so that menus, storefronts and receipts carry the right identity.
- **Details:** Brand: name (EN/BN), legal name override, logo, theme (FR-CFG-011), contact, social links, active flag. At least one brand per tenant. The brand count is limited by entitlement.
- **Acceptance criteria:**
  - AC-1: Given a new tenant, when the first brand is created, then branches can be created under it.
  - AC-2: Given a brand with active branches, when deactivation is attempted, then `BRAND_HAS_ACTIVE_BRANCHES`.
  - AC-3: Given a user without `org.brand.manage`, then `PERMISSION_DENIED`.
- **Business rules:** BR-ORG-001
- **Depends on:** FR-PLT-006, FR-CFG-011

### FR-ORG-002 — Tenant admin manages branches (address, geo, contact, VAT BIN, timezone, operating hours, holidays)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want to register each outlet with its legal and operating details.
- **Details:**
  - Branch: brand(s), code, name (EN/BN), address, geo point, phone, email, VAT BIN (required when VAT invoices are issued, [Verify] format), timezone, currency (inherits tenant).
  - Weekly operating hours (multiple ranges per day, overnight allowed) and holiday calendar.
  - Branch states: SETUP → LIVE → TEMPORARILY_CLOSED → INACTIVE.
  - Count limited by entitlement (FR-PLT-006).
- **Acceptance criteria:**
  - AC-1: Given a branch in SETUP, then public customer channels don't show it (staff-preview QR codes in TRAINING still work, BR-ORG-002).
  - AC-2: Given hours Fri 12:00–16:00 and 18:00–23:30, when the QR menu is opened on Friday at 17:00, then the branch shows "Opens at 18:00" and a scheduled pickup at 17:00 is refused (FR-TKW-003). *(R2: the online store shows the same.)*
  - AC-3: Given an invalid BIN format, then a validation error ([Verify] format rules).
- **Business rules:** BR-ORG-002, BR-ORG-003
- **Depends on:** FR-PLT-006, FR-PLT-012

### FR-ORG-003 — Branch manager opens/closes a branch or a single channel temporarily with a reason
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want to pause QR ordering when the kitchen is overwhelmed, or close the branch for a power outage.
- **Details:**
  - A ChannelClosure has scope (whole branch or one channel), reason, start, and an optional automatic reopen time.
  - New orders on closed channels are rejected with a customer-friendly message. Existing orders continue.
- **Acceptance criteria:**
  - AC-1: Given QR is paused until 20:30, when a guest submits at 20:00, then they see "Ordering paused, please call staff" and the API returns `CHANNEL_PAUSED`.
  - AC-2: Given 20:30 is reached, then QR reopens automatically.
  - AC-3: Given a closure, then the action is audited with its reason.
- **Business rules:** BR-ORG-004
- **Depends on:** FR-CFG-014, FR-AUD-003

### FR-ORG-004 — Tenant admin manages floors and zones per branch
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want to model our ground floor, rooftop and their sections.
- **Details:** Floor: name, sort order, plan background (optional image), canvas size. Zone/section: name and default waiter assignment (used by DIN routing).
- **Acceptance criteria:**
  - AC-1: Given a floor with tables, when deleted, then `FLOOR_HAS_TABLES` (deactivate instead).
- **Business rules:** BR-ORG-005
- **Depends on:** FR-DIN-001

### FR-ORG-005 — Tenant admin manages tables (number, capacity, zone, floor-plan position, combinable flag, active)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ORG_ADMIN, I want to place tables on a floor plan, so that staff see a realistic layout.
- **Details:**
  - Table: label (unique per branch, e.g. "05", "R-3"), capacity, zone, position (x, y, rotation, shape: square/round/rect, size), combinable, active, out-of-service flag.
  - Each table has a QR code (FR-QR-001).
  - A drag-and-drop editor in admin.
- **Acceptance criteria:**
  - AC-1: Given label "05" already exists in the branch, then `TABLE_LABEL_EXISTS`.
  - AC-2: Given a table with an OPEN session, when deactivation is attempted, then `TABLE_IN_USE`.
  - AC-3: Given a table moved on the plan, then all floor views show the new position after refresh/realtime update.
- **Business rules:** BR-ORG-006
- **Depends on:** FR-QR-001, FR-DIN-001

### FR-ORG-006 — Tenant admin manages kitchen/prep stations per branch and binds KDS devices and printers to them
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a KITCHEN_MANAGER, I want Grill, Fry, Bar and Dessert stations, each with its screen and/or printer.
- **Details:**
  - Station: name, type (from a tenant list used by product routing), KDS devices, KOT printer, backup printer, active.
  - Product routing maps to a station type; each branch maps types to its stations (FR-KIT-001).
  - An EXPO station type exists for expo screens.
- **Acceptance criteria:**
  - AC-1: Given station "Bar" with no KDS and no printer, when activating the KDS module, then dependency validation fails (FR-CFG-006).
  - AC-2: Given a station deactivated while tickets are open, then the open tickets remain until done, and new items route to the fallback station (configured) or produce `NO_ROUTE` at publish.
- **Business rules:** BR-ORG-007
- **Depends on:** FR-KIT-001, FR-CFG-006

### FR-ORG-007 — Device registration with one-time pairing code; device type, role mode and branch binding
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want to set up a new tablet as a waiter device in under 2 minutes, securely.
- **Details:**
  - The admin creates a device slot: branch, role mode (POS, WAITER, KDS, EXPO, ORDER_DISPLAY, KIOSK, EDGE_AGENT), name and profile. A one-time pairing code is generated (8 characters, valid 15 minutes, single use) along with a QR.
  - The device app enters or scans the code and exchanges it for a **device credential** (ADR-012). Device state goes PENDING_PAIRING → ACTIVE.
  - The device count is checked against limits (FR-PLT-006).
  - The device fingerprint and app version are recorded.
- **Acceptance criteria:**
  - AC-1: Given a valid code, when entered on the tablet within 15 minutes, then the device becomes ACTIVE in WAITER mode for Branch A and loads its data.
  - AC-2: Given an expired or used code, then `PAIRING_CODE_INVALID`, and after 5 failed attempts from one IP that IP is rate-limited.
  - AC-3: Given the device limit is reached, then slot creation fails with `LIMIT_REACHED` (403).
  - AC-4: Given a paired device, then it can only access its own branch's data.
- **Business rules:** BR-ORG-008, BR-ORG-009
- **Depends on:** FR-PLT-006, FR-IAM-002, FR-SYN-012, [ADR-012](../../11-adr/ADR-012-authentication-devices-pin.md)

### FR-ORG-008 — Device configuration profile (role mode, station, printers, receipt settings, language)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want each device to know its job, e.g. a KDS showing only the Grill station.
- **Details:** Device-level settings through CFG (device level): station(s) for KDS, receipt printer, cash drawer, default order type for POS, language, auto-lock minutes, kiosk options. They are pushed live (FR-SYN-010).
- **Acceptance criteria:**
  - AC-1: Given KDS-1 assigned to "Grill", then it shows only Grill items.
  - AC-2: Given a profile change, then the device applies it without re-pairing within 60 s when online.
- **Business rules:** BR-ORG-010
- **Depends on:** FR-CFG-001, FR-SYN-010

### FR-ORG-009 — Device heartbeat, status view, remote revoke/wipe of device credentials
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want to see whether every device is online, and to cut off a lost or stolen tablet immediately.
- **Details:**
  - Heartbeat every 30 s (online) with app version, mode, outbox size, printer status (via agent) and battery (if available).
  - Status: ONLINE, STALE (> 2 min), OFFLINE (> 10 min).
  - **Revoke**: state REVOKED, credential invalidated server-side and at the edge agent. On next contact the device wipes its local data (FR-SYN-001) **after** uploading any unsynced outbox (BR-ORG-011). Because the device held cached PIN verifiers, the revoke also forces a PIN reset for those users (BR-IAM-018, CR-007).
  - Suspend: temporarily blocks the device; it can be resumed.
- **Acceptance criteria:**
  - AC-1: Given a revoked waiter tablet, when it sends any request to the cloud or agent, then `DEVICE_REVOKED`; local data is wiped after the outbox upload.
  - AC-2: Given a device without heartbeat for 10 minutes during opening hours, then managers see it as OFFLINE with the last-seen time.
  - AC-3: Given a revoke action, then it is audited with its reason.
  - AC-4: Given a POS revoked as stolen, then every user whose PIN verifier was cached on it is flagged to set a new PIN, their old PIN is refused on all other devices and the revoke audit entry lists the affected users (BR-IAM-018, CR-007).
- **Business rules:** BR-ORG-011, BR-IAM-018
- **Depends on:** FR-SYN-001, FR-AUD-001, FR-SYN-011

### FR-ORG-010 — Printer and peripheral registry (connection, type, paper width, station/receipt role)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want to register the receipt and kitchen printers, so that jobs go to the right place.
- **Details:**
  - Printer: name, connection (NETWORK ip:port, USB via agent host, BLUETOOTH [R3]), protocol (ESC/POS), paper width (58/80 mm), Bangla rendering mode (default **raster**: the edge agent prints all Bangla as `GS v 0` raster images, so printer fonts are irrelevant [Confirmed Q-169 · G-SITE]; the R1 supported printer is 80 mm thermal ESC/POS over Ethernet, USB only when attached to the agent host), roles (RECEIPT, KOT for station X, REPORT), cash drawer attached.
  - Test print from admin through the agent.
- **Acceptance criteria:**
  - AC-1: Given a network printer, when "Test print" is clicked, then the agent prints a test page including Bangla text, or reports an error.
  - AC-2: Given two stations both pointing to the same printer, then this is allowed (shared printer) with a warning.
- **Business rules:** BR-ORG-012
- **Depends on:** FR-INT-001, FR-SYN-005

### FR-ORG-011 — Multiple brands operating from one branch with a shared kitchen
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As an OWNER running two virtual brands from one kitchen, I want separate menus and storefronts but one kitchen queue.
- **Details:** A branch is linked to several brands. Orders carry `brandId`. The KDS shows a brand tag. Reports can be split by brand. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given brands A and B on branch X, then their orders appear in the same station queues with brand tags.
- **Business rules:** BR-ORG-013
- **Depends on:** FR-KIT-002, FR-RPT-012

### FR-ORG-012 — Branch groups/regions for chains and franchises
`Release: R4 · Priority: P1 · Status: [Proposed]`
- **Story:** As a chain OWNER, I want to group branches by region for permissions and reports.
- **Details:** BranchGroup can be nested. Usable as role scope (FR-IAM-004) and report filter. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given a regional manager scoped to the "Dhaka North" group, then they can access only branches in that group.
- **Business rules:** BR-ORG-014
- **Depends on:** FR-IAM-004

### FR-ORG-013 — Bulk import of branches, floors and tables
`Release: R2 · Priority: P2 · Status: [Proposed]`
- **Story:** As PLATFORM_SUPPORT onboarding a chain, I want to import 30 branches and their tables from a spreadsheet.
- **Details:** Template, dry-run report, transactional import per branch. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given a file with an invalid row, when dry-run, then the row is reported and nothing is created.
- **Business rules:** BR-ORG-015
- **Depends on:** FR-PLT-006

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-ORG-001 | A tenant has ≥1 active brand; brands with active branches cannot be deactivated. | [Proposed] | FR-ORG-001 |
| BR-ORG-002 | A branch in SETUP is invisible to public customer channels. Paired devices and staff-preview QR codes can reach a SETUP branch in TRAINING mode, so staff can practise QR ordering (FR-PLT-016) [CR-003]. | [Proposed] | FR-ORG-002 |
| BR-ORG-003 | Operating-hour ranges may cross midnight; they belong to the day they start. | [Proposed] | FR-ORG-002 |
| BR-ORG-004 | Temporary closures stop new orders only; in-flight orders continue. | [Proposed] | FR-ORG-003 |
| BR-ORG-005 | Floors and tables are deactivated, never hard-deleted, once used in an order. | [Proposed] | FR-ORG-004, 005 |
| BR-ORG-006 | Table labels are unique per branch. | [Proposed] | FR-ORG-005 |
| BR-ORG-007 | Every active station type used by published products must map to an active station in each branch. | [Proposed] | FR-ORG-006 |
| BR-ORG-008 | Pairing codes are single-use, expire in 15 minutes and are rate-limited. | [Proposed] | FR-ORG-007 |
| BR-ORG-009 | A device is bound to exactly one branch and one role mode at a time. | [Proposed] | FR-ORG-007 |
| BR-ORG-010 | Device profile settings are device-level configuration and follow CFG resolution. | [Proposed] | FR-ORG-008 |
| BR-ORG-011 | A revoked device uploads unsynced outbox data before wiping. After revocation its credential is accepted **only** for that final outbox upload and the wipe confirmation, until the wipe is confirmed (`wiped_at` set); every other request gets `DEVICE_REVOKED` [CR-003]. | [Proposed] | FR-ORG-009 |
| BR-ORG-012 | Print routing is by printer role; each station must have a KDS or KOT printer. | [Proposed] | FR-ORG-010 |
| BR-ORG-013 | Orders in multi-brand branches always carry a brand ID. | [Proposed] | FR-ORG-011 |
| BR-ORG-014 | Branch-group scopes resolve to concrete branch IDs at authorization time. | [Proposed] | FR-ORG-012 |
| BR-ORG-015 | Bulk imports are dry-run first and atomic per branch. | [Proposed] | FR-ORG-013 |

## 4. Data touched

| Entity | Owned / read |
|---|---|
| Brand, Branch, OperatingHours, Holiday, ChannelClosure, Floor, Zone, Table, Station, Device, DeviceProfile, PairingCode, Printer, BranchGroup | Owned |
| Entitlement limits | Read (PLT) |
| DeviceCredential | Written via IAM |

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `org.brand.manage` | OWNER, ORG_ADMIN |
| `org.branch.manage` | OWNER, ORG_ADMIN |
| `org.branch.toggle_open` | BRANCH_MANAGER, SUPERVISOR |
| `org.floor.manage` | ORG_ADMIN, BRANCH_MANAGER |
| `org.station.manage` | ORG_ADMIN, BRANCH_MANAGER, KITCHEN_MANAGER |
| `org.device.pair`, `org.device.revoke`, `org.device.view` | ORG_ADMIN, BRANCH_MANAGER |
| `org.printer.manage` | ORG_ADMIN, BRANCH_MANAGER |

## 6. Open questions and resolved decisions

| ID | Question |
|---|---|
| Q-169 | **Answered 2026-12-21 (primary Q-312):** the agent rasterises all Bangla text; printers must be 80 mm thermal ESC/POS LAN models supporting `GS v 0`. Validated in the hardware lab and at G-SITE. |

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C02 BR-ORG-011 revoked credential wording; CR-C03 SETUP branch reachable in training; CR-C20 ACs aligned to the error catalog | CR-003 / APR-007 |
| v1.2 | 2026-12-21 | CR-C30 FR-ORG-002 AC-2 R1 example | CR-005 / APR-008 |
| v1.3 | 2026-12-21 | CR-C48 device revoke forces a PIN reset for cached users (FR-ORG-009 AC-4) | CR-007 / APR-009 |
