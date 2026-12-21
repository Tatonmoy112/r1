# 10 — Tenant Onboarding & Configuration

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [FR-PLT](../04-requirements/functional/FR-PLT.md), [FR-ORG](../04-requirements/functional/FR-ORG.md), [FR-CFG](../04-requirements/functional/FR-CFG.md), [multi-tenancy-and-config](../07-architecture/multi-tenancy-and-config.md), [ADR-013](../11-adr/ADR-013-configuration-entitlements.md)

## Purpose
Take a new client from contract to live trading using **configuration only**, with no client-specific code. This is the core of the "one product, many clients" model.

## Actors
PLATFORM_SUPER_ADMIN / PLATFORM_SUPPORT · OWNER · ORG_ADMIN · BRANCH_MANAGER · devices.

## Preconditions
A commercial agreement is signed and the plan is chosen (outside the system). The platform user has `platform.tenant.manage`.

## Main flow

```mermaid
sequenceDiagram
  autonumber
  actor PA as Platform admin
  actor OW as Owner / Org admin
  actor BM as Branch manager
  participant API
  participant PLT as Platform
  participant CFG as Configuration
  participant ORG as Organization
  participant CAT as Catalog
  participant DEV as New device

  PA->>API: CreateTenant(legal name, BD, BDT, Asia/Dhaka, owner)
  PLT-->>OW: invitation (email/SMS)
  PA->>API: AssignSubscription(plan Professional, trial 30d)
  PLT->>CFG: entitlements resolved
  OW->>API: onboarding wizard: template "Casual dining"
  CFG->>CFG: apply template defaults at tenant level
  OW->>API: brand, branch (BIN, hours), floors, tables, stations, printers
  OW->>API: roles from templates, invite staff (PINs)
  OW->>API: catalog import/build, tax categories, price lists
  OW->>CAT: Publish catalog v1
  BM->>API: RegisterDevice(POS-1) -> pairing code
  DEV->>API: PairDevice(code)
  API-->>DEV: credential + config profile + catalog v1
  BM->>API: generate and print table QR codes
  OW->>API: run go-live checklist
  API-->>OW: checklist green -> branch LIVE
```

### Steps
1. **Create the tenant:** legal name, country (BD), currency (BDT), timezone (Asia/Dhaka), default language and owner contact (FR-PLT-001). The owner gets an invitation.
2. **Subscription:** plan, term, trial period. Entitlements are resolved: modules, channels and limits (FR-PLT-003…005).
3. **Template:** the onboarding wizard applies a business template such as Casual dining (FR-PLT-012, FR-CFG-010). The template pre-sets:
   - Channels: QR order-enabled with staff approval, waiter, POS, KDS, takeaway.
   - Service charge rule and course defaults.
   - Role templates.
   - Receipt templates.
4. **Organization:** brand (logo, colors, FR-ORG-001, FR-CFG-011), branch (address, VAT BIN, hours, holidays, FR-ORG-002), floors, zones and tables (FR-ORG-004, 005), stations (FR-ORG-006), printers (FR-ORG-010).
5. **People:** roles from templates, adjusted as needed (FR-IAM-003, 004); staff invited; PINs set (FR-IAM-002, 013).
6. **Configuration:** per-branch channel enablement and business-rule parameters, all within entitlements (FR-CFG-004, 005, 008). Dependency validation prevents invalid combinations, for example QR ordering without tables (FR-CFG-006).
7. **Catalog & pricing:** build or import the menu (FR-CAT-014 in R2; manual entry in R1). Set up tax categories and rates [Verify], service charge and price lists. **Publish** catalog v1 (FR-CAT-012).
8. **Devices:** register each device to get a one-time pairing code, then pair on the device. The device receives its credential, config profile and catalog (FR-ORG-007, 008). Install and pair the edge agent (FR-SYN-012).
9. **QR codes:** generate per table and print (FR-QR-001).
10. **Training mode and go-live checklist** (FR-PLT-016, **[Confirmed Q-268]**). New branches start in **TRAINING**: staff practise on the real devices and menu; training orders are marked on every screen and printout and never reach reports, VAT returns or the legal invoice series. Before the branch can be set LIVE (or the checklist is overridden by platform support with a reason), it must have:
    - at least one ACTIVE POS
    - an edge agent paired and printing a test KOT/receipt
    - a published catalog
    - tax configuration confirmed
    - invoice numbering initialized
    - every station linked to a KDS or printer
    - registers configured
    - every printer test-printed in Bangla and English (raster through the edge agent)
    - users created with PINs, and role limits reviewed (pilot defaults, Q-227)
    - opening float counted on every register
    - test order end-to-end passed in TRAINING (QR → KDS → bill → payment)
    - for pilot branches: site survey recorded (G-SITE: LAN, UPS ≥ 60 min, supported devices and printers, router allows the edge agent's DNS name, Q-003/Q-180/Q-312/Q-353)

## Alternative flows

| ID | Condition | Behavior |
|---|---|---|
| A1 | Requested module not in plan | Configuration screen shows it as locked with an upgrade path; enabling it is impossible (FR-PLT-006) |
| A2 | Branch limit reached | Creating a branch is blocked with the limit message |
| A3 | Platform support configures on behalf of the client | Requires a tenant-approved, time-boxed support access grant; all actions audited and visible to the tenant (FR-PLT-011, FR-AUD-006) |
| A4 | Trial ends without conversion | Grace period, then restricted mode; data retained (FR-PLT-007) |
| A5 | Later, disable a channel with live orders | Drain mode: no new orders, existing ones finish (FR-CFG-014) |

## Failure points & recovery

| Point | Failure | Recovery |
|---|---|---|
| Pairing | Code intercepted or reused | Single-use, short TTL, bound to branch and role mode; can be revoked (FR-ORG-007) |
| Config | Locked setting overridden at a lower level | Rejected by resolution rules (FR-CFG-002) |
| Data | Wrong tax setup discovered after go-live | Tax rule changes are effective-dated; past invoices are immutable; corrections via credit notes if needed |

## Postconditions
The tenant is ACTIVE with a subscription, the branch is LIVE, devices are ACTIVE, catalog v1 is published, and every configuration change is versioned and audited.

## Requirements covered
FR-PLT-001…FR-PLT-007, FR-PLT-011, FR-PLT-012, FR-PLT-016, FR-ORG-001…FR-ORG-010, FR-IAM-002…FR-IAM-004, FR-IAM-013, FR-CFG-001…FR-CFG-011, FR-CFG-014, FR-CAT-012, FR-CAT-014, FR-QR-001, FR-SYN-012, FR-AUD-006.

## Open points
- [Confirmed Q-268] Training/sandbox mode is required for R1 go-live, per branch (FR-PLT-016).
