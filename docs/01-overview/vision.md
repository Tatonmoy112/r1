# Product Vision

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [scope-and-mvp](scope-and-mvp.md), [glossary](glossary.md), [business-models](../03-business-domain/business-models.md), [bounded-contexts](../06-domain-model/bounded-contexts.md)

## 1. Problem statement

Restaurants in Bangladesh, and in similar markets, run their front-of-house, kitchen and cash on a patchwork of tools: a standalone POS or paper slips, a separate QR menu (often just a PDF), aggregator tablets for delivery, and spreadsheets for reports. This causes:

| Problem | Effect on the business |
|---|---|
| Orders are re-keyed between channels (QR → waiter → POS → kitchen) | Errors, delays, missed items, disputes over the bill |
| No single view of a table's visit | Split bills are slow and error-prone; walk-outs and unbilled items |
| Paper KOTs and verbal kitchen coordination | Late food, items prepared twice, no prep-time data |
| Weak cash controls | Unexplained cash variances, unauthorized discounts and voids |
| Internet and power interruptions | POS stops, so service stops or falls back to paper and data is lost [Assumption R-001] |
| VAT invoicing handled manually | Compliance risk and owner time [Verify: see [bangladesh-context](../03-business-domain/bangladesh-context.md)] |
| Each vendor product covers one channel | Owners pay for and reconcile several systems |

For **us as a software business**, the problem is different: building and maintaining a separate product, or a separate codebase per client, for each restaurant type and channel does not scale.

## 2. Vision statement

> **One restaurant platform, every ordering channel, configured, not customized.**
> A multi-tenant, modular platform where QR, kiosk, POS, waiter, online and takeaway ordering all run on one shared business core. Each restaurant switches on exactly the channels, modules, devices and rules it needs, keeps serving when the internet drops, and can trust every taka on its reports.

## 3. Guiding principles

| # | Principle | Consequence |
|---|---|---|
| P1 | **Many interfaces, one engine** **[Confirmed]** | Channels are apps over one Ordering / Pricing / Kitchen / Billing core. No channel-specific business logic. |
| P2 | **Configuration over customization** **[Confirmed]** | Client differences are expressed as entitlements, configuration, templates and roles. Client-specific code is allowed only through an approved extension point. |
| P3 | **Channel ≠ fulfillment** | Where an order comes from is modeled separately from how it is delivered. New business models are new combinations, not new engines. |
| P4 | **Money is sacred** | Integer minor units, server-authoritative pricing, immutable snapshots, append-only financial records, idempotent payments. |
| P5 | **Service must not stop** (D3) **[Confirmed]** | POS, waiter and KDS keep working on the branch LAN when the internet is down, and resync safely. |
| P6 | **Tenant isolation is absolute** | Every row and every request is tenant-scoped, enforced in the application **and** the database. |
| P7 | **Server enforces, client assists** | Permissions and business rules are always enforced by the backend. UIs only guide the user. |
| P8 | **Bangladesh first, global ready** (D1) **[Confirmed]** | BDT, Bangla/English, local payments and VAT from day one, behind generic abstractions (currency, tax engine, payment adapters, i18n). |
| P9 | **Documented, traceable, gated** | Every requirement has an ID and flows through Plan → Document → Approve → Execute → Test → Audit → Correct → Verify → Deploy → Maintain ([delivery-lifecycle](../12-project-management/delivery-lifecycle.md)). |
| P10 | **No overengineering** | Modular monolith first; add complexity only when a measured need appears ([ADR-001](../11-adr/ADR-001-modular-monolith.md)). |

## 4. Target customers

| Segment | First release with meaningful support | Why |
|---|---|---|
| Casual dining (pilot, D4) | R1 | Exercises the hardest shared parts: dining sessions, cross-channel orders, split bills, kitchen stations |
| Fine dining | R1 core + R3 reservations | Courses, seats and split bills are in R1; reservations come in R3 |
| Café / coffee shop | R1 (POS + takeaway) / R3 loyalty | Simple, high volume |
| Fast food / QSR, food court | R2 (kiosk, order-ready display, prepaid) | Kiosk and token flows |
| Cloud kitchen, takeaway restaurant | R2 (online, pickup) / R3 (delivery management, aggregators) | Online-first |
| Chains, franchises, multi-brand | R3–R4 | Central menus, branch overrides, consolidated reporting |
| Hotel restaurants, buffet, food trucks | R4 / on demand | Specialised integrations and pricing |

Details per segment: [business-models](../03-business-domain/business-models.md).

## 5. Value proposition

| Stakeholder | Value |
|---|---|
| Restaurant owner | One system and one report for all channels; cash and discount control; VAT-ready invoices; works through outages; scales from one branch to a chain |
| Branch manager | Live floor and kitchen view; approvals on the device; shift and day close in minutes |
| Waiter / cashier | Fast, touch-first apps; fewer re-entries; QR orders arrive approved or ready to approve |
| Kitchen | Station-routed tickets, clear modifiers and allergens, course timing, no duplicate tickets |
| Guest | Order and pay from the table or online in Bangla or English, without installing an app |
| Our company | One codebase, subscription revenue, packages by configuration, lower support cost |

## 6. Business objectives & success criteria **[Proposed]**

All targets are proposals, to be confirmed with the product owner ([Q-001](../12-project-management/open-questions.md)).

| ID | Objective | Measure | Target |
|---|---|---|---|
| OBJ-1 | Pilot live | Casual-dining pilot runs full service on R1 at ≥1 branch | R1 go-live + 4 weeks of stable operation |
| OBJ-2 | Order accuracy | Orders reaching the kitchen without re-keying | 100% of QR/waiter/POS orders flow digitally to KDS/KOT |
| OBJ-3 | Speed of service | Order submit → ticket visible at station | p95 ≤ 2 s online, ≤ 1 s LAN (NFR-PERF-003) |
| OBJ-4 | Financial integrity | Duplicate or lost financial transactions | Zero (NFR-REL-001, NFR-REL-002) |
| OBJ-5 | Resilience | Service continuity during internet outage | POS/waiter/KDS operate ≥ 8 h offline (NFR-OFF-001) |
| OBJ-6 | Cash control | Shift cash variance visible and explained | 100% of shifts closed with counted cash; variance above threshold approved |
| OBJ-7 | Onboarding efficiency | New single-branch tenant from contract to first order | ≤ 1 working day using a business template (FR-PLT-012) |
| OBJ-8 | Configurability | New client needs met without code changes | ≥ 90% of client requests resolved by configuration |
| OBJ-9 | Adoption | Pilot staff able to take an order after training | ≤ 1 h training per role (NFR-USAB-001) |

## 7. Product boundaries

The platform is **not**:
- an accounting system (it integrates: FR-INT-010)
- an HR/payroll system (it covers staff profiles, attendance and scheduling only)
- a delivery-rider marketplace
- a helpdesk tool

See [scope-and-mvp → out of scope](scope-and-mvp.md#out-of-scope).

## 8. Key product concepts (short)

- **Tenant → Brand → Branch → (Floor/Zone/Table, Station, Device)**: organizational hierarchy ([conceptual-erd](../06-domain-model/conceptual-erd.md)).
- **Entitlement vs enablement vs permission vs business rule**:
  - Entitlement: what the tenant bought.
  - Enablement: what is switched on, and where.
  - Permission: who may do it.
  - Business rule: under which conditions.

  See [multi-tenancy-and-config](../07-architecture/multi-tenancy-and-config.md).
- **Dining session**: one group's visit. It ties together tables, orders from all channels, service requests, checks and payments.
- **Order vs check vs payment**: separate entities with separate lifecycles ([state-machines](../06-domain-model/state-machines.md)).
- **Branch Edge Agent**: a small local service on the branch LAN. It provides offline relay, printing and the sync queue ([ADR-007](../11-adr/ADR-007-offline-edge-agent.md)).
