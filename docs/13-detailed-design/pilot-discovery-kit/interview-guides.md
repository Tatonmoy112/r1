# Pilot Discovery — Interview Guides

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [kit README](README.md), [observation-sheet](observation-sheet.md), [gate-packs](gate-packs.md), [operational-workflows](../../03-business-domain/operational-workflows.md), [stakeholders-and-roles](../../03-business-domain/stakeholders-and-roles.md), [business-rules](../../04-requirements/business-rules.md), [open-questions](../../12-project-management/open-questions.md), [risk-register](../../12-project-management/risk-register.md)

Semi-structured interviews for the six pilot roles. Each guide lists the objectives, the open questions with the design assumption each one tests, probes, and what to watch for during the shift. Ask the questions in plain language, in Bangla or English as the interviewee prefers; the IDs are for the note-taker only.

## 0. How to run an interview
- **Length:** 30–60 minutes (see the agenda in the [kit README §3](README.md)). Never during a peak.
- **Consent first:** read the consent script below; record only the role code (OWN-1, MGR-1, CSH-1, WTR-1, KIT-1, ACC-1).
- **Ask about the last real shift**, not about the ideal: "Tell me about yesterday's dinner" gives better evidence than "How do you usually…".
- **Do not sell the system.** Prototypes are shown only in the day-2 walk-through, after the interviews.
- **Note-taking template:** one row per answer.

  | # | Question ref | Answer (verbatim key phrases) | Evidence seen (doc, screen, count) | Confirms / contradicts | Follow-up |
  |---|---|---|---|---|---|

- **Consent script:** "We are designing an ordering and billing system for this restaurant. We want to learn how work happens today. There are no right or wrong answers, and you can skip any question. We write down your role, not your name, and we do not record guests."

Each finding that contradicts an assumption becomes a line in the discovery report and, if it changes the baseline, a change-request candidate.

## 1. Owner (OWN)
**Objectives:**
- confirm the business profile and the pain points that matter most to the owner (R-101, R-103);
- confirm the approval structure and role limits (R-102, Q-104, Q-227);
- confirm which reports the owner actually reads;
- collect the inputs for G-TAX and G-LEGAL (see [gate-packs](gate-packs.md)).

| # | Question | Assumption it tests |
|---|---|---|
| O1 | What are the three problems that cost you the most money or the most stress today? | Pain points P1–P8 (R-103) |
| O2 | How many tables, covers, staff and menu items do you run? How many orders at the busiest hour? | Reference profile Q-103 (R-506) |
| O3 | Which channels do you sell through today: dine-in, takeaway, phone, delivery apps? Which do you want in the next six months? | Channel scope; FR-TKW-001 |
| O4 | Who may give a discount, void an item, refund or take cash out of the drawer, and up to what amount? | Q-227 limits; FR-PRC-008, FR-CSH-003, BR-CSH-003 |
| O5 | When you are the one approving, do you approve your own actions? Would you mind that being flagged in a report? | Q-104 (self-approval allowed, flagged) |
| O6 | How do you find out today what was sold, voided or discounted yesterday? What would you look at every morning? | FR-RPT-001, FR-RPT-005; pain point P5 |
| O7 | How do you check the cash against sales at the end of the night? How large are the differences you see? | OSC-07; BR-CSH-004 |
| O8 | Do guests order by themselves anywhere today (QR, phone, app)? Would you let guests order from the table? What worries you about it? | QR ordering; BR-DIN-003, BR-QR-002, R-205 |
| O9 | Should the first QR order of each table be accepted by a waiter, or go straight to the kitchen? | BR-DIN-003; FR-ORD-005 |
| O10 | How often do you change prices or the menu, and who does it? | Pain point P8; FR-CAT-012 |
| O11 | What happens today when the internet goes down? And when the power goes? How long do outages last? | R-105, R-150; NFR-OFF-001 |
| O12 | Do you use an NBR-issued EFD/SDC or any fiscal device? Who prepares the VAT return? | Q-008, R-503; G-TAX |
| O13 | What customer data do you keep (phone numbers, names, addresses)? Do you send SMS or offers? | G-LEGAL Q-351; FR-CUS-001, NFR-PRIV-001 |
| O14 | Who else must agree before a new system goes live: partner, accountant, landlord, franchise? | Approval structure (R-102) |
| O15 | How many hours can staff spend on training before go-live? | OSC-12 (onboarding ≤ 1 h); FR-PLT-016 |

**Probes:** "Can you show me the last report you looked at?" · "When did that last happen?" · "What did it cost?"

**Watch for:** who the staff call when something goes wrong; whether the owner is on site at peaks; whether the owner uses a phone or a PC for reports.

## 2. Branch manager (MGR)
**Objectives:**
- understand shift structure, the opening and closing routine, and overrides (FR-CSH-002, FR-CSH-006, FR-IAM-006);
- find how floor problems are handled: delays, complaints, comps;
- collect the evidence for Q-170 and Q-200.

| # | Question | Assumption it tests |
|---|---|---|
| M1 | Walk me through opening: who counts the float, who turns on what, how long does it take? | FR-CSH-002; BR-CSH-001 |
| M2 | How many shifts and registers run in a day? What happens to open tables at shift change? | FR-CSH-006 |
| M3 | Walk me through closing the day. What must be finished before you can close? What if a table is still open at closing time? | Q-404 (day close); FR-CSH-004 |
| M4 | How do you approve a discount, void or refund today: signature, word of mouth, nothing? | FR-IAM-006; R-154 |
| M5 | Do staff share a till login or PIN? Would two staff ever choose the same PIN if they could? | Q-170 (PIN uniqueness); FR-IAM-002, R-154 |
| M6 | How do you assign tables to waiters? Do waiters swap or cover each other's tables? | FR-DIN-002; FR-WTR-002 |
| M7 | When a guest asks for the bill, how long until they have paid? Where is the delay? | OSC-05; pain point P3 |
| M8 | How often are items voided because they were ordered wrong? What are the usual reasons? | OSC-06; FR-RPT-005 |
| M9 | Do you hold mains until starters are finished? Who tells the kitchen to start them? Is it ever on a timer? | Q-200 (course firing); FR-KIT-007 |
| M10 | Do you merge or split tables or bills? How often, and how do you split: by item, equally, by amount? | Q-251; FR-BIL-002, R-204 |
| M11 | What happens to orders when the printer jams or runs out of paper? | BR-SYN-008; FR-POS-007 |
| M12 | How do new staff learn the till today, and how long until they work alone? | OSC-12; FR-PLT-016 |
| M13 | When internet or power fails during a peak, what do you do? Is there a paper fallback? | R-306; NFR-OFF-001, FR-SYN-007 |

**Probes:** "Show me the shift report from last night." · "Who decided that rule?"

**Watch for:** the paper forms in use (void book, float sheet, handover notes) — ask to photograph a blank one.

## 3. Cashier (CSH)
**Objectives:**
- understand billing, VAT invoice issue, payment methods and the cash drawer routine;
- measure where billing time goes (pain point P3) and the real payment mix (R-104);
- collect the evidence for split checks and MFS capture.

| # | Question | Assumption it tests |
|---|---|---|
| C1 | Show me how you make a bill today, from the moment the waiter asks for it. | FR-BIL-005; OSC-05 |
| C2 | How is VAT calculated and printed on the bill? Is the price on the menu with or without VAT? | Q-007, Q-114; G-TAX |
| C3 | What number does the invoice carry? Who controls the numbering? What happens if you reprint? | Q-116, Q-115; BR-BIL-012 |
| C4 | Out of 10 bills on a normal evening, how many are cash, card, bKash, Nagad, other? | Payment mix (R-104); FR-PAY-001 |
| C5 | How do you record a bKash or Nagad payment today? Do you write down the transaction ID? Have you ever had a fake or wrong one? | FR-PAY-007; R-202 |
| C6 | How do you handle a bill paid partly in cash and partly by bKash? | FR-PAY-005 |
| C7 | How do you give change when you do not have small notes? Do you round? | Q-155 (rounding line); FR-PAY-002 |
| C8 | How often do guests split the bill, and how? | Q-251, Q-262; FR-BIL-002 |
| C9 | What do you do when a bill is wrong after it was printed? | FR-BIL-006 (credit note); Q-115 |
| C10 | Who can open the drawer without a sale? How do you record cash taken out? | BR-CSH-002, BR-CSH-003; FR-CSH-003 |
| C11 | How long does the end-of-shift count take? How big is a normal difference? | OSC-07; BR-CSH-004, FR-CSH-004 |
| C12 | Has a waiter ever collected payment at the table? Should they? | CR-C31 (waiter payment); FR-WTR-012 |

**Probes:** "Can I see a blank bill and a printed one with the buyer details covered?" · "What did you do the last time the printer failed?"

**Watch for:** queues at the counter; typing or handwriting of amounts; calculator use; the drawer left open.

## 4. Waiter (WTR)
**Objectives:**
- understand order taking, the walk to the kitchen and the till, and service requests (pain points P1, P2);
- test the waiter-phone assumptions;
- collect the evidence for QR approval and "served" marking.

| # | Question | Assumption it tests |
|---|---|---|
| W1 | Walk me through your last table, from seating to payment. | Dine-in flow; OSC-01, OSC-04 |
| W2 | How does an order get to the kitchen today: paper, verbal, till? How long does it take you? | Pain point P1; OSC-01 |
| W3 | How many tables do you look after at peak? How often are you waiting at the till or the pass? | Pain point P2; FR-WTR-002 |
| W4 | How do you tell the kitchen about allergies or "no onion" requests? Do things go wrong? | FR-CAT-008; modifiers |
| W5 | How do you know a dish is ready? Who carries it? | FR-KIT-012; FR-WTR-007 |
| W6 | How do guests call you? How long do they wait? | OSC-10; FR-DIN-008 |
| W7 | When a guest adds a second round, what do you do? | OSC-09 |
| W8 | Do you have a smartphone at work? Android or iPhone? Would you use a shop phone if given one? | Q-180 device matrix; FR-WTR-005 |
| W9 | Is the Wi-Fi good everywhere you serve, including outside and upstairs? | Q-003; R-105 |
| W10 | If guests ordered from a QR code, what would worry you? Would you want to check their first order? | BR-DIN-003; OSC-02, FR-QR-017 |
| W11 | How do tips or service charge work today? | Q-113 (service charge 0 %); FR-PRC-005 |

**Probes:** "Show me your order pad." · "What was the last wrong order and why?"

**Watch for:** walks to the till per order; how waiters mark items as served; pocket notes.

## 5. Kitchen and expo (KIT)
**Objectives:**
- understand stations, ticket flow, timing and recall (pain points P1, P6);
- set the KDS layout and printer assumptions;
- collect the evidence for Q-200 and ticket aging.

| # | Question | Assumption it tests |
|---|---|---|
| K1 | Which stations do you run (grill, curry, tandoor, drinks…)? Who decides which station makes an item? | 3 stations (Q-103); FR-KIT-006 |
| K2 | How do tickets reach you today? Do you keep a paper copy? | FR-KIT-006; FR-INT-001 |
| K3 | How do you know which order to cook first? | FR-KIT-010 aging |
| K4 | How long should a main take? When does a ticket count as late? | OSC-03; FR-KIT-010 thresholds |
| K5 | When a dish is sent back or remade, how is that recorded? | FR-KIT-004 (recall); OSC-06 |
| K6 | Do starters and mains go out at different times? Who tells you to start the mains? | Q-200; FR-KIT-007 |
| K7 | Could you read a screen from where you cook? Heat, grease, steam, light? Where could a screen go? | KDS placement (hardware-lab §4.6); FR-KIT-011 |
| K8 | Do you want paper tickets too, even with a screen? | FR-KIT-015 (printer fallback) |
| K9 | Do ticket items need Bangla names? Who reads English? | NFR-L10N-003; R-106, R-153 |
| K10 | What happens in the kitchen when the power goes? | R-306; UPS coverage Q-003 |
| K11 | How do you tell the floor something has run out? | Item availability (86); FR-CAT-012 |

**Probes:** "Show me a ticket from tonight." · "Where does the printer sit, and how often does it jam?"

**Watch for:** ticket rails, paper spikes, verbal calls; the distance from the pass to the stations; heat and grease near the possible screen spots.

## 6. Accountant (ACC)
**Objectives:**
- agree the metric definitions and the VAT outputs (Q-221, R-207);
- confirm the day-close rule (Q-404);
- confirm the invoice and numbering design with the evidence the tax advisor needs ([gate-packs](gate-packs.md) G-TAX, G-ACCT).

| # | Question | Assumption it tests |
|---|---|---|
| A1 | Which reports do you get from the restaurant today, and in what format? | FR-RPT-001, FR-RPT-002, FR-RPT-011 |
| A2 | How do you define gross and net sales? Are discounts, service charge and VAT inside or outside each? | Q-221 definitions |
| A3 | Which business day does a sale belong to when the guest pays after midnight? | Q-221 (settlement business day) |
| A4 | What do you need for the monthly VAT return (Mushak 9.1)? | Q-221 (Mushak 9.1-ready summary) |
| A5 | What must appear on the VAT invoice? Which Mushak form is used today? | Q-115; G-TAX |
| A6 | How should invoices be numbered: one series per branch, per till, per year? Does the number reset on 1 July? | Q-116, Q-206; CR-C10 |
| A7 | How should a wrong invoice be corrected? | Q-115 (credit note, Mushak 6.7); FR-BIL-006 |
| A8 | How long must you keep the records? | Q-118 (≥ 6 years) |
| A9 | Can a day be closed while an order is still open? What should happen to it? | Q-404 |
| A10 | How do you treat bKash/Nagad receipts and fees? How do you reconcile them? | FR-PAY-007; R-202 |
| A11 | How do you treat cash variances, paid-outs and refunds in the books? | BR-CSH-002, BR-CSH-004; FR-CSH-008 |
| A12 | What export format can you import: Excel, CSV, accounting software? | FR-RPT-011 |

**Probes:** "Can I see a redacted VAT return or a monthly summary?" · "Has the NBR ever asked about invoice numbering?"

**Watch for:** spreadsheets kept by hand next to the till system — they show which definitions the accountant trusts.

## 7. After the interviews
1. Same evening: the note-taker types up the notes; the product owner marks each answer **confirms**, **contradicts** or **new**.
2. Contradictions go into the discovery report with the ID they affect (Q, R, BR or FR).
3. Answers for Q-170 and Q-200 go to the open-questions answer log as proposals for the PO to decide.
4. Answers for the gates go into [gate-packs](gate-packs.md).
