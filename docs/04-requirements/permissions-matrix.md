# Permissions Matrix

> Status: Baseline v1.3 · Lifecycle stage: 2 — Document · Related: [catalog](README.md) · [FR-IAM](functional/FR-IAM.md) · [stakeholders-and-roles](../03-business-domain/stakeholders-and-roles.md) · [security-architecture](../07-architecture/security-architecture.md) · [ADR-012](../11-adr/ADR-012-authentication-devices-pin.md)

## 1. Principles [Proposed]

1. **Role templates are defaults, not hard-coded roles.** Each business template (FR-CFG-010) seeds the tenant with the role templates below. Tenants can clone and customize roles or create new ones (FR-IAM-003). A small café can give one user OWNER + CASHIER + INVENTORY_MANAGER.
2. **Permissions are named `context.resource.action`** and checked **on the server** for every command and query (FR-IAM-005). Hiding a button is only UX.
3. **Scope:** a role assignment is scoped to the tenant, a brand, or specific branches (FR-IAM-004). Permission checks are `has(permission) AND scope includes target branch`.
4. **Entitlement and enablement come before permission:** a permission has no effect if the module is not entitled (PLT) or not enabled for the branch (CFG). The evaluation order is entitlement → configuration → permission → business rule.
5. **Sensitive permissions** require a reason code and write an audit entry (FR-AUD-003). Many support **manager override**: a user without the permission can complete the action when an authorized user authenticates on the same device (PIN) and gives a reason (FR-IAM-006).
6. **Limits** (discount %, refund amount, paid-out amount, variance) are role attributes configured per tenant, not separate permissions.
7. **Platform roles are separate** from tenant roles. Platform staff have **no** access to tenant data without an approved, time-boxed, audited support grant (FR-PLT-011, FR-AUD-006).
8. **Least privilege:** new custom roles start with no permissions.

## 2. Permission catalog (R1)

Legend: **Sens** = sensitive (audited with before/after) · **Reason** = reason code required · **Ovr** = supports manager override.

### 2.1 Platform & tenant (PLT) — platform roles only
| Permission | Description | Sens | Reason | Ovr |
|---|---|---|---|---|
| `platform.tenant.manage` | Create, suspend, reactivate tenants | Y | Y | N |
| `platform.plan.manage` | Manage plans and limits | Y | N | N |
| `platform.subscription.manage` | Assign and modify subscriptions and add-ons | Y | Y | N |
| `platform.support.request_access` | Request a support access grant | Y | Y | N |
| `platform.support.access` | Use an approved grant (time-boxed) | Y | Y | N |
| `platform.ops.view` | Platform operations dashboard | N | N | N |
| `platform.user.manage` | Manage platform staff accounts and their MFA | Y | Y | N |
| `platform.agent_release.manage` | Publish and roll out signed edge-agent releases | Y | Y | N |

### 2.2 Organization (ORG)
| Permission | Description | Sens | Reason | Ovr |
|---|---|---|---|---|
| `org.brand.manage` | Brands | N | N | N |
| `org.branch.manage` | Branch data, hours, holidays, VAT BIN | Y | N | N |
| `org.branch.toggle_open` | Temporarily open/close branch or channel | Y | Y | N |
| `org.floor.manage` | Floors, zones, tables | N | N | N |
| `org.station.manage` | Stations and bindings | N | N | N |
| `org.device.pair` | Register or pair devices | Y | N | N |
| `org.device.revoke` | Suspend or revoke devices | Y | Y | N |
| `org.printer.manage` | Printers and peripherals | N | N | N |

### 2.3 Identity & access (IAM)
| Permission | Description | Sens | Reason | Ovr |
|---|---|---|---|---|
| `iam.user.manage` | Create and deactivate staff users, reset PIN | Y | N | N |
| `iam.role.manage` | Create and edit roles and permissions | Y | Y | N |
| `iam.role.assign` | Assign roles and scopes to users | Y | Y | N |
| `iam.session.revoke` | Revoke user or device sessions | Y | Y | N |
| `iam.user.reset_mfa` | Reset another user's MFA (lost authenticator); never one's own (FR-IAM-009, CR-007) | Y | Y | N |
| `iam.override.grant` | Act as an approver for overrides (implicit for holders of the target permission) | Y | — | — |

### 2.4 Configuration (CFG)
| Permission | Description | Sens | Reason | Ovr |
|---|---|---|---|---|
| `config.settings.edit_tenant` | Tenant- and brand-level settings | Y | N | N |
| `config.settings.edit_branch` | Branch-, channel- and device-level settings | Y | N | N |
| `config.module.enable` | Enable/disable modules and channels per branch (within entitlement) | Y | Y | N |
| `config.template.manage` | Receipt, KOT and invoice templates | N | N | N |
| `config.theme.manage` | Theme and branding | N | N | N |

### 2.5 Catalog (CAT) and Pricing (PRC)
| Permission | Description | Sens | Reason | Ovr |
|---|---|---|---|---|
| `catalog.view` | Read the catalog: drafts, versions and publications (all staff roles) | N | N | N |
| `catalog.item.manage` | Products, variants, modifiers, categories, menus (draft) | N | N | N |
| `catalog.publish` | Publish a catalog version to branches | Y | N | N |
| `catalog.availability.toggle_sold_out` | Sold-out (86) toggle | N | N | Y |
| `pricing.view` | Read tax categories and profiles, price lists, charge rules and pricing snapshots | N | N | N |
| `pricing.price.manage` | Price lists and base prices | Y | N | N |
| `pricing.tax.manage` | Tax categories and rates | Y | Y | N |
| `pricing.charge.manage` | Service, packaging and delivery charges | Y | N | N |
| `pricing.discount.apply` | Apply a manual discount within the role limit | Y | Y | Y |
| `pricing.discount.apply_above_limit` | Apply a discount above the role limit | Y | Y | Y |
| `pricing.discount_reason.manage` | Manage discount reason codes | N | N | N |

### 2.6 Ordering & dining (ORD, DIN)
| Permission | Description | Sens | Reason | Ovr |
|---|---|---|---|---|
| `ordering.order.create` | Create and submit orders (staff channels) | N | N | N |
| `ordering.order.accept` | Accept or reject submitted (QR/online) orders | N | Y (reject) | N |
| `ordering.order.edit_unsent` | Edit items not yet fired | N | N | N |
| `ordering.order.fire` | Send, hold and fire courses | N | N | N |
| `ordering.order.void_item` | Void an item before preparation | Y | Y | Y |
| `ordering.order.void_item_prepared` | Void an item after preparation started | Y | Y | Y |
| `ordering.order.cancel` | Cancel an order | Y | Y | Y |
| `ordering.order.transfer` | Transfer items or orders between sessions | Y | Y | N |
| `ordering.order.merge_split` | Merge or split orders | N | N | N |
| `ordering.order.view_all_branch` | View all orders in the branch (not only own) | N | N | N |
| `ordering.order.override_schedule` | Sell an item outside its menu schedule window | Y | Y | Y |
| `dining.floor.view` | View the live floor (tables, sessions, assigned waiters) | N | N | N |
| `dining.session.open_close` | Open and close dining sessions | N | N | N |
| `dining.session.request_bill` | Request the bill for a session (staff side) | N | N | N |
| `dining.session.transfer_combine` | Transfer or combine tables | N | N | N |
| `dining.session.reassign_waiter` | Reassign waiter or section | N | N | N |
| `dining.service_request.handle` | Acknowledge and resolve service requests | N | N | N |

### 2.7 Kitchen & fulfillment (KIT, TKW)
| Permission | Description | Sens | Reason | Ovr |
|---|---|---|---|---|
| `kitchen.ticket.view` | View KDS tickets | N | N | N |
| `kitchen.ticket.bump` | Bump items or tickets | N | N | N |
| `kitchen.ticket.recall` | Recall tickets | N | N | N |
| `kitchen.ticket.reprint` | Reprint KOT | Y | N | N |
| `kitchen.item.mark_served` | Mark served | N | N | N |
| `kitchen.print_queue.manage` | Retry or cancel queued print jobs | Y | N | N |
| `fulfillment.pickup.view` | View the pickup queue | N | N | N |
| `fulfillment.pickup.collect` | Mark takeaway collected | N | N | N |
| `fulfillment.pickup.early_handover` | Hand over before READY | Y | Y | Y |
| `fulfillment.pickup.override_payment_timing` | Release prepaid order before payment | Y | Y | Y |

### 2.8 Billing, payments & cash (BIL, PAY, CSH)
| Permission | Description | Sens | Reason | Ovr |
|---|---|---|---|---|
| `billing.check.create` | Generate checks | N | N | N |
| `billing.check.view` | View checks and balances for a session/order | N | N | N |
| `billing.check.split` / `billing.check.merge` | Split or merge checks | N | N | N |
| `billing.check.merge_cross_session` | Merge checks across sessions | Y | Y | Y |
| `billing.check.void` | Void a check (no payments) | Y | Y | Y |
| `billing.check.write_off` | Write off the unpaid balance of a check (walk-out, EC-017; CR-005) | Y | Y | Y |
| `billing.prebill.print` | Print pre-bill | N | N | N |
| `billing.receipt.reprint` | Reprint receipt or invoice | Y | N | Y |
| `billing.invoice.view` | View invoices and credit notes | N | N | N |
| `billing.invoice.edit_buyer` | Add buyer name/BIN before issue | N | N | N |
| `billing.invoice_series.manage` | Start an invoice sub-series after a lost counter (manager action) | Y | Y | N |
| `billing.invoice_number.resolve` | Explain or resolve an invoice-number exception (gap, duplicate) | Y | Y | N |
| `payments.payment.capture` | Capture payments | Y | N | N |
| `payments.payment.void` | Void a payment (own open shift, before invoice) | Y | Y | Y |
| `payments.refund.request` | Request a refund | Y | Y | Y |
| `payments.refund.approve` | Approve a refund (within limit) | Y | Y | — |
| `payments.refund.view` | View refunds and their status | N | N | N |
| `payments.mfs.verify` | Mark MFS payments verified | Y | N | N |
| `payments.method.configure` | Configure payment methods | Y | N | N |
| `cash.shift.open` / `cash.shift.close` | Open or close own shift | N | N | N |
| `cash.shift.approve_variance` | Approve shift variance | Y | Y | — |
| `cash.movement.paid_in` / `cash.movement.paid_out` | Paid-in / paid-out | Y | Y | Y |
| `cash.movement.correct` | Correct a recorded cash movement with a reversing entry | Y | Y | N |
| `cash.drawer.no_sale` | Open drawer without a sale | Y | Y | Y |
| `cash.report.x` / `cash.report.z` | X and Z reports | N | N | N |
| `cash.business_day.open` | Open the business day | Y | N | N |
| `cash.business_day.close` | Close the business day | Y | N | N |
| `cash.register.manage` | Manage registers | N | N | N |

### 2.9 Customers, reports, notifications, audit, integrations, sync (CUS, RPT, NTF, AUD, INT, SYN)
| Permission | Description | Sens | Reason | Ovr |
|---|---|---|---|---|
| `customers.profile.view` / `customers.profile.edit` | View or edit customer profiles | N/Y | N | N |
| `customers.profile.view_history` | Customer order history | N | N | N |
| `customers.profile.view_pii` | View full phone/email (otherwise masked) | Y | N | N |
| `customers.data.export` | Export personal data | Y | Y | N |
| `customers.data.erase` | Execute an erasure request | Y | Y | N |
| `customers.data_request.manage` | Receive, verify and reject personal-data requests | Y | Y | N |
| `reports.sales.view` | Sales reports | N | N | N |
| `reports.financial.view` | VAT and reconciliation reports | Y | N | N |
| `reports.dashboard.view` | Owner dashboard | N | N | N |
| `reports.export` | Export reports | Y | N | N |
| `notifications.template.manage` | Manage notification templates (R2) | N | N | N |
| `audit.log.view` | View the audit log | Y | N | N |
| `audit.log.export` | Export the audit log | Y | Y | N |
| `integrations.account.manage` | Manage gateway, SMS and other credentials | Y | Y | N |
| `integrations.log.view` | Integration logs | N | N | N |
| `sync.status.view` | Device and branch sync status | N | N | N |
| `sync.conflict.resolve` | Resolve offline conflicts in the review queue | Y | Y | N |
| `sync.edge_agent.manage` | Install, pair and update the edge agent | Y | N | N |
| `pos.app.access` / `waiter.app.access` | Access to staff app modes | N | N | N |

### 2.10 Additional permissions defined in the FR files (fine-grained and R2+)

Added in the documentation QA pass (2026-12-21) so that this catalog is the **single list of permission names**. Synonyms used in earlier drafts were replaced everywhere by the names in §2.1–2.9. The permissions below are additional: they are finer-grained than a §2.1–2.9 group, or they belong to later releases. Default role grants are in the owning FR file; the role matrix (§3) will be extended when each release is planned. **Rule:** a new permission name may only be used in a document after it is added here.

| Permission | Parent group / area | Release | Defined in |
|---|---|---|---|
| `platform.support.emergency_access` | Platform support (dual approval) | R1 | [FR-PLT](functional/FR-PLT.md) |
| `tenant.support_access.approve` | Tenant approves platform support access | R1 | [FR-PLT](functional/FR-PLT.md) |
| `platform.invoice.manage` | Platform billing | R2 | [FR-PLT](functional/FR-PLT.md) |
| `tenant.export.request` | Tenant data export | R2 | [FR-PLT](functional/FR-PLT.md) |
| `org.device.view` | Organization / devices | R1 | [FR-ORG](functional/FR-ORG.md) |
| `devices.printer.test` | Organization / printers | R1 | [FR-INT](functional/FR-INT.md) |
| `iam.user.reset_pin` | Identity & access | R1 | [FR-IAM](functional/FR-IAM.md) |
| `iam.audit.view_security` | Identity & access (security events) | R1 | [FR-IAM](functional/FR-IAM.md) |
| `config.setting.view` | Configuration (read effective config) | R1 | [FR-CFG](functional/FR-CFG.md) |
| `config.setting.lock` | Configuration (lock key for lower levels) | R1 | [FR-CFG](functional/FR-CFG.md) |
| `catalog.product.manage` · `catalog.menu.manage` · `catalog.modifier.manage` | Fine-grained split of `catalog.item.manage` | R1 | [FR-CAT](functional/FR-CAT.md) |
| `catalog.import` · `catalog.export` | Catalog bulk import/export (FR-CAT-014) | R2 | [FR-CAT](functional/FR-CAT.md) |
| `pricing.service_charge.waive` | Pricing (charges) | R1 | [FR-PRC](functional/FR-PRC.md) |
| `pricing.coupon.manage` | Pricing (coupons) | R2 | [FR-PRC](functional/FR-PRC.md) |
| `pricing.promotion.manage` | Pricing (promotions) | R3 | [FR-PRC](functional/FR-PRC.md) |
| `pricing.tax.exempt` | Pricing (tax exemption) | R3 | [FR-PRC](functional/FR-PRC.md) |
| `ordering.order.view` · `ordering.order.view_timeline` | Ordering (read) | R1 | [FR-ORD](functional/FR-ORD.md) |
| `dining.session.cancel` | Dining (cancel empty session) | R1 | [FR-DIN](functional/FR-DIN.md) |
| `dining.table.set_state` | Dining (cleaning / out of service) | R1 | [FR-DIN](functional/FR-DIN.md) |
| `dining.reservation.manage` | Dining (reservations) | R3 | [FR-DIN](functional/FR-DIN.md) |
| `qr.code.manage` · `qr.mode.configure` | QR channel administration | R1 | [FR-QR](functional/FR-QR.md) |
| `kitchen.station.configure` | Kitchen (station routing setup) | R1 | [FR-KIT](functional/FR-KIT.md) |
| `kitchen.ticket.prioritize` | Kitchen (rush flag) | R2 | [FR-KIT](functional/FR-KIT.md) |
| `fulfillment.pickup.write_off_uncollected` | Takeaway & pickup | R2 | [FR-TKW](functional/FR-TKW.md) |
| `billing.check.edit` | Billing (reallocate lines, add charge) | R1 | [state-machines](../06-domain-model/state-machines.md) |
| `billing.credit_note.issue` | Billing (only via the refund flow) | R1 | [FR-BIL](functional/FR-BIL.md) |
| `payments.reconciliation.view` | Payments (gateway reconciliation) | R2 | [FR-PAY](functional/FR-PAY.md) |
| `sync.conflict.view` | Sync (read the review queue) | R1 | [FR-SYN](functional/FR-SYN.md) |
| `sync.offline.extend` | Sync (extend max offline duration) | R1 | [FR-SYN](functional/FR-SYN.md) |
| `audit.reason_code.manage` | Audit (reason-code lists) | R1 | [FR-AUD](functional/FR-AUD.md) |
| `notifications.log.view` | Notifications | R2 | [FR-NTF](functional/FR-NTF.md) |
| `kiosk.device.manage` · `kiosk.device.exit_lockdown` | Kiosk | R2 | [FR-KSK](functional/FR-KSK.md) |
| `storefront.settings.manage` | Online storefront | R2 | [FR-ONL](functional/FR-ONL.md) |
| `delivery.zone.manage` · `delivery.dispatch.assign` · `delivery.task.update_own` · `delivery.cod.settle` | Delivery | R2–R3 | [FR-DLV](functional/FR-DLV.md) |
| `workforce.attendance.clock` · `workforce.attendance.view` · `workforce.attendance.correct_approve` · `workforce.schedule.manage` | Workforce | R2–R3 | [FR-EMP](functional/FR-EMP.md) |
| `customers.campaign.manage` | Customers & marketing | R4 | [FR-CUS](functional/FR-CUS.md) |
| `inventory.item.manage` · `inventory.recipe.manage` · `inventory.adjustment.create` · `inventory.adjustment.approve` · `inventory.transfer.manage` · `inventory.stocktake.manage` | Inventory | R3 | [FR-INV](functional/FR-INV.md) |
| `procurement.po.create` · `procurement.po.approve` · `procurement.grn.create` | Procurement | R3 | [FR-INV](functional/FR-INV.md) |
| `pricing.discount.request` | Pricing (request a discount for approval; WAITER default, Q-228) | R1 | [FR-WTR](functional/FR-WTR.md) |
| `ordering.item.remake_comp` | Ordering (remake or comp an item at ৳0; override) | R1 | [FR-ORD](functional/FR-ORD.md) |
| `payments.payment.verify` | Payments ("Payments to verify" list for offline card/MFS) | R1 | [FR-PAY](functional/FR-PAY.md) |
| `config.training_mode.manage` · `config.branch.go_live` | Configuration (training mode, go-live checklist) | R1 | [FR-PLT](functional/FR-PLT.md) |
| `platform.event.replay` | Platform operations (dead-letter queue replay) | R2 | [FR-PLT](functional/FR-PLT.md) |

## 3. Default role-template matrix (R1)

Legend:
- **✓** — granted, branch-scoped as assigned
- **S** — self/own only (own shift, own tables, own orders)
- **L** — granted up to the role limit; above the limit needs an override
- **O** — override-only: the user cannot do it alone, only approve others' requests
- **—** — not granted

Group columns:
- PLT, ORG, IAM, CFG = admin areas
- CAT/PRC = catalog and pricing management
- ORD = ordering create/fire
- VOID = void/cancel
- DIN = dining
- KIT = kitchen
- BIL = checks
- PAY = capture
- REF = refunds
- CSH = shift/cash
- DAY = business-day close
- RPT = reports
- AUD = audit
- INT = integrations
- SYN = sync conflicts

| Role template | PLT | ORG | IAM | CFG | CAT/PRC | ORD | VOID | DIN | KIT | BIL | PAY | REF | CSH | DAY | RPT | AUD | INT | SYN |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| PLATFORM_SUPER_ADMIN | ✓ | via grant | via grant | via grant | — | — | — | — | — | — | — | — | — | — | via grant | via grant | — | — |
| PLATFORM_SUPPORT | view | via grant | — | via grant | — | — | — | — | — | — | — | — | — | — | — | via grant | view | view |
| PLATFORM_FINANCE | subs | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — |
| OWNER | — | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | view | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| ORG_ADMIN | — | ✓ | ✓ | ✓ | ✓ | view | — | view | view | view | — | — | — | — | view (no export) | view (no export) | ✓ | view |
| BRANCH_MANAGER | — | ✓ (branch) | users (branch) | branch | sold-out, publish | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ approve | ✓ | ✓ | view | — | ✓ |
| SUPERVISOR | — | — | — | — | sold-out | ✓ | L / O | ✓ | ✓ | ✓ | ✓ | L / O | S + approve L | — | shift | — | — | view |
| CASHIER | — | — | — | — | — | ✓ | L | view, open | view | ✓ | ✓ | request | S | — | X/Z (S) | — | — | — |
| WAITER | — | — | — | — | — | ✓ | L (unsent) | S + open | mark served | ✓ (S tables) | config (default off) | — | — | — | — | — | — | — |
| HOST | — | — | — | — | — | — | — | ✓ (seat) | — | — | — | — | — | — | — | — | — | — |
| KITCHEN_MANAGER | — | stations | — | — | sold-out | — | — | — | ✓ | — | — | — | — | — | kitchen | — | — | — |
| KITCHEN_STAFF / BARTENDER | — | — | — | — | sold-out (config) | — | — | — | ✓ (station) | — | — | — | — | — | — | — | — | — |
| EXPO | — | — | — | — | — | — | — | — | ✓ + served | — | — | — | — | — | — | — | — | — |
| PACKER | — | — | — | — | — | — | — | — | view + collect | — | — | — | — | — | — | — | — | — |
| ACCOUNTANT | — | — | — | — | — | — | — | — | — | view | MFS verify | — | reports | — | ✓ incl. financial | view | — | — |
| AUDITOR | — | view | view | view | view | view | — | view | — | view | view | view | view | — | ✓ | ✓ | view | view |
| MARKETING_MANAGER | — | — | — | theme | promos (R2) | — | — | — | — | — | — | — | — | — | sales | — | — | — |
| GUEST_CUSTOMER / REGISTERED_CUSTOMER | — | — | — | — | — | own (QR/online, token-bound) | own (cancel before accept, R2) | own session requests | — | view own bill | own payments (R2) | — | — | — | — | — | — | — |

Notes:
- **CR-003 (CR-C12, CR-C19), decided 2026-12-21 with APR-007:**
  - `catalog.publish` is granted to BRANCH_MANAGER for their own branches, as this matrix said (FR-CAT updated).
  - ORG_ADMIN gets **no** `reports.export` and **no** `audit.log.export`, as the owning FRs say; exports stay with OWNER, ACCOUNTANT (reports) and AUDITOR (audit log).
  - The 16 permissions added by CR-003 are granted by the role templates as in the [seed](../13-detailed-design/data-model/seed.md#3-role-templates): `catalog.view` to every staff role; `pricing.view` to ORG_ADMIN, BRANCH_MANAGER, ACCOUNTANT, AUDITOR; `dining.floor.view` to BRANCH_MANAGER, SUPERVISOR, CASHIER, WAITER, HOST, AUDITOR; `dining.session.request_bill` to BRANCH_MANAGER, SUPERVISOR, CASHIER, WAITER; `fulfillment.pickup.view` to BRANCH_MANAGER, SUPERVISOR, CASHIER, EXPO, PACKER; `kitchen.print_queue.manage` to BRANCH_MANAGER, SUPERVISOR, CASHIER, KITCHEN_MANAGER; `billing.invoice_series.manage` to ORG_ADMIN, BRANCH_MANAGER; `billing.invoice_number.resolve` to BRANCH_MANAGER, ACCOUNTANT; `payments.refund.view` to ORG_ADMIN, BRANCH_MANAGER, SUPERVISOR, CASHIER, ACCOUNTANT, AUDITOR; `cash.business_day.open` and `cash.movement.correct` to BRANCH_MANAGER, SUPERVISOR; `customers.data_request.manage` to ORG_ADMIN. OWNER holds every tenant permission. `catalog.import`/`catalog.export` are R2.
  - **Platform roles map to permissions in code**, not in data (`plt.platform_user.platform_role`); §2.1 lists the permissions that code uses, including `platform.user.manage` and `platform.agent_release.manage`.
- **CR-005 (CR-C28, CR-C35), decided 2026-12-21 with APR-008:** `billing.check.write_off` is added (OWNER, BRANCH_MANAGER; others need an approval). PACKER gets `fulfillment.pickup.collect` (KIT "view + collect"), as the seed already granted.
- WAITER **PAY = config, default off** **[Confirmed Q-210]**: in R1 the waiter brings the bill folder to the cashier, who settles it. Waiters capture payments only if the tenant enables `payments.payment.capture` for waiters (FR-WTR-010).
- WAITER discounts: **request only** (`pricing.discount.request`); a SUPERVISOR or BRANCH_MANAGER approves **[Confirmed Q-228]**.

### 3.1 Pilot default limits [Confirmed Q-227]

Seeded by the CASUAL_DINING template as role attributes (FR-CFG-008); the client may change them at onboarding. "Manager" means a user with the manager-override capability for that action (SUPERVISOR or BRANCH_MANAGER) unless stated.

| Action | CASHIER | WAITER | SUPERVISOR | BRANCH_MANAGER | OWNER |
|---|---|---|---|---|---|
| Manual discount without approval | ≤ 10% | request only | role limit | role limit | unlimited |
| Void before fire (PENDING/HELD) | with reason | with reason (own unsent) | ✓ | ✓ | ✓ |
| Void after fire, comp, remake | request → manager | request → manager | ✓ (override) | ✓ (override) | ✓ |
| Refund | request only | — | request only (limit ৳0) | approve ≤ ৳5,000 | approve any amount |
| Paid-out | ≤ ৳500 per entry; above → manager | — | ✓ | ✓ | ✓ |
| Shift variance | ≤ ±৳100 accepted with a note; above → manager approval | — | approve | approve | approve |

Reason codes are always required for these actions (OSC-08). An OWNER may raise a BRANCH_MANAGER's refund limit.
- DISPATCHER, RIDER, INVENTORY_MANAGER, STOREKEEPER, PURCHASER and HR_MANAGER have **no R1 permissions** beyond app access. Their templates are activated with R2/R3 modules (FR-DLV, FR-INV, FR-EMP).
- Non-human actors:
  - DEVICE: permissions = intersection of the signed-in user's permissions and the device role mode.
  - EDGE_AGENT: may relay commands and print. It cannot originate business commands on its own.
  - SYSTEM: scheduled jobs, limited to the job's purpose.
  - INTEGRATION: callbacks only, for its own provider.

## 4. Separation-of-duties rules [Proposed]

| ID | Rule | Enforced by |
|---|---|---|
| SoD-1 | A user cannot approve their own refund, void, discount above limit, paid-out or variance (the approver must be a different user). **Default exception [Confirmed Q-104]:** OWNER and BRANCH_MANAGER may self-approve; each self-approval is audited, flagged `self_approved` and listed in the daily exceptions report. The tenant can switch the exception off (`approvals.self_approval_allowed`). SoD-2 to SoD-6 have no such exception. | FR-IAM-006, BR-PAY-012, BR-CSH-004 |
| SoD-2 | A user cannot grant themselves a role or permission, or raise their own limits | FR-IAM-003 |
| SoD-3 | The cashier who closed a shift cannot approve that shift's variance | BR-CSH-004 |
| SoD-4 | Platform support cannot approve their own support access grant; the tenant OWNER/ORG_ADMIN approves | FR-PLT-011 |
| SoD-5 | Inventory adjustments above the threshold need approval by a different user (R3) | BR-INV-003 |
| SoD-6 | Conflict-queue resolutions involving money require SUPERVISOR or above, and are audited | FR-SYN-009 |

## 5. Open questions and resolved decisions
- **Q-227 (+ Q-208, Q-211, Q-164) — Answered 2026-12-21:** pilot default limits as in §3.1.
- **Q-228 — Answered 2026-12-21:** waiters request discounts only.
- **Q-210 — Answered 2026-12-21:** waiter payment capture is config-off by default.
- **CR-007 (CR-C51), decided 2026-12-21 with APR-009:** `iam.user.reset_mfa` is added; only OWNER holds it by default (OWNER holds every TENANT-realm R1 permission).
- **Q-104 — Answered 2026-12-21:** owner/manager self-approval allowed by default, audited and flagged (SoD-1 exception).

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.1 | 2026-12-21 | CR-C12/C19 16 permissions added; catalog.publish and export grants decided | CR-003 / APR-007 |
| v1.2 | 2026-12-21 | CR-C28 `billing.check.write_off`; CR-C35 PACKER collect | CR-005 / APR-008 |
| v1.3 | 2026-12-21 | CR-C51 `iam.user.reset_mfa` | CR-007 / APR-009 |
