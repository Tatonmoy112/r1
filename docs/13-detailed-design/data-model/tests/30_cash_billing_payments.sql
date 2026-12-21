-- 30_cash_billing_payments.sql — behaviour of csh, bil, pay, cus (one open shift/day, invoice numbering, payment state, append-only, RLS)
-- Runs inside one transaction that is rolled back, so its fixtures never leak into other test files.
-- Every check raises on failure. Run by tools/doc-qa/validate-sql.mjs after all sql/*.sql are loaded.
begin;
create schema t3;
create function t3.expect_fail(stmt text, label text) returns text language plpgsql as $$
begin
  -- Only rule violations count as the expected failure: integrity (23xxx), privilege/RLS (42501),
  -- raised by a trigger (P0001). A typo (undefined column, syntax) must fail the test, not pass it.
  begin execute stmt;
  exception when others then
    if sqlstate like '23%' or sqlstate in ('42501','P0001') then return label || ' => ' || sqlerrm; end if;
    raise exception 'WRONG FAILURE for "%": % (SQLSTATE %)', label, sqlerrm, sqlstate;
  end;
  raise exception 'EXPECTED FAILURE NOT RAISED: %', label;
end $$;
grant usage on schema t3 to app_runtime;

-- fixtures
insert into plt.tenant (id, slug, legal_name, trade_name) values ('00000000-0000-0000-0000-0000000000a1','acme','Acme Ltd','Acme');
insert into iam.app_user (id, tenant_id, email) values ('00000000-0000-0000-0000-0000000000b1','00000000-0000-0000-0000-0000000000a1','c@acme.test');
insert into iam.app_user (id, tenant_id, email) values ('00000000-0000-0000-0000-0000000000b2','00000000-0000-0000-0000-0000000000a1','m@acme.test');
insert into org.branch (id, tenant_id, code, name) values ('00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-0000000000a1','DHK1','{"en":"Dhaka 1"}');
insert into org.device (id, tenant_id, branch_id, name, role_mode, status, paired_at)
  values ('00000000-0000-0000-0000-0000000000d1','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','POS-1','POS','ACTIVE',now());

-- csh
insert into csh.register (id, tenant_id, branch_id, code, name, device_id, bound_at)
  values ('00000000-0000-0000-0000-000000000101','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','R1','Front','00000000-0000-0000-0000-0000000000d1',now());
select t3.expect_fail($$insert into csh.register (id, tenant_id, branch_id, code, name, device_id, bound_at)
  values ('00000000-0000-0000-0000-000000000102','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','R2','Bar','00000000-0000-0000-0000-0000000000d1',now())$$, 'device bound to two registers');
insert into csh.business_day (id, tenant_id, branch_id, business_date, opened_at, opened_by_user_id)
  values ('00000000-0000-0000-0000-000000000201','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','2027-01-10',now(),'00000000-0000-0000-0000-0000000000b2');
select t3.expect_fail($$insert into csh.business_day (id, tenant_id, branch_id, business_date, opened_at, opened_by_user_id)
  values ('00000000-0000-0000-0000-000000000202','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','2027-01-11',now(),'00000000-0000-0000-0000-0000000000b2')$$, 'two open business days');
insert into csh.shift (id, tenant_id, branch_id, register_id, business_day_id, cashier_user_id, opened_at, opened_device_id, opening_float_minor)
  values ('00000000-0000-0000-0000-000000000301','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-000000000101','00000000-0000-0000-0000-000000000201','00000000-0000-0000-0000-0000000000b1',now(),'00000000-0000-0000-0000-0000000000d1',500000);
select t3.expect_fail($$insert into csh.shift (id, tenant_id, branch_id, register_id, business_day_id, cashier_user_id, opened_at, opened_device_id, opening_float_minor)
  values ('00000000-0000-0000-0000-000000000302','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-000000000101','00000000-0000-0000-0000-000000000201','00000000-0000-0000-0000-0000000000b2',now(),'00000000-0000-0000-0000-0000000000d1',0)$$, 'two open shifts on one register');
insert into csh.cash_movement (id, tenant_id, branch_id, shift_id, register_id, business_day_id, kind, amount_minor, created_by_user_id, device_id, occurred_at)
  values ('00000000-0000-0000-0000-000000000401','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-000000000301','00000000-0000-0000-0000-000000000101','00000000-0000-0000-0000-000000000201','OPENING_FLOAT',500000,'00000000-0000-0000-0000-0000000000b1','00000000-0000-0000-0000-0000000000d1',now());
select t3.expect_fail($$insert into csh.cash_movement (id, tenant_id, branch_id, shift_id, register_id, business_day_id, kind, amount_minor, reason_code, created_by_user_id, device_id, occurred_at)
  values ('00000000-0000-0000-0000-000000000402','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-000000000301','00000000-0000-0000-0000-000000000101','00000000-0000-0000-0000-000000000201','PAID_OUT',5000,'ICE','00000000-0000-0000-0000-0000000000b1','00000000-0000-0000-0000-0000000000d1',now())$$, 'positive paid-out');
select t3.expect_fail($$insert into csh.cash_movement (id, tenant_id, branch_id, shift_id, register_id, business_day_id, kind, amount_minor, created_by_user_id, device_id, occurred_at)
  values ('00000000-0000-0000-0000-000000000403','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-000000000301','00000000-0000-0000-0000-000000000101','00000000-0000-0000-0000-000000000201','PAID_OUT',-5000,'00000000-0000-0000-0000-0000000000b1','00000000-0000-0000-0000-0000000000d1',now())$$, 'paid-out without reason');
insert into csh.cash_count (id, tenant_id, branch_id, shift_id, count_kind, count_method, cash_total_minor, counted_by_user_id, device_id, occurred_at)
  values ('00000000-0000-0000-0000-000000000501','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-000000000301','CLOSING','TOTAL',450000,'00000000-0000-0000-0000-0000000000b1','00000000-0000-0000-0000-0000000000d1',now());
select t3.expect_fail($$update csh.shift set status='CLOSED', closing_started_at=now(), closing_count_id='00000000-0000-0000-0000-000000000501',
  expected_cash_minor=500000, counted_cash_minor=450000, cash_variance_minor=-50000, variance_note='short', closed_at=now(), closed_by_user_id='00000000-0000-0000-0000-0000000000b1'
  where id='00000000-0000-0000-0000-000000000301'$$, 'close with variance above threshold and no approval');
update csh.shift set status='CLOSED', closing_started_at=now(), closing_count_id='00000000-0000-0000-0000-000000000501',
  expected_cash_minor=455000, counted_cash_minor=450000, cash_variance_minor=-5000, variance_note='short 50', closed_at=now(), closed_by_user_id='00000000-0000-0000-0000-0000000000b1'
  where id='00000000-0000-0000-0000-000000000301';
select t3.expect_fail($$update csh.cash_movement set amount_minor = 1 where id='00000000-0000-0000-0000-000000000401'$$, 'update append-only movement (superuser)');

-- bil
select t3.expect_fail($$insert into bil."check" (id, tenant_id, branch_id, business_day_id, order_id, subtotal_minor, total_minor)
  values ('00000000-0000-0000-0000-000000000601','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-000000000201',gen_random_uuid(),100000,99000)$$, 'check total inconsistent');
insert into bil."check" (id, tenant_id, branch_id, business_day_id, order_id, subtotal_minor, taxable_base_minor, vat_minor, tax_minor, total_minor)
  values ('00000000-0000-0000-0000-000000000601','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-000000000201',gen_random_uuid(),94500,94500,4725,4725,99225);
select t3.expect_fail($$update bil."check" set status='PAID', paid_minor=99000, paid_at=now(), paying_register_id='00000000-0000-0000-0000-000000000101' where id='00000000-0000-0000-0000-000000000601'$$, 'PAID without full payment');
update bil."check" set rounding_minor=-25, paid_minor=99200, status='PAID', paid_at=now(), paying_register_id='00000000-0000-0000-0000-000000000101' where id='00000000-0000-0000-0000-000000000601';
insert into bil.invoice_series (id, tenant_id, branch_id, document_type, issuer_kind, register_id, prefix)
  values ('00000000-0000-0000-0000-000000000701','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','INVOICE','REGISTER','00000000-0000-0000-0000-000000000101','DHK1-R1');
select t3.expect_fail($$insert into bil.invoice_series (id, tenant_id, branch_id, document_type, issuer_kind, register_id, prefix, sub_series)
  values ('00000000-0000-0000-0000-000000000702','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','INVOICE','REGISTER','00000000-0000-0000-0000-000000000101','DHK1-R1-S2',2)$$, 'second ACTIVE series on a register / sub-series without reason');
insert into bil.invoice (id, tenant_id, branch_id, check_id, business_day_id, series_id, register_id, seq, invoice_no, document_form, issued_at, issued_by_user_id, issued_device_id,
  connectivity_mode, template_code, template_version, supplier_legal_name, supplier_address, gross_minor, discount_minor, value_excl_vat_minor, vat_minor, sd_minor, total_incl_vat_minor, rounding_minor, payable_minor)
  values ('00000000-0000-0000-0000-000000000801','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-000000000601','00000000-0000-0000-0000-000000000201',
  '00000000-0000-0000-0000-000000000701','00000000-0000-0000-0000-000000000101',1,'DHK1-R1-000001','MUSHAK_6_3',now(),'00000000-0000-0000-0000-0000000000b1','00000000-0000-0000-0000-0000000000d1',
  'DEVICE_ONLY','MUSHAK_6_3',1,'Acme Ltd','Dhaka',94500,0,94500,4725,0,99225,-25,99200);
select t3.expect_fail($$insert into bil.invoice (id, tenant_id, branch_id, check_id, business_day_id, reissue_no, replaces_invoice_id, series_id, register_id, seq, invoice_no, document_form, issued_at, issued_by_user_id, issued_device_id,
  connectivity_mode, template_code, template_version, supplier_legal_name, supplier_address, gross_minor, discount_minor, value_excl_vat_minor, vat_minor, sd_minor, total_incl_vat_minor, rounding_minor, payable_minor)
  values (gen_random_uuid(),'00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-000000000601','00000000-0000-0000-0000-000000000201',1,'00000000-0000-0000-0000-000000000801',
  '00000000-0000-0000-0000-000000000701','00000000-0000-0000-0000-000000000101',1,'DHK1-R1-000001','MUSHAK_6_3',now(),'00000000-0000-0000-0000-0000000000b1','00000000-0000-0000-0000-0000000000d1',
  'ONLINE','MUSHAK_6_3',1,'Acme Ltd','Dhaka',94500,0,94500,4725,0,99225,-25,99200)$$, 'duplicate invoice number without conflict flag');
-- the same duplicate is accepted as a flagged fact
insert into bil.invoice (id, tenant_id, branch_id, check_id, business_day_id, reissue_no, replaces_invoice_id, series_id, register_id, seq, invoice_no, is_number_conflict, document_form, issued_at, issued_by_user_id, issued_device_id,
  connectivity_mode, template_code, template_version, supplier_legal_name, supplier_address, gross_minor, discount_minor, value_excl_vat_minor, vat_minor, sd_minor, total_incl_vat_minor, rounding_minor, payable_minor)
  values ('00000000-0000-0000-0000-000000000802','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-000000000601','00000000-0000-0000-0000-000000000201',1,'00000000-0000-0000-0000-000000000801',
  '00000000-0000-0000-0000-000000000701','00000000-0000-0000-0000-000000000101',1,'DHK1-R1-000001',true,'MUSHAK_6_3',now(),'00000000-0000-0000-0000-0000000000b1','00000000-0000-0000-0000-0000000000d1',
  'DEVICE_ONLY','MUSHAK_6_3',1,'Acme Ltd','Dhaka',94500,0,94500,4725,0,99225,-25,99200);
select t3.expect_fail($$insert into bil.invoice (id, tenant_id, branch_id, check_id, business_day_id, reissue_no, replaces_invoice_id, series_id, register_id, seq, invoice_no, document_form, issued_at, issued_by_user_id, issued_device_id,
  connectivity_mode, template_code, template_version, supplier_legal_name, supplier_address, gross_minor, discount_minor, value_excl_vat_minor, vat_minor, sd_minor, total_incl_vat_minor, rounding_minor, payable_minor, is_training)
  values (gen_random_uuid(),'00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-000000000601','00000000-0000-0000-0000-000000000201',2,'00000000-0000-0000-0000-000000000802',
  '00000000-0000-0000-0000-000000000701','00000000-0000-0000-0000-000000000101',2,'DHK1-R1-000002','MUSHAK_6_3',now(),'00000000-0000-0000-0000-0000000000b1','00000000-0000-0000-0000-0000000000d1',
  'ONLINE','MUSHAK_6_3',1,'Acme Ltd','Dhaka',94500,0,94500,4725,0,99225,-25,99200,true)$$, 'training invoice consuming a number');
select t3.expect_fail($$update bil.invoice set buyer_name='x' where id='00000000-0000-0000-0000-000000000801'$$, 'update issued invoice (superuser)');

-- pay
insert into pay.payment_method (id, tenant_id, code, method_type, display_name) values ('00000000-0000-0000-0000-000000000901','00000000-0000-0000-0000-0000000000a1','CASH','CASH','{"en":"Cash"}');
insert into pay.payment_method (id, tenant_id, code, method_type, provider, display_name, is_reference_required) values ('00000000-0000-0000-0000-000000000902','00000000-0000-0000-0000-0000000000a1','BKASH','MFS_MANUAL','BKASH','{"en":"bKash"}',true);
insert into pay.payment_method (id, tenant_id, code, method_type, display_name) values ('00000000-0000-0000-0000-000000000903','00000000-0000-0000-0000-0000000000a1','CARD','CARD_EXTERNAL','{"en":"Card"}');
insert into pay.payment (id, tenant_id, branch_id, business_day_id, check_id, command_id, payment_method_id, method_type, amount_minor, tendered_minor, change_minor, rounding_minor,
  shift_id, register_id, device_id, captured_by_user_id, connectivity_mode, occurred_at)
  values ('00000000-0000-0000-0000-000000001001','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-000000000201','00000000-0000-0000-0000-000000000601',
  gen_random_uuid(),'00000000-0000-0000-0000-000000000901','CASH',99200,100000,800,-25,'00000000-0000-0000-0000-000000000301','00000000-0000-0000-0000-000000000101','00000000-0000-0000-0000-0000000000d1','00000000-0000-0000-0000-0000000000b1','ONLINE',now());
insert into pay.payment_status_event (id, tenant_id, payment_id, seq, to_status, source, occurred_at)
  values (gen_random_uuid(),'00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-000000001001',1,'CAPTURED','DEVICE',now());
select t3.expect_fail($$insert into pay.payment_status_event (id, tenant_id, payment_id, seq, from_status, to_status, source, occurred_at)
  values (gen_random_uuid(),'00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-000000001001',2,'CAPTURED','PENDING','SERVER',now())$$, 'illegal payment transition');
select t3.expect_fail($$insert into pay.payment_status_event (id, tenant_id, payment_id, seq, from_status, to_status, source, occurred_at)
  values (gen_random_uuid(),'00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-000000001001',2,'CAPTURED','VOIDED','DEVICE',now())$$, 'void without reason/shift');
select t3.expect_fail($$insert into pay.payment (id, tenant_id, branch_id, business_day_id, check_id, command_id, payment_method_id, method_type, amount_minor, card_last4, approval_code,
  device_id, captured_by_user_id, connectivity_mode, occurred_at)
  values (gen_random_uuid(),'00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-000000000201','00000000-0000-0000-0000-000000000601',
  gen_random_uuid(),'00000000-0000-0000-0000-000000000903','CARD_EXTERNAL',1000,'1111','4111111111111111','00000000-0000-0000-0000-0000000000d1','00000000-0000-0000-0000-0000000000b1','ONLINE',now())$$, 'PAN in approval code');
select t3.expect_fail($$insert into pay.payment (id, tenant_id, branch_id, business_day_id, check_id, command_id, payment_method_id, method_type, amount_minor,
  device_id, captured_by_user_id, connectivity_mode, occurred_at)
  values (gen_random_uuid(),'00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-000000000201','00000000-0000-0000-0000-000000000601',
  gen_random_uuid(),'00000000-0000-0000-0000-000000000903','CARD_EXTERNAL',1000,'00000000-0000-0000-0000-0000000000d1','00000000-0000-0000-0000-0000000000b1','LAN_ONLY',now())$$, 'offline card without verification flag');
insert into pay.payment (id, tenant_id, branch_id, business_day_id, check_id, command_id, payment_method_id, method_type, provider, provider_txn_id, amount_minor,
  device_id, captured_by_user_id, connectivity_mode, is_verification_required, occurred_at)
  values (gen_random_uuid(),'00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-000000000201','00000000-0000-0000-0000-000000000601',
  gen_random_uuid(),'00000000-0000-0000-0000-000000000902','MFS_MANUAL','BKASH','8N7A6B5C4D',1000,'00000000-0000-0000-0000-0000000000d1','00000000-0000-0000-0000-0000000000b1','DEVICE_ONLY',true,now());
select t3.expect_fail($$insert into pay.payment (id, tenant_id, branch_id, business_day_id, check_id, command_id, payment_method_id, method_type, provider, provider_txn_id, amount_minor,
  device_id, captured_by_user_id, connectivity_mode, is_verification_required, occurred_at)
  values (gen_random_uuid(),'00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-000000000201','00000000-0000-0000-0000-000000000601',
  gen_random_uuid(),'00000000-0000-0000-0000-000000000902','MFS_MANUAL','BKASH','8N7A6B5C4D',1000,'00000000-0000-0000-0000-0000000000d1','00000000-0000-0000-0000-0000000000b1','ONLINE',true,now())$$, 'duplicate MFS TrxID');
insert into pay.refund (id, tenant_id, branch_id, business_day_id, check_id, invoice_id, command_id, refund_kind, destination, amount_minor, reason_code, requested_by_user_id, connectivity_mode, occurred_at)
  values ('00000000-0000-0000-0000-000000001101','00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000c1','00000000-0000-0000-0000-000000000201','00000000-0000-0000-0000-000000000601',
  '00000000-0000-0000-0000-000000000801',gen_random_uuid(),'PARTIAL','CASH',25000,'COMPLAINT','00000000-0000-0000-0000-0000000000b1','LAN_ONLY',now());
insert into pay.refund_status_event (id, tenant_id, refund_id, seq, to_status, connectivity_mode, occurred_at)
  values (gen_random_uuid(),'00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-000000001101',1,'REQUESTED','LAN_ONLY',now());
select t3.expect_fail($$insert into pay.refund_status_event (id, tenant_id, refund_id, seq, from_status, to_status, is_auto_approved, connectivity_mode, occurred_at)
  values (gen_random_uuid(),'00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-000000001101',2,'REQUESTED','APPROVED',true,'LAN_ONLY',now())$$, 'refund approved offline');
select t3.expect_fail($$insert into pay.refund_status_event (id, tenant_id, refund_id, seq, from_status, to_status, connectivity_mode, occurred_at)
  values (gen_random_uuid(),'00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-000000001101',2,'REQUESTED','COMPLETED','ONLINE',now())$$, 'refund completed without approval');

-- cus
insert into cus.customer_profile (id, tenant_id, phone_e164) values ('00000000-0000-0000-0000-000000001201','00000000-0000-0000-0000-0000000000a1','+8801712345678');
select t3.expect_fail($$insert into cus.customer_profile (id, tenant_id, phone_e164) values (gen_random_uuid(),'00000000-0000-0000-0000-0000000000a1','+8801712345678')$$, 'duplicate phone');
select t3.expect_fail($$update cus.customer_profile set status='ANONYMIZED', anonymized_at=now() where id='00000000-0000-0000-0000-000000001201'$$, 'anonymize keeping phone');
update cus.customer_profile set status='ANONYMIZED', anonymized_at=now(), phone_e164=null where id='00000000-0000-0000-0000-000000001201';

-- app_runtime: RLS + append-only grants
set role app_runtime;
select set_config('app.tenant_id','00000000-0000-0000-0000-0000000000a1', false);
do $$ begin
  if (select count(*) from bil.invoice) <> 2 then raise exception 'runtime should see 2 invoices'; end if;
end $$;
grant usage on schema t3 to app_runtime;
select t3.expect_fail($$update pay.payment set amount_minor = 1$$, 'runtime update payment');
select t3.expect_fail($$delete from bil."check"$$, 'runtime delete check');
select set_config('app.tenant_id','00000000-0000-0000-0000-0000000000ff', false);
do $$ begin
  if (select count(*) from bil.invoice) <> 0 or (select count(*) from csh.shift) <> 0 then raise exception 'cross-tenant rows visible'; end if;
end $$;
grant usage on schema t3 to app_runtime;
reset role;
select 'G3 behaviour OK' as result;
reset role;
rollback;
