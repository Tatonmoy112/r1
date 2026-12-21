# Glossary (Ubiquitous Language)

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [bounded-contexts](../06-domain-model/bounded-contexts.md), [conceptual-erd](../06-domain-model/conceptual-erd.md), [state-machines](../06-domain-model/state-machines.md)

These terms are used **exactly** in documents, code (class, table and event names), APIs and UI copy. The Bangla (BN) column holds **[Proposed]** UI wording; a native copywriter must review it before release ([Q-010](../12-project-management/open-questions.md)).

## Organization & platform

| Term | BN (UI) | Definition |
|---|---|---|
| Platform | প্ল্যাটফর্ম | Our SaaS business and the software operated by us |
| Tenant | — (internal) | A client organization (legal business) with isolated data. Shown in the UI as "Business". |
| Brand | ব্র্যান্ড | A restaurant brand owned by a tenant (the demo plan's "Restaurant") |
| Branch | শাখা | A physical outlet or kitchen where operations happen |
| Floor / Zone | ফ্লোর / জোন | Areas of a branch used to group tables |
| Table | টেবিল | A seating location with capacity; master data, separate from its live state |
| Station | স্টেশন | A preparation point (grill, bar, bakery, packing) that receives kitchen tickets |
| Device | ডিভাইস | A registered terminal with a role mode: POS, WAITER, KDS, EXPO, ORDER_DISPLAY, KIOSK, EDGE_AGENT |
| Branch Edge Agent | — | A local service on the branch LAN for offline relay, printing and the sync queue ([ADR-007](../11-adr/ADR-007-offline-edge-agent.md)) |
| Plan | প্যাকেজ | A commercial package of modules, channels and limits |
| Subscription | সাবস্ক্রিপশন | A tenant's contract for a plan over a term |
| Entitlement | — | What a tenant **may** use, from its subscription |
| Enablement | চালু/বন্ধ | Whether an entitled module or channel is **switched on** at a given level (e.g. a branch) |
| Permission | অনুমতি | What a **user** may do (`context.resource.action`) |
| Business rule | ব্যবসায়িক নিয়ম | A condition or policy applied to an operation (e.g. a discount above 10% needs a manager) |
| Business template | টেমপ্লেট | A preset bundle of configuration and roles for a business type |
| Training mode | প্রশিক্ষণ মোড | A sandbox mode for a branch or device. Orders are watermarked "TRAINING" and excluded from reports, invoices, inventory and legal numbering (FR-PLT-016) |
| Go-live gate | গো-লাইভ গেট | A sign-off required in the R1 Deploy stage before pilot go-live: **G-TAX** (VAT consultant), **G-LEGAL** (legal counsel), **G-SITE** (site survey by tech lead and pilot client), **G-ACCT** (accountant, during UAT). See [delivery-lifecycle](../12-project-management/delivery-lifecycle.md) |

## Ordering

| Term | BN (UI) | Definition |
|---|---|---|
| Channel | অর্ডারের মাধ্যম | **Where** an order originates: QR, KIOSK, POS, WAITER, ONLINE, PHONE, AGGREGATOR |
| Fulfillment type | সরবরাহের ধরন | **How** the customer receives it: DINE_IN, TAKEAWAY, SCHEDULED_PICKUP, DELIVERY (+ CURBSIDE, ROOM_SERVICE later) |
| Order | অর্ডার | A commercial request for items from one channel at one time. It has commercial, preparation, fulfillment and payment states. |
| Order item | অর্ডারের আইটেম | One line of an order. Stores a **snapshot** of name, variant, modifiers, price and tax. |
| Round | রাউন্ড | One submission of items into a dining session (e.g. the second drinks order) |
| Dining session | ডাইনিং সেশন | One guest group's visit: table(s), guest count, waiter, all orders, service requests, checks and payments |
| Course | কোর্স | A serving sequence group (starter, main, dessert, drink) used for hold/fire |
| Hold / Fire | হোল্ড / ফায়ার | Keep items from the kitchen / release them to the kitchen |
| Void | বাতিল (আইটেম) | Remove an item from an order, with a reason. Approval is needed once preparation has started. |
| Cancel | অর্ডার বাতিল | Terminate a whole order under a state-dependent policy |
| Sold out ("86") | শেষ হয়ে গেছে | Product temporarily unavailable |
| Service request | সার্ভিস অনুরোধ | A guest request from QR: call waiter, water, cutlery, bill |
| Token | টোকেন | Short number used to call takeaway/kiosk orders |
| Order number | অর্ডার নম্বর | Human-readable number per branch per business day (offline-safe ranges) |
| Business day | ব্যবসায়িক দিন | Trading day for reporting and closing; may end after calendar midnight |
| Idempotency key | — | Client-supplied key that makes a retried command take effect only once |

## Kitchen

| Term | BN (UI) | Definition |
|---|---|---|
| Kitchen ticket | কিচেন টিকেট | A station's work unit for one order round |
| KDS | কিচেন ডিসপ্লে | Kitchen Display System: screen that shows tickets |
| KOT | কেওটি | Kitchen Order Ticket: printed ticket |
| Bump | সম্পন্ন | Mark an item or ticket done on the KDS |
| Recall | ফেরত আনুন | Bring a bumped ticket back |
| Expo | এক্সপো | Coordination point that checks all stations' items before serving |
| Routing | রাউটিং | Rules that send each item to its station |

## Billing, payments & cash

| Term | BN (UI) | Definition |
|---|---|---|
| Check (bill) | বিল | A payable document grouping allocated order items/amounts. A session can have several checks (split bill). |
| Pre-bill | প্রি-বিল | Printed check for the guest to review before paying |
| Invoice (VAT invoice) | কর চালানপত্র | Immutable legal tax document (Mushak 6.3) issued once per check when it is paid (Q-262, gate G-TAX) |
| Per-register invoice series | রেজিস্টার-ভিত্তিক চালান নম্বর | Gap-free invoice numbering `<branch>-<register>-<sequence>`, issued by the paying POS register at the moment of issue, online or offline, so every invoice is final (FR-BIL-005, BR-BIL-012) |
| Split tender | একাধিক পেমেন্টে বিল পরিশোধ | One check paid by several payments (e.g. three guests share one bill equally). Equal and custom-amount splits are split tender; they do not create new checks |
| Credit note | ক্রেডিট নোট | Document correcting an issued invoice (refund/adjustment), in Mushak 6.7 format |
| Payment | পেমেন্ট | Money received against a check by a method (cash, card, MFS, gateway) |
| MFS | মোবাইল ব্যাংকিং | Mobile financial services, e.g. bKash, Nagad, Rocket |
| Refund | ফেরত | Money returned to a customer, as a separate entity linked to the payment |
| Payment void | পেমেন্ট বাতিল | Reversal of a captured payment before settlement / shift close |
| Tendered / Change | প্রদত্ত / ফেরত টাকা | Cash given by the customer / cash returned |
| Service charge | সার্ভিস চার্জ | Configured charge added to dine-in checks |
| VAT | ভ্যাট (মূল্য সংযোজন কর) | Value Added Tax per Bangladesh law; pilot tax profile "Restaurant (standard)" = 5% (gate G-TAX) |
| Tax profile | কর প্রোফাইল | Effective-dated set of tax rates (VAT, SD) assigned to a branch, e.g. "Restaurant (standard)" |
| SD | সম্পূরক শুল্ক | Supplementary duty, where applicable; configured but off for the pilot profile |
| BIN | বিআইএন | Business Identification Number (VAT registration) |
| Minor unit | পয়সা | Smallest currency unit (BDT: poisha, 1/100 taka). All money is stored as an integer count of minor units. |
| Register / Cash drawer | ক্যাশ ড্রয়ার | Physical drawer bound to a POS device |
| Shift | শিফট | A cashier's accountability period on a register, opened with a float and closed with a count |
| Float | ওপেনিং ক্যাশ | Opening cash in the drawer |
| Paid-in / Paid-out | ক্যাশ ইন / ক্যাশ আউট | Non-sale cash movements with a reason |
| X report / Z report | এক্স / জেড রিপোর্ট | Mid-shift snapshot / closing report |
| Variance | পার্থক্য | Counted cash minus expected cash |

## Customers

| Term | BN (UI) | Definition |
|---|---|---|
| Guest customer | অতিথি | A customer without an account (optional name/phone) |
| Registered customer | নিবন্ধিত গ্রাহক | A customer with a phone-OTP account |
| Consent | সম্মতি | Recorded permission for marketing communication |

## Metrics (defined precisely in FR-RPT-014)

| Term | Definition (summary) |
|---|---|
| Gross sales | Sum of line prices before discounts, excluding tax and charges (Q-221) |
| Net sales | Gross sales − discounts − post-fire voids; excludes VAT, SD and service charge (Q-221) |
| Collected | Payments captured minus refunds in the period, by method |
| Revenue recognized | Net sales of checks settled in the business day (carried-over checks count on their settlement day); refunds count on the day issued |

Exact formulas and edge rules are in the RPT requirements ([FR-RPT](../04-requirements/functional/FR-RPT.md)).
