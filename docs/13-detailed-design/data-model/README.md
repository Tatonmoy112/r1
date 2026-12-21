# Physical Data Model (D-02)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · Related: [design-conventions](../design-conventions.md), [conceptual-erd](../../06-domain-model/conceptual-erd.md), [state-machines](../../06-domain-model/state-machines.md), [ADR-003](../../11-adr/ADR-003-postgresql-multitenancy-rls.md), [ADR-009](../../11-adr/ADR-009-money-snapshots-append-only.md)

PostgreSQL 18, one schema per bounded context ([design-conventions §1](../design-conventions.md)). The DDL in [sql/](sql/) is the source of truth. It loads in file order and is validated on every QA run, together with [tests/](tests/). The [data dictionary](data-dictionary.md) is generated from it.

## Context documents
Each context has one document. It contains:
- the ERD (mermaid);
- design notes and the mapping from the conceptual model;
- **service-enforced invariants**: rules the database cannot enforce;
- that context's index plan, retention and partitioning rows.

| Schema | Context(s) | Tables | DDL | Document |
|---|---|---|---|---|
| `core` | shared | 4 | [000_foundation.sql](sql/000_foundation.sql) | this page §Foundation |
| `plt` | PLT Platform & subscription | 13 | [010_plt.sql](sql/010_plt.sql) | [plt.md](plt.md) |
| `org` | ORG Organization | 19 | [020_org.sql](sql/020_org.sql) | [org.md](org.md) |
| `iam` | IAM + EMP Identity, access, staff | 17 | [030_iam.sql](sql/030_iam.sql) | [iam.md](iam.md) |
| `cfg` | CFG Configuration & enablement | 9 | [040_cfg.sql](sql/040_cfg.sql) | [cfg.md](cfg.md) |
| `aud` | AUD Audit | 4 | [050_aud.sql](sql/050_aud.sql) | [aud.md](aud.md) |
| `intg` | INT Integrations | 3 | [060_intg.sql](sql/060_intg.sql) | [intg.md](intg.md) |
| `syn` | SYN Offline & sync | 10 | [070_syn.sql](sql/070_syn.sql) | [syn.md](syn.md) |
| `ntf` | NTF Notifications | 3 | [080_ntf.sql](sql/080_ntf.sql) | [ntf.md](ntf.md) |
| `cat` | CAT Catalog | 19 | [100_cat.sql](sql/100_cat.sql) | [cat.md](cat.md) |
| `prc` | PRC Pricing & tax | 11 | [110_prc.sql](sql/110_prc.sql) | [prc.md](prc.md) |
| `ord` | ORD + DIN Orders & dining | 11 | [120_ord.sql](sql/120_ord.sql) | [ord.md](ord.md) |
| `kit` | KIT + TKW Kitchen, printing, pickup | 5 | [130_kit.sql](sql/130_kit.sql) | [kit.md](kit.md) |
| `csh` | CSH Registers, business day, shifts, cash | 9 | [200_csh.sql](sql/200_csh.sql) | [csh.md](csh.md) |
| `bil` | BIL Checks, invoices, credit notes | 12 | [210_bil.sql](sql/210_bil.sql) | [bil.md](bil.md) |
| `pay` | PAY Payments & refunds | 9 | [220_pay.sql](sql/220_pay.sql) | [pay.md](pay.md) |
| `cus` | CUS Customers & consent | 3 | [230_cus.sql](sql/230_cus.sql) | [cus.md](cus.md) |
| `rpt` | RPT Reporting projections | 14 | [250_rpt.sql](sql/250_rpt.sql) | [rpt.md](rpt.md) |
| — | Platform seed (features, permissions, role templates, settings, notification types, CASUAL_DINING template) | — | [900_seed.sql](sql/900_seed.sql) | [seed.md](seed.md) |
| — | Privilege hardening, loaded last | — | [990_hardening.sql](sql/990_hardening.sql) | [rls-policies](rls-policies.md) |

Cross-cutting summaries:
- [data-dictionary](data-dictionary.md): every table and column (generated).
- [rls-policies](rls-policies.md): tenant isolation, the platform-global allowlist, privileged functions, grants (generated).
- [index-plan](index-plan.md): every index and FK coverage (generated).
- [retention-and-partitioning](retention-and-partitioning.md): retention classes, purge mechanism, partitioning.

## Coverage of the conceptual model
Every one of the 91 entities in [conceptual-erd](../../06-domain-model/conceptual-erd.md) appears in the §3 mapping table of a context document, with these exceptions:

| Entity | Why no table |
|---|---|
| `RIDER` | Delivery riders are R3 (delivery module); `ord.order.fulfillment_type` already allows `DELIVERY` for the R2 aggregator path. |

Entities intentionally folded into other tables (e.g. the order-number range into `syn.number_lease`, theme into `org.brand.theme`) are listed in the mapping table of the owning context.

## Tests
`npm run qa:sql` in `tools/doc-qa` loads every file into PGlite (PostgreSQL in WASM) and runs:

| Test | Checks |
|---|---|
| [00_structure.sql](tests/00_structure.sql) | Comments, platform-global markers, RLS on every tenant table, uuid ids without defaults, no DELETE for the app, append-only grants, bigint money, tenant-composite FKs, no TRUNCATE/TRIGGER/REFERENCES for app roles, TRUNCATE guard on append-only tables |
| [10_rls_isolation.sql](tests/10_rls_isolation.sql) | Standard policy expression everywhere; fail-closed without tenant; cross-tenant read/write/move blocked; no DELETE; outbox append-only; idempotency key unique; TRUNCATE blocked |
| [20_ordering_kitchen.sql](tests/20_ordering_kitchen.sql) | Order/item snapshots frozen after fire, idempotent kitchen tickets, catalog version transitions, RLS as the app role |
| [30_cash_billing_payments.sql](tests/30_cash_billing_payments.sql) | One open business day per branch and shift per register, variance approval, invoice series and numbering, payment/refund state transitions, MFS transaction dedupe, append-only money tables |
| [40_seed_and_config.sql](tests/40_seed_and_config.sql) | Seed consistency (permissions, role templates, setting defaults, templates, notification types), audit partitions and their guards, registry read-only for the app |

Test files run in a rolled-back transaction each. An expected failure only counts if it is a rule violation (integrity, privilege or trigger), never a typo.

## Foundation (`core`)
| Object | Purpose |
|---|---|
| Roles `app_runtime`, `app_platform` (BYPASSRLS), `app_readonly`, `app_migrator` | Least privilege; RLS applies to runtime, readonly and the migration owner `app_migrator` (no BYPASSRLS; FORCE RLS on tenant tables, so backfills set the tenant context; CR-007) |
| `core.current_tenant()` / `core.current_branch()` | Tenant/branch context from `SET LOCAL app.tenant_id` / `app.branch_id`; fail-closed |
| Domains `i18n_text`, `money_minor`, `currency_code`, `percent`, `channel`, `fulfillment_type` | Shared value types |
| `core.touch_updated_at()`, `core.forbid_update_delete()`, `core.forbid_truncate()` | Triggers for `updated_at` and append-only tables (UPDATE/DELETE/TRUNCATE blocked; audited purge path only) |
| `core.outbox_event`, `core.outbox_dead_letter` | Transactional outbox and dead letters (ADR-010, CAND-10) |
| `core.idempotency_record` | Idempotency-Key store: ≥ 72 h for online keys, ≥ max offline + 7 days for sync command keys (ADR-008, BR-ORD-005, NFR-REL-002 v1.3) |
| `core.consumer_inbox` | Processed-event ids per consumer, so at-least-once delivery has exactly-once effects (ADR-010, ADR-011); 30 days |
