# Pilot Discovery — OSC Baseline Measurements

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [kit README](README.md), [observation-sheet](observation-sheet.md), [operational-workflows §5](../../03-business-domain/operational-workflows.md), [roadmap-and-releases](../../12-project-management/roadmap-and-releases.md), [non-functional](../../04-requirements/non-functional.md), [test-strategy](../../10-quality/test-strategy.md)

One form per success criterion OSC-01..12. OSC-01..12 are the R1 UAT exit criteria [Confirmed Q-110]. The before-system baselines are taken during the discovery visit [Confirmed Q-109] and fix the targets that are relative to the baseline (OSC-03, OSC-04, OSC-06, OSC-09). The same forms are filled again after 4 weeks of live use for MS-7 (pilot UAT sign-off).

## 0. Rules for all forms
- **Source** is one of: *observed* (the [observation-sheet](observation-sheet.md) rows), *records* (the till, void book, shift sheets, Z reports for the last 4 weeks), or *interview* (only when nothing else exists; mark it as an estimate).
- **Percentiles and medians** are computed by the QA lead from the raw rows; write the sample size next to each result. A result from fewer rows than the minimum sample is marked "indicative".
- **Peak** means the restaurant's lunch or dinner peak as recorded on the observation sheet.
- **Absolute targets** (OSC-01, 02, 05, 07, 08, 10, 11, 12) do not depend on the baseline, but the baseline is still recorded so the improvement can be reported.
- **Rounding:** times to the nearest second for OSC-01 and OSC-10, to the nearest 10 s elsewhere; money to the nearest taka.

## 1. Summary sheet
| OSC | Metric | Target | Baseline (today) | Sample | Source | Target value for UAT |
|---|---|---|---|---|---|---|
| OSC-01 | Order-to-kitchen | p95 ≤ 2 s online / ≤ 1 s LAN | | | | Absolute |
| OSC-02 | QR approval wait | median ≤ 2 min | | | | Absolute |
| OSC-03 | Ticket prep time (per station) | Baseline + no regression | | | | = baseline p50 per station |
| OSC-04 | Table turn (per party size, peak) | −10 % | | | | = 0.9 × baseline median |
| OSC-05 | Bill settle | median ≤ 5 min | | | | Absolute |
| OSC-06 | Void rate, "wrong order" reasons | −30 % | | | | = 0.7 × baseline rate |
| OSC-07 | Cash variance | ≤ ৳100 per shift or ≤ 0.2 % | | | | Absolute |
| OSC-08 | Discount leakage | 0 | | | | Absolute |
| OSC-09 | Rounds per dine-in session | +10 % | | | | = 1.1 × baseline mean |
| OSC-10 | Service-request response | median ≤ 90 s | | | | Absolute |
| OSC-11 | Offline continuity | 0 lost orders | | | | Absolute |
| OSC-12 | Staff onboarding | ≤ 1 h | | | | Absolute |

---

## OSC-01 — Order-to-kitchen time
- **Target:** p95 ≤ 2 s online; ≤ 1 s on LAN (same as NFR-PERF-003).
- **Definition in R1:** from the guest's QR submit or the waiter's send to the ticket visible at the station; the approval wait is excluded.
- **Measure today:** Form T, "1st order taken" → "1st order reaches kitchen" (the waiter's walk and handover). This is not comparable to the system measure, but it shows the gain from pain point P1.
- **Minimum sample:** 20 orders over at least 2 peaks.
- **After go-live:** from the system's own timestamps (ORDER placed → ticket shown on the KDS), as in TC-NFR-PERF-003-01.

| Peak | Orders timed | Median (s) | p95 (s) | Max (s) | Notes |
|---|---|---|---|---|---|
| | | | | | |

## OSC-02 — QR approval wait
- **Target:** median ≤ 2 min (escalation FR-QR-017).
- **Definition in R1:** QR submit → waiter or POS acceptance of the first round (BR-DIN-003).
- **Measure today:** no QR ordering exists at most pilots, so there is no direct baseline. Record the nearest proxy: Form T "Seated" → "1st order taken" (how long guests wait to order today).
- **Minimum sample:** 20 tables.

| Peak | Tables | Proxy median (min) | Proxy p90 (min) | QR in use today? (Y/N) | Notes |
|---|---|---|---|---|---|
| | | | | | |

## OSC-03 — Ticket preparation time
- **Target:** baseline + no regression, visible per station.
- **Definition in R1:** ticket FIRED → all items READY, per station.
- **Measure today:** Form K, "Ticket arrives" → "Ready at pass", grouped by station.
- **Minimum sample:** 15 tickets per station; 60 tickets in total.
- **UAT target:** the p50 per station must not be worse than the baseline p50 (a tolerance of +10 % covers the measurement change from a stopwatch to system timestamps).

| Station | Tickets | Median (min) | p90 (min) | Recalls / remakes | Notes |
|---|---|---|---|---|---|
| | | | | | |

## OSC-04 — Table turn time
- **Target:** −10 % against the baseline.
- **Definition in R1:** session OPEN → CLOSED, per party size, at peak.
- **Measure today:** Form T, "Seated" → "Table left" (the session close in R1 happens at payment or departure; record both "Paid" and "Table left" so either can be compared).
- **Minimum sample:** 20 tables at peak; at least 5 in each party-size band that occurs.
- **Party-size bands:** 1–2, 3–4, 5–6, 7+.

| Party band | Tables | Median seated → left (min) | Median seated → paid (min) | Notes |
|---|---|---|---|---|
| 1–2 | | | | |
| 3–4 | | | | |
| 5–6 | | | | |
| 7+ | | | | |

## OSC-05 — Bill settle time
- **Target:** median ≤ 5 min.
- **Definition in R1:** BILL_REQUESTED → SETTLED.
- **Measure today:** Form B and Form T, "Bill requested" → "Paid". Split the result by payment method because MFS payments are often slower.
- **Minimum sample:** 30 bills.

| Method | Bills | Median (min) | p90 (min) | Notes |
|---|---|---|---|---|
| Cash | | | | |
| Card | | | | |
| bKash / Nagad | | | | |
| Split | | | | |
| All | | | | |

## OSC-06 — Void rate
- **Target:** −30 % against the baseline for "wrong order" reasons.
- **Definition in R1:** voided items / total items, by reason.
- **Measure today:**
  - Records: the void book or till void report for the last 4 weeks, with item counts from the sales report.
  - Observed: Form V during peaks.
  - Map each reason to the R1 reason groups: *wrong order* (waiter or guest misunderstanding, wrong table, wrong modifier), *guest change*, *kitchen error*, *quality*, *other*.
- **Minimum sample:** 4 weeks of records; if none exist, the observed peaks are marked "indicative".

| Source | Period | Items sold | Voided — wrong order | Voided — other reasons | Wrong-order rate (%) | Notes |
|---|---|---|---|---|---|---|
| | | | | | | |

## OSC-07 — Cash variance
- **Target:** ≤ ৳100 per shift, or ≤ 0.2 % of cash sales (BR-CSH-004; Q-227 threshold ±৳100).
- **Definition in R1:** |counted − expected| per shift.
- **Measure today:** shift sheets or Z reports for the last 4 weeks; the closing count observed on day 1 (agenda 22:30–23:30).
- **Minimum sample:** 20 shifts.

| Shift date | Register | Cash sales (৳) | Expected (৳) | Counted (৳) | Variance (৳) | Variance (%) | Explained? |
|---|---|---|---|---|---|---|---|
| | | | | | | | |

## OSC-08 — Discount leakage
- **Target:** 0 discounts without a reason code or approval (enforced by FR-PRC-008 and FR-IAM-006).
- **Definition in R1:** discounts without a reason code or approval.
- **Measure today:** Form V plus the till's discount report for the last 4 weeks. Count the discounts with no written reason or no named approver.
- **Minimum sample:** 4 weeks of records, or every discount seen during the visit.

| Source | Period | Discounts (count) | Total (৳) | Without reason (count) | Without approver (count) | Leakage (%) |
|---|---|---|---|---|---|---|
| | | | | | | |

## OSC-09 — Average rounds per dine-in session
- **Target:** +10 % against the baseline (the QR effect).
- **Definition in R1:** orders per dine-in session.
- **Measure today:** Form T, "Rounds (count)"; if the till records add-on orders per table, also use the last 4 weeks of records.
- **Minimum sample:** 20 tables observed; records if available.

| Source | Sessions | Mean rounds | Median rounds | Notes |
|---|---|---|---|---|
| | | | | |

## OSC-10 — Service-request response time
- **Target:** median ≤ 90 s.
- **Definition in R1:** request OPEN → ACKNOWLEDGED (FR-DIN-008).
- **Measure today:** Form S, "Guest signals" → "Staff acknowledges".
- **Minimum sample:** 15 calls.

| Call type | Calls | Median (s) | p90 (s) | Notes |
|---|---|---|---|---|
| | | | | |

## OSC-11 — Offline continuity
- **Target:** 0 lost orders (NFR-REL-001, NFR-OFF-001).
- **Definition in R1:** orders taken during outages per outage minute; lost orders.
- **Measure today:**
  - Interview the manager (M13) and the owner (O11) about outages in the last 3 months: count, length, orders lost or comped.
  - Record each outage seen during the visit on Form I.
  - Take the ISP and power-cut history if the owner keeps one.
- **Minimum sample:** 3 months of history from interviews, marked as estimates.

| Period | Outages (internet) | Outages (power) | Longest (min) | Orders affected | Orders lost / redone | Source |
|---|---|---|---|---|---|---|
| | | | | | | |

## OSC-12 — Staff onboarding time
- **Target:** ≤ 1 hour for a new cashier or waiter to complete the core flows unaided (NFR-USAB-001).
- **Definition in R1:** time to complete the core flows unaided.
- **Measure today:** interview the manager (M12) and the owner (O15): how long a new hire takes on the current till before working alone. At UAT the scripted onboarding test uses the sandbox mode (FR-PLT-016).
- **Minimum sample:** the answers of 2 interviewees.

| Role | Current time to work alone (interview) | Training method today | Notes |
|---|---|---|---|
| Cashier | | | |
| Waiter | | | |

---

## 2. Sign-off
| Field | Value |
|---|---|
| Measured by (role) | QA lead |
| Dates and peaks covered | |
| Reviewed by | Product owner |
| Pilot client agrees the baselines (role code) | OWN-1 |
| Filed with | UAT plan for MS-7 |

When the baselines differ from what the reference profile suggests (for example a much higher void rate or slower turns), the product owner records the difference in the discovery report and raises a change request if a target needs to change. Q-110 fixed the targets, so changing one needs the pilot client's agreement.
