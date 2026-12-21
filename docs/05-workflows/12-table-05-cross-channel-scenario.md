# 12 — Table 05: One Visit Across Channels

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [01 QR](01-qr-dine-in.md), [02 waiter](02-waiter-table-service.md), [06 split bill](06-split-bill-and-payment.md), [conceptual-erd](../06-domain-model/conceptual-erd.md), [state-machines](../06-domain-model/state-machines.md)

## Purpose
This traces the demo plan's reference scenario (§9) end to end. It proves that QR, waiter and POS activity for one visit share **one dining session**, while each item keeps its **source attribution**, each station works **independently**, and money is settled through **two checks** paid by different methods. It is the R1 pilot acceptance scenario and is meant to be automated as an E2E test.

## Cast
Party of four at Table 05 (seats 1–4). Guest A (seat 1) and Guest B (seat 3) use QR on their phones. Waiter Rahim. Kitchen station **Grill**, station **Bar**. Cashier Nusrat. Products:
- Chicken Burger ৳250 → Grill
- French Fries ৳120 → Grill
- Lemon Soda ৳90 → Bar

QR mode is order-enabled with **staff approval**. Service charge 5%, VAT 5% (both illustrative [Verify]).

## Sequence (condensed)

```mermaid
sequenceDiagram
  autonumber
  actor W as Waiter Rahim
  actor GA as Guest A (QR)
  actor GB as Guest B (QR)
  participant CORE as Core (Ordering/Pricing)
  participant GR as KDS Grill
  participant BR as KDS Bar
  actor C as Cashier Nusrat

  W->>CORE: OpenSession(T05, 4 guests)
  GA->>CORE: SubmitOrder O1: 2x Chicken Burger
  GB->>CORE: SubmitOrder O2: 4x Lemon Soda
  W->>CORE: Accept O1, O2
  W->>CORE: SubmitOrder O3: 2x Fries (waiter)
  CORE-->>GR: ticket G1 (O1 burgers) + G2 (O3 fries)
  CORE-->>BR: ticket B1 (O2 sodas)
  BR->>CORE: bump B1 READY
  GR->>CORE: bump G2 READY, then G1 READY
  W->>CORE: MarkServed (sodas, fries, burgers)
  GA->>CORE: SubmitOrder O4: 4x Lemon Soda (round 2)
  W->>CORE: Accept O4
  CORE-->>BR: ticket B2
  BR->>CORE: bump B2 READY
  W->>CORE: MarkServed
  GA->>CORE: RequestBill
  W->>CORE: SplitCheck by seat: C2 (seats 1-2), C3 (seats 3-4)
  C->>CORE: Pay C2 cash, Pay C3 bKash (manual ref)
  CORE-->>W: session SETTLED
  W->>CORE: CloseSession, later MarkTableClean
```

## Step-by-step state trace

| # | Demo step | Command (actor, channel) | Entities created / changed | Resulting states |
|---|---|---|---|---|
| 1 | Four customers sit; waiter opens a dining session | `OpenSession` (Rahim, WAITER) | DiningSession S1 (guests 4, waiter Rahim); SessionTable S1↔T05 | S1 **OPEN**; T05 **OCCUPIED** |
| 2 | Guest A scans QR and orders two burgers | Scan → SessionGuestToken tA; `SubmitOrder` O1 (Guest A, QR) | O1 in S1; items I1, I2 (Chicken Burger, seat 1 & 2 [Assumption R-252: guest picks seats or leaves blank], `source_channel=QR`, `source_token=tA`) | O1 **SUBMITTED**; items **PENDING** |
| 3 | Guest B scans the same QR and orders drinks | token tB; `SubmitOrder` O2 (Guest B, QR) | O2 in S1; I3–I6 Lemon Soda (seats 1–4) | O2 **SUBMITTED** |
| — | (approval) Waiter accepts QR orders. The first QR round of a session always needs staff acceptance; later rounds follow the branch auto-accept setting (pilot default: require acceptance) [Confirmed Q-213] | `AcceptOrder` O1, O2 (Rahim, WAITER) | Approvals recorded on the order timeline | O1, O2 **ACCEPTED → IN_PROGRESS** (auto-fire); items **FIRED** |
| 4 | Waiter adds fries | `SubmitOrder` O3 (Rahim, WAITER) | O3 in S1; I7–I8 Fries (`source_channel=WAITER`) | O3 **ACCEPTED → IN_PROGRESS**; I7–I8 **FIRED** |
| 5 | Burgers and fries go to the kitchen, drinks to the bar | Kitchen handles `ordering.item.fired` | Tickets: G1 (Grill: I1–I2, fire_key O1/r1/Grill), G2 (Grill: I7–I8), B1 (Bar: I3–I6) | G1, G2, B1 **NEW**; KOTs printed via edge agent |
| 6 | Each item is marked ready independently | `BumpTicket` B1 (Bar); `BumpItem` I7–I8, then I1–I2 (Grill) | Ticket and item updates | B1 **DONE**, items I3–I6 **READY**; later G2, G1 **DONE**. Order O3 kitchen status READY before O1. Expo shows the table READY only when every station is done for the fired items. |
| 7 | Waiter serves and records service | `MarkServed` (Rahim) | Item updates | I1–I8 **SERVED**; O1, O2, O3 **FULFILLED** (fulfillment SERVED) |
| 8 | Another round of drinks via QR | `SubmitOrder` O4 (Guest A, QR) → accept → fire | O4; I9–I12 Lemon Soda; ticket B2 (Bar) | O4 **IN_PROGRESS** → after serve **FULFILLED**; S1 still **OPEN** |
| 9 | Customers request two separate bills | `RequestBill` (Guest A, QR); `SplitCheck` by seat (Rahim) | Check C1 created, then VOIDED (no payments); C2 (seats 1–2), C3 (seats 3–4); CheckLines allocate I1–I12 by seat | S1 **BILL_REQUESTED**; T05 **BILL_REQUESTED**; C2, C3 **OPEN** |
| 10 | Cashier collects one cash and one digital payment | `TakePayment` C2 CASH; `TakePayment` C3 BKASH manual ref (Nusrat, POS) | Payments P1 (cash, in Nusrat's shift), P2 (MFS, ref); Invoices INV-n, INV-n+1 | P1, P2 **CAPTURED**; C2, C3 **PAID**; O1–O4 payment status **PAID**, then **CLOSED** |
| 11 | Bills settled, session closes, table released | derived settle; `CloseSession` (Rahim); `MarkTableClean` | Guest tokens tA, tB revoked | S1 **SETTLED → CLOSED**; T05 **CLEANING → AVAILABLE** |

## Worked check totals (illustrative; calculation order per [workflow 06](06-split-bill-and-payment.md))

| Check | Lines | Subtotal | Service 5% | VAT 5% on (subtotal + service) | Total |
|---|---|---|---|---|---|
| C2 (seats 1–2) | 2 × Burger 500, 1 × Fries 120, 2 × Soda (R1) 180, 2 × Soda (R2) 180 | ৳980.00 | ৳49.00 | ৳51.45 | ৳1,080.45 invoice total; cash payment ৳1,080 with a separate "Rounding −৳0.45" line after the invoice total, outside the VAT base [Confirmed Q-155 · G-TAX] |
| C3 (seats 3–4) | 1 × Fries 120, 2 × Soda (R1) 180, 2 × Soda (R2) 180 | ৳480.00 | ৳24.00 | ৳25.20 | ৳529.20 (MFS: no cash rounding) |

The 5% service charge is illustrative; the pilot default is 0%. Calculation order (VAT on subtotal + service charge) [Confirmed Q-113 · G-TAX]. Each check gets one Mushak 6.3 invoice from the cashier's register series [Confirmed Q-262 · G-TAX]. Splitting by seat moves whole lines; no fractional quantities in R1 [Confirmed Q-251 · G-TAX].

[Assumption R-252] The fries and round-2 sodas were allocated by seat because the waiter or guests set seat numbers. Unseated items are moved whole to one check during the split, or left on one check and paid by split tender ([Confirmed Q-251]: no fractional quantities in R1).

## What the scenario proves

| Principle | Evidence in the trace |
|---|---|
| Many interfaces, one engine | QR (O1, O2, O4) and waiter (O3) orders run through the same SubmitOrder, Pricing and Kitchen path; POS takes payment against the same checks |
| Table ≠ order | One session S1 groups four orders O1–O4 |
| Order ≠ one kitchen ticket | O1–O4 produced G1, G2, B1, B2 across two stations |
| Item-level readiness | Bar and Grill bumped independently; order readiness is derived |
| Customer ≠ one bill | Two checks by seat |
| Order ≠ one payment | Cash and MFS against different checks, both covering lines from O1–O4 |
| Payment ≠ served | Items were SERVED before any payment existed; payment status is independent |
| Source attribution | Each item keeps `source_channel`, token/device and user for reporting ("QR vs waiter" sales, FR-RPT-002) and audit |

## Variations to test
1. Same scenario with **QR auto-accept** (no step "approval").
2. Waiter **voids** one burger after it is PREPARING → approval + waste flag, check excludes it.
3. Branch internet drops between steps 6 and 8. Waiter and KDS continue over the LAN. Guest A's QR round 2 is **not possible** (QR needs the cloud), so the waiter enters it instead ([workflow 09](09-offline-and-resync.md)).
4. Guest B pays C3 online via QR in R2 (gateway) instead of MFS manual.

## Requirements covered
FR-DIN-002, FR-DIN-003, FR-DIN-007, FR-QR-004…FR-QR-011, FR-WTR-002…FR-WTR-009, FR-ORD-001, FR-ORD-005, FR-ORD-006, FR-ORD-021, FR-ORD-022, FR-ORD-023, FR-KIT-001…FR-KIT-003, FR-KIT-009, FR-BIL-001, FR-BIL-002, FR-BIL-005, FR-PAY-002, FR-PAY-004, FR-PAY-007, FR-RPT-002.
