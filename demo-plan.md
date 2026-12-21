# **Restaurant Self-Service Ordering & POS System**

Phase 01 — Business Domain Analysis, Product Discovery & Requirements Identification · Version 0.1

What we should build is not simply a POS application or six separate ordering applications. We should build a **Unified, Modular, Multi-Tenant Restaurant Management and Ordering Platform** that can be configured for different restaurant businesses.

We develop and maintain one core product. Each client receives access to the modules, ordering channels, interfaces, integrations and operational features they require, without having to maintain a separate codebase for each client.

I have also reviewed your uploaded *Universal Software Project Initialization & Engineering Guidelines*. We will follow its discovery-first approach, distinguish confirmed requirements from proposals, identify dependencies and business rules, and avoid implementation before the relevant requirements and designs are approved.&#x20;

Pasted text.txt



At this stage, we should focus on understanding the complete system rather than selecting a technology stack or writing code.

# **1. Overall product vision**

Our platform should bring customer ordering, restaurant operations, kitchen management, payments, inventory, employee management and business administration into one connected ecosystem.

### **Restaurant Ordering Channels**

QR Ordering

Self-Service Kiosk

Cashier POS

Waiter Ordering

Online Ordering

Takeaway Ordering

## **Unified Restaurant Core**

Orders · Menus · Pricing · Business Rules · Payments · Customers · Permissions

Kitchen Management

Table Management

Inventory

Billing & Payments

Staff Management

Reports & Analytics

Delivery Management

Customer & Loyalty

Restaurant Admin

**Central Platform Administration**

Clients · Branches · Subscriptions · Modules · Configuration · Monitoring

Conceptual product structure — not a finalized technical architecture.

The fundamental principle is **many interfaces, one business system**.

For example, if a customer orders a burger using QR ordering, another orders it from a kiosk, and a cashier enters another order, all three orders should use the same underlying order management, pricing, kitchen and inventory rules.

We should not duplicate the core business logic for each ordering application.

# **2. Types of businesses the platform should accommodate**

We should consider different restaurant operating models from the beginning so that we do not design a system that works only for one restaurant type.

| Business type            | Primary requirements                                          |
| ------------------------ | ------------------------------------------------------------- |
| Fine dining restaurant   | Tables, reservations, waiters, course management, split bills |
| Casual dining restaurant | QR ordering, waiters, POS, kitchen                            |
| Fast-food restaurant     | Kiosk, counter POS, order tokens, quick preparation           |
| Café and coffee shop     | Quick billing, modifiers, loyalty                             |
| Bakery                   | Retail POS, inventory, takeaway                               |
| Food court               | Kiosks, tokens, multiple food counters                        |
| Cloud kitchen            | Online orders, delivery, kitchen management                   |
| Takeaway restaurant      | Pickup orders, packaging, order tracking                      |
| Buffet restaurant        | Per-person pricing, timed sessions, add-ons                   |
| Hotel restaurant         | Table service, room billing integration                       |
| Food truck               | Portable POS, limited menus, offline considerations           |
| Franchise restaurant     | Centralized management, branch-level operations               |
| Multi-brand restaurant   | Multiple brands, shared kitchen and resources                 |
| Restaurant chain         | Central menus, pricing, inventory and consolidated reporting  |

These are candidate market segments, not a commitment to implement every specialized workflow in the first release.

# **3. Important business-domain distinction**

One of the most important decisions is separating **where an order originates** from **how it is fulfilled**.

Although you identified six ordering systems, takeaway is primarily a fulfillment type, while QR, kiosk, cashier, waiter and online are ordering channels.

We should support a dedicated takeaway interface or workflow where needed, but underneath it should use the same order management system.

### **Ordering channel**

Where the order comes from

QR table

Self-service kiosk

Cashier POS

Waiter application

Online website/app

Phone or manual ordering

Third-party platform

### **Fulfillment type**

How the customer receives it

Dine-in

Takeaway

Scheduled pickup

Curbside pickup

Home delivery

Room service

Drive-through

For example:

| Ordering channel | Fulfillment type | Payment timing        |
| ---------------- | ---------------- | --------------------- |
| QR table         | Dine-in          | After eating          |
| Kiosk            | Dine-in          | Before preparation    |
| Kiosk            | Takeaway         | Before preparation    |
| Cashier POS      | Takeaway         | At counter            |
| Waiter           | Dine-in          | After eating          |
| Online           | Delivery         | Online or on delivery |
| Online           | Scheduled pickup | Online or on pickup   |
| Phone            | Takeaway         | On pickup             |

Separating these concepts will allow us to support new business models without rebuilding the entire ordering engine.

# **4. Complete ordering system analysis**

## **4.1 QR Table Ordering System**

[Lune Yazılım](https://images.openai.com/static-rsc-4/JbhF3Bpk7LKl6REFf-wtR2JHVn657etXLmclYs3ef2SZqurfik-PF8K9emIaHhOzFR-58W9loEnQReuV3by_94p-n2Ht2zoKqmcbVYgrwlG6ZvILHo7GD7PkKCrde7ZigDDSvH7zLegCvQffOyPs2zv1YDXQ0_G9nsCfYszf1kE?purpose=inline)

Customers scan a QR code placed on a restaurant table using their own mobile device. They can browse the menu, place orders, request assistance and pay without necessarily installing an application.

**Customer workflow:**

1

Scan table QR code

2

Identify restaurant, branch and table

3

Browse digital menu

4

Select items and customize

5

Review cart and submit order

6

Restaurant accepts order or auto-confirms

7

Kitchen prepares food

8

Food is served

9

Request bill or complete payment

10

Close dining session

| Feature group        | Possible functionalities                                  |
| -------------------- | --------------------------------------------------------- |
| QR management        | Generate, download, print, replace, deactivate QR codes   |
| Table identification | Branch, floor, zone, table number                         |
| Digital menu         | Categories, images, prices, descriptions, allergens       |
| Customer ordering    | Cart, modifiers, special instructions, quantity           |
| Group dining         | Multiple customers ordering from the same table           |
| Additional orders    | Order more food during an active dining session           |
| Order approval       | Automatic acceptance or staff approval                    |
| Order tracking       | Accepted, preparing, ready, served                        |
| Service requests     | Call waiter, water, cutlery, request assistance           |
| Billing              | Request bill, individual or combined bill                 |
| Payments             | Online payment, counter payment, waiter collection        |
| Customer feedback    | Ratings, reviews, complaints                              |
| Security             | Expired sessions, unauthorized remote ordering prevention |

**Important scenarios:** Multiple customers scan the same table; a waiter adds items to a QR order; a customer orders using an old QR photograph; an occupied table changes; customers want separate bills; a restaurant wants QR menu browsing without self-ordering.

QR ordering must be configurable as menu-only, order-enabled, payment-enabled or fully self-service.

## **4.2 Self-Service Kiosk System**

[Self Ordering Kiosk For Restaurants | LKS Koisk Manufacturer](https://images.openai.com/static-rsc-4/JbtdUyUzI-Z5Dkgpr4PbgzW_3FSJ6_F5EjA8MSaMkwnUjTqtPZBa8KBlx4a1FdCV60nw2IcFDupJmeIgLsFqGhs6717NcBX2M71QPMncT1XBXkEb9EnqBD13pBeoPLdtfVQQYoXHJTuhuRlXHcMW6DFwi7YcCMpmN7vaUwKrS2M?purpose=inline)

A dedicated touchscreen interface installed inside the restaurant. It should be optimized for customers who want to order without interacting with a cashier.

| Feature group         | Possible functionalities                                 |
| --------------------- | -------------------------------------------------------- |
| Welcome screen        | Branding, promotional banners, language selection        |
| Order type            | Dine-in or takeaway                                      |
| Menu browsing         | Visual categories, large touch targets                   |
| Product customization | Sizes, toppings, add-ons, meal combinations              |
| Upselling             | Suggested drinks, desserts, upgrades                     |
| Cart                  | Quantity, removal, pricing breakdown                     |
| Payment               | Integrated payment terminal, QR payment, counter payment |
| Order identification  | Token number, optional table number                      |
| Receipt               | Printed or digital receipt                               |
| Accessibility         | Readable text, accessible controls, multiple languages   |
| Session management    | Idle timeout, automatic reset after completion           |
| Device management     | Registration, heartbeat, configuration, status           |
| Failure management    | Printer errors, payment errors, disconnected kiosk       |

The kiosk must have a different user experience from the cashier POS even though both use the same backend business rules.

## **4.3 Cashier POS Ordering System**

[US Payrun - Top Point Of Sale Systems For Your Business](https://images.openai.com/static-rsc-4/peTXaP4x9aS_opo-9phYl3L43xzOSQZTjwAUNbDif65MEd_G0s0U5I1D6Ze7QDYUjPPSrRdoDZFzzxh3CTgIdpsz8H_6z0IIUhVhBrpapwrtF1HKPVRmdAj4rtKuMOr-cDuQobVcfOlZxfAkgIL5-oZAPeYBgCD6dZBDbwF-518?purpose=inline)

The cashier POS is a staff-operated interface for fast ordering, billing, payment collection and cash management. It will be one of the most business-critical components of the platform.

| Feature group       | Possible functionalities                                |
| ------------------- | ------------------------------------------------------- |
| Order creation      | Dine-in, takeaway, delivery, phone orders               |
| Quick ordering      | Favorites, category shortcuts, search                   |
| Cart management     | Add, remove, edit, hold and resume orders               |
| Table management    | Assign table, transfer, merge                           |
| Billing             | Generate invoice, tax, service charges                  |
| Discounts           | Item-level, order-level, coupons, authorized discounts  |
| Payments            | Cash, card, mobile wallet, mixed payment                |
| Cash handling       | Opening balance, cash in/out, change calculation        |
| Shift management    | Open shift, close shift, cash reconciliation            |
| Order correction    | Void item, cancel order, correct mistakes               |
| Refunds             | Partial and full refunds with authorization             |
| Customer management | Guest or registered customer                            |
| Receipts            | Print, reprint, digital receipt                         |
| Hardware            | Cash drawer, receipt printer, payment terminal, scanner |
| Offline operations  | Supported local sales and later synchronization         |
| Audit               | Cashier activity and financial transaction history      |

The POS should prioritize speed, keyboard shortcuts, touchscreen usability and minimal interaction steps.

## **4.4 Waiter Ordering System**

[Adisyon POS Sistemi | Cafe ve Restoranlar İçin Dijital Çözüm](https://images.openai.com/static-rsc-4/0BYG0qgWHHOBZXUJ4qyeTA3cl1WLlwDDd65fhxG4CQ0c5u41MJkr6pSe6yJNWw6B46dO-05LEOD0Qcf6oEbtSaDb9EsfClPg7qL-4WIjuOjCeqDmRykNA-MS4Qt0D-AqnIw2Y7OEd4jMyWhp_UFUFSEnGZYXvdzEmLEUJSKEyzE?purpose=inline)

A mobile or tablet-friendly staff interface that allows waiters to manage customers, tables and orders directly from the dining area.

| Feature group         | Possible functionalities                       |
| --------------------- | ---------------------------------------------- |
| Table assignment      | Assigned sections and tables                   |
| Floor overview        | Available, occupied, reserved and dirty tables |
| Customer seating      | Guest count and dining session                 |
| Order taking          | Menu browsing and item customization           |
| Special requests      | Allergy notes, preparation instructions        |
| Seat management       | Assign items to individual guests              |
| Course management     | Starters, main courses, desserts               |
| Kitchen communication | Send, hold or release courses                  |
| Order tracking        | Track preparation status                       |
| Food serving          | Mark items as served                           |
| Additional orders     | Update existing dining sessions                |
| Service requests      | Receive QR customer requests                   |
| Table transfer        | Move customers and orders                      |
| Billing               | Request invoice, split bill                    |
| Payments              | Collect payment if authorized                  |
| Notifications         | Food ready, new requests, order updates        |

## **4.5 Online Ordering System**

[Restaurant Menu App](https://images.openai.com/static-rsc-4/hSVtbAfYuPE46g4IBOdSq0SRoweBal4X4j9o30E5FqAM03c6JN9A8C62OvQbj5zgu8YH_JpKkUxiT4PPfDbofIv0-QJh70ltVod7fZZOKAvkUKi0AGzdRGDTE4pMGK8efXtFw1yLRX0zhdGTvy7g4CwiWDKbSsTTwvuUwVewqAI?purpose=inline)

Each restaurant can have its own branded online ordering storefront. Customers can order remotely for delivery, pickup or other supported fulfillment types.

| Feature group      | Possible functionalities                           |
| ------------------ | -------------------------------------------------- |
| Storefront         | Restaurant branding, custom domain or subdomain    |
| Branch selection   | Manual selection, service-area-based selection     |
| Menu               | Branch-specific availability, prices and schedules |
| Customer accounts  | Registration, login, guest checkout                |
| Customer profile   | Addresses, preferences, order history              |
| Shopping cart      | Products, modifiers, instructions                  |
| Delivery           | Service areas, fees, minimum order                 |
| Pickup             | Immediate or scheduled collection                  |
| Promotions         | Coupons, offers, loyalty rewards                   |
| Payments           | Online gateway, cash on delivery                   |
| Order scheduling   | Future time slots and capacity limits              |
| Tracking           | Order status and estimated readiness               |
| Notifications      | Email, SMS, push, supported messaging providers    |
| Reordering         | Repeat a previous order                            |
| Customer support   | Cancellation requests and complaints               |
| Store availability | Opening hours, holidays, temporary closure         |

A restaurant should be able to disable delivery while keeping pickup ordering active, or disable online ordering entirely while continuing in-store operations.

## **4.6 Takeaway and Pickup System**

[Tvmedia - Interactive Digital Signage](https://images.openai.com/static-rsc-4/O_-nQvaffbAmGvvPzF3IgwFBJDoCgBsKM1eLRXGB8p1MwFoQ6_cSk0uOrnfXuasnWJJAKeNSiO-d_it8TTVvCDHE9J832oxoqRDvOaH1YzWAAONeM_HGCZaVaC7uPTopH8_sAky8WQAgyC5lY0HxMLEeuW4ehuchWvzQZOocrso?purpose=inline)

Takeaway should operate as a shared fulfillment workflow accessible from the cashier, kiosk, online storefront and phone-ordering interfaces.

| Feature group        | Possible functionalities                      |
| -------------------- | --------------------------------------------- |
| Order collection     | Counter, kiosk, online, phone                 |
| Order identification | Token, customer name, reference number        |
| Pickup scheduling    | Immediate or scheduled                        |
| Preparation queue    | Estimated preparation time                    |
| Packaging            | Packaging instructions and charges            |
| Customer display     | Preparing and ready order numbers             |
| Notifications        | Notify customer when ready                    |
| Collection           | Verify order and mark collected               |
| Payment              | Prepaid or payment upon collection            |
| Exceptions           | Late pickup, uncollected orders, cancellation |

# **5. Complete system module inventory**

The ordering interfaces are only the visible part of the product. We also need to identify the underlying operational, administrative and financial modules.

The following is our proposed master feature inventory.

## **A. Platform and SaaS management**

| ID  | Module                       | Responsibilities                                |
| --- | ---------------------------- | ----------------------------------------------- |
| M01 | Platform Super Admin         | Manage the entire platform                      |
| M02 | Tenant Management            | Create, suspend and manage client organizations |
| M03 | Restaurant Management        | Restaurant profiles, brands, business types     |
| M04 | Branch Management            | Outlets, locations, operating hours             |
| M05 | Subscription Management      | Plans, trials, renewals, subscriptions          |
| M06 | Module & Feature Management  | Enable or disable licensed functionality        |
| M07 | Configuration Management     | Client, branch, channel and device settings     |
| M08 | White-Label Management       | Logos, colors, domains and branding             |
| M09 | Identity & Access Management | Authentication, roles and permissions           |
| M10 | Device Management            | POS terminals, kiosks, tablets, displays        |

## **B. Ordering and restaurant operations**

| ID  | Module                      | Responsibilities                      |
| --- | --------------------------- | ------------------------------------- |
| M11 | QR Ordering                 | Customer table ordering               |
| M12 | Kiosk Ordering              | Self-service touchscreen ordering     |
| M13 | Cashier POS                 | Staff ordering and checkout           |
| M14 | Waiter Ordering             | Table-side order management           |
| M15 | Online Ordering             | Customer storefront                   |
| M16 | Takeaway & Pickup           | Collection workflow                   |
| M17 | Central Order Management    | Unified order lifecycle               |
| M18 | Menu Management             | Menus, categories, products           |
| M19 | Modifier Management         | Variants, options, add-ons            |
| M20 | Combo & Meal Management     | Bundles and meal deals                |
| M21 | Pricing Management          | Branch, channel and scheduled pricing |
| M22 | Table & Floor Management    | Tables, seating, floor layouts        |
| M23 | Dining Session Management   | Customer visits and open tabs         |
| M24 | Reservation Management      | Bookings, availability and deposits   |
| M25 | Queue & Waitlist Management | Waiting customers and seating         |
| M26 | Customer Service Requests   | Waiter calls and customer assistance  |
| M27 | Order Scheduling            | Preorders and time slots              |

## **C. Kitchen and fulfillment**

| ID  | Module                       | Responsibilities                         |
| --- | ---------------------------- | ---------------------------------------- |
| M28 | Kitchen Display System (KDS) | Digital preparation tickets              |
| M29 | Kitchen Order Ticket (KOT)   | Printed preparation tickets              |
| M30 | Kitchen Station Management   | Grill, bar, bakery, preparation stations |
| M31 | Preparation Management       | Item-level preparation tracking          |
| M32 | Expo & Dispatch Management   | Final checking and coordination          |
| M33 | Customer Order Display       | Preparing and ready tokens               |
| M34 | Delivery Management          | Delivery orders and dispatch             |
| M35 | Delivery Staff Management    | Driver assignment and tracking           |
| M36 | Packaging Management         | Packaging types, requirements, charges   |

## **D. Billing, payment and finance**

| ID  | Module                      | Responsibilities                             |
| --- | --------------------------- | -------------------------------------------- |
| M37 | Billing & Invoicing         | Bill calculation and invoices                |
| M38 | Payment Management          | Cash, card, digital and mixed payments       |
| M39 | Tax Management              | Configurable tax calculations                |
| M40 | Charges Management          | Service, delivery and packaging charges      |
| M41 | Discounts & Promotions      | Offers, coupons and manual discounts         |
| M42 | Refund & Cancellation       | Financial reversals                          |
| M43 | Cash Drawer Management      | Cash movements and balances                  |
| M44 | Shift & Register Management | Cashier sessions and closing                 |
| M45 | Financial Reconciliation    | Compare recorded and received payments       |
| M46 | Expense Management          | Restaurant operating expenses                |
| M47 | Accounting Integration      | Export or synchronize financial records      |
| M48 | Gift Cards & Store Credit   | Stored-value transactions                    |
| M49 | Tips & Gratuity             | Collection, recording and distribution rules |

## **E. Inventory and procurement**

| ID  | Module                       | Responsibilities                             |
| --- | ---------------------------- | -------------------------------------------- |
| M50 | Inventory Management         | Stock quantities and movement                |
| M51 | Ingredient Management        | Raw materials                                |
| M52 | Recipe Management            | Product ingredient consumption               |
| M53 | Unit of Measurement          | Weight, volume, quantity and conversions     |
| M54 | Supplier Management          | Vendor information                           |
| M55 | Purchase Management          | Purchase orders                              |
| M56 | Goods Receiving              | Received quantities and quality checks       |
| M57 | Stock Adjustment             | Correct inventory differences                |
| M58 | Stock Transfer               | Movement between branches                    |
| M59 | Waste & Spoilage             | Record losses and expired ingredients        |
| M60 | Stocktake Management         | Physical inventory counts                    |
| M61 | Food Cost Management         | Ingredient and product costing               |
| M62 | Batch & Expiry Management    | Lots, expiry dates and traceability          |
| M63 | Production & Prep Management | Prepared ingredients and semi-finished goods |

## **F. Customers, employees and marketing**

| ID  | Module                | Responsibilities                       |
| --- | --------------------- | -------------------------------------- |
| M64 | Customer Management   | Profiles and customer history          |
| M65 | Loyalty Management    | Points, rewards and membership         |
| M66 | Marketing Management  | Campaigns and customer segmentation    |
| M67 | Feedback & Reviews    | Ratings and service feedback           |
| M68 | Complaint Management  | Complaints and resolutions             |
| M69 | Employee Management   | Staff accounts and profiles            |
| M70 | Attendance Management | Employee check-in and check-out        |
| M71 | Staff Scheduling      | Work schedules and assignments         |
| M72 | Employee Performance  | Sales, service and operational metrics |

## **G. Reporting, infrastructure and supporting systems**

| ID  | Module                    | Responsibilities                           |
| --- | ------------------------- | ------------------------------------------ |
| M73 | Reporting & Analytics     | Business and operational reports           |
| M74 | Management Dashboard      | Real-time business overview                |
| M75 | Notification Management   | In-app, email, SMS and push                |
| M76 | Hardware Integration      | Printers, payment devices and peripherals  |
| M77 | Third-Party Integration   | Delivery, accounting and external services |
| M78 | Offline & Synchronization | Disconnected operation and recovery        |
| M79 | Audit Logging             | Traceable user and system actions          |
| M80 | Security & Privacy        | Data protection and access control         |
| M81 | Data Import & Export      | Migration, bulk operations and export      |
| M82 | Backup & Recovery         | Data protection and restoration            |
| M83 | Monitoring & Diagnostics  | System and device health                   |
| M84 | Client Support Management | Support requests and troubleshooting       |
| M85 | Localization              | Languages, currencies and regional formats |

**We have identified 85 candidate module areas so far.** Some will eventually be combined into larger business domains or implemented as supporting services rather than separate technical modules.

This inventory is intentionally broad. It does not mean that all 85 modules must be implemented in version one.

# **6. Multi-tenant and multi-branch system**

This is particularly important for your business model because you want to provide the same product to multiple clients.

## **Our Platform / Super Admin**

Centralized software ownership and client management

**Client A**

Fast-food chain

Branch 01

Branch 02

Branch 03

Enabled channels/modules

POS, Kiosk, KDS

**Client B**

Fine dining

Branch 01

Enabled channels/modules

QR, Waiter, POS

**Client C**

Cloud kitchen

Kitchen 01

Kitchen 02

Enabled channels/modules

Online, Delivery, KDS

Each client has an isolated business workspace, users, data and configuration.

We should distinguish the following organizational levels.

| Level      | Purpose                                |
| ---------- | -------------------------------------- |
| Platform   | Our entire software business           |
| Tenant     | An individual client organization      |
| Brand      | A restaurant brand owned by the client |
| Branch     | A physical outlet or kitchen           |
| Department | Kitchen, service, administration       |
| Station    | Grill, drinks, cashier, packing, etc.  |
| Device     | POS, kiosk, KDS, waiter tablet         |
| User       | Individual customer or staff member    |

A tenant might own one restaurant or operate 100 branches across multiple restaurant brands.

The system should accommodate both without requiring different implementations.

## **6.1 Client-specific configuration**

The platform should allow configuration of ordering channels, optional modules, business rules, permissions and devices.

Below is an interactive example of how a client configuration could work.

### **Client configuration simulator**

Example platform administration interface

Restaurant business templateFull restaurant

# **14/14**

Example features enabled

QR table ordering

Self-service kiosk

Cashier POS

Waiter ordering

Online ordering

Takeaway & pickup

Kitchen display system

Table management

Reservations

Inventory management

Advanced analytics

Customer loyalty

Delivery management

Multi-branch management

Disable allEnable all Copy config

This is a conceptual simulator. Actual configuration must enforce module dependencies and access permissions.

Configuration should be hierarchical:

**Platform defaults → Subscription entitlements → Tenant configuration → Brand configuration → Branch configuration → Channel configuration → Device settings**

We must define which settings can be overridden at each level.

For example, a client might have kiosk access at the tenant level but choose to enable kiosks in only three of its ten branches.

## **6.2 Module configuration versus user permissions**

These are different concepts and must not be mixed.

| Concept                  | Example                                              |
| ------------------------ | ---------------------------------------------------- |
| Subscription entitlement | Client has purchased inventory management            |
| Feature configuration    | Inventory is enabled for Branch A                    |
| User permission          | Warehouse manager can adjust stock                   |
| Business rule            | Stock adjustments above a threshold require approval |
| Device configuration     | POS Terminal 02 uses a particular printer            |

Hiding a feature in the frontend is insufficient. Access restrictions must also be enforced by the backend.

# **7. All system users and stakeholders**

We should identify users by their responsibilities before defining actual role permissions.

| User role              | Primary responsibilities                   |
| ---------------------- | ------------------------------------------ |
| Platform Super Admin   | Entire platform administration             |
| Platform Support       | Client support and troubleshooting         |
| Platform Finance Admin | Subscription and client billing            |
| Restaurant Owner       | Own business administration                |
| Organization Admin     | Manage brands and branches                 |
| Branch Manager         | Daily branch operations                    |
| Restaurant Supervisor  | Operational approvals                      |
| Cashier                | Orders, billing and payments               |
| Waiter                 | Table service and ordering                 |
| Receptionist / Host    | Reservations, seating and waitlist         |
| Kitchen Manager        | Kitchen operations                         |
| Chef / Kitchen Staff   | Food preparation                           |
| Bartender              | Beverage preparation                       |
| Expo Staff             | Check and coordinate prepared food         |
| Packing Staff          | Takeaway and delivery packaging            |
| Dispatch Manager       | Delivery assignments                       |
| Delivery Rider         | Deliver customer orders                    |
| Inventory Manager      | Stock management                           |
| Storekeeper            | Receiving and stock movements              |
| Procurement Officer    | Supplier purchases                         |
| Accountant             | Financial records and reconciliation       |
| Marketing Manager      | Promotions and loyalty campaigns           |
| HR / Staff Manager     | Employees and scheduling                   |
| Auditor                | Read-only operational and financial access |
| Registered Customer    | Ordering and customer account              |
| Guest Customer         | Ordering without registration              |

We should provide predefined role templates but also support custom roles with granular permissions.

For example, a small café owner might act as manager, cashier and inventory manager simultaneously, while a large restaurant might require separate staff for each responsibility.

# **8. Central Order Management System**

This will be one of the most important domains in the entire platform.

Every ordering interface should create orders through a common order management engine.

QR

Kiosk

POS

Waiter

Online

Phone

**Order intake and validation**

Menu · Availability · Pricing · Permissions · Duplicate prevention

## **Central Order Engine**

Order ID, items, source, fulfillment, lifecycle, history

Kitchen

Billing & Payment

Inventory

Fulfillment

Notifications

Reporting

## **8.1 Order lifecycle**

We must avoid using a single status to represent everything happening to an order.

A customer can have a paid order that is still being prepared, or a served order that is not yet paid.

We need separate state models.

### **Order lifecycle**

Commercial order status

Draft

Submitted

Accepted

In progress

Fulfilled

Closed

Alternative states: Rejected, Cancelled

### **Kitchen lifecycle**

Queued

Preparing

Ready

Dispatched

### **Payment lifecycle**

Unpaid

Partially paid

Paid

Other payment events: Pending, Failed, Voided, Partially refunded, Refunded

### **Fulfillment lifecycle**

Pending

Ready

Served / Collected / Delivered

These are preliminary state models. We will eventually define allowed transitions, permissions, validation rules, exceptions and recovery behavior for every status.

## **8.2 Order-related operations**

The unified engine should account for creating an order, editing it, holding it, adding items, accepting or rejecting it, splitting orders, merging orders, transferring tables, cancelling individual items, voiding orders, applying discounts, issuing refunds and retrieving order history.

An order may also contain multiple kitchen tickets, invoices, payments and fulfillment events.

We must not assume that:

- One order always equals one payment.
- One table always equals one order.
- One order always equals one kitchen ticket.
- One customer always equals one bill.
- One completed payment always means the food has been served.

These relationships are essential when we eventually design the database.

# **9. Cross-channel collaboration**

The ordering systems must work together, rather than merely exist beside each other.

Consider this real restaurant scenario.

### **Example: A single restaurant visit**

1. Four customers sit at Table 05. A waiter opens a dining session.
2. One customer scans the QR code and orders two burgers.
3. Another customer scans the same QR code and orders drinks.
4. The waiter adds fries using the waiter application.
5. The burgers and fries go to the kitchen station. The drinks go to the beverage station.
6. Kitchen staff mark each item ready independently.
7. The waiter serves the food and records the service status.
8. The customers order another round of drinks using QR ordering.
9. The customers request two separate bills.
10. The cashier collects one cash payment and one digital payment.
11. The bills are settled, the dining session closes and the table is released.

All these activities must be connected to the same dining session while retaining the original source of each order and item for reporting and auditing.

# **10. Menu and product management**

A restaurant menu is more complicated than a simple list of products and prices.

We should support the following concepts:

| Concept                  | Example                             |
| ------------------------ | ----------------------------------- |
| Menu                     | Breakfast, lunch, dinner            |
| Category                 | Burgers, pizza, beverages           |
| Product                  | Chicken burger                      |
| Variant                  | Regular, large                      |
| Modifier group           | Choose your sauce                   |
| Modifier                 | BBQ sauce                           |
| Add-on                   | Extra cheese                        |
| Combo                    | Burger + fries + drink              |
| Required selection       | Choose one beverage                 |
| Optional selection       | Add extra toppings                  |
| Selection limit          | Maximum three toppings              |
| Default modifier         | Standard mayonnaise                 |
| Ingredient               | Chicken, bun, lettuce               |
| Recipe                   | Ingredient quantities per burger    |
| Allergen information     | Milk, eggs, gluten                  |
| Dietary classification   | Vegetarian, vegan                   |
| Preparation instructions | No onions                           |
| Availability             | Temporarily sold out                |
| Scheduled availability   | Breakfast until 11 AM               |
| Branch availability      | Available only at Branch A          |
| Channel availability     | Available online but not at kiosk   |
| Channel pricing          | Different online and dine-in prices |
| Fulfillment restriction  | Dine-in only                        |
| Kitchen routing          | Send to grill station               |

## **Example product configuration**

[Chicken Burger | Сенди  – Sendy](https://images.openai.com/static-rsc-4/klfJFh-KoDxQHq6MLuc03zdHSt_KXmm25zoqrBfekOhVhQszQP0ibMGaYoVC3gYJ4htCDSJGpsYj9uxupyiAovPLCiApWfbLtlHf66eTKAIxXhW8k0aehtyGDJZ-ECJVPBGvZMfXKzewWRDPdDOT1Ua0U7HFcN3EDDC-8ck82Vg?purpose=inline)

## **Chicken Burger**

Illustrative restaurant product

# **৳250**

**Select size**

Regular

৳250

Large

৳350

**Add-ons**

Extra cheese

+৳40

Extra chicken patty

+৳100

Extra sauce

+৳20

Special instructions

**Quantity**

## **1**

**Item subtotal**

# **৳250**

Illustrative prices before taxes, charges or discounts.

The same product definition should be reusable across all six ordering workflows, while allowing approved channel-specific variations.

# **11. Kitchen Management System**

The kitchen should not need to know whether an order was placed through QR ordering, a kiosk or a cashier to process it correctly.

However, the source and fulfillment information should remain available when operationally relevant.

### **Conceptual Kitchen Display System**

Example of a unified kitchen queue

## **#1041**

02 min

New order

QR · Table 05

2 × Chicken Burger

1 × French Fries

## **#1042**

06 min

Preparing

Kiosk · Takeaway

1 × Beef Burger

2 × French Fries

## **#1043**

09 min

Preparing

Online · Delivery

2 × Chicken Pizza

1 × Garlic Bread

## **#1044**

12 min

Ready

Waiter · Table 08

2 × Fried Rice

1 × Chicken Curry

Illustrative tickets from different ordering channels.

| Requirement           | Description                                 |
| --------------------- | ------------------------------------------- |
| Kitchen routing       | Route individual items to relevant stations |
| Priority management   | Urgent, scheduled and normal orders         |
| Preparation timing    | Track elapsed preparation time              |
| Item-level status     | Mark items independently                    |
| Course control        | Prepare starters before main courses        |
| Order modifications   | Notify kitchen about approved changes       |
| Cancellation          | Clearly communicate cancelled items         |
| Recalled tickets      | Recover incorrectly completed tickets       |
| Expo screen           | Coordinate multiple kitchen stations        |
| Printer support       | Print station-specific KOTs                 |
| Duplicate prevention  | Avoid duplicate food preparation tickets    |
| Performance reporting | Preparation time and delayed orders         |

An order may contain products from three kitchen stations. The whole order should not be marked ready simply because one station has finished.

# **12. Billing and payment management**

This area requires particularly careful business rules because mistakes affect financial records.

We need to support:

| Area                 | Possible requirements                              |
| -------------------- | -------------------------------------------------- |
| Payment methods      | Cash, card, mobile wallet, bank payment, gift card |
| Payment combinations | Cash plus card, wallet plus cash                   |
| Payment timing       | Prepayment, postpayment, deposits                  |
| Partial payments     | Pay part of an outstanding bill                    |
| Split billing        | Equal split, item split, seat split, custom amount |
| Combined billing     | Combine eligible orders into one bill              |
| Tax                  | Inclusive and exclusive taxes                      |
| Discounts            | Percentage, fixed, item, order, coupon             |
| Charges              | Service, packaging and delivery                    |
| Rounding             | Currency-specific calculation rules                |
| Tips                 | Optional gratuity                                  |
| Refunds              | Full, partial and item-based                       |
| Voids                | Authorized reversal of transactions                |
| Invoices             | Unique numbers and historical records              |
| Reconciliation       | Payment gateway, cash drawer and recorded sales    |
| Register closing     | Expected cash versus actual cash                   |

## **Illustrative bill calculation**

### **Configurable billing example**

Item subtotal (BDT)

Discount

10%

Service charge

5%

Illustrative tax rate

5%

Subtotal

৳1,000.00

Discount

−৳100.00

Service charge

৳45.00

Tax

৳47.25

### **Grand total**

# **৳992.25**

This example assumes discount first, service charge second and tax last. Actual calculation order, taxable amounts, rates and rounding must follow validated jurisdiction-specific rules.

Historical orders must preserve their original product names, prices, modifiers, discounts and applicable tax calculations. Changing today's menu price must not change yesterday's invoice.

# **13. Inventory, ingredients and recipe management**

A restaurant sells prepared food but often purchases and stores raw ingredients.

Therefore, product availability and stock consumption may need to operate at ingredient level.

[a chicken burger in a white background](https://images.openai.com/static-rsc-4/ffGxGeYVQqYqJv59AOvs-rBA6Yp4CT9PvJVrFKda-JCnIlSoj9faciSq94JOrVJGxNbz9Ulpfz5Rb8xpcQtsCC-4KziYY4_OQRXhFoFK_Mba8vLkJmufgodpkdUPMJaPAKwWxn-k3mO0-nT2E0pXtPt-0bJuNyR6kGuYCZLRgi8p1jAk09xzabSEO3PHNZ7z?purpose=inline)

**1 × Chicken Burger**

Example recipe breakdown

[Burger bun with sesame seeds isolated on white background with clipping path](https://images.openai.com/static-rsc-4/Jg26QnDDxwpKdEqxq7b-4WYGjdN4Aa2w7b2A1lfiBufjLDMzQ_aGZIO0f8nyD9Pdms9qMh0kNC_t20u5UI0xinBimZigmucn6TAlcaXVQM8XS6vfw-3OyeotVIL0xBUHSPrGoARUx5Ot1DTgSElzbfTxEg2AQ1vUOLdLrvAEIS164VbhOwm0Oigalz4uJvAm?purpose=inline)

1 bun

[chicken breast isolated on white background](https://images.openai.com/static-rsc-4/saz4BgErox-lV_MHMoV1hpZ7wx9A1On2YlPkuQQ54cQhmjqC5pKz8Hk9lYgkG4VDDtmfOzxUJoYg4Rn5iavxx3rr8vbPwH6NbLL5AiewiVPyGGu56T3G2TJe4u3_HQGGdiYdRh7q7jtVEqYsKaedxr5Uyyir4ePuAUB6AISeOCJ_c3xjiAQ8K3Px1U-5r_u7?purpose=inline)

150 g chicken

[Lettuce leaves isolated on a white background.](https://images.openai.com/static-rsc-4/c-UNVou-V1Jeyb__dCHL97HVPY1wgGMnF18ExJrRX4qUDltvbfPT2jW24DOVC-WjOVe6F21489lIgx7s3OTBRX-Mudy6dil2DIC_eQn7YABz7CIrCoU3zrp0bzcFHw9kkPlxmtqPW8RGgJLPT5JbPU2_-tvdWTsJ2IlKs_lADISMJRbmgJcljyFoHlYttUtw?purpose=inline)

20 g lettuce

[Bowl with mayonnaise](https://images.openai.com/static-rsc-4/xD1b6g_VA3uUfdz5QZdKalExYou-66KR8-wmzIqs_llqSoSn9UkNpcXrzEe2h_Wvd-tuxA57nHxALVOA2ixQMEbjkADDqP0e-gHUe6M37aVHcy-I2QKER56SjmAFvaKDMdaLfjKF7flyTvSMEvxT1oOvPgWLXuDcR7K_lXKCHmXI6BlhRtOwpQPnQ8ntsGu7?purpose=inline)

15 g sauce

**Inventory consumption**

Apply the approved stock movement rule when the relevant operational event occurs.

We need to establish when ingredients are reserved and deducted: upon order acceptance, preparation start, fulfillment, or another configured event.

Cancellation before preparation may release reserved ingredients. Cancellation after cooking may instead require a waste record. Simply reversing all stock deductions whenever an order is cancelled would produce inaccurate inventory.

We should support both finished-product stock and recipe-based ingredient stock.

# **14. Table, floor and dining session management**

Full-service restaurants will require a visual floor management interface.

### **Restaurant floor — example**

Ground floor

Available

Occupied

Reserved

Bill requested

Cleaning

The dining session should be treated as a distinct business entity representing a customer group's visit.

It can connect reservations, tables, guest counts, assigned waiters, multiple orders, service requests, bills and payments.

We must consider table transfers, table combinations, separate groups sharing a large table, guests joining an existing group, reservations overlapping with current occupancy, cleaning requirements and unavailable tables.

# **15. Hardware and external integrations**

We should identify hardware requirements early because restaurant software interacts with physical devices more extensively than many ordinary web applications.

[ElitePOS Zambia | Complete POS Solutions for Your Business](https://images.openai.com/static-rsc-4/zg96hrInnKRzoy41nydfpw-dmpct6nrzEHi2UOdGmg1RkDpXD5T66iVNLy8YyF8pMu2yh8dVabfLYCi14a7LmOFMJS924n3P6fL7KHqy52-4NBmNpVvBb_iS8n8rkmg6NMBBrnjAHhcFy5nIKXrPIw63SOyR78RysJa19D-93qs?purpose=inline)

**POS hardware**

Touchscreen terminal, computer, receipt printer, cash drawer, barcode scanner and customer-facing display.

[Touch Screen Ordering System Restaurant - Efficient & Reliable](https://images.openai.com/static-rsc-4/-H7a_ay0kfDos7LFdkd3K_8WBE9q0hEN20pXTUZk6a3Nj5kEcP7DJx7R75_HPL2WWey1fWGg0qzhcgHSwH-F0zA-oIaRV4es8Weyiqb1_W07GjakPlMjMNmWIRvchZleAyCjY1dztD7MgkKZ6BUvnaa1XQdBdzNN1rCWw3vtOZ4?purpose=inline)

**Kiosk hardware**

Touchscreen enclosure, payment terminal, receipt printer and optional QR or barcode scanner.

[RoxPos | Mutfak ve Çoklu Yazıcı Yönetimi](https://images.openai.com/static-rsc-4/sZ0RacFqSr63NtrlRYcMgAdU3YL_pKYJepkCCYRUttEPXX8j8aTMdOI7W8uzlalAX3s4IizFHqE30YmNWq_DN6l4_kxgC4pvgRN74GBYWdEh_tn1kYHvN1uoFEc_PzPiaxk09zyqsfLEeSLSAopuFQJFkBk7Iqffzykx5kHLUuI?purpose=inline)

**Kitchen hardware**

Kitchen displays, bump bars, kitchen printers and audible notification devices.

[Smoothr Self Ordering Terminal DE](https://images.openai.com/static-rsc-4/JkDL3nRIfdQ6LCBRbM5j9NmZzwf-kOTWH46Ya2QoTiHxPquN18aIQjmMIMEg_uo2oFN9gZRSZmYkvD5W06KUDhFhIAOyOhH-F51DN6CC-i873unHKjDg3-OSYWbCWufESVayUFuCKHC-cR27ji5_3WVuGJ1KxDTNmIBsuhnS-us?purpose=inline)

**Customer displays**

Order status screens, queue displays, menu boards and payment-facing displays.

[非食品製造工場](https://images.openai.com/static-rsc-4/7IxxqYLcXd4ERGrFLpifDyTnothLUfkAJAHtkUfbcvF4N4-LaXr88KMTQlzUin5ZzqA6tuoxkuIAGeB7EmjkmXDxFLhzDW2T-pXo8TiPctTcUOpLdfufE-OHoXflHwt_1gijJv8JkggKp09GxGDwhONDTTNsGyDXwZbC3JkhY4U?purpose=inline)

**Inventory hardware**

Weighing scales, barcode scanners and label printers where required.

Other integration categories include payment gateways, mobile financial services, delivery platforms, accounting systems, hotel property management systems, messaging providers, mapping services, electronic invoicing services and enterprise resource planning systems.

We should not assume that all printers, payment terminals or third-party platforms offer compatible interfaces. Device models and integration availability require separate technical verification.

# **16. Reporting and analytics**

Each client should have access to operational and financial information according to their permissions.

| Report category     | Reports and metrics                           |
| ------------------- | --------------------------------------------- |
| Sales               | Daily, weekly, monthly, hourly sales          |
| Ordering channels   | QR vs kiosk vs POS vs online                  |
| Fulfillment         | Dine-in, takeaway, delivery                   |
| Product performance | Best-selling and low-selling products         |
| Menu performance    | Category, modifier and combo sales            |
| Financial           | Revenue, discounts, taxes, refunds, charges   |
| Payment             | Cash, card, wallet and gateway reconciliation |
| Cashier             | Shift sales, cash differences, voids          |
| Kitchen             | Preparation time, delays, station performance |
| Tables              | Turnover, occupancy, average dining duration  |
| Customers           | New, repeat, average customer spend           |
| Inventory           | Stock levels, shortages, movement and wastage |
| Food cost           | Recipe cost and gross margin estimates        |
| Employees           | Orders handled and service performance        |
| Branches            | Branch comparison and consolidated reporting  |
| Marketing           | Coupon usage and campaign performance         |
| Delivery            | Delivery time, fees and fulfilment exceptions |

### **Example owner dashboard**

Demo data

Today's sales

# **৳85,500**

Total orders

# **180**

Average order value

# **৳475**

Average preparation

# **14 min**

**Orders by channel**

015304560QRKioskPOSWaiterOnline

Illustrative figures showing centralized reporting across ordering channels.

We will need precise definitions for each metric. For example, gross sales, net sales, collected payments and recognized revenue are not necessarily the same amount.

# **17. Non-functional requirements**

Functional requirements describe what the system does. Non-functional requirements describe how reliably, securely and efficiently it must operate.

| Requirement area    | What we need to establish                            |
| ------------------- | ---------------------------------------------------- |
| Performance         | Fast menu loading, order submission and checkout     |
| Real-time operation | Timely kitchen, order and table updates              |
| Scalability         | Multiple tenants, branches and concurrent users      |
| Availability        | Support business-critical operating hours            |
| Reliability         | Prevent lost orders and incorrect transactions       |
| Offline capability  | Continue agreed essential workflows during outages   |
| Data consistency    | Synchronize orders, payments and inventory safely    |
| Security            | Strong authentication and authorization              |
| Tenant isolation    | Prevent cross-client data exposure                   |
| Privacy             | Protect customer and employee information            |
| Auditability        | Trace important financial and administrative actions |
| Accessibility       | Support different customer and staff needs           |
| Localization        | Multiple languages, currencies and regional formats  |
| Compatibility       | Supported browsers, operating systems and devices    |
| Maintainability     | Modular, testable and documented system              |
| Observability       | Logs, metrics, alerts and diagnostics                |
| Disaster recovery   | Tested backup and restoration procedures             |
| Data portability    | Client data import and export                        |
| Upgradeability      | Safe updates without unnecessary interruption        |

Performance targets, expected workload, recovery time objectives and acceptable data-loss limits will need to be defined and approved before architecture selection.

## **17.1 Offline-first considerations**

Internet interruption is a particularly important restaurant operational risk.

| Function              | Potential offline behavior                     |
| --------------------- | ---------------------------------------------- |
| Cashier ordering      | Create supported orders locally                |
| Cash payments         | Record locally for reconciliation              |
| Menu browsing         | Use last synchronized menu                     |
| Receipt printing      | Continue with supported local devices          |
| Kitchen communication | Continue if suitable local connectivity exists |
| Card payments         | Depends on provider and terminal capabilities  |
| Online ordering       | Requires an available remote ordering service  |
| Inventory             | Record local movements and reconcile later     |
| Reports               | Show last synchronized data                    |
| Synchronization       | Upload queued operations after reconnection    |

Offline capability is not simply caching pages. It requires carefully designed local storage, transaction handling, conflict resolution, synchronization, security and duplicate prevention.

# **18. Critical edge cases and worst-case scenarios**

We should discover these before designing or implementing features, as required by your engineering guidelines.

| Scenario                                        | Required behavior to define                                    |
| ----------------------------------------------- | -------------------------------------------------------------- |
| Customer submits an order twice                 | Prevent duplicate order creation                               |
| Payment succeeds but connection drops           | Verify payment before requesting another                       |
| Payment succeeds but order creation fails       | Recover order or initiate appropriate compensation             |
| Payment callback arrives multiple times         | Process financial event only once                              |
| Printer fails after payment                     | Preserve sale and allow controlled reprinting                  |
| Kitchen ticket is sent twice                    | Prevent duplicate preparation                                  |
| Internet fails during checkout                  | Preserve recoverable transaction state                         |
| Power fails during POS operation                | Recover saved orders and payment state                         |
| Two users edit the same order                   | Detect and handle conflicting changes                          |
| Two customers order the last available item     | Apply approved availability and reservation rules              |
| Item becomes unavailable while in cart          | Revalidate before confirmation                                 |
| Price changes during checkout                   | Apply documented price-change policy                           |
| Customer cancels after preparation              | Apply cancellation, refund and waste policies                  |
| Customer scans an old table QR code remotely    | Validate ordering session and authorization                    |
| Waiter transfers an occupied table              | Maintain correct dining-session relationships                  |
| Cashier gives incorrect discount                | Authorized correction and audit history                        |
| Customer pays only part of a bill               | Preserve accurate outstanding balance                          |
| Shift closes with unpaid orders                 | Transfer responsibility or prevent closing according to policy |
| Restaurant closes with active orders            | Complete, cancel or reschedule responsibly                     |
| Kiosk customer abandons order                   | Expire or reset abandoned session safely                       |
| Staff member loses a device                     | Revoke device and session access                               |
| Client subscription expires                     | Apply approved restrictions without corrupting data            |
| Module is disabled with active transactions     | Safely finish or migrate affected workflows                    |
| Branch goes offline for several hours           | Reconcile queued transactions without duplication              |
| Client attempts to access another client's data | Reject and log unauthorized access                             |
| System update fails                             | Restore a safe compatible operating state                      |

Every applicable scenario should eventually become an acceptance criterion or formal test case with traceable requirement identifiers.

# **19. Security and business protection**

This system will process sensitive customer information and business-critical financial transactions.

Security requirements must include tenant data isolation, server-side permission enforcement, secure authentication, device registration, session expiration, privileged-user protection, encrypted communication, secure credential management, audit trails, payment verification, request validation, backup protection and controlled support access.

Special approval permissions should exist for activities such as:

| Sensitive operation            | Potential authorization                             |
| ------------------------------ | --------------------------------------------------- |
| Large discount                 | Manager                                             |
| Cancel prepared food           | Supervisor                                          |
| Refund completed payment       | Authorized cashier or manager                       |
| Open cash drawer without sale  | Authorized staff                                    |
| Adjust inventory               | Inventory manager                                   |
| Change product prices          | Restaurant administrator                            |
| Modify user permissions        | Organization administrator                          |
| Export sensitive customer data | Authorized administrator                            |
| Access client data for support | Explicitly authorized and audited support personnel |

Financial records should not be silently deleted or overwritten. Corrections should retain a traceable history.

# **20. Potential commercial product packages**

Because we are building a configurable product, we can eventually offer different subscription packages using the same underlying platform.

| Feature               | Starter  | Professional | Enterprise |
| --------------------- | -------- | ------------ | ---------- |
| Cashier POS           | ✓        | ✓            | ✓          |
| Menu management       | ✓        | ✓            | ✓          |
| Takeaway              | ✓        | ✓            | ✓          |
| Basic reports         | ✓        | ✓            | ✓          |
| QR ordering           | Optional | ✓            | ✓          |
| Waiter ordering       | Optional | ✓            | ✓          |
| Kitchen display       | Optional | ✓            | ✓          |
| Self-service kiosk    | Optional | Optional     | ✓          |
| Online ordering       | Optional | ✓            | ✓          |
| Advanced inventory    | —        | ✓            | ✓          |
| Customer loyalty      | —        | ✓            | ✓          |
| Delivery management   | —        | Optional     | ✓          |
| Multi-branch          | —        | Optional     | ✓          |
| Advanced integrations | —        | Optional     | ✓          |
| White-label branding  | —        | Optional     | ✓          |

This is an example commercial structure, not finalized subscription pricing or entitlement policy.

We could also support monthly subscriptions, annual subscriptions, per-branch licensing, per-terminal licensing, optional module add-ons, onboarding fees, hardware installation services and enterprise support agreements.

The actual pricing model should be decided separately from the core engineering design.

# **21. Recommended project discovery and development roadmap**

We should not attempt to develop all modules simultaneously.

Following your supplied engineering process, I propose the following project sequence.

Phase 1 — Product discovery

Current phase

Business models, stakeholders, feature inventory, business objectives, domain analysis.

2

**Detailed requirement engineering**

Module specifications, business rules, user stories, workflows, acceptance criteria.

3

**System architecture and technology evaluation**

Architecture alternatives, deployment model, security and integration design.

4

**Database and API design**

Entity relationships, data dictionary, transactions and API contracts.

5

**UI/UX design**

Screen inventory, user flows, design system and interactive prototypes.

6

**Core platform foundation**

Tenants, branches, authentication, permissions, configurations and auditing.

7

**Core restaurant operations**

Menu, pricing, orders, billing, payment, table and kitchen management.

8

**Ordering interfaces**

Cashier, QR, waiter, kiosk, online and takeaway workflows.

9

**Extended business modules**

Inventory, procurement, delivery, loyalty, marketing and advanced reports.

10

**Integration, verification and deployment**

Hardware testing, security, performance, recovery testing and pilot rollout.

11

**Production and continuous improvement**

Client onboarding, monitoring, support, upgrades and validated expansion.

## **21.1 Proposed minimum viable product**

My recommendation is to establish the shared foundation and deliver an end-to-end restaurant workflow before introducing more advanced business modules.

| Priority                     | Scope                                                             |
| ---------------------------- | ----------------------------------------------------------------- |
| P0 — Platform foundation     | Multi-tenancy, branches, users, permissions, configuration        |
| P0 — Shared business engine  | Menu, modifiers, pricing, orders, payments, billing               |
| P0 — Restaurant operations   | Tables, dining sessions, kitchen, shifts                          |
| P1 — Ordering interfaces     | POS, QR, waiter, takeaway, kiosk, online                          |
| P1 — Operational necessities | Receipts, notifications, audit, essential offline recovery        |
| P2 — Business expansion      | Inventory, procurement, loyalty, advanced reporting               |
| P3 — Specialized expansion   | Franchises, hotel integrations, advanced marketing and automation |

All six ordering workflows remain part of the overall product vision. This prioritization only proposes a manageable implementation sequence. Final MVP scope must depend on the first target clients and their operational needs.

# **22. Project documentation structure**

We should maintain version-controlled project documentation from the beginning, rather than attempting to document the system after development.

A possible documentation structure is:

```
docs/
├── 01-project-overview/
├── 02-business-domain/
├── 03-product-requirements/
├── 04-functional-requirements/
├── 05-non-functional-requirements/
├── 06-business-rules/
├── 07-user-roles-permissions/
├── 08-use-cases-user-stories/
├── 09-system-workflows/
├── 10-module-specifications/
├── 11-system-architecture/
├── 12-database-design/
├── 13-api-specifications/
├── 14-ui-ux-design/
├── 15-security-privacy/
├── 16-hardware-integrations/
├── 17-testing-quality-assurance/
├── 18-edge-cases-failure-scenarios/
├── 19-infrastructure-devops/
├── 20-architecture-decision-records/
├── 21-risk-register/
├── 22-project-roadmap-backlog/
├── 23-requirements-traceability/
├── 24-client-configuration/
├── 25-user-manuals/
├── 26-maintenance-support/
└── 27-open-questions-decisions/
```

This is a proposed structure, not a directory that has already been created.

Every requirement should have a unique identifier. For example:

| Requirement ID | Requirement                                                            |
| -------------- | ---------------------------------------------------------------------- |
| FR-QR-001      | Customer can open the menu by scanning a valid table QR code           |
| FR-POS-001     | Cashier can create a takeaway order                                    |
| FR-ORD-001     | Supported channels use the common order management engine              |
| FR-KDS-001     | Kitchen receives accepted preparation tickets                          |
| FR-PAY-001     | System supports authorized partial payments                            |
| FR-TNT-001     | Authorized administrator can configure client modules                  |
| NFR-SEC-001    | Tenant data is isolated from other tenants                             |
| NFR-REL-001    | Duplicate submissions must not create duplicate financial transactions |

Later, each identifier will be connected to its business rules, dependencies, design decisions, implementation tasks and test cases.

# **23. Important decisions we still need to make**

We have established a broad product vision, but we should not silently finalize assumptions.

| Decision             | Options to evaluate                                 | Status                 |
| -------------------- | --------------------------------------------------- | ---------------------- |
| Target market        | Bangladesh first or international                   | Open                   |
| Hosting model        | Cloud, on-premises, hybrid                          | Open                   |
| Business model       | SaaS subscription, licensing, hybrid                | Open                   |
| Tenant structure     | Single restaurant, multi-brand, franchise           | Proposed broad support |
| Internet dependency  | Online-only, offline-capable, local server          | Open                   |
| Customer access      | Web, PWA, native application                        | Open                   |
| POS platforms        | Browser, desktop, Android, multiple                 | Open                   |
| Kiosk platforms      | Android, Windows, browser                           | Open                   |
| Payment integrations | Regional and international providers                | Open                   |
| Hardware             | Supported printer, scanner, payment terminal models | Open                   |
| Tax and compliance   | Applicable country-specific requirements            | Open                   |
| Inventory depth      | Basic stock or full recipe-based inventory          | Open                   |
| Accounting depth     | Integration or built-in accounting                  | Open                   |
| Delivery             | Restaurant-managed or third-party delivery          | Open                   |
| Languages            | English, Bangla, additional languages               | Open                   |
| Customization        | Configuration, branding, approved extensions        | Proposed               |
| Technology stack     | Evaluate after requirements                         | Not selected           |

These decisions could significantly affect the architecture, development effort, hardware compatibility and operating cost.

# **24. How we should proceed from here**

We should break Phase 1 into smaller discussions and analyze each domain deeply.

| Step | Discussion topic                                                |
| ---- | --------------------------------------------------------------- |
| 1.1  | Complete product vision and feature inventory — this discussion |
| 1.2  | Restaurant business models and operational workflows            |
| 1.3  | Multi-tenant, multi-brand and multi-branch management           |
| 1.4  | Client onboarding, licensing and configuration                  |
| 1.5  | Users, roles, permissions and approval hierarchy                |
| 1.6  | Menu, product, recipe, modifier and pricing concepts            |
| 1.7  | Central order engine and complete order lifecycle               |
| 1.8  | All six ordering interfaces and their interactions              |
| 1.9  | Tables, dining sessions, reservations and customer service      |
| 1.10 | Kitchen, preparation and fulfillment                            |
| 1.11 | Billing, payments, refunds and cash management                  |
| 1.12 | Inventory, procurement and food costing                         |
| 1.13 | Customer management, loyalty and promotions                     |
| 1.14 | Reports, employees and administration                           |
| 1.15 | Hardware, integrations and offline operations                   |
| 1.16 | Security, non-functional requirements and failure scenarios     |
| 1.17 | Scope consolidation, prioritization and requirements approval   |

## **Current discovery status**

Initial product vision

Identified

Six ordering workflows

Identified

85 candidate module areas

Identified

Multi-tenant product concept

Proposed

Complete business rules

Pending

Detailed module requirements

Pending

Requirements validation

Pending

Architecture and database design

Not started

Technology selection

Not started

Implementation

Not started

This is an initial discovery baseline, not an exhaustive or approved SRS. I have provisionally proposed multi-tenancy, configuration-driven customization, shared business engines and several optional operational modules. Client requirements, country-specific compliance, hardware compatibility, market research and individual business rules have not yet been validated. No implementation or technology selection has been performed.

## **The fundamental direction for our product**

We should build the system around these principles:

- One maintainable core product.
- Multiple independent customer and staff interfaces.
- One unified order management engine.
- Centralized menu, pricing and financial business rules.
- Configurable client-specific functionality.
- Multi-tenant and multi-branch support.
- Modular architecture with clearly defined business responsibilities.
- Real-time collaboration between ordering channels.
- Reliable financial transactions and operational recovery.
- No client-specific code duplication unless a genuinely justified extension is required.