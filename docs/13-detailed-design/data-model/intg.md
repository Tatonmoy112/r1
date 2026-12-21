# INT — Integrations (schema `intg`)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · DDL: [sql/060_intg.sql](sql/060_intg.sql) · Related: [FR-INT](../../04-requirements/functional/FR-INT.md), [integrations-and-hardware](../../07-architecture/integrations-and-hardware.md), [conceptual-erd §4.8](../../06-domain-model/conceptual-erd.md), [design-conventions](../design-conventions.md)

`intg` holds what the adapter framework needs to persist:
- per-tenant provider accounts, holding **secret references only**;
- the deduplicated inbox of inbound callbacks;
- the per-branch fiscal-device port.

In R1 only the fiscal port exists, and it is disabled (Q-317). Gateways, SMS and email arrive in R2 on the same tables.

Printers are `org.printer`, and print jobs belong to `kit`. Adapters themselves (PaymentGatewayPort, SmsPort, PrinterPort, FiscalPort) are code owned by the consuming context.

## 1. ERD

```mermaid
erDiagram
  TENANT ||--o{ INTEGRATION_ACCOUNT : owns
  BRANCH |o--o{ INTEGRATION_ACCOUNT : "branch-specific"
  INTEGRATION_ACCOUNT ||--o{ WEBHOOK_INBOX : receives
  BRANCH ||--o| FISCAL_DEVICE_PORT : configures
  INTEGRATION_ACCOUNT |o--o| FISCAL_DEVICE_PORT : "credentials (R2)"
  DEVICE |o--o{ FISCAL_DEVICE_PORT : hosts
```

## 2. Tables

| Table | Tenant-scoped | Mutability | Purpose |
|---|---|---|---|
| `intg.integration_account` | tenant · RLS | mutable | Provider, kind, mode SANDBOX/LIVE, status, merchant reference, **secret_ref**, non-secret config |
| `intg.webhook_inbox` | tenant · RLS | mutable (processing state) | Inbound callbacks, unique per (account, provider event id) |
| `intg.fiscal_device_port` | tenant · RLS | mutable | EFD/SDC port per branch; `is_enabled` is held false by a CHECK in R1 |

## 3. Mapping from the conceptual model

| Conceptual (§4.8, FR-INT §4) | Physical | Note |
|---|---|---|
| INTEGRATION_ACCOUNT | `intg.integration_account` | `secret_ref` instead of credentials (BR-INT-002) |
| WEBHOOK_INBOX (`provider_event_id`, `status`, `processed_at`) | `intg.webhook_inbox` | Adds payload hash, redacted payload, signature result, attempts |
| IntegrationLog, AdapterHealth, WebhookOutbox (FR-INT-013, R2; FR-INT-012, R4) | — | Request logs go to observability (NFR-OBS-001). Health and outbound webhooks are added with their release. |
| FiscalPort (FR-INT-013 R1 subset) | `intg.fiscal_device_port` | |

## 4. Design notes

- **Secrets.** `secret_ref` must match `secret://…`, so a raw key can never be stored by mistake. No API returns secret material; rotating a secret changes the secret manager entry, not this row. `public_config` holds only non-secret adapter settings.
- **Callbacks before tenant context.** A provider callback carries a merchant or store reference, not our tenant.
  1. `intg.resolve_integration_account(provider, mode, merchant_ref)` (`SECURITY DEFINER`, owned by `app_platform`) returns the tenant and account ids.
  2. The receiver sets `app.tenant_id`.
  3. It verifies the signature, or validates with the provider's server-side query.
  4. It inserts the inbox row.

  The unique key `(tenant, account, provider_event_id)` is the dedupe (BR-INT-003). Only after the insert commits does the owning context, such as PAY, act on it, idempotently.
- **Invalid signatures** are stored as `IGNORED` for forensics and never processed.
- **Fiscal port.** One row per branch, documenting the device kind (NONE/EFD/SDC) and host. `chk_fiscal_device_port_r1_disabled` keeps the adapter off; the R2 migration that implements FR-BIL-011 (after G-TAX) drops it. When enabled, the fiscal device's number governs the invoice number (offline-and-sync §9.1).
- **Circuit breakers and retries** (FR-INT-013) are runtime state in Valkey. They are not modelled.

## 5. Service-enforced invariants

| # | Invariant | Rule |
|---|---|---|
| SI-INT-01 | Credentials are written only to the secret manager; APIs never return them; logs redact them | BR-INT-002, FR-INT-013 AC-2 |
| SI-INT-02 | A callback has no domain effect before signature or server-side verification and the inbox insert | BR-INT-003 |
| SI-INT-03 | Retries re-run only idempotent provider calls, or calls with an idempotency key | FR-INT-013 AC-3 |
| SI-INT-04 | An ACTIVE LIVE account needs a successful verification (`last_verified_at`) | FR-INT-004 AC-2 |
| SI-INT-05 | `merchant_ref` is unique per (provider, mode) across tenants, so callbacks route unambiguously ([Open Q-223] aggregator model may change this) | BR-INT-003 |

## 6. Indexes, retention and partitioning

| Table | Indexes beyond PK/unique | Retention | Partitioning |
|---|---|---|---|
| `integration_account` | `uq_integration_account_merchant` (partial) | Life of tenant (archived) | none |
| `webhook_inbox` | `uq_webhook_inbox_dedupe`, `ix_webhook_inbox_pending` (partial) | 13 months (payment disputes); payload already redacted | none in R1–R2; time partitions if volume requires |
| `fiscal_device_port` | `uq_fiscal_device_port_branch` | Life of branch | none |

## 7. Events (input to D-04)

- `integrations.account.changed` (audited). R2: integration-account management is deferred with the R2 integrations; R1 integrations are hardware tests only (`intg_testPrint`, `intg_testDrawerKick`).
- `integrations.webhook.received`, an internal trigger for the owning context's handler. It is R2 and carries no payload beyond ids.
