# FR-RPT — Reporting & Analytics

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-BIL](FR-BIL.md) · [FR-PAY](FR-PAY.md) · [FR-CSH](FR-CSH.md) · [data-flow](../../07-architecture/data-flow.md) · [bangladesh-context](../../03-business-domain/bangladesh-context.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | Reporting (read-only) |
| Owns | Projections/read models fed by domain events (sales facts, payment facts, shift facts, kitchen facts), MetricDefinition, ReportExport jobs |
| Principle | Reports never query transactional tables of other contexts directly. They read **projections** built from outbox events, or a read replica. Every number on every report has a **published definition** (FR-RPT-014). **[Proposed]** |
| Time basis | Reports are grouped by **business day** (FR-ORD-017) in branch timezone unless stated otherwise |
| Out of scope | Ad-hoc BI tooling for tenants (an export is provided instead) |

### Metric definitions (baseline) [Confirmed Q-221 · G-ACCT]

| Metric | Definition |
|---|---|
| **Gross sales** | Sum of line amounts (unit price × qty, including modifier prices) **before** discounts, charges and tax, for billed orders. It includes items voided after firing; items voided before firing never enter it. Tax-inclusive prices are converted to tax-exclusive. |
| **Discounts** | Sum of item-level and order-level discounts applied (including coupons and promotions) |
| **Net sales** | Gross sales − discounts − post-fire voids. **Excludes VAT, SD and service charge**, and also packaging, delivery fees and tips. |
| **Service charge / packaging / delivery fee** | Charge amounts, reported separately |
| **VAT / SD** | Tax amounts per tax category and rate from invoice snapshots, less credit notes |
| **Total billed** | Net sales + charges + tax ± rounding adjustment (= sum of invoice totals) |
| **Refunds** | Sum of COMPLETED refunds (credit notes). They reduce figures on the **business day the refund is issued**; a view by original business day is also available. |
| **Collected** | Sum of CAPTURED − VOIDED payments in the period, by method, excluding tips |
| **Tips** | Tip amounts, separate from sales |
| **Voids** | Items voided after being fired (count and value), split by reason |
| **Cancellations** | Orders CANCELLED (count and value) by reason and stage |
| **Order count / guest count** | Distinct orders not CANCELLED or REJECTED / sum of session guest counts |
| **Average order value (AOV)** | Net sales ÷ order count |
| **Revenue day** | Revenue falls on the **business day the check is settled**, including checks carried over at day close (Q-404). |

These definitions are adopted **[Confirmed Q-221]**. The client's accountant checks them during UAT at gate **G-ACCT**; any difference is applied as a definition change through change control.

## 2. Requirements

### FR-RPT-001 — Sales summary by day/hour/branch
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want daily and hourly sales per branch, so that I understand performance.
- **Acceptance criteria:**
  - AC-1: The report shows gross sales, discounts, net sales, charges, tax, total billed, refunds, collected, orders, guests and AOV per business day and per hour.
  - AC-2: The totals reconcile with the sum of Z reports for the same day (FR-CSH-007) and with the sum of invoices minus credit notes.
  - AC-3: A user sees only branches within their role scope (FR-IAM-004).
- **Business rules:** BR-RPT-001, BR-RPT-002
- **Depends on:** FR-RPT-014, FR-IAM-004

### FR-RPT-002 — Sales by channel and fulfillment type
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want sales split by QR, POS, waiter, kiosk, online and phone, and by dine-in, takeaway and delivery, so that I can see which channels work.
- **Details:** Attribution is per **item source** (FR-ORD-021), so a dining session with QR and waiter items is split correctly.
- **Acceptance criteria:**
  - AC-1: The channel breakdown totals equal the net sales of FR-RPT-001 for the same filters.
- **Depends on:** FR-ORD-021

### FR-RPT-003 — Product, category and modifier sales
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want best and worst sellers and modifier usage, so that I can tune the menu.
- **Acceptance criteria:**
  - AC-1: The report shows quantity and net sales per product, variant, category and modifier, using **snapshot names** at sale time, grouped by product ID.
- **Depends on:** FR-PRC-013

### FR-RPT-004 — Payments by method and cash reconciliation
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ACCOUNTANT, I want collections per method and the cash variance per shift, so that I can reconcile money.
- **Acceptance criteria:**
  - AC-1: The report shows collected by method, unverified MFS payments (FR-PAY-007), voided payments, and shift variances.
  - AC-2: It drills down to individual payments.
- **Depends on:** FR-PAY-007, FR-CSH-005

### FR-RPT-005 — Discounts, voids, refunds, cancellations
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want all value-reducing actions listed with who did and who approved them, so that I can spot abuse.
- **Acceptance criteria:**
  - AC-1: Each row has the actor, approver, reason, amount, time, device and order link.
  - AC-2: It can be filtered by user and reason.
  - AC-3: A **daily exceptions report** lists every approval flagged `self_approved` (owner or manager approving their own action) with the actor, action, amount and reason [Confirmed Q-104].
- **Depends on:** FR-AUD-003

### FR-RPT-006 — VAT report supporting statutory filing [Verify]
`Release: R1 · Priority: P0 · Status: [Proposed] [Verify]`
- **Story:** As an ACCOUNTANT, I want VAT and SD totals per period and rate, with invoice and credit-note listings, so that I can prepare the VAT return (e.g. Mushak-9.1) and sales register.
- **Acceptance criteria:**
  - AC-1: Totals by rate and category for a chosen period (tax period month **[Verify]**), with invoice number ranges and credit notes.
  - AC-2: The output is a **Mushak 9.1-ready monthly summary** by tax profile (sales value, VAT and SD), plus invoice and Mushak 6.7 credit-note listings per register series [Confirmed Q-221 · G-ACCT].
- **Depends on:** FR-BIL-005, FR-BIL-006

### FR-RPT-007 — Shift/cashier reports
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want shift reports per cashier, so that I can review accountability.
- **Acceptance criteria:**
  - AC-1: Same figures as the X/Z reports (FR-CSH-007), across shifts and dates, including variances and approvals.
- **Depends on:** FR-CSH-007

### FR-RPT-008 — Staff performance
`Release: R2 · Priority: P2 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want orders, sales and service times per staff member, so that I can coach the team.
- **Acceptance criteria:**
  - AC-1: Attribution uses the item's ordering user and the session's waiter. Detail when planned.
- **Depends on:** FR-EMP-004

### FR-RPT-009 — Kitchen performance
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As a KITCHEN_MANAGER, I want prep-time statistics per station and product, so that I can fix bottlenecks.
- **Acceptance criteria:**
  - AC-1: Average and P90 prep time and late tickets per station per hour (FR-KIT-014).
- **Depends on:** FR-KIT-014

### FR-RPT-010 — Table turnover and dining duration
`Release: R2 · Priority: P2 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want table turns and average dining time, so that I can optimize seating.
- **Acceptance criteria:**
  - AC-1: Dining duration = session OPEN → CLOSED, per table, zone and hour.

### FR-RPT-011 — Owner dashboard with near-real-time KPIs
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As an OWNER, I want a live dashboard of today's sales, orders, AOV, channel mix, open tables and kitchen times, so that I can monitor the business from anywhere.
- **Details:** Built with the components-reference dashboard style (StatsCard and recharts, per ADR-014). Data freshness is ≤ 1 minute **[Proposed]**. Offline branches show "last synced at".
- **Acceptance criteria:**
  - AC-1: The KPI tiles use the definitions of FR-RPT-014.
  - AC-2: Each tile shows the timestamp of its freshest data.
- **Depends on:** FR-RPT-014, FR-SYN-011

### FR-RPT-012 — Multi-branch consolidated reports
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As an OWNER of several branches, I want consolidated and comparative reports, so that I can compare branches.
- **Acceptance criteria:**
  - AC-1: The consolidation respects branch timezones and business days.
  - AC-2: Comparisons are side by side.

### FR-RPT-013 — Export CSV/XLSX/PDF
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an ACCOUNTANT, I want to export reports, so that I can use them in other tools.
- **Acceptance criteria:**
  - AC-1: Large exports run as background jobs and notify on completion.
  - AC-2: Exports are audited (`reports.export`).
  - AC-3: Personal data columns are excluded unless the user has `customers.data.export`.
- **Depends on:** FR-AUD-001

### FR-RPT-014 — Published metric definitions (gross, net, collected, etc.)
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As an OWNER, I want each number explained, so that everyone reads reports the same way.
- **Acceptance criteria:**
  - AC-1: Every report column has a tooltip or definition link matching the table in §1.
  - AC-2: Definitions are versioned. A changed definition is recorded with its effective date.

### FR-RPT-015 — Inventory and food-cost reports
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As an INVENTORY_MANAGER, I want stock, movement, waste and food-cost reports, so that I can control cost.
- **Acceptance criteria:**
  - AC-1 (key): Given recipe inventory is enabled, when a period report is run, then stock movement, wastage and theoretical vs actual food cost per product are shown and reconcile with stock movements. Full criteria detailed when planned (R3).
- **Depends on:** FR-INV-013

### FR-RPT-016 — Scheduled report delivery by email
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As an OWNER, I want the daily summary emailed to me each morning, so that I don't need to log in.
- **Acceptance criteria:**
  - AC-1 (key): Given an owner subscribed to the daily summary, when the business day closes, then the summary report is emailed once per business day, and a failed delivery is retried and logged. Full criteria detailed when planned (R3).
- **Depends on:** FR-NTF-003

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-RPT-001 | Reports use snapshot values from orders, invoices and payments, never current catalog prices or names | [Proposed] | all |
| BR-RPT-002 | Figures for a CLOSED business day are final; later corrections appear on the correction date with a reference to the original day | [Proposed] | FR-RPT-001 |
| BR-RPT-003 | Report data is filtered by the user's tenant and branch scope on the server | [Proposed] | all |

## 4. Data touched
Projections: SalesFact (per item line), DiscountFact, PaymentFact, RefundFact, ShiftFact, TicketFact, SessionFact; MetricDefinition; ExportJob.

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `reports.sales.view` | OWNER, ORG_ADMIN, BRANCH_MANAGER, ACCOUNTANT, AUDITOR |
| `reports.financial.view` (VAT, reconciliation) | OWNER, ACCOUNTANT, AUDITOR |
| `reports.dashboard.view` | OWNER, ORG_ADMIN, BRANCH_MANAGER |
| `reports.export` | OWNER, ACCOUNTANT, BRANCH_MANAGER |

## 6. Open questions and resolved decisions
- **Q-221 — Answered 2026-12-21:** the §1 definitions are adopted (gross before discounts; net = gross − discounts − post-fire voids, excluding VAT, SD and service charge; revenue on the settlement business day; refunds on the day issued). The VAT output is a Mushak 9.1-ready monthly summary. Checked at G-ACCT.
