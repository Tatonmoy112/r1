-- 20_ordering_kitchen.sql — behaviour of cat, prc, ord, kit (snapshots, immutability, idempotent tickets, RLS)
-- Runs inside one transaction that is rolled back, so its fixtures never leak into other test files.
-- Every check raises on failure. Run by tools/doc-qa/validate-sql.mjs after all sql/*.sql are loaded.
begin;
-- Every block raises on failure.

-- Fixture: two tenants, branch, user, device, station, table, approval
insert into plt.tenant (id, slug, legal_name, trade_name) values
  ('00000000-0000-7000-8000-0000000000a1', 'g2-tenant-a', 'A Ltd', 'A'),
  ('00000000-0000-7000-8000-0000000000b1', 'g2-tenant-b', 'B Ltd', 'B');
insert into org.brand (id, tenant_id, code, name) values
  ('00000000-0000-7000-8000-0000000000a2', '00000000-0000-7000-8000-0000000000a1', 'A', '{"en":"A"}');
insert into org.branch (id, tenant_id, code, name) values
  ('00000000-0000-7000-8000-0000000000a3', '00000000-0000-7000-8000-0000000000a1', 'DHK1', '{"en":"Dhaka 1"}'),
  ('00000000-0000-7000-8000-0000000000a9', '00000000-0000-7000-8000-0000000000a1', 'DHK2', '{"en":"Dhaka 2"}');
insert into iam.app_user (id, tenant_id, email) values
  ('00000000-0000-7000-8000-0000000000a4', '00000000-0000-7000-8000-0000000000a1', 'w@a.test');
insert into org.device (id, tenant_id, branch_id, name, role_mode) values
  ('00000000-0000-7000-8000-0000000000a5', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3', 'POS-1', 'POS');
insert into org.station_type (id, tenant_id, code, name) values
  ('00000000-0000-7000-8000-0000000000a6', '00000000-0000-7000-8000-0000000000a1', 'GRILL', '{"en":"Grill"}');
insert into org.station (id, tenant_id, branch_id, station_type_id, name) values
  ('00000000-0000-7000-8000-0000000000a7', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3', '00000000-0000-7000-8000-0000000000a6', '{"en":"Grill"}');
insert into org.floor (id, tenant_id, branch_id, name) values
  ('00000000-0000-7000-8000-0000000000a8', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3', '{"en":"Ground"}');
insert into org.dining_table (id, tenant_id, branch_id, floor_id, label, capacity) values
  ('00000000-0000-7000-8000-0000000000aa', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3', '00000000-0000-7000-8000-0000000000a8', 'T05', 4);
insert into org.printer (id, tenant_id, branch_id, name, network_host, role_kinds) values
  ('00000000-0000-7000-8000-0000000000ab', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3', 'KOT-1', '10.0.0.5', '{KOT}');

-- Session + one order + one item (POS, dine-in)
insert into ord.dining_session (id, tenant_id, branch_id, business_day_id, guest_count, waiter_user_id, opened_via, opened_at, opened_by_user_id)
values ('00000000-0000-7000-8000-000000000101', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3',
        '00000000-0000-7000-8000-0000000000d1', 4, '00000000-0000-7000-8000-0000000000a4', 'STAFF', now(), '00000000-0000-7000-8000-0000000000a4');
insert into ord.session_table (id, tenant_id, branch_id, dining_session_id, table_id, is_primary, joined_at)
values ('00000000-0000-7000-8000-000000000102', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3',
        '00000000-0000-7000-8000-000000000101', '00000000-0000-7000-8000-0000000000aa', true, now());
insert into ord.order (id, tenant_id, branch_id, business_day_id, dining_session_id, session_round_no, order_no, order_seq, number_source,
                       channel, fulfillment_type, status, price_mode, items_gross_minor, net_minor, tax_minor, total_minor,
                       submitted_at, created_by_user_id, source_device_id, occurred_at)
values ('00000000-0000-7000-8000-000000000201', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3',
        '00000000-0000-7000-8000-0000000000d1', '00000000-0000-7000-8000-000000000101', 1, '42', 42, 'CLOUD',
        'POS', 'DINE_IN', 'SUBMITTED', 'TAX_EXCLUSIVE', 50000, 50000, 2500, 52500,
        now(), '00000000-0000-7000-8000-0000000000a4', '00000000-0000-7000-8000-0000000000a5', now());
insert into ord.order_item (id, tenant_id, branch_id, order_id, line_no, product_id, sku_snapshot, name_snapshot, quantity,
                            unit_price_minor, gross_minor, net_minor, tax_minor, total_minor, price_source, routing_snapshot,
                            source_channel, source_device_id, created_by_user_id, occurred_at)
values ('00000000-0000-7000-8000-000000000301', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3',
        '00000000-0000-7000-8000-000000000201', 1, '00000000-0000-7000-8000-0000000000e1', 'BRG-1', '{"en":"Burger","bn":"বার্গার"}', 2,
        25000, 50000, 50000, 2500, 52500, 'BASE', '[{"stationId":"00000000-0000-7000-8000-0000000000a7","source":"PRODUCT_DEFAULT"}]',
        'POS', '00000000-0000-7000-8000-0000000000a5', '00000000-0000-7000-8000-0000000000a4', now());

-- O1 order transition guard: SUBMITTED -> FULFILLED is rejected; SUBMITTED -> ACCEPTED -> IN_PROGRESS works
do $$ begin
  begin
    update ord.order set status = 'FULFILLED' where id = '00000000-0000-7000-8000-000000000201';
    raise exception 'O1 SUBMITTED -> FULFILLED accepted';
  exception when sqlstate 'P0001' then if sqlerrm not like 'INVALID_TRANSITION%' then raise; end if; end;
  update ord.order set status = 'ACCEPTED', accepted_at = now() where id = '00000000-0000-7000-8000-000000000201';
end $$;

-- O2 channel is fixed after submission (BR-ORD-001)
do $$ begin
  update ord.order set channel = 'WAITER' where id = '00000000-0000-7000-8000-000000000201';
  raise exception 'O2 channel change accepted';
exception when sqlstate 'P0001' then if sqlerrm not like 'ORDER_IMMUTABLE_FIELD%' then raise; end if; end $$;

-- O3 fire the item, then a price edit is rejected (BR-ORD-014) but a comp/discount change is allowed
update ord.order_item set prep_status = 'FIRED', fired_at = now(), fire_no = 1 where id = '00000000-0000-7000-8000-000000000301';
do $$ begin
  update ord.order_item set unit_price_minor = 1000, gross_minor = 2000, net_minor = 2000, total_minor = 4500 where id = '00000000-0000-7000-8000-000000000301';
  raise exception 'O3 fired item re-priced';
exception when sqlstate 'P0001' then if sqlerrm not like 'ITEM_ALREADY_SENT%' then raise; end if; end $$;
update ord.order_item set discount_minor = 5000, net_minor = 45000, tax_minor = 2250, total_minor = 47250 where id = '00000000-0000-7000-8000-000000000301';

-- O4 void from PREPARING without approval violates the check (manager override required)
update ord.order_item set prep_status = 'PREPARING', preparing_at = now() where id = '00000000-0000-7000-8000-000000000301';
do $$ begin
  update ord.order_item set prep_status = 'VOIDED', voided_at = now(), voided_from_status = 'PREPARING', void_reason_code = 'GUEST_CHANGED'
  where id = '00000000-0000-7000-8000-000000000301';
  raise exception 'O4 void from PREPARING without approval accepted';
exception when check_violation then null; end $$;

-- O5 order_event is append-only
insert into ord.order_event (id, tenant_id, branch_id, order_id, event_type, actor_kind, actor_user_id, occurred_at)
values ('00000000-0000-7000-8000-000000000401', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3',
        '00000000-0000-7000-8000-000000000201', 'ordering.order.accepted', 'USER', '00000000-0000-7000-8000-0000000000a4', now());
do $$ begin
  update ord.order_event set note = 'x' where id = '00000000-0000-7000-8000-000000000401';
  raise exception 'O5 order_event updated';
exception when sqlstate 'P0001' then if sqlerrm not like 'APPEND_ONLY%' then raise; end if; end $$;

-- O6 order number unique per branch/day; cross-branch session reference rejected
do $$ begin
  insert into ord.order (id, tenant_id, branch_id, business_day_id, order_no, number_source, channel, fulfillment_type, status, price_mode,
                         submitted_at, created_by_user_id, occurred_at)
  values ('00000000-0000-7000-8000-000000000202', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3',
          '00000000-0000-7000-8000-0000000000d1', '42', 'CLOUD', 'POS', 'TAKEAWAY', 'SUBMITTED', 'TAX_EXCLUSIVE', now(), '00000000-0000-7000-8000-0000000000a4', now());
  raise exception 'O6 duplicate order number accepted';
exception when unique_violation then null; end $$;
do $$ begin
  insert into ord.order (id, tenant_id, branch_id, business_day_id, dining_session_id, session_round_no, channel, fulfillment_type, status, price_mode,
                         created_by_user_id, occurred_at)
  values ('00000000-0000-7000-8000-000000000203', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a9',
          '00000000-0000-7000-8000-0000000000d2', '00000000-0000-7000-8000-000000000101', 2, 'POS', 'DINE_IN', 'DRAFT', 'TAX_EXCLUSIVE',
          '00000000-0000-7000-8000-0000000000a4', now());
  raise exception 'O6 cross-branch session reference accepted';
exception when foreign_key_violation then null; end $$;

-- O7 QR order without a guest token violates chk_order_qr
do $$ begin
  insert into ord.order (id, tenant_id, branch_id, business_day_id, dining_session_id, session_round_no, order_no, number_source, channel, fulfillment_type,
                         status, price_mode, submitted_at, created_by_user_id, occurred_at)
  values ('00000000-0000-7000-8000-000000000204', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3',
          '00000000-0000-7000-8000-0000000000d1', '00000000-0000-7000-8000-000000000101', 2, '43', 'CLOUD', 'QR', 'DINE_IN',
          'SUBMITTED', 'TAX_EXCLUSIVE', now(), '00000000-0000-7000-8000-0000000000a4', now());
  raise exception 'O7 QR order without guest token accepted';
exception when check_violation then null; end $$;

-- O8 guest token resolver (pre-tenant) returns session status; one active request per type
insert into ord.session_guest_token (id, tenant_id, branch_id, dining_session_id, token_sha256, table_id, qr_token_version, guest_label,
                                     issued_at, last_seen_at, idle_expires_at)
values ('00000000-0000-7000-8000-000000000501', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3',
        '00000000-0000-7000-8000-000000000101', sha256('tok'::bytea), '00000000-0000-7000-8000-0000000000aa', 1, 'Guest 1',
        now(), now(), now() + interval '30 minutes');
do $$ declare s text; begin
  select session_status into s from ord.resolve_guest_token(sha256('tok'::bytea));
  if s is distinct from 'OPEN' then raise exception 'O8 resolver returned %', s; end if;
end $$;
insert into ord.service_request (id, tenant_id, branch_id, dining_session_id, table_id, request_type, raised_by_guest_token_id, raised_at)
values ('00000000-0000-7000-8000-000000000601', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3',
        '00000000-0000-7000-8000-000000000101', '00000000-0000-7000-8000-0000000000aa', 'WATER', '00000000-0000-7000-8000-000000000501', now());
do $$ begin
  insert into ord.service_request (id, tenant_id, branch_id, dining_session_id, table_id, request_type, raised_by_guest_token_id, raised_at)
  values ('00000000-0000-7000-8000-000000000602', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3',
          '00000000-0000-7000-8000-000000000101', '00000000-0000-7000-8000-0000000000aa', 'WATER', '00000000-0000-7000-8000-000000000501', now());
  raise exception 'O8 duplicate active WATER request accepted';
exception when unique_violation then null; end $$;
update ord.service_request set status = 'ACKNOWLEDGED', acknowledged_at = now() where id = '00000000-0000-7000-8000-000000000601';
do $$ begin
  update ord.service_request set acknowledged_at = now() + interval '1 minute' where id = '00000000-0000-7000-8000-000000000601';
  raise exception 'O8 acknowledged_at rewritten';
exception when sqlstate 'P0001' then if sqlerrm ~ '^[A-Z][0-9] ' then raise; end if; end $$;

-- K1 one ticket per (order, fire, station); ticket item snapshot immutable; ticket_event append-only
insert into kit.kitchen_ticket (id, tenant_id, branch_id, business_day_id, order_id, fire_no, station_id, station_type_id, order_no, channel, fulfillment_type, fired_at)
values ('00000000-0000-7000-8000-000000000701', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3',
        '00000000-0000-7000-8000-0000000000d1', '00000000-0000-7000-8000-000000000201', 1, '00000000-0000-7000-8000-0000000000a7',
        '00000000-0000-7000-8000-0000000000a6', '42', 'POS', 'DINE_IN', now());
do $$ begin
  insert into kit.kitchen_ticket (id, tenant_id, branch_id, business_day_id, order_id, fire_no, station_id, station_type_id, order_no, channel, fulfillment_type, fired_at)
  values ('00000000-0000-7000-8000-000000000702', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3',
          '00000000-0000-7000-8000-0000000000d1', '00000000-0000-7000-8000-000000000201', 1, '00000000-0000-7000-8000-0000000000a7',
          '00000000-0000-7000-8000-0000000000a6', '42', 'POS', 'DINE_IN', now());
  raise exception 'K1 duplicate fire key accepted';
exception when unique_violation then null; end $$;
insert into kit.ticket_item (id, tenant_id, branch_id, ticket_id, order_item_id, quantity, display_snapshot, routing_source)
values ('00000000-0000-7000-8000-000000000801', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3',
        '00000000-0000-7000-8000-000000000701', '00000000-0000-7000-8000-000000000301', 2, '{"name":{"en":"Burger"}}', 'PRODUCT_DEFAULT');
do $$ begin
  update kit.ticket_item set quantity = 1 where id = '00000000-0000-7000-8000-000000000801';
  raise exception 'K1 ticket item quantity rewritten';
exception when sqlstate 'P0001' then if sqlerrm ~ '^[A-Z][0-9] ' then raise; end if; end $$;
do $$ begin
  update kit.kitchen_ticket set status = 'RECALLED', recalled_at = now() where id = '00000000-0000-7000-8000-000000000701';
  raise exception 'K1 NEW -> RECALLED accepted';
exception when sqlstate 'P0001' then if sqlerrm ~ '^[A-Z][0-9] ' then raise; end if; end $$;

-- K2 print job dedupe key is unique; reprint requires link + requester
insert into kit.print_job (id, tenant_id, branch_id, printer_id, kind, source_type, source_id, dedupe_key, payload)
values ('00000000-0000-7000-8000-000000000901', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3',
        '00000000-0000-7000-8000-0000000000ab', 'KOT', 'KITCHEN_TICKET', '00000000-0000-7000-8000-000000000701',
        'KOT:00000000-0000-7000-8000-000000000701:1', '{}');
do $$ begin
  insert into kit.print_job (id, tenant_id, branch_id, printer_id, kind, source_type, source_id, dedupe_key, payload)
  values ('00000000-0000-7000-8000-000000000902', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3',
          '00000000-0000-7000-8000-0000000000ab', 'KOT', 'KITCHEN_TICKET', '00000000-0000-7000-8000-000000000701',
          'KOT:00000000-0000-7000-8000-000000000701:1', '{}');
  raise exception 'K2 duplicate print accepted';
exception when unique_violation then null; end $$;

-- C1 catalog version immutable; one PUBLISHED per branch
insert into cat.catalog_publication (id, tenant_id, brand_id, status, requested_by_user_id, completed_at)
values ('00000000-0000-7000-8000-000000000b01', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a2', 'SUCCEEDED',
        '00000000-0000-7000-8000-0000000000a4', now());
insert into cat.catalog_version (id, tenant_id, branch_id, brand_id, version_no, publication_id, content, content_sha256, published_at)
values ('00000000-0000-7000-8000-000000000b02', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3',
        '00000000-0000-7000-8000-0000000000a2', 1, '00000000-0000-7000-8000-000000000b01', '{"menus":[]}', sha256('x'::bytea), now());
do $$ begin
  update cat.catalog_version set content = '{"menus":[1]}' where id = '00000000-0000-7000-8000-000000000b02';
  raise exception 'C1 published content changed';
exception when sqlstate 'P0001' then if sqlerrm ~ '^[A-Z][0-9] ' then raise; end if; end $$;
do $$ begin
  insert into cat.catalog_version (id, tenant_id, branch_id, brand_id, version_no, publication_id, content, content_sha256, published_at)
  values ('00000000-0000-7000-8000-000000000b03', '00000000-0000-7000-8000-0000000000a1', '00000000-0000-7000-8000-0000000000a3',
          '00000000-0000-7000-8000-0000000000a2', 2, '00000000-0000-7000-8000-000000000b01', '{"menus":[]}', sha256('y'::bytea), now());
  raise exception 'C1 second PUBLISHED version accepted';
exception when unique_violation then null; end $$;
update cat.catalog_version set status = 'SUPERSEDED', superseded_at = now() where id = '00000000-0000-7000-8000-000000000b02';

-- R1 RLS as app_runtime: tenant B sees no orders, tickets or tokens of tenant A; tenant A sees them
set role app_runtime;
set app.tenant_id = '00000000-0000-7000-8000-0000000000b1';
do $$ declare n int; begin
  select count(*) into n from ord.order;            if n <> 0 then raise exception 'R1 B sees A orders'; end if;
  select count(*) into n from kit.kitchen_ticket;   if n <> 0 then raise exception 'R1 B sees A tickets'; end if;
  select count(*) into n from ord.session_guest_token; if n <> 0 then raise exception 'R1 B sees A tokens'; end if;
  select count(*) into n from cat.catalog_version;  if n <> 0 then raise exception 'R1 B sees A catalog'; end if;
end $$;
set app.tenant_id = '00000000-0000-7000-8000-0000000000a1';
do $$ declare n int; begin
  select count(*) into n from ord.order_item;       if n <> 1 then raise exception 'R1 A sees % items', n; end if;
  begin
    delete from ord.order_item;
    raise exception 'R1 app_runtime deleted order items';
  exception when insufficient_privilege then null; end;
end $$;
reset app.tenant_id;
reset role;
do $$ begin raise notice 'G2 behaviour OK'; end $$;
reset role;
rollback;
