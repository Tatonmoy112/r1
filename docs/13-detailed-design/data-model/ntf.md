# NTF — Notifications (schema `ntf`)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, Wave A) · DDL: [sql/080_ntf.sql](sql/080_ntf.sql) · Seed: [seed](seed.md) · Related: [FR-NTF](../../04-requirements/functional/FR-NTF.md), [conceptual-erd §4.8](../../06-domain-model/conceptual-erd.md), [design-conventions](../design-conventions.md)

`ntf` stores R1 staff in-app notifications. Each has a type from a code-defined catalog with EN/BN default texts, one notification row per intent, and one inbox row per recipient with delivery and acknowledgement state.

Customer SMS and email, tenant text templates and delivery attempts are R2 (FR-NTF-002/003/004/006) and will be added to this schema then.

## 1. ERD

```mermaid
erDiagram
  NOTIFICATION_TYPE ||--o{ NOTIFICATION : "instance of"
  TENANT ||--o{ NOTIFICATION : receives
  BRANCH |o--o{ NOTIFICATION : "scoped to"
  ROLE |o--o{ NOTIFICATION : "ROLE_IN_BRANCH target"
  STATION |o--o{ NOTIFICATION : "STATION target"
  NOTIFICATION |o--o{ NOTIFICATION : "escalated from"
  NOTIFICATION ||--|{ NOTIFICATION_RECIPIENT : "delivered to"
  APP_USER |o--o{ NOTIFICATION_RECIPIENT : inbox
  DEVICE |o--o{ NOTIFICATION_RECIPIENT : "screen inbox"
```

## 2. Tables

| Table | Tenant-scoped | Mutability | Purpose |
|---|---|---|---|
| `ntf.notification_type` | PLATFORM-GLOBAL | seeded | Catalog of type codes: producer, default priority and target, EN/BN texts with `{placeholders}`, ack requirement, escalation setting key, LAN capability, TTL |
| `ntf.notification` | tenant · RLS | mutable (escalation) | One notification intent: target (user, role in branch, device, station), rendered texts, subject, dedupe key, escalation, expiry, training flag |
| `ntf.notification_recipient` | tenant · RLS | mutable (state) | Inbox entry per user or device: PENDING → DELIVERED → ACKNOWLEDGED, DISMISSED or EXPIRED; `inbox_version` for resync |

## 3. Mapping from the conceptual model

| Conceptual (FR-NTF §4) | Physical | Note |
|---|---|---|
| NotificationTemplate | `ntf.notification_type` (platform defaults) | Tenant overrides are R2 (FR-NTF-004) |
| Notification (staff) | `ntf.notification` + `ntf.notification_recipient` | Split so acknowledgement is per recipient and a role target resolves to several inboxes |
| Message, DeliveryAttempt, ConsentCheck (SMS/email) | — | R2 |

## 4. Design notes

- **Producers publish intents.** Contexts emit domain events, and the NTF consumer creates notifications. Examples: the ordering context's QR order to accept, the kitchen's item ready, the dining context's service request, and the sync context's conflict raised.
  - Recipients are resolved **at creation**: users holding the role in that branch, filtered by permission and branch scope (BR-NTF-001).
  - Texts are rendered from the type's templates in each recipient's language.
- **Idempotency.** `dedupe_key = "<type>:<subject_id>:<target>"` is unique per tenant, so a re-delivered event or a replayed command returns the existing notification (BR-NTF-002).
- **Delivery** uses the realtime channel; nothing is pushed by SMS or email in R1.
  - On reconnect, a device fetches inbox rows above its `NOTIFICATIONS` cursor (`syn.sync_cursor`) using `inbox_version` (FR-NTF-001 AC-3).
  - Types with `is_lan_capable` (ITEM_READY, SERVICE_REQUEST, …) are produced by the edge agent on the LAN while LAN_ONLY, and uploaded later with the same id and dedupe key.
- **Acknowledgement.** Acknowledging on one device marks the user's inbox row acknowledged everywhere (AC-2).
- **Escalation.**
  - For types with `requires_ack` and an `escalation_setting_key`, `escalates_at` is set from the resolved setting, for example `qr.approval_escalation` or `kitchen.ready_escalation_minutes`.
  - A due job creates a linked notification (`escalated_from_id`, `escalation_level + 1`) to the next role, usually SUPERVISOR then BRANCH_MANAGER, and clears `escalates_at` on the original.
- **Training mode.** Notifications from TRAINING branches carry `is_training`. They are shown with the training banner and excluded from operational metrics.
- **Support access.** SUPPORT_ACCESS_REQUESTED and SUPPORT_EMERGENCY_ACCESS target the tenant **owner user** directly (FR-PLT-011).

## 5. Service-enforced invariants

| # | Invariant | Rule |
|---|---|---|
| SI-NTF-01 | Recipients only include users with the permission and branch scope for the subject | BR-NTF-001 |
| SI-NTF-02 | One notification per dedupe key; repeated intents do not notify twice | BR-NTF-002 |
| SI-NTF-03 | `inbox_version` is strictly increasing per tenant and set on every recipient state change | FR-NTF-001 AC-3 |
| SI-NTF-04 | Escalation happens at most once per level, only while unacknowledged and before expiry | FR-ORD-004, FR-KIT-012 |
| SI-NTF-05 | `data` and texts contain no secrets and no PII beyond what the recipient may already see | NFR-SEC, BR-NTF-001 |
| SI-NTF-06 | Notification type codes and producer payload fields are code-defined; unknown codes are rejected | FR-NTF-001 |

## 6. Indexes, retention and partitioning

| Table | Indexes beyond PK/unique | Retention | Partitioning |
|---|---|---|---|
| `notification` | `uq_notification_dedupe`, `ix_notification_escalation` (partial), `ix_notification_branch_time` | 90 days after expiry (operational) | none in R1 |
| `notification_recipient` | `uq_notification_recipient_user`/`_device` (partial), `ix_notification_recipient_inbox` (partial), `ix_notification_recipient_version` | with its notification | none in R1 |
| `notification_type` | `uq_notification_type_code` | forever | none |

## 7. Events (input to D-04)

- `notifications.notification.created`, pushed to devices over realtime.
- `notifications.notification.acknowledged`.
- `notifications.notification.escalated`.
- NTF consumes the producer events named per type in [seed](seed.md) §6.
