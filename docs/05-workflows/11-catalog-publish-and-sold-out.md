# 11 — Catalog Publish & Sold-Out (86)

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [FR-CAT](../04-requirements/functional/FR-CAT.md), [FR-PRC](../04-requirements/functional/FR-PRC.md), [realtime](../07-architecture/realtime.md), [offline-and-sync](../07-architecture/offline-and-sync.md)

## Purpose
Change the menu safely and push it to every channel and device consistently. Mark items unavailable in real time ("86") during service.

## Actors
ORG_ADMIN / BRANCH_MANAGER (catalog) · CASHIER / KITCHEN_STAFF (sold-out) · all channel apps · SYSTEM.

## Main flow A — draft → publish → device sync

```mermaid
sequenceDiagram
  autonumber
  actor A as Org admin
  participant API
  participant CAT as Catalog
  participant OB as Outbox/Worker
  participant RT as Realtime
  participant EDGE as Edge Agent
  participant DEV as POS/Waiter/KDS/Kiosk
  participant WEB as QR/Online (CDN cache)

  A->>API: edit products/prices in DRAFT
  A->>API: Preview (effective menu for branch X, channel QR)
  A->>API: Publish(draft -> version 8, effective now)
  CAT->>CAT: validate (modifier rules, prices, tax, routing)
  CAT->>OB: catalog.version.published (v8)
  OB->>RT: notify branches
  RT-->>EDGE: v8 available
  EDGE->>API: fetch delta v7 to v8
  EDGE-->>DEV: delta over LAN
  DEV->>DEV: apply atomically, ack version
  OB->>WEB: purge menu cache
```

### Steps
1. Edits happen in a **draft**. Published versions are immutable (FR-CAT-012).
2. **Preview:** the effective menu for a chosen branch, channel and fulfillment, after availability and price-list resolution (FR-CAT-009, FR-PRC-001).
3. **Publish validation:**
   - Required modifier groups are satisfiable.
   - Every sellable product has a price and a tax category.
   - Every product routes to a station that exists in each branch where it is available (FR-KIT-001).
4. Publish creates version N, either effective immediately or scheduled.
5. Devices receive a **delta** and apply it **atomically**. A device never runs a half-applied catalog. Devices report their current version on heartbeat, and the sync dashboard shows stragglers (FR-SYN-010, 011).
6. Customer web channels (QR, online) invalidate cached menus.
7. Orders record the `catalog_version` they were priced against, and their lines are snapshots (FR-PRC-013).

## Main flow B — sold-out toggle during service

```mermaid
sequenceDiagram
  autonumber
  actor K as Kitchen (KDS) / Cashier
  participant API
  participant CAT as Catalog
  participant RT as Realtime
  participant CH as All channel apps (branch)
  K->>API: SetSoldOut(product "Beef Burger", branch 1, until=end of day)
  CAT->>CAT: availability state updated (not a new version)
  CAT->>RT: catalog.availability.changed
  RT-->>CH: grey out "Beef Burger"
```

1. Sold-out can be toggled from the KDS, POS or admin (FR-CAT-010, FR-POS-011). Scope: branch, all channels or specific channels. The `until` can be manual, end of business day (auto-reset at day close) or a time.
2. Propagation is realtime to every connected device and customer page in the branch (target: NFR-PERF-003 class latency). Offline, it goes over the LAN through the edge agent.
3. Restoring availability works the same way.

## Alternative flows / revalidation

| ID | Condition | Behavior |
|---|---|---|
| A1 | Item becomes sold out while in a customer's cart (QR, kiosk, online) | UI greys it out on the realtime event. If submitted anyway, the server rejects the affected lines with `ITEM_UNAVAILABLE` and the customer edits the cart (FR-ORD-003) |
| A2 | Price changed between cart and submit | Server reprices. If the total differs, the customer or staff must confirm the new total before the order is accepted (FR-PRC-014) |
| A3 | Two customers order the last unit of a limited item (R3 stock-linked availability) | Availability reservation at submit is atomic; the second gets `ITEM_UNAVAILABLE` (FR-CAT-017) |
| A4 | Device offline when a new version is published | Continues on the old version; offline orders carry the old version; the new version applies after sync ([workflow 09](09-offline-and-resync.md)) |
| A5 | Bad publish (wrong price) | Publish a corrective version. Rollback = re-publish the previous version's content as a new version. History is never edited. |
| A6 | Item 86'd while an order already contains it (accepted, not fired) | Staff are warned on the order; the existing order is not changed automatically |

## Failure points & recovery

| Point | Failure | Recovery |
|---|---|---|
| Distribution | Some devices fail to fetch the delta | Retries with backoff; full snapshot fallback; dashboard alert if a device is more than one version behind for over N minutes |
| Consistency | Device applies the delta partially | Apply is atomic (transaction in the local store); on error the device stays on its previous version |
| Concurrency | Two admins edit the same draft | Draft versioning → second save gets a conflict |

## Requirements covered
FR-CAT-009, FR-CAT-010, FR-CAT-012, FR-CAT-017, FR-POS-011, FR-ORD-003, FR-PRC-001, FR-PRC-013, FR-PRC-014, FR-KIT-001, FR-SYN-010, FR-SYN-011, NFR-PERF-003.

## Open points
- [Open Q-269] Should managers be able to schedule a menu publish, e.g. a new menu from next Monday (proposed R1: yes, effective-from time)?
