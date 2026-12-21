# Demo Plan Review — What We Kept, Changed, Added and Dropped

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [vision](../01-overview/vision.md), [bounded-contexts](../06-domain-model/bounded-contexts.md), [requirements catalog](../04-requirements/README.md), [components-reference-analysis](components-reference-analysis.md)

`demo-plan.md` ("Phase 01 — Business Domain Analysis … Version 0.1", at the workspace root) was used **as reference material only**. **[Confirmed]** The user asked us to rebuild the plan from scratch. This document records how each of its sections was treated, so that nothing valuable is lost and every change has a reason.

**General notes:**
- The demo plan's embedded images link to third-party sites (`images.openai.com` thumbnails of vendor and stock images such as "Lune Yazılım" and "LKS Kiosk"). **They are not reused.** They are copyrighted third-party material, and they show other vendors' products, which would conflict with building our own design ([design-system](../09-ui-ux/design-system.md)).
- The demo contained rendered remnants of interactive widgets (the "client configuration simulator", sample KDS, dashboard and bill calculator). Their *concepts* are kept, rewritten as specifications.
- It references "Pasted text.txt" (the engineering guidelines). That content is now governed by [delivery-lifecycle](../12-project-management/delivery-lifecycle.md).

## Section-by-section review

| § | Demo section | Verdict | What we did and why |
|---|---|---|---|
| — | Intro: "Unified, modular, multi-tenant platform" | **Kept** | It is the core product principle ([vision](../01-overview/vision.md)). |
| 1 | Overall product vision ("many interfaces, one business system") | **Kept, sharpened** | The six interfaces are formalised as **channel apps** with no business logic of their own. The shared core is formalised as 17 bounded contexts ([bounded-contexts](../06-domain-model/bounded-contexts.md)). |
| 2 | Types of businesses (14) | **Kept, extended** | Each type now has an operating model, channel/fulfillment profile, payment timing, template and release ([business-models](../03-business-domain/business-models.md)). Casual dining selected as pilot **[Confirmed D4]**. |
| 3 | Channel vs fulfillment distinction | **Kept (key insight)** | Canonical enums defined (Channel, Fulfillment type). Full matrix with payment timing, acceptance policy, kitchen release trigger and offline capability in [channel-fulfillment-matrix](../03-business-domain/channel-fulfillment-matrix.md). Phone ordering became channel `PHONE` via POS (FR-ORD-024). |
| 4.1 | QR table ordering | **Kept, changed** | Added: signed table token plus a **short-lived dining-session token**, so an old QR photo cannot be used to order (FR-QR-005); QR modes menu-only / order / pay (FR-QR-003); presence check left as an open question (FR-QR-015). Payment inside QR moved to R2 (gateway dependency). |
| 4.2 | Kiosk | **Kept, moved to R2** | Not needed for the casual-dining pilot. Offline behaviour defined as an "out of service" screen (FR-KSK-010). |
| 4.3 | Cashier POS | **Kept, changed** | Added: staff PIN switch, offline mode via edge agent, approval flows, business day. "Offline operations" turned into a concrete design ([offline-and-sync](../07-architecture/offline-and-sync.md)). |
| 4.4 | Waiter ordering | **Kept** | Added: QR order approval from the waiter app (FR-WTR-006), offline over LAN (FR-WTR-011), Android PWA delivery (FR-WTR-012). |
| 4.5 | Online ordering | **Kept, moved to R2** | Phone OTP accounts (BD norm), BD gateways and capacity-limited pickup slots added. |
| 4.6 | Takeaway & pickup | **Kept as a fulfillment workflow** | Not a separate app. FR-TKW-* apply to every channel. |
| 5 | Module inventory M01–M85 | **Changed** | Consolidated into 17 bounded contexts. Every M-ID is mapped to a context, FR IDs and a release ([bounded-contexts §4](../06-domain-model/bounded-contexts.md)). Partially out of scope: full expense management (M46), HR/payroll (M69), helpdesk ticketing (M84). |
| 6 | Multi-tenant & multi-branch | **Kept, formalised** | Organisational levels kept. Data isolation is enforced by PostgreSQL RLS in addition to app scoping ([ADR-003](../11-adr/ADR-003-postgresql-multitenancy-rls.md)). The "client configuration simulator" was replaced by the specification in [multi-tenancy-and-config](../07-architecture/multi-tenancy-and-config.md). |
| 6.1 | Hierarchical configuration | **Kept** | Lockable levels and effective-config view added (FR-CFG-001..003, [ADR-013](../11-adr/ADR-013-configuration-entitlements.md)). |
| 6.2 | Entitlement vs config vs permission vs rule vs device config | **Kept (key insight)** | Used as a design rule: entitlements live in PLT, enablement in CFG, permissions in IAM, rule parameters in CFG, device profiles in ORG. |
| 7 | Users & stakeholders (26 roles) | **Kept, changed** | Converted into named **role templates**. Business stakeholders (pilot client, tax advisor, payment providers) and non-human actors (DEVICE, EDGE_AGENT, SYSTEM, INTEGRATION) added ([stakeholders-and-roles](../03-business-domain/stakeholders-and-roles.md)). |
| 8 | Central Order Management | **Kept, refined** | Single intake API plus idempotency (FR-ORD-001/002). |
| 8.1 | Separate state models | **Kept, completed** | Canonical states defined for order, item, ticket, check, payment, refund, session, table, shift, business day, device and service request ([state-machines](../06-domain-model/state-machines.md)). The demo's "Dispatched" kitchen state was folded into fulfillment. |
| 8.2 | "Do not assume 1 order = 1 payment…" | **Kept (key insight)** | Led to **Check/Bill as its own entity** separate from Order, and **DiningSession** as the parent of a visit ([conceptual-erd](../06-domain-model/conceptual-erd.md)). |
| 9 | Cross-channel "Table 05" scenario | **Kept** | Expanded into a full sequence workflow ([12-table-05-cross-channel-scenario](../05-workflows/12-table-05-cross-channel-scenario.md)). |
| 10 | Menu & product concepts | **Kept** | Mapped to FR-CAT-*. Draft → publish catalog versioning added (FR-CAT-012), needed for offline device sync. The illustrative ৳ product card is not reused as a spec. |
| 11 | Kitchen management | **Kept** | Item-level status that rolls up to the order (FR-ORD-023, FR-KIT-009). Idempotent ticket creation (FR-KIT-011). LAN-offline KDS (FR-KIT-015). |
| 12 | Billing & payment | **Kept, changed** | Money is stored in integer minor units, with price/tax snapshots and append-only financial records ([ADR-009](../11-adr/ADR-009-money-snapshots-append-only.md)). **The illustrative bill example (discount → 5% service charge → 5% tax = ৳992.25) assumes a calculation order and rates that must be verified against Bangladesh VAT law** (whether the service charge is VAT-able, and the applicable rate per restaurant category). It is **not** a specification. The calculation order is configurable (FR-PRC-004). See [bangladesh-context](../03-business-domain/bangladesh-context.md) **[Verify]**. |
| 13 | Inventory & recipes | **Kept, moved to R3** | The demo's open question on the consumption event is now a configurable parameter (FR-INV-004). Waste on cancellation after preparation is an explicit requirement (FR-INV-011). |
| 14 | Tables, floor, dining session | **Kept** | Table states are a *display derived* from session state. Multiple sessions at one shared table are supported (FR-DIN-005). |
| 15 | Hardware & integrations | **Kept, changed** | Browsers cannot reach raw ESC/POS printers or cash drawers, so a **Branch Edge Agent** acts as the print spooler and LAN relay ([ADR-007](../11-adr/ADR-007-offline-edge-agent.md)). Vendor-specific hardware choices are open questions. |
| 16 | Reporting & analytics | **Kept** | Metric definitions are a requirement (FR-RPT-014). The demo dashboard figures were illustrative only and are dropped. |
| 17 | Non-functional requirements | **Changed** | Converted into IDs with **measurable proposed targets** ([non-functional](../04-requirements/non-functional.md)). |
| 17.1 | Offline-first considerations | **Kept, designed** | Became decision D3 **[Confirmed]**, implemented via device outbox + edge agent, with guardrails (FR-SYN-*). |
| 18 | Edge cases (26) | **Kept, extended** | Each becomes an `EC-nnn` linked to FR/NFR IDs and, later, test cases ([edge-cases](../10-quality/edge-cases.md)). |
| 19 | Security & approvals | **Kept** | Manager override flow (FR-IAM-006), audited support access (FR-PLT-011, FR-AUD-006), threat model ([security-architecture](../07-architecture/security-architecture.md)). |
| 20 | Commercial packages (Starter/Professional/Enterprise) | **Kept as illustrative** | Packages are *data* (plans and entitlements, FR-PLT-003). Final pricing is a business decision, outside engineering scope. |
| 21 | Roadmap (11 phases) | **Changed** | Replaced by the 10-stage lifecycle ([delivery-lifecycle](../12-project-management/delivery-lifecycle.md)) and releases R1–R4 ([roadmap-and-releases](../12-project-management/roadmap-and-releases.md)). |
| 21.1 | Proposed MVP | **Changed** | The MVP is now driven by the pilot (D4): casual-dining R1. Kiosk and online move to R2 ([scope-and-mvp](../01-overview/scope-and-mvp.md)). |
| 22 | Documentation structure (27 folders) | **Changed** | Consolidated into 12 folders plus templates ([README](../README.md)). Requirement ID scheme kept and extended (BR, EC, Q, R, CR, TC). |
| 23 | Decisions to make | **Partially resolved** | Market (D1), backend stack (D2), internet dependency (D3) and first client type (D4) are now confirmed. The remainder are open questions with IDs ([open-questions](../12-project-management/open-questions.md)). |
| 24 | How to proceed / discovery status | **Replaced** | Discovery status is now tracked by the [approval-log](../12-project-management/approval-log.md) and [traceability-matrix](../12-project-management/traceability-matrix.md). |

## What the demo plan was missing (now added)

| Gap | Where it is addressed now |
|---|---|
| Unique IDs on requirements and acceptance criteria | [Requirements catalog](../04-requirements/README.md), FR files |
| Business rules as first-class items | `BR-*` in FR files, indexed in [business-rules](../04-requirements/business-rules.md) |
| Data model (entities, relationships, ownership) | [conceptual-erd](../06-domain-model/conceptual-erd.md), [bounded-contexts](../06-domain-model/bounded-contexts.md) |
| Complete state machines with allowed transitions | [state-machines](../06-domain-model/state-machines.md) |
| Architecture, data flow, tenancy, realtime design | [07-architecture](../07-architecture/architecture-overview.md), ADR-001..015 |
| Measurable NFR targets | [non-functional](../04-requirements/non-functional.md) |
| A real offline design (local outbox, LAN relay, conflict handling) | [offline-and-sync](../07-architecture/offline-and-sync.md), [ADR-007](../11-adr/ADR-007-offline-edge-agent.md) |
| Duplicate-safety (idempotency) as an architectural rule | [ADR-008](../11-adr/ADR-008-uuidv7-idempotency.md) |
| Bangladesh compliance (VAT rates per category, Mushak 6.3, EFD/SDC, BIN, retention) and payment ecosystem | [bangladesh-context](../03-business-domain/bangladesh-context.md) |
| UI standard grounded in the team's existing kit | [components-reference-analysis](components-reference-analysis.md), [design-system](../09-ui-ux/design-system.md) |
| Gated delivery lifecycle, approval log, change control, DoR/DoD | [12-project-management](../12-project-management/delivery-lifecycle.md) |
| Risk register and traceability matrix | [risk-register](../12-project-management/risk-register.md), [traceability-matrix](../12-project-management/traceability-matrix.md) |
| Measurable business success criteria | [operational-workflows §5](../03-business-domain/operational-workflows.md) |
