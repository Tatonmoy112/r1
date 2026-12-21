# Test Cases — RPT (Reporting)

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [test-cases README](README.md), [FR-RPT](../../04-requirements/functional/FR-RPT.md), [edge-cases](../../10-quality/edge-cases.md), [non-functional](../../04-requirements/non-functional.md)

Execution fields for every row: Actual result: — · Status: Not run · Last run: —

Report definitions are confirmed at G-ACCT (APR-006). Reconciliation TCs run on the fixture `fx-open-service` after a scripted business day ("day script": 120 orders across POS, waiter and QR; cash, card and MFS; 5 discounts, 3 voids, 2 refunds; 1 comp).

### FR-RPT-001 — Sales summary by day/hour/branch
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-RPT-001-01 | FR-RPT-001 AC-1 | none | The summary shows every required measure per day and per hour | Integration | Positive | Day script run; projections caught up | 1. Get the sales summary for the day, grouped by hour. | Gross, discounts, net, charges, tax, total billed, refunds, collected, orders, guests and AOV per day and per hour; hours sum to the day | `rpt_getSalesSummary` · `billing.invoice.issued` | P0 | S2 | To automate (integration) | CI |
| TC-RPT-001-02 | FR-RPT-001 AC-2 | none | Totals reconcile with the Z reports and with invoices minus credit notes | Integration | Positive | Day script run; all shifts closed | 1. Sum the day's Z reports. 2. Sum invoices minus credit notes. 3. Compare with the summary. | Collected = Σ Z collected; total billed − refunds = Σ invoices − Σ credit notes, to the poisha | `rpt_getSalesSummary` · `csh_getZReport` · `rpt_listTaxDocuments` · `cash.business_day.closed` | P0 | S1 | To automate (integration) | CI |
| TC-RPT-001-03 | FR-RPT-001 AC-3 | none | A user sees only branches in their role scope | Security | Negative | Two branches; BRANCH_MANAGER scoped to DHK1 | 1. Request DHK1. 2. Request DHK2. 3. Request without a branch filter. | Step 1 data; step 2: 403 `REPORT_BRANCH_OUT_OF_SCOPE`; step 3: DHK1 only | `rpt_getSalesSummary` | P0 | S1 | To automate (security) | CI |

### FR-RPT-002 — Sales by channel and fulfillment type
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-RPT-002-01 | FR-RPT-002 AC-1 | none | Channel totals equal net sales and a mixed QR+waiter session is split by item source | Integration | Positive | Day script with one session holding QR and waiter items | 1. Get sales by channel. 2. Compare with net sales of FR-RPT-001 for the same filters. | Σ channels = net sales; the mixed session's items appear under QR and WAITER by item source | `rpt_getSalesByChannel` · `rpt_getSalesSummary` | P0 | S2 | To automate (integration) | CI |

### FR-RPT-003 — Product, category and modifier sales
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-RPT-003-01 | FR-RPT-003 AC-1 | none | Product sales use snapshot names at sale time, grouped by product id | Integration | Positive | "Beef Tehari" sold 5 times, then renamed "Tehari (Beef)" and sold 3 times | 1. Get product sales by product, variant, category and modifier. | One product group with quantity 8; both snapshot names shown; modifiers counted separately | `rpt_getProductSales` | P0 | S3 | To automate (integration) | CI |

### FR-RPT-004 — Payments by method and cash reconciliation
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-RPT-004-01 | FR-RPT-004 AC-1 | none | Collected by method, unverified MFS, voided payments and shift variances are shown | Integration | Positive | Day script with 2 unverified MFS, 1 voided payment, one shift variance −৳50 | 1. Get the payment report. | Totals per method; 2 unverified MFS; 1 voided; variance −৳50 on its shift | `rpt_getPaymentReport` · `payments.payment.captured` · `payments.payment.voided` | P0 | S2 | To automate (integration) | CI |
| TC-RPT-004-02 | FR-RPT-004 AC-2 | none | The report drills down to individual payments | E2E | Positive | As above | 1. Click the MFS total. | List of the underlying payments with links | `rpt_getPaymentReport` · `pay_listPayments` | P0 | S3 | To automate (e2e) | Test |

### FR-RPT-005 — Discounts, voids, refunds, cancellations
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-RPT-005-01 | FR-RPT-005 AC-1 | none | Each value-reduction row has actor, approver, reason, amount, time, device and order link | Integration | Positive | Day script | 1. List value reductions. | 11 rows (5 discounts, 3 voids, 2 refunds, 1 comp), each with the 7 fields | `rpt_listValueReductions` | P0 | S2 | To automate (integration) | CI |
| TC-RPT-005-02 | FR-RPT-005 AC-2 | none | Filter by user and by reason | Integration | Equivalence | Day script | 1. Filter by cashier C1. 2. Filter by reason "Guest changed mind". | Only matching rows | `rpt_listValueReductions` | P0 | S3 | To automate (integration) | CI |
| TC-RPT-005-03 | FR-RPT-005 AC-3 | none | The daily exceptions report lists every self-approved action | Integration | Positive | `approvals.self_approval_allowed` on for OWNER; owner approves own ৳300 discount | 1. List self-approval exceptions for the day. | One row with actor, action, amount and reason | `rpt_listSelfApprovalExceptions` · `iam.approval.recorded` | P0 | S2 | To automate (integration) | CI |

### FR-RPT-006 — VAT report supporting statutory filing [Verify]
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-RPT-006-01 | FR-RPT-006 AC-1 | none | VAT totals by rate and category for a month, with invoice ranges and credit notes | Integration | Positive | A month of scripted sales on 2 registers with `fx-tax` | 1. Get the VAT report for the month. 2. Request an invalid period (month 13). | Totals by rate and category; invoice ranges per register series; credit notes listed; step 2: 422 `REPORT_PERIOD_INVALID` | `rpt_getVatReport` · `rpt_listTaxDocuments` | P0 | S1 | To automate (integration) | CI |
| TC-RPT-006-02 | FR-RPT-006 AC-2 | none | Mushak 9.1-ready monthly summary by tax profile with invoice and 6.7 listings per register series (G-ACCT) | UAT | Positive | Same month; accountant present | 1. Export the summary. 2. Accountant compares with a manual Mushak 9.1 draft. | Sales value, VAT and SD per tax profile match; listings complete per series | `rpt_getVatReport` · `rpt_createExport` | P0 | S1 | Manual by design | Staging |

### FR-RPT-007 — Shift/cashier reports
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-RPT-007-01 | FR-RPT-007 AC-1 | none | Shift reports show the same figures as X/Z reports across shifts and dates, with variances and approvals | Integration | Positive | 3 closed shifts over 2 days, one with an approved variance | 1. List shift reports for the 2 days. 2. Compare with each Z report. | Figures equal; approved variance shows the approver | `rpt_listShiftReports` · `csh_getZReport` · `cash.shift.closed` · `cash.shift.variance_approved` | P0 | S2 | To automate (integration) | CI |

### FR-RPT-011 — Owner dashboard with near-real-time KPIs
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-RPT-011-01 | FR-RPT-011 AC-1 | none | KPI tiles use the FR-RPT-014 definitions | Integration | Positive | Day script | 1. Get the dashboard. 2. Compare each tile with the sales summary measure of the same name. | Values equal; each tile names its metric definition | `rpt_getOwnerDashboard` · `rpt_listMetricDefinitions` | P1 | S3 | To automate (integration) | CI |
| TC-RPT-011-02 | FR-RPT-011 AC-2 | none | Each tile shows the timestamp of its freshest data; an offline branch shows "last synced at" | E2E | Positive | Branch DHK2 in LAN_ONLY for 30 min | 1. Open the dashboard. | Freshness timestamp per tile; DHK2 tile shows "last synced at" 30 min ago | `rpt_getOwnerDashboard` · `syn_getBranchSyncStatus` | P1 | S3 | To automate (e2e) | Test |

### FR-RPT-013 — Export CSV/XLSX/PDF
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-RPT-013-01 | FR-RPT-013 AC-1 | none | Large exports run in the background and notify on completion | Integration | Positive | `fx-volume-pilot`; 12-month product sales | 1. Create an XLSX export. 2. Poll before completion. 3. Wait. | 202 with export id; step 2: 409 `REPORT_EXPORT_NOT_READY`; then COMPLETED and `reporting.export.completed` notification | `rpt_createExport` · `rpt_getExport` · `reporting.export.completed` | P0 | S2 | To automate (integration) | CI |
| TC-RPT-013-02 | FR-RPT-013 AC-2 | none | Exports are audited | Integration | Positive | Any export | 1. Export. 2. Read the audit log. | Audit entry with user, report, filters and format | `rpt_createExport` · `aud_listAuditEntries` | P0 | S2 | To automate (integration) | CI |
| TC-RPT-013-03 | FR-RPT-013 AC-3 | none | Personal-data columns are excluded without `customers.data.export` | Security | Decision table | Report with customer phone column; user A with, user B without `customers.data.export` | 1. Export as A. 2. Export as B. | A's file has the columns; B's file omits them | `rpt_createExport` · `rpt_getExport` | P0 | S1 | To automate (security) | CI |
| TC-RPT-013-04 | FR-RPT-013 AC-1 | none | A failed export is reported | Integration | Negative | Storage write fails (fault injection) | 1. Create an export. | Status FAILED; `reporting.export.failed`; user notified | `rpt_createExport` · `reporting.export.failed` | P0 | S3 | To automate (integration) | CI |

### FR-RPT-014 — Published metric definitions (gross, net, collected, etc.)
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-RPT-014-01 | FR-RPT-014 AC-1 | none | Every report column has a definition matching the published table | Contract | Positive | Metric definition list | 1. For each report, compare columns with the definitions endpoint. | Every column has a definition key and tooltip text equal to FR-RPT §1 | `rpt_listMetricDefinitions` · `rpt_getSalesSummary` | P0 | S3 | To automate (contract) | CI |
| TC-RPT-014-02 | FR-RPT-014 AC-2 | none | Definitions are versioned with effective dates | Integration | State transition | Definition "net sales" v1 | 1. Apply a definitions release adding v2 effective next month (definitions ship with the release, no edit API). 2. List definitions for this month and next month. | This month shows v1, next month v2, both with effective dates | `rpt_listMetricDefinitions` | P0 | S3 | To automate (integration) | CI |
