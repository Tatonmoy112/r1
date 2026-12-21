# Threat model — POS order and pay (POS)

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [threat model](../README.md), [abuse cases](../abuse-cases.md), [security-architecture](../../../07-architecture/security-architecture.md), [FR-POS](../../../04-requirements/functional/FR-POS.md), [FR-ORD](../../../04-requirements/functional/FR-ORD.md), [TC-POS](../../test-cases/TC-POS.md), [TC-SEC](../../test-cases/TC-SEC.md)

**FRs in scope:** FR-POS-001, FR-POS-002, FR-POS-003, FR-POS-004, FR-POS-005, FR-POS-006, FR-POS-007, FR-POS-008, FR-POS-009, FR-POS-010, FR-POS-011, FR-POS-012, FR-POS-013, FR-POS-015, FR-ORD-001, FR-ORD-002, FR-ORD-003, FR-ORD-004, FR-ORD-009, FR-ORD-010, FR-ORD-011, FR-ORD-014, FR-ORD-015, FR-ORD-016, FR-ORD-017, FR-ORD-020, FR-ORD-021, FR-ORD-023, FR-ORD-024, FR-ORD-026, FR-TKW-001, FR-TKW-002, FR-TKW-003, FR-TKW-004, FR-TKW-006, FR-TKW-008, FR-CUS-001, FR-CUS-002, FR-CUS-008, FR-PRC-001, FR-PRC-003, FR-PRC-004, FR-PRC-005, FR-PRC-006, FR-PRC-008, FR-PRC-011, FR-PRC-012, FR-PRC-013, FR-PRC-014, FR-INT-003

The cashier works on a paired POS (PWA) with a PIN session. The POS takes dine-in, takeaway and phone orders, applies discounts within role limits, looks up customers and hands over to checkout ([PAY](pay.md)). Commands go through the local outbox to the cloud, or to the edge agent when the internet is down ([SYN](syn.md)).

## Data flow

```mermaid
flowchart LR
  subgraph LAN["Branch LAN: semi-trusted"]
    POS["POS PWA on paired device"]
    AG["Edge agent"]
    PR["Receipt printer and drawer"]
  end
  subgraph CLOUD["Cloud VPC: trusted"]
    API["API staff realm"]
    CALC["Pricing calculator"]
    DB[("PostgreSQL with RLS")]
  end
  POS -->|"commands with Idempotency-Key, PIN session"| API
  POS -->|"LAN fallback: WSS"| AG
  AG -->|"print jobs"| PR
  AG -->|"replay"| API
  API --> CALC
  API --> DB
```

## Assets and entry points

- **Assets:** orders and lines with price snapshots; discounts, comps and remakes; approval tokens; customer profiles (phone numbers); the cashier's PIN session; display and pickup numbers.
- **Entry points:** `ord_submitOrder`, `ord_voidItem`, `ord_cancelOrder`, `ord_applyItemDiscount`, `ord_compItem`, `ord_remakeItem`, `prc_quote`, `cus_searchCustomers`, `iam_startDeviceUserSession`, `iam_createApproval`, `cat_setSoldOut`, `kit_collectPickup`, `kit_handOverEarly`.

## Threats

| THR | STRIDE | Threat | Entry point / asset | L | I | Risk | Controls | Residual | Verified by |
|---|---|---|---|---|---|---|---|---|---|
| THR-POS-01 | S | A cashier uses a manager's PIN, seen over the shoulder, to approve their own overrides | `iam_createApproval` · `iam.approval` | M | H | High | Approver must differ from requester (BR-IAM-009); approval single-use and bound to the command hash (BR-IAM-010); PIN masking; daily self-approval exceptions report (`rpt_listSelfApprovalExceptions`) | Medium: an observed PIN stays valid until changed; tracked as R-154 | TC-IAM-006-02, TC-IAM-006-03, TC-RPT-005-03 |
| THR-POS-02 | S | A takeaway order is collected by someone who guessed the pickup token | `kit_collectPickup` · pickup token | M | L | Low | Handover must match token, phone or order number (FR-TKW-006); early handover needs confirmation and is audited (`kit_handOverEarly`) | Low | TC-TKW-006-04, TC-TKW-006-02 |
| THR-POS-03 | T | Prices or discounts changed in the local store or the request before submission | `ord_submitOrder` · line snapshots | M | H | High | Client totals informational (BR-ORD-003); server calculator authoritative and versioned (BR-PRC-019, `prc_quote`); role discount limits (BR-PRC-013) | Low | TC-PRC-012-01, TC-PRC-008-02, TC-POS-005-03 |
| THR-POS-04 | T | Server-owned fields (tenant, price, status, author) set through extra request fields | `ord_submitOrder` | M | H | High | Strict request schemas reject unknown fields (NFR-SEC-002); tenant and actor from credentials only | Low | TC-NFR-SEC-002-53 |
| THR-POS-05 | T | A replayed or duplicated command double-counts or hides an order | `ord_submitOrder` · `core.idempotency_record` | M | M | Medium | Idempotency-Key on every mutating command (BR-ORD-004, ADR-008); records scoped per tenant | Low | TC-ORD-002-01, TC-ORD-002-02, TC-NFR-SEC-001-54 |
| THR-POS-06 | R | A cashier denies a void, comp or discount | `ord_voidItem` · `aud.audit_entry` | M | M | Medium | Reason code required (BR-AUD-005); actor and approver in the audit (FR-AUD-001); `ordering.item.voided`; value-reductions report (FR-RPT-005) | Low | TC-ORD-009-02, TC-RPT-005-01, TC-AUD-003-01 |
| THR-POS-07 | I | Customer phone numbers shown to cashiers beyond need | `cus_searchCustomers` · `cus.customer_profile` | M | M | Medium | Masking without `customers.profile.view_pii` (NFR-PRIV-001); history needs its own permission; search limited to role scope (BR-ORD-028) | Low | TC-NFR-PRIV-001-01, TC-CUS-002-02, TC-ORD-020-02 |
| THR-POS-08 | I | Order search returns another tenant's orders | `ord_getOrder` · order search | L | H | Medium | Every query filtered to tenant and scope (BR-IAM-007); RLS fail-closed (NFR-SEC-001, ADR-003) | Low | TC-ORD-020-04, TC-NFR-SEC-001-01 |
| THR-POS-09 | D | A cloud outage stops sales at the branch | POS outbox · edge agent | M | H | High | LAN mode through the edge agent (ADR-007, FR-POS-010); offline target NFR-OFF-001 | Medium: LAN or power loss still stops the agent; tracked as R-001 and R-306 | TC-POS-010-01, TC-NFR-OFF-001-01 |
| THR-POS-10 | E | A cashier calls manager-only operations directly, bypassing hidden buttons | any staff operation | M | H | High | `x-permission` on every operation with default deny (BR-IAM-008); generated authorization tests per role template | Low | TC-IAM-005-02, TC-POS-012-02, TC-POS-011-02, TC-IAM-003-06 |
| THR-POS-11 | E | A cashier comps or remakes items for friends without approval | `ord_compItem` · `ord_remakeItem` | M | M | Medium | Comps and remakes need a reason and a manager override (BR-ORD-035); appear in the value-reductions report | Low | TC-ORD-026-02, TC-ORD-026-03 |
