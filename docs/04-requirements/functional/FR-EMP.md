# FR-EMP — Workforce

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-IAM](FR-IAM.md) · [FR-RPT](FR-RPT.md) · [scope-and-mvp](../../01-overview/scope-and-mvp.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | **Identity & Access**, Workforce sub-area |
| Owns | AttendanceRecord, AttendanceCorrection, ShiftSchedule (R3) |
| Depends on | IAM (StaffProfile), Organization (branches, devices), Reporting |
| Out of scope | Payroll, leave management, recruitment, HR documents. **[Proposed]** out of scope for the platform; integrate with HR systems if requested. |

None of these requirements are in the R1 pilot. They are specified to R2/R3 depth.

## 2. Requirements

### FR-EMP-001 — Staff clock-in/clock-out on a registered device
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As a WAITER, I want to clock in on the POS with my PIN when I arrive, so that my hours are recorded.
- **Details:**
  - An AttendanceRecord stores user, branch, device, clock-in, clock-out and source (DEVICE or MANUAL).
  - Only one open record per user.
  - Optional photo capture [Open Q-172].
  - Works offline: the record is queued in the outbox (FR-SYN-003).
- **Acceptance criteria:**
  - AC-1: Given no open record, when the user clocks in, then a record opens with the server time (or the client time flagged offline).
  - AC-2: Given an open record, when the user clocks in again, then `ALREADY_CLOCKED_IN`.
  - AC-3: Given the setting `attendance.require_clock_in_for_pos=true`, when a non-clocked-in user logs into POS, then they are prompted to clock in.
- **Business rules:** BR-EMP-001
- **Depends on:** FR-IAM-002, FR-SYN-003

### FR-EMP-002 — Timesheet report per staff and branch
`Release: R2 · Priority: P1 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want weekly hours per staff member, exportable.
- **Details:** Aggregated hours by day and week, flags for missing clock-outs, export via FR-RPT-013.
- **Acceptance criteria:**
  - AC-1: Given records for a week, then the report shows total hours per staff, and records missing a clock-out are flagged.
- **Business rules:** BR-EMP-002
- **Depends on:** FR-RPT-013

### FR-EMP-003 — Staff shift scheduling
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As an HR_MANAGER, I want to plan who works which shift.
- **Details:** A weekly roster per branch with roles and published notifications. Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given a published roster, then assigned staff see their shifts in the app.
- **Business rules:** BR-EMP-003
- **Depends on:** FR-NTF-001

### FR-EMP-004 — Staff performance metrics (orders, sales, service times)
`Release: R2 · Priority: P2 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want sales and service metrics per waiter and cashier.
- **Details:** Derived from item attribution (FR-ORD-021), service-request times (FR-DIN-009) and voids/discounts. The report is in FR-RPT-008.
- **Acceptance criteria:**
  - AC-1: Given a week of orders, then per-waiter sales, average check, voids and average service-request response time are shown.
- **Business rules:** BR-EMP-004
- **Depends on:** FR-RPT-008, FR-ORD-021

### FR-EMP-005 — Attendance corrections with approval
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As a staff member who forgot to clock out, I want to request a correction that a manager approves.
- **Details:** A correction request holds the original values, the proposed values and a reason, with approval by BRANCH_MANAGER/HR_MANAGER. The original is kept (append-only). Detail when planned.
- **Acceptance criteria:**
  - AC-1: Given an approved correction, then the timesheet uses the corrected values and the history shows both.
- **Business rules:** BR-EMP-005
- **Depends on:** FR-AUD-001

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-EMP-001 | A user may have at most one open attendance record. | [Proposed] | FR-EMP-001 |
| BR-EMP-002 | Records without clock-out after 16 h are flagged, never auto-closed silently. | [Proposed] | FR-EMP-002 |
| BR-EMP-003 | Schedules are informational; they do not block login unless configured. | [Proposed] | FR-EMP-003 |
| BR-EMP-004 | Performance metrics use original item attribution, not current waiter assignment. | [Proposed] | FR-EMP-004 |
| BR-EMP-005 | Attendance corrections never overwrite originals. | [Proposed] | FR-EMP-005 |

## 4. Data touched

| Entity | Owned / read |
|---|---|
| AttendanceRecord, AttendanceCorrection, ShiftSchedule | Owned |
| StaffProfile | Read (IAM) |
| Order items, service requests | Read via Reporting projections |

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `workforce.attendance.clock` (self) | all staff roles |
| `workforce.attendance.view` | BRANCH_MANAGER, HR_MANAGER, OWNER |
| `workforce.attendance.correct_approve` | BRANCH_MANAGER, HR_MANAGER |
| `workforce.schedule.manage` | BRANCH_MANAGER, HR_MANAGER |

## 6. Open questions

| ID | Question |
|---|---|
| Q-172 | Is photo capture at clock-in desired (buddy-punching prevention), and is it acceptable under the client's privacy policy? |
