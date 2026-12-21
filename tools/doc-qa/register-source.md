# Fork reports (for consolidation into open-questions.md / risk-register.md)

## Main thread
Q-001 | Confirm proposed business objectives/success targets (vision §6) | Sets acceptance of pilot | N | PO
Q-002 | Pilot size: branches, tables per branch, staff devices per branch | Capacity, hardware, licensing | Y | Pilot client
Q-003 | Does each pilot branch have LAN/Wi-Fi + router on UPS that survive internet outages? | Offline LAN mode depends on it | Y | Pilot client
Q-004 | Pilot printer models (ESC/POS network/USB?) | Edge agent print support | Y | Pilot client
Q-005 | Pilot device platforms (Android phones/tablets for waiter/KDS; Windows PC or Android POS) | App/PWA testing matrix | Y | Pilot client
Q-006 | R1 card payments via standalone bank terminal with manual reference — acceptable? | Payment scope R1 | Y | PO + client
Q-007 | Pilot VAT regime, rates & invoice format confirmed by tax advisor | Pricing/invoice correctness | Y | Tax advisor
Q-008 | Is EFD/SDC fiscal device legally required for pilot client? | FR-BIL-011 priority | Y | Tax advisor
Q-009 | Native apps needed? Re-evaluate in R3 | Distribution strategy | N | PO
Q-010 | Bangla UI copy review by native copywriter | UX quality | N | PO/Design
R-001 | Branch LAN/power also fails (not only internet) → offline LAN mode unavailable | M | H | UPS for router + edge agent host; DEVICE_ONLY mode; paper fallback runbook | PO + DevOps
R-002 | Payment gateway merchant onboarding/certification lead times delay R2 | M | M | Start merchant onboarding during R1; manual MFS in R1 | PO

## Fork E
Q-401 | Pilot hardware models (printers, tablets, kiosk) | hardware lab & tests EC-040/071 | Y | Pilot client + PO
Q-402 | Gateway sandboxes simulate duplicate/delayed/mismatched callbacks? | exactly-once tests may need simulators | N (R2) | Tech lead
Q-403 | QR order approval timeout escalation (minutes, to whom) | EC-029 defaults | N | PO
Q-404 | Business-day close with open orders: carry over vs must close | Day-close logic EC-019, FR-CSH-008 | Y | PO + client
Q-405 | Price change during open dine-in session: which price applies | FR-PRC-014, EC-012 | Y | PO
Q-406 | Incident-free pilot duration for R1 exit | R1 exit / R2 start | N | PO
Q-407 | Actual team size & composition | roadmap durations placeholder | N | PO
R-401 | CI PR time >15 min as Testcontainers suites grow | M | M | parallelize; affected-module runs | DevOps
R-402 | Pilot client UAT availability insufficient | M | H | book UAT early; scripted from workflows | PO
R-403 | Indicative timeline mistaken for commitment | M | M | re-estimate in Phase 2; label illustrative | Tech lead
R-404 | Pilot hardware procurement/install delays go-live | M | H | shortlist Phase 2; order early | PO + DevOps
R-405 | T-shirt estimates wrong before data model/API | H | M | re-estimate after detailed design | Tech lead
Notes: verify anchors ../README.md#7-how-to-review-this-baseline-stage-3--approve and bounded-contexts.md#5-module-boundary-rules-enforced-in-code-later. Gantt uses dateFormat X — check render.

## Fork D2 (tech stack + ADRs) — versions checked 2026-12-21: Node 26 active LTS; PG 18.6 (19 new); NestJS v12 (ESM, TS6?, Vitest); Next 16.5 (ref pins 16.2.9); Drizzle 1.0 RC; Valkey default; no hyperscaler BD region; BD PDPO 2025 gazetted Nov 2025.
Q-350 | Cloud provider choice (AWS/GCP/Azure/local BD DC) | managed services, cost, region; ADR-015 | Y | PO + Tech lead
Q-351 | PDPO 2025: is restaurant customer data "restricted"/cross-border conditions? | hosting region, DPA, privacy notice | Y | Legal counsel
Q-352 | Team familiarity Drizzle vs Prisma, NestJS 12 ESM, Next 16 | velocity; revisit ADR-004 | N | Tech lead
Q-353 | Edge agent host: main POS PC or dedicated mini-PC? Pilot routers single subnet, client isolation off? | agent reliability, LAN relay | Y | PO + pilot client
Q-354 | Budget for managed/SaaS ops (managed DB HA, Sentry SaaS vs self-host) | tooling/cost | N | PO
Q-356 | Pilot POS hardware OS/versions | agent packaging, PWA support, NFR-COMP-001 | Y | Pilot client
Q-357 | Secure context (HTTPS) on branch LAN for SW when served by edge agent (local CA, public domain DNS-01, …) | ADR-006/007 offline | Y | Tech lead + Security
Q-358 | Can VAT invoice numbers be issued offline legally, or central/EFD? | offline receipts vs legal invoices | Y | Tax advisor
Q-359 | BD VAT rounding & calculation-order rules, cash rounding | ADR-009 golden fixtures | Y | Tax advisor/accountant
Q-360 | Bengali font choice on POS/KDS hardware | ADR-014 | N | UI/UX lead
R-350 | Drizzle 1.0 RC API churn | M | M | pin; repository encapsulation; ADR-004 review trigger | Tech lead
R-351 | Next 16 static export/SW incompatibility breaks offline apps | M | M | ADR-006 spike; Vite fallback | Frontend lead
R-352 | NestJS 12 ESM ecosystem readiness | M | L | audit at kickoff; pin | Backend lead
R-353 | RLS misconfig / pooled connection leak → cross-tenant exposure | L | H | SET LOCAL; non-bypass role; isolation tests; pen test | Security
R-354 | Latency BD→Singapore/Mumbai degrades QR/online/admin | M | M | CDN; edge agent LAN for staff; latency study | Tech lead
R-355 | Data residency rules change forcing migration | M | H | IaC; portable components; data classification | PO + Legal
R-356 | Edge agent support burden (installs, AV false positives, OS updates) | M | M | signed single-file builds; staged auto-update + rollback; health dashboard | DevOps
R-357 | BullMQ/Socket.IO adapter incompatibility with managed Valkey | L | M | verify at kickoff; fallback Redis OSS 7.2 | Backend lead
R-358 | Noisy neighbor in shared DB | M | M | tenant-leading indexes; partitioning; replica; per-tenant rate limits | DB architect
R-359 | Assumption: TS hiring easier than .NET/Go | L | L | record only (D2 confirmed) | PO
R-360 | Assumption: outages frequent enough to justify edge agent | M | M | validate with pilot outage logs | PO
R-361 | Assumption: PDPO 18-month transition ends ~May 2027 near R1 pilot | M | H | early legal review Q-351 | Legal
Proposed: NFR secure context on LAN; FR data classification tagging; FR DLQ/replay admin tool (could fold into FR-PLT-010); error codes IDEMPOTENCY_KEY_REQUIRED, IDEMPOTENCY_KEY_REUSED, REQUEST_IN_PROGRESS, MODULE_NOT_ENABLED/NOT_ENTITLED, SESSION_CLOSED for D1 API conventions; consistency: edge agent required for printing even online (FR-INT-001 / integrations doc).

## Fork D1 (architecture)
Q-300 | Will any client need a dedicated DB/region (tenancy tier)? | tenancy tier + connection resolver | N | PO/Sales
Q-301 | Expected tenants/branches/devices in first 24 months | NFR-SCAL-001 sizing & cost | N | PO
Q-302 | Branch-level RLS in DB needed, or app-level branch scoping enough? | franchise isolation | N | PO/Architect
Q-303 | QR auto-accept granularity: per category/station or per branch/channel only | config model, waiter load | N | Pilot client/PO
Q-304 | Waiter devices Android phones; alerts must work with screen off? | web push vs native wrapper earlier | Y | Pilot client
Q-305 | Offline price differs from server: device snapshot or server price wins on replay? | replay conflict policy | Y | PO/Finance
Q-306 | Edge agent OS at pilot (Windows/Linux/Android) | packaging/installer | Y | Pilot client/Tech lead
Q-307 | Provisional receipts offline with VAT invoice number assigned later — legal? | offline invoice numbering | Y | Tax advisor
Q-308 | TLS on branch LAN required for R1? | edge agent cert distribution | N | Security/Tech lead
Q-309 | Break-glass support access (notify tenant after) acceptable for P1 incidents? | support process/audit | N | PO/Legal
Q-310 | Which roles must use MFA at pilot? | admin auth scope | N | PO
Q-311 | SMS provider(s); tenant-owned sender IDs? | notifications/OTP/cost | N (R2) | PO
Q-312 | Printer models pilot restaurants already own | hardware validation set | Y | Pilot client
Q-313 | Separate pilot environment vs production cohort | infra cost/ops | N | Tech lead
Q-314 | Does BD regulation require in-country hosting? | region choice | Y | Legal/Tax advisor
Q-315 | BD delivery aggregators partner APIs available? | R3 feasibility | N | PO
Q-316 | Accounting packages used by pilot clients | export format | N | Pilot client
Q-317 | EFD/SDC legally required? spec? | FR-BIL-011 priority | Y | Tax advisor
Q-318 | Integrated card terminal bank/vendor | R3 integration | N | PO
R-300 | Small team assumption vs scope | M | H | modular monolith, monorepo, strict release slicing | PM
R-301 | Telemetry PII retention | L | M | scrubbing; 30–90 day retention | Tech lead
R-302 | Default UI locale bn wrong choice | M | L | configurable; confirm with pilot | PO
R-303 | Offline devices learn tenant suspension late | L | L | bounded by max offline duration | Architect
R-304 | Socket count estimate wrong | M | M | load test before R2 | Tech lead
R-305 | Local store >50 MB | L | M | separate image cache; measure | Frontend lead
R-306 | Agent + cloud both down → no kitchen flow | M | H | paper-ticket SOP, UPS, backup 4G | Branch manager
R-307 | Region latency higher than assumed | L | M | measure during pilot; CDN | DevOps
R-308 | Deploy freeze windows wrong/ignored | M | M | CI gate on deploy schedule | DevOps
R-309 | Capacity assumptions wrong | M | M | revisit with metrics; scaling path | Architect
R-310 | Monthly cost estimate unvalidated | M | L | verify provider pricing before ADR-015 | Tech lead
Proposed/inconsistencies: packages/offline added to monorepo (ADR-005 should list); BR for FR-SYN-009: unresolved conflicts block day close; replayed commands authorized as of createdAt; revoked-staff actions flagged; FR-INT-001/FR-POS-007: agent required for silent printing even online; NFR-REL-002 idempotency retention ≥72h; refunds offline disallowed→queued requests (FR-PAY-010, FR-POS-013 AC); invoice numbering vs offline ranges (Q-307) FR-BIL-005 & FR-SYN-006 joint rule; X-App-Version + 426 UPGRADE_REQUIRED in NFR-UPG-002.

## Fork C (domain + workflows)
Q-250 | Customer identity shared across brands of a tenant (yes) / across tenants (no)? | loyalty, privacy consent | N | PO
Q-251 | Item splits: fractional quantities or amount-share only? | split UX, invoice layout | Y | PO + Tax advisor
Q-252 | SETTLED → auto-close delay; read-only receipt link for guests? | QR UX, token revocation | N | PO
Q-253 | Recall after SERVED, or remake item at zero price with approval (proposed)? | kitchen flow, waste | N | Pilot ops
Q-254 | Day close: carry-over open orders (proposed) vs forced resolution | day close, reports | Y | Pilot client + accountant
Q-255 | QR approval-wait escalation timings/targets | guest experience | Y | Pilot ops
Q-256 | QR guests see all rounds at the table without guest identity (proposed)? | privacy/UX | N | PO
Q-257 | Shared-table multi-party QR in R1? | session/token design | N | Pilot client
Q-258 | Uncollected paid takeaway at end of day policy | refund/waste | N | Pilot client
Q-259 | Kiosk pay-at-counter expiry; late payment release vs refund | R2 kiosk | N | PO
Q-260 | Online COD / pay-at-pickup allowed? limits | R2 risk | N | PO
Q-261 | Is service charge VAT-able for pilot category? | calculation order | Y | Tax advisor
Q-262 | One invoice per check (proposed)? | invoice numbering | Y | Tax advisor
Q-263 | Void FIRED-but-not-started requires approval? (proposed no) | approval matrix | N | Pilot client
Q-264 | Remote manager approval from own device: R1 or R2? | approval UX | N | PO
Q-265 | Shared drawers (multiple cashiers per shift) at pilot? | cash accountability | Y | Pilot client
Q-266 | Direct printing when agent down / DEVICE_ONLY (needs native shell)? | hardware architecture | Y | Tech lead
Q-267 | Provisional offline invoice numbers legal, or edge-allocated ranges required? | compliance/offline | Y | Tax advisor
Q-268 | Training/sandbox mode required for R1 go-live (proposed yes)? | onboarding, reports | N | PO
Q-269 | Scheduled catalog publish by managers (proposed R1 yes)? | catalog workflow | N | PO
R-250 | Gapless invoice numbering vs offline issuance | M | H | provisional/edge-allocated ranges validated with NBR (Q-267) | Tech lead + Tax advisor
R-251 | R2 gateways lack void/refund APIs | M | M | manual refund with external reference + reconciliation report | Integration lead
R-252 | Seats rarely assigned → weak split-by-seat | M | L | equal-share/manual assign for unseated items | UX lead
Proposed: go-live checklist + training/sandbox mode (CFG/PLT); remake/comp item (ORD); QR approval escalation rule (QR); explicit pricing-variance recording in FR-SYN-008; permission name fulfillment.pickup.complete → kitchen.pickup.complete.

## Fork A (analysis, business domain, UI/UX)
Q-100 | Keep 4 admin nav positions or left only? | admin shell scope | N | PO
Q-101 | Buffet per-person pricing/timed sessions: R2 or later? | catalog/pricing scope | N | PO
Q-102 | Single-device branch without edge agent (food truck/small café)? | offline design | N | PO
Q-103 | Pilot profile: branches, tables, stations, menu size, staff, payment mix, existing hardware | capacity NFRs, hardware, stations | Y | Pilot client
Q-104 | Owner self-approval of sensitive actions by default? | SoD/approvals | Y | PO + pilot
Q-105 | Do waiters collect payment at table? | WAITER permissions, drawer accountability | Y | Pilot client
Q-106 | QR for counter pickup (TAKEAWAY) or DINE_IN only? | QR scope | N | PO
Q-107 | Pilot POS takeaway kitchen release: on payment or on send? | default rule | Y | Pilot client
Q-108 | Online order auto-reject timeout & prepaid refund handling | online flow R2 | N | PO
Q-109 | Schedule pilot discovery interviews & baseline measurement | validates assumptions/metrics | Y | PO
Q-110 | Confirm OSC success targets as UAT exit criteria | Verify stage | Y | Pilot client
Q-111 | Pilot VAT rate & tax category (AC/non-AC/hotel) | tax correctness | Y | Tax advisor
Q-112 | SD applicability & invoice presentation | tax engine | Y | Tax advisor
Q-113 | Service charge in VAT base? legal calculation order | bill totals | Y | Tax advisor
Q-114 | Must menu prices be VAT-inclusive? | price display | Y | Tax advisor
Q-115 | Mushak 6.3 mandatory fields, numbering scope, reprint marking | invoice template | Y | Tax advisor
Q-116 | Legal invoice numbering for offline-issued invoices | offline design | Y | Tax advisor
Q-117 | EFD/SDC mandatory for pilot? integration method | FR-BIL-011, hardware | Y | Tax advisor/NBR
Q-118 | VAT record retention 5 or 6 years? | NFR-AUD-001 | N | Tax advisor
Q-119 | Dynamic Bangla QR with auto-confirmation via API/aggregator? | R2 payments | N | Payment providers
Q-120 | Merchant-of-record model for online payments | licensing/liability | N (R2) | PO + Legal
Q-121 | SMS provider, sender ID, OTP rules | R2 notifications | N | PO
Q-122 | Bengali numerals/calendar on customer screens, receipts, invoices | L10N | N | Pilot/PO
Q-123 | PDPO 2025 permits Singapore/Mumbai hosting? | ADR-015 | Y | Legal
Q-124 | Bengali font choice (visual test real menu) | design system | N | Design + PO
Q-125 | Dark storefront theme allowed? | theming scope | N | PO
Q-126 | Pilot device types (POS PC vs tablet, waiter phones, KDS displays) | wireframes, hardware | Y | Pilot client
Q-127 | Separate mobile owner dashboard vs responsive admin? | UI scope | N | PO
R-100 | Outfit font may not load (next/font var not wired in globals.css) | M | L | verify in browser; use var(--font-outfit) | Frontend lead
R-101 | Assumed casual-dining profile differs from pilot | M | M | Q-103 discovery | BA
R-102 | Assumed stakeholder/approval structure | L | L | confirm approvers | PO
R-103 | Assumed pain points/practices | M | M | Q-109 interviews | BA
R-104 | Payment mix differs from cash-dominant assumption | M | M | validate; adapter framework | PO
R-105 | Outages worse than assumed | M | H | conservative NFR-OFF-001; UPS requirement | Architect
R-106 | Thermal printers lack Bengali fonts | H | M | bitmap rendering in edge agent; compat list | Integration engineer
R-107 | Frequent VAT rule changes → non-compliance | H | H | effective-dated tax config; advisor review each budget | PO + Tax advisor
R-108 | Bangla strings break dense touch layouts | M | M | test every screen with real Bangla | UI/UX
Proposed: effective-dated branch tax profile with multi-component (VAT+SD) explicit in FR-PRC-003; legal invoice number assignment rule offline; NFR Bangla printing compatibility. Ref bugs: AuthGuard never mounted, no /login; FormModal cannot prefill; contrast failures (#ff5252 3.19:1, amber cancel 2.15:1, slate-400 2.56:1). NFR-PERF-003 vs OSC-01 (≤3s/≤2s) alignment. unsynced = sync attribute not state.

## Fork B2 (requirements part 2)
Q-200 | Course firing: auto-fire mains after delay or manual only? | course firing design | N | Pilot ops
Q-201 | Direct printing from POS when cloud AND edge agent down required in R1? | native shell need | Y | PO/Architect
Q-202 | First third-party delivery partners; APIs? | R3 DLV | N | PO
Q-203 | Takeaway token = order number or separate daily series? | receipts/display | N | Pilot ops
Q-204 | Non-contiguous offline invoice number ranges NBR-compliant? | offline invoicing | Y | Tax advisor
Q-205 | EFD/SDC for pilot? device? can sale complete if fiscal submission fails? | compliance FR-BIL-011 | Y | Tax advisor/Client
Q-206 | Mushak forms (6.3, 6.7) mandatory fields & numbering reset | invoice templates | Y | Tax advisor
Q-207 | Card terminal vendors/banks & SDK | R3 | N | Client
Q-208 | Refund approval thresholds per role | config defaults | Y | Client
Q-209 | MFS_MANUAL allowed offline? | offline payments | Y | PO/Client
Q-210 | Drawer per cashier vs shared; waiter cash to till? | shift model | Y | Pilot ops
Q-211 | Variance & paid-out thresholds | config defaults | Y | Client
Q-212 | QR presence check wanted & privacy acceptable? | R2 security | N | PO
Q-213 | QR session policy default STAFF_OPENS vs AUTO_OPEN; session PIN? | pilot QR flow | Y | Pilot ops
Q-214 | Kiosk hardware/OS & card integration | R2 kiosk | N | Client
Q-215 | POS hardware: Windows PC vs Android POS with built-in printer | edge agent printing path | Y | Client
Q-216 | Shared waiter tablet per section with PIN switching? | waiter UX | N | Pilot ops
Q-217 | OTP required for guest COD orders? | fraud | N | PO
Q-218 | Loyalty redemption: payment method or discount (VAT base)? | tax treatment | N | Tax advisor
Q-219 | BD data-protection obligations (consent, retention, hosting) | privacy/hosting | Y | Legal
Q-220 | Simple finished-goods stock sufficient before recipe inventory? | R2/R3 scope | N | PO
Q-221 | Accountant agreement on metric definitions & VAT return outputs | reporting correctness | Y | Accountant
Q-222 | SMS provider, sender ID, who pays SMS | R2 cost | N | Business
Q-223 | Tenant-owned merchant accounts vs platform aggregator | regulatory/settlement | N (R2) | Business/Legal
Q-224 | Aggregators provide POS partner APIs? | R3 | N | PO
Q-225 | Accounting software used by targets | R3 export | N | PO
Q-226 | Maps/geocoding provider for BD addresses | R2 delivery | N | Architect
Q-227 | Pilot role limits (discount, void, refund, paid-out, variance) | permissions setup | Y | Client
Q-228 | Waiters apply discounts or request only? | permissions | N | Client
R-200 | Bangla on ESC/POS printers (no glyphs) | H | M | raster rendering in edge agent; certified printers | Tech lead
R-201 | Gateway callback loss/duplication → financial mismatch | M | H | inbox dedupe, reconciliation job, never trust redirects | Backend lead
R-202 | Manual MFS TrxID fraud/typos | M | M | unique TrxID, unverified flag, statement reconciliation | PO
R-203 | NBR invoice/fiscal requirements unclear/changing | H | H | early tax advisor; versioned templates; fiscal adapter port | PM
R-204 | Split/merge rounding non-reconciling totals | M | H | single shared calculator; remainder rule; property tests | Backend lead
R-205 | QR abuse (remote/prank orders) | M | M | session tokens, value caps, approval, rate limits | Security
R-206 | Android POS built-in printers unreachable via edge agent | M | M | decide via Q-215; native shell adapter | Architect
R-207 | Report definitions disputed by accountants | M | M | published versioned definitions validated pre go-live (Q-221) | BA
Proposed: kiosk/online awaiting-payment list at POS; credit note on buyer-detail change (FR-BIL-008); guest-facing status latency NFR (5s FR-QR-009); FR-KIT-015 R1 agent-down behaviour (Q-201); reconcile B1-area permission names in permissions-matrix.

## Fork B1 (requirements part 1)
Q-150 | Which aggregators matter; order-push APIs? | R3 integration scope | N | Business owner
Q-151 | May guests cancel own QR round before acceptance? | QR UX/policy | N | Pilot client
Q-152 | Void FIRED-not-started requires approval? | void default | N | Pilot client
Q-153 | Current VAT/SD rates pilot category, dine-in vs takeaway | tax correctness | Y | Tax advisor
Q-154 | VAT on service charge per NBR? | calculation order | Y | Tax advisor
Q-155 | Cash rounding allowed on VAT invoice? presentation | invoice/rounding | Y | Tax advisor
Q-156 | Mixed inclusive/exclusive pricing per channel needed? | price mode | N | Pilot client
Q-157 | QR self-seating (auto-open) with/without staff PIN? | session/QR security | Y | Pilot client
Q-158 | Walk-out / unpaid session policy | session closure | N | Pilot client
Q-159 | Browser-PWA encryption at rest feasible or native shell needed? | offline security, ADR-006/007 | Y | Tech lead
Q-160 | Offline cash refunds with manager PIN allowed? | offline guardrails | N | Pilot client
Q-161 | Edge agent hardware & who supplies/supports | deployment, cost | Y | Business owner + Tech lead
Q-162 | Standby edge agent needed in R1? | resilience scope | N | Pilot client
Q-163 | Bengali vs Latin digits in customer UIs | L10N | N | Pilot client
Q-164 | Pilot defaults for R1 business-rule parameters | config defaults | Y | Pilot client
Q-165 | Combo revenue allocation to components | R2 reporting | N | Accountant
Q-166 | Halal tag needed? | catalog tags | N | Pilot client
Q-167 | Identity per tenant vs global login | IAM model | N | PO
Q-168 | Commercial model, plan contents & limits | entitlements | N | Business owner
Q-169 | Printers support Bangla natively or rasterize? | receipt/KOT rendering | Y | Tech lead + pilot hardware
Q-170 | PIN uniqueness per branch vs name+PIN | device login UX | N | Pilot client
Q-171 | SMS OTP acceptable as MFA fallback? | security vs cost | N | PO
Q-172 | Photo at clock-in? | R2 workforce privacy | N | Pilot client
Q-173 | BD statutory retention for sales/VAT/audit records | NFR-AUD-001 | Y | Tax advisor/Legal
Q-174 | 99.9% vs 99.95% availability | infra cost | N | Business owner
Q-175 | Tenant/branch growth forecast years 1–3 | capacity | N | Business owner
Q-176 | LAN TLS device↔agent mandatory for pilot? | offline security | Y | Tech lead/Security
Q-177 | BD personal data protection law status | privacy obligations | N | Legal
Q-178 | Bangla admin back office at R1? | L10N scope | N | Pilot client
Q-179 | Lakh/crore vs international digit grouping | formatting | N | Pilot client
Q-180 | Exact pilot devices (tablets, PCs, printers) | compatibility testing | Y | Pilot client
R-150 | Outages exceed default offline window | M | H | UPS; configurable max offline; manager extension | Branch manager/Tech lead
R-151 | BD tax rules misconfigured | M | H | effective-dated rates as data; advisor sign-off; test vectors | Accountant/PO
R-152 | Offline replay conflicts backlog delays day close | M | M | conflict classes w/ defaults; only some block day close; dashboard | Branch manager
R-153 | Thermal printers can't render Bangla | M | M | raster fallback; validate pilot printers early | Tech lead
R-154 | Shared/weak PINs misattribute actions | M | M | lockout, auto-lock, device binding, audit review | Branch manager
Proposed: "Payments to verify" list (FR-PAY-003/007); override menu schedule (FR-ORD-003 AC); setting keys payment.timing.<channel>, cash.shift_variance_approval_threshold, business_day.cutover_time to be referenced by PAY/CSH/TKW; permission names customers.profile.view_pii, billing.check.view, billing.refund.approve must be defined in B2 files; Q-167 placement.

## Stage 3 decisions (main thread, CR-001)
R-500 | G-TAX sign-off late or contradicts the default tax answers (rate, service-charge base, Mushak template, numbering) | M | H | defaults are effective-dated configuration; book VAT consultant in pilot discovery weeks 1–2; golden fixtures rerun on change | PO + Tax advisor
R-501 | G-LEGAL requires BD-local storage for some personal-data class | L | H | data-classification tags (NFR-PRIV-003); ADR-015 option D kept ready; IaC | PO + Legal
R-502 | Tax advisor rejects per-register invoice series | L | M | fallback: edge agent as single branch-series issuer (config switch, designed in ADR-007) | Tech lead + Tax advisor
R-503 | Pilot site already operates an NBR-issued EFD | M | M | run EFD in parallel (cashier dual entry) during pilot; EFD adapter integration in R2 | PO
R-504 | Pilot router blocks public DNS answers pointing to private IPs (DNS-rebinding protection) | M | M | site survey check (G-SITE); router DNS exception or local DNS override; documented in install checklist | Tech lead
R-505 | Chrome Local Network Access permission denied or reset on a device | M | M | grant during pairing; health check shows LNA state; managed-device policy where available | Tech lead
R-506 | Real pilot profile differs from the reference profile (size, devices, payment mix) | M | M | pilot discovery (Q-109) replaces the profile via change control before Phase 2 capacity and hardware sign-off | PO

## Wave C threat model (D-11, APR-009)
R-507 | Any host on the branch LAN can send raw ESC/POS commands to printers, including a cash-drawer kick (THR-KIT-01) | M | H | guest Wi-Fi isolated from printers, drawer and agent as a G-SITE condition (CR-C49); drawer-open audit vs sales | Tech lead + pilot client
R-508 | Cached PIN verifiers on a stolen device guessed offline; cracked manager PIN reused on another device (THR-DEV-05) | M | H | remote revoke; forced PIN reset for users cached on a revoked device; manager PIN ≥ 6 digits (CR-C48); device disk encryption | Tech lead
R-509 | Volumetric flood of the public QR pages (THR-QR-12) | M | M | CDN/WAF rate rules; static menu caching; depends on the hosting provider | DevOps
R-510 | Physical takeover of the edge-agent box (THR-SYN-06) | L | H | LUKS2 + TPM disk encryption (APR-009); sealed enclosure; revoke and swap runbook | DevOps
R-511 | Owner accounts without MFA (THR-AUTH-01, THR-ADM-01) | M | H | owner MFA brought into R1 (CR-C51, FR-IAM-009) | Tech lead
R-512 | Platform support account takeover or over-broad support grants (THR-SUP-01, THR-SUP-02) | L | H | platform MFA (CR-003); step-up MFA to enter a grant (CR-C50); grants visible to the tenant in audit | Tech lead
R-513 | Card approval codes keyed in from a non-integrated terminal are wrong or fabricated (THR-PAY-02) | M | M | day-close reconciliation against terminal settlement; integrated terminals in R2 (Q-318) | PO
R-514 | Region loss loses the last minutes of cloud data (RPO ≤ 5 min needs cross-region copy) | L | H | cross-region automated-backup replication approved at APR-009 (CR-C47); region-failover runbook | DevOps

