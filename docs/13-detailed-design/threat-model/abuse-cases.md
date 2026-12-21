# Abuse cases

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [threat model](README.md), [security test plan](security-test-plan.md), [security-architecture](../../07-architecture/security-architecture.md), [TC-SEC](../test-cases/TC-SEC.md), [risk register](../../12-project-management/risk-register.md)

These are misuse stories told from the adversary's side, one group per adversary. They help product owners, testers and the pen-test vendor see the threats as scenarios. Each story links the threat rows that hold its rating, controls and verifying tests. All names and data in the stories are illustrative.

## 1. Guest

| # | Misuse story | How the design stops or catches it | Threats |
|---|---|---|---|
| G-1 | From home, I scan an old photo of a table code and send ten plates of biryani to a table I am not at. | The session token is bound to an OPEN session. The first round of every session needs staff acceptance, so the waiter sees nobody at the table and rejects it. | [THR-QR-01](flows/qr.md) |
| G-2 | I scan the code of the table next to mine and add drinks to their bill. | Rounds show on that table's page and to its waiter. The value cap sends large rounds for approval. The session PIN can be switched on for venues where this happens. | [THR-QR-02](flows/qr.md) |
| G-3 | I edit the cart in my browser so a ৳450 dish costs ৳45. | The server prices every line itself and ignores client totals. | [THR-QR-04](flows/qr.md) |
| G-4 | I change the bill URL or IDs to see what the big table ordered. | My cookie is scoped to my own session, and foreign IDs give 404. | [THR-QR-08](flows/qr.md) |
| G-5 | I put `<script>` or printer codes in my order note to mess with the kitchen. | Notes are plain text everywhere, and control bytes are stripped before printing. | [THR-QR-06](flows/qr.md), [THR-KIT-04](flows/kit.md) |
| G-6 | I hammer "Call waiter" and "Place order" all evening. | Per-session and per-IP rate limits apply, plus one open request per type. | [THR-QR-11](flows/qr.md) |

## 2. Insider cashier

| # | Misuse story | How the design stops or catches it | Threats |
|---|---|---|---|
| C-1 | I take ৳800 cash but record it as bKash with a made-up transaction ID, then keep the cash. | The TrxID must be unique. Unverified MFS payments stay on "Payments to verify" until a manager matches them with the merchant statement, and a disputed payment names the capturing cashier. | [THR-PAY-01](flows/pay.md) |
| C-2 | I watched the manager type their PIN, and I use it to approve my own discounts and voids. | The approval is single-use and bound to the command, and the self-approval exceptions report lists it. The residual is detection, not prevention, until the PIN is changed. | [THR-POS-01](flows/pos.md), [THR-AUTH-05](flows/auth.md) |
| C-3 | After the customer leaves, I void the paid sale and pocket the cash. | No void after the invoice or after shift close; only a refund, which needs approval and a credit note. | [THR-PAY-11](flows/pay.md), [THR-PAY-10](flows/pay.md) |
| C-4 | I open the drawer with "no sale" or log a paid-out to cover a shortage. | No-sale needs a permission and a reason and is counted on X/Z. A paid-out above the threshold needs a manager. Variance above the threshold needs someone else's approval. | [THR-PAY-12](flows/pay.md), [THR-PAY-13](flows/pay.md) |
| C-5 | I call the refund API from the browser console, since the button is only hidden. | Every operation checks its permission on the server, and generated tests cover every role. | [THR-POS-10](flows/pos.md) |
| C-6 | I go offline on purpose so the cloud cannot stop my discounts. | Offline limits are lower than online ones. Refunds stay REQUESTED offline. Every command is checked again on sync. | [THR-SYN-13](flows/syn.md), [THR-SYN-04](flows/syn.md) |
| C-7 | I reprint an old receipt to show a "paid" slip for a new order. | Reprints say COPY with a count and are audited. | [THR-PAY-07](flows/pay.md) |

## 3. Stolen device

| # | Misuse story | How the design stops or catches it | Threats |
|---|---|---|---|
| S-1 | I grab a waiter tablet from the counter and try to use it at home. | The device token works only for that device and branch. The manager revokes it from admin. On its next connection it uploads its outbox and wipes. | [THR-DEV-02](flows/dev.md), [THR-DEV-06](flows/dev.md) |
| S-2 | I copy the tablet's storage and guess the cached PIN verifiers offline. Then my friend on staff uses the manager's PIN on the POS. | The verifiers are salted and slow-hashed, held only for branch staff, on disk-encrypted devices. A short PIN can still be guessed offline. **Open residual:** PINs cached on a lost device should be rotated (CR candidate). | [THR-DEV-05](flows/dev.md) |
| S-3 | I keep the stolen device offline and make orders in the branch's name later. | Commands created after the revocation are quarantined. A revoked device is refused by the agent and by the cloud. | [THR-DEV-08](flows/dev.md), [THR-SYN-12](flows/syn.md) |

## 4. Rogue LAN host

| # | Misuse story | How the design stops or catches it | Threats |
|---|---|---|---|
| L-1 | I join the restaurant Wi-Fi and send a drawer-kick pulse to the receipt printer. | Guest Wi-Fi is isolated from the staff network at install (site survey), and the drawer variance shows at shift close. **Residual High:** this depends on site network set-up. | [THR-KIT-01](flows/kit.md) |
| L-2 | I run a fake "edge agent" so the tablets send me PINs and orders. | The tablets accept only the agent's hostname, which has a publicly trusted certificate. A rogue host has no valid certificate. | [THR-SYN-02](flows/syn.md) |
| L-3 | I get a staff browser to open my web page, which then uses DNS rebinding to reach the agent. | The agent checks Host and Origin. The Local Network Access permission is granted only at pairing. | [THR-SYN-03](flows/syn.md) |
| L-4 | I point a laptop at the agent as if I were a KDS to read tickets. | Every agent endpoint except health needs a device token. | [THR-KIT-02](flows/kit.md), [THR-SYN-01](flows/syn.md) |

## 5. Malicious tenant admin

| # | Misuse story | How the design stops or catches it | Threats |
|---|---|---|---|
| A-1 | As a branch manager, I export the whole customer list with phone numbers before I quit. | Personal-data columns need a separate permission. Exports are audited, user-bound and expire. **Residual Medium:** an owner may export their own data. | [THR-ADM-07](flows/adm.md) |
| A-2 | I put a script in a dish name so it runs in guests' phones. | Output is encoded, and CSP blocks inline script. | [THR-ADM-02](flows/adm.md) |
| A-3 | I remove the VAT fields from the invoice template. | Legally mandatory fields cannot be removed. | [THR-ADM-03](flows/adm.md) |
| A-4 | I make a custom role with more rights than I have and give it to myself. | You cannot grant what you do not hold. | [THR-AUTH-11](flows/auth.md) |
| A-5 | I change a price and then deny it. | Settings and catalog are versioned and audited with old and new values. | [THR-ADM-05](flows/adm.md) |
| A-6 | I try to reach another restaurant's data on the same platform. | The tenant comes from credentials, and RLS is forced and fail-closed. | [THR-TEN-01](flows/ten.md), [THR-TEN-06](flows/ten.md) |

## 6. Platform support staff

| # | Misuse story | How the design stops or catches it | Threats |
|---|---|---|---|
| P-1 | I look at a restaurant's sales out of curiosity, without a ticket. | There is no standing access. A grant approved by the owner is needed. | [THR-SUP-05](flows/sup.md) |
| P-2 | I ask the owner for "quick access" and keep using it next week. | Grants are time-boxed, and every request checks expiry and scope. The owner can revoke at any time. | [THR-SUP-02](flows/sup.md), [THR-SUP-06](flows/sup.md) |
| P-3 | I use emergency access alone at night. | Emergency access needs two different platform approvers, and the owner is notified at once. | [THR-SUP-08](flows/sup.md) |
| P-4 | I change a setting while I only have read access. | Grants are read-only by default; writes need an explicit write grant. | [THR-SUP-03](flows/sup.md) |
| P-5 | My platform password is phished. | MFA is mandatory, the platform realm is separate, and a fresh MFA is needed to enter a grant. | [THR-SUP-01](flows/sup.md) |

## 7. Competitor scraping menus

| # | Misuse story | How the design stops or catches it | Threats |
|---|---|---|---|
| M-1 | I script the guest menu of every restaurant on the platform to copy prices and dishes. | Per-IP limits and bot alerting slow it down. The menu is public by nature, so this is accepted as a Low residual. | [THR-QR-10](flows/qr.md) |
| M-2 | I guess table codes and branch slugs to find every restaurant and table. | Tokens are signed and not sequential, and every guess gets the same generic "invalid code" page. | [THR-QR-05](flows/qr.md), [THR-QR-10](flows/qr.md) |
| M-3 | I flood the QR endpoints during a rival's dinner rush. | CDN, WAF and per-IP limits apply, and staff fall back to waiter ordering. **Residual Medium:** this depends on the provider. | [THR-QR-12](flows/qr.md) |
