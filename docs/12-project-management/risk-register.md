# Risk Register

> Status: Baseline v1.0 · Lifecycle stage: 3 — Approve (reviewed 2026-12-21) · Related: [open-questions](open-questions.md), [roadmap-and-releases](roadmap-and-releases.md), [delivery-lifecycle](delivery-lifecycle.md), [change-control](change-control.md)

Risks and assumptions raised while preparing the baseline. **Score = Likelihood × Impact** (H=3, M=2, L=1): 6–9 High, 3–4 Medium, 1–2 Low. Risk IDs were allocated in ranges per documentation area (numbering not contiguous). Several entries describe the same underlying risk from different angles; they are grouped under a **theme** and should be managed together. Review this register at every lifecycle gate (stage 3 *Approve*, stage 8 *Verify*, stage 9 *Deploy*) and at least once per iteration.

## Summary

| Band | Count |
|---|---|
| 🔴 High (6–9) | 21 |
| 🟠 Medium (3–4) | 36 |
| 🟢 Low (1–2) | 13 |
| **Total** | 70 |

## Risk themes

| Theme | Risk IDs | Highest score |
|---|---|---|
| Branch outages exceed offline design | R-001, R-105, R-150, R-306, R-360 | 6 |
| Bangladesh tax/fiscal rules | R-107, R-151, R-203, R-250, R-500, R-502, R-503 | 9 |
| Bangla printing on thermal printers | R-106, R-153, R-200 | 6 |
| Pilot validation of assumptions | R-101, R-103, R-104, R-102, R-506 | 4 |
| Hosting, latency & data residency | R-307, R-354, R-355, R-361, R-501 | 6 |
| Branch LAN & browser constraints | R-504, R-505 | 4 |
| Estimates & timeline | R-403, R-405, R-300 | 6 |

## Register (sorted by score)

| ID | Risk | L | I | Score | Band | Mitigation | Owner | Theme | Raised in | Status |
|---|---|---|---|---|---|---|---|---|---|---|
| R-107 | Frequent VAT rule changes → non-compliance | H | H | 9 | 🔴 High | effective-dated tax config; advisor review each budget | PO + Tax advisor | Bangladesh tax/fiscal rules | Fork A (analysis, business domain, UI/UX) | Open |
| R-001 | Branch LAN/power also fails (not only internet) → offline LAN mode unavailable | M | H | 6 | 🔴 High | UPS for router + edge agent host; DEVICE_ONLY mode; paper fallback runbook | PO + DevOps | Branch outages exceed offline design | Main thread | Open |
| R-105 | Outages worse than assumed | M | H | 6 | 🔴 High | conservative NFR-OFF-001; UPS requirement | Architect | Branch outages exceed offline design | Fork A (analysis, business domain, UI/UX) | Open |
| R-106 | Thermal printers lack Bengali fonts | H | M | 6 | 🔴 High | bitmap rendering in edge agent; compat list | Integration engineer | Bangla printing on thermal printers | Fork A (analysis, business domain, UI/UX) | Open |
| R-150 | Outages exceed default offline window | M | H | 6 | 🔴 High | UPS; configurable max offline; manager extension | Branch manager/Tech lead | Branch outages exceed offline design | Fork B1 (requirements part 1) | Open |
| R-151 | BD tax rules misconfigured | M | H | 6 | 🔴 High | effective-dated rates as data; advisor sign-off; test vectors | Accountant/PO | Bangladesh tax/fiscal rules | Fork B1 (requirements part 1) | Open |
| R-200 | Bangla on ESC/POS printers (no glyphs) | H | M | 6 | 🔴 High | raster rendering in edge agent; certified printers | Tech lead | Bangla printing on thermal printers | Fork B2 (requirements part 2) | Open |
| R-201 | Gateway callback loss/duplication → financial mismatch | M | H | 6 | 🔴 High | inbox dedupe, reconciliation job, never trust redirects | Backend lead | — | Fork B2 (requirements part 2) | Open |
| R-203 | NBR invoice/fiscal requirements unclear/changing | M | H | 6 | 🔴 High | early tax advisor; versioned templates; fiscal adapter port. **2026-12-21:** Decided defaults recorded (Q-007/113/115/116); EFD adapter slot; G-TAX before go-live | PM | Bangladesh tax/fiscal rules | Fork B2 (requirements part 2) | Open |
| R-204 | Split/merge rounding non-reconciling totals | M | H | 6 | 🔴 High | single shared calculator; remainder rule; property tests | Backend lead | — | Fork B2 (requirements part 2) | Open |
| R-300 | Small team assumption vs scope | M | H | 6 | 🔴 High | modular monolith, monorepo, strict release slicing | PM | Estimates & timeline | Fork D1 (architecture) | Open |
| R-306 | Agent + cloud both down → no kitchen flow | M | H | 6 | 🔴 High | paper-ticket SOP, UPS, backup 4G | Branch manager | Branch outages exceed offline design | Fork D1 (architecture) | Open |
| R-355 | Data residency rules change forcing migration | M | H | 6 | 🔴 High | IaC; portable components; data classification | PO + Legal | Hosting, latency & data residency | Fork D2 (tech stack + ADRs) | Open |
| R-361 | Assumption: PDPO 18-month transition ends ~May 2027 near R1 pilot | M | H | 6 | 🔴 High | early legal review Q-351 | Legal | Hosting, latency & data residency | Fork D2 (tech stack + ADRs) | Open |
| R-402 | Pilot client UAT availability insufficient | M | H | 6 | 🔴 High | book UAT early; scripted from workflows | PO | — | Fork E | Open |
| R-404 | Pilot hardware procurement/install delays go-live | M | H | 6 | 🔴 High | shortlist Phase 2; order early | PO + DevOps | — | Fork E | Open |
| R-405 | T-shirt estimates wrong before data model/API | H | M | 6 | 🔴 High | re-estimate after detailed design | Tech lead | Estimates & timeline | Fork E | Closed — re-estimated in D-12 (APR-009) |
| R-500 | G-TAX sign-off late or contradicts the default tax answers (rate, service-charge base, Mushak template, numbering) | M | H | 6 | 🔴 High | defaults are effective-dated configuration; book VAT consultant in pilot discovery weeks 1–2; golden fixtures rerun on change | PO + Tax advisor | Bangladesh tax/fiscal rules | Stage 3 decisions (main thread, CR-001) | Open |
| R-507 | Any host on the branch LAN can send raw ESC/POS commands to printers, including a cash-drawer kick (THR-KIT-01) | M | H | 6 | 🔴 High | guest Wi-Fi isolated from printers, drawer and agent as a G-SITE condition (CR-C49); drawer-open audit vs sales | Tech lead + pilot client | — | Wave C threat model (D-11, APR-009) | Open |
| R-508 | Cached PIN verifiers on a stolen device guessed offline; cracked manager PIN reused on another device (THR-DEV-05) | M | H | 6 | 🔴 High | remote revoke; forced PIN reset for users cached on a revoked device; manager PIN ≥ 6 digits (CR-C48); device disk encryption | Tech lead | — | Wave C threat model (D-11, APR-009) | Open |
| R-511 | Owner accounts without MFA (THR-AUTH-01, THR-ADM-01) | M | H | 6 | 🔴 High | owner MFA brought into R1 (CR-C51, FR-IAM-009) | Tech lead | — | Wave C threat model (D-11, APR-009) | Mitigated — owner and org-admin MFA in R1 (CR-007) |
| R-002 | Payment gateway merchant onboarding/certification lead times delay R2 | M | M | 4 | 🟠 Medium | Start merchant onboarding during R1; manual MFS in R1 | PO | — | Main thread | Open |
| R-101 | Assumed casual-dining profile differs from pilot | M | M | 4 | 🟠 Medium | Q-103 discovery | BA | Pilot validation of assumptions | Fork A (analysis, business domain, UI/UX) | Open |
| R-103 | Assumed pain points/practices | M | M | 4 | 🟠 Medium | Q-109 interviews | BA | Pilot validation of assumptions | Fork A (analysis, business domain, UI/UX) | Open |
| R-104 | Payment mix differs from cash-dominant assumption | M | M | 4 | 🟠 Medium | validate; adapter framework | PO | Pilot validation of assumptions | Fork A (analysis, business domain, UI/UX) | Open |
| R-108 | Bangla strings break dense touch layouts | M | M | 4 | 🟠 Medium | test every screen with real Bangla | UI/UX | — | Fork A (analysis, business domain, UI/UX) | Open |
| R-152 | Offline replay conflicts backlog delays day close | M | M | 4 | 🟠 Medium | conflict classes w/ defaults; only some block day close; dashboard | Branch manager | — | Fork B1 (requirements part 1) | Open |
| R-153 | Thermal printers can't render Bangla | M | M | 4 | 🟠 Medium | raster fallback; validate pilot printers early | Tech lead | Bangla printing on thermal printers | Fork B1 (requirements part 1) | Open |
| R-154 | Shared/weak PINs misattribute actions | M | M | 4 | 🟠 Medium | lockout, auto-lock, device binding, audit review | Branch manager | — | Fork B1 (requirements part 1) | Open |
| R-202 | Manual MFS TrxID fraud/typos | M | M | 4 | 🟠 Medium | unique TrxID, unverified flag, statement reconciliation | PO | — | Fork B2 (requirements part 2) | Open |
| R-205 | QR abuse (remote/prank orders) | M | M | 4 | 🟠 Medium | session tokens, value caps, approval, rate limits | Security | — | Fork B2 (requirements part 2) | Open |
| R-206 | Android POS built-in printers unreachable via edge agent | M | M | 4 | 🟠 Medium | decide via Q-215; native shell adapter | Architect | — | Fork B2 (requirements part 2) | Open |
| R-207 | Report definitions disputed by accountants | M | M | 4 | 🟠 Medium | published versioned definitions validated pre go-live (Q-221) | BA | — | Fork B2 (requirements part 2) | Open |
| R-251 | R2 gateways lack void/refund APIs | M | M | 4 | 🟠 Medium | manual refund with external reference + reconciliation report | Integration lead | — | Fork C (domain + workflows) | Open |
| R-304 | Socket count estimate wrong | M | M | 4 | 🟠 Medium | load test before R2 | Tech lead | — | Fork D1 (architecture) | Open |
| R-308 | Deploy freeze windows wrong/ignored | M | M | 4 | 🟠 Medium | CI gate on deploy schedule | DevOps | — | Fork D1 (architecture) | Open |
| R-309 | Capacity assumptions wrong | M | M | 4 | 🟠 Medium | revisit with metrics; scaling path | Architect | — | Fork D1 (architecture) | Open |
| R-350 | Drizzle 1.0 RC API churn | M | M | 4 | 🟠 Medium | pin; repository encapsulation; ADR-004 review trigger | Tech lead | — | Fork D2 (tech stack + ADRs) | Open |
| R-351 | Next 16 static export/SW incompatibility breaks offline apps | M | M | 4 | 🟠 Medium | ADR-006 spike; Vite fallback | Frontend lead | — | Fork D2 (tech stack + ADRs) | Open |
| R-354 | Latency BD→Singapore/Mumbai degrades QR/online/admin | M | M | 4 | 🟠 Medium | CDN; edge agent LAN for staff; latency study | Tech lead | Hosting, latency & data residency | Fork D2 (tech stack + ADRs) | Open |
| R-356 | Edge agent support burden (installs, AV false positives, OS updates) | M | M | 4 | 🟠 Medium | signed single-file builds; staged auto-update + rollback; health dashboard | DevOps | — | Fork D2 (tech stack + ADRs) | Open |
| R-358 | Noisy neighbor in shared DB | M | M | 4 | 🟠 Medium | tenant-leading indexes; partitioning; replica; per-tenant rate limits | DB architect | — | Fork D2 (tech stack + ADRs) | Open |
| R-360 | Assumption: outages frequent enough to justify edge agent | M | M | 4 | 🟠 Medium | validate with pilot outage logs | PO | Branch outages exceed offline design | Fork D2 (tech stack + ADRs) | Open |
| R-401 | CI PR time >15 min as Testcontainers suites grow | M | M | 4 | 🟠 Medium | parallelize; affected-module runs | DevOps | — | Fork E | Open |
| R-403 | Indicative timeline mistaken for commitment | M | M | 4 | 🟠 Medium | re-estimate in Phase 2; label illustrative | Tech lead | Estimates & timeline | Fork E | Open |
| R-503 | Pilot site already operates an NBR-issued EFD | M | M | 4 | 🟠 Medium | run EFD in parallel (cashier dual entry) during pilot; EFD adapter integration in R2 | PO | Bangladesh tax/fiscal rules | Stage 3 decisions (main thread, CR-001) | Open |
| R-504 | Pilot router blocks public DNS answers pointing to private IPs (DNS-rebinding protection) | M | M | 4 | 🟠 Medium | site survey check (G-SITE); router DNS exception or local DNS override; documented in install checklist | Tech lead | Branch LAN & browser constraints | Stage 3 decisions (main thread, CR-001) | Open |
| R-505 | Chrome Local Network Access permission denied or reset on a device | M | M | 4 | 🟠 Medium | grant during pairing; health check shows LNA state; managed-device policy where available | Tech lead | Branch LAN & browser constraints | Stage 3 decisions (main thread, CR-001) | Open |
| R-506 | Real pilot profile differs from the reference profile (size, devices, payment mix) | M | M | 4 | 🟠 Medium | pilot discovery (Q-109) replaces the profile via change control before Phase 2 capacity and hardware sign-off | PO | Pilot validation of assumptions | Stage 3 decisions (main thread, CR-001) | Open |
| R-509 | Volumetric flood of the public QR pages (THR-QR-12) | M | M | 4 | 🟠 Medium | CDN/WAF rate rules; static menu caching; depends on the hosting provider | DevOps | — | Wave C threat model (D-11, APR-009) | Open |
| R-513 | Card approval codes keyed in from a non-integrated terminal are wrong or fabricated (THR-PAY-02) | M | M | 4 | 🟠 Medium | day-close reconciliation against terminal settlement; integrated terminals in R2 (Q-318) | PO | — | Wave C threat model (D-11, APR-009) | Open |
| R-250 | Gapless invoice numbering vs offline issuance | L | H | 3 | 🟠 Medium | provisional/edge-allocated ranges validated with NBR (Q-267). **2026-12-21:** Decided: per-register invoice series (Q-116); confirmation at G-TAX; fallback R-502 | Tech lead + Tax advisor | Bangladesh tax/fiscal rules | Fork C (domain + workflows) | Open |
| R-353 | RLS misconfig / pooled connection leak → cross-tenant exposure | L | H | 3 | 🟠 Medium | SET LOCAL; non-bypass role; isolation tests; pen test | Security | — | Fork D2 (tech stack + ADRs) | Open |
| R-501 | G-LEGAL requires BD-local storage for some personal-data class | L | H | 3 | 🟠 Medium | data-classification tags (NFR-PRIV-003); ADR-015 option D kept ready; IaC | PO + Legal | Hosting, latency & data residency | Stage 3 decisions (main thread, CR-001) | Open |
| R-510 | Physical takeover of the edge-agent box (THR-SYN-06) | L | H | 3 | 🟠 Medium | LUKS2 + TPM disk encryption (APR-009); sealed enclosure; revoke and swap runbook | DevOps | — | Wave C threat model (D-11, APR-009) | Open |
| R-512 | Platform support account takeover or over-broad support grants (THR-SUP-01, THR-SUP-02) | L | H | 3 | 🟠 Medium | platform MFA (CR-003); step-up MFA to enter a grant (CR-C50); grants visible to the tenant in audit | Tech lead | — | Wave C threat model (D-11, APR-009) | Open |
| R-514 | Region loss loses the last minutes of cloud data (RPO ≤ 5 min needs cross-region copy) | L | H | 3 | 🟠 Medium | cross-region automated-backup replication approved at APR-009 (CR-C47); region-failover runbook | DevOps | — | Wave C threat model (D-11, APR-009) | Mitigated — cross-region backup replication approved (APR-009) |
| R-100 | Outfit font may not load (next/font var not wired in globals.css) | M | L | 2 | 🟢 Low | verify in browser; use var(--font-outfit) | Frontend lead | — | Fork A (analysis, business domain, UI/UX) | Open |
| R-252 | Seats rarely assigned → weak split-by-seat | M | L | 2 | 🟢 Low | equal-share/manual assign for unseated items | UX lead | — | Fork C (domain + workflows) | Open |
| R-301 | Telemetry PII retention | L | M | 2 | 🟢 Low | scrubbing; 30–90 day retention | Tech lead | — | Fork D1 (architecture) | Open |
| R-302 | Default UI locale bn wrong choice | M | L | 2 | 🟢 Low | configurable; confirm with pilot | PO | — | Fork D1 (architecture) | Open |
| R-305 | Local store >50 MB | L | M | 2 | 🟢 Low | separate image cache; measure | Frontend lead | — | Fork D1 (architecture) | Open |
| R-307 | Region latency higher than assumed | L | M | 2 | 🟢 Low | measure during pilot; CDN | DevOps | Hosting, latency & data residency | Fork D1 (architecture) | Open |
| R-310 | Monthly cost estimate unvalidated | M | L | 2 | 🟢 Low | verify provider pricing before ADR-015 | Tech lead | — | Fork D1 (architecture) | Open |
| R-352 | NestJS 12 ESM ecosystem readiness | M | L | 2 | 🟢 Low | audit at kickoff; pin | Backend lead | — | Fork D2 (tech stack + ADRs) | Open |
| R-357 | BullMQ/Socket.IO adapter incompatibility with managed Valkey | L | M | 2 | 🟢 Low | verify at kickoff; fallback Redis OSS 7.2 | Backend lead | — | Fork D2 (tech stack + ADRs) | Open |
| R-502 | Tax advisor rejects per-register invoice series | L | M | 2 | 🟢 Low | fallback: edge agent as single branch-series issuer (config switch, designed in ADR-007) | Tech lead + Tax advisor | Bangladesh tax/fiscal rules | Stage 3 decisions (main thread, CR-001) | Open |
| R-102 | Assumed stakeholder/approval structure | L | L | 1 | 🟢 Low | confirm approvers | PO | Pilot validation of assumptions | Fork A (analysis, business domain, UI/UX) | Open |
| R-303 | Offline devices learn tenant suspension late | L | L | 1 | 🟢 Low | bounded by max offline duration | Architect | — | Fork D1 (architecture) | Open |
| R-359 | Assumption: TS hiring easier than .NET/Go | L | L | 1 | 🟢 Low | record only (D2 confirmed) | PO | — | Fork D2 (tech stack + ADRs) | Open |

## Review log

| Date | Reviewed by | Changes |
|---|---|---|
| 2026-12-21 | Documentation baseline (draft) | Register created from all documentation areas |
| 2026-12-21 | Stage 3 — Approve (CR-001) | Added R-500..R-506 from the stage 3 decisions; re-scored R-203 and R-250 after Q-007/Q-113/Q-115/Q-116 were decided |
