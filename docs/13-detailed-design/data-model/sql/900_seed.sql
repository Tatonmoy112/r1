-- =============================================================================
-- 900_seed.sql — platform-global reference data (loads after every schema file)
-- Phase 2 / D-02 · Doc: ../seed.md
-- Seeds: plt.feature (entitlement keys), iam.permission (R1 catalog = permissions-matrix §2),
--        iam.role_template + iam.role_template_permission (R1 templates = permissions-matrix §3),
--        cfg.setting_definition (FR-CFG-008 and every other key named in the baseline),
--        cfg.business_template CASUAL_DINING v1 (pilot), ntf.notification_type (R1 staff notifications).
-- IDs are deterministic name-based UUIDs (version 8, from md5 of "r1-seed:<kind>:<code>"), so every
-- environment has the same IDs. Re-runnable: every insert is ON CONFLICT DO NOTHING.
-- Tenants, plans and prices are NOT seeded here (plans wait for Q-168; tenants are created by onboarding).
-- =============================================================================

create or replace function pg_temp.seed_uuid(p_name text) returns uuid
  language sql immutable
as $$ select (overlay(overlay(md5('r1-seed:' || p_name) placing '8' from 13 for 1) placing '8' from 17 for 1))::uuid $$;

-- ---------------------------------------------------------------------------
-- 1. Entitlement keys (plt.feature)
-- ---------------------------------------------------------------------------
insert into plt.feature (id, code, kind, name, description, available_when_expired)
select pg_temp.seed_uuid('feature:' || f.code), f.code, f.kind,
       jsonb_build_object('en', f.en, 'bn', f.bn), f.descr, f.ro
from (values
  -- channels (FR-CFG-004, canonical channel enumeration)
  ('channel.qr',        'CHANNEL', 'QR table ordering',   'কিউআর টেবিল অর্ডার',  'QR menu / ordering at the table (FR-QR)', false),
  ('channel.pos',       'CHANNEL', 'Cashier POS',         'ক্যাশিয়ার পিওএস',     'Staff POS ordering and payment (FR-POS)', false),
  ('channel.waiter',    'CHANNEL', 'Waiter app',          'ওয়েটার অ্যাপ',        'Waiter handheld ordering (FR-WTR)', false),
  ('channel.phone',     'CHANNEL', 'Phone orders',        'ফোন অর্ডার',          'Orders taken by phone at the POS (FR-ORD)', false),
  ('channel.kiosk',     'CHANNEL', 'Self-service kiosk',  'সেলফ-সার্ভিস কিয়স্ক', 'Kiosk ordering (FR-KSK, R2)', false),
  ('channel.online',    'CHANNEL', 'Online storefront',   'অনলাইন স্টোরফ্রন্ট',   'Web ordering for pickup/delivery (FR-ONL, R2)', false),
  ('channel.aggregator','CHANNEL', 'Aggregator orders',   'অ্যাগ্রিগেটর অর্ডার',  'Delivery-aggregator ingestion (FR-INT-009, R3)', false),
  -- modules (FR-CFG-005)
  ('dining',            'MODULE',  'Dine-in & tables',    'ডাইন-ইন ও টেবিল',     'Floors, tables and dining sessions (FR-DIN)', false),
  ('takeaway',          'MODULE',  'Takeaway & pickup',   'টেকঅ্যাওয়ে ও পিকআপ',  'Takeaway tokens and pickup (FR-TKW)', false),
  ('kds',               'MODULE',  'Kitchen display',     'কিচেন ডিসপ্লে',        'Kitchen display system (FR-KIT)', false),
  ('offline',           'MODULE',  'Offline operation',   'অফলাইন পরিচালনা',      'Edge agent LAN mode and offline guardrails (FR-SYN)', false),
  ('customers',         'MODULE',  'Customer profiles',   'গ্রাহক প্রোফাইল',      'Customer profiles and consent (FR-CUS)', false),
  ('reports',           'MODULE',  'Reports',             'রিপোর্ট',             'Sales, VAT and operational reports (FR-RPT)', true),
  ('data_export',       'MODULE',  'Data export',         'ডেটা এক্সপোর্ট',       'Report and audit exports (FR-RPT-013, FR-AUD-002)', true),
  ('qr_pay',            'MODULE',  'QR pay',              'কিউআর পেমেন্ট',        'Guest payment from the QR page (FR-QR, R2)', false),
  ('online_payments',   'MODULE',  'Online payments',     'অনলাইন পেমেন্ট',       'Payment gateways (FR-PAY-006, R2)', false),
  ('delivery',          'MODULE',  'Delivery',            'ডেলিভারি',            'Own-fleet delivery (FR-DLV, R2)', false),
  ('reservations',      'MODULE',  'Reservations',        'রিজার্ভেশন',           'Reservations and waitlist (FR-DIN, R3)', false),
  ('inventory',         'MODULE',  'Inventory',           'ইনভেন্টরি',            'Stock, recipes and procurement (FR-INV, R3)', false),
  ('loyalty',           'MODULE',  'Loyalty',             'লয়্যালটি',             'Points and rewards (FR-CUS, R3)', false),
  -- limits (FR-PLT-003, FR-PLT-006)
  ('limit.branches',              'LIMIT', 'Branches',              'শাখা',                 'Maximum active branches', false),
  ('limit.users',                 'LIMIT', 'Staff users',           'স্টাফ ব্যবহারকারী',     'Maximum active staff users', false),
  ('limit.devices.pos',           'LIMIT', 'POS devices',           'পিওএস ডিভাইস',         'Maximum active POS devices', false),
  ('limit.devices.waiter',        'LIMIT', 'Waiter devices',        'ওয়েটার ডিভাইস',        'Maximum active waiter devices', false),
  ('limit.devices.kds',           'LIMIT', 'KDS screens',           'কেডিএস স্ক্রিন',        'Maximum active KDS devices', false),
  ('limit.devices.expo',          'LIMIT', 'Expo screens',          'এক্সপো স্ক্রিন',        'Maximum active expo devices', false),
  ('limit.devices.order_display', 'LIMIT', 'Order displays',        'অর্ডার ডিসপ্লে',        'Maximum active customer order displays', false),
  ('limit.devices.kiosk',         'LIMIT', 'Kiosks',                'কিয়স্ক',               'Maximum active kiosks', false),
  ('limit.devices.edge_agent',    'LIMIT', 'Edge agents',           'এজ এজেন্ট',            'Maximum active edge agents (one per branch in R1)', false),
  ('limit.orders_monthly',        'LIMIT', 'Orders per month',      'মাসিক অর্ডার',          'Optional monthly order cap (FR-PLT-003)', false)
) as f(code, kind, en, bn, descr, ro)
on conflict (code) do nothing;

-- ---------------------------------------------------------------------------
-- 2. Permission catalog, R1 (permissions-matrix §2.1–2.9 and the R1 rows of §2.10)
-- ---------------------------------------------------------------------------
insert into iam.permission (id, code, context, description, realm, introduced_in)
select pg_temp.seed_uuid('permission:' || p.code), p.code, split_part(p.code, '.', 1),
       jsonb_build_object('en', p.descr),
       case when p.code like 'platform.%' then 'PLATFORM' else 'TENANT' end, 'R1'
from (values
  -- PLT (platform realm, §2.1 + §2.10)
  ('platform.tenant.manage',              'Create, suspend, reactivate tenants'),
  ('platform.plan.manage',                'Manage plans and limits'),
  ('platform.subscription.manage',        'Assign and modify subscriptions and add-ons'),
  ('platform.support.request_access',     'Request a support access grant'),
  ('platform.support.access',             'Use an approved support grant (time-boxed)'),
  ('platform.support.emergency_access',   'Emergency support access with a second platform approver'),
  ('platform.ops.view',                   'Platform operations dashboard'),
  ('tenant.support_access.approve',       'Approve, reject or revoke platform support access'),
  -- ORG
  ('org.brand.manage',                    'Brands'),
  ('org.branch.manage',                   'Branch data, hours, holidays, VAT BIN'),
  ('org.branch.toggle_open',              'Temporarily open/close branch or channel'),
  ('org.floor.manage',                    'Floors, zones, tables'),
  ('org.station.manage',                  'Stations and bindings'),
  ('org.device.pair',                     'Register or pair devices'),
  ('org.device.revoke',                   'Suspend or revoke devices'),
  ('org.device.view',                     'View devices and their status'),
  ('org.printer.manage',                  'Printers and peripherals'),
  ('devices.printer.test',                'Send a test print'),
  -- IAM
  ('iam.user.manage',                     'Create and deactivate staff users, reset PIN'),
  ('iam.user.reset_pin',                  'Reset a staff PIN'),
  ('iam.role.manage',                     'Create and edit roles and permissions'),
  ('iam.role.assign',                     'Assign roles and scopes to users'),
  ('iam.session.revoke',                  'Revoke user or device sessions'),
  ('iam.override.grant',                  'Act as an approver for manager overrides'),
  ('iam.audit.view_security',             'View security events (logins, lockouts)'),
  -- CFG
  ('config.setting.view',                 'Read effective configuration'),
  ('config.settings.edit_tenant',         'Tenant- and brand-level settings'),
  ('config.settings.edit_branch',         'Branch-, channel- and device-level settings'),
  ('config.setting.lock',                 'Lock a setting for lower levels'),
  ('config.module.enable',                'Enable/disable modules and channels per branch (within entitlement)'),
  ('config.template.manage',              'Receipt, KOT and invoice templates'),
  ('config.theme.manage',                 'Theme and branding'),
  ('config.training_mode.manage',         'Switch a branch between TRAINING and LIVE'),
  ('config.branch.go_live',               'Take a branch live after the go-live checklist'),
  -- CAT / PRC
  ('catalog.item.manage',                 'Products, variants, modifiers, categories, menus (draft)'),
  ('catalog.product.manage',              'Products and variants (draft)'),
  ('catalog.menu.manage',                 'Menus and categories (draft)'),
  ('catalog.modifier.manage',             'Modifier groups and modifiers (draft)'),
  ('catalog.publish',                     'Publish a catalog version to branches'),
  ('catalog.availability.toggle_sold_out','Sold-out (86) toggle'),
  ('pricing.price.manage',                'Price lists and base prices'),
  ('pricing.tax.manage',                  'Tax categories and rates'),
  ('pricing.charge.manage',               'Service, packaging and delivery charges'),
  ('pricing.discount.apply',              'Apply a manual discount within the role limit'),
  ('pricing.discount.apply_above_limit',  'Apply a discount above the role limit'),
  ('pricing.discount.request',            'Request a discount for approval'),
  ('pricing.discount_reason.manage',      'Manage discount reason codes'),
  ('pricing.service_charge.waive',        'Waive the service charge on a check'),
  -- ORD / DIN / QR
  ('ordering.order.create',               'Create and submit orders (staff channels)'),
  ('ordering.order.accept',               'Accept or reject submitted (QR/online) orders'),
  ('ordering.order.edit_unsent',          'Edit items not yet fired'),
  ('ordering.order.fire',                 'Send, hold and fire courses'),
  ('ordering.order.void_item',            'Void an item before preparation'),
  ('ordering.order.void_item_prepared',   'Void an item after preparation started'),
  ('ordering.order.cancel',               'Cancel an order'),
  ('ordering.order.transfer',             'Transfer items or orders between sessions'),
  ('ordering.order.merge_split',          'Merge or split orders'),
  ('ordering.order.view',                 'View orders in scope'),
  ('ordering.order.view_timeline',        'View the order timeline'),
  ('ordering.order.view_all_branch',      'View all orders in the branch (not only own)'),
  ('ordering.order.override_schedule',    'Sell an item outside its menu schedule window'),
  ('ordering.item.remake_comp',           'Remake or comp an item at zero price'),
  ('dining.session.open_close',           'Open and close dining sessions'),
  ('dining.session.transfer_combine',     'Transfer or combine tables'),
  ('dining.session.reassign_waiter',      'Reassign waiter or section'),
  ('dining.session.cancel',               'Cancel an empty dining session'),
  ('dining.service_request.handle',       'Acknowledge and resolve service requests'),
  ('dining.table.set_state',              'Set table cleaning / out of service'),
  ('qr.code.manage',                      'Generate, regenerate, revoke and print table QR codes'),
  ('qr.mode.configure',                   'Configure the QR channel mode'),
  -- KIT / TKW
  ('kitchen.ticket.view',                 'View KDS tickets'),
  ('kitchen.ticket.bump',                 'Bump items or tickets'),
  ('kitchen.ticket.recall',               'Recall tickets'),
  ('kitchen.ticket.reprint',              'Reprint KOT'),
  ('kitchen.item.mark_served',            'Mark served'),
  ('kitchen.station.configure',           'Station routing setup'),
  ('fulfillment.pickup.collect',          'Mark takeaway collected'),
  ('fulfillment.pickup.early_handover',   'Hand over before READY'),
  ('fulfillment.pickup.override_payment_timing', 'Release a prepaid order before payment'),
  -- BIL / PAY / CSH
  ('billing.check.create',                'Generate checks'),
  ('billing.check.view',                  'View checks and balances'),
  ('billing.check.split',                 'Split checks'),
  ('billing.check.merge',                 'Merge checks'),
  ('billing.check.merge_cross_session',   'Merge checks across sessions'),
  ('billing.check.void',                  'Void a check (no payments)'),
  ('billing.check.edit',                  'Reallocate lines, add charges'),
  ('billing.prebill.print',               'Print pre-bill'),
  ('billing.receipt.reprint',             'Reprint receipt or invoice'),
  ('billing.invoice.view',                'View invoices and credit notes'),
  ('billing.invoice.edit_buyer',          'Add buyer name/BIN before issue'),
  ('billing.credit_note.issue',           'Issue a credit note (refund flow only)'),
  ('payments.payment.capture',            'Capture payments'),
  ('payments.payment.void',               'Void a payment (own open shift, before invoice)'),
  ('payments.payment.verify',             'Verify offline card/MFS payments'),
  ('payments.refund.request',             'Request a refund'),
  ('payments.refund.approve',             'Approve a refund (within limit)'),
  ('payments.mfs.verify',                 'Mark MFS payments verified'),
  ('payments.method.configure',           'Configure payment methods'),
  ('cash.shift.open',                     'Open own shift'),
  ('cash.shift.close',                    'Close own shift'),
  ('cash.shift.approve_variance',         'Approve shift variance'),
  ('cash.movement.paid_in',               'Paid-in'),
  ('cash.movement.paid_out',              'Paid-out'),
  ('cash.drawer.no_sale',                 'Open drawer without a sale'),
  ('cash.report.x',                       'X report'),
  ('cash.report.z',                       'Z report'),
  ('cash.business_day.close',             'Close the business day'),
  ('cash.register.manage',                'Manage registers'),
  -- CUS / RPT / AUD / INT / SYN / apps
  ('customers.profile.view',              'View customer profiles'),
  ('customers.profile.edit',              'Edit customer profiles'),
  ('customers.profile.view_history',      'Customer order history'),
  ('customers.profile.view_pii',          'View full phone/email (otherwise masked)'),
  ('customers.data.export',               'Export personal data'),
  ('customers.data.erase',                'Execute an erasure request'),
  ('reports.sales.view',                  'Sales reports'),
  ('reports.financial.view',              'VAT and reconciliation reports'),
  ('reports.dashboard.view',              'Owner dashboard'),
  ('reports.export',                      'Export reports'),
  ('audit.log.view',                      'View the audit log'),
  ('audit.log.export',                    'Export the audit log'),
  ('audit.reason_code.manage',            'Manage reason-code lists'),
  ('integrations.account.manage',         'Manage gateway, SMS and other credentials'),
  ('integrations.log.view',               'Integration logs'),
  ('sync.status.view',                    'Device and branch sync status'),
  ('sync.conflict.view',                  'Read the offline conflict review queue'),
  ('sync.conflict.resolve',               'Resolve offline conflicts in the review queue'),
  ('sync.offline.extend',                 'Extend the maximum offline duration'),
  ('sync.edge_agent.manage',              'Install, pair and update the edge agent'),
  ('pos.app.access',                      'Access the POS app mode'),
  ('waiter.app.access',                   'Access the waiter app mode')
) as p(code, descr)
on conflict (code) do nothing;

-- ---------------------------------------------------------------------------
-- 3. Role templates, R1 (permissions-matrix §3; owning-FR defaults where finer)
-- ---------------------------------------------------------------------------
insert into iam.role_template (id, code, name, description, is_owner, sort_order)
select pg_temp.seed_uuid('role_template:' || r.code), r.code, jsonb_build_object('en', r.en, 'bn', r.bn), r.descr, r.code = 'OWNER', r.ord
from (values
  ('OWNER',             'Owner',              'মালিক',                10, 'Full tenant access; single owner account'),
  ('ORG_ADMIN',         'Organization admin', 'প্রতিষ্ঠান প্রশাসক',     20, 'Set-up and configuration across branches'),
  ('BRANCH_MANAGER',    'Branch manager',     'শাখা ব্যবস্থাপক',        30, 'Runs a branch; approves overrides, refunds, variances, day close'),
  ('SUPERVISOR',        'Supervisor',         'সুপারভাইজার',           40, 'Floor and cash supervision; overrides within limits'),
  ('CASHIER',           'Cashier',            'ক্যাশিয়ার',             50, 'POS ordering, payments and own shift'),
  ('WAITER',            'Waiter',             'ওয়েটার',               60, 'Table service on the waiter app'),
  ('HOST',              'Host',               'হোস্ট',                70, 'Seats guests, manages tables'),
  ('KITCHEN_MANAGER',   'Kitchen manager',    'রান্নাঘর ব্যবস্থাপক',     80, 'Stations, routing and the kitchen display'),
  ('KITCHEN_STAFF',     'Kitchen staff',      'রান্নাঘর কর্মী',          90, 'Prepares items on the KDS'),
  ('BARTENDER',         'Bartender',          'বারটেন্ডার',            100, 'Prepares drinks on the bar KDS'),
  ('EXPO',              'Expo',               'এক্সপো',               110, 'Expedites and marks orders served/collected'),
  ('PACKER',            'Packer',             'প্যাকার',               120, 'Packs and hands over takeaway orders'),
  ('ACCOUNTANT',        'Accountant',         'হিসাবরক্ষক',            130, 'Financial reports, VAT and payment verification'),
  ('AUDITOR',           'Auditor',            'নিরীক্ষক',              140, 'Read-only review including the audit log'),
  ('MARKETING_MANAGER', 'Marketing manager',  'মার্কেটিং ব্যবস্থাপক',     150, 'Theme and customer insights')
) as r(code, en, bn, ord, descr)
on conflict (code) do nothing;

insert into iam.role_template_permission (role_template_id, permission_code)
select pg_temp.seed_uuid('role_template:' || m.role), unnest(m.perms)
from (values
  ('ORG_ADMIN', array[
    'org.brand.manage','org.branch.manage','org.floor.manage','org.station.manage','org.device.pair','org.device.revoke',
    'org.device.view','org.printer.manage','iam.user.manage','iam.role.manage','iam.role.assign','iam.session.revoke',
    'iam.audit.view_security','config.setting.view','config.settings.edit_tenant','config.settings.edit_branch',
    'config.setting.lock','config.module.enable','config.template.manage','config.theme.manage','catalog.item.manage',
    'catalog.product.manage','catalog.menu.manage','catalog.modifier.manage','catalog.publish','pricing.price.manage',
    'pricing.tax.manage','pricing.charge.manage','pricing.discount_reason.manage','qr.code.manage','qr.mode.configure',
    'kitchen.station.configure','kitchen.ticket.view','ordering.order.view','ordering.order.view_all_branch',
    'billing.check.view','billing.invoice.view','payments.method.configure','cash.register.manage',
    'customers.data.export','customers.data.erase','reports.sales.view','reports.dashboard.view','audit.log.view',
    'audit.reason_code.manage','integrations.account.manage','integrations.log.view','sync.status.view',
    'sync.conflict.view','sync.edge_agent.manage','tenant.support_access.approve']),
  ('BRANCH_MANAGER', array[
    'org.branch.toggle_open','org.floor.manage','org.station.manage','org.device.pair','org.device.revoke','org.device.view',
    'org.printer.manage','devices.printer.test','iam.user.manage','iam.user.reset_pin','iam.session.revoke','iam.override.grant',
    'config.setting.view','config.settings.edit_branch','config.training_mode.manage','config.branch.go_live',
    'catalog.product.manage','catalog.menu.manage','catalog.modifier.manage','catalog.publish',
    'catalog.availability.toggle_sold_out','pricing.charge.manage','pricing.discount.apply','pricing.discount.apply_above_limit',
    'pricing.service_charge.waive','qr.code.manage','kitchen.station.configure','kitchen.ticket.view','kitchen.ticket.bump',
    'kitchen.ticket.recall','kitchen.ticket.reprint','kitchen.item.mark_served','ordering.order.create','ordering.order.accept',
    'ordering.order.edit_unsent','ordering.order.fire','ordering.order.void_item','ordering.order.void_item_prepared',
    'ordering.order.cancel','ordering.order.transfer','ordering.order.merge_split','ordering.order.view',
    'ordering.order.view_timeline','ordering.order.view_all_branch','ordering.order.override_schedule','ordering.item.remake_comp',
    'dining.session.open_close','dining.session.transfer_combine','dining.session.reassign_waiter','dining.session.cancel',
    'dining.service_request.handle','dining.table.set_state','fulfillment.pickup.collect','fulfillment.pickup.early_handover',
    'fulfillment.pickup.override_payment_timing','billing.check.create','billing.check.view','billing.check.split',
    'billing.check.merge','billing.check.merge_cross_session','billing.check.void','billing.check.edit','billing.prebill.print',
    'billing.receipt.reprint','billing.invoice.view','billing.invoice.edit_buyer','billing.credit_note.issue',
    'payments.payment.capture','payments.payment.void','payments.payment.verify','payments.refund.request',
    'payments.refund.approve','payments.mfs.verify','cash.shift.approve_variance','cash.movement.paid_in',
    'cash.movement.paid_out','cash.drawer.no_sale','cash.report.x','cash.report.z','cash.business_day.close',
    'cash.register.manage','customers.profile.view','customers.profile.edit','customers.profile.view_history',
    'customers.profile.view_pii','reports.sales.view','reports.dashboard.view','reports.export','audit.log.view',
    'sync.status.view','sync.conflict.view','sync.conflict.resolve','sync.offline.extend','pos.app.access','waiter.app.access']),
  ('SUPERVISOR', array[
    'org.branch.toggle_open','devices.printer.test','iam.user.reset_pin','iam.override.grant','catalog.availability.toggle_sold_out',
    'pricing.discount.apply','pricing.discount.apply_above_limit','pricing.service_charge.waive','kitchen.ticket.view',
    'kitchen.ticket.reprint','kitchen.item.mark_served','ordering.order.create','ordering.order.accept',
    'ordering.order.edit_unsent','ordering.order.fire','ordering.order.void_item','ordering.order.void_item_prepared',
    'ordering.order.cancel','ordering.order.transfer','ordering.order.merge_split','ordering.order.view',
    'ordering.order.view_timeline','ordering.order.view_all_branch','ordering.order.override_schedule','ordering.item.remake_comp',
    'dining.session.open_close','dining.session.transfer_combine','dining.session.reassign_waiter','dining.session.cancel',
    'dining.service_request.handle','dining.table.set_state','fulfillment.pickup.collect','fulfillment.pickup.early_handover',
    'fulfillment.pickup.override_payment_timing','billing.check.create','billing.check.view','billing.check.split',
    'billing.check.merge','billing.check.merge_cross_session','billing.check.void','billing.check.edit','billing.prebill.print',
    'billing.receipt.reprint','billing.invoice.view','billing.invoice.edit_buyer','payments.payment.capture',
    'payments.payment.void','payments.payment.verify','payments.refund.request','cash.shift.open','cash.shift.close',
    'cash.shift.approve_variance','cash.movement.paid_in','cash.movement.paid_out','cash.drawer.no_sale','cash.report.x',
    'cash.report.z','customers.profile.view','customers.profile.edit','customers.profile.view_history','sync.conflict.view',
    'pos.app.access','waiter.app.access']),
  ('CASHIER', array[
    'ordering.order.create','ordering.order.accept','ordering.order.edit_unsent','ordering.order.fire','ordering.order.void_item',
    'ordering.order.cancel','ordering.order.transfer','ordering.order.merge_split','ordering.order.view',
    'dining.session.open_close','dining.session.transfer_combine','catalog.availability.toggle_sold_out','pricing.discount.apply',
    'kitchen.ticket.view','kitchen.ticket.reprint','fulfillment.pickup.collect','billing.check.create','billing.check.view',
    'billing.check.split','billing.check.merge','billing.check.edit','billing.prebill.print','billing.receipt.reprint',
    'billing.invoice.view','billing.invoice.edit_buyer','payments.payment.capture','payments.payment.void',
    'payments.refund.request','cash.shift.open','cash.shift.close','cash.movement.paid_in','cash.movement.paid_out',
    'cash.report.x','cash.report.z','customers.profile.view','customers.profile.edit','pos.app.access']),
  ('WAITER', array[
    'ordering.order.create','ordering.order.accept','ordering.order.edit_unsent','ordering.order.fire','ordering.order.void_item',
    'ordering.order.transfer','ordering.order.merge_split','ordering.order.view','dining.session.open_close',
    'dining.session.transfer_combine','dining.table.set_state','dining.service_request.handle','pricing.discount.request',
    'kitchen.item.mark_served','billing.check.create','billing.check.view','billing.check.split','billing.prebill.print',
    'customers.profile.view','waiter.app.access']),
  ('HOST', array['dining.session.open_close','dining.session.transfer_combine','dining.table.set_state','waiter.app.access']),
  ('KITCHEN_MANAGER', array['org.station.manage','kitchen.station.configure','kitchen.ticket.view','kitchen.ticket.bump',
    'kitchen.ticket.recall','kitchen.ticket.reprint','catalog.availability.toggle_sold_out']),
  ('KITCHEN_STAFF', array['kitchen.ticket.view','kitchen.ticket.bump','kitchen.ticket.recall','catalog.availability.toggle_sold_out']),
  ('BARTENDER', array['kitchen.ticket.view','kitchen.ticket.bump']),
  ('EXPO', array['kitchen.ticket.view','kitchen.ticket.bump','kitchen.ticket.recall','kitchen.item.mark_served','fulfillment.pickup.collect']),
  ('PACKER', array['kitchen.ticket.view','fulfillment.pickup.collect']),
  ('ACCOUNTANT', array['billing.check.view','billing.invoice.view','payments.mfs.verify','payments.payment.verify','cash.report.x',
    'cash.report.z','pricing.tax.manage','reports.sales.view','reports.financial.view','reports.export','audit.log.view',
    'sync.conflict.view']),
  ('AUDITOR', array['org.device.view','config.setting.view','iam.audit.view_security','ordering.order.view',
    'ordering.order.view_timeline','ordering.order.view_all_branch','billing.check.view','billing.invoice.view','cash.report.x',
    'cash.report.z','reports.sales.view','reports.financial.view','audit.log.view','audit.log.export','integrations.log.view',
    'sync.status.view','sync.conflict.view']),
  ('MARKETING_MANAGER', array['config.theme.manage','customers.profile.view_history','reports.sales.view'])
) as m(role, perms)
on conflict do nothing;

-- OWNER: every TENANT-realm R1 permission except hands-on kitchen bumping and the waiter's discount request.
insert into iam.role_template_permission (role_template_id, permission_code)
select pg_temp.seed_uuid('role_template:OWNER'), p.code
from iam.permission p
where p.realm = 'TENANT' and p.introduced_in = 'R1'
  and p.code not in ('kitchen.ticket.bump','kitchen.ticket.recall','pricing.discount.request')
on conflict do nothing;

-- ---------------------------------------------------------------------------
-- 4. Setting definitions (FR-CFG-008 and every other key named in the baseline)
-- ---------------------------------------------------------------------------
insert into cfg.setting_definition (id, key, owner_context, name, value_type, value_schema, default_value, allowed_levels,
  lockable_levels, requires_feature_code, dependency_rules, sensitivity, is_offline_relevant, applies_to, effective_timing, fr_refs)
select pg_temp.seed_uuid('setting:' || s.key), s.key, s.ctx, jsonb_build_object('en', s.en), s.typ, s.sch::jsonb, s.def::jsonb,
       s.lv, s.lk, s.feat, s.rules, s.sens, s.offl, s.apps, s.timing, s.frs
from (values
  -- ---- channel / module / fulfillment enablement (FR-CFG-004, FR-CFG-005, FR-CFG-014) ----
  ('channel.qr.enabled', 'config', 'QR channel enabled', 'BOOLEAN', '{"type":"boolean"}', 'false',
     '{PLAN,TENANT,BRANCH}'::text[], '{TENANT}'::text[], 'channel.qr', '{QR_REQUIRES_DINING}'::text[], 'NORMAL', true, '{SERVER,QR,POS,WAITER,ADMIN}'::text[], 'IMMEDIATE', '{FR-CFG-004,FR-CFG-014}'::text[]),
  ('channel.qr.mode', 'config', 'QR channel mode', 'ENUM', '{"enum":["MENU_ONLY","ORDER","ORDER_AND_PAY"]}', '"MENU_ONLY"',
     '{TENANT,BRAND,BRANCH}', '{TENANT}', 'channel.qr', '{QR_ORDER_REQUIRES_TABLES,QR_ORDER_REQUIRES_DINE_IN,QR_ORDER_REQUIRES_ACCEPTOR,QR_PAY_REQUIRES_ONLINE_PAYMENT}', 'NORMAL', true, '{SERVER,QR,POS,WAITER,ADMIN}', 'IMMEDIATE', '{FR-CFG-004,FR-CFG-006,FR-QR-001}'),
  ('channel.pos.enabled', 'config', 'POS channel enabled', 'BOOLEAN', '{"type":"boolean"}', 'false',
     '{PLAN,TENANT,BRANCH}', '{TENANT}', 'channel.pos', '{}', 'NORMAL', true, '{SERVER,POS,ADMIN}', 'IMMEDIATE', '{FR-CFG-004,FR-CFG-014}'),
  ('channel.waiter.enabled', 'config', 'Waiter channel enabled', 'BOOLEAN', '{"type":"boolean"}', 'false',
     '{PLAN,TENANT,BRANCH}', '{TENANT}', 'channel.waiter', '{WAITER_REQUIRES_DINING}', 'NORMAL', true, '{SERVER,WAITER,ADMIN}', 'IMMEDIATE', '{FR-CFG-004,FR-CFG-014}'),
  ('channel.phone.enabled', 'config', 'Phone orders enabled', 'BOOLEAN', '{"type":"boolean"}', 'false',
     '{PLAN,TENANT,BRANCH}', '{TENANT}', 'channel.phone', '{}', 'NORMAL', true, '{SERVER,POS,ADMIN}', 'IMMEDIATE', '{FR-CFG-004,FR-CFG-014}'),
  ('channel.kiosk.enabled', 'config', 'Kiosk channel enabled', 'BOOLEAN', '{"type":"boolean"}', 'false',
     '{PLAN,TENANT,BRANCH}', '{TENANT}', 'channel.kiosk', '{KIOSK_REQUIRES_DEVICE,KIOSK_REQUIRES_PAYMENT_METHOD}', 'NORMAL', false, '{SERVER,KIOSK,ADMIN}', 'IMMEDIATE', '{FR-CFG-004,FR-CFG-006,FR-CFG-014}'),
  ('channel.online.enabled', 'config', 'Online storefront enabled', 'BOOLEAN', '{"type":"boolean"}', 'false',
     '{PLAN,TENANT,BRAND,BRANCH}', '{TENANT}', 'channel.online', '{ONLINE_REQUIRES_STOREFRONT,ONLINE_REQUIRES_HOURS,ONLINE_REQUIRES_FULFILLMENT}', 'NORMAL', false, '{SERVER,ONLINE,ADMIN}', 'IMMEDIATE', '{FR-CFG-004,FR-CFG-006,FR-CFG-014}'),
  ('fulfillment.dine_in.enabled', 'config', 'Dine-in enabled', 'BOOLEAN', '{"type":"boolean"}', 'true',
     '{TENANT,BRANCH,CHANNEL}', '{TENANT}', 'dining', '{}', 'NORMAL', true, '{SERVER,POS,WAITER,QR,ADMIN}', 'IMMEDIATE', '{FR-CFG-004,FR-CFG-014}'),
  ('fulfillment.takeaway.enabled', 'config', 'Takeaway enabled', 'BOOLEAN', '{"type":"boolean"}', 'false',
     '{TENANT,BRANCH,CHANNEL}', '{TENANT}', 'takeaway', '{}', 'NORMAL', true, '{SERVER,POS,ADMIN}', 'IMMEDIATE', '{FR-CFG-004,FR-CFG-014,FR-TKW-001}'),
  ('fulfillment.scheduled_pickup.enabled', 'config', 'Scheduled pickup enabled', 'BOOLEAN', '{"type":"boolean"}', 'false',
     '{TENANT,BRANCH,CHANNEL}', '{TENANT}', 'takeaway', '{}', 'NORMAL', false, '{SERVER,ONLINE,ADMIN}', 'IMMEDIATE', '{FR-CFG-004,FR-CFG-014}'),
  ('fulfillment.delivery.enabled', 'config', 'Delivery enabled', 'BOOLEAN', '{"type":"boolean"}', 'false',
     '{TENANT,BRANCH,CHANNEL}', '{TENANT}', 'delivery', '{DELIVERY_REQUIRES_ZONE_AND_FEE}', 'NORMAL', false, '{SERVER,ONLINE,ADMIN}', 'IMMEDIATE', '{FR-CFG-004,FR-CFG-006,FR-CFG-014}'),
  ('module.kds.enabled', 'config', 'Kitchen display enabled', 'BOOLEAN', '{"type":"boolean"}', 'false',
     '{PLAN,TENANT,BRANCH}', '{TENANT}', 'kds', '{KDS_REQUIRES_STATION_OUTPUT}', 'NORMAL', true, '{SERVER,KDS,EXPO,POS,WAITER,EDGE_AGENT,ADMIN}', 'IMMEDIATE', '{FR-CFG-005,FR-CFG-006,FR-CFG-014}'),
  ('module.offline.enabled', 'config', 'Offline operation enabled', 'BOOLEAN', '{"type":"boolean"}', 'false',
     '{PLAN,TENANT,BRANCH}', '{TENANT}', 'offline', '{OFFLINE_REQUIRES_EDGE_AGENT}', 'NORMAL', true, '{SERVER,POS,WAITER,KDS,EDGE_AGENT,ADMIN}', 'IMMEDIATE', '{FR-CFG-005,FR-CFG-006,FR-SYN-007}'),
  ('module.customers.enabled', 'config', 'Customer profiles enabled', 'BOOLEAN', '{"type":"boolean"}', 'false',
     '{PLAN,TENANT,BRANCH}', '{TENANT}', 'customers', '{}', 'NORMAL', false, '{SERVER,POS,ADMIN}', 'IMMEDIATE', '{FR-CFG-005,FR-CUS-001}'),
  ('module.inventory.enabled', 'config', 'Inventory enabled (R3)', 'BOOLEAN', '{"type":"boolean"}', 'false',
     '{PLAN,TENANT,BRANCH}', '{TENANT}', 'inventory', '{}', 'NORMAL', false, '{SERVER,ADMIN}', 'IMMEDIATE', '{FR-CFG-005}'),
  ('module.reservations.enabled', 'config', 'Reservations enabled (R3)', 'BOOLEAN', '{"type":"boolean"}', 'false',
     '{PLAN,TENANT,BRANCH}', '{TENANT}', 'reservations', '{}', 'NORMAL', false, '{SERVER,ADMIN}', 'IMMEDIATE', '{FR-CFG-005}'),
  -- ---- FR-CFG-008 business-rule parameters ----
  ('ordering.acceptance_mode', 'ordering', 'Order acceptance mode', 'ENUM', '{"enum":["AUTO","MANUAL"]}', '"MANUAL"',
     '{TENANT,BRANCH,CHANNEL}', '{}', null, '{QR_ORDER_REQUIRES_ACCEPTOR}', 'NORMAL', true, '{SERVER,POS,WAITER,QR}', 'IMMEDIATE', '{FR-CFG-008,FR-ORD-004,BR-QR-005}'),
  ('ordering.void_fired_requires_approval', 'ordering', 'Void after fire needs approval', 'BOOLEAN', '{"type":"boolean"}', 'true',
     '{TENANT,BRANCH}', '{TENANT}', null, '{}', 'FINANCIAL', true, '{SERVER,POS,WAITER}', 'IMMEDIATE', '{FR-CFG-008,FR-ORD-009}'),
  ('pricing.max_manual_discount_percent', 'pricing', 'Manual discount limit per role (%)', 'ROLE_MAP',
     '{"type":"object","additionalProperties":{"type":["number","null"],"minimum":0,"maximum":100}}', '{"CASHIER":10,"WAITER":0,"OWNER":null}',
     '{TENANT,BRANCH}', '{TENANT}', null, '{}', 'FINANCIAL', true, '{SERVER,POS,WAITER}', 'IMMEDIATE', '{FR-CFG-008,FR-PRC-008,Q-227,Q-228}'),
  ('payment.timing.qr', 'payments', 'Payment timing — QR', 'ENUM', '{"enum":["PREPAY","POSTPAY"]}', '"POSTPAY"',
     '{TENANT,BRANCH}', '{TENANT}', 'channel.qr', '{}', 'FINANCIAL', true, '{SERVER,QR,POS}', 'IMMEDIATE', '{FR-CFG-008,Q-107}'),
  ('payment.timing.pos', 'payments', 'Payment timing — POS', 'ENUM', '{"enum":["PREPAY","POSTPAY"]}', '"POSTPAY"',
     '{TENANT,BRANCH}', '{TENANT}', 'channel.pos', '{}', 'FINANCIAL', true, '{SERVER,POS}', 'IMMEDIATE', '{FR-CFG-008,Q-107}'),
  ('payment.timing.waiter', 'payments', 'Payment timing — waiter', 'ENUM', '{"enum":["PREPAY","POSTPAY"]}', '"POSTPAY"',
     '{TENANT,BRANCH}', '{TENANT}', 'channel.waiter', '{}', 'FINANCIAL', true, '{SERVER,WAITER,POS}', 'IMMEDIATE', '{FR-CFG-008}'),
  ('payment.timing.phone', 'payments', 'Payment timing — phone', 'ENUM', '{"enum":["PREPAY","POSTPAY"]}', '"POSTPAY"',
     '{TENANT,BRANCH}', '{TENANT}', 'channel.phone', '{}', 'FINANCIAL', true, '{SERVER,POS}', 'IMMEDIATE', '{FR-CFG-008}'),
  ('payment.timing.kiosk', 'payments', 'Payment timing — kiosk (R2)', 'ENUM', '{"enum":["PREPAY","POSTPAY"]}', '"PREPAY"',
     '{TENANT,BRANCH}', '{TENANT}', 'channel.kiosk', '{}', 'FINANCIAL', false, '{SERVER,KIOSK}', 'IMMEDIATE', '{FR-CFG-008,FR-PAY-013}'),
  ('payment.timing.online', 'payments', 'Payment timing — online (R2)', 'ENUM', '{"enum":["PREPAY","POSTPAY"]}', '"PREPAY"',
     '{TENANT,BRANCH}', '{TENANT}', 'channel.online', '{}', 'FINANCIAL', false, '{SERVER,ONLINE}', 'IMMEDIATE', '{FR-CFG-008}'),
  ('dining.qr_auto_open_session', 'dining', 'QR scan opens a session automatically', 'BOOLEAN', '{"type":"boolean"}', 'true',
     '{BRANCH}', '{}', 'channel.qr', '{}', 'NORMAL', false, '{SERVER,QR,WAITER}', 'IMMEDIATE', '{FR-CFG-008,Q-213}'),
  ('qr.session_pin_enabled', 'qr', 'QR session PIN', 'BOOLEAN', '{"type":"boolean"}', 'false',
     '{BRANCH}', '{}', 'channel.qr', '{}', 'SECURITY', false, '{SERVER,QR,WAITER,POS}', 'IMMEDIATE', '{FR-CFG-008,Q-213}'),
  ('qr.approval_escalation', 'qr', 'QR approval escalation (minutes)', 'JSON',
     '{"type":"object","required":["waiter_minutes","supervisor_minutes","guest_message_minutes"],"properties":{"waiter_minutes":{"type":"integer","minimum":1},"supervisor_minutes":{"type":"integer","minimum":1},"guest_message_minutes":{"type":"integer","minimum":1}}}',
     '{"waiter_minutes":2,"supervisor_minutes":4,"guest_message_minutes":5}',
     '{TENANT,BRANCH}', '{}', 'channel.qr', '{}', 'NORMAL', false, '{SERVER}', 'IMMEDIATE', '{FR-CFG-008,FR-QR-017,Q-403}'),
  ('dining.allow_order_after_bill_request', 'dining', 'Allow ordering after bill request', 'JSON',
     '{"type":"object","required":["QR","STAFF"],"properties":{"QR":{"type":"boolean"},"STAFF":{"type":"boolean"}}}', '{"QR":false,"STAFF":true}',
     '{BRANCH}', '{}', 'dining', '{}', 'NORMAL', true, '{SERVER,QR,POS,WAITER}', 'IMMEDIATE', '{FR-CFG-008,FR-DIN-008}'),
  ('cash.shift_mode', 'cash', 'Shift mode', 'ENUM', '{"enum":["SINGLE_CASHIER","SHARED_DRAWER"]}', '"SINGLE_CASHIER"',
     '{TENANT,BRANCH}', '{TENANT}', null, '{}', 'FINANCIAL', true, '{SERVER,POS}', 'NEXT_BUSINESS_DAY', '{FR-CFG-008,FR-CSH-001,Q-210}'),
  ('cash.shift_variance_approval_threshold', 'cash', 'Shift variance needing approval (poisha)', 'MONEY',
     '{"type":"integer","minimum":0}', '10000', '{TENANT,BRANCH}', '{TENANT}', null, '{}', 'FINANCIAL', true, '{SERVER,POS}', 'IMMEDIATE', '{FR-CFG-008,FR-CSH-005,Q-227}'),
  ('cash.paid_out_limit', 'cash', 'Paid-out limit per entry and role (poisha)', 'ROLE_MAP',
     '{"type":"object","additionalProperties":{"type":["integer","null"],"minimum":0}}', '{"CASHIER":50000,"SUPERVISOR":null,"BRANCH_MANAGER":null,"OWNER":null}',
     '{TENANT,BRANCH}', '{TENANT}', null, '{}', 'FINANCIAL', true, '{SERVER,POS}', 'IMMEDIATE', '{FR-CFG-008,FR-CSH-004,Q-227}'),
  ('payments.refund_limit', 'payments', 'Refund approval limit per role (poisha)', 'ROLE_MAP',
     '{"type":"object","additionalProperties":{"type":["integer","null"],"minimum":0}}', '{"CASHIER":0,"SUPERVISOR":0,"BRANCH_MANAGER":500000,"OWNER":null}',
     '{TENANT,BRANCH}', '{TENANT}', null, '{}', 'FINANCIAL', false, '{SERVER,POS,ADMIN}', 'IMMEDIATE', '{FR-CFG-008,FR-PAY-010,Q-227}'),
  ('payments.waiter_capture_enabled', 'payments', 'Waiters may capture payments', 'BOOLEAN', '{"type":"boolean"}', 'false',
     '{TENANT,BRANCH}', '{TENANT}', null, '{}', 'FINANCIAL', true, '{SERVER,WAITER}', 'IMMEDIATE', '{FR-CFG-008,FR-WTR-010,Q-210}'),
  ('payments.mfs_manual_offline_allowed', 'payments', 'Manual MFS (TrxID) allowed offline', 'BOOLEAN', '{"type":"boolean"}', 'true',
     '{TENANT,BRANCH}', '{TENANT}', null, '{}', 'FINANCIAL', true, '{SERVER,POS,EDGE_AGENT}', 'IMMEDIATE', '{FR-CFG-008,FR-SYN-007,Q-209}'),
  ('approvals.self_approval_allowed', 'iam', 'Owner/manager self-approval allowed', 'BOOLEAN', '{"type":"boolean"}', 'true',
     '{TENANT}', '{}', null, '{}', 'SECURITY', true, '{SERVER,POS,WAITER}', 'IMMEDIATE', '{FR-CFG-008,FR-IAM-006,Q-104}'),
  ('offline.max_hours', 'sync', 'Maximum offline duration (hours)', 'INTEGER', '{"type":"integer","minimum":1,"maximum":48}', '12',
     '{TENANT,BRANCH}', '{TENANT}', 'offline', '{}', 'SECURITY', true, '{SERVER,POS,WAITER,KDS,EDGE_AGENT}', 'IMMEDIATE', '{FR-CFG-008,FR-SYN-007,ADR-007}'),
  ('offline.max_discount_percent', 'sync', 'Maximum discount offline (%)', 'PERCENT', '{"type":"number","minimum":0,"maximum":100}', '10',
     '{TENANT,BRANCH}', '{TENANT}', 'offline', '{}', 'FINANCIAL', true, '{SERVER,POS,WAITER,EDGE_AGENT}', 'IMMEDIATE', '{FR-CFG-008,FR-SYN-007}'),
  ('business_day.cutover_time', 'cash', 'Business-day cutover time', 'TIME', '{"type":"string","pattern":"^([01][0-9]|2[0-3]):[0-5][0-9]$"}', '"04:00"',
     '{BRANCH}', '{}', null, '{}', 'FINANCIAL', true, '{SERVER,POS,EDGE_AGENT}', 'NEXT_BUSINESS_DAY', '{FR-CFG-008,FR-CSH-007}'),
  ('fulfillment.auto_serve_on_ready', 'kitchen', 'Mark served automatically when ready', 'BOOLEAN', '{"type":"boolean"}', 'false',
     '{BRANCH}', '{}', null, '{}', 'NORMAL', true, '{SERVER,KDS,EXPO,EDGE_AGENT}', 'IMMEDIATE', '{FR-CFG-008}'),
  -- ---- offline guardrails (offline-and-sync §8, renamed to the FR-CFG-008 offline.* family) ----
  ('offline.allowed_payment_methods', 'sync', 'Payment methods allowed offline', 'JSON',
     '{"type":"array","items":{"enum":["CASH","CARD_EXTERNAL","MFS_MANUAL","OTHER"]},"uniqueItems":true}', '["CASH","CARD_EXTERNAL","MFS_MANUAL"]',
     '{TENANT,BRANCH}', '{TENANT}', 'offline', '{}', 'FINANCIAL', true, '{SERVER,POS,EDGE_AGENT}', 'IMMEDIATE', '{FR-SYN-007,BR-SYN-010}'),
  ('offline.max_open_orders_per_device', 'sync', 'Maximum open orders per device offline', 'INTEGER', '{"type":"integer","minimum":10,"maximum":1000}', '200',
     '{TENANT,BRANCH}', '{}', 'offline', '{}', 'NORMAL', true, '{POS,WAITER}', 'IMMEDIATE', '{FR-SYN-001,FR-SYN-007}'),
  ('offline.require_agent_for_kitchen', 'sync', 'Warn when firing without the edge agent', 'BOOLEAN', '{"type":"boolean"}', 'true',
     '{TENANT,BRANCH}', '{}', 'offline', '{}', 'NORMAL', true, '{WAITER,POS}', 'IMMEDIATE', '{FR-SYN-007,BR-SYN-018}'),
  -- ---- other keys named in the FRs ----
  ('ordering.acceptance_timeout_minutes', 'ordering', 'Acceptance escalation after (minutes)', 'INTEGER', '{"type":"integer","minimum":1,"maximum":60}', '5',
     '{TENANT,BRANCH,CHANNEL}', '{}', null, '{}', 'NORMAL', false, '{SERVER}', 'IMMEDIATE', '{FR-ORD-004}'),
  ('ordering.auto_fire_after_minutes', 'ordering', 'Auto-fire held courses after (minutes, per course)', 'JSON',
     '{"type":"object","additionalProperties":{"type":["integer","null"],"minimum":1}}', '{}',
     '{TENANT,BRANCH}', '{}', null, '{}', 'NORMAL', true, '{SERVER,POS,WAITER,EDGE_AGENT}', 'IMMEDIATE', '{FR-ORD-006}'),
  ('ordering.number_start', 'ordering', 'First order number of the day', 'INTEGER', '{"type":"integer","minimum":1,"maximum":9999}', '1',
     '{TENANT,BRANCH}', '{}', null, '{}', 'NORMAL', true, '{SERVER,EDGE_AGENT}', 'NEXT_BUSINESS_DAY', '{FR-ORD-016}'),
  ('ordering.token_sequence', 'ordering', 'Takeaway token sequence', 'ENUM', '{"enum":["SHARED","SEPARATE"]}', '"SHARED"',
     '{TENANT,BRANCH}', '{}', 'takeaway', '{}', 'NORMAL', true, '{SERVER,EDGE_AGENT}', 'NEXT_BUSINESS_DAY', '{FR-ORD-016,FR-TKW-001}'),
  ('dining.max_sessions_per_table', 'dining', 'Open sessions per table', 'INTEGER', '{"type":"integer","minimum":1,"maximum":10}', '1',
     '{TENANT,BRANCH}', '{}', 'dining', '{}', 'NORMAL', true, '{SERVER,POS,WAITER,QR}', 'IMMEDIATE', '{FR-DIN-003}'),
  ('dining.service_request_escalation_seconds', 'dining', 'Service request escalation (seconds)', 'INTEGER', '{"type":"integer","minimum":30,"maximum":1800}', '120',
     '{TENANT,BRANCH}', '{}', 'dining', '{}', 'NORMAL', true, '{SERVER,WAITER,EDGE_AGENT}', 'IMMEDIATE', '{FR-DIN-007}'),
  ('pricing.service_charge_taxable', 'pricing', 'VAT applies to the service charge', 'BOOLEAN', '{"type":"boolean"}', 'true',
     '{TENANT,BRANCH}', '{TENANT}', null, '{}', 'FINANCIAL', true, '{SERVER,POS,WAITER,QR,EDGE_AGENT}', 'NEXT_BUSINESS_DAY', '{FR-PRC-004,BR-PRC-009,Q-154}'),
  ('pricing.cash_rounding_unit', 'pricing', 'Cash rounding unit (poisha; 0 = off)', 'MONEY', '{"type":"integer","enum":[0,50,100,500,1000]}', '0',
     '{TENANT,BRANCH}', '{TENANT}', null, '{}', 'FINANCIAL', true, '{SERVER,POS,EDGE_AGENT}', 'NEXT_BUSINESS_DAY', '{FR-PRC-011}'),
  ('pricing.round_all_methods', 'pricing', 'Apply rounding to non-cash methods too', 'BOOLEAN', '{"type":"boolean"}', 'false',
     '{TENANT,BRANCH}', '{TENANT}', null, '{}', 'FINANCIAL', true, '{SERVER,POS,EDGE_AGENT}', 'NEXT_BUSINESS_DAY', '{FR-PRC-011}'),
  ('kitchen.ticket_aging_thresholds_min', 'kitchen', 'Ticket aging thresholds (minutes)', 'JSON',
     '{"type":"array","items":{"type":"integer","minimum":1},"minItems":3,"maxItems":3}', '[5,10,15]',
     '{TENANT,BRANCH,DEVICE}', '{}', 'kds', '{}', 'NORMAL', true, '{KDS,EXPO}', 'IMMEDIATE', '{FR-KIT-005}'),
  ('kitchen.recall_window_minutes', 'kitchen', 'How long a bumped ticket can be recalled (minutes)', 'INTEGER', '{"type":"integer","minimum":5,"maximum":240}', '30',
     '{TENANT,BRANCH}', '{}', 'kds', '{}', 'NORMAL', true, '{KDS,EXPO,EDGE_AGENT}', 'IMMEDIATE', '{FR-KIT-004}'),
  ('kitchen.ready_notify_level', 'kitchen', 'Ready notification granularity', 'ENUM', '{"enum":["ITEM","ORDER"]}', '"ITEM"',
     '{TENANT,BRANCH}', '{}', null, '{}', 'NORMAL', true, '{SERVER,KDS,EDGE_AGENT}', 'IMMEDIATE', '{FR-KIT-012}'),
  ('kitchen.ready_escalation_minutes', 'kitchen', 'Unacknowledged ready escalation (minutes)', 'INTEGER', '{"type":"integer","minimum":1,"maximum":30}', '3',
     '{TENANT,BRANCH}', '{}', null, '{}', 'NORMAL', true, '{SERVER,EDGE_AGENT}', 'IMMEDIATE', '{FR-KIT-012,BR-KIT-013}'),
  ('device.auto_lock_minutes', 'iam', 'Device auto-lock after inactivity (minutes)', 'INTEGER', '{"type":"integer","minimum":1,"maximum":60}', '2',
     '{TENANT,BRANCH,DEVICE}', '{TENANT}', null, '{}', 'SECURITY', true, '{POS,WAITER,KDS,EXPO}', 'IMMEDIATE', '{FR-IAM-002,FR-IAM-008,BR-ORG-010}'),
  ('security.admin_session_idle_minutes', 'iam', 'Admin session idle timeout (minutes)', 'INTEGER', '{"type":"integer","minimum":5,"maximum":120}', '30',
     '{PLATFORM,TENANT}', '{PLATFORM}', null, '{}', 'SECURITY', false, '{SERVER,ADMIN}', 'IMMEDIATE', '{FR-IAM-008,BR-IAM-002}'),
  ('security.admin_session_absolute_hours', 'iam', 'Admin session absolute timeout (hours)', 'INTEGER', '{"type":"integer","minimum":1,"maximum":24}', '12',
     '{PLATFORM,TENANT}', '{PLATFORM}', null, '{}', 'SECURITY', false, '{SERVER,ADMIN}', 'IMMEDIATE', '{FR-IAM-008,BR-IAM-002}'),
  -- ---- localization (FR-CFG-013) ----
  ('l10n.enabled_languages', 'config', 'Enabled languages', 'JSON', '{"type":"array","items":{"enum":["en","bn"]},"minItems":1,"uniqueItems":true}', '["en","bn"]',
     '{TENANT,BRAND,BRANCH}', '{}', null, '{}', 'NORMAL', true, '{SERVER,POS,WAITER,KDS,QR,KIOSK,ONLINE,ADMIN}', 'IMMEDIATE', '{FR-CFG-013,NFR-L10N-001}'),
  ('ui.locale.default', 'config', 'Default language', 'ENUM', '{"enum":["en","bn"]}', '"bn"',
     '{TENANT,BRAND,BRANCH,DEVICE}', '{}', null, '{}', 'NORMAL', true, '{POS,WAITER,KDS,EXPO,ORDER_DISPLAY,QR,KIOSK,ONLINE,ADMIN}', 'IMMEDIATE', '{FR-CFG-013,R-302}'),
  ('l10n.digits', 'config', 'Digits in customer UIs', 'ENUM', '{"enum":["LATIN","BENGALI"]}', '"LATIN"',
     '{TENANT,BRAND,BRANCH}', '{}', null, '{}', 'NORMAL', true, '{QR,KIOSK,ONLINE,ORDER_DISPLAY}', 'IMMEDIATE', '{FR-CFG-013,Q-163}'),
  ('l10n.date_format', 'config', 'Date format', 'ENUM', '{"enum":["DD/MM/YYYY","DD-MM-YYYY","YYYY-MM-DD"]}', '"DD/MM/YYYY"',
     '{TENANT,BRANCH}', '{}', null, '{}', 'NORMAL', true, '{POS,WAITER,KDS,QR,KIOSK,ONLINE,ADMIN,EDGE_AGENT}', 'IMMEDIATE', '{FR-CFG-013}'),
  ('l10n.time_format', 'config', 'Time format', 'ENUM', '{"enum":["H12","H24"]}', '"H12"',
     '{TENANT,BRANCH,DEVICE}', '{}', null, '{}', 'NORMAL', true, '{POS,WAITER,KDS,QR,KIOSK,ONLINE,ADMIN,EDGE_AGENT}', 'IMMEDIATE', '{FR-CFG-013}'),
  -- ---- platform-level operation (PLATFORM only) ----
  ('platform.grace_days', 'platform', 'Subscription grace period (days)', 'INTEGER', '{"type":"integer","minimum":0,"maximum":60}', '7',
     '{PLATFORM,PLAN}', '{PLATFORM}', null, '{}', 'FINANCIAL', false, '{SERVER}', 'IMMEDIATE', '{FR-PLT-007,BR-PLT-009}'),
  ('platform.suspension_grace_minutes', 'platform', 'Settlement grace after suspension (minutes)', 'INTEGER', '{"type":"integer","minimum":0,"maximum":1440}', '120',
     '{PLATFORM}', '{PLATFORM}', null, '{}', 'NORMAL', false, '{SERVER}', 'IMMEDIATE', '{FR-PLT-002}'),
  ('retention.audit_years', 'audit', 'Audit retention (years, ≥ 6)', 'INTEGER', '{"type":"integer","minimum":6,"maximum":20}', '6',
     '{PLATFORM,TENANT}', '{PLATFORM}', null, '{}', 'SECURITY', false, '{SERVER}', 'IMMEDIATE', '{FR-AUD-005,BR-AUD-007,Q-173}'),
  ('retention.financial_years', 'audit', 'Financial record retention (years, ≥ 6)', 'INTEGER', '{"type":"integer","minimum":6,"maximum":20}', '6',
     '{PLATFORM,TENANT}', '{PLATFORM}', null, '{}', 'SECURITY', false, '{SERVER}', 'IMMEDIATE', '{FR-AUD-005,NFR-AUD-001,Q-118}'),
  ('training.retention_days', 'platform', 'Keep training data after go-live (days)', 'INTEGER', '{"type":"integer","minimum":0,"maximum":90}', '30',
     '{PLATFORM,TENANT}', '{}', null, '{}', 'NORMAL', false, '{SERVER}', 'IMMEDIATE', '{FR-PLT-016}')
) as s(key, ctx, en, typ, sch, def, lv, lk, feat, rules, sens, offl, apps, timing, frs)
on conflict (key) do nothing;

-- ---------------------------------------------------------------------------
-- 5. Business template CASUAL_DINING v1 (pilot, FR-CFG-010 AC-1, Q-227 defaults)
-- ---------------------------------------------------------------------------
insert into cfg.business_template (id, code, version_no, status, name, release, content, published_at)
values (pg_temp.seed_uuid('business_template:CASUAL_DINING:1'), 'CASUAL_DINING', 1, 'PUBLISHED',
  '{"en": "Casual dining", "bn": "ক্যাজুয়াল ডাইনিং"}', 'R1',
  $json${
    "settings": [
      {"key": "channel.qr.enabled", "level": "TENANT", "value": true},
      {"key": "channel.qr.mode", "level": "TENANT", "value": "ORDER"},
      {"key": "channel.pos.enabled", "level": "TENANT", "value": true},
      {"key": "channel.waiter.enabled", "level": "TENANT", "value": true},
      {"key": "channel.phone.enabled", "level": "TENANT", "value": true},
      {"key": "fulfillment.dine_in.enabled", "level": "TENANT", "value": true},
      {"key": "fulfillment.takeaway.enabled", "level": "TENANT", "value": true},
      {"key": "module.kds.enabled", "level": "TENANT", "value": true},
      {"key": "module.offline.enabled", "level": "TENANT", "value": true},
      {"key": "ordering.acceptance_mode", "level": "TENANT", "value": "MANUAL"},
      {"key": "ordering.void_fired_requires_approval", "level": "TENANT", "value": true},
      {"key": "pricing.max_manual_discount_percent", "level": "TENANT", "value": {"CASHIER": 10, "WAITER": 0, "OWNER": null}},
      {"key": "dining.qr_auto_open_session", "level": "BRANCH", "value": true},
      {"key": "qr.approval_escalation", "level": "TENANT", "value": {"waiter_minutes": 2, "supervisor_minutes": 4, "guest_message_minutes": 5}},
      {"key": "cash.shift_mode", "level": "TENANT", "value": "SINGLE_CASHIER"},
      {"key": "cash.shift_variance_approval_threshold", "level": "TENANT", "value": 10000},
      {"key": "cash.paid_out_limit", "level": "TENANT", "value": {"CASHIER": 50000, "SUPERVISOR": null, "BRANCH_MANAGER": null, "OWNER": null}},
      {"key": "payments.refund_limit", "level": "TENANT", "value": {"CASHIER": 0, "SUPERVISOR": 0, "BRANCH_MANAGER": 500000, "OWNER": null}},
      {"key": "payments.waiter_capture_enabled", "level": "TENANT", "value": false},
      {"key": "payments.mfs_manual_offline_allowed", "level": "TENANT", "value": true},
      {"key": "approvals.self_approval_allowed", "level": "TENANT", "value": true},
      {"key": "offline.max_hours", "level": "TENANT", "value": 12},
      {"key": "offline.max_discount_percent", "level": "TENANT", "value": 10}
    ],
    "role_templates": ["OWNER", "ORG_ADMIN", "BRANCH_MANAGER", "SUPERVISOR", "CASHIER", "WAITER", "HOST",
                       "KITCHEN_MANAGER", "KITCHEN_STAFF", "BARTENDER", "EXPO", "ACCOUNTANT"],
    "sample_station_types": [
      {"code": "KITCHEN", "name": {"en": "Kitchen", "bn": "রান্নাঘর"}},
      {"code": "GRILL", "name": {"en": "Grill", "bn": "গ্রিল"}},
      {"code": "BAR", "name": {"en": "Bar", "bn": "বার"}},
      {"code": "EXPO", "name": {"en": "Expo", "bn": "এক্সপো"}, "is_expo": true}
    ],
    "sample_categories": [
      {"en": "Starters", "bn": "স্টার্টার"}, {"en": "Mains", "bn": "প্রধান খাবার"},
      {"en": "Rice & biryani", "bn": "ভাত ও বিরিয়ানি"}, {"en": "Desserts", "bn": "ডেজার্ট"}, {"en": "Drinks", "bn": "পানীয়"}
    ],
    "charge_rules": [
      {"kind": "SERVICE", "fulfillment": "DINE_IN", "percent": 0, "note": "pilot default 0%, configurable (FR-PRC-005)"}
    ],
    "document_templates": [
      {"kind": "RECEIPT", "paper_width_mm": 80, "language_mode": "BILINGUAL"},
      {"kind": "PRE_BILL", "paper_width_mm": 80, "language_mode": "BILINGUAL"},
      {"kind": "VAT_INVOICE", "paper_width_mm": 80, "language_mode": "BILINGUAL"},
      {"kind": "KOT", "paper_width_mm": 80, "language_mode": "BILINGUAL"},
      {"kind": "CHANGE_KOT", "paper_width_mm": 80, "language_mode": "BILINGUAL"},
      {"kind": "X_REPORT", "paper_width_mm": 80, "language_mode": "EN"},
      {"kind": "Z_REPORT", "paper_width_mm": 80, "language_mode": "EN"},
      {"kind": "TOKEN", "paper_width_mm": 80, "language_mode": "BILINGUAL"}
    ],
    "reason_codes": [
      {"action_type": "VOID_ITEM", "code": "GUEST_CHANGED_MIND", "label": {"en": "Guest changed mind", "bn": "অতিথি মত পরিবর্তন করেছেন"}},
      {"action_type": "VOID_ITEM", "code": "ENTRY_ERROR", "label": {"en": "Entry error", "bn": "ভুল এন্ট্রি"}},
      {"action_type": "VOID_ITEM_PREPARED", "code": "QUALITY_ISSUE", "label": {"en": "Quality issue", "bn": "মানের সমস্যা"}},
      {"action_type": "VOID_ITEM_PREPARED", "code": "LONG_WAIT", "label": {"en": "Long wait", "bn": "দীর্ঘ অপেক্ষা"}},
      {"action_type": "CANCEL_ORDER", "code": "GUEST_LEFT", "label": {"en": "Guest left", "bn": "অতিথি চলে গেছেন"}},
      {"action_type": "REJECT_ORDER", "code": "ITEM_UNAVAILABLE", "label": {"en": "Item unavailable", "bn": "আইটেম নেই"}},
      {"action_type": "REMAKE_COMP", "code": "KITCHEN_ERROR", "label": {"en": "Kitchen error", "bn": "রান্নাঘরের ভুল"}},
      {"action_type": "DISCOUNT", "code": "REGULAR_GUEST", "label": {"en": "Regular guest", "bn": "নিয়মিত অতিথি"}},
      {"action_type": "DISCOUNT", "code": "SERVICE_RECOVERY", "label": {"en": "Service recovery", "bn": "সেবা ক্ষতিপূরণ"}},
      {"action_type": "REFUND", "code": "WRONG_ITEM", "label": {"en": "Wrong item", "bn": "ভুল আইটেম"}},
      {"action_type": "REFUND", "code": "OVERCHARGE", "label": {"en": "Overcharge", "bn": "অতিরিক্ত চার্জ"}},
      {"action_type": "PAYMENT_VOID", "code": "WRONG_METHOD", "label": {"en": "Wrong payment method", "bn": "ভুল পেমেন্ট পদ্ধতি"}},
      {"action_type": "NO_SALE", "code": "CHANGE_REQUEST", "label": {"en": "Change for a guest", "bn": "অতিথির খুচরা"}},
      {"action_type": "PAID_OUT", "code": "SUPPLIER_PAYMENT", "label": {"en": "Supplier payment", "bn": "সরবরাহকারীকে পরিশোধ"}},
      {"action_type": "PAID_IN", "code": "FLOAT_TOP_UP", "label": {"en": "Float top-up", "bn": "ফ্লোট বৃদ্ধি"}},
      {"action_type": "SHIFT_VARIANCE", "code": "COUNTING_ERROR", "label": {"en": "Counting error", "bn": "গণনার ভুল"}}
    ],
    "reason_codes_note": "Every action type also gets the system code OTHER (requires a note)."
  }$json$::jsonb,
  now())
on conflict (code, version_no) do nothing;

-- ---------------------------------------------------------------------------
-- 6. Staff notification types, R1 (FR-NTF-001 and producers)
-- ---------------------------------------------------------------------------
insert into ntf.notification_type (id, code, producer_context, default_priority, default_target_kind, title_template, body_template,
  requires_ack, escalation_setting_key, is_lan_capable, ttl_minutes, fr_refs)
select pg_temp.seed_uuid('notification_type:' || n.code), n.code, n.ctx, n.prio, n.target,
       jsonb_build_object('en', n.t_en, 'bn', n.t_bn), jsonb_build_object('en', n.b_en),
       n.ack, n.esc, n.lan, n.ttl, n.frs
from (values
  ('QR_ORDER_TO_ACCEPT',        'ordering',  'HIGH',     'USER',           'New QR order — {table}', 'নতুন কিউআর অর্ডার — {table}', 'Round {round} from table {table} is waiting for acceptance.', true,  'qr.approval_escalation', false, 60,  '{FR-ORD-004,FR-QR-017}'::text[]),
  ('ORDER_ACCEPTANCE_OVERDUE',  'ordering',  'CRITICAL', 'ROLE_IN_BRANCH', 'Order not accepted — {table}', 'অর্ডার গ্রহণ হয়নি — {table}', 'Order {order_number} has waited {minutes} min.', true, null, false, 60, '{FR-ORD-004,FR-QR-017}'),
  ('ITEM_READY',                'kitchen',   'HIGH',     'USER',           'Ready — {table}', 'প্রস্তুত — {table}', '{items} ready for table {table}.', true, 'kitchen.ready_escalation_minutes', true, 120, '{FR-KIT-012,BR-KIT-013}'),
  ('ORDER_READY',               'kitchen',   'HIGH',     'DEVICE',         'Order ready — {order_number}', 'অর্ডার প্রস্তুত — {order_number}', 'Order {order_number} is ready for pickup.', false, 'kitchen.ready_escalation_minutes', true, 120, '{FR-KIT-012,FR-TKW-003}'),
  ('READY_NOT_SERVED',          'kitchen',   'CRITICAL', 'ROLE_IN_BRANCH', 'Ready food waiting — {table}', 'প্রস্তুত খাবার অপেক্ষায় — {table}', 'Food for table {table} has been ready for {minutes} min.', true, null, true, 120, '{FR-KIT-012,BR-KIT-013}'),
  ('SERVICE_REQUEST',           'dining',    'HIGH',     'USER',           '{request_type} — {table}', '{request_type} — {table}', 'Table {table} asks for {request_type}.', true, 'dining.service_request_escalation_seconds', true, 60, '{FR-DIN-007}'),
  ('BILL_REQUESTED',            'dining',    'HIGH',     'USER',           'Bill requested — {table}', 'বিল চাওয়া হয়েছে — {table}', 'Table {table} asked for the bill.', true, 'dining.service_request_escalation_seconds', true, 60, '{FR-DIN-007,FR-BIL-010}'),
  ('DISCOUNT_APPROVAL_REQUESTED','pricing',  'HIGH',     'ROLE_IN_BRANCH', 'Discount request — {table}', 'ছাড়ের অনুরোধ — {table}', '{requester} requests {percent}% on {check}.', true, null, true, 60, '{FR-WTR-008,Q-228}'),
  ('REFUND_APPROVAL_REQUESTED', 'payments',  'HIGH',     'ROLE_IN_BRANCH', 'Refund request', 'রিফান্ডের অনুরোধ', '{requester} requests a refund of {amount}.', true, null, false, 1440, '{FR-PAY-010}'),
  ('SHIFT_VARIANCE_APPROVAL',   'cash',      'HIGH',     'ROLE_IN_BRANCH', 'Shift variance to approve', 'শিফট পার্থক্য অনুমোদন', 'Shift of {cashier} closed with variance {amount}.', true, null, false, 1440, '{FR-CSH-005}'),
  ('PRINTER_FAILED',            'kitchen',   'CRITICAL', 'ROLE_IN_BRANCH', 'Printer not responding — {printer}', 'প্রিন্টার সাড়া দিচ্ছে না — {printer}', 'Jobs are queued; check paper and power.', true, null, true, 240, '{FR-SYN-005,FR-INT-001}'),
  ('CONFLICT_RAISED',           'sync',      'NORMAL',   'ROLE_IN_BRANCH', 'Offline conflict to review', 'অফলাইন দ্বন্দ্ব পর্যালোচনা', '{kind}: {summary}', false, null, false, 10080, '{FR-SYN-009}'),
  ('SYNC_STUCK',                'sync',      'CRITICAL', 'ROLE_IN_BRANCH', 'Sync is stuck', 'সিঙ্ক আটকে আছে', '{pending} commands not synced since {since}.', true, null, false, 1440, '{FR-SYN-011}'),
  ('BRANCH_OFFLINE',            'sync',      'HIGH',     'ROLE_IN_BRANCH', 'Branch offline', 'শাখা অফলাইন', 'Branch has been in {mode} for {minutes} min.', false, null, false, 1440, '{FR-SYN-011,FR-PLT-010}'),
  ('OFFLINE_LIMIT_APPROACHING', 'sync',      'HIGH',     'ROLE_IN_BRANCH', 'Offline limit approaching', 'অফলাইন সীমা কাছাকাছি', 'New orders will be blocked at {max_until}.', true, null, true, 720, '{FR-SYN-007,BR-SYN-011}'),
  ('PAYMENTS_TO_VERIFY',        'payments',  'NORMAL',   'ROLE_IN_BRANCH', 'Payments to verify', 'যাচাই করার পেমেন্ট', '{count} offline card/MFS payments need verification.', false, null, false, 10080, '{FR-PAY-003,FR-PAY-007}'),
  ('PIN_LOCKOUT',               'iam',       'HIGH',     'ROLE_IN_BRANCH', 'PIN locked — {user}', 'পিন লক — {user}', '{user} is locked on {device} after 5 failed PINs.', false, null, true, 60, '{FR-IAM-002,BR-IAM-004}'),
  ('SUPPORT_ACCESS_REQUESTED',  'platform',  'HIGH',     'USER'          , 'Support access requested', 'সাপোর্ট অ্যাক্সেস অনুরোধ', 'Platform support requests {level} access: {reason}.', true, null, false, 1440, '{FR-PLT-011}'),
  ('SUPPORT_EMERGENCY_ACCESS',  'platform',  'CRITICAL', 'USER'          , 'Emergency support access granted', 'জরুরি সাপোর্ট অ্যাক্সেস', 'Emergency access until {expires_at}: {reason}.', true, null, false, 1440, '{FR-PLT-011,BR-PLT-013}')
) as n(code, ctx, prio, target, t_en, t_bn, b_en, ack, esc, lan, ttl, frs)
on conflict (code) do nothing;
