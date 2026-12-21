# FR-CUS — Customers & Loyalty

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [catalog](../README.md) · [FR-IAM](FR-IAM.md) · [FR-NTF](FR-NTF.md) · [security-architecture](../../07-architecture/security-architecture.md) · [non-functional](../non-functional.md)

## 1. Scope

| Item | Description |
|---|---|
| Bounded context | Customers & Loyalty |
| Owns | CustomerProfile (per tenant), Address, Consent, LoyaltyAccount and ledger (R3), Feedback (R2), Complaint (R3), Segment and Campaign (R4) |
| Identity | Customer authentication (OTP) belongs to IAM (FR-IAM-010). The customer **profile is tenant-scoped**: the same phone number at two tenants means two separate profiles. **[Proposed]** |
| Out of scope | Cross-tenant customer identity; selling or sharing customer data |

## 2. Requirements

### FR-CUS-001 — Customer profile (phone as primary key, name, email, addresses, preferences)
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a CASHIER, I want to find a returning customer by phone, so that I can serve them faster and record their history.
- **Details:** The phone is normalized to E.164 (+880…) and unique per tenant. Name, email, addresses (R2 online) and notes such as allergies are optional. Notes are visible only with permission.
- **Acceptance criteria:**
  - AC-1: "01712-345678" and "+8801712345678" resolve to the same profile.
  - AC-2: Creating a duplicate phone number in the same tenant is rejected, and the existing profile is shown.
- **Business rules:** BR-CUS-001
- **Depends on:** FR-IAM-011

### FR-CUS-002 — Customer order history
`Release: R1 · Priority: P1 · Status: [Proposed]`
- **Story:** As a SUPERVISOR, I want to see a customer's past orders, so that I can resolve questions and recognize regulars.
- **Acceptance criteria:**
  - AC-1: The list shows date, branch, channel, total and status, with a link to the order (permission `customers.profile.view_history`).
- **Depends on:** FR-ORD-020

### FR-CUS-003 — Loyalty points earn/burn rules
`Release: R3 · Priority: P1 · Status: [Proposed]`
- **Story:** As a MARKETING_MANAGER, I want customers to earn and redeem points, so that they come back.
- **Acceptance criteria:**
  - AC-1: Points are earned on PAID net sales (rule configurable) and reversed on refund.
  - AC-2: Redemption is a payment method or a discount **[Open Q-218]**.
  - AC-3: The ledger is append-only. Detail when planned.

### FR-CUS-004 — Membership tiers
`Release: R4 · Priority: P2 · Status: [Proposed]`
- **Story:** As a MARKETING_MANAGER, I want tiers with benefits, so that top customers are rewarded.
- **Acceptance criteria:**
  - AC-1: The tier is computed from rolling spend. Detail when planned.

### FR-CUS-005 — Feedback and ratings
`Release: R2 · Priority: P2 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want ratings and comments per visit, so that I can improve service.
- **Acceptance criteria:**
  - AC-1: Feedback links to the order/session, branch and staff.
  - AC-2: Low ratings alert the manager.

### FR-CUS-006 — Complaints with resolution workflow
`Release: R3 · Priority: P2 · Status: [Proposed]`
- **Story:** As a BRANCH_MANAGER, I want complaints tracked to resolution, so that none are ignored.
- **Acceptance criteria:**
  - AC-1: Complaint states are OPEN → IN_REVIEW → RESOLVED / REJECTED, with an optional refund link. Detail when planned.

### FR-CUS-007 — Segments and SMS campaigns
`Release: R4 · Priority: P2 · Status: [Proposed]`
- **Story:** As a MARKETING_MANAGER, I want to message customer segments, so that I can promote offers.
- **Acceptance criteria:**
  - AC-1: Only consented customers are targeted (FR-CUS-008). Detail when planned.

### FR-CUS-008 — Marketing consent and personal-data deletion requests
`Release: R1 · Priority: P0 · Status: [Proposed]`
- **Story:** As a REGISTERED_CUSTOMER, I want control over marketing messages and my personal data, so that my privacy is respected.
- **Details:**
  - Consent is recorded per purpose (marketing SMS, email) with timestamp, source channel and wording version. Operational messages (OTP, order ready) need no marketing consent **[Verify against applicable BD law]**.
  - Deletion request: personal fields are anonymized. Financial records keep non-personal data and the legally required buyer fields (e.g. BIN on invoices) **[Verify]**.
- **Acceptance criteria:**
  - AC-1: A customer without marketing consent is excluded from campaigns.
  - AC-2: A deletion request anonymizes name, phone, email and addresses within the SLA (NFR-PRIV-002). Orders remain with the customer reference replaced.
  - AC-3: Consent changes are audited.
- **Business rules:** BR-CUS-002, BR-CUS-003
- **Depends on:** NFR-PRIV-001, NFR-PRIV-002, FR-AUD-001

## 3. Business rules

| ID | Rule | Tag | Applies to |
|---|---|---|---|
| BR-CUS-001 | Customer phone numbers are unique per tenant after normalization to E.164 | [Proposed] | FR-CUS-001 |
| BR-CUS-002 | Marketing messages go only to customers with active consent for that purpose | [Proposed] | FR-CUS-007, 008 |
| BR-CUS-003 | Erasure anonymizes personal data but never deletes financial records required by law | [Proposed] [Verify] | FR-CUS-008 |

## 4. Data touched
CustomerProfile, Address, Consent (purpose, status, source, timestamp, version), LoyaltyAccount and LoyaltyTransaction (R3), Feedback, Complaint.

## 5. Permissions introduced

| Permission | Default role templates |
|---|---|
| `customers.profile.view` / `customers.profile.edit` | CASHIER, WAITER (view), SUPERVISOR, BRANCH_MANAGER |
| `customers.profile.view_history` | SUPERVISOR, BRANCH_MANAGER, MARKETING_MANAGER |
| `customers.data.export` | OWNER, ORG_ADMIN (sensitive, audited) |
| `customers.data.erase` | OWNER, ORG_ADMIN |
| `customers.campaign.manage` | MARKETING_MANAGER (R4) |

## 6. Open questions and resolved decisions
- **Q-218:** Should loyalty redemption work as a payment method (affects VAT base) or as a discount (reduces taxable amount)? (Tax advisor.)
- **Q-219 (primary Q-351) — Answered 2026-12-21:** cross-border hosting (AWS Singapore) proceeds with R1 data minimization (QR guests anonymous; no customer accounts until R2; only an optional name and phone for takeaway and optional buyer name/BIN on invoices), data-classification tags (NFR-PRIV-003), a DPA template and a privacy notice. Legal sign-off at **G-LEGAL** before R1 go-live and before R2 customer accounts ([bangladesh-context](../../03-business-domain/bangladesh-context.md) §9).
