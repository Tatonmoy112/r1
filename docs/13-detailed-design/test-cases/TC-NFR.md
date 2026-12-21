# Test Cases — NFR (Non-functional requirements, R1)

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [test-cases README](README.md), [non-functional](../../04-requirements/non-functional.md), [edge-cases](../../10-quality/edge-cases.md), [test-strategy](../../10-quality/test-strategy.md)

Execution fields for every row: Actual result: — · Status: Not run · Last run: —

One section per R1 NFR with a measurable target. Tooling follows [test-strategy §2](../../10-quality/test-strategy.md#2-test-levels-pyramid): k6 for load, Lighthouse CI and RUM for web vitals, axe-core in Playwright for accessibility, fault injection for offline and chaos. Load profiles use `fx-volume-pilot` unless stated.

### NFR-PERF-001 — QR/online menu first load on mid-range Android over 4G
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-PERF-001-01 | NFR-PERF-001 | none | QR menu first load meets FCP and interactive targets with mobile throttling | Performance | Boundary | Staging; menu of 120 items with images; Lighthouse mobile profile (slow 4G, mid-tier CPU) | 1. Run Lighthouse CI 10 times on the QR menu route. 2. Measure the JS transferred. | FCP p75 ≤ 2.5 s; above-the-fold interactive p75 ≤ 4 s; JS ≤ 200 KB compressed; images WebP/AVIF and lazy-loaded | `cat_getGuestMenu` | P0 | S2 | To automate (perf) | Staging |

### NFR-PERF-002 — Order submission API latency
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-PERF-002-01 | NFR-PERF-002 | none | Order submission latency at NFR-SCAL-002 load | Performance | Boundary | Staging; k6 profile 60 orders/min/branch on 50 branches | 1. Run k6 for 30 min. 2. Read APM traces. | Server-side p95 ≤ 500 ms, p99 ≤ 1.5 s; POS read APIs p95 ≤ 300 ms; config resolution p95 ≤ 5 ms | `ord_submitOrder` · `ord_getFloor` · `cfg_getDeviceConfig` | P0 | S2 | To automate (perf) | Staging |
| TC-NFR-PERF-002-02 | NFR-PERF-002 | none | Edge-agent LAN submission latency | Performance | Boundary | Hardware lab agent; 10 devices in LAN_ONLY | 1. Submit 1,000 orders over 15 min. | Agent p95 ≤ 200 ms | `ord_submitOrder` | P0 | S2 | To automate (perf) | Hardware lab |

### NFR-PERF-003 — Kitchen ticket appears on KDS after submission (online and LAN)
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-PERF-003-01 | NFR-PERF-003 | none | Fired command to ticket rendered on KDS ≤ 2 s p95 online and ≤ 1 s p95 in LAN_ONLY | Performance | Boundary | Synthetic probe; KDS logs commit, delivered and rendered timestamps | 1. Fire 500 items online. 2. Repeat in LAN_ONLY. | Online p95 ≤ 2 s; LAN_ONLY p95 ≤ 1 s; staff notifications same budget | `ord_fireItems` · `kitchen.ticket.created` | P0 | S1 | To automate (perf) | Hardware lab |
| TC-NFR-PERF-003-02 | NFR-PERF-003 | none | Guest-facing status change visible ≤ 5 s p95 | Performance | Boundary | QR guest session tracking 50 orders | 1. Accept, start and ready each order. 2. Measure until the guest screen updates. | p95 ≤ 5 s per state change | `ord_getGuestSession` · `ordering.order.accepted` · `kitchen.order.readied` | P0 | S2 | To automate (perf) | Staging |
| TC-NFR-PERF-003-03 | NFR-PERF-003 | none | Fire → printed KOT ≤ 5 s p95 at peak load through the cloud and the edge-agent spooler (CR-007) | Performance | Boundary | Hardware lab (P7); 2 kitchen printers; NFR-SCAL-002 branch peak profile running; print-complete timestamps from the printer status | 1. Fire 300 items online over 10 min. 2. Repeat in LAN_ONLY through the agent spooler. | p95 from fire commit to print complete ≤ 5 s in both modes; no lost or duplicated KOT | `ord_fireItems` · `kit_pullPrintJobs` · `kit_reportPrintJob` | P0 | S1 | To automate (perf) | Hardware lab |

### NFR-PERF-004 — POS UI response to item tap
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-PERF-004-01 | NFR-PERF-004 | none | Item add, modifier dialog and category switch feedback ≤ 100 ms p95, online and offline | Performance | Boundary | Reference POS device; waiter phone; 400-item catalog | 1. Run the scripted tap suite online and in LAN_ONLY on both devices. | p95 ≤ 100 ms for every action type; totals computed locally | `cat_getDeviceCatalog` | P0 | S2 | To automate (perf) | Hardware lab |

### NFR-PERF-005 — Standard report generation time
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-PERF-005-01 | NFR-PERF-005 | none | Standard reports for 1 branch × 1 month ≤ 5 s p95 and 20 branches × 1 month ≤ 15 s | Performance | Boundary | Projections seeded at NFR-SCAL-002 rates for 20 branches × 1 month | 1. Request each standard report 20 times per scope. 2. Request a range above the interactive limit. | p95 ≤ 5 s (1 branch), ≤ 15 s (20 branches); step 2: 422 `REPORT_RANGE_TOO_LARGE` pointing to export | `rpt_getSalesSummary` · `rpt_getProductSales` · `rpt_getPaymentReport` · `rpt_getVatReport` | P0 | S2 | To automate (perf) | Staging |

### NFR-AVL-001 — Cloud service availability
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-AVL-001-01 | NFR-AVL-001 | none | Uptime probes from Bangladesh and SLO burn-rate alerts are in place before go-live | UAT | Positive | Staging and production monitoring configured | 1. Check probe coverage of ordering, realtime and sync endpoints. 2. Simulate a 5-min outage of the API in staging. | Probes every minute from a Bangladesh location; burn-rate alert fires; monthly SLO ≥ 99.9 % reported for core APIs, ≥ 99.5 % admin | `iam_getSession` · `ord_submitOrder` · `syn_uploadCommands` | P0 | S2 | Manual by design | Staging |

### NFR-AVL-002 — Planned maintenance windows outside trading hours
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-AVL-002-01 | NFR-AVL-002 | none | Planned maintenance is scheduled only 03:00–06:00 Asia/Dhaka, ≤ 4 h per month, announced ≥ 72 h ahead | UAT | Boundary | Change calendar for the release month | 1. Review the change calendar and announcement records. | Every planned window inside 03:00–06:00; total ≤ 4 h; each announced ≥ 72 h ahead | UI-only | P0 | S3 | Manual by design | Pilot |

### NFR-REL-001 — No accepted order is ever lost
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-REL-001-01 | NFR-REL-001 | none | Chaos: kill API, agent and browser processes mid-submit; no acknowledged order is lost | Offline | Negative | `fx-open-service`; fault injector | 1. Submit 1,000 orders while randomly killing processes and cutting the network. 2. Run the reconciliation job. | Every order acknowledged to a client exists in the cloud; device and agent logs reconcile with 0 missing | `ord_submitOrder` · `syn_uploadCommands` · `sync.replay.completed` | P0 | S1 | To automate (offline) | Test |

### NFR-REL-002 — No duplicate financial transaction from retries/duplicates
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-REL-002-01 | NFR-REL-002 | none | Every command endpoint is idempotent under duplicate, concurrent and shuffled delivery | Idempotency | Negative | Generated harness over every `x-idempotent: true` operation | 1. Send each command 3× sequentially, 3× in parallel and shuffled. | One business effect per command; replays return the stored response; 0 duplicate orders, payments, refunds or tickets | `ord_submitOrder` · `pay_recordPayment` · `pay_requestRefund` · `ord_fireItems` | P0 | S1 | To automate (idem) | CI |
| TC-NFR-REL-002-02 | NFR-REL-002 | none | Idempotency keys are kept ≥ 72 h: a replay at 71 h still dedupes | Idempotency | Boundary | Clock control; payment command sent at t0 | 1. Replay at t0 + 71 h. 2. Inspect retention at t0 + 72 h. | Step 1 returns the stored response; no second payment; key purge never earlier than 72 h | `pay_recordPayment` | P0 | S1 | To automate (idem) | CI |
| TC-NFR-REL-002-03 | NFR-REL-002 | none | Sync command keys outlive the offline window: a command replayed after the maximum offline window + 6 days still dedupes (CR-007) | Idempotency | Boundary | Clock control; POS outbox command accepted at t0; maximum offline window from NFR-OFF-001 | 1. Replay the same command at t0 + max offline + 6 days. 2. Check the retention job does not purge sync keys at 72 h. | Step 1: the original result is returned, no second effect; step 2: sync keys kept, online keys older than 72 h purged | `syn_uploadCommands` | P0 | S1 | To automate (idem) | CI |

### NFR-REL-003 — Exactly-once business effect for external callbacks
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-REL-003-01 | NFR-REL-003 | none | Internal outbox events are applied exactly once by every consumer (R1 scope; gateway callbacks in R2) | Contract | Negative | Outbox relay with forced redelivery 2–5× | 1. Redeliver 200 events across consumers. | `core.consumer_inbox` dedupes; each consumer applies each event once | `billing.check.paid` · `kitchen.ticket.created` · `payments.payment.captured` | P0 | S1 | To automate (contract) | CI |

### NFR-OFF-001 — Offline operating duration for POS/waiter/KDS
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-OFF-001-01 | NFR-OFF-001 | none | 8 h LAN_ONLY soak with about 600 orders: no data loss and tap latency within NFR-PERF-004 | Offline | Boundary | Hardware lab branch replica; recorded production-like traffic; `offline.max_hours` 12 | 1. Cut the cloud link. 2. Replay 8 h of traffic. 3. Reconnect. | Every order, payment and ticket present after sync; tap p95 ≤ 100 ms throughout; device storage holds ≥ 2 business days | `ord_submitOrder` · `pay_recordPayment` · `syn_uploadCommands` | P0 | S1 | To automate (offline) | Hardware lab |

### NFR-OFF-002 — Resync time after reconnect
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-OFF-002-01 | NFR-OFF-002 | none | 1,000 queued commands sync in ≤ 5 min without degrading other tenants by more than 10 % | Performance | Boundary | Staging; one branch with 1,000 queued commands; background k6 load from 20 other tenants | 1. Reconnect the branch. 2. Measure replay time and other tenants' p95. | Replay complete (applied or conflict) ≤ 5 min; others' p95 rise ≤ 10 %; `sync.replay.completed` | `syn_uploadCommands` · `sync.replay.completed` | P0 | S1 | To automate (perf) | Staging |

### NFR-SCAL-001 — Capacity horizon (tenants, branches, devices)
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-SCAL-001-01 | NFR-SCAL-001 | none | Capacity model review: 1,000 tenants, 3,000 branches, 15,000 devices without redesign (R1 design; validated in R2) | UAT | Exploratory | Capacity model document; stateless API/worker/realtime nodes | 1. Review the capacity model against the deployment design. 2. Run a 2× current-peak load test before go-live. | Model shows horizontal scaling paths and DB headroom; 2× peak test passes NFR-PERF-002 | `ord_submitOrder` | P1 | S3 | Manual by design | Staging |

### NFR-SCAL-002 — Peak branch throughput
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-SCAL-002-01 | NFR-SCAL-002 | none | One branch sustains 60 orders/min, 300 realtime events/min and 50 connected devices; a tenant 300 devices | Performance | Boundary | Staging; k6 + realtime client simulator | 1. Run the branch peak profile for 30 min. 2. Run the tenant profile. | No errors; NFR-PERF-002 and NFR-PERF-003 targets hold | `ord_submitOrder` · `kitchen.ticket.created` | P0 | S2 | To automate (perf) | Staging |
| TC-NFR-SCAL-002-02 | NFR-SCAL-002 | none | One kitchen printer sustains 30 KOTs per minute (CR-007) | Hardware | Boundary | Hardware lab; one supported 80 mm printer on one station; typical 6-line KOT | 1. Queue 30 KOTs per minute for 15 min. 2. Raise to 40 per minute for 5 min. | Step 1: queue does not grow, every KOT prints, fire → print p95 ≤ 5 s; step 2: the backlog is visible on the print-job list and no job is lost | `kit_pullPrintJobs` · `kit_reportPrintJob` · `kit_listPrintJobs` | P0 | S2 | Manual by design | Hardware lab |

### NFR-SEC-001 — Tenant data isolation
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-SEC-001-01 | NFR-SEC-001 | none | Every API resource probed with Tenant B's token and Tenant A's ids returns 404/403 | Security | Negative | `fx-two-tenants`; generated probe list from openapi.yaml | 1. Call every operation with B's credentials and A's ids. | 404 `NOT_FOUND` or 403 `PERMISSION_DENIED`; 0 data returned; realtime rooms reject cross-tenant joins | `ord_getOrder` · `bil_getInvoice` · `cus_getCustomer` | P0 | S1 | To automate (security) | CI |
| TC-NFR-SEC-001-02 | NFR-SEC-001 | none | RLS fails closed for the application role | Security | Negative | Database with 2 tenants; role `app_runtime` | 1. Query a tenant table without `app.tenant_id`. 2. Set tenant A and select B's rows. 3. Insert a row for B. | Step 1: no rows; step 2: none; step 3: rejected by the policy (the data-model RLS test file) | UI-only | P0 | S1 | To automate (security) | CI |

### NFR-SEC-002 — Application security verification level
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-SEC-002-01 | NFR-SEC-002 | none | ASVS Level 2 checklist, SAST, dependency scan and DAST show no open High/Critical at release | Security | Exploratory | Release candidate on staging; OWASP ZAP | 1. Run SAST and dependency audit in CI. 2. Run ZAP against staging. 3. Complete the ASVS L2 checklist. 4. External pentest before R1 go-live. | 0 open High/Critical; checklist complete with evidence | `iam_login` · `ord_submitGuestOrder` | P0 | S1 | To automate (security) | Staging |

### NFR-SEC-003 — Encryption in transit and at rest
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-SEC-003-01 | NFR-SEC-003 | none | TLS 1.2+ everywhere with HSTS; AES-256 at rest for DB, backups and object storage | Security | Negative | Staging endpoints; infrastructure config | 1. Scan endpoints with a TLS scanner, try TLS 1.1. 2. Inspect storage encryption settings. | TLS 1.1 refused; HSTS header present; encryption at rest enabled with AES-256 | `iam_getSession` | P0 | S1 | To automate (security) | Staging |

### NFR-SEC-004 — Secrets management
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-SEC-004-01 | NFR-SEC-004 | none | Secret scanning blocks a commit with a secret; vault rotation ≤ 90 days | Security | Negative | CI pipeline; a test branch with a fake token pattern | 1. Push the fake secret. 2. Check the vault rotation report. | Pipeline fails at the secret-scan step; all secrets rotated within 90 days | UI-only | P0 | S1 | To automate (security) | CI |

### NFR-SEC-005 — Credential storage
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-SEC-005-01 | NFR-SEC-005 | none | Passwords and PINs are hashed with Argon2id at the configured parameters | Unit | Positive | Hash function module | 1. Hash a password and a PIN. 2. Decode the parameters. | Argon2id, memory ≥ 19 MiB, iterations ≥ 2 (or bcrypt ≥ 12); tokens ≥ 128 bits of randomness | `iam_setOwnPin` · `iam_changePassword` | P0 | S1 | To automate (unit) | CI |

### NFR-SEC-006 — Abuse/rate limiting
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-SEC-006-01 | NFR-SEC-006 | none | Public endpoint limits: QR submit 10/min/session, service requests 6/min/session, login 10/min/IP | Security | Boundary | Guest session; one IP | 1. Submit 11 QR orders in a minute. 2. Raise 7 service requests. 3. Attempt 11 logins. | The 11th, 7th and 11th calls return 429 `RATE_LIMITED` with `Retry-After` | `ord_submitGuestOrder` · `ord_raiseGuestServiceRequest` · `iam_login` | P0 | S2 | To automate (security) | CI |

### NFR-SEC-007 — Secure context on the branch LAN
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-SEC-007-01 | NFR-SEC-007 | none | The agent refuses plain HTTP/WS; its certificate is publicly trusted and renewed ≥ 14 days before expiry | Security | Negative | Hardware lab agent | 1. Connect over http and ws. 2. Inspect the certificate chain. 3. Advance to 15 days before expiry. | Step 1 refused; step 2 valid for the agent hostname from a public CA; step 3 renewal requested | `syn_requestAgentCertificate` · `syn_getAgentCertificate` | P0 | S1 | To automate (security) | Hardware lab |
| TC-NFR-SEC-007-02 | NFR-SEC-007 | none | A router with DNS-rebinding protection is detected and the LNA permission is granted at pairing | Hardware | Negative | Consumer router with rebinding protection on | 1. Run the site-survey probe. 2. Pair a POS and accept the local-network prompt. 3. Reset site data and retry. | Probe reports the rebinding block; pairing grants LNA; re-grant flow works after reset | `org_pairDevice` | P0 | S1 | Manual by design | Hardware lab |

### NFR-SEC-008 — Edge-agent key custody
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-SEC-008-01 | NFR-SEC-008 | none | The agent sends only a CSR; the private key never leaves the appliance | Security | Negative | Hardware lab agent; API request capture; CSR with a foreign hostname prepared | 1. Request the agent certificate and capture the traffic. 2. Submit the foreign-hostname CSR. 3. Scan agent backups, support bundles and logs for private-key material. | Step 1: only a CSR is sent, the certificate returns; step 2: 422 `AGENT_CSR_INVALID`; step 3: 0 private keys found | `syn_requestAgentCertificate` · `syn_getAgentCertificate` | P0 | S1 | To automate (security) | Hardware lab |
| TC-NFR-SEC-008-02 | NFR-SEC-008 | none | A replaced appliance gets a new key pair | Security | Positive | Agent A replaced by agent B for the same branch | 1. Pair B and request its certificate. 2. Compare public keys of A and B. | Public keys differ; A's certificate no longer accepted after revocation | `syn_requestAgentCertificate` · `org_revokeDevice` | P0 | S2 | Manual by design | Hardware lab |

### NFR-PRIV-001 — Personal-data minimization and purpose limitation
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-PRIV-001-01 | NFR-PRIV-001 | none | Phones are masked without `customers.profile.view_pii` and no PII appears in logs | Security | Negative | Customer profile; log scanner with phone/email patterns | 1. View the profile as CASHIER. 2. Run a day script and scan logs. | Phone masked; 0 PII matches in logs | `cus_getCustomer` | P0 | S1 | To automate (security) | CI |
| TC-NFR-PRIV-001-02 | NFR-PRIV-001 | none | The privacy notice is offered in BN and EN at every place personal data is collected (CR-007) | UAT | Positive | `fx-pilot`; tenant privacy notice in BN and EN [Pending G-LEGAL wording] | 1. Open a QR checkout. 2. Take a takeaway order with a name and phone at the POS. 3. Open a staff invitation link. | Step 1: footer link on every QR page (FR-QR-002 AC-5); step 2: the notice line is printed on the token slip; step 3: the invitation page links the notice; all in the selected language | UI-only | P1 | S3 | Manual by design | Test |

### NFR-PRIV-002 — Data subject requests (access/deletion)
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-PRIV-002-01 | NFR-PRIV-002 | none | Access and deletion requests are completed within 30 days with financial records kept | UAT | Boundary | Two requests in the pilot tenant | 1. Process both with the R1 manual tools. | Both completed ≤ 30 days; PII anonymized; invoices intact | `cus_executeErasure` · `cus_executeExport` | P0 | S2 | Manual by design | Pilot |

### NFR-PRIV-003 — Data classification tags
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-PRIV-003-01 | NFR-PRIV-003 | none | CI fails when a migration adds a table without a data-class tag | Contract | Negative | Test migration adding an untagged table | 1. Run the migration check. | Check fails naming the table; tagged tables pass | UI-only | P0 | S2 | To automate (contract) | CI |

### NFR-AUD-001 — Retention of financial and audit records
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-AUD-001-01 | NFR-AUD-001 | none | Financial and audit records cannot be deleted in R1; retention can only be raised | Security | Negative | Role `app_runtime`; retention settings 6 years | 1. DELETE and TRUNCATE an invoice and an audit row as app_runtime. 2. Set `retention.financial_years` to 5. | Step 1 rejected by grants and triggers; step 2: 400 `VALIDATION_FAILED` (upward only) | `aud_getRetentionPolicy` · `cfg_setTenantSetting` | P0 | S1 | To automate (security) | CI |

### NFR-OBS-001 — Logs, metrics, traces with tenant/branch/device correlation
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-OBS-001-01 | NFR-OBS-001 | none | Every request and event carries a trace id plus tenant, branch and device ids | Integration | Positive | Staging; sampling audit script | 1. Run the day script. 2. Sample 1,000 log lines and 200 traces. | 100 % carry trace, tenant, branch and device ids; JSON structure; PII redacted | `ord_submitOrder` | P0 | S3 | To automate (integration) | Staging |

### NFR-OBS-002 — Alerting on business-critical failures
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-OBS-002-01 | NFR-OBS-002 | none | Critical alerts reach on-call within 5 minutes | Integration | Positive | Staging; on-call test channel | 1. Inject 3 % API errors for 5 min. 2. Stall the outbox for 70 s. 3. Take the edge agent offline in trading hours. | Each alert delivered ≤ 5 min; agent-offline also visible to the tenant | `org.device.went_offline` · `sync.replay.stalled` | P0 | S2 | To automate (integration) | Staging |

### NFR-DR-001 — Recovery point / recovery time objectives
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-DR-001-01 | NFR-DR-001 | none | Point-in-time recovery loses ≤ 5 min of data; full recovery ≤ 4 h; branches continue offline | UAT | Boundary | Isolated restore environment; continuous WAL archiving | 1. Write orders continuously. 2. Simulate regional loss. 3. Restore to the latest point. | Data loss ≤ 5 min; service restored ≤ 4 h; branches keep trading offline and resync | `syn_uploadCommands` | P0 | S1 | Manual by design | Staging |
| TC-NFR-DR-001-02 | NFR-DR-001 | none | Region loss: restore in the DR region from replicated automated backups loses ≤ 5 min (CR-007) | UAT | Boundary | Staging with cross-region automated-backup replication on; DR region account | 1. Write orders continuously. 2. Stop using the primary region. 3. Restore the latest replicated point in the DR region and point the stack at it. | Replication lag stayed ≤ 5 min; restored data loss ≤ 5 min; service restored ≤ 4 h; branches resync their outboxes | `syn_uploadCommands` | P0 | S1 | Manual by design | Staging |

### NFR-DR-002 — Restore drills
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-DR-002-01 | NFR-DR-002 | none | A quarterly restore drill is executed and documented with measured RTO | UAT | Positive | Drill runbook (D-09) | 1. Restore the latest production backup into an isolated environment. 2. Run smoke checks. | Drill report with measured RTO and issues found | UI-only | P0 | S2 | Manual by design | Staging |

### NFR-A11Y-001 — Accessibility level of customer-facing UIs
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-A11Y-001-01 | NFR-A11Y-001 | none | QR screens pass axe WCAG 2.2 AA with no serious or critical violations | Accessibility | Positive | QR flow in EN and BN at 200 % zoom | 1. Run axe on every QR screen. 2. Keyboard and screen-reader pass. | 0 serious/critical violations; layouts survive 200 % zoom; `lang` switches between en and bn | `cat_getGuestMenu` | P0 | S2 | To automate (a11y) | CI |
| TC-NFR-A11Y-001-02 | NFR-A11Y-001 | none | Staff UIs meet contrast and target size; KDS states never use colour alone | Accessibility | Boundary | POS, waiter and KDS screens | 1. Run contrast and target-size audits. 2. Inspect KDS states in greyscale. | Text ≥ 4.5:1, UI ≥ 3:1; targets ≥ 44 px (POS 48 px); every state has text or icon | UI-only | P0 | S3 | To automate (a11y) | CI |

### NFR-L10N-001 — Bangla and English across customer and staff UIs
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-L10N-001-01 | NFR-L10N-001 | none | No missing translations in customer and POS/waiter/KDS UIs; printed documents in both languages | Localization | Positive | Message catalogs en, bn; pseudo-locale build | 1. Run the missing-translation check. 2. Render receipt, KOT and invoice in BN. | 0 missing keys; BN documents render through the agent raster | UI-only | P0 | S2 | To automate (l10n) | CI |

### NFR-L10N-002 — Currency, number, date and time formatting
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-L10N-002-01 | NFR-L10N-002 | none | BDT with ৳, grouping option, Asia/Dhaka dates, 12/24 h, optional Bengali numerals; business day uses branch time | Unit | Equivalence | Amounts 125000.00, 0.50; timestamp 2026-12-21T20:30Z | 1. Format with each setting combination. | ৳1,25,000 or ৳125,000 per setting; time shown as 02:30 (next day, Dhaka); Bengali digits when enabled; business day derived from branch time | UI-only | P0 | S3 | To automate (unit) | CI |

### NFR-L10N-003 — Bangla prints legibly on supported receipt/KOT printers
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-L10N-003-01 | NFR-L10N-003 | none | Bangla receipts, Mushak 6.3 and KOTs are rasterised and legible on every supported printer; 30-line receipt ≤ 2 s p95 | Hardware | Boundary | Hardware lab printers (Epson-class and Xprinter/Rongta-class, 80 mm, LAN) | 1. Print the BN test set (conjuncts, mixed EN/BN) 20 times on each printer. | Legible on every model (visual regression on the rendered image); p95 ≤ 2 s per 30-line receipt | `kit_pullPrintJobs` · `kit_reportPrintJob` | P0 | S2 | Manual by design | Hardware lab |

### NFR-COMP-001 — Supported browsers, OS and devices
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-COMP-001-01 | NFR-COMP-001 | none | Smoke suites pass on every R1 platform in the support matrix | Hardware | Equivalence | POS AIO (Chrome, Edge), Android 12+ phone, KDS tablet, QR browsers (Chrome Android, Samsung Internet, Safari iOS 16+), admin desktop browsers, agent on Ubuntu LTS | 1. Run each app's smoke suite on each platform. | All pass; unsupported platforms show a clear notice | UI-only | P0 | S2 | To automate (e2e) | Hardware lab |

### NFR-USAB-001 — POS speed and learnability
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-USAB-001-01 | NFR-USAB-001 | none | ≤ 3 taps per simple item; 3-item takeaway with cash ≤ 30 s; new cashier productive after ≤ 1 h training | UAT | Boundary | 5 pilot cashiers, 2 of them new | 1. Moderated test: 10 takeaway orders each. 2. New cashiers train 1 h, then perform the standard task list unassisted. | Median ≤ 30 s per order; simple items ≤ 3 taps; new cashiers complete tasks unassisted | `ord_submitOrder` · `pay_recordPayment` | P0 | S2 | Manual by design | Pilot |

### NFR-MAINT-001 — Automated test coverage of domain logic
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-MAINT-001-01 | NFR-MAINT-001 | none | Coverage gate: ≥ 80 % lines in domain/application layers, 100 % branch coverage of calculator, state machines and permission policies | Unit | Boundary | CI coverage report | 1. Run the suite with coverage. 2. Run shared calculator vectors on server and browser builds. | Gate passes; vectors give identical results on both builds | UI-only | P0 | S2 | To automate (unit) | CI |

### NFR-MAINT-002 — Enforced module boundaries
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-MAINT-002-01 | NFR-MAINT-002 | none | A cross-context import or cross-schema write fails CI | Contract | Negative | Test branch importing the billing repository from ordering | 1. Run dependency-rule lint and architecture tests. | CI fails naming the violation | UI-only | P0 | S2 | To automate (contract) | CI |

### NFR-UPG-001 — Zero-downtime deployments
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-UPG-001-01 | NFR-UPG-001 | none | A rolling deploy with an expand migration under load causes no failed requests; realtime reconnects ≤ 10 s | Performance | Positive | Staging under k6 load | 1. Deploy release N+1 with an expand-only migration. | 0 failed requests attributable to the deploy; realtime clients reconnect ≤ 10 s | `ord_submitOrder` | P0 | S1 | To automate (perf) | Staging |
| TC-NFR-UPG-001-02 | NFR-UPG-001 | EC-026 | A failed deployment or migration rolls back automatically; devices keep working | Integration | Negative | Staging; release with a migration that fails mid-way | 1. Deploy. 2. Observe rollback. 3. Keep POS traffic running. | Automatic rollback to N; migration backward compatible; devices see no errors beyond retries | `ord_submitOrder` · `syn_uploadCommands` | P0 | S1 | To automate (integration) | Staging |

### NFR-UPG-002 — Backward compatibility window for device apps and offline clients
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-NFR-UPG-002-01 | NFR-UPG-002 | EC-026 | N-1 device apps work for ≥ 30 days; below minimum the server returns 426 but an offline outbox can still upload | Contract | Boundary | Server at version N; devices at N-1 and N-2 with queued commands | 1. N-1 submits orders. 2. N-2 submits an order online. 3. N-2 uploads its outbox. | Step 1 accepted; step 2: 426 `UPGRADE_REQUIRED`; step 3 accepted | `ord_submitOrder` · `syn_uploadCommands` | P0 | S1 | To automate (contract) | CI |
