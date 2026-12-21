# System Workflows

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [state-machines](../06-domain-model/state-machines.md), [conceptual-erd](../06-domain-model/conceptual-erd.md), [channel-fulfillment-matrix](../03-business-domain/channel-fulfillment-matrix.md), [data-flow](../07-architecture/data-flow.md), [requirements catalog](../04-requirements/README.md)

These workflows trace complete user journeys through the shared core. They show that every channel uses the **same** Ordering, Pricing, Kitchen, Billing and Payments services. Each workflow lists its FR IDs, and the [traceability-matrix](../12-project-management/traceability-matrix.md) links them back. Failure scenarios described here are formalized as edge cases in [edge-cases](../10-quality/edge-cases.md).

## Index

| # | Workflow | Release | Channels / actors | Key FRs |
|---|---|---|---|---|
| 01 | [QR dine-in ordering](01-qr-dine-in.md) | R1 (QR payment R2) | Guest (QR), waiter | FR-QR-001..014, FR-DIN-002, 008, FR-ORD-001..006 |
| 02 | [Waiter table service](02-waiter-table-service.md) | R1 | Waiter, host, kitchen | FR-WTR-*, FR-DIN-001..007, FR-ORD-007, 012 |
| 03 | [POS dine-in, takeaway & phone](03-pos-dine-in-and-takeaway.md) | R1 | Cashier, kitchen, customer | FR-POS-*, FR-TKW-001..008, FR-ORD-024 |
| 04 | [Kiosk order](04-kiosk-order.md) | R2 | Customer (kiosk), kitchen | FR-KSK-*, FR-PAY-013 |
| 05 | [Online pickup & delivery](05-online-pickup-and-delivery.md) | R2 | Customer (web), staff, rider | FR-ONL-*, FR-PAY-006, 009, FR-DLV-001 |
| 06 | [Split bill & payment](06-split-bill-and-payment.md) | R1 | Waiter, cashier, guest | FR-BIL-001..012, FR-PAY-001..008 |
| 07 | [Refund, void & cancel](07-refund-void-cancel.md) | R1 | Cashier, supervisor, kitchen | FR-ORD-009, 010, FR-PAY-010, 011, FR-BIL-006 |
| 08 | [Shift & business-day close](08-shift-and-business-day-close.md) | R1 | Cashier, branch manager | FR-CSH-001..008 |
| 09 | [Offline operation & resync](09-offline-and-resync.md) | R1 | POS, waiter, KDS, edge agent | FR-SYN-001..012, FR-POS-010, FR-KIT-015 |
| 10 | [Tenant onboarding & configuration](10-tenant-onboarding-and-configuration.md) | R1 | Platform admin, owner, org admin | FR-PLT-001..012, FR-ORG-*, FR-CFG-* |
| 11 | [Catalog publish & sold-out](11-catalog-publish-and-sold-out.md) | R1 | Org admin, cashier, kitchen, guests | FR-CAT-009, 010, 012, FR-ORD-003, FR-PRC-014 |
| 12 | [Table 05 cross-channel scenario](12-table-05-cross-channel-scenario.md) | R1 | All dine-in channels | FR-DIN-003, FR-ORD-021, FR-KIT-001, FR-BIL-002 |

## Legend

| Notation | Meaning |
|---|---|
| `App` participants | Channel UI: QR web, Kiosk, POS, Waiter, Online, Admin, KDS |
| `API` | NestJS command/query gateway: auth, tenant context, entitlement, permission, idempotency ([data-flow](../07-architecture/data-flow.md)) |
| `Ordering`, `Pricing`, `Kitchen`, `Billing`, `Payments`, `Cash` | Bounded-context application services inside the modular monolith |
| `Outbox/Worker` | Transactional outbox relay publishing domain events |
| `Realtime` | WebSocket gateway pushing events to rooms |
| `Edge` | Branch Edge Agent (LAN relay, print spooler) |
| `Gateway` | External payment provider (SSLCommerz, bKash, Nagad) |
| Solid arrow `->>` | synchronous request · dashed `-->>` response or async event |
| `STATE` in caps | canonical state from [state-machines](../06-domain-model/state-machines.md) |

## Workflow template

Every workflow file has these sections: **Purpose · Actors · Preconditions · Trigger · Main flow (sequence diagram + numbered steps) · Alternative flows · Failure points & recovery · Postconditions · Requirements covered**.

## Cross-cutting invariants

These hold in every workflow:
1. Every command carries `tenant_id`, `branch_id`, `device_id`, the actor, and an **idempotency key**. Retries never duplicate effects (FR-ORD-002, FR-PAY-008).
2. Prices and taxes are **recomputed on the server** at submission. The client's figures are a preview only (FR-PRC-012).
3. Each state change writes its outbox event **in the same transaction** (FR-ORD-015, [ADR-010](../11-adr/ADR-010-outbox-domain-events.md)).
4. Sensitive actions (void after fire, discount above limit, refund, no-sale, variance) need a permission or a manager override and are audited (FR-IAM-006, FR-AUD-001).
5. Source attribution (channel, device, user) is kept per order item (FR-ORD-021).
