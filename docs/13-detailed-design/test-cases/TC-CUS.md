# Test Cases — CUS (Customers: profiles, consent, data-subject requests)

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [test-cases README](README.md), [FR-CUS](../../04-requirements/functional/FR-CUS.md), [edge-cases](../../10-quality/edge-cases.md), [non-functional](../../04-requirements/non-functional.md)

Execution fields for every row: Actual result: — · Status: Not run · Last run: —

All phone numbers come from the reserved fake range (test-strategy §4, "Test data rules").

### FR-CUS-001 — Customer profile (phone as primary key, name, email, addresses, preferences)
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-CUS-001-01 | FR-CUS-001 AC-1 | none | Local and E.164 forms of a phone resolve to the same profile | Unit | Equivalence | Profile with +8801700000010 | 1. Search "01700-000010". 2. Search "+8801700000010". 3. Search "8801700000010". | All three return the same profile id | `cus_searchCustomers` | P1 | S2 | To automate (unit) | CI |
| TC-CUS-001-02 | FR-CUS-001 AC-2 | none | A duplicate phone in the same tenant is rejected and the existing profile is shown | Integration | Negative | Profile with +8801700000010 in Tenant A | 1. Create a profile with "01700000010". | 409 `CUSTOMER_PHONE_EXISTS`; details carry the existing id | `cus_createCustomer` | P1 | S2 | To automate (integration) | CI |
| TC-CUS-001-03 | FR-CUS-001 AC-2 | none | The same phone may exist in another tenant | Security | Equivalence | `fx-two-tenants`; the phone exists in Tenant A | 1. Create the same phone in Tenant B. 2. Search from Tenant A for Tenant B's id. | Step 1: 201 in Tenant B; step 2: 404 `NOT_FOUND` | `cus_createCustomer` · `cus_getCustomer` | P1 | S1 | To automate (security) | CI |
| TC-CUS-001-04 | FR-CUS-001 AC-1 | none | Invalid phone formats are rejected | Unit | Boundary | Inputs "017000", "+1415555", "01700-0000100" | 1. Create a profile with each. | 422 `CUSTOMER_PHONE_INVALID` for each | `cus_createCustomer` | P1 | S3 | To automate (unit) | CI |

### FR-CUS-002 — Customer order history
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-CUS-002-01 | FR-CUS-002 AC-1 | none | Order history shows date, branch, channel, total and status with a link | Integration | Positive | Customer with 3 orders over 2 branches and 2 channels; user with `customers.profile.view_history` | 1. List the customer's orders. | 3 rows with the 5 fields and order ids, newest first | `cus_listCustomerOrders` | P1 | S3 | To automate (integration) | CI |
| TC-CUS-002-02 | FR-CUS-002 AC-1 | none | History needs `customers.profile.view_history` | Security | Negative | CASHIER without the permission | 1. List orders. | 403 `PERMISSION_DENIED` | `cus_listCustomerOrders` | P1 | S2 | To automate (security) | CI |

### FR-CUS-008 — Marketing consent and personal-data deletion requests
| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-CUS-008-01 | FR-CUS-008 AC-1 | none | A customer without marketing consent is excluded from the campaign audience | Integration | Equivalence | 3 customers: SMS consent given, withdrawn, never given | 1. Build the marketing SMS audience from consents. | Only the first customer is included | `cus_listConsents` · `cus_recordConsent` · `customers.consent.changed` | P0 | S1 | To automate (integration) | CI |
| TC-CUS-008-02 | FR-CUS-008 AC-2 | none | Erasure anonymizes name, phone, email and addresses; orders remain with the reference replaced | Integration | State transition | Customer with orders and an invoice with buyer BIN | 1. Create an erasure request. 2. Verify identity. 3. Execute. 4. Read the orders and invoice. | Profile ANONYMIZED; personal fields cleared; orders keep a pseudonymous reference; invoice buyer BIN kept ([Verify] G-LEGAL); `customers.data_request.received`, `customers.profile.anonymized`, `customers.data_request.completed` | `cus_createErasureRequest` · `cus_verifyDataSubjectRequest` · `cus_executeErasure` · `customers.profile.anonymized` · `customers.data_request.completed` | P0 | S1 | To automate (integration) | CI |
| TC-CUS-008-03 | FR-CUS-008 AC-2 | none | An anonymized profile cannot be changed and a wrong action type is refused | Integration | Negative | Anonymized profile; open export request | 1. Update the anonymized profile. 2. Execute erasure on the export request. | Step 1: 409 `CUSTOMER_ANONYMIZED`; step 2: 422 `CUSTOMER_REQUEST_TYPE_MISMATCH` | `cus_updateCustomer` · `cus_executeErasure` | P0 | S2 | To automate (integration) | CI |
| TC-CUS-008-04 | FR-CUS-008 AC-2 | none | Requests are fulfilled within the NFR-PRIV-002 SLA of 30 days | Integration | Boundary | Requests received 29 and 31 days ago, still open | 1. List data-subject requests. | Both listed with due date; the 31-day one flagged overdue | `cus_listDataSubjectRequests` | P0 | S2 | To automate (integration) | CI |
| TC-CUS-008-05 | FR-CUS-008 AC-3 | none | Consent changes are audited | Integration | Positive | Customer with SMS consent | 1. Withdraw SMS consent. 2. Read the audit log. | Consent row with timestamp, source channel and wording version; audit entry; `customers.consent.changed` | `cus_recordConsent` · `aud_listAuditEntries` · `customers.consent.changed` | P0 | S2 | To automate (integration) | CI |
| TC-CUS-008-06 | FR-CUS-008 AC-2 | none | Data export request produces the customer's data | Integration | Positive | User with `customers.data.export` | 1. Create an export request. 2. Verify. 3. Execute. | Export with profile, consents and order list; `customers.data_request.completed` | `cus_createExportRequest` · `cus_executeExport` · `customers.data_request.completed` | P0 | S2 | To automate (integration) | CI |
