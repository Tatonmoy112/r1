# CUS — Customers (schema `cus`, R1 scope)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · DDL: [sql/230_cus.sql](sql/230_cus.sql) · Related: [FR-CUS](../../04-requirements/functional/FR-CUS.md), [non-functional](../../04-requirements/non-functional.md) (NFR-PRIV), [bangladesh-context §9](../../03-business-domain/bangladesh-context.md), [conceptual-erd §4.7](../../06-domain-model/conceptual-erd.md), [design-conventions](../design-conventions.md)

R1 keeps customer data to the minimum agreed for cross-border hosting (Q-219 / Q-351):
- QR guests stay anonymous;
- there are no customer accounts until R2;
- a profile exists only when staff record a phone number, for takeaway or a regular.

`cus` holds:
- tenant-scoped **profiles**;
- the append-only **marketing-consent** history;
- **data-subject requests** (erasure and export).

Not in R1: addresses (R2 online), feedback (R2), loyalty (R3), complaints (R3), segments and campaigns (R4).

## 1. ERD

```mermaid
erDiagram
  CUSTOMER_PROFILE ||--o{ CONSENT : "grants / withdraws"
  CUSTOMER_PROFILE |o--o{ DATA_SUBJECT_REQUEST : "subject of"
```

Orders reference the profile from `ord`, through a plain uuid with no FK (cross-context).

## 2. Tables

| Table | Tenant-scoped | Mutability | Purpose |
|---|---|---|---|
| `cus.customer_profile` | tenant · RLS | mutable; anonymized in place | Phone (E.164, unique per tenant among active profiles), optional name, e-mail, language, notes |
| `cus.consent` | tenant · RLS | **append-only** | Consent per purpose: granted or withdrawn, channel, wording version, time |
| `cus.data_subject_request` | tenant · RLS (not readable by `app_readonly`) | mutable (workflow) | Erasure / export request with SLA due date and per-context result |

## 3. Mapping from the conceptual model

| Conceptual (§4.7) | Physical | Note |
|---|---|---|
| CUSTOMER_PROFILE (`phone_e164`, `name`, `status`) | `cus.customer_profile` | `status` ACTIVE / ANONYMIZED |
| CONSENT (`purpose`, `granted`, `at`, `source`) | `cus.consent` | Adds `wording_version` (FR-CUS-008) |
| ADDRESS, FEEDBACK, LOYALTY_ACCOUNT, LOYALTY_TRANSACTION | — | R2 / R3 |
| (deletion request, FR-CUS-008) | `cus.data_subject_request` | New: tracks the NFR-PRIV-002 SLA |

## 4. Design notes

- **Tenant-scoped identity.** The same phone at two tenants gives two profiles (Q-167/Q-250), and RLS keeps them apart. `uq_customer_profile_phone` applies only to ACTIVE profiles, so an anonymized profile never blocks a new one.
- **Data classification (NFR-PRIV-003).** Each personal column's comment carries its class:
  - `personal-contact`: phone, name, e-mail;
  - `personal-sensitive`: notes, which may hold allergies.

  The data dictionary carries these tags, and exports drop such columns unless the user has `customers.data.export` (FR-RPT-013 AC-3).
- **Erasure anonymizes in place.** `chk_customer_profile_anonymized` requires every personal field to be NULL once `status = ANONYMIZED`. The row and its id remain, so orders keep a valid reference (FR-CUS-008 AC-2). Financial documents keep only the legally required buyer fields (BR-CUS-003; buyer name/BIN on invoices, [Verify] at G-LEGAL).
- **Consent is history.** Current consent is the latest row per (customer, purpose); no row means not consented. Rows hold no personal data, so they survive erasure as evidence.
- **Request contact is temporary.** `requester_phone_e164` is cleared on completion (CHECK). `app_readonly` cannot read the table at all.

## 5. Service-enforced invariants

| # | Invariant | Rule |
|---|---|---|
| SI-CUS-01 | Phone numbers are normalized to E.164 (+880…) before lookup and insert | BR-CUS-001 |
| SI-CUS-02 | Notes are returned only with `customers.profile.edit` / `view_history`; history only with `customers.profile.view_history` | FR-CUS-001, FR-CUS-002 |
| SI-CUS-03 | Marketing messages go only to customers whose latest consent for that purpose is granted | BR-CUS-002 |
| SI-CUS-04 | Every consent change and every data-subject action is audited | FR-CUS-008 AC-3 |
| SI-CUS-05 | ERASURE completes within the SLA: profile anonymized, and every context holding the customer reference (ord takeaway name/phone, ntf recipients) is anonymized; legally required financial fields are kept | NFR-PRIV-002, BR-CUS-003 |
| SI-CUS-06 | The requester's identity is verified before VERIFIED; only OWNER/ORG_ADMIN (`customers.data.erase` / `.export`) act on requests | FR-CUS-008 |

## 6. Indexes, retention and partitioning

| Table | Indexes beyond PK/unique | Retention | Partitioning |
|---|---|---|---|
| `customer_profile` | `uq_customer_profile_phone` (partial) | Life of tenant; personal fields until erasure or tenant offboarding | none |
| `consent` | `ix_consent_customer` | Life of tenant (evidence; no personal data) | none |
| `data_subject_request` | `ix_data_subject_request_open` (partial) | 6 years (evidence of compliance) | none |

## 7. Events (input to D-04)

| Event | When | Payload essentials |
|---|---|---|
| `customers.profile.created` / `.updated` | Profile changes | id only plus changed field names (no PII in events, design-conventions §3) |
| `customers.consent.changed` | Consent row | customer id, purpose, granted, channel |
| `customers.profile.anonymized` | Erasure completed for the profile | customer id; consumers (ord, ntf) anonymize their copies |
| `customers.data_request.received` / `.completed` | Request workflow | request id, type, due date |
