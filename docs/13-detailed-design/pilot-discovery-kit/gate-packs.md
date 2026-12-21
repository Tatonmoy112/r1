# Pilot Discovery — Go-Live Gate Packs

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [kit README](README.md), [interview-guides](interview-guides.md), [approval-log](../../12-project-management/approval-log.md), [open-questions](../../12-project-management/open-questions.md), [bangladesh-context](../../03-business-domain/bangladesh-context.md), [ADR-015](../../11-adr/ADR-015-hosting-region.md), [site-survey checklist](../../12-project-management/templates/site-survey-checklist.md), [detailed-design CR candidates](../README.md)

Question packs for the four go-live gates. Every gate question was answered with a design default in Baseline v1.0 (CR-001). The default stays in force until the gate's signer confirms it or asks for a change. Each pack lists:
- the question in the signer's words;
- the current design answer;
- the evidence that closes it.

A gate is signed in the [approval-log](../../12-project-management/approval-log.md) when every row is **Confirmed** or has an accepted change request.

| Gate | Approval | Signer | Pack | Due |
|---|---|---|---|---|
| G-TAX | APR-003 | Bangladesh VAT consultant + product owner | §1 | Before the invoice templates are frozen in Phase 3; before go-live at the latest (MS-7a) |
| G-ACCT | APR-006 | Accountant + product owner | §2 | Definitions in discovery; signed during UAT (MS-7) |
| G-LEGAL | APR-004 | Legal counsel + product owner | §3 | Before go-live (MS-7a) |
| G-SITE | APR-005 | Tech lead + pilot client | §4 | After the site survey; before hardware is ordered (R-404) |

Record each answer in the column **Signer's answer** as one of:
- **Confirmed**;
- **Changed → CR-xxx** (the product owner raises a change request in [change-control](../../12-project-management/change-control.md));
- **Needs more evidence**.

## 1. G-TAX — tax and invoicing (APR-003)
**Inputs to bring:**
- redacted current invoices (Mushak 6.3) from the pilot;
- a sample of the R1 superset Mushak 6.3 and Mushak 6.7 layouts, printed on the 80 mm test printer ([hardware-lab §4.1](../hardware-lab.md));
- the price-calculation test vectors (FR-PRC-003/004 test cases);
- [bangladesh-context §1–4](../../03-business-domain/bangladesh-context.md).

**Risks it closes:** R-500, R-502, R-503, R-203, R-107, R-151.

| # | Question for the tax advisor | Current design answer | Evidence that closes it | Signer's answer |
|---|---|---|---|---|
| T1 | Which VAT rate applies to this restaurant? (Q-007) | Tax profile "Restaurant (standard)" at 5 %, effective-dated; 15 % profiles are seeded for 3★+ hotel/bar restaurants and catering; the pilot must not be a 3★+ hotel or bar restaurant | Advisor confirms the rate and the profile; the pilot's VAT registration and trade licence show its category | |
| T2 | Must we connect to an EFD/SDC in R1? (Q-008, R-503) | Adapter interface present but disabled in R1, integration in R2; FR-BIL-011 is P1; the pilot is not on a highway; an existing EFD runs in parallel (dual entry) | Advisor confirms that no EFD is required for this pilot, or names the device; the site survey records any NBR-issued device | |
| T3 | Does supplementary duty (SD) apply? (Q-112) | SD component supported but off for the pilot profile | Advisor confirms that no SD applies to the pilot's menu | |
| T4 | In what order are discounts, service charge, VAT and rounding applied? (Q-113) | Line → item discounts → order discount → service charge on the discounted subtotal → VAT on (subtotal + service charge) → cash rounding at payment; the pilot's service charge is 0 % | Advisor signs the worked examples (test vectors) printed with the expected invoice totals | |
| T5 | May menu prices be shown without VAT? (Q-114) | Default VAT-exclusive prices with a "Prices exclude 5% VAT" notice on every customer menu; inclusive mode available | Advisor confirms that the notice wording is sufficient, or that inclusive mode is needed | |
| T6 | Is the invoice layout complete? How are reprints and corrections handled? (Q-115) | Superset Mushak 6.3 template; reprints marked COPY/প্রতিলিপি; corrections by a Mushak 6.7 credit note (FR-BIL-006) | Advisor signs a printed Mushak 6.3, a reprint and a 6.7 from the lab printer | |
| T7 | May each till number its own invoices, also offline? (Q-116, R-502) | Per-register series `<branch>-<register>-<seq>`, issued at the paying register online or offline (BR-BIL-012); always the final invoice, no provisional numbers; fallback: the edge agent issues one series per branch | Advisor confirms the series format in writing; if rejected, the fallback is used through a change request | |
| T8 | Numbering details after a lost counter, the fiscal-year label, credit-note series, offline duplicates (CR-C10) | Sub-series suffix `-S<n>` after a lost counter; fiscal-year label in the prefix; one cloud-numbered credit-note series per branch; offline duplicate numbers stored flagged for review, not rejected | Advisor confirms each of the four points; the DDL supports all of them | |
| T9 | Must the number reset every 1 July? (Q-206) | No reset by default; yearly reset on 1 July configurable | Advisor states the rule | |
| T10 | How long must invoices and records be kept? (Q-118) | No deletion of financial or audit records in R1; retention ≥ 6 years by default | Advisor names the legal period | |
| T11 | How is cash rounding shown? (Q-155) | Exact VAT and total on the invoice; cash rounding is a separate line after the total, outside the VAT base | Advisor signs a printed sample with a rounding line | |
| T12 | How are split bills invoiced? (Q-251, Q-262) | Item split = whole lines; amount split = split tender on one check; one invoice per check | Advisor confirms using printed samples of an item split and an amount split | |
| T13 | Is a payment slip without its own Mushak 6.3 acceptable when a guest pays one portion of an equal split? (CR-C25) | The equal split is a split tender on one check; each portion gets a payment slip; the one invoice is issued when the check is fully paid | Advisor confirms in writing; if not, each portion becomes its own check (change request) | |
| T14 | When a waiter takes payment at the table, which series numbers the invoice? (CR-C31) | The invoice is numbered from the branch's default register series; waiter capture is allowed only in ONLINE or LAN_ONLY mode | Advisor confirms together with T7 and T8 | |
| T15 | Do we need to tell the NBR about the system or the numbering before go-live? | No registration is assumed in the design | Advisor states yes or no; if yes, the steps go into the release checklist | |

**Pilot-side evidence collected during the visit:** C2, C3, C7, C8, C9 and C12 in the cashier interview; A5–A8 in the accountant interview ([interview-guides](interview-guides.md)).

## 2. G-ACCT — report definitions and day close (APR-006)
**Inputs to bring:**
- the R1 report definitions (FR-RPT-001, 002, 003, 005, 011) and the glossary;
- a sample Mushak 9.1-ready monthly summary built from the test data;
- the day-close conflict list (FR-CSH-008).

**Risks it closes:** R-207, R-152.

| # | Question for the accountant | Current design answer | Evidence that closes it | Signer's answer |
|---|---|---|---|---|
| G1 | Do you agree with our definitions of gross sales and net sales? (Q-221) | Definitions adopted as in the glossary and FR-RPT | Accountant marks each definition "agree" on the printed definitions sheet | |
| G2 | To which business day does a sale belong? (Q-221) | Revenue on the settlement business day | Accountant confirms; a sample with a post-midnight payment is checked | |
| G3 | Does the monthly VAT summary give you what Mushak 9.1 needs? (Q-221) | Mushak 9.1-ready monthly VAT summary | Accountant fills a 9.1 draft from the sample summary without other data | |
| G4 | May a day be closed with open orders? (Q-404) | Day close needs every order settled, voided or carried over with a reason; dine-in sessions past the cutoff carry over; sync conflicts block the close | Accountant agrees; UAT shows the close blocked by a conflict and then cleared | |
| G5 | How should cash variance, paid-outs and refunds appear in the reports? | Variance with a note up to ±৳100, approval above it (BR-CSH-004); paid-out above ৳500 needs a manager (BR-CSH-003); refunds by a manager, above ৳5,000 by the owner (Q-227) | Accountant confirms the shift and day-close report layouts | |
| G6 | How are bKash and Nagad receipts reconciled? | Manual capture with a unique transaction ID and an "unverified" flag; statement reconciliation (FR-PAY-007, R-202) | Accountant confirms that the export columns match the MFS statement | |
| G7 | Which export format do you import? | CSV or Excel export (FR-RPT-011) | Accountant imports a sample file into their tool | |

**Signed when:** G1–G7 are confirmed and the UAT run (MS-7) reproduces one real pilot day's totals within ৳1 of the accountant's own calculation.

## 3. G-LEGAL — data protection and hosting (APR-004)
**Inputs to bring:**
- [ADR-015](../../11-adr/ADR-015-hosting-region.md): option A, Singapore primary with Mumbai backups; option D kept ready;
- the data inventory with the classification tags (NFR-PRIV-003, [security-architecture](../../07-architecture/security-architecture.md));
- the DPA template and the privacy-notice draft;
- [bangladesh-context §9](../../03-business-domain/bangladesh-context.md).

**Risks it closes:** R-501.

| # | Question for legal counsel | Current design answer | Evidence that closes it | Signer's answer |
|---|---|---|---|---|
| L1 | Is any restaurant data we hold "restricted" or subject to local-storage rules under the PDPO 2025? (Q-351) | R1 data minimization: QR guests are anonymous; no customer accounts until R2; only an optional name and phone for takeaway and an optional buyer name/BIN on invoices | Counsel's written opinion on each data class in the inventory | |
| L2 | May the data be hosted in Singapore with backups in Mumbai? (ADR-015) | Cross-border hosting with data minimization, classification tags, DPA and privacy notice; option D (BD-local storage for a restricted class) kept ready | Counsel confirms option A, or names the classes that need option D (then a change request) | |
| L3 | Is the DPA between us and the restaurant sufficient? | DPA template between the platform and the restaurant (security-architecture; Q-177); its roles and sub-processor list are drafted for counsel | Counsel approves the DPA text; the pilot owner signs it | |
| L4 | Is the privacy notice sufficient for guests and staff? | Privacy notice (Q-351, Q-177); proposed placement: the QR and takeaway pages and the staff onboarding, in Bangla and English (NFR-L10N-001) | Counsel approves the text; screenshots of the notice on the QR prototype | |
| L5 | Do we need to register with a regulator before go-live? | Unknown; to be stated by counsel | Counsel states yes or no; if yes, the steps go into the release checklist | |
| L6 | How fast must we answer a data-subject request? | Within 30 days (NFR-PRIV-002) | Counsel confirms the period | |
| L7 | May we keep staff PIN audit trails and financial records for ≥ 6 years? | Retention ≥ 6 years for financial and audit records (Q-118); personal data minimized (NFR-PRIV-001) | Counsel confirms that the retention matches the PDPO purpose-limitation rules | |

**Pilot-side evidence collected during the visit:** O13 in the owner interview (what customer data the restaurant keeps and uses today).

## 4. G-SITE — site survey and hardware (APR-005)
Use the [site-survey checklist](../../12-project-management/templates/site-survey-checklist.md) during day 1 and day 2 of the visit ([kit README §3](README.md)). The checklist covers the branch profile, power, network, devices, printing, cash drawer and edge-agent location. The pack below lists what each section must prove.

**Risks it closes:** R-404, R-504, R-505, R-506, R-105, R-306, R-106, R-153.

| # | Checklist section | Current design answer | Evidence that closes it | Signer's answer |
|---|---|---|---|---|
| S1 | A. Branch profile (Q-103) | Reference profile: 1 branch, 25 tables, 3 stations, ~150 items, 20 staff, 2 POS, 4 waiter devices, 2 KDS, 3 printers, peak ~120 orders/h | Filled section A plus the peak summaries from the [observation-sheet](observation-sheet.md); differences go into the discovery report | |
| S2 | B. Power (Q-003) | Network gear, edge agent, ≥ 1 POS and the KOT printers on a UPS ≥ 60 min | UPS model and measured runtime; list of what is on it; outage history (OSC-11 form) | |
| S3 | C. Network (Q-353) | Flat staff subnet, no client isolation, isolated guest Wi-Fi; router must not block private-IP DNS answers | Network probe result (DNS-rebinding test, client-isolation test, Wi-Fi coverage map); router model | |
| S4 | D. Devices (Q-180) | Windows 10/11 touch AIO POS; Android 12+ waiter phones and KDS; Chrome/Edge only; no Android POS with a built-in printer in R1 | Inventory of the existing devices with models and OS versions; which are reused and which are bought | |
| S5 | E. Printing and cash drawer (Q-312) | 80 mm ESC/POS LAN printers with `GS v 0` raster; Bangla rasterized by the edge agent; drawer through the receipt printer | Printer models and interfaces; each model checked against the [hardware-lab](../hardware-lab.md) supported list or sent for certification | |
| S6 | F. Edge agent location (Q-353) | Dedicated fanless mini-PC on Ubuntu Server LTS, on the UPS, managed by the platform, with a pre-imaged spare | Chosen location (ventilated, locked, near the switch), power and network ports available | |
| S7 | Local network access in the browser (R-505) | Permission granted during pairing; health check | Test on one pilot POS and one pilot phone during the visit | |

**Signed when:** the checklist's section G is signed by the tech lead and the pilot client, and the hardware order is placed from the [hardware-lab](../hardware-lab.md) supported list.

## 5. After the gates
- A **Changed** answer becomes a change request before Phase 3 work on that area starts; the default stays in the baseline until the change request is approved.
- When G-TAX confirms T8, T13 and T14, the product owner removes the "pending G-TAX" marks from CR-C10, CR-C25 and CR-C31 in the [detailed-design README](../README.md) through a change request.
- The answer-log rows for the gate questions get the signer and the date added.
