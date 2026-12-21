# Pilot Discovery — Peak-Hour Observation Sheet

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [kit README](README.md), [baseline-measurements](baseline-measurements.md), [interview-guides](interview-guides.md), [operational-workflows](../../03-business-domain/operational-workflows.md), [hardware-lab](../hardware-lab.md)

Timing and incident forms for the lunch and dinner peaks on both visit days. The raw rows here feed the OSC baseline forms in [baseline-measurements](baseline-measurements.md). Observers stay out of the way of service and never time or record guests by name or face ([kit README §4](README.md)).

## 1. Sampling rules
| Rule | Value |
|---|---|
| Peaks covered | At least one lunch peak (13:00–15:00) and one dinner peak (19:30–22:30); a second dinner peak if day 1 was quiet (fewer than 60 % of the usual covers, as the manager judges) |
| Clock | One synced phone clock per observer (set from network time at the start of each session); record **HH:MM:SS** |
| Table sample | Follow **every 3rd table** that is seated after the peak starts, up to 12 tables per peak; if one observer only, up to 8 |
| Ticket sample | At the kitchen, time **every ticket** for 30 minutes in the middle of each peak, then every 3rd ticket |
| Bill sample | Every bill request at the sampled tables, plus every 3rd bill at the counter |
| Minimum sample over the visit | 20 tables followed seated → left; 60 tickets; 30 bills; 15 service calls |
| Observer positions | Observer A: floor (sees waiter station and 6–8 tables); Observer B: pass and kitchen; the technical surveyor logs printer and network incidents |
| Missed events | Write "—" and a note; never estimate a time after the fact |
| Codes | Tables by the restaurant's own number; staff by role code (WTR-1); tickets by the printed number or a sequence S1, S2… |

## 2. Form T — Table journey (one row per sampled table)
Feeds OSC-01, OSC-04, OSC-05, OSC-09.

| Table | Covers | Seated | 1st order taken | 1st order reaches kitchen | 1st food served | Rounds (count) | Bill requested | Bill presented | Paid | Table left | Table reset | Waiter | Notes |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| | | | | | | | | | | | | | |

Definitions:
- **Order reaches kitchen:** the moment the ticket is in the station's hand, or the order is called out at the station.
- **Rounds:** each separate time the table orders more after the first order (the first order counts as round 1).
- **Bill requested:** the guest asks or signals; the observer marks the time seen, not the time the waiter reacts.
- **Paid:** cash handed over or payment confirmed.
- **Table reset:** the next party could be seated.

## 3. Form K — Kitchen tickets (one row per ticket)
Feeds OSC-01 and OSC-03.

| Ticket | Station | Items (count) | Ticket arrives | Cooking starts | Ready at pass | Picked up | Recalled / remade? | Reason | Notes |
|---|---|---|---|---|---|---|---|---|---|
| | | | | | | | | | |

Record the station as the restaurant names it (grill, curry, tandoor, drinks). One ticket for several stations gets one row per station.

## 4. Form B — Billing and payment (one row per bill)
Feeds OSC-05, OSC-07 and the payment mix (R-104).

| Bill | Table / takeaway | Bill requested | Bill printed | Paid | Method (cash / card / bKash / Nagad / other / split) | Amount band (< ৳1,000 / 1,000–3,000 / > 3,000) | MFS TrxID written down? (Y/N) | Split? (none / by item / equal / amount) | Rounded? (Y/N) | Reprint? (Y/N) | Notes |
|---|---|---|---|---|---|---|---|---|---|---|---|
| | | | | | | | | | | | |

Never record card numbers, phone numbers, PINs, OTPs or TrxID values — only the Y/N flag.

## 5. Form S — Service calls (one row per call)
Feeds OSC-10.

| Table | Call type (waiter / water / cutlery / bill / other) | Guest signals | Staff acknowledges | Done | Who | Notes |
|---|---|---|---|---|---|---|
| | | | | | | |

**Staff acknowledges** is the first sign a staff member has noticed: eye contact plus a nod, a word, or walking over.

## 6. Form V — Voids, comps and discounts
Feeds OSC-06 and OSC-08. Fill it from what is seen and from the void book or till report at the end of the peak.

| Time | Table / bill | Kind (void / remake / comp / discount / refund) | Item or amount | Reason (wrong order / guest change / kitchen error / quality / other) | Approved by (role or "none") | Recorded where (till / book / nowhere) |
|---|---|---|---|---|---|---|
| | | | | | | |

## 7. Form I — Infrastructure incidents
Feeds OSC-11, the [hardware-lab](../hardware-lab.md) printer list and the site survey.

| Time | Kind (printer jam / paper out / printer offline / internet down / Wi-Fi dead spot / power cut / UPS alarm / device freeze / other) | Device / location | Duration | What staff did | Orders affected (count) | Orders lost or redone (count) |
|---|---|---|---|---|---|---|
| | | | | | | |

## 8. Form W — Walks and waits (optional, observer A)
Tests pain point P2 (waiter bottleneck). For one waiter for 30 minutes at peak:

| Waiter | Minute | Walk to (till / pass / kitchen / bar / table) | Wait there (s) | Reason |
|---|---|---|---|---|
| | | | | |

## 9. Peak summary (fill it after each peak)
| Field | Value |
|---|---|
| Date, peak, observers | |
| Covers served (manager's count) | |
| Orders per hour at the busiest hour (till count or ticket count) | |
| Tables followed / tickets timed / bills / service calls | |
| Was this a normal peak? (manager's view, 1–5) | |
| Biggest bottleneck seen | |
| Incidents (count by kind) | |
| Surprises against the reference profile (Q-103) | |

Copy the summary into the discovery report. The raw forms go to the QA lead for [baseline-measurements](baseline-measurements.md).
