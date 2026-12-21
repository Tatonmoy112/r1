# Test Cases — NTF (Notifications: real-time staff notifications)

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [test-cases README](README.md), [FR-NTF](../../04-requirements/functional/FR-NTF.md), [edge-cases](../../10-quality/edge-cases.md)

Execution fields for every row: Actual result: — · Status: Not run · Last run: —

### FR-NTF-001 — Real-time in-app notifications to staff devices

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NTF-001-01 | FR-NTF-001 AC-1 | none | A targeted user receives the notification on all active devices within NFR-PERF-003 | E2E | Positive | `fx-open-service` · waiter W signed in on 2 phones | 1. KDS bumps W's table item READY. 2. Measure arrival on both phones. | `notifications.notification.created` delivered to both devices ≤ 2 s p95 online | `kit_bumpTicketItem` `ntf_listMyNotifications` `notifications.notification.created` | P0 | S2 | To automate (e2e) | Test |
| TC-NTF-001-02 | FR-NTF-001 AC-2 | none | Acknowledging on one device acknowledges on the others | E2E | Positive | Notification shown on both phones | 1. Acknowledge on phone 1. | `notifications.notification.acknowledged`; phone 2 marks it acknowledged; second ack is a no-op | `ntf_acknowledgeNotification` `notifications.notification.acknowledged` | P0 | S3 | To automate (e2e) | Test |
| TC-NTF-001-03 | FR-NTF-001 AC-3 | none | A reconnecting device receives missed unacknowledged notifications | Offline | Positive | Phone disconnected while 3 notifications are created, 1 acknowledged elsewhere | 1. Reconnect the phone. | Resync by version delivers the 2 unacknowledged ones only, in order | `ntf_listMyNotifications` `syn_pullChanges` | P0 | S2 | To automate (offline) | Test |
| TC-NTF-001-04 | FR-NTF-001 AC-1 | none | In LAN_ONLY the agent delivers ready and service-request notifications | Offline | Equivalence | `fx-offline-branch` | 1. KDS bumps an item READY. 2. A staff device raises a service request. | Waiter devices notified through the agent; online-only types are not produced | `kit_bumpTicketItem` `ord_raiseServiceRequest` `notifications.notification.created` | P0 | S2 | To automate (offline) | Test |
| TC-NTF-001-05 | FR-NTF-001 AC-2 | none | Unacknowledged high-priority notifications escalate | Integration | Boundary | Service request notification, escalation after 120 s | 1. Do not acknowledge for 119 s, then 121 s. | Escalation only after the threshold; `notifications.notification.escalated`; expired ones cannot be acknowledged (`NOTIFICATION_EXPIRED`) | `ntf_acknowledgeNotification` `notifications.notification.escalated` | P0 | S2 | To automate (integration) | CI |
