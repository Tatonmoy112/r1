# Template — Functional Requirement

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [requirements catalog](../../04-requirements/README.md), [dor-dod](../dor-dod.md), [test-case-template](test-case-template.md)

Copy this block for each requirement inside `docs/04-requirements/functional/FR-<AREA>.md`. The ID must already exist in the [catalog](../../04-requirements/README.md). After the baseline is approved, a new ID requires a change request.

---

### FR-<AREA>-<nnn> — <Short title>

| Field | Value |
|---|---|
| Release / priority | R? / P? |
| Status | Draft · Approved · In progress · Verified · Withdrawn |
| Tag | [Proposed] / [Confirmed] |
| Bounded context | <context> |
| Channels / fulfillment | e.g. POS, WAITER · DINE_IN, TAKEAWAY |
| Actors (role templates) | e.g. CASHIER, SUPERVISOR |
| Permissions | e.g. `ordering.order.void_item` |

**User story**
As a **<role>**, I want **<capability>** so that **<benefit>**.

**Description / rules of behavior**
- Inputs:
- Processing:
- Outputs / state transitions (reference [state-machines](../../06-domain-model/state-machines.md)):

**Acceptance criteria**
- **AC-1** Given <precondition>, when <action>, then <observable result>.
- **AC-2** …
- **AC-n** (negative) Given …, when …, then the request is rejected with `<ERROR_CODE>` and nothing changes.

**Business rules**
| ID | Rule |
|---|---|
| BR-<AREA>-<nnn> | … |

**Dependencies**: FR IDs, external services, hardware.
**Related NFRs**: NFR IDs.
**Edge cases**: EC IDs ([edge-cases](../../10-quality/edge-cases.md)).
**Workflows**: links to [05-workflows](../../05-workflows/README.md).
**Open questions / assumptions**: `[Open Q-nnn]`, `[Assumption R-nnn]`.
**Test cases**: `TC-<AREA>-<nnn>-01 …` (added in stage 2 before approval).
