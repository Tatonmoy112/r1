# Stakeholders and Role Templates

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [permissions-matrix](../04-requirements/permissions-matrix.md), [FR-IAM](../04-requirements/functional/FR-IAM.md), [business-models](business-models.md), [app-and-screen-inventory](../09-ui-ux/app-and-screen-inventory.md), [ADR-012](../11-adr/ADR-012-authentication-devices-pin.md)

This document identifies **who has an interest** in the system (stakeholders) and **who acts in it** (role templates and non-human actors). The detailed permission grants per role are in the [permissions-matrix](../04-requirements/permissions-matrix.md).

## 1. Business stakeholders

| Stakeholder | Interest / goal | Involvement in the lifecycle | Decision rights |
|---|---|---|---|
| **Product owner / platform business owner** (us) | A sellable, maintainable SaaS product; recurring revenue | Approves scope, baseline, releases (stage 3 and 9) | Final say on scope, priorities, pricing |
| **Investors / company management** **[Assumption R-102]** | Time to market, cost, pilot success | Milestone reviews | Budget |
| **Pilot client** (casual dining, D4) | Faster service, fewer errors, cash control, keeps working when the internet drops | Discovery interviews, UAT (stage 8), feedback (stage 10) | Accepts pilot release (UAT sign-off) |
| **Future clients** (other segments) | Configurable fit without custom code | Market validation | — |
| **Restaurant guests** | Fast ordering, correct bills, clear allergens, Bangla support, data privacy | Usability testing of QR and online | — |
| **Platform engineering team** (all guideline roles) | Clear requirements, sound architecture, low operational toil | All stages | Technical decisions via ADRs |
| **Platform support & operations** | Diagnose client issues quickly and safely | Requirements for support access, monitoring | — |
| **Bangladesh tax advisor / VAT consultant** | Compliance of invoices, VAT rates and reports | Validates every [Verify] tax item in [bangladesh-context](bangladesh-context.md) | Sign-off on tax rules before R1 |
| **NBR (National Board of Revenue)** | VAT collection, EFD/SDC compliance | External regulator | Law and orders |
| **Payment providers** (bKash, Nagad, SSLCommerz, card acquirers) | Compliant integration | Merchant onboarding, sandbox access, certification | API terms |
| **SMS gateway provider** | Message delivery | Integration | — |
| **Hardware vendors** (printers, tablets, kiosks, terminals) | Device compatibility | Hardware validation | — |
| **Delivery aggregators** (R3) | Order integration | Partner API access | API terms |

## 2. Role templates (human users)

Role templates are **starting points**. Tenants can clone them into custom roles (FR-IAM-003), and every assignment is scoped to tenant, brand or branches (FR-IAM-004). Device mode names follow the canonical list: POS, WAITER, KDS, EXPO, ORDER_DISPLAY, KIOSK, EDGE_AGENT.

### 2.1 Platform roles (our company; separate from tenant users, FR-IAM-012)

| Role | Responsibilities | Primary app | Key capabilities | May approve |
|---|---|---|---|---|
| `PLATFORM_SUPER_ADMIN` | Whole platform | Admin (platform console) | Tenants, plans, subscriptions, entitlements, platform settings | Tenant suspension, plan changes |
| `PLATFORM_SUPPORT` | Client troubleshooting | Admin (platform console) | Read tenant health, device/sync status; **tenant data only through a tenant-approved, time-boxed, audited support grant** (FR-PLT-011) | — |
| `PLATFORM_FINANCE` | Subscription billing | Admin (platform console) | Subscription invoices, payment status (FR-PLT-009) | Subscription credits |

### 2.2 Tenant roles

| Role | Responsibilities | Primary app / device mode | Key capabilities | Sensitive actions they may approve (manager override, FR-IAM-006) |
|---|---|---|---|---|
| `OWNER` | Owns the business | Admin + owner dashboard (mobile web) | Everything in the tenant, including billing, roles and support grants | All |
| `ORG_ADMIN` | Manages brands, branches, configuration | Admin | Org structure, catalog, pricing, users, config | Price changes, role changes |
| `BRANCH_MANAGER` | Daily branch operations | Admin + ops (POS) | Branch config, staff, floor, shifts, reports, sold-out, refunds | Large discounts, voids after preparation, refunds, shift variance, no-sale drawer, offline conflict resolution, business-day close |
| `SUPERVISOR` | Floor/shift supervision | Ops (POS, WAITER) | Operational approvals within limits | Discounts up to a limit, voids, transfers, reprints |
| `CASHIER` | Orders, billing, payments, drawer | Ops: POS | Create orders (all fulfillment types), checks, payments, open/close own shift | — |
| `WAITER` | Table service | Ops: WAITER | Sessions, orders, courses, QR approvals, bills, collect payment if permitted | — |
| `HOST` | Seating, reservations, waitlist | Ops: WAITER (host view) / admin | Floor view, open sessions, reservations (R3) | — |
| `KITCHEN_MANAGER` | Kitchen operations | Ops: EXPO / KDS + admin | Stations, routing, sold-out, kitchen reports | Recall, waste approval (R3) |
| `KITCHEN_STAFF` | Food preparation | Ops: KDS | Bump items/tickets, mark sold-out (if permitted) | — |
| `BARTENDER` | Beverage preparation | Ops: KDS (bar station) | As kitchen staff for the bar station | — |
| `EXPO` | Quality check and coordination | Ops: EXPO | Expo view, mark order ready, recall | — |
| `PACKER` | Takeaway/delivery packing | Ops: EXPO / ORDER_DISPLAY | Mark packed/ready, collection verification | — |
| `DISPATCHER` (R3) | Delivery assignments | Ops / admin | Dispatch board, rider assignment | — |
| `RIDER` (R3) | Deliver orders | Rider view (mobile) | Assigned deliveries, delivered/failed, COD | — |
| `INVENTORY_MANAGER` (R3) | Stock control | Admin | Stock, recipes, adjustments, stocktakes | Stock adjustments, waste |
| `STOREKEEPER` (R3) | Receiving and movements | Admin (tablet) | Goods receiving, transfers | — |
| `PURCHASER` (R3) | Supplier purchases | Admin | Suppliers, purchase orders | — |
| `ACCOUNTANT` | Financial records | Admin | Financial reports, reconciliation, exports, VAT reports | Reconciliation sign-off |
| `MARKETING_MANAGER` (R2+) | Promotions, loyalty, campaigns | Admin | Coupons, promotions, segments | — |
| `HR_MANAGER` (R2+) | Staff and schedules | Admin | Staff profiles, attendance, schedules | Attendance corrections |
| `AUDITOR` | Independent review | Admin (read-only) | Read-only financial, operational and audit logs | — |

### 2.3 Customers

| Role | Description | Channels |
|---|---|---|
| `GUEST_CUSTOMER` | Orders without an account. Optionally gives name/phone for the token or receipt (FR-IAM-011). | QR, KIOSK, ONLINE (guest checkout), POS/PHONE (captured by staff) |
| `REGISTERED_CUSTOMER` | Phone-OTP account with addresses, history, loyalty (FR-IAM-010) | ONLINE, QR (R2) |

### 2.4 Non-human actors

| Actor | Description | Authentication |
|---|---|---|
| `DEVICE` | A registered POS/waiter/KDS/expo/display/kiosk device. Acts on behalf of the PIN-signed-in user. Kiosk and display devices act on their own within device scope. | Device token from pairing (FR-ORG-007) |
| `EDGE_AGENT` | Branch LAN relay, print spooler, sync queue | Device token (EDGE_AGENT mode) |
| `SYSTEM` | Scheduled jobs and workers (outbox relay, reconciliation, sold-out reset) | Internal service identity |
| `INTEGRATION` | Inbound gateway/aggregator callbacks | Signature verification per provider |

## 3. Role combinations for small businesses

A café or small casual restaurant often has 3–6 people. The system must allow **one person to hold several roles** without workarounds. **[Proposed]**

| Small-business person | Suggested role set | Notes |
|---|---|---|
| Owner-operator | `OWNER` (+ acts as `BRANCH_MANAGER`, `CASHIER`) | Owner PIN can approve their own discounts. These are logged as *self-approved* in audit, so the owner sees a clean record. |
| Senior staff | `SUPERVISOR` + `CASHIER` + `WAITER` | Covers the counter and the floor |
| Cook | `KITCHEN_STAFF` (+ `KITCHEN_MANAGER` sold-out rights) | |

## 4. Separation-of-duties recommendations **[Proposed]**

These are defaults. The tenant may relax them, and any relaxation is visible in configuration and audit.

| # | Rule | Reason | Requirement link |
|---|---|---|---|
| SoD-1 | The user who **records** a refund, void-after-preparation or above-limit discount should not be the **approver**, unless they are `OWNER` or `BRANCH_MANAGER`. Self-approval is **enabled by default**: every self-approval is audited, flagged `self_approved` and listed in the daily exceptions report, and the tenant can enforce strict SoD-1 [Confirmed Q-104] | Fraud prevention | FR-IAM-006, FR-PAY-010, FR-ORD-009 |
| SoD-2 | A cashier cannot approve their own **shift-close variance** above the threshold | Cash control | FR-CSH-005 |
| SoD-3 | Users who change **prices or tax settings** should not also run **refunds** in the same period without review | Margin manipulation | FR-PRC-001, FR-PRC-003 |
| SoD-4 | `PLATFORM_SUPPORT` access to tenant data requires a **tenant-side grant** and is always visible to the tenant | Trust and privacy | FR-PLT-011, FR-AUD-006 |
| SoD-5 | **Role and permission changes** require `OWNER` or `ORG_ADMIN` and are audited | Privilege escalation | FR-IAM-003, FR-AUD-001 |
| SoD-6 | `AUDITOR` is strictly read-only, with no export of personal data unless explicitly granted | Least privilege | NFR-PRIV-001 |

## 5. Open items and resolved decisions

| ID | Item |
|---|---|
| Q-104 | **Answered 2026-12-21:** owner and manager self-approval is allowed by default (small restaurants often have one manager on shift). Each one is audited, flagged `self_approved` and listed in the daily exceptions report (FR-RPT). The tenant can enforce SoD-1. |
| Q-105 | **Answered 2026-12-21 (with Q-210):** waiters do not take payment in R1 by default. The waiter brings the bill folder to the cashier, who settles it; `payments.payment.capture` stays config-off for WAITER. |
| R-102 | Stakeholder list assumes an investor/management layer. If absent, the approval roles in [approval-log](../12-project-management/approval-log.md) simplify. |
