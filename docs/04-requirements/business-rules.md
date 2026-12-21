# Business Rules Index

> Status: Baseline v1.1 · Lifecycle stage: 2 — Document · **Generated** index of all business rules defined in the [functional requirement files](functional/) (do not edit by hand; edit the rule in its FR file and regenerate) · Related: [requirements catalog](README.md), [permissions-matrix](permissions-matrix.md)

Business rules are owned by the FR file of their area; this index lets reviewers and testers see every rule in one place. **Total rules: 281.**

## BR-AUD

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-AUD-001 | Audit entries are insert-only at the database permission level. | [Proposed] | FR-AUD-001 | [FR-AUD](functional/FR-AUD.md) |
| BR-AUD-002 | Financial audit entries commit atomically with the financial change. | [Proposed] | FR-AUD-001 | [FR-AUD](functional/FR-AUD.md) |
| BR-AUD-003 | Secrets, passwords, PINs, tokens and card data are never written to audit entries. | [Proposed] | FR-AUD-001 | [FR-AUD](functional/FR-AUD.md) |
| BR-AUD-004 | Audit visibility follows role scope; exporting audit data is itself audited. | [Proposed] | FR-AUD-002 | [FR-AUD](functional/FR-AUD.md) |
| BR-AUD-005 | Sensitive actions require a reason code; OTHER requires a note. | [Proposed] | FR-AUD-003 | [FR-AUD](functional/FR-AUD.md) |
| BR-AUD-006 | Hash chain per tenant; checkpoints stored outside the primary database. | [Proposed] | FR-AUD-004 | [FR-AUD](functional/FR-AUD.md) |
| BR-AUD-007 | No audit or financial record is deleted before its retention period ends (default ≥ 6 years); nothing is deleted in R1. | [Confirmed Q-173 · G-TAX] | FR-AUD-005 | [FR-AUD](functional/FR-AUD.md) |
| BR-AUD-008 | All support-grant activity is visible to the tenant owner. | [Proposed] | FR-AUD-006 | [FR-AUD](functional/FR-AUD.md) |

## BR-BIL

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-BIL-001 | An order item quantity may be allocated across checks only in whole units, and total allocation never exceeds 100% of it; no fractional quantities in R1 | [Confirmed Q-251 · G-TAX] | FR-BIL-001, 002 | [FR-BIL](functional/FR-BIL.md) |
| BR-BIL-002 | Check totals are always computed by the server-side calculator from snapshots; clients never submit totals | [Proposed] | FR-BIL-001, 012 | [FR-BIL](functional/FR-BIL.md) |
| BR-BIL-003 | Voided items are never billable | [Proposed] | FR-BIL-001 | [FR-BIL](functional/FR-BIL.md) |
| BR-BIL-004 | Equal-split rounding remainders (poisha) are assigned to the first payment portion | [Proposed] | FR-BIL-002 | [FR-BIL](functional/FR-BIL.md) |
| BR-BIL-005 | Item/seat split and merge are allowed only on checks with zero captured payments; equal and amount splits are split tender on the same check | [Confirmed Q-251] | FR-BIL-002, 003 | [FR-BIL](functional/FR-BIL.md) |
| BR-BIL-006 | Combining checks across dining sessions requires special permission | [Proposed] | FR-BIL-003 | [FR-BIL](functional/FR-BIL.md) |
| BR-BIL-007 | Invoice numbers are sequential per register series (`<branch>-<register>-<seq>`), never reused; a gap requires a documented reason | [Confirmed Q-116 · G-TAX] | FR-BIL-005 | [FR-BIL](functional/FR-BIL.md) |
| BR-BIL-008 | An invoice is issued exactly once per check, when the check becomes PAID | [Confirmed Q-262 · G-TAX] | FR-BIL-005 | [FR-BIL](functional/FR-BIL.md) |
| BR-BIL-009 | Issued invoices and credit notes are immutable; corrections are new documents | [Proposed] | FR-BIL-006 | [FR-BIL](functional/FR-BIL.md) |
| BR-BIL-010 | Any reprint is marked as a copy and audited | [Proposed] | FR-BIL-009 | [FR-BIL](functional/FR-BIL.md) |
| BR-BIL-011 | A dining session can be SETTLED only when all its checks are PAID or VOIDED and no billable item is unallocated | [Proposed] | FR-BIL-012, FR-DIN-007 | [FR-BIL](functional/FR-BIL.md) |
| BR-BIL-012 | The paying POS register issues the final invoice number from its own gap-free series at the moment of issue, online or offline; no provisional receipts; the counter is mirrored to the edge agent and resumes from max(cloud, agent, device) on re-pair; a lost counter starts an audited new sub-series; fallback single branch series issued by the edge agent; an enabled fiscal device's number governs | [Confirmed Q-116 · G-TAX] | FR-BIL-005, FR-SYN-006 | [FR-BIL](functional/FR-BIL.md) |

## BR-CAT

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-CAT-001 | Schedules are evaluated in branch timezone; overnight ranges belong to the day they start. | [Proposed] | FR-CAT-001, 011 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-002 | A category hidden on a channel hides all its products on that channel. | [Proposed] | FR-CAT-002 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-003 | A product cannot be published without tax category and station routing. | [Proposed] | FR-CAT-003 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-004 | SKU is unique within a brand. | [Proposed] | FR-CAT-003 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-005 | A product has either zero or ≥ 2 variants, exactly one default. | [Proposed] | FR-CAT-004 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-006 | Modifier selections must satisfy min ≤ count ≤ max per group. | [Proposed] | FR-CAT-005 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-007 | Negative modifier deltas are allowed only if the group permits them and the line total stays ≥ 0. | [Proposed] | FR-CAT-005 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-008 | Modifier nesting depth ≤ 2. | [Proposed] | FR-CAT-006 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-009 | Combo revenue is allocated to components for product reporting by configured rule. | [Open Q-165] | FR-CAT-007 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-010 | Allergen/dietary information is restaurant-declared; customer channels show a disclaimer. | [Proposed] | FR-CAT-008 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-011 | Availability rules are evaluated at publish and at order validation. | [Proposed] | FR-CAT-009 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-012 | Sold-out toggles are branch-scoped and propagate without republishing. | [Proposed] | FR-CAT-010 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-013 | Published catalog versions are immutable. | [Proposed] | FR-CAT-012 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-014 | Publishing is atomic per branch: all or nothing. | [Proposed] | FR-CAT-012 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-015 | Prep-time estimate = max item prep time + load factor. | [Proposed] | FR-CAT-013 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-016 | Imports always land in draft. | [Proposed] | FR-CAT-014 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-017 | Locked central fields cannot be overridden by branches. | [Proposed] | FR-CAT-015 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-018 | Course fire order follows the tenant's course list order. | [Proposed] | FR-CAT-016 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-019 | Stock-driven sold-out has reason STOCK and resets when stock is replenished. | [Proposed] | FR-CAT-017 | [FR-CAT](functional/FR-CAT.md) |
| BR-CAT-020 | Suggestions never include unavailable/sold-out items. | [Proposed] | FR-CAT-018 | [FR-CAT](functional/FR-CAT.md) |

## BR-CFG

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-CFG-001 | Every configurable behavior is a typed SettingDefinition with a default; no business parameter is hardcoded. | [Proposed] | FR-CFG-001, 008 | [FR-CFG](functional/FR-CFG.md) |
| BR-CFG-002 | Resolution order: device → channel → branch → brand → tenant → plan → platform; first value wins unless a higher level locked the key. | [Proposed] | FR-CFG-001 | [FR-CFG](functional/FR-CFG.md) |
| BR-CFG-003 | A setting can be written only at levels listed in `allowedLevels`. | [Proposed] | FR-CFG-002 | [FR-CFG](functional/FR-CFG.md) |
| BR-CFG-004 | Platform support can view effective configuration only through audited support access. | [Proposed] | FR-CFG-003 | [FR-CFG](functional/FR-CFG.md) |
| BR-CFG-005 | Enablement can never exceed entitlement. | [Proposed] | FR-CFG-004, 005 | [FR-CFG](functional/FR-CFG.md) |
| BR-CFG-006 | Channel/module enablement is enforced server-side on every command. | [Proposed] | FR-CFG-004 | [FR-CFG](functional/FR-CFG.md) |
| BR-CFG-007 | Dependencies are validated on save and on publish. | [Proposed] | FR-CFG-006 | [FR-CFG](functional/FR-CFG.md) |
| BR-CFG-008 | Configuration changes are versioned and audited with old/new values. | [Proposed] | FR-CFG-007 | [FR-CFG](functional/FR-CFG.md) |
| BR-CFG-009 | Legally mandatory invoice fields cannot be removed from templates. | [Proposed] [Verify] | FR-CFG-009 | [FR-CFG](functional/FR-CFG.md) |
| BR-CFG-010 | Templates never override entitlements or existing values unless "overwrite" is explicitly chosen. | [Proposed] | FR-CFG-010 | [FR-CFG](functional/FR-CFG.md) |
| BR-CFG-011 | Theme colors must pass WCAG AA contrast for their usage. | [Proposed] | FR-CFG-011 | [FR-CFG](functional/FR-CFG.md) |
| BR-CFG-012 | Custom domains require verified DNS ownership. | [Proposed] | FR-CFG-012 | [FR-CFG](functional/FR-CFG.md) |
| BR-CFG-013 | Missing translations fall back to the default language, never to an empty string. | [Proposed] | FR-CFG-013 | [FR-CFG](functional/FR-CFG.md) |
| BR-CFG-014 | Disabling a channel/module drains in-flight transactions; it never deletes or orphans them. | [Proposed] | FR-CFG-014 | [FR-CFG](functional/FR-CFG.md) |

## BR-CSH

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-CSH-001 | At most one OPEN shift per register | [Proposed] | FR-CSH-002 | [FR-CSH](functional/FR-CSH.md) |
| BR-CSH-002 | Cash movements are immutable; corrections are opposite movements with a reason | [Proposed] | FR-CSH-003 | [FR-CSH](functional/FR-CSH.md) |
| BR-CSH-003 | Paid-out above the configured threshold (pilot default ৳500 per entry) requires manager override | [Confirmed Q-227] | FR-CSH-003 | [FR-CSH](functional/FR-CSH.md) |
| BR-CSH-004 | Variance up to the threshold (pilot default ±৳100) is accepted with a note; above it, approval by a user with approval permission is required (a different user, except owner/manager self-approval per Q-104, which is flagged `self_approved`) | [Confirmed Q-227] | FR-CSH-005 | [FR-CSH](functional/FR-CSH.md) |
| BR-CSH-005 | After shift CLOSED, its payments cannot be voided; refunds are used instead | [Proposed] | FR-CSH-005 | [FR-CSH](functional/FR-CSH.md) |
| BR-CSH-006 | Every open order always has an accountable owner (user + shift) or is explicitly flagged to the branch | [Proposed] | FR-CSH-006 | [FR-CSH](functional/FR-CSH.md) |
| BR-CSH-007 | A business day can close only when all its shifts are CLOSED and no payment is PENDING | [Proposed] | FR-CSH-008 | [FR-CSH](functional/FR-CSH.md) |

## BR-CUS

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-CUS-001 | Customer phone numbers are unique per tenant after normalization to E.164 | [Proposed] | FR-CUS-001 | [FR-CUS](functional/FR-CUS.md) |
| BR-CUS-002 | Marketing messages go only to customers with active consent for that purpose | [Proposed] | FR-CUS-007, 008 | [FR-CUS](functional/FR-CUS.md) |
| BR-CUS-003 | Erasure anonymizes personal data but never deletes financial records required by law | [Proposed] [Verify] | FR-CUS-008 | [FR-CUS](functional/FR-CUS.md) |

## BR-DIN

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-DIN-001 | Table display state is derived with precedence OUT_OF_SERVICE > BILL_REQUESTED > OCCUPIED > CLEANING > RESERVED > AVAILABLE. | [Proposed] | FR-DIN-001 | [FR-DIN](functional/FR-DIN.md) |
| BR-DIN-002 | A session must have ≥1 active table and a guest count between 1 and 99. | [Proposed] | FR-DIN-002 | [FR-DIN](functional/FR-DIN.md) |
| BR-DIN-003 | QR auto-open of sessions is enabled by default (AUTO_OPEN); the first QR round of every session requires staff acceptance; no session PIN by default. A branch may switch to STAFF_OPENS. | [Confirmed Q-213] | FR-DIN-002, FR-QR-004, FR-QR-008 | [FR-DIN](functional/FR-DIN.md) |
| BR-DIN-004 | Dine-in orders must reference an OPEN or BILL_REQUESTED session; ordering after bill request is configurable (default allowed for staff, blocked for QR). | [Proposed] | FR-DIN-003, FR-ORD-006 | [FR-DIN](functional/FR-DIN.md) |
| BR-DIN-005 | Transfer keeps orders, checks and attribution; only table links change. | [Proposed] | FR-DIN-004 | [FR-DIN](functional/FR-DIN.md) |
| BR-DIN-006 | Only tables flagged `combinable` can be combined. | [Proposed] | FR-DIN-005 | [FR-DIN](functional/FR-DIN.md) |
| BR-DIN-007 | Max concurrent sessions per table is configurable (default 1). | [Proposed] | FR-DIN-005 | [FR-DIN](functional/FR-DIN.md) |
| BR-DIN-008 | Waiter reassignment does not change historic item attribution. | [Proposed] | FR-DIN-006 | [FR-DIN](functional/FR-DIN.md) |
| BR-DIN-009 | A session can be CLOSED only when its outstanding balance is zero. | [Proposed] | FR-DIN-007 | [FR-DIN](functional/FR-DIN.md) |
| BR-DIN-010 | Closing a session invalidates its QR token immediately. | [Proposed] | FR-DIN-007, FR-QR-005 | [FR-DIN](functional/FR-DIN.md) |
| BR-DIN-011 | At most one OPEN service request per type per session. | [Proposed] | FR-DIN-008 | [FR-DIN](functional/FR-DIN.md) |
| BR-DIN-012 | Unacknowledged requests escalate from waiter → section → all floor staff. | [Proposed] | FR-DIN-008 | [FR-DIN](functional/FR-DIN.md) |
| BR-DIN-013 | Service-request timestamps are immutable once recorded. | [Proposed] | FR-DIN-009 | [FR-DIN](functional/FR-DIN.md) |
| BR-DIN-014 | Reserved tables are held from start time minus hold buffer. | [Proposed] | FR-DIN-010 | [FR-DIN](functional/FR-DIN.md) |
| BR-DIN-015 | Waitlist SMS requires the guest's consent at entry. | [Proposed] | FR-DIN-011 | [FR-DIN](functional/FR-DIN.md) |
| BR-DIN-016 | Idle-session warnings are informational only; they never auto-close sessions. | [Proposed] | FR-DIN-012 | [FR-DIN](functional/FR-DIN.md) |
| BR-DIN-017 | A dine-in session still OPEN when the business day closes carries over automatically to the next business day and is listed on the day-close summary; its revenue falls on the business day its check is settled. | [Confirmed Q-404 · G-ACCT] | FR-DIN-007, FR-CSH-008 | [FR-DIN](functional/FR-DIN.md) |

## BR-DLV

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-DLV-001 | Delivery is accepted only for addresses inside an active zone of the selected branch | [Proposed] | FR-DLV-001 | [FR-DLV](functional/FR-DLV.md) |
| BR-DLV-002 | The delivery address and fee are snapshotted on the order; later zone changes do not alter it | [Proposed] | FR-DLV-001 | [FR-DLV](functional/FR-DLV.md) |
| BR-DLV-003 | A failed delivery of prepared food is recorded as waste (when INV is enabled) and refunded per the cancellation policy | [Proposed] | FR-DLV-002 | [FR-DLV](functional/FR-DLV.md) |
| BR-DLV-004 | A rider cannot close their COD settlement with unexplained variance | [Proposed] | FR-DLV-004 | [FR-DLV](functional/FR-DLV.md) |

## BR-EMP

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-EMP-001 | A user may have at most one open attendance record. | [Proposed] | FR-EMP-001 | [FR-EMP](functional/FR-EMP.md) |
| BR-EMP-002 | Records without clock-out after 16 h are flagged, never auto-closed silently. | [Proposed] | FR-EMP-002 | [FR-EMP](functional/FR-EMP.md) |
| BR-EMP-003 | Schedules are informational; they do not block login unless configured. | [Proposed] | FR-EMP-003 | [FR-EMP](functional/FR-EMP.md) |
| BR-EMP-004 | Performance metrics use original item attribution, not current waiter assignment. | [Proposed] | FR-EMP-004 | [FR-EMP](functional/FR-EMP.md) |
| BR-EMP-005 | Attendance corrections never overwrite originals. | [Proposed] | FR-EMP-005 | [FR-EMP](functional/FR-EMP.md) |

## BR-IAM

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-IAM-001 | Authentication errors never reveal whether a user exists. | [Proposed] | FR-IAM-001 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-002 | Session tokens are only in HttpOnly cookies (web) or secure device storage; permissions are never trusted from the client. | [Proposed] | FR-IAM-001, 005 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-003 | PIN login is only accepted from ACTIVE registered devices of a branch the user is assigned to. | [Proposed] | FR-IAM-002 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-004 | 5 failed PIN attempts lock the user on that device for 5 minutes. | [Proposed] | FR-IAM-002 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-005 | Effective permissions = union of permissions of all role assignments valid for the resource's scope. | [Proposed] | FR-IAM-003, 004 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-006 | A user cannot grant a permission or scope they do not hold. | [Proposed] | FR-IAM-003 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-007 | Every query is filtered to the caller's tenant and scope. | [Proposed] | FR-IAM-004 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-008 | Endpoints without a declared permission fail closed. | [Proposed] | FR-IAM-005 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-009 | Approver must hold the required permission in scope and differ from the requester, except OWNER/BRANCH_MANAGER self-approval, which is allowed by default, audited and flagged `self_approved`, and can be switched off per tenant. | [Confirmed Q-104] | FR-IAM-006 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-010 | Approvals are single-use and bound to the command hash. | [Proposed] | FR-IAM-006 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-011 | Password: ≥10 chars, blocklist check, lockout after 5 failures. | [Proposed] | FR-IAM-007 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-012 | Deactivating a user revokes all their sessions. | [Proposed] | FR-IAM-008 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-013 | MFA (TOTP) mandatory from R1 for platform users (FR-IAM-012) and for tenant OWNER and ORG_ADMIN accounts (FR-IAM-009); other admin users may enrol. | [Confirmed CR-007] | FR-IAM-009, FR-IAM-012 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-014 | OTP: 6 digits, 5-minute validity, 3 attempts, send rate-limited. | [Proposed] | FR-IAM-010 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-015 | Guest identity is limited to the session/order; no account without opt-in. | [Proposed] | FR-IAM-011 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-016 | Platform and tenant identities are separate realms. | [Proposed] | FR-IAM-012 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-017 | Staff records are deactivated, never deleted, once referenced by transactions. | [Proposed] | FR-IAM-013 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-018 | Revoking a device forces a PIN reset for every user whose PIN verifier was cached on it; their old PIN is refused tenant-wide. | [Confirmed CR-007] | FR-IAM-002, FR-ORG-009 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-019 | A user who can approve sensitive actions (manager PIN) has a PIN of at least 6 digits. | [Confirmed CR-007] | FR-IAM-002, FR-IAM-006 | [FR-IAM](functional/FR-IAM.md) |
| BR-IAM-020 | MFA recovery codes are single-use; nobody resets their own MFA; a reset ends all the user's sessions. | [Confirmed CR-007] | FR-IAM-009 | [FR-IAM](functional/FR-IAM.md) |

## BR-INT

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-INT-001 | Printing and peripheral control from staff apps go only through the edge agent, never directly from cloud to device | [Proposed] | FR-INT-001, 002 | [FR-INT](functional/FR-INT.md) |
| BR-INT-002 | Integration credentials are stored only in the secret manager and referenced by ID; they are never returned by APIs | [Proposed] | all | [FR-INT](functional/FR-INT.md) |
| BR-INT-003 | Inbound callbacks are verified (signature or server-side validation) and deduplicated before any domain effect | [Proposed] | FR-INT-004..007, 013 | [FR-INT](functional/FR-INT.md) |

## BR-INV

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-INV-001 | Stock movements are append-only; corrections are new movements | [Proposed] | all | [FR-INV](functional/FR-INV.md) |
| BR-INV-002 | Cancellation before preparation reverses consumption; after preparation starts it is recorded as waste | [Proposed] | FR-INV-004, 011 | [FR-INV](functional/FR-INV.md) |
| BR-INV-003 | Adjustments above the value threshold need approval by a different user | [Proposed] | FR-INV-009 | [FR-INV](functional/FR-INV.md) |

## BR-KIT

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-KIT-001 | Station resolution order: branch product override → branch category override → product default → branch default | [Proposed] | FR-KIT-001 | [FR-KIT](functional/FR-KIT.md) |
| BR-KIT-002 | Routing is snapshotted on the TicketItem at fire time and never changes afterwards | [Proposed] | FR-KIT-001, 015 | [FR-KIT](functional/FR-KIT.md) |
| BR-KIT-003 | Kitchen display shows no prices or payment data | [Proposed] | FR-KIT-002 | [FR-KIT](functional/FR-KIT.md) |
| BR-KIT-004 | An order is kitchen-READY only when all non-voided items across all stations are READY | [Proposed] | FR-KIT-003, 009 | [FR-KIT](functional/FR-KIT.md) |
| BR-KIT-005 | Bump operations are idempotent; repeating a transition to the same state is a no-op | [Proposed] | FR-KIT-003 | [FR-KIT](functional/FR-KIT.md) |
| BR-KIT-006 | Recall is allowed only within the recall window (default 30 min) and never reverts SERVED items | [Proposed] | FR-KIT-004 | [FR-KIT](functional/FR-KIT.md) |
| BR-KIT-007 | A void or change of a FIRED item always produces a visible KDS alert and, if a printer is bound, a change KOT | [Proposed] | FR-KIT-005 | [FR-KIT](functional/FR-KIT.md) |
| BR-KIT-008 | Every print job has a deterministic job ID; automatic retries never duplicate a printout | [Proposed] | FR-KIT-006 | [FR-KIT](functional/FR-KIT.md) |
| BR-KIT-009 | Manual reprints are labelled REPRINT and audited | [Proposed] | FR-KIT-006 | [FR-KIT](functional/FR-KIT.md) |
| BR-KIT-010 | HELD items never create tickets | [Proposed] | FR-KIT-007 | [FR-KIT](functional/FR-KIT.md) |
| BR-KIT-011 | Scheduled orders fire at promised time minus prep estimate (branch timezone) | [Proposed] | FR-KIT-008 | [FR-KIT](functional/FR-KIT.md) |
| BR-KIT-012 | There is at most one ticket per (order, round, station) | [Proposed] | FR-KIT-011, 015 | [FR-KIT](functional/FR-KIT.md) |
| BR-KIT-013 | Unacknowledged ready notifications escalate to the supervisor after a configurable delay | [Proposed] | FR-KIT-012 | [FR-KIT](functional/FR-KIT.md) |
| BR-KIT-014 | The customer display shows only the token and optionally a first name; no phone numbers or amounts | [Proposed] | FR-KIT-013 | [FR-KIT](functional/FR-KIT.md) |

## BR-KSK

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-KSK-001 | No kitchen release without captured payment, unless "pay at counter" is enabled, in which case release happens on POS payment | [Proposed] | FR-KSK-005, 010 | [FR-KSK](functional/FR-KSK.md) |
| BR-KSK-002 | The kiosk never retains customer data after reset | [Proposed] | FR-KSK-008 | [FR-KSK](functional/FR-KSK.md) |

## BR-NTF

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-NTF-001 | Staff notifications are scoped to the tenant/branch and the recipient's permissions; no cross-branch leakage | [Proposed] | FR-NTF-001 | [FR-NTF](functional/FR-NTF.md) |
| BR-NTF-002 | Message sending is idempotent per (message type, business entity, recipient) to avoid duplicate SMS | [Proposed] | FR-NTF-002, 006 | [FR-NTF](functional/FR-NTF.md) |

## BR-ONL

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-ONL-001 | Pickup slot capacity is reserved atomically at order submission and released on cancellation or expiry | [Proposed] | FR-ONL-007 | [FR-ONL](functional/FR-ONL.md) |
| BR-ONL-002 | Online orders are subject to branch acceptance (auto or manual) within a configured time; unaccepted orders auto-reject and refund | [Proposed] | FR-ONL-010, 013 | [FR-ONL](functional/FR-ONL.md) |

## BR-ORD

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-ORD-001 | Every order has exactly one `channel` and one `fulfillmentType`; neither changes after submission. | [Proposed] | FR-ORD-001 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-002 | Orders are always scoped to one tenant and one branch; cross-branch orders are not allowed. | [Proposed] | FR-ORD-001, 013 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-003 | Client-sent prices/totals are informational only; the server calculation is authoritative. | [Proposed] | FR-ORD-001, FR-PRC-012 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-004 | Every mutating command must carry an idempotency key; commands without one are rejected (`IDEMPOTENCY_KEY_REQUIRED`). | [Proposed] | FR-ORD-002 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-005 | Idempotency records are retained ≥ max offline duration + 7 days (default 8 days). | [Proposed] | FR-ORD-002 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-006 | A submission is all-or-nothing: one invalid line rejects the whole order. | [Proposed] | FR-ORD-003 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-007 | Validation uses the catalog version currently published to the branch, not the device's cached version. Offline orders are revalidated on sync per FR-SYN-008. | [Proposed] | FR-ORD-003 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-008 | Only transitions in the state machine are allowed; skipping states is not allowed. | [Proposed] | FR-ORD-004 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-009 | A CLOSED order is immutable; corrections use refunds/credit notes. | [Proposed] | FR-ORD-004 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-010 | Staff channels (POS, WAITER, PHONE) are always auto-accepted. | [Proposed] | FR-ORD-005 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-011 | Rejecting an order requires a reason code; customer-facing message is configurable per reason. | [Proposed] | FR-ORD-005 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-012 | Each dine-in submission creates a new order (round) under the dining session. | [Proposed] | FR-ORD-006 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-013 | Firing is idempotent per item; an item can be fired only once. | [Proposed] | FR-ORD-007 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-014 | Items in FIRED or later are never edited in place. | [Proposed] | FR-ORD-008 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-015 | Void approval matrix: PENDING/HELD none; FIRED configurable (default required); PREPARING/READY manager override; SERVED not voidable. | [Proposed] | FR-ORD-009 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-016 | Items voided or cancelled from PREPARING/READY are flagged as waste candidates. | [Proposed] | FR-ORD-009, 010 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-017 | Orders with captured payments cannot reach CANCELLED until refunds are completed or approved. | [Proposed] | FR-ORD-010 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-018 | Free-text notes are length-limited and always rendered as plain text. | [Proposed] | FR-ORD-011 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-019 | Seat 0 = shared; seats > guest count are invalid. | [Proposed] | FR-ORD-012 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-020 | Items on a check with captured payments cannot be transferred. | [Proposed] | FR-ORD-013 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-021 | Only unpaid orders of the same branch and fulfillment type may be merged. | [Proposed] | FR-ORD-014 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-022 | Order events are append-only; no update or delete. | [Proposed] | FR-ORD-015 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-023 | Display numbers are unique per branch per business day and never reused. | [Proposed] | FR-ORD-016 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-024 | Offline numbers come only from ranges pre-allocated to a device/agent. | [Proposed] | FR-ORD-016, FR-SYN-006 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-025 | Every order is stamped with the branch's OPEN business day at creation. | [Proposed] | FR-ORD-017 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-026 | Scheduled orders fire automatically at `scheduledFor − lead time`. | [Proposed] | FR-ORD-018 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-027 | Modifying commands must provide `expectedVersion`; additive rounds do not. | [Proposed] | FR-ORD-019 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-028 | Search results are restricted to branches in the user's role scope. | [Proposed] | FR-ORD-020 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-029 | Source attribution is set at item creation and never changes. | [Proposed] | FR-ORD-021 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-030 | Fulfillment state is independent of payment status; CLOSED requires both FULFILLED and PAID. | [Proposed] | FR-ORD-022, 004 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-031 | Order kitchen status is derived and cannot be set directly. | [Proposed] | FR-ORD-023 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-032 | Phone orders require a customer phone number. | [Proposed] | FR-ORD-024 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-033 | Aggregator orders are idempotent on the external order ID. | [Proposed] | FR-ORD-025 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-034 | Each dine-in round is priced and taxed at its own submission time (line snapshot); a price change never alters lines already submitted. | [Confirmed Q-405] | FR-ORD-006, FR-PRC-014 | [FR-ORD](functional/FR-ORD.md) |
| BR-ORD-035 | Remakes and comps never edit the original line; they require a reason code and manager override, and a remake's original preparation is a waste candidate. | [Confirmed Q-253] | FR-ORD-026 | [FR-ORD](functional/FR-ORD.md) |

## BR-ORG

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-ORG-001 | A tenant has ≥1 active brand; brands with active branches cannot be deactivated. | [Proposed] | FR-ORG-001 | [FR-ORG](functional/FR-ORG.md) |
| BR-ORG-002 | A branch in SETUP is invisible to public customer channels. Paired devices and staff-preview QR codes can reach a SETUP branch in TRAINING mode, so staff can practise QR ordering (FR-PLT-016) [CR-003]. | [Proposed] | FR-ORG-002 | [FR-ORG](functional/FR-ORG.md) |
| BR-ORG-003 | Operating-hour ranges may cross midnight; they belong to the day they start. | [Proposed] | FR-ORG-002 | [FR-ORG](functional/FR-ORG.md) |
| BR-ORG-004 | Temporary closures stop new orders only; in-flight orders continue. | [Proposed] | FR-ORG-003 | [FR-ORG](functional/FR-ORG.md) |
| BR-ORG-005 | Floors and tables are deactivated, never hard-deleted, once used in an order. | [Proposed] | FR-ORG-004, 005 | [FR-ORG](functional/FR-ORG.md) |
| BR-ORG-006 | Table labels are unique per branch. | [Proposed] | FR-ORG-005 | [FR-ORG](functional/FR-ORG.md) |
| BR-ORG-007 | Every active station type used by published products must map to an active station in each branch. | [Proposed] | FR-ORG-006 | [FR-ORG](functional/FR-ORG.md) |
| BR-ORG-008 | Pairing codes are single-use, expire in 15 minutes and are rate-limited. | [Proposed] | FR-ORG-007 | [FR-ORG](functional/FR-ORG.md) |
| BR-ORG-009 | A device is bound to exactly one branch and one role mode at a time. | [Proposed] | FR-ORG-007 | [FR-ORG](functional/FR-ORG.md) |
| BR-ORG-010 | Device profile settings are device-level configuration and follow CFG resolution. | [Proposed] | FR-ORG-008 | [FR-ORG](functional/FR-ORG.md) |
| BR-ORG-011 | A revoked device uploads unsynced outbox data before wiping. After revocation its credential is accepted **only** for that final outbox upload and the wipe confirmation, until the wipe is confirmed (`wiped_at` set); every other request gets `DEVICE_REVOKED` [CR-003]. | [Proposed] | FR-ORG-009 | [FR-ORG](functional/FR-ORG.md) |
| BR-ORG-012 | Print routing is by printer role; each station must have a KDS or KOT printer. | [Proposed] | FR-ORG-010 | [FR-ORG](functional/FR-ORG.md) |
| BR-ORG-013 | Orders in multi-brand branches always carry a brand ID. | [Proposed] | FR-ORG-011 | [FR-ORG](functional/FR-ORG.md) |
| BR-ORG-014 | Branch-group scopes resolve to concrete branch IDs at authorization time. | [Proposed] | FR-ORG-012 | [FR-ORG](functional/FR-ORG.md) |
| BR-ORG-015 | Bulk imports are dry-run first and atomic per branch. | [Proposed] | FR-ORG-013 | [FR-ORG](functional/FR-ORG.md) |

## BR-PAY

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-PAY-001 | The server validates the method against branch/channel configuration and the offline allow-list on every payment | [Proposed] | FR-PAY-001 | [FR-PAY](functional/FR-PAY.md) |
| BR-PAY-002 | Cash payments require an open shift on the capturing register | [Proposed] | FR-PAY-002 | [FR-PAY](functional/FR-PAY.md) |
| BR-PAY-003 | Captured cash is limited to the balance; any excess is change, never stored as overpayment | [Proposed] | FR-PAY-002 | [FR-PAY](functional/FR-PAY.md) |
| BR-PAY-004 | No full card number (PAN) is ever accepted or stored; at most the last 4 digits | [Proposed] | FR-PAY-003 | [FR-PAY](functional/FR-PAY.md) |
| BR-PAY-005 | The sum of captured payments allocated to a check never exceeds its grand total (tips excluded) | [Proposed] | FR-PAY-004 | [FR-PAY](functional/FR-PAY.md) |
| BR-PAY-006 | Only server-verified gateway confirmations can capture a payment; browser redirects are informational | [Proposed] | FR-PAY-006 | [FR-PAY](functional/FR-PAY.md) |
| BR-PAY-007 | Gateway amount and currency must match the intent exactly, otherwise review | [Proposed] | FR-PAY-006 | [FR-PAY](functional/FR-PAY.md) |
| BR-PAY-008 | An MFS transaction ID is unique per provider within a tenant | [Proposed] | FR-PAY-007 | [FR-PAY](functional/FR-PAY.md) |
| BR-PAY-009 | All payment commands are idempotent by payment ID + idempotency key; callbacks are deduplicated by provider transaction ID | [Proposed] | FR-PAY-008 | [FR-PAY](functional/FR-PAY.md) |
| BR-PAY-010 | A payment captured for an order that can no longer be fulfilled triggers automatic refund compensation | [Proposed] | FR-PAY-009, 013 | [FR-PAY](functional/FR-PAY.md) |
| BR-PAY-011 | Cumulative refunds per payment never exceed its captured amount | [Proposed] | FR-PAY-010 | [FR-PAY](functional/FR-PAY.md) |
| BR-PAY-012 | A user may not approve their own refund or void above their limit (separation of duties). Exception: OWNER/BRANCH_MANAGER self-approval is allowed by default, audited and flagged `self_approved`; the tenant can switch it off (SoD-1) | [Confirmed Q-104] | FR-PAY-010, 011 | [FR-PAY](functional/FR-PAY.md) |
| BR-PAY-013 | Every completed refund produces a credit note | [Proposed] | FR-PAY-010 | [FR-PAY](functional/FR-PAY.md) |
| BR-PAY-014 | Direct void only applies within the open shift and before invoice issuance; otherwise refund | [Proposed] | FR-PAY-011 | [FR-PAY](functional/FR-PAY.md) |
| BR-PAY-015 | Offline, only CASH, CARD_EXTERNAL and MFS_MANUAL (default on, configurable) are allowed; gateway methods are disabled; card and MFS payments recorded offline go to the "Payments to verify" list; refunds are queued, never executed offline | [Confirmed Q-209] | FR-SYN-007 | [FR-PAY](functional/FR-PAY.md) |

## BR-PLT

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-PLT-001 | Every tenant has exactly one OWNER user at creation; ownership transfer requires platform involvement. | [Proposed] | FR-PLT-001 | [FR-PLT](functional/FR-PLT.md) |
| BR-PLT-002 | Tenant slug is unique and immutable after go-live. | [Proposed] | FR-PLT-001 | [FR-PLT](functional/FR-PLT.md) |
| BR-PLT-003 | Suspension/expiry never deletes or alters tenant data. | [Proposed] | FR-PLT-002, 007 | [FR-PLT](functional/FR-PLT.md) |
| BR-PLT-004 | Active dining sessions may be settled during a suspension grace window. | [Proposed] | FR-PLT-002 | [FR-PLT](functional/FR-PLT.md) |
| BR-PLT-005 | Plans are versioned; existing subscriptions keep their plan version until migrated. | [Proposed] | FR-PLT-003 | [FR-PLT](functional/FR-PLT.md) |
| BR-PLT-006 | Subscription state changes recompute entitlements immediately. | [Proposed] | FR-PLT-004 | [FR-PLT](functional/FR-PLT.md) |
| BR-PLT-007 | Effective entitlement = plan ∪ add-ons ∪ overrides, constrained by subscription state. | [Proposed] | FR-PLT-005, 008 | [FR-PLT](functional/FR-PLT.md) |
| BR-PLT-008 | Limit checks are atomic. | [Proposed] | FR-PLT-006 | [FR-PLT](functional/FR-PLT.md) |
| BR-PLT-009 | Expiry-driven channel closure takes effect only at business-day close, never mid-service. | [Proposed] | FR-PLT-007 | [FR-PLT](functional/FR-PLT.md) |
| BR-PLT-010 | Platform invoices are immutable once issued; corrections via credit. | [Proposed] | FR-PLT-009 | [FR-PLT](functional/FR-PLT.md) |
| BR-PLT-011 | Platform dashboards show aggregates only; no customer PII. | [Proposed] | FR-PLT-010 | [FR-PLT](functional/FR-PLT.md) |
| BR-PLT-012 | Platform staff have no standing access to tenant data; access only through time-boxed approved grants. | [Proposed] | FR-PLT-011 | [FR-PLT](functional/FR-PLT.md) |
| BR-PLT-013 | Emergency support access needs two platform approvers and immediate owner notification. | [Proposed] | FR-PLT-011 | [FR-PLT](functional/FR-PLT.md) |
| BR-PLT-014 | A branch cannot go live until dependency validation passes and a test order is completed. | [Proposed] | FR-PLT-012 | [FR-PLT](functional/FR-PLT.md) |
| BR-PLT-015 | Data exports are audited and links expire. | [Proposed] | FR-PLT-013 | [FR-PLT](functional/FR-PLT.md) |
| BR-PLT-016 | Records under legal retention are kept until retention ends, then deleted. | [Verify] | FR-PLT-014 | [FR-PLT](functional/FR-PLT.md) |
| BR-PLT-017 | Announcements cannot contain tenant-specific data when targeted at multiple tenants. | [Proposed] | FR-PLT-015 | [FR-PLT](functional/FR-PLT.md) |
| BR-PLT-018 | Training-mode records never appear in sales, VAT or Z reports, never consume legal invoice numbers, and are always visibly marked "TRAINING" on screens and printouts. | [Confirmed Q-268] | FR-PLT-016 | [FR-PLT](functional/FR-PLT.md) |

## BR-POS

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-POS-001 | Every POS command carries the device ID, user ID, shift ID (if any) and an idempotency key | [Proposed] | all | [FR-POS](functional/FR-POS.md) |
| BR-POS-002 | Data entered on the POS is persisted locally before the UI confirms success | [Proposed] | FR-POS-003, 010 | [FR-POS](functional/FR-POS.md) |
| BR-POS-003 | Prices and totals displayed are previews; the server or edge-agent calculation is authoritative | [Proposed] | FR-POS-006 | [FR-POS](functional/FR-POS.md) |

## BR-PRC

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-PRC-001 | Price resolution order: specificity (branch > brand > tenant; channel+fulfillment > channel > none) → priority → base price. | [Proposed] | FR-PRC-001 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-002 | Ambiguous price lists (same specificity and priority) block catalog publishing. | [Proposed] | FR-PRC-001 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-003 | Time-based prices are evaluated at submission time in branch timezone. | [Proposed] | FR-PRC-002 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-004 | Tax rates are configuration data with validity dates; never hardcoded. | [Proposed] | FR-PRC-003 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-005 | Every sellable product must have a tax category before publishing. | [Proposed] | FR-PRC-003 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-006 | A branch uses one price mode (inclusive or exclusive) for all channels; the mode is set per tenant and defaults to exclusive (Q-114). | [Assumption Q-156] [Confirmed Q-114 · G-TAX] | FR-PRC-003 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-007 | Default calculation order: line discounts → order discounts → service charge on the discounted subtotal → other charges → tax (VAT on discounted subtotal + service charge) → cash rounding at payment, outside the VAT base. | [Confirmed Q-113 · G-TAX] | FR-PRC-004 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-008 | Order-level discounts are allocated to lines pro-rata by net line amount; remainder poisha go to the largest line. | [Proposed] | FR-PRC-004 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-009 | VAT applies on the service charge by default (`pricing.service_charge_taxable=true`); a per-branch setting allows change after advisor confirmation. | [Confirmed Q-154 · G-TAX] | FR-PRC-004 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-010 | Waiving the service charge requires `pricing.service_charge.waive`. | [Proposed] | FR-PRC-005 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-011 | Packaging charges apply only to non-dine-in fulfillment. | [Proposed] | FR-PRC-006 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-012 | Delivery fee is snapshotted at checkout and does not change afterwards. | [Proposed] | FR-PRC-007 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-013 | Manual discounts require a reason code; amounts above role limits need a manager override. | [Proposed] | FR-PRC-008 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-014 | No line or check total may become negative through discounts. | [Proposed] | FR-PRC-008 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-015 | Promotions and manual discounts stack only as configured; default is no stacking on the same line. | [Proposed] | FR-PRC-009 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-016 | Coupon usage limits are enforced atomically. | [Proposed] | FR-PRC-010 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-017 | Line tax is rounded half-up to poisha; check total = sum of rounded components. | [Proposed] [Verify] | FR-PRC-011 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-018 | Cash rounding is a separate visible adjustment line after the invoice total, outside the VAT base, applied only to cash by default. | [Confirmed Q-155 · G-TAX] | FR-PRC-011 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-019 | The server calculation is authoritative; calculator version is recorded on every order. | [Proposed] | FR-PRC-012 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-020 | Price/tax snapshots are taken per line at submission (each dine-in round at its own submission) and are immutable after FIRED. | [Confirmed Q-405] | FR-PRC-013, FR-PRC-014 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-021 | Price-change policy: customer channels require reconfirmation; staff channels auto-apply with notice. | [Proposed] | FR-PRC-014 | [FR-PRC](functional/FR-PRC.md) |
| BR-PRC-022 | Tax exemptions require a permission, a reference and an audit entry. | [Proposed] | FR-PRC-015 | [FR-PRC](functional/FR-PRC.md) |

## BR-QR

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-QR-001 | A table token alone grants only menu browsing; a revoked token version resolves to an "invalid code" page | [Proposed] | FR-QR-001 | [FR-QR](functional/FR-QR.md) |
| BR-QR-002 | QR orders and service requests require a valid dining-session token for an OPEN session of that table. Exception: before a session opens, a CALL_WAITER request needs only the table-token cookie (CR-005). A transfer revokes the old table's tokens; they then get `SESSION_NOT_OPEN` (CR-005) | [Proposed] | FR-QR-004, 005, 010; FR-DIN-004 | [FR-QR](functional/FR-QR.md) |
| BR-QR-003 | Session tokens expire at session close or after idle timeout and are never placed in URLs after exchange | [Proposed] | FR-QR-005 | [FR-QR](functional/FR-QR.md) |
| BR-QR-004 | Orders above the configured value/quantity cap require waiter approval regardless of auto-accept | [Proposed] | FR-QR-014 | [FR-QR](functional/FR-QR.md) |
| BR-QR-005 | The first QR round of every dining session requires staff acceptance, regardless of the branch auto-accept setting | [Confirmed Q-213] | FR-QR-004, 008 | [FR-QR](functional/FR-QR.md) |
| BR-QR-006 | A QR round awaiting acceptance escalates on the configured timeline (default 2 min waiter, 4 min supervisor/POS, 5 min guest message); escalation never auto-accepts or auto-rejects | [Confirmed Q-403] | FR-QR-017 | [FR-QR](functional/FR-QR.md) |

## BR-RPT

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-RPT-001 | Reports use snapshot values from orders, invoices and payments, never current catalog prices or names | [Proposed] | all | [FR-RPT](functional/FR-RPT.md) |
| BR-RPT-002 | Figures for a CLOSED business day are final; later corrections appear on the correction date with a reference to the original day | [Proposed] | FR-RPT-001 | [FR-RPT](functional/FR-RPT.md) |
| BR-RPT-003 | Report data is filtered by the user's tenant and branch scope on the server | [Proposed] | all | [FR-RPT](functional/FR-RPT.md) |

## BR-SYN

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-SYN-001 | Devices store only the data of their own branch; local data older than the previous business day is purged after sync. | [Proposed] | FR-SYN-001 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-002 | PINs are stored on devices only as salted slow hashes; revoked users' verifiers are removed on next sync. | [Proposed] | FR-SYN-001 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-003 | Connectivity mode is displayed on every staff screen at all times. | [Proposed] | FR-SYN-002 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-004 | All mutating actions go through the outbox, online or offline (single code path). | [Proposed] | FR-SYN-003 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-005 | Commands from one device are applied in device sequence order. | [Proposed] | FR-SYN-003 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-006 | Only registered, active devices of the same branch may use the edge agent. | [Proposed] | FR-SYN-004 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-007 | The edge agent uses the same domain library version as the cloud for the rules it applies. | [Proposed] | FR-SYN-004 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-008 | Print jobs are idempotent by job ID; reprints are explicit and counted. An automatic retry after a paper fault or partial output prints a "REPRINT" marker but is not a counted reprint (EC-040) [CR-003]. | [Proposed] | FR-SYN-005 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-009 | Offline order numbers come only from allocated ranges or device-prefixed fallback. | [Proposed] | FR-SYN-006 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-010 | Online/gateway payments and refunds are not available offline. | [Proposed] | FR-SYN-007 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-011 | Offline duration beyond `offline.max_hours` requires an audited manager extension. | [Proposed] | FR-SYN-007 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-012 | Events that physically happened offline (orders, firing, cash collected) are accepted on replay; discrepancies become conflict cases, never silent rejections. | [Proposed] | FR-SYN-008 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-013 | Both client time and server receive time are stored for every replayed command. | [Proposed] | FR-SYN-008 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-014 | Business-day close is blocked by open conflict cases (see BR-SYN-019 for the full rule). | [Proposed] | FR-SYN-009 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-015 | Catalog and config versions are monotonic per branch; devices never apply an older version over a newer one. | [Proposed] | FR-SYN-010 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-016 | Devices more than one supported version behind must update before going ONLINE again. | [Proposed] | FR-SYN-011 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-017 | Agent updates are signed and applied only with an empty outbox. | [Proposed] | FR-SYN-012 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-018 | In DEVICE_ONLY, cross-device workflows are explicitly marked unavailable rather than silently failing. | [Proposed] | FR-SYN-013 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-019 | Unresolved sync conflict cases (any class) block business-day close; informational cases may be bulk-acknowledged by a manager. | [Confirmed Q-404 · G-ACCT] | FR-SYN-009, FR-CSH-008 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-020 | Replayed commands are authorized as of their creation time (device time, bounded by the sync lease and maximum offline duration). | [Confirmed CR-001] | FR-SYN-009, FR-SYN-008 | [FR-SYN](functional/FR-SYN.md) |
| BR-SYN-021 | Commands of staff revoked since the command was created are accepted as facts but flagged for manager review. | [Confirmed CR-001] | FR-SYN-009 | [FR-SYN](functional/FR-SYN.md) |

## BR-TKW

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-TKW-001 | Takeaway is a fulfillment type; the same order, pricing and kitchen rules apply as for any other order | [Confirmed] | all | [FR-TKW](functional/FR-TKW.md) |
| BR-TKW-002 | The pickup token is unique per branch per business day | [Proposed] | FR-TKW-002 | [FR-TKW](functional/FR-TKW.md) |
| BR-TKW-003 | An order can be marked COLLECTED only once; early handover (before READY) is audited | [Proposed] | FR-TKW-006 | [FR-TKW](functional/FR-TKW.md) |
| BR-TKW-004 | Under PREPAID_BEFORE_FIRE, kitchen fire requires payment status PAID | [Proposed] | FR-TKW-006, 008 | [FR-TKW](functional/FR-TKW.md) |
| BR-TKW-005 | At business-day close, every READY-but-uncollected order must be resolved (collect / refund / waste) | [Proposed] | FR-TKW-007 | [FR-TKW](functional/FR-TKW.md) |

## BR-WTR

| ID | Rule | Tag | Applies to | Defined in |
|---|---|---|---|---|
| BR-WTR-001 | A waiter may act on any table in their branch if permitted, but notifications go to the assigned waiter first | [Proposed] | FR-WTR-001, 005 | [FR-WTR](functional/FR-WTR.md) |
| BR-WTR-002 | Unsent waiter orders are kept locally until acknowledged by the cloud or the edge agent | [Proposed] | FR-WTR-011, 012 | [FR-WTR](functional/FR-WTR.md) |
