# ORG — Organization (schema `org`)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · DDL: [sql/020_org.sql](sql/020_org.sql) · Related: [FR-ORG](../../04-requirements/functional/FR-ORG.md), [FR-PLT-016](../../04-requirements/functional/FR-PLT.md), [FR-QR-001](../../04-requirements/functional/FR-QR.md), [business-rules](../../04-requirements/business-rules.md) (BR-ORG), [conceptual-erd §4.1](../../06-domain-model/conceptual-erd.md), [ADR-007](../../11-adr/ADR-007-offline-edge-agent.md), [ADR-012](../../11-adr/ADR-012-authentication-devices-pin.md), [design-conventions](../design-conventions.md)

`org` describes the physical business:
- legal entity, brand and branch;
- opening hours and temporary closures;
- floor plan: floors, zones, tables;
- kitchen stations and printers;
- registered devices, their credentials, and the branch edge agent.

It is an **anchor** context: other contexts may FK to its tables, using composite tenant FKs.

## 1. ERD

```mermaid
erDiagram
  LEGAL_ENTITY ||--o{ BRANCH : "invoices for"
  BRAND ||--o{ BRANCH_BRAND : ""
  BRANCH ||--o{ BRANCH_BRAND : serves
  BRANCH ||--o{ BRANCH_OPERATING_HOURS : opens
  BRANCH ||--o{ BRANCH_HOLIDAY : closes
  BRANCH ||--o{ CHANNEL_CLOSURE : pauses
  BRANCH ||--o{ FLOOR : has
  FLOOR ||--o{ ZONE : has
  FLOOR ||--o{ DINING_TABLE : places
  ZONE |o--o{ DINING_TABLE : groups
  STATION_TYPE ||--o{ STATION : "typed as"
  BRANCH ||--o{ STATION : has
  BRANCH ||--o{ PRINTER : has
  PRINTER |o--o{ STATION : "KOT / backup"
  STATION |o--o{ STATION : fallback
  BRANCH ||--o{ DEVICE : registers
  STATION ||--o{ STATION_DEVICE : "shown on"
  DEVICE ||--o{ STATION_DEVICE : displays
  PRINTER |o--o{ DEVICE : "receipt printer"
  DEVICE |o--o{ PRINTER : "hosts (USB)"
  DEVICE ||--o| DEVICE_STATUS : heartbeat
  DEVICE ||--o{ DEVICE_PAIRING_CODE : "paired by"
  DEVICE ||--o{ DEVICE_CREDENTIAL : "authenticates with"
  DEVICE ||--o| EDGE_AGENT : "is (EDGE_AGENT mode)"
```

## 2. Tables

All 19 tables are tenant-scoped, with RLS ENABLE + FORCE and policy `tenant_isolation`. None is platform-global.

| Table | Key columns | Purpose |
|---|---|---|
| `org.legal_entity` | `vat_bin`, `vat_registration_kind` | Registered VAT payer; central BIN ([Verify] G-TAX) |
| `org.brand` | `code`, `name` (i18n), `logo_url`, `theme` | Customer-facing brand |
| `org.branch` | `code`, `time_zone` (`Asia/Dhaka`), `currency` (`BDT`), `status`, **`operating_mode`**, `vat_bin`, `went_live_at` | Location, lifecycle and TRAINING/LIVE mode |
| `org.branch_brand` | `is_primary` | Brands served by a branch (one primary; several from R3) |
| `org.branch_operating_hours` | `day_of_week` (ISO), `opens_at`, `closes_at` | Weekly ranges; overnight allowed |
| `org.branch_holiday` | `holiday_on`, `is_closed` | Holiday closures and special hours |
| `org.channel_closure` | `channel` (NULL = whole branch), `reopens_at`, `ended_at` | Temporary pause with reason |
| `org.floor` | `canvas_width/height`, `background_image_url` | Floor-plan canvas |
| `org.zone` | `floor_id`, `default_waiter_user_id` | Section of a floor |
| `org.dining_table` | `label`, `capacity`, geometry, flags, **`qr_token_version`** | Physical table |
| `org.station_type` | `code`, `is_expo` | Tenant list of station types used by product routing |
| `org.station` | `station_type_id`, `kot_printer_id`, `backup_printer_id`, `fallback_station_id` | Preparation station of a branch |
| `org.station_device` | (`station_id`, `device_id`) | KDS/EXPO devices showing a station |
| `org.printer` | `connection_type`, `network_host/port`, `host_device_id`, `paper_width_mm`, `bangla_render_mode` (`RASTER`), `role_kinds[]` | Printer registry |
| `org.device` | `role_mode`, `status`, `receipt_printer_id`, `wiped_at` | Device slot: one branch, one role mode |
| `org.device_status` | `last_heartbeat_at`, `connectivity_mode`, `outbox_size`, `lna_permission_state` | Latest heartbeat (one row per device) |
| `org.device_pairing_code` | `code_hash`, `expires_at` (≤ 15 min), `used_at` | One-time pairing code |
| `org.device_credential` | `token_hash`, `public_key`, `rotate_after` (≤ 30 days), `revoked_at` | Device bearer credential and signing key |
| `org.edge_agent` | `hostname_label`, `lan_ip`, `dns_status`, certificate metadata | Edge-agent identity (one active per branch) |

## 3. Mapping from the conceptual model

| Conceptual (§4.1) | Physical | Note |
|---|---|---|
| BRANCH (`operating_hours` json) | `org.branch` + `org.branch_operating_hours` + `org.branch_holiday` | Hours become rows: several ranges per day, holidays (FR-ORG-002) |
| BRAND }o--o{ BRANCH | `org.branch_brand` | One primary row in R1 |
| FLOOR → ZONE → TABLE | `org.floor`, `org.zone`, `org.dining_table` | A table belongs to a floor. Its zone is **optional**, because small restaurants have no zones, but when set it must be on the same floor (composite FK). |
| TABLE (`number`) | `org.dining_table.label` | FR-ORG-005 wording; unique per branch among non-archived tables |
| STATION (`kind`) | `org.station.station_type_id` → `org.station_type` | Types are a tenant list (FR-ORG-006) |
| STATION }o--o{ PRINTER | `org.station.kot_printer_id`, `backup_printer_id` | At most 2 printers per station; printers may be shared |
| DEVICE (`last_heartbeat`) | `org.device` + `org.device_status` | Heartbeat moved to a separate hot row, so device edits do not race it |
| DEVICE }o--o\| STATION | `org.station_device` | Many-to-many: one KDS can show several stations |
| PRINTER (`connection`, `role`) | `org.printer.connection_type`, `role_kinds[]` | |
| EDGE_AGENT | `org.edge_agent` (1:1 with an EDGE_AGENT device) | Identity only; sync state is in `syn` |
| DEVICE_CREDENTIAL (§4.2) | `org.device_credential` | Owned by ORG, next to the device it authenticates |
| (not modelled) | `org.legal_entity`, `org.channel_closure`, `org.device_pairing_code` | From FR-ORG-002/003/007 and FR-BIL-005 |

## 4. Design notes

- **Branch-consistent FKs.** Branch-scoped tables (floor, zone, table, printer, station, device) have `unique (tenant_id, branch_id, id)`. Their children reference them with `(tenant_id, branch_id, x_id)`. A station therefore cannot print on another branch's printer, and a KDS cannot be bound to another branch's station.
- **Training / go-live (FR-PLT-016). Decision: the state lives on `org.branch.operating_mode`, not in `plt` or `cfg`.**
  - It is a branch lifecycle attribute that every operational context reads together with the branch. Ordering, kitchen, billing, payments and cash stamp `training = true` on their records while the branch is in TRAINING.
  - Keeping it beside `status` avoids two sources of truth for "is this branch live".
  - The go-live command belongs to ORG. Its permissions keep the baseline names `config.branch.go_live` and `config.training_mode.manage`. It calls CFG's dependency validation (FR-CFG-006) to evaluate the checklist and switches the mode only when every item passes.
  - Checklist evidence that ORG owns is stored here:
    - `org.printer.last_test_print_at/_ok` (item 5);
    - `org.device.status`, `org.edge_agent.dns_status` and certificate, `org.device_status.lna_permission_state` (item 4);
    - `org.branch.site_survey_completed_at` (item 9).

    Other items are read from their owners: catalog published, tax profile, invoice series, opening float, test order.
  - CHECK `chk_branch_setup_is_training`: a SETUP branch is always in TRAINING.
- **QR table token (FR-QR-001).**
  - The token is **not stored**. It is a signed value over (tenant, branch, table, `qr_token_version`); the HMAC key is in the secrets store.
  - "Regenerate" increments `qr_token_version`, so older printed codes resolve to "no longer valid".
  - Because the token carries the tenant id, the resolver can set the tenant context after it verifies the signature.
  - Guest dining sessions and guest tokens belong to `ord` (G2).
- **Device authentication before a tenant context exists.** `org.resolve_device_credential(token_hash)` and `org.resolve_pairing_code(code_hash)` are `SECURITY DEFINER` functions owned by `app_platform`. They return ids, role mode and status only, and the API then sets the tenant context.
  - A device revoked but not yet wiped still resolves. Its requests get `DEVICE_REVOKED`, except the final outbox upload and the wipe acknowledgement (BR-ORG-011).
  - After `wiped_at` is set, the credential never resolves again.
- **Secrets.** Only SHA-256 hashes of pairing codes and device tokens are stored. Edge-agent private keys are never stored. `app_readonly` cannot read `device_pairing_code` or `device_credential`.
- **Heartbeat load.** Devices send a heartbeat every 30 s. The API writes `org.device_status` at most once a minute or on change; the table uses `fillfactor = 70` so these are HOT updates. ONLINE, STALE and OFFLINE are computed, never stored.
- **Edge agent.** `hostname_label` is a random, globally unique DNS label; it is never derived from tenant or branch names, so it leaks neither. Only one active agent per branch is allowed in R1 (`uq_edge_agent_branch_active`).
- **Deletes.** `app_runtime` has no DELETE on any table. Floors, tables, stations and printers are archived (BR-ORG-005); devices end in REVOKED.

- **Removing links (integration fix).** `org.branch_brand`, `org.station_device`, `org.branch_holiday` and `org.branch_operating_hours` carry `removed_at`. `app_runtime` has no DELETE, so a link is ended by setting `removed_at`; re-adding it clears the column (upsert on the primary key). See design-conventions §1.4.

## 5. Service-enforced invariants

| # | Invariant | Rule |
|---|---|---|
| SI-ORG-01 | A tenant has ≥ 1 active brand; a brand with active branches cannot be archived | BR-ORG-001 |
| SI-ORG-02 | Every branch has exactly one primary `branch_brand`. The index allows at most one; the service ensures there is one. | FR-ORG-002 |
| SI-ORG-03 | Branch status transitions are SETUP → LIVE → TEMPORARILY_CLOSED ⇄ LIVE → INACTIVE. A SETUP branch is hidden from customer channels. | BR-ORG-002 |
| SI-ORG-04 | Go-live: TRAINING → LIVE only when the CFG dependency validation and the FR-PLT-016 checklist pass | BR-PLT-014 |
| SI-ORG-05 | LIVE → TRAINING needs OWNER approval and no OPEN shift (cross-context: `csh`) | FR-PLT-016 AC-5 |
| SI-ORG-06 | `time_zone` is a valid IANA zone; operating-hour ranges of one day do not overlap | BR-ORG-003 |
| SI-ORG-07 | An effective BIN (`branch.vat_bin` or `legal_entity.vat_bin`) exists before VAT invoices are issued; format [Verify] G-TAX | FR-ORG-002 AC-3 |
| SI-ORG-08 | An active closure rejects new orders on its channel (`CHANNEL_PAUSED`). A job ends closures at `reopens_at`. | BR-ORG-004 |
| SI-ORG-09 | Table deactivation is rejected while a dining session is OPEN (`TABLE_IN_USE`; cross-context: `ord`) | FR-ORG-005 AC-2 |
| SI-ORG-10 | `qr_token_version` only increases. Token verification requires the current version. | FR-QR-001 |
| SI-ORG-11 | Every active station type used by published products maps to one active station per branch. The DB allows at most one active station per type (`uq_station_type_per_branch`). | BR-ORG-007 |
| SI-ORG-12 | Every active station has a KDS device or a KOT printer | BR-ORG-012 |
| SI-ORG-13 | `station_device` binds only KDS or EXPO devices; an EXPO station type is displayed by EXPO devices | FR-ORG-006 |
| SI-ORG-14 | A station KOT or backup printer has role `KOT`, and a device receipt printer has role `RECEIPT` | BR-ORG-012 |
| SI-ORG-15 | Changing a device's branch or role mode revokes its credential and needs re-pairing | BR-ORG-009 |
| SI-ORG-16 | Device-slot creation checks `limit.devices.<role_mode>` under the usage-counter lock | FR-PLT-006 |
| SI-ORG-17 | Pairing: one live code per device (older codes invalidated). `used_at` is set in the same transaction that issues the credential and moves the device to ACTIVE. Per-IP rate limit after 5 failures. | BR-ORG-008 |
| SI-ORG-18 | A revoked credential is never un-revoked. Rotation inserts the new credential and revokes the old one (ROTATED) in one transaction, within 30 days. | BR-ORG-011, FR-IAM-008 |
| SI-ORG-19 | Revoking a device revokes all its credentials (DEVICE_REVOKED) and its user sessions. The device wipes only after its outbox upload is acknowledged. | BR-ORG-011 |
| SI-ORG-20 | `edge_agent.device_id` points to a device with role mode `EDGE_AGENT` | FR-ORG-007 |
| SI-ORG-21 | Every active printer has a successful test print before go-live (checklist item 5) | FR-PLT-016 |

## 6. Indexes, retention and partitioning

| Table | Indexes beyond PK/unique | Retention | Partitioning |
|---|---|---|---|
| `branch_operating_hours` | `ix_branch_operating_hours_branch` | Life of branch | none |
| `channel_closure` | `ix_channel_closure_open` (partial) | 2 years | none |
| `dining_table` | `uq_dining_table_label` (partial, case-insensitive), `ix_dining_table_floor` (partial) | Life of branch (archived, never deleted) | none |
| `station` | `uq_station_type_per_branch` (partial) | Life of branch | none |
| `station_device` | `ix_station_device_device` | Life of binding | none |
| `device_status` | PK only; `fillfactor = 70` | Latest row only | none |
| `device_pairing_code` | `uq_device_pairing_code_live` (partial, global on `code_hash`) | Purge 7 days after expiry (`app_platform`) | none |
| `device_credential` | `uq_device_credential_token`, `uq_device_credential_live` (partial) | 1 year after revocation | none |
| `edge_agent` | `uq_edge_agent_hostname`, `uq_edge_agent_branch_active` (partial) | Life of branch | none |
