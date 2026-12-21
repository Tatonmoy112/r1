# FR-INV — Inventory & Procurement

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-CAT](FR-CAT.md) · [FR-ORD](FR-ORD.md) · [FR-RPT](FR-RPT.md) · [roadmap-and-releases](../../12-project-management/roadmap-and-releases.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | Inventory & Procurement |
| Owns | Ingredient, Unit, UnitConversion, Recipe (BOM), StockLocation, StockMovement (append-only ledger), Supplier, PurchaseOrder, GoodsReceipt, Stocktake, WasteRecord |
| Integration | Consumes Ordering and Kitchen events to post consumption. It never blocks order creation in R3 (stock may go negative with an alert) unless stock-linked availability is on (FR-CAT-017). **[Proposed]** |
| Release | R2 (simple stock FR-INV-005), mainly R3, R4 for batch/production |
| Out of scope | Full ERP accounting; manufacturing planning |

Most items here are R3. They are specified briefly and will be detailed when planned, following the delivery lifecycle.

## 2. Requirements

### FR-INV-001 — Ingredients and units with conversions
`Release: R3 · Priority: P0 · Status: [Proposed]`
- **Story:** As an INVENTORY_MANAGER, I want ingredients with base units and purchase/usage conversions (e.g. 1 kg = 1000 g; 1 case = 24 bottles), so that stock is tracked accurately.
- **Acceptance criteria:**
  - AC-1: Each ingredient has one base unit. Conversions must be positive and non-circular.
  - AC-2: Quantities are stored in the base unit with decimal precision **[Proposed: 3 dp]**.

### FR-INV-002 — Recipes (bill of materials) per product/variant/modifier
`Release: R3 · Priority: P0 · Status: [Proposed]`
- **Story:** As a KITCHEN_MANAGER, I want to define ingredient quantities per product, variant and modifier (e.g. Chicken Burger = 1 bun + 150 g chicken; "extra cheese" = +20 g cheese), so that consumption is calculated.
- **Acceptance criteria:**
  - AC-1: The recipe is versioned. The version in effect at consumption time is recorded on the movement.
  - AC-2: Removal modifiers ("no onion") can subtract components.

### FR-INV-003 — Stock locations per branch
`Release: R3 · Priority: P0 · Status: [Proposed]`
- **Story:** As an INVENTORY_MANAGER, I want stock locations (main store, kitchen, bar), so that I know where stock sits.
- **Acceptance criteria:**
  - AC-1: Each station can be mapped to a consumption location.

### FR-INV-004 — Configurable consumption event (on fire / on fulfillment)
`Release: R3 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want to choose when stock is deducted, so that inventory matches my operations.
- **Details:** Options: ITEM_FIRED (default **[Proposed]**) or ITEM_FULFILLED. Voids before preparation reverse the consumption. Voids after preparation start create a WasteRecord instead of a reversal.
- **Acceptance criteria:**
  - AC-1: Given ITEM_FIRED, when a burger is fired, then 1 bun and 150 g chicken are deducted at the kitchen location.
  - AC-2: Given a void after PREPARING, then no reversal happens; a waste record with reason "cancelled after prep" is created.
  - AC-3: Consumption processing is idempotent per order item and event (replays do not double-deduct).
- **Business rules:** BR-INV-001, BR-INV-002
- **Depends on:** FR-ORD-009, FR-KIT-003

### FR-INV-005 — Simple count-based stock for finished goods (e.g. bottled drinks)
`Release: R2 · Priority: P2 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER of a small restaurant, I want to track the count of bottled drinks and packaged items without recipes, so that I know when to reorder.
- **Acceptance criteria:**
  - AC-1: A product can be flagged as stock-tracked with on-hand quantity, decremented on sale and incremented on manual receive.
  - AC-2: Optionally marks the item sold out at zero.

### FR-INV-006 — Suppliers
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As a PURCHASER, I want a supplier list with contact details and the items they supply, so that purchasing is organized.
- **Acceptance criteria:**
  - AC-1: Supplier CRUD with BIN/TIN fields **[Verify]**. Detail when planned.

### FR-INV-007 — Purchase orders
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As a PURCHASER, I want to raise purchase orders with approval, so that spending is controlled.
- **Acceptance criteria:**
  - AC-1: States DRAFT → APPROVED → SENT → PARTIALLY_RECEIVED → RECEIVED / CANCELLED. Detail when planned.

### FR-INV-008 — Goods receiving (GRN)
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As a STOREKEEPER, I want to receive deliveries against a PO and record quantities and cost, so that stock and cost are updated.
- **Acceptance criteria:**
  - AC-1: Receiving posts IN movements at actual cost. Variances against the PO are recorded.

### FR-INV-009 — Stock adjustments with approval
`Release: R3 · Priority: P0 · Status: [Proposed]`
- **Story:** As an INVENTORY_MANAGER, I want to correct stock with a reason, approved above a threshold, so that errors are fixed without hiding losses.
- **Acceptance criteria:**
  - AC-1: An adjustment above the value threshold requires approval by another user. All adjustments are audited.
- **Business rules:** BR-INV-003

### FR-INV-010 — Inter-branch transfers
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As an INVENTORY_MANAGER, I want to transfer stock between branches with dispatch and receipt steps, so that stock in transit is tracked.
- **Acceptance criteria:**
  - AC-1: States SENT → IN_TRANSIT → RECEIVED with discrepancy recording.

### FR-INV-011 — Waste and spoilage, including cancelled prepared food
`Release: R3 · Priority: P0 · Status: [Proposed]`
- **Story:** As a KITCHEN_MANAGER, I want to record waste with reasons, so that food cost reflects reality.
- **Acceptance criteria:**
  - AC-1: Reasons include expired, spoiled, dropped, cancelled after preparation, failed delivery. Waste from voids is created automatically (FR-INV-004).

### FR-INV-012 — Stocktake
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As an INVENTORY_MANAGER, I want periodic physical counts that post variances, so that the book stock is corrected.
- **Acceptance criteria:**
  - AC-1: A count sheet is frozen at a snapshot time. Movements during the count are handled per the snapshot. Detail when planned.

### FR-INV-013 — Food cost and margin
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As an OWNER, I want the theoretical vs actual food cost per product and period, so that I can price correctly.
- **Acceptance criteria:**
  - AC-1: The costing method (weighted average **[Proposed]**) is stated in reports.

### FR-INV-014 — Low-stock alerts
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As an INVENTORY_MANAGER, I want alerts when stock falls below the reorder level, so that we don't run out.
- **Acceptance criteria:**
  - AC-1: The alert fires once per threshold crossing per location (FR-NTF-001).

### FR-INV-015 — Batch and expiry tracking
`Release: R4 · Priority: P2 · Status: [Proposed]`
- **Story:** As a STOREKEEPER, I want lots with expiry dates, so that I can use stock first-expiry-first-out and trace issues.
- **Acceptance criteria:**
  - AC-1 (key): Given lots with expiry dates for an ingredient, when stock is consumed, then the earliest-expiring lot is used first (FEFO), and expired lots cannot be consumed without a waste record. Full criteria detailed when planned (R4).

### FR-INV-016 — Production of semi-finished goods
`Release: R4 · Priority: P2 · Status: [Proposed]`
- **Story:** As a KITCHEN_MANAGER, I want to record prepping (e.g. making sauce from ingredients), so that semi-finished stock is tracked.
- **Acceptance criteria:**
  - AC-1 (key): Given a production recipe for a semi-finished item, when a production batch is recorded, then input ingredients are deducted and the output item is added to stock at the computed cost. Full criteria detailed when planned (R4).

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-INV-001 | Stock movements are append-only; corrections are new movements | [Proposed] | all |
| BR-INV-002 | Cancellation before preparation reverses consumption; after preparation starts it is recorded as waste | [Proposed] | FR-INV-004, 011 |
| BR-INV-003 | Adjustments above the value threshold need approval by a different user | [Proposed] | FR-INV-009 |

## 4. Data touched
Ingredient, Unit, UnitConversion, Recipe/RecipeLine (versioned), StockLocation, StockMovement, Supplier, PurchaseOrder, GoodsReceipt, Transfer, Stocktake, WasteRecord.

## 5. Permissions introduced
`inventory.item.manage`, `inventory.recipe.manage`, `inventory.adjustment.create`, `inventory.adjustment.approve`, `inventory.transfer.manage`, `inventory.stocktake.manage`, `procurement.po.create`, `procurement.po.approve`, `procurement.grn.create`. Defaults: INVENTORY_MANAGER, STOREKEEPER (receive and count), PURCHASER (PO), BRANCH_MANAGER (approve), KITCHEN_MANAGER (recipes, waste).

## 6. Open questions
- **Q-220:** For pilot and next clients, is "simple finished-goods stock" (R2) enough before full recipe inventory (R3)?
