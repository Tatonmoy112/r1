# Observability: Telemetry, SLOs & Alert Catalog

> Status: Approved v1.0 (Wave C, APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [infra README](README.md), [non-functional](../../04-requirements/non-functional.md), [deployment-and-infrastructure](../../07-architecture/deployment-and-infrastructure.md), [offline-sync-protocol](../sync/offline-sync-protocol.md), [network-and-runtime](network-and-runtime.md), [incident-response](runbooks/incident-response.md)

## 1. Pipeline

```mermaid
flowchart LR
  subgraph cloud["ECS tasks (api, worker, admin, storefront)"]
    app["app: OTel SDK traces + metrics; pino JSON logs"] --> col["OTel collector sidecar: scrub, sample, batch"]
  end
  subgraph branch["Branch LAN"]
    agent["edge agent: metrics + logs buffer (bounded)"]
    dev["POS / waiter / KDS / guest browsers: RUM + errors"]
  end
  col --> be["Telemetry backend: traces, metrics, logs"]
  agent -->|"syn_reportAgentTelemetry over WSS, batched"| app
  dev --> sentry["Sentry (errors, release health, web vitals)"]
  app --> sentry
  be --> alert["Alert rules (this catalog)"] --> oncall["On-call paging + Slack/Teams channel"]
  sentry --> alert
  cw["CloudWatch: RDS, ElastiCache, ALB, WAF, ECS, Backup"] --> be
```

**Recommended backend: Grafana Cloud** (managed Tempo traces, Mimir/Prometheus metrics, Loki logs, OnCall), fed by an OTel collector, plus **Sentry SaaS** for errors and browser web vitals.
- **Why:** it is OTLP-native, so there is no vendor lock-in in the code. It has a free/low tier sized for the pilot and per-tenant dashboards through labels, and the same PromQL works across services.
- **Alternative:** AWS-native, using ADOT → X-Ray + CloudWatch + Managed Prometheus/Grafana. It keeps everything in-account but costs more engineering for dashboards.
- **Decision (APR-009):** Grafana Cloud + Sentry approved, subject to the G-LEGAL data-residency check. Telemetry carries no PII (§4), so processing outside Bangladesh is acceptable under the current [Assumption] in Q-350.
- **Fallback:** if the backend is down, CloudWatch alarms on RDS, ALB and ECS keep paging.

**Trace context.** W3C `traceparent` flows through browser → api → outbox event (`trace_id` column) → worker → webhooks. Sync commands carry the device's trace ID, so one order is visible from the waiter tap to the KDS bump, including LAN_ONLY periods after replay (NFR-OBS-001).

## 2. Required attributes and cardinality

| Attribute | Where | Cardinality rule |
|---|---|---|
| `tenant_id`, `branch_id` | All spans, logs, and business metrics | Allowed as **metric labels only on the curated business metrics** (orders, sync, print, agent). The pilot has fewer than 50 branches; above 500 branches, branch-level metrics move to a recording rule with top-N aggregation. |
| `device_id` | Spans and logs; agent and device metrics | **Never a metric label in cloud metrics.** Per-device views come from logs/traces or the agent's own status page. |
| `user_id` (staff) | Spans and logs (opaque UUID) | Never a metric label |
| `route` (templated, e.g. `/v1/orders/{id}`) | HTTP metrics | Raw paths are forbidden as labels |
| `operation_id` | HTTP spans and metrics | Bounded by the OpenAPI operation list |
| `outcome`, `mode`, `status`, `kind` | Sync, print, agent metrics | Enums from the contracts |
| `release` (image digest short) | All | One active plus one previous |

A collector processor drops any label not on the allowlist and counts the drops (`otel_dropped_attributes_total`).

## 3. Dashboards

| Dashboard | Panels | Audience |
|---|---|---|
| Platform health | SLO burn rates, request rate/latency/errors per operation, ECS CPU/memory, RDS (CPU, connections, replica lag, storage), Valkey memory/evictions, WAF blocks | Platform on-call |
| Ordering flow | Order submit p95/p99, KDS delivery latency, acceptance timeouts, guest status latency, outbox lag, DLQ | Platform + product |
| Branch operations | Per branch: agent mode, offline duration, upstream queue depth, replay duration, print failures, lease numbers remaining, cert expiry, disk | Support (tenant-filtered) |
| Payments & billing | Captures, verification failures, idempotency replays, reconciliation exceptions | Finance support |
| Releases | Error rate and latency by `release`, device app versions in use, `426` counts, agent version distribution by stage | Release owner |
| Cost & usage | Per-tenant metered usage (orders, SMS, storage, exports) | Platform admin |

## 4. PII scrubbing (NFR-PRIV-001, NFR-SEC-004)

- Loggers **redact by key** (`phone`, `email`, `name`, `address`, `password`, `pin`, `token`, `authorization`, `cookie`, `secret`, `card`, `otp`, `DATABASE_URL*`) and by pattern (Bangladesh mobile numbers, e-mail addresses, bearer tokens) **before** the logs leave the process.
- The collector runs a second redaction processor as a backstop.
- Sentry uses `sendDefaultPii: false` and a `beforeSend` scrubber; session replay is off.
- HTTP bodies are never logged. Query strings are logged only with an allowlist (QR tokens are dropped).
- Customer identifiers appear only as internal UUIDs.
- Logs are kept 30 days hot and 90 days archived in S3. Audit records are **not** logs; they live in `aud` ([retention-and-partitioning](../data-model/retention-and-partitioning.md)).

## 5. SLOs

| SLO | Indicator | Objective (monthly) | Source NFR |
|---|---|---|---|
| Core API availability | Good = non-5xx and not timed out on ordering/payment/sync operations, at the ALB | 99.9 % (43 min budget) | NFR-AVL-001 |
| Order submit latency | Share of `ord_submitDraft`, `ord_submitGuestOrder` (and the sync submit path) under 500 ms | 95 % | NFR-PERF-002 |
| KDS delivery | Share of tickets delivered to a KDS within 2 s of acceptance (online) | 95 % | NFR-PERF-003 |
| Menu load | Share of QR menu loads with FCP ≤ 2.5 s (RUM) | 75 % | NFR-PERF-001 |
| Resync | Share of replays of ≤ 1,000 commands finishing in ≤ 5 min | 99 % | NFR-OFF-002 |

Burn-rate alerting uses the standard multi-window rules: fast burn is 14.4× over 1 h and 5 min, and pages; slow burn is 6× over 6 h and 30 min, and creates a ticket. Error budget exhaustion freezes feature releases (not fixes) until the next window.

## 6. Alert catalog

**Severity:**
- **P1** pages on-call immediately, 24×7. It must reach on-call within 5 min (NFR-OBS-002).
- **P2** pages during trading hours (10:00–24:00 Asia/Dhaka) and otherwise opens a ticket.
- **P3** opens a ticket or channel message.

Each alert names its runbook. "Branch" alerts also notify the tenant's manager in-app (UX-EDG).

### 6.1 Coverage of every R1 NFR in the PERF, AVL, REL, OBS, DR and OFF families

| ID | NFR target | Signal | Threshold | Severity | Runbook |
|---|---|---|---|---|---|
| AL-01 | NFR-PERF-001: FCP ≤ 2.5 s p75; interactive ≤ 4 s p75 | Sentry web vitals (FCP, INP/TTI proxy) for the storefront QR menu, by tenant | p75 FCP > 2.5 s or interactive > 4 s over 1 h with ≥ 200 samples | P3 | [incident-response](runbooks/incident-response.md) |
| AL-02 | NFR-PERF-002: order submit p95 ≤ 500 ms, p99 ≤ 1.5 s | `http_server_duration` for `ord_submitDraft` and `ord_submitGuestOrder` + SLO burn | Fast burn (14.4×) **or** p99 > 1.5 s for 10 min | P1 (fast burn) / P2 | [incident-response](runbooks/incident-response.md) |
| AL-03 | NFR-PERF-003: KDS ≤ 2 s p95 online | `kds_ticket_delivery_seconds` (accept → KDS ack) | p95 > 2 s for 10 min in any branch with ≥ 20 tickets | P2 | [incident-response](runbooks/incident-response.md) |
| AL-04 | NFR-PERF-003: KDS ≤ 1 s p95 LAN_ONLY | Agent metric `kds_ticket_delivery_seconds{mode="LAN_ONLY"}` (shipped after reconnect, plus the live status page) | p95 > 1 s during any LAN_ONLY period ≥ 15 min | P3 (tenant notified) | [edge-agent-replacement](runbooks/edge-agent-replacement.md) |
| AL-05 | NFR-PERF-003: guest status ≤ 5 s | `guest_status_push_seconds` (state change → guest socket emit) | p95 > 5 s for 15 min | P3 | [incident-response](runbooks/incident-response.md) |
| AL-06 | NFR-PERF-004: POS tap ≤ 100 ms p95 | Device RUM `ui_interaction_ms` (INP) from POS/waiter apps, sampled | p95 > 100 ms for 1 h in a branch | P3 | [incident-response](runbooks/incident-response.md) |
| AL-07 | NFR-PERF-005: report ≤ 5 s p95 | `rpt_*` operation duration + report job duration | p95 > 5 s over 1 h | P3 | [incident-response](runbooks/incident-response.md) |
| AL-08 | NFR-AVL-001: ≥ 99.9 % monthly | ALB 5xx + timeouts on core operations; external synthetic check every 1 min from 2 locations | Fast burn (14.4×), or synthetic failing 3 consecutive minutes | P1 | [incident-response](runbooks/incident-response.md) |
| AL-09 | NFR-AVL-002: maintenance outside trading hours, ≤ 4 h/month | Deploy events and maintenance-mode flag vs. the freeze calendar; monthly maintenance minutes | Any deploy started inside a freeze window without `emergency=true`; cumulative planned maintenance > 3 h in a month (warning before 4 h) | P2 | [release-rollback](runbooks/release-rollback.md) |
| AL-10 | NFR-REL-001: 0 lost orders | Reconciliation job: orders accepted on agents/devices (sync `ACCEPTED` acks) vs. orders in the cloud; `sync.command.rejected` for submit commands | Any accepted order missing after replay **or** any rejected submit command | P1 | [incident-response](runbooks/incident-response.md) |
| AL-11 | NFR-REL-001 (durability path) | `core.outbox_event` oldest unpublished age (`outbox_lag_seconds`) | > 30 s for 5 min | P1 | [incident-response](runbooks/incident-response.md) |
| AL-12 | NFR-REL-002: 0 duplicate financial transactions | Nightly and hourly duplicate detectors: payments with the same idempotency key or provider reference; invoices with duplicate numbers per series | Any duplicate found | P1 | [incident-response](runbooks/incident-response.md) |
| AL-13 | NFR-REL-002: idempotency keys retained | Purge job metrics on `core.idempotency_record`: youngest purged record age | A purged record younger than its configured retention (≥ 72 h, and ≥ offline max + 7 days for sync keys) | P2 | [incident-response](runbooks/incident-response.md) |
| AL-14 | NFR-REL-003: exactly-once internal events (R1) | `core.consumer_inbox` duplicate-skip counter vs. handler side effects; `core.outbox_dead_letter` inserts | Any DLQ entry for payments/billing (P1); other DLQ entries (P2) | P1 / P2 | [incident-response](runbooks/incident-response.md) |
| AL-15 | NFR-OFF-001: offline ≥ 8 h | `agent_mode{mode}` duration; `sync.offline.extended`; agent offline-window remaining vs. `offline.max_hours` | LAN_ONLY > 15 min → manager notice; > 2 h → P2 support; less than 1 h of the offline window remaining → P1 | P2 / P1 | [edge-agent-replacement](runbooks/edge-agent-replacement.md) |
| AL-16 | NFR-OFF-001 (capacity to stay offline) | `lease_numbers_remaining`; agent disk free; agent clock skew | Lease numbers < 20 % of the batch; disk < 15 %; skew > 2 min | P2 | [edge-agent-replacement](runbooks/edge-agent-replacement.md) |
| AL-17 | NFR-OFF-002: 1,000 commands resync ≤ 5 min | `sync_replay_duration_seconds`, `sync_upstream_queue_depth`; `sync.replay.stalled` | Replay of ≤ 1,000 commands > 5 min, or oldest queued command > 30 min after reconnect | P2 | [edge-agent-replacement](runbooks/edge-agent-replacement.md) |
| AL-18 | NFR-OBS-001: 100 % traced with tenant/branch/device | Collector counter of spans missing `tenant_id`/`branch_id` on tenant routes; log lines without `trace_id` | > 0.1 % of tenant-route spans missing attributes over 1 h | P3 | [incident-response](runbooks/incident-response.md) |
| AL-19 | NFR-OBS-002: critical alerts ≤ 5 min to on-call | Synthetic "heartbeat" alert fired every hour through the whole chain; page acknowledgement times | Heartbeat page not received within 5 min (dead-man's switch), or any P1 not acknowledged within 15 min | P1 | [incident-response](runbooks/incident-response.md) |
| AL-20 | NFR-DR-001: RPO ≤ 5 min | RDS `ReplicaLag` (standby), latest restorable time (PITR), cross-region backup copy age | PITR restorable time > 5 min old; copy job failed or > 26 h old | P1 (PITR) / P2 (copy) | [restore-drill](runbooks/restore-drill.md) |
| AL-21 | NFR-DR-001: RTO ≤ 4 h | Region health (AWS Health events + synthetic checks) feeding the failover decision clock | Primary region unhealthy > 15 min → declare DR incident | P1 | [region-failover](runbooks/region-failover.md) |
| AL-22 | NFR-DR-002: quarterly restore drills | Drill evidence record date (`backup-restore-dr` evidence log) | No passed drill in the last 92 days | P3 | [restore-drill](runbooks/restore-drill.md) |

**Coverage: 16 of 16** R1 NFRs in these families (NFR-PERF-001…005, NFR-AVL-001…002, NFR-REL-001…003, NFR-OBS-001…002, NFR-DR-001…002, NFR-OFF-001…002) have at least one alert. That is 22 alert rows.

### 6.2 Supporting alerts (security, capacity, integrations)

| ID | Source | Signal | Threshold | Severity | Runbook |
|---|---|---|---|---|---|
| AL-23 | Agent heartbeat (sync §11) | Last heartbeat | Missing > 2 min while the branch is open | P2 | [edge-agent-replacement](runbooks/edge-agent-replacement.md) |
| AL-24 | Agent certificate (NFR-SEC-008) | Days to expiry | < 14 days (renewal starts at 30) | P2 | [key-and-secret-rotation](runbooks/key-and-secret-rotation.md) |
| AL-25 | Agent update | `sync.agent_update.failed` | Any in CANARY or PILOT stage; > 2 % of STABLE | P2 | [release-rollback](runbooks/release-rollback.md) |
| AL-26 | Printing (FR-KIT, FR-INT) | `print_jobs_total{status="FAILED"}`, `kitchen.print_job.failed` | > 3 failures in 10 min per printer | P3 (tenant notified) | [edge-agent-replacement](runbooks/edge-agent-replacement.md) |
| AL-27 | Sync conflicts | `sync_conflicts_open{kind}`, `sync.conflict.raised` | Open conflicts older than 24 h | P3 | [incident-response](runbooks/incident-response.md) |
| AL-28 | Payments webhooks (NFR-SEC-006) | Signature verification failures | > 5 in 5 min | P2 | [incident-response](runbooks/incident-response.md) |
| AL-29 | Authentication | Failed staff sign-ins and PIN attempts; WAF sign-in rate-limit blocks | Spike > 10× baseline for 10 min | P2 | [incident-response](runbooks/incident-response.md) |
| AL-30 | Tenant isolation | RLS denial errors (`42501`) or missing `app.tenant_id` | Any in prod | P1 | [incident-response](runbooks/incident-response.md) |
| AL-31 | Secrets | Read of `db/master` or a secret by an unexpected principal (CloudTrail) | Any | P1 | [key-and-secret-rotation](runbooks/key-and-secret-rotation.md) |
| AL-32 | Capacity | RDS CPU > 80 % 15 min; storage > 80 %; connections > 80 % of max; Valkey memory > 80 % or any eviction; ECS at max tasks 15 min | As stated | P2 | [incident-response](runbooks/incident-response.md) |
| AL-33 | Audit partitions | `audit.partition.default_not_empty` | Any | P2 | [incident-response](runbooks/incident-response.md) |
| AL-34 | Projections | Reporting projection mismatch (nightly check) | Any mismatch | P3 | [incident-response](runbooks/incident-response.md) |
| AL-35 | Exports | `reporting.export.failed` | > 3 in 1 h | P3 | [incident-response](runbooks/incident-response.md) |
| AL-36 | Backups | AWS Backup job failed; vault lock or copy changed | Any | P1 | [restore-drill](runbooks/restore-drill.md) |
| AL-37 | Infra drift | Nightly plan shows changes | Any | P3 | [release-rollback](runbooks/release-rollback.md) |
| AL-38 | Device app versions (NFR-UPG-002) | `426 UPGRADE_REQUIRED` rate by branch | > 0 during trading hours | P2 | [release-rollback](runbooks/release-rollback.md) |

## 7. On-call

- **Pilot rotation:** 2 engineers, weekly, with a secondary. The pilot tenant's support contact receives branch alerts (P2/P3 on its branches) through in-app notifications and SMS.
- **Paging path:** alert rule → Grafana OnCall (or equivalent) → push notification and phone call → acknowledgement within 15 min for P1 → escalation to the secondary, then to the tech lead.
- **Process:** [incident-response](runbooks/incident-response.md).
