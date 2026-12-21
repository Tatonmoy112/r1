# Screen Flows (D-06)

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [ux README](README.md), [screen inventory](../../09-ui-ux/app-and-screen-inventory.md), [workflows](../../05-workflows/README.md), [wireframes: platform](wireframes/plt.md), [back office](wireframes/adm.md), [POS](wireframes/pos.md), [waiter](wireframes/wtr.md), [KDS/EXPO](wireframes/kds-exp.md), [QR](wireframes/qr.md), [edge](wireframes/edg.md)

This document shows the navigation between the R1 screens of each app. Every node is labelled with its `SCR` ID; the wireframe files describe each screen.

These flows refine [inventory §3](../../09-ui-ux/app-and-screen-inventory.md#3-key-navigation-flows). Solid arrows are user navigation; dotted arrows are system-driven jumps, such as alerts, errors and mode changes. R2+ screens are not drawn.

## 1. Platform console (`SCR-PLT`)

```mermaid
flowchart LR
  P1["SCR-PLT-001 Platform sign-in"] --> P2["SCR-PLT-002 Tenants list"]
  P2 --> P3["SCR-PLT-003 Tenant detail"]
  P2 --> P4["SCR-PLT-004 Create tenant / onboarding wizard"]
  P4 --> P3
  P1 --> P5["SCR-PLT-005 Plans and modules"]
  P1 --> P6["SCR-PLT-006 Support access requests"]
  P1 --> P9["SCR-PLT-009 Platform users and roles"]
  P3 --> P6
```

## 2. Restaurant back office (`SCR-ADM`)

The back office is a sidebar app. Each group below is one sidebar section, and every screen is one click from the dashboard.

```mermaid
flowchart TB
  A1["SCR-ADM-001 Sign-in"] --> A2["SCR-ADM-002 Owner dashboard"]
  subgraph ORG["Organization"]
    A3["SCR-ADM-003 Brands"]
    A4["SCR-ADM-004 Branches"]
    A5["SCR-ADM-005 Floor plan editor"]
    A6["SCR-ADM-006 Table QR codes"]
    A7["SCR-ADM-007 Stations and routing"]
    A8["SCR-ADM-008 Devices"]
    A9["SCR-ADM-009 Printers and peripherals"]
  end
  subgraph PEOPLE["People and access"]
    A10["SCR-ADM-010 Users and staff"]
    A11["SCR-ADM-011 Roles and permissions"]
  end
  subgraph MENU["Menu and pricing"]
    A12["SCR-ADM-012 Menus and categories"]
    A13["SCR-ADM-013 Products"]
    A14["SCR-ADM-014 Modifier groups"]
    A15["SCR-ADM-015 Catalog publish"]
    A17["SCR-ADM-017 Price lists"]
    A18["SCR-ADM-018 Taxes and charges"]
    A19["SCR-ADM-019 Discount reasons and limits"]
  end
  subgraph SETUP["Settings"]
    A21["SCR-ADM-021 Configuration"]
    A22["SCR-ADM-022 Templates"]
    A23["SCR-ADM-023 Localization"]
    A35["SCR-ADM-035 Payment methods"]
    A43["SCR-ADM-043 Training mode and go-live checklist"]
  end
  subgraph OPS["Operations and money"]
    A24["SCR-ADM-024 Orders explorer"]
    A25["SCR-ADM-025 Invoices and credit notes"]
    A26["SCR-ADM-026 Payments and refunds"]
    A44["SCR-ADM-044 Payments to verify"]
    A27["SCR-ADM-027 Shifts and business days"]
    A28["SCR-ADM-028 Reports"]
    A30["SCR-ADM-030 Sync and conflicts"]
    A31["SCR-ADM-031 Customers"]
  end
  subgraph GOV["Governance and account"]
    A29["SCR-ADM-029 Audit log"]
    A32["SCR-ADM-032 Support access approvals"]
    A33["SCR-ADM-033 Subscription and plan"]
  end
  A2 --> ORG
  A2 --> PEOPLE
  A2 --> MENU
  A2 --> SETUP
  A2 --> OPS
  A2 --> GOV
  A12 --> A13 --> A14
  A13 --> A15
  A5 --> A6
  A43 -. "fix links" .-> A15
  A43 -. "fix links" .-> A8
  A43 -. "fix links" .-> A18
```

## 3. Ops — POS mode (`SCR-POS`)

```mermaid
flowchart TD
  S1["SCR-POS-001 Device pairing"] --> S2["SCR-POS-002 PIN lock / user switch"]
  S2 --> C{"Shift open?"}
  C -- No --> S3["SCR-POS-003 Shift open / count"] --> S4
  C -- Yes --> S4["SCR-POS-004 Home: order type and floor"]
  S4 -->|"Dine-in table / Takeaway / Phone"| S5["SCR-POS-005 Order entry"]
  S5 -->|Park| S6["SCR-POS-006 Parked orders"] --> S5
  S5 -->|"Send / Hold / Fire"| S7["SCR-POS-007 Order detail and actions"]
  S5 --> S12["SCR-POS-012 Customer lookup"] --> S5
  S7 --> S8["SCR-POS-008 Check and split"]
  S8 --> S9["SCR-POS-009 Payment"]
  S9 -->|"receipt / Mushak 6.3 printed"| S4
  S7 -->|"Void, transfer, discount"| S10["SCR-POS-010 Discount and manager override"] --> S7
  S7 --> S23["SCR-POS-023 Remake / comp dialog"] --> S7
  S9 --> S11["SCR-POS-011 Refund / void payment"]
  S4 --> S13["SCR-POS-013 Takeaway queue and collection"]
  S13 -->|"unpaid at collection"| S9
  S4 --> S17["SCR-POS-017 Service requests and QR approvals"]
  S4 --> S14["SCR-POS-014 Sold-out manager"]
  S4 --> S15["SCR-POS-015 Cash movements"]
  S4 --> S22["SCR-POS-022 Payments to verify"]
  S4 --> S16["SCR-POS-016 Shift close and X/Z report"] --> S2
  S16 --> S19["SCR-POS-019 Business day close"]
  S4 -.-> S18["SCR-POS-018 Sync / offline status"]
```

## 4. Ops — WAITER mode (`SCR-WTR`)

```mermaid
flowchart TD
  W1["SCR-WTR-001 PIN sign-in"] --> W2["SCR-WTR-002 My tables"]
  W2 -->|"AVAILABLE table"| W3["SCR-WTR-003 Open session"]
  W3 --> W5["SCR-WTR-005 Take order"]
  W3 --> W4
  W2 -->|"OCCUPIED / BILL_REQUESTED table"| W4["SCR-WTR-004 Table session"]
  W4 -->|"+ Add items"| W5
  W5 -->|"Send / Hold"| W4
  W4 -->|Move| W7["SCR-WTR-007 Transfer / merge"] --> W4
  W4 -->|Bill| W8["SCR-WTR-008 Bill and split"]
  W8 -->|"if waiter capture enabled"| W9["SCR-WTR-009 Collect payment"] --> W8
  W8 -->|"Send to cashier"| W2
  W2 --> W6["SCR-WTR-006 Notifications"]
  W6 -->|"tap alert"| W4
  W2 -.->|"badge"| W10["SCR-WTR-010 Offline status"]
  W6 -. "QR round waiting 2 min: re-alert" .-> W6
```

## 5. Ops — KDS and EXPO modes (`SCR-KDS`, `SCR-EXP`)

```mermaid
flowchart LR
  subgraph KDS["KDS device (one station)"]
    K1["SCR-KDS-001 Station queue"] -->|"Recall tab"| K2["SCR-KDS-002 Recall and history"]
    K2 -->|"recall"| K1
    K1 -->|"86 tab, manager"| K3["SCR-KDS-003 Sold-out quick toggle"] --> K1
  end
  subgraph EXPO["EXPO device"]
    E1["SCR-EXP-001 Expo board"]
    E2["SCR-EXP-002 Packing view"]
    E1 <-->|"Packing tab"| E2
  end
  K1 -. "ticket bumped: station done" .-> E1
  E1 -. "order ready: notify waiter" .-> WTR["SCR-WTR-006 Notifications"]
  E2 -. "unpaid at collection" .-> POS["SCR-POS-013 Takeaway queue and collection"]
```

## 6. Storefront — QR (`SCR-QR`)

```mermaid
flowchart TD
  Q1["SCR-QR-001 Landing (scan result)"] -->|"token valid, branch online"| M{"QR mode and session"}
  Q1 -. "invalid, closed, paused, branch offline" .-> Q10["SCR-QR-010 Unavailable / expired"]
  M -->|"MENU_ONLY"| Q2M["SCR-QR-002 Menu (browse only)"]
  M -->|"STAFF_OPENS, no session"| Q2S["SCR-QR-002 Menu (cart, submit blocked)"]
  M -->|"ORDER, session open or AUTO_OPEN"| Q2["SCR-QR-002 Menu"]
  Q2 --> Q3["SCR-QR-003 Item detail"] --> Q2
  Q2 --> Q4["SCR-QR-004 Cart and submit"]
  Q4 -->|"Place order"| Q5["SCR-QR-005 Table orders and status"]
  Q5 -->|"Order more"| Q2
  Q5 --> Q6["SCR-QR-006 Service request"]
  Q2S --> Q6
  Q5 --> Q7["SCR-QR-007 Bill view"]
  Q6 -->|"Bill"| Q7
  Q7 -->|"pay to staff (R1)"| END(["Waiter or cashier settles"])
  Q4 -. "SESSION_CLOSED" .-> Q10
  Q10 -->|"Browse menu"| Q2M
```

## 7. Edge agent local status page (`SCR-EDG`)

```mermaid
flowchart LR
  G1["SCR-EDG-001 Agent status"] --> G2["SCR-EDG-002 Print spooler"]
  G1 --> G3["SCR-EDG-003 Pairing and update"]
  G2 --> G1
  G3 --> G1
```

## 8. Cross-app — Table 05 across channels

This section follows [workflow 12](../../05-workflows/12-table-05-cross-channel-scenario.md). One visit moves across five apps:
1. The waiter opens the session.
2. Two guests order by QR, and the waiter approves.
3. The waiter adds a round.
4. Grill and Bar bump; the expo sees the order become ready.
5. The waiter serves, a guest requests the bill, and the waiter splits by seat.
6. The cashier takes cash for one check and bKash for the other.
7. The session settles, and the table is closed and cleaned.

The diagram shows only screen hand-offs. The commands behind each step are in the wireframes.

```mermaid
flowchart LR
  subgraph Waiter["Waiter phone"]
    WA["SCR-WTR-003 Open session"] --> WB["SCR-WTR-004 Table session"]
    WB --> WC["SCR-WTR-005 Take order"]
    WB --> WD["SCR-WTR-008 Bill and split"]
    WN["SCR-WTR-006 Notifications"]
  end
  subgraph Guests["Guest phones A and B"]
    GA["SCR-QR-001 Landing"] --> GB["SCR-QR-004 Cart and submit"] --> GC["SCR-QR-005 Table orders and status"]
    GC --> GD["SCR-QR-007 Bill view"]
  end
  subgraph Kitchen["Grill and Bar KDS, expo"]
    KA["SCR-KDS-001 Station queue"] --> KB["SCR-EXP-001 Expo board"]
  end
  subgraph Cashier["POS"]
    PA["SCR-POS-004 Home: order type and floor"] --> PB["SCR-POS-008 Check and split"] --> PC["SCR-POS-009 Payment"]
  end
  WA -. "session OPEN enables QR" .-> GA
  GB -. "round SUBMITTED: approval alert" .-> WN
  WN --> WB
  WB -. "accept and fire: tickets" .-> KA
  WC -. "fire: tickets" .-> KA
  KA -. "item READY: status" .-> GC
  KB -. "order READY: alert" .-> WN
  GD -. "bill requested: table BILL_REQUESTED" .-> WN
  WD -. "checks by seat" .-> PA
  PC -. "checks PAID: session SETTLED" .-> GD
```

**Variation (internet down between steps 6 and 8).** The waiter, the KDS and the POS continue over the LAN (SCR-WTR-010 and SCR-POS-018 show LAN_ONLY). Guest A's QR round 2 is not possible, because QR needs the cloud: Guest A sees SCR-QR-010, and the waiter enters the round on SCR-WTR-005.
