# ADR-015 — Cloud hosting region near Bangladesh

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [ADR index](README.md) · [deployment-and-infrastructure](../07-architecture/deployment-and-infrastructure.md) · [bangladesh-context](../03-business-domain/bangladesh-context.md) · [tech-stack](../08-tech-stack/tech-stack.md)

| Field | Value |
|---|---|
| Status | **Accepted — conditional on G-LEGAL** (Baseline v1.0, 2026-12-21). Provider decided [Confirmed Q-350]; legal sign-off on PDPO 2025 transfer conditions is a pre-go-live gate [Confirmed Q-351 · G-LEGAL] |
| Date | 2026-12-21 |
| Deciders | Product owner (APR-002), Tech lead; Legal counsel at G-LEGAL |

## Context
D1 (Bangladesh first) puts nearly all users in Bangladesh. As of 2026 **no major hyperscaler (AWS, Google Cloud, Azure) runs a cloud region in Bangladesh**, and traffic to them usually goes via Singapore or India over submarine cables [Verify against provider region lists] ([Zenlayer Dhaka](https://www.zenlayer.com/global/locations/dhaka), [Inflect Bangladesh](https://inflect.com/datacenters/bangladesh)).

Bangladesh enacted the **Personal Data Protection Ordinance 2025** (gazetted November 2025). It has an 18-month transition period. The government states there is **no blanket data-localisation mandate**, but commentators point to localisation obligations for "restricted" personal data and Critical Information Infrastructure, and to conditions on cross-border transfer [Verify the gazetted text] ([The Financial Express](https://thefinancialexpress.com.bd/national/no-mandatory-data-localisation-in-final-pdpo), [The Daily Star](https://www.thedailystar.net/tech-startup/news/bangladeshs-personal-data-protection-ordinance-2025-key-takeaways-4015401), [Dhaka Tribune](https://www.dhakatribune.com/amp/bangladesh/393590/bangladesh-government-approves-personal-data)). Our customer data (phone numbers, order history) is personal data. Whether any of it is "restricted" is confirmed by legal counsel at G-LEGAL; until then R1 minimizes personal data and proceeds with cross-border hosting [Confirmed Q-351 · G-LEGAL]. If the transition period runs 18 months from November 2025, it ends around **May 2027**, close to the R1 pilot [Assumption R-361].

## Decision drivers
NFR-PERF-001/002/003 · NFR-AVL-001 · NFR-DR-001 · NFR-PRIV-001 · NFR-SEC-003 · D1 · D3 (edge agent hides WAN latency for operations) · cost.

## Considered options
| Option | Pros | Cons |
|---|---|---|
| **A. Hyperscaler, Singapore region** (e.g. AWS ap-southeast-1 / GCP asia-southeast1) | Mature managed Postgres, Valkey, containers and secrets; many services; good connectivity to BD | Data leaves BD (PDPO cross-border rules apply); WAN latency ~tens of ms [Verify by measurement] |
| **B. Hyperscaler, Mumbai region** (e.g. AWS ap-south-1 / GCP asia-south1) | Geographically closer; similar services | Latency is not always better because of routing [Verify]; same cross-border question |
| C. Bangladesh local data centre / local cloud | Data stays in BD; lowest latency | Fewer managed services (DB HA, queues, secrets); more ops burden; maturity varies by vendor [Verify] |
| D. Hybrid: core in a hyperscaler region + BD-local storage for any "restricted" data class | Satisfies a narrow localisation rule if needed | Complexity; only worth it if the legal review requires it |

## Decision
**Accepted: option A on AWS: primary region Singapore (ap-southeast-1), cross-region backups in Mumbai (ap-south-1)** [Confirmed Q-350]:
- RDS for PostgreSQL Multi-AZ, ElastiCache for Valkey, ECS on Fargate (api, worker, admin, storefront), S3, Secrets Manager + KMS, all in Terraform/OpenTofu.
- CDN: Cloudflare (Dhaka PoP [Verify]) in front of storefront, QR and static assets.
- A week-long latency study from Dhaka, Chattogram and Sylhet ISPs and mobile networks runs before go-live. If Mumbai is clearly faster, the regions are swapped (cheap, because everything is IaC).
- **Cross-border safeguards** [Confirmed Q-351 · G-LEGAL]: R1 data minimization (QR guests anonymous; no customer accounts until R2; only optional name + phone for takeaway and optional buyer name/BIN on invoices), data-classification tags (NFR-PRIV-003), DPA template and privacy notice. Option **D** is kept ready if legal review requires local storage for some data classes (R-501). Legal sign-off is required before R1 go-live and again before R2 customer accounts; the end of the PDPO transition (~May 2027) triggers a review.

Design rules that keep the decision reversible:
1. All infrastructure as code (Terraform/OpenTofu), standard PostgreSQL, Valkey and S3-compatible APIs. No proprietary database or queue in the core path.
2. **Data classification** from day one: `public`, `internal`, `personal`, `financial`, `restricted?`. Tables are tagged by class so a future localisation obligation can be met by relocating specific stores ([security-architecture](../07-architecture/security-architecture.md)).
3. CDN in front of the storefront, QR and static assets (NFR-PERF-001).
4. Edge agent LAN mode means kitchen and POS operations do not depend on WAN latency ([ADR-007](ADR-007-offline-edge-agent.md)).
5. Backups go to a **second region** (e.g. the other of Singapore/Mumbai) for disaster recovery (NFR-DR-001), subject to the same legal review.

## Consequences
- **Positive:** mature managed services quickly; cost-effective; portable.
- **Negative:** cross-border data flows need a privacy notice, contracts (DPA) and possibly regulator registration [Verify]; WAN latency for QR and online customers.
- **Risks:** regulatory change forcing relocation (R-355); latency spikes from submarine cable faults (mitigated by edge agent for staff and CDN for customers).

## Verification / fitness functions
- Before acceptance: run a **latency study** from at least 3 BD ISPs and mobile networks to candidate regions (p50/p95 RTT, packet loss, one week). Record the results in this ADR.
- **Legal sign-off (G-LEGAL)** on PDPO 2025 applicability and transfer conditions (Q-351), recorded in the [approval-log](../12-project-management/approval-log.md) before R1 go-live.
- A DR drill restores into the backup region within NFR-DR-001 RTO.
- Synthetic monitoring from BD vantage points tracks NFR-PERF-001/002 in production.

## Related
[ADR-003](ADR-003-postgresql-multitenancy-rls.md) · [ADR-007](ADR-007-offline-edge-agent.md) · [deployment-and-infrastructure](../07-architecture/deployment-and-infrastructure.md) · [security-architecture](../07-architecture/security-architecture.md)
