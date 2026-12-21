# Pilot Discovery Kit (Q-109)

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [operational-workflows](../../03-business-domain/operational-workflows.md), [stakeholders-and-roles](../../03-business-domain/stakeholders-and-roles.md), [roadmap-and-releases](../../12-project-management/roadmap-and-releases.md), [open-questions](../../12-project-management/open-questions.md), [risk-register](../../12-project-management/risk-register.md), [site-survey checklist](../../12-project-management/templates/site-survey-checklist.md), [hardware-lab](../hardware-lab.md)

The kit for the **2-day on-site pilot discovery visit** in weeks 1–2 of Phase 2 [Confirmed Q-109]. The visit replaces assumptions with evidence from the real pilot restaurant before the build starts:
- the reference pilot profile (Q-103, R-101, R-506);
- the pain points (R-103);
- the payment mix (R-104);
- the approval structure (R-102).

It also measures the **before-system baselines** for the R1 UAT exit criteria OSC-01..12 [Confirmed Q-110], and collects what the four go-live gates need.

| File | Use |
|---|---|
| [interview-guides](interview-guides.md) | Semi-structured interviews per role |
| [observation-sheet](observation-sheet.md) | Peak-hour timing and incident forms |
| [baseline-measurements](baseline-measurements.md) | One form per OSC-01..12 |
| [gate-packs](gate-packs.md) | Question packs for G-TAX, G-ACCT, G-LEGAL and the G-SITE survey |
| [site-survey checklist](../../12-project-management/templates/site-survey-checklist.md) | Power, network, devices, printing, edge agent (G-SITE) |

## 1. Goals
1. **Confirm or correct the reference pilot profile**: tables, stations, menu size, staff, devices, payment mix, peak orders per hour.
2. **Validate the pain points P1–P8** in [operational-workflows §3](../../03-business-domain/operational-workflows.md) and the role and approval structure.
3. **Measure the baselines** for OSC-01..12 during at least one lunch peak and one dinner peak.
4. **Complete the site survey** (G-SITE) and collect the inputs for G-TAX, G-ACCT and G-LEGAL.
5. **Decide or narrow the remaining open questions** that need the pilot: Q-170 (PIN uniqueness), Q-200 (course firing).

## 2. Team and roles
| Role | Person | Responsibilities |
|---|---|---|
| Lead interviewer | Product owner | Owner, manager and accountant interviews; consent; daily debrief |
| Observer / timekeeper | QA lead | Observation sheet, OSC baselines, incident log |
| Technical surveyor | Tech lead or integration engineer | Site survey, network probe, printer and device inventory, photos (with permission) |
| Note-taker | Any team member | Interview notes in the agreed template, no audio of guests |

A team of 2 people is possible: the tech lead then also takes notes, and the QA lead also observes.

## 3. Agenda (2 days, timeboxed)
| When | Day 1 | Day 2 |
|---|---|---|
| 10:00–11:00 | Kick-off with the owner: goals, consent, privacy rules (§4), schedule | Accountant interview (60 min) |
| 11:00–12:30 | Opening observation (prep, float count, device start-up); site survey part 1: power and network | Site survey part 2: printers, drawer, devices, edge-agent location; network probe (DNS rebinding, client isolation) |
| 12:30–13:00 | Branch manager interview, part 1 | Cashier interview (30 min, before the peak) |
| 13:00–15:00 | **Lunch peak observation**: order and ticket timings, table turns, payments (observation sheet) | **Lunch peak observation**: second sample; focus on voids, discounts, bill settle |
| 15:00–16:30 | Kitchen and expo interview (after the peak); waiter interview | Owner interview, part 2: approvals, discounts, reports; gate questions |
| 16:30–17:30 | Data collection: menu export, last month's sales summary, current VAT invoice samples (redacted), shift and Z reports | Walk-through of the clickable prototypes with the owner, manager, cashier and waiter (first reactions only, logged as findings) |
| 19:30–22:30 | **Dinner peak observation** | Optional second dinner peak if day 1 was not representative |
| 22:30–23:30 | Closing observation: shift close, cash count, day close | Debrief with the owner: findings, next steps, open data requests |

The agenda follows the restaurant's real trading hours ([operational-workflows §1](../../03-business-domain/operational-workflows.md)); shift it if the pilot's peaks differ.

## 4. Consent and privacy rules
- **Staff consent:** each interviewee agrees verbally after hearing the purpose. They may skip any question. Names are replaced by role codes (for example CSH-1, WTR-2) in all notes.
- **No recording of guests:** no audio, video or photos of guests. Observation notes record times and counts only, never guest names, phone numbers or faces.
- **No real personal data leaves the site:**
  - VAT invoice samples are photographed only with the owner's permission, with buyer details redacted.
  - Sales exports are aggregated (totals by hour or day) and contain no customer data.
- **Photos** of devices, network gear, printers and the counter layout are taken only with the owner's permission, never with screens showing personal or payment data.
- **Payment data:** card numbers, bKash/Nagad PINs or OTPs are never recorded. Transaction IDs are noted only as counts or a "present / absent" flag.
- **Storage:**
  - Notes are kept in the project workspace, access-restricted, and deleted 90 days after the discovery report is approved.
  - Photos are deleted once the site-survey record is signed.

  These rules follow NFR-PRIV-001 and test-strategy §4 "Test data rules".

## 5. Outputs
| Output | Owner | Goes to |
|---|---|---|
| **Discovery report**: profile, pain points, payment mix, approval structure, prototype feedback, surprises | Product owner | Phase 2 record; R-101/R-103/R-104/R-102/R-506 updated in the risk-register |
| **OSC baseline sheet** (all 12 forms filled) | QA lead | UAT plan (MS-7); target values for OSC-03/04/06/09 calculated from it |
| **Site-survey record** (signed) | Tech lead | G-SITE (APR-005), hardware-lab model list |
| **Gate packs** filled with answers and evidence | Product owner | G-TAX (APR-003), G-ACCT (APR-006), G-LEGAL (APR-004) |
| **Change requests** for every finding that changes the baseline (profile, rules, settings, screens) | Product owner | change-control, decided before Phase 3 |
| Decisions for Q-170 and Q-200 (or the evidence for them) | Product owner | open-questions answer log |

## 6. How findings map to the go-live gates
```mermaid
flowchart LR
  v["2-day visit"] --> s["Site survey + network probe"] --> GS["G-SITE (APR-005)"]
  v --> t["VAT samples, tax questions"] --> GT["G-TAX (APR-003)"]
  v --> a["Sales and Z reports, accountant interview"] --> GA["G-ACCT (APR-006)"]
  v --> l["Data handled, owner consent, privacy notice draft"] --> GL["G-LEGAL (APR-004)"]
  v --> o["Observation + OSC forms"] --> U["UAT baselines (MS-7)"]
  v --> i["Interviews + prototype walk-through"] --> CR["CRs and discovery report"]
```
