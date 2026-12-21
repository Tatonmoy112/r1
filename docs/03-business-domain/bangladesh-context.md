# Bangladesh Market & Compliance Context (D1)

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [FR-PRC](../04-requirements/functional/FR-PRC.md), [FR-BIL](../04-requirements/functional/FR-BIL.md), [FR-PAY](../04-requirements/functional/FR-PAY.md), [FR-INT](../04-requirements/functional/FR-INT.md), [non-functional](../04-requirements/non-functional.md), [integrations-and-hardware](../07-architecture/integrations-and-hardware.md), [offline-and-sync](../07-architecture/offline-and-sync.md)

**[Confirmed D1]** The first market is Bangladesh: BDT, Bangla + English, local MFS and gateways, NBR VAT/Mushak. Localization stays generic, so other countries become configuration later.

> ⚠️ **Every legal, tax and regulatory statement in this document is [Verify].** Sources were checked on **2026-12-21**. Many are news reports or secondary guides, not primary law. Rates in particular have changed several times in 2025–2026. The design principle is therefore: **nothing tax-related is hard-coded. Rates, categories, invoice fields and calculation order are configuration** (FR-PRC-003/004, FR-CFG-009).
>
> **Stage 3 decisions (CR-001, 2026-12-21).** The product owner approved **design-safe defaults** for every tax, invoice and legal question below. Each default is the configurable option that stays compliant under every plausible ruling, so detailed design can start now. A Bangladesh VAT consultant and legal counsel confirm them before pilot go-live, at the R1 Deploy-stage gates **G-TAX** and **G-LEGAL** ([delivery-lifecycle](../12-project-management/delivery-lifecycle.md)). If a gate's answer differs, the change is configuration, not redesign (risk R-500).

## 1. VAT and supplementary duty

| Topic | What sources indicate | Design consequence | Tag |
|---|---|---|---|
| Legal basis | Value Added Tax and Supplementary Duty Act, 2012, and VAT & SD Rules, 2016; amended by annual Finance Acts/Ordinances | Tax rules versioned by effective date | [Verify] |
| Standard rate | 15% for most goods and services (PwC tax summary) | Default tax category, configurable | [Verify] |
| Restaurant rates | Most reports give **5%** for restaurants. NBR raised restaurant VAT to 15% on 9 Jan 2025 and **reversed it to 5%** within days after protests (Dhaka Tribune, TBS, vatupdate 2025-01-17). PwC lists a 5% VDS rate for restaurants, with **15% for restaurants in 3-star+ hotels or with liquor bars**. *Correction:* the bdnews24 item previously cited as "25 Sep 2026" reports the same **January 2025** reversal; the date label is wrong. Other secondary sources describe older tiers (non-AC 5%, AC 10%) and 15% for catering. | Branch-level **tax profile** mapped to rates **with effective dates**. Seeded profiles: **"Restaurant (standard)" = VAT 5%** (pilot default), "Hotel 3★+ / bar restaurant" = 15%, "Catering" = 15%. Dine-in and takeaway use the same profile unless the advisor rules otherwise. Tax rates are never stored on products, only categories. **Pilot selection criterion:** not a 3★+ hotel restaurant and no liquor bar. | [Confirmed Q-111 · G-TAX] |
| Supplementary Duty (SD) | SD applies to some items/categories (e.g. certain hotel/restaurant services were revised in 2025 reports) | Engine supports **multiple tax components per line** (VAT + SD) with configurable base and order. The **SD component is configured but OFF** for the pilot profile. | [Confirmed Q-112 · G-TAX] |
| Service charge taxability | The VAT base is the consideration for the supply; a service charge is treated as part of it (conservative reading) | Default calculation order: line price → item discounts → order discount → service charge on the discounted subtotal → **VAT on (discounted subtotal + service charge)** → cash rounding at payment, outside VAT (FR-PRC-004, [ADR-009](../11-adr/ADR-009-money-snapshots-append-only.md)). Pilot default service charge = **0%** (configurable). | [Confirmed Q-113 · G-TAX] |
| Price display | Common BD menu practice is VAT-exclusive prices with a "+VAT" notice | Price mode per tenant; default **VAT-exclusive**. Every customer-facing menu (QR, kiosk, online, printed) shows a configurable notice "Prices exclude 5% VAT". Inclusive mode stays available (FR-PRC-003). | [Confirmed Q-114 · G-TAX] |

Sources: [PwC — Bangladesh other taxes](https://taxsummaries.pwc.com/bangladesh/corporate/other-taxes) · [bdnews24 (page labelled 25 Sep 2026; content is the Jan 2025 reversal)](https://bdnews24.com/business/a6b00ce14548) · [Dhaka Tribune — NBR restores previous 5% VAT for restaurant sector](https://www.dhakatribune.com/amp/bangladesh/government-affairs/370940/nbr-restores-previous-5%25-vat-for-restaurant-sector) · [TBS — VAT to remain 5% for restaurants](https://www.tbsnews.net/bangladesh/vat-remain-5-restaurants-1044121) · [Dhaka Tribune — restaurant owners demand flat 5% VAT](https://www.dhakatribune.com/business/413144/budget-fy27-restaurant-owners-demand-flat-5%25-vat) · [Bangladesh Monitor — NBR revises VAT/SD on restaurants, non-AC hotels](https://www.bangladeshmonitor.com.bd/lead-news-pdf/nbr-revises-vat-sd-on-restaurants-non-ac-hotels-among-others) · [rakibhassan.eu — VAT on restaurants (secondary)](https://rakibhassan.eu/vat-on-restaurants-bangladesh/) · [KPMG Bangladesh Tax 2026](https://assets.kpmg.com/content/dam/kpmg/bd/pdf/Tax/Bangladesh_Tax_2026.pdf) — accessed 2026-12-21.

## 2. Invoices — Mushak forms and BIN

| Topic | What sources indicate | Design consequence | Tag |
|---|---|---|---|
| BIN | 13-digit Business Identification Number for VAT-registered businesses; printed on tax invoices | Branch/legal entity holds BIN (FR-ORG-002); optional customer BIN (FR-BIL-008) | [Verify] |
| **Mushak 6.3** (tax invoice) | Issued **at the time of supply**. Commonly listed fields: supplier name, address, BIN; buyer name/address/BIN (buyer BIN possibly only above a value threshold, one secondary source says > ৳25,000); invoice serial number; issue date **and time**; description, quantity, unit price; VAT-exclusive value; VAT rate; VAT (and SD) amount; total including VAT. Electronic issue/preservation via ERP or prescribed VAT software is reported as allowed (Finance Bill/Act 2026). | FR-BIL-005: **superset template** with all listed fields; buyer name/address/BIN optional with a configurable "required above ৳X" threshold; issue date and time; immutable after issue (FR-BIL-006); reprints marked **"COPY / প্রতিলিপি"**; no numbering reset by default (yearly reset on 1 July available as config). **One invoice per check** (Q-262). | [Confirmed Q-115 · G-TAX] |
| Credit/debit notes | Corrections via Mushak credit/debit note forms (6.7 / 6.8 commonly cited) | Corrections via a **Mushak 6.7 credit note** referencing the original invoice (FR-BIL-006) | [Confirmed Q-206 · G-TAX] |
| VAT return | Monthly return (Mushak 9.1) | VAT report is a **Mushak 9.1-ready monthly summary** by tax profile and period (FR-RPT-006) | [Confirmed Q-221 · G-ACCT] |
| Invoice numbering, including offline | Invoices issued while offline must keep legal numbering, and the guest is entitled to the invoice at the time of supply | **Per-register invoice series** `<branch code>-<register code>-<sequence>`, sequential and gap-free per register. The paying POS register issues the number at the moment of issue, online or offline, so every guest gets a **final** Mushak 6.3. There are **no provisional receipts and no number-at-sync**. The counter is persisted on the device and mirrored to the edge agent; on re-pair it resumes from max(cloud, agent, device); a lost counter starts a new sub-series (manager action, audited). Fallback if G-TAX rejects per-register series: the edge agent becomes the single branch-series issuer (risk R-502). If EFD/SDC applies, the fiscal device number governs. | [Confirmed Q-116 · G-TAX] |

Sources: [PwC — Bangladesh other taxes (Mushak 6.3 buyer/seller details)](https://taxsummaries.pwc.com/bangladesh/corporate/other-taxes) · [rakibhassan.eu — Mushak 6.3 (secondary)](https://rakibhassan.eu/mushak-6-3-vat-invoice-bangladesh/) · [VATupdate — Bangladesh e-invoicing booklet (28 Aug 2026)](https://www.vatupdate.com/2026/08/28/bangladesh-e-invoicing-e-reporting-country-booklet/) · [Odoo l10n_bd_mushak_vat module (field reference)](https://apps.odoo.com/apps/modules/19.0/l10n_bd_mushak_vat) — accessed 2026-12-21.

## 3. EFD / SDC (electronic fiscal devices)

| Topic | What sources indicate | Design consequence | Tag |
|---|---|---|---|
| Mandate | In **March 2025** NBR made EFD or SDC (Sales Data Controller) installation **mandatory for VAT-eligible hotels and restaurants on highways**. Field commissioners were to enforce and monitor daily transactions. Other reports list hotels/restaurants among businesses expected to use EFDs more broadly. A consultancy blog claims mandatory use in major cities (unverified). | R1 ships an **EFD/SDC adapter interface, disabled** (no device integration). **FR-BIL-011 = P1** (interface R1, integration R2). **Pilot selection criterion:** not a highway location. If the pilot already has an NBR-issued EFD, it runs **in parallel** during the pilot (cashier dual entry, accepted risk R-503); integration is planned for R2. | [Confirmed Q-117 · G-TAX] |
| Integration method | Not determined (vendor devices, NBR-approved software, API) | Adapter boundary in the Integrations context (FR-INT-013), likely via the edge agent; when enabled, the fiscal device number governs invoice numbering | [Confirmed Q-117 · G-TAX] (method chosen in R2) |

Sources: [The Financial Express — EFD/SDC mandatory at highway hotels/restaurants](https://thefinancialexpress.com.bd/trade/installation-of-efdsdc-mandatory-at-hotels-restaurants-located-on-highways-nbr) · [BSS News](https://www.bssnews.net/business/251078) · [UNB](https://unb.com.bd/category/Business/electronic-vat-machines-made-mandatory-at-highway-restaurants-to-halt-cheating-nbr/154567) — accessed 2026-12-21.

## 4. Record retention

| Topic | What sources indicate | Design consequence | Tag |
|---|---|---|---|
| VAT records | A secondary source cites **Section 107 of the VAT & SD Act 2012: preserve records for 5 years** from the transaction, with electronic/ERP storage permitted (s.107(2A)). Other guides cite 6 years (1991 Act). Income-tax guidance cites up to 12 years for companies (KPMG). | Nothing financial or audit-related is deleted in R1. Default retention of financial records, invoices and audit logs: **at least 6 years**, configurable upward (NFR-AUD-001). The final period is set at G-TAX, before any purge feature exists. | [Confirmed Q-118 · G-TAX] |

Sources: [rakibhassan.eu — document retention period (secondary)](https://rakibhassan.eu/document-retention-period-bangladesh-tax-vat-company-act/) · [VAT & SD Act 2012 (English, Bangladesh Trade Portal)](https://bangladeshtradeportal.gov.bd/kcfinder/upload/files/Value%20Added%20Tax%20and%20Supplementary%20Duty%20Act,%202012%20English.pdf) · [KPMG Bangladesh Tax 2026](https://assets.kpmg.com/content/dam/kpmg/bd/pdf/Tax/Bangladesh_Tax_2026.pdf) — accessed 2026-12-21.

## 5. Payment ecosystem

| Method | Context (sources) | R1 approach | Later | Tag |
|---|---|---|---|---|
| **Cash** | Dominant in restaurants **[Assumption R-104]** | Full cash handling, denominations ৳1–৳1000, change, drawer control | — | — |
| **bKash** | Market leader in MFS. Vendor sources put its share at ~60% of MFS; Daily Star reports 4.2 crore active users. Large Bangla QR merchant network. | Record manually with transaction ID (FR-PAY-007); static merchant QR displayed. Allowed offline with TrxID required; the payment goes onto the "Payments to verify" list [Confirmed Q-209] | Integrated API (FR-INT-005, R2) | [Verify] |
| **Nagad** | Clear #2 MFS (2.82 crore active users per Daily Star) | Manual record (FR-PAY-007) | API (FR-INT-006, R2) | [Verify] |
| **Rocket & other MFS** | ~14 licensed MFS providers | Manual record as "Other MFS" | Via aggregator | [Verify] |
| **Bangla QR** | Interoperable national QR standard; reported 9.6 lakh+ merchants | Display branch's static Bangla QR; record reference manually | Dynamic QR with confirmation via aggregator/API **[Open Q-119]** | [Verify] |
| **SSLCommerz** (aggregator) | Single integration for cards + MFS + net banking; requires a BD-registered entity and settles in BDT | Not in R1 | QR/online payments (FR-INT-004, R2) | [Verify] |
| **Cards** | Mostly external bank POS terminals in restaurants | Standalone bank terminal; the POS records card type, last 4 digits and approval code (FR-PAY-003), reconciled against the terminal settlement slip at shift close | Integrated terminals (FR-INT-008, R3) | [Confirmed Q-006] |

**Merchant-of-record question:** is each restaurant (tenant) its own gateway merchant (recommended, so funds settle to the restaurant), or does the platform collect and pay out? This affects licensing and liability **[Open Q-120]**. **[Proposed]** Tenant is merchant of record; the platform stores per-tenant gateway credentials encrypted ([security-architecture](../07-architecture/security-architecture.md)).

Sources: [The Daily Star — Tk 6,000cr moves daily; not every wallet winning](https://www.thedailystar.net/business/news/tk-6000cr-moves-daily-not-every-wallet-winning-4220811) · [The Daily Star — Bangla QR scales to 9.63 lakh merchants](https://online91.thedailystar.net/business/news/bangla-qr-scales-963-lakh-merchants-4200486) · [Dhaka Tribune — bKash Bangla QR network](https://www.dhakatribune.com/business/415730/bkash-deploys-largest-bangla-qr-network-nationwide) · [PhotonPay — payment methods in Bangladesh (vendor)](https://www.photonpay.com/hk/blog/article/payment-methods-in-Bangladesh) · [TBS — Nagad Q1 transactions](https://www.tbsnews.net/node/1401366) — accessed 2026-12-21. Market-share figures come from vendor blogs; check Bangladesh Bank MFS statistics before relying on them.

## 6. SMS and messaging

- OTP login (FR-IAM-010), order-ready and digital-receipt SMS (FR-NTF-002) need a **local SMS gateway**. Several BD providers exist; the provider has not been selected yet **[Open Q-121]**. Sending OTPs may require a registered sender ID/masking and content approval **[Verify]**.
- Bangla (Unicode) SMS uses shorter segments than Latin text, which affects cost. Templates must be bilingual and length-aware (FR-NTF-004).

## 7. Connectivity and power — why D3 matters **[Assumption R-105]**

- Urban restaurants typically use broadband plus mobile data as backup, with occasional outages. Load-shedding and power cuts happen; restaurants rely on UPS/IPS or generators.
- Consequences (drives **[Confirmed D3]**):
  - POS, waiter and KDS must keep working on the branch LAN while the internet is down (FR-SYN-*).
  - **Site prerequisite [Confirmed Q-003 · G-SITE]:** router, switch, staff access point, edge agent, at least one POS and the KOT printers on UPS for **≥ 60 min**; a mobile-data backup router is recommended ([integrations-and-hardware](../07-architecture/integrations-and-hardware.md)).
  - Devices must recover cleanly after sudden power loss: local store durability, outbox replay (FR-SYN-003/008).
  - QR menus must be light (low-end Android, congested mobile networks): NFR-PERF-001, FR-QR-016.

## 8. Language, numerals and formats

| Topic | Requirement | Tag |
|---|---|---|
| Languages | Bangla (bn-BD) and English (en) for all customer UIs; staff UIs bilingual (NFR-L10N-001). Product names and descriptions are bilingual fields (FR-CAT-003). | [Confirmed D1] |
| Numerals | Bengali digits (০১২৩৪৫৬৭৮৯) optional per tenant for customer-facing display; Latin digits default for staff and invoices **[Open Q-122]** | [Proposed] |
| Currency | BDT, symbol ৳, 2 minor units (poisha) stored, cash usually rounded to whole taka (FR-PRC-011). Grouping uses the South Asian lakh/crore pattern (e.g. ৳1,25,000) in bn-BD/en-IN-style formatting **[Verify against Intl output]**. | [Proposed] |
| Dates/time | Timezone Asia/Dhaka (UTC+6, no DST); business day can cross midnight (FR-ORD-017) | [Proposed] |
| Fonts | Bengali-capable font required ([design-system](../09-ui-ux/design-system.md)). **All Bangla on receipts and KOTs is printed as raster images by the edge agent** on 80 mm ESC/POS LAN printers supporting `GS v 0`, so printer fonts are irrelevant (NFR-L10N-003) | [Confirmed Q-169 · G-SITE] **R-106** |
| Calendar | Bengali calendar not required for operations **[Assumption]** (Q-122) | — |

## 9. Data protection

| Topic | What sources indicate | Design consequence | Tag |
|---|---|---|---|
| Law | **Personal Data Protection Ordinance, 2025** approved by the interim government's cabinet (9 Oct 2025); reported gazetted / effective from **Nov 2025**, with a later amendment reported (Feb 2026). It treats individuals as owners of their data and organisations as custodians/processors, covers sensitive data, and restricts cross-border transfer to jurisdictions with equivalent protection. A companion **National Data Governance Ordinance 2025** creates an enforcement authority. Parliamentary ratification status is unclear. | Consent records (FR-CUS-008), data minimization (NFR-PRIV-001), deletion/access requests (NFR-PRIV-002), audit. **Decision:** proceed with cross-border hosting (AWS Singapore primary, [ADR-015](../11-adr/ADR-015-hosting-region.md) option A) with these safeguards: R1 data minimization (QR guests anonymous; no customer accounts until R2; only an optional name and phone for takeaway and optional buyer name/BIN on invoices); data-classification tags (NFR-PRIV-003); a DPA template and privacy notice; option D (BD-local store for "restricted" classes) kept ready (risk R-501). Legal sign-off before R1 go-live and before R2 customer accounts; the end of the PDPO transition (~May 2027) triggers a review. | [Confirmed Q-123 · G-LEGAL] |

Sources: [The Daily Star — PDPO 2025 key takeaways](https://www.thedailystar.net/tech-startup/news/bangladeshs-personal-data-protection-ordinance-2025-key-takeaways-4015401) · [Dhaka Tribune — Government approves PDPO 2025](https://www.dhakatribune.com/bangladesh/393590/bangladesh-government-approves-personal-data) · [TBS — gazettes of two data ordinances](https://www.tbsnews.net/node/1281356) · [Prothom Alo — risk of misuse](https://en.prothomalo.com/bangladesh/ikh9acxpg5) — accessed 2026-12-21.

## 10. Summary of compliance-driven design rules **[Confirmed CR-001]**

1. Tax rates, tax components (VAT/SD), categories, calculation order and rounding are **configuration with effective dates**. Nothing is hard-coded.
2. Every issued invoice is **immutable**, numbered in a gap-free **per-register series** issued at the moment of supply (online or offline), with issue date/time and supplier BIN. One invoice per check. Corrections only via Mushak 6.7 credit notes (Q-116, Q-262, Q-115 · G-TAX).
3. An **EFD/SDC adapter interface** exists in the invoice path from R1, disabled; device integration in R2 (Q-008 · G-TAX).
4. Financial records and audit logs are retained **≥ 6 years** by default; nothing is deleted in R1 (Q-118 · G-TAX).
5. Payment integrations go through an **adapter framework**. The tenant is merchant of record (pending Q-120).
6. Bilingual content and Bengali fonts from R1. Receipts must print Bangla reliably.
7. Personal data is minimized, classified, consented and exportable or deletable. Hosting location (AWS Singapore) is signed off against data-transfer rules at G-LEGAL (Q-351).

## 11. Open items and resolved decisions

| ID | Item | Blocking R1 / status |
|---|---|---|
| Q-111 | Current VAT rate(s) and tax category for the pilot client's restaurant type (AC/non-AC/hotel) | **Answered 2026-12-21:** tax profile "Restaurant (standard)" = VAT 5%, effective-dated; 15% profiles seeded for 3★+ hotel/bar restaurants and catering; pilot must not be a 3★+ hotel or bar restaurant (§1). Gate G-TAX |
| Q-112 | Which items or categories attract supplementary duty, and how is SD combined with VAT on the invoice? | **Answered 2026-12-21:** VAT + SD engine kept; SD configured but OFF for the pilot profile (§1). Gate G-TAX |
| Q-113 | Is the service charge part of the VAT base? What is the legally correct calculation order (discount → service charge → VAT)? | **Answered 2026-12-21:** service charge is in the VAT base; order: discounts → service charge → VAT → cash rounding outside VAT; pilot service charge 0% (§1). Gate G-TAX |
| Q-114 | Must consumer-facing menu prices be VAT-inclusive? | **Answered 2026-12-21:** default VAT-exclusive prices with a configurable "Prices exclude 5% VAT" notice on every customer-facing menu (§1). Gate G-TAX |
| Q-115 | Exact mandatory Mushak 6.3 fields for B2C restaurant sales; numbering scope (per branch / per BIN / per device); is a reprint marked "copy"? | **Answered 2026-12-21:** superset Mushak 6.3 template; reprints marked "COPY / প্রতিলিপি"; Mushak 6.7 credit notes; no numbering reset by default (§2). Gate G-TAX |
| Q-116 | How are invoices issued during offline operation numbered legally (provisional vs final number)? | **Answered 2026-12-21:** per-register invoice series issued at the moment of supply, online or offline; no provisional receipts; edge-agent single series as fallback (§2). Gate G-TAX |
| Q-117 | Is EFD/SDC mandatory for the pilot client's location, and which approved device/integration method applies? | **Answered 2026-12-21:** disabled EFD/SDC adapter interface in R1, integration R2; pilot not on a highway; an existing NBR EFD runs in parallel (§3). Gate G-TAX |
| Q-118 | Statutory retention period for VAT records and invoices (5 vs 6 years) and acceptable electronic storage | **Answered 2026-12-21:** nothing deleted in R1; default ≥ 6 years, configurable upward (§4). Gate G-TAX |
| Q-119 | Is dynamic Bangla QR with automatic confirmation available to merchants through an aggregator/API for R2? | N |
| Q-120 | Merchant-of-record model for online payments (tenant-as-merchant vs platform-as-aggregator) and its licensing implications | N (R2) |
| Q-121 | SMS provider selection, sender-ID registration, OTP rules | N (R2) |
| Q-122 | Bengali numerals and calendar needs on customer screens, receipts and invoices | N |
| Q-123 | Does PDPO 2025 permit hosting personal data in Singapore/Mumbai, and under what conditions? | **Answered 2026-12-21:** AWS Singapore with R1 data minimization, classification tags, DPA and privacy notice; option D ready (§9). Gate G-LEGAL |
| R-104 | Payment-mix assumptions (cash-dominant, cards on external terminals) may not match the pilot | — |
| R-105 | Connectivity/power assumptions; worse reality increases offline duration requirements (NFR-OFF-001) | — |
| R-106 | Many low-cost thermal printers lack Bengali fonts; Bangla receipts may require bitmap printing (slower) or specific printer models | — |
| R-107 | VAT rules change frequently (several changes in 2025–2026); hard-coded logic would cause non-compliance. Mitigation: effective-dated configuration plus advisor review each budget cycle (June). | — |
