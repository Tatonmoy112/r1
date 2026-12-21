# Index Plan (generated)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, D-02) · **Generated** from the DDL in [sql/](sql/) by `tools/doc-qa/gen-data-dictionary.mjs`. Do not edit by hand. Why each index exists is in the context document's §6 (e.g. [ord.md](ord.md#6-indexes-retention-and-partitioning)).

## 1. Principles

1. **Tenant first.** Every lookup index on a tenant table starts with `tenant_id` (and `branch_id` where queries are branch-scoped), so RLS filters and index range scans line up.
2. **Uniqueness is scoped.** Business keys are unique per tenant or per branch (`uq_<table>_<what>`), never globally, except hashed secrets (tokens, pairing codes), which are globally unique.
3. **Partial indexes for live work queues** (open shifts, open checks, pending print jobs, unsynced items) keep hot indexes small: `WHERE status IN (…)` or `WHERE closed_at IS NULL`.
4. **Business invariants as partial unique indexes** where possible: one open shift per register, one open business day per branch, one active invoice series per register, one live pairing code per device.
5. **Composite tenant FKs** `(tenant_id, x_id)` are backed by an index whose leading columns are the FK columns. Section 4 lists the FKs without one, each to be confirmed as low-volume or added during Phase 3 load tests.
6. **No speculative indexes.** Reporting reads come from `rpt` projections, not from operational tables. New indexes are added from measured query plans (NFR-PERF), not guesses.

## 2. Summary

| Schema | Tables | Indexes | Unique (incl. PK) | Partial |
|---|---|---|---|---|
| `aud` | 4 | 16 | 7 | 3 |
| `bil` | 12 | 48 | 35 | 19 |
| `cat` | 19 | 58 | 43 | 21 |
| `cfg` | 9 | 24 | 21 | 4 |
| `core` | 4 | 8 | 4 | 1 |
| `csh` | 9 | 34 | 28 | 8 |
| `cus` | 3 | 7 | 5 | 2 |
| `iam` | 20 | 50 | 42 | 13 |
| `intg` | 3 | 10 | 9 | 2 |
| `kit` | 5 | 27 | 17 | 7 |
| `ntf` | 3 | 13 | 9 | 4 |
| `ord` | 11 | 47 | 28 | 23 |
| `org` | 19 | 54 | 50 | 8 |
| `pay` | 9 | 31 | 21 | 5 |
| `plt` | 13 | 29 | 26 | 5 |
| `prc` | 11 | 31 | 26 | 5 |
| `rpt` | 14 | 27 | 16 | 0 |
| `syn` | 10 | 27 | 20 | 5 |
| **Total** | **178** | **541** | **407** | **135** |

## 3. Indexes by table

Primary keys are omitted.

### Schema `aud`

| Table | Index | Kind | Columns | Condition |
|---|---|---|---|---|
| `audit_entry` | `ix_audit_entry_action` | index | tenant_id, action, occurred_at DESC |  |
| `audit_entry` | `ix_audit_entry_actor` | index | tenant_id, actor_user_id, occurred_at DESC) | `(actor_user_id IS NOT NULL)` |
| `audit_entry` | `ix_audit_entry_branch_time` | index | tenant_id, branch_id, occurred_at DESC |  |
| `audit_entry` | `ix_audit_entry_resource` | index | tenant_id, resource_type, resource_id) | `(resource_id IS NOT NULL)` |
| `audit_entry` | `ix_audit_entry_support` | index | tenant_id, support_grant_id, occurred_at DESC) | `(support_grant_id IS NOT NULL)` |
| `audit_entry` | `ix_audit_entry_tenant_time` | index | tenant_id, occurred_at DESC |  |
| `audit_export` | `ix_audit_export_tenant` | index | tenant_id, requested_at DESC |  |
| `audit_export` | `uq_audit_export_tenant_id` | unique | tenant_id, id |  |
| `platform_audit_entry` | `ix_platform_audit_entry_actor` | index | actor_platform_user_id, occurred_at DESC |  |
| `platform_audit_entry` | `ix_platform_audit_entry_time` | index | occurred_at DESC |  |
| `reason_code` | `uq_reason_code_code` | unique | tenant_id, action_type, code |  |
| `reason_code` | `uq_reason_code_tenant_id` | unique | tenant_id, id |  |

### Schema `bil`

| Table | Index | Kind | Columns | Condition |
|---|---|---|---|---|
| `check` | `ix_check_business_day` | index | tenant_id, business_day_id |  |
| `check` | `ix_check_open` | index | tenant_id, branch_id, status) | `(status = ANY (ARRAY['OPEN'::text, 'PARTIALLY_PAID'::text]))` |
| `check` | `ix_check_order` | index | tenant_id, order_id) | `(order_id IS NOT NULL)` |
| `check` | `ix_check_session` | index | tenant_id, dining_session_id) | `(dining_session_id IS NOT NULL)` |
| `check` | `uq_check_branch_id` | unique | tenant_id, branch_id, id |  |
| `check` | `uq_check_tenant_id` | unique | tenant_id, id |  |
| `check_charge` | `ix_check_charge_check` | index | tenant_id, check_id) | `(released_at IS NULL)` |
| `check_charge` | `uq_check_charge_tenant_id` | unique | tenant_id, id |  |
| `check_discount` | `ix_check_discount_check` | index | tenant_id, check_id) | `(released_at IS NULL)` |
| `check_line` | `ix_check_line_check` | index | tenant_id, check_id) | `(released_at IS NULL)` |
| `check_line` | `ix_check_line_order_item` | index | tenant_id, order_item_id) | `(released_at IS NULL)` |
| `check_line` | `uq_check_line_item_active` | unique | tenant_id, check_id, order_item_id) | `(released_at IS NULL)` |
| `check_line` | `uq_check_line_tenant_id` | unique | tenant_id, id |  |
| `credit_note` | `ix_credit_note_business_day` | index | tenant_id, business_day_id) | `(NOT is_training)` |
| `credit_note` | `ix_credit_note_invoice` | index | tenant_id, invoice_id |  |
| `credit_note` | `uq_credit_note_no` | unique | tenant_id, credit_note_no) | `(credit_note_no IS NOT NULL)` |
| `credit_note` | `uq_credit_note_refund` | unique | tenant_id, refund_id) | `(refund_id IS NOT NULL)` |
| `credit_note` | `uq_credit_note_series_seq` | unique | tenant_id, series_id, seq) | `(seq IS NOT NULL)` |
| `credit_note` | `uq_credit_note_tenant_id` | unique | tenant_id, id |  |
| `credit_note_line` | `uq_credit_note_line_no` | unique | tenant_id, credit_note_id, line_no |  |
| `invoice` | `ix_invoice_branch_issued` | index | tenant_id, branch_id, issued_at |  |
| `invoice` | `ix_invoice_business_day` | index | tenant_id, business_day_id) | `(NOT is_training)` |
| `invoice` | `uq_invoice_check_reissue` | unique | tenant_id, check_id, reissue_no |  |
| `invoice` | `uq_invoice_no` | unique | tenant_id, invoice_no) | `((invoice_no IS NOT NULL) AND (NOT is_number_conflict))` |
| `invoice` | `uq_invoice_replaces` | unique | tenant_id, replaces_invoice_id) | `(replaces_invoice_id IS NOT NULL)` |
| `invoice` | `uq_invoice_series_seq` | unique | tenant_id, series_id, seq) | `((seq IS NOT NULL) AND (NOT is_number_conflict))` |
| `invoice` | `uq_invoice_tenant_id` | unique | tenant_id, id |  |
| `invoice_line` | `uq_invoice_line_no` | unique | tenant_id, invoice_id, line_no |  |
| `invoice_line` | `uq_invoice_line_tenant_id` | unique | tenant_id, id |  |
| `invoice_number_exception` | `ix_invoice_number_exception_open` | index | tenant_id, branch_id) | `(status = 'OPEN'::text)` |
| `invoice_series` | `uq_invoice_series_branch_active` | unique | tenant_id, branch_id, document_type, issuer_kind) | `((status = 'ACTIVE'::text) AND (register_id IS NULL))` |
| `invoice_series` | `uq_invoice_series_branch_id` | unique | tenant_id, branch_id, id |  |
| `invoice_series` | `uq_invoice_series_number_space` | unique | tenant_id, prefix, sub_series, COALESCE(period_label, ''::text) |  |
| `invoice_series` | `uq_invoice_series_register_active` | unique | tenant_id, register_id, document_type) | `((status = 'ACTIVE'::text) AND (register_id IS NOT NULL))` |
| `invoice_series` | `uq_invoice_series_tenant_id` | unique | tenant_id, id |  |
| `receipt_print_log` | `uq_receipt_print_log_copy` | unique | tenant_id, document_type, COALESCE(invoice_id, credit_note_id, payment_id, check_id), copy_no |  |

### Schema `cat`

| Table | Index | Kind | Columns | Condition |
|---|---|---|---|---|
| `availability_rule` | `ix_availability_rule_product` | index | tenant_id, product_id) | `(removed_at IS NULL)` |
| `catalog_publication` | `ix_catalog_publication_scheduled` | index | scheduled_for) | `(status = 'SCHEDULED'::text)` |
| `catalog_publication` | `uq_catalog_publication_tenant_id` | unique | tenant_id, id |  |
| `catalog_version` | `uq_catalog_version_no` | unique | tenant_id, branch_id, version_no |  |
| `catalog_version` | `uq_catalog_version_published` | unique | tenant_id, branch_id) | `(status = 'PUBLISHED'::text)` |
| `catalog_version` | `uq_catalog_version_tenant_id` | unique | tenant_id, id |  |
| `category` | `ix_category_brand` | index | tenant_id, brand_id, sort_order) | `(archived_at IS NULL)` |
| `category` | `uq_category_tenant_id` | unique | tenant_id, id |  |
| `course` | `uq_course_code` | unique | tenant_id, code |  |
| `course` | `uq_course_fire_order` | unique | tenant_id, fire_order) | `(archived_at IS NULL)` |
| `course` | `uq_course_tenant_id` | unique | tenant_id, id |  |
| `menu` | `ix_menu_brand` | index | tenant_id, brand_id) | `(archived_at IS NULL)` |
| `menu` | `uq_menu_tenant_id` | unique | tenant_id, id |  |
| `menu_branch` | `ix_menu_branch_branch` | index | tenant_id, branch_id |  |
| `menu_category` | `ix_menu_category_category` | index | tenant_id, category_id |  |
| `modifier` | `ix_modifier_group` | index | tenant_id, modifier_group_id) | `(archived_at IS NULL)` |
| `modifier` | `uq_modifier_tenant_id` | unique | tenant_id, id |  |
| `modifier_group` | `uq_modifier_group_tenant_id` | unique | tenant_id, id |  |
| `product` | `ix_product_category` | index | tenant_id, category_id) | `(archived_at IS NULL)` |
| `product` | `uq_product_sku` | unique | tenant_id, brand_id, lower(sku)) | `(archived_at IS NULL)` |
| `product` | `uq_product_tenant_id` | unique | tenant_id, id |  |
| `product_component_route` | `uq_product_component_route_type` | unique | tenant_id, product_id, station_type_id |  |
| `product_modifier_group` | `ix_product_modifier_group_group` | index | tenant_id, modifier_group_id |  |
| `product_tag` | `ix_product_tag_tag` | index | tenant_id, tag_id |  |
| `schedule_window` | `ix_schedule_window_category` | index | tenant_id, category_id) | `((category_id IS NOT NULL) AND (removed_at IS NULL))` |
| `schedule_window` | `ix_schedule_window_menu` | index | tenant_id, menu_id) | `((menu_id IS NOT NULL) AND (removed_at IS NULL))` |
| `schedule_window` | `ix_schedule_window_product` | index | tenant_id, product_id) | `((product_id IS NOT NULL) AND (removed_at IS NULL))` |
| `sold_out_state` | `ix_sold_out_state_active` | index | tenant_id, branch_id | `is_sold_out` |
| `sold_out_state` | `uq_sold_out_state_modifier` | unique | tenant_id, branch_id, modifier_id) | `(modifier_id IS NOT NULL)` |
| `sold_out_state` | `uq_sold_out_state_product` | unique | tenant_id, branch_id, product_id) | `(product_id IS NOT NULL)` |
| `sold_out_state` | `uq_sold_out_state_variant` | unique | tenant_id, branch_id, variant_id) | `(variant_id IS NOT NULL)` |
| `station_routing` | `uq_station_routing_category` | unique | tenant_id, branch_id, category_id) | `((target_kind = 'CATEGORY'::text) AND (removed_at IS NULL))` |
| `station_routing` | `uq_station_routing_default` | unique | tenant_id, branch_id) | `((target_kind = 'BRANCH_DEFAULT'::text) AND (removed_at IS NULL))` |
| `station_routing` | `uq_station_routing_product` | unique | tenant_id, branch_id, product_id) | `((target_kind = 'PRODUCT'::text) AND (removed_at IS NULL))` |
| `tag` | `uq_tag_code` | unique | tenant_id, kind, code |  |
| `tag` | `uq_tag_tenant_id` | unique | tenant_id, id |  |
| `variant` | `ix_variant_product` | index | tenant_id, product_id) | `(archived_at IS NULL)` |
| `variant` | `uq_variant_default` | unique | tenant_id, product_id) | `(is_default AND (archived_at IS NULL))` |
| `variant` | `uq_variant_tenant_id` | unique | tenant_id, id |  |

### Schema `cfg`

| Table | Index | Kind | Columns | Condition |
|---|---|---|---|---|
| `business_template` | `uq_business_template_published` | unique | code) | `(status = 'PUBLISHED'::text)` |
| `business_template` | `uq_business_template_version` | unique | code, version_no |  |
| `dependency_check` | `ix_dependency_check_branch` | index | tenant_id, branch_id, trigger_kind, evaluated_at DESC |  |
| `dependency_check` | `uq_dependency_check_tenant_id` | unique | tenant_id, id |  |
| `document_template` | `uq_document_template_active` | unique | tenant_id, COALESCE(branch_id, '00000000-0000-0000-0000-000000000000'::uuid), kind) | `(is_active AND (archived_at IS NULL))` |
| `document_template` | `uq_document_template_tenant_id` | unique | tenant_id, id |  |
| `drain_operation` | `uq_drain_operation_active` | unique | tenant_id, COALESCE(branch_id, '00000000-0000-0000-0000-000000000000'::uuid), setting_key) | `(status = 'DRAINING'::text)` |
| `drain_operation` | `uq_drain_operation_tenant_id` | unique | tenant_id, id |  |
| `platform_setting_value` | `uq_platform_setting_value_revision` | unique | setting_key, level, COALESCE(plan_version_id, '00000000-0000-0000-0000-000000000000'::uuid), revision_no |  |
| `setting_definition` | `uq_setting_definition_key` | unique | key |  |
| `setting_value` | `ix_setting_value_branch` | index | tenant_id, branch_id, setting_key) | `(branch_id IS NOT NULL)` |
| `setting_value` | `ix_setting_value_config_version` | index | tenant_id, config_version_no |  |
| `setting_value` | `uq_setting_value_revision` | unique | tenant_id, setting_key, level, COALESCE(brand_id, '00000000-0000-0000-0000-000000000000'::uuid), COALESCE(branch_id, '00000000-0000-0000-0000-000000000000'::uuid), COALESCE((channel)::text, ''::text), COALESCE(device_id, '00000000-0000-0000-0000-000000000000'::uuid), revision_no |  |
| `setting_value` | `uq_setting_value_tenant_id` | unique | tenant_id, id |  |
| `template_application` | `uq_template_application_tenant_id` | unique | tenant_id, id |  |

### Schema `core`

| Table | Index | Kind | Columns | Condition |
|---|---|---|---|---|
| `consumer_inbox` | `ix_consumer_inbox_processed` | index | processed_at |  |
| `idempotency_record` | `ix_idempotency_record_expires` | index | expires_at |  |
| `outbox_event` | `ix_outbox_event_aggregate` | index | aggregate_type, aggregate_id, aggregate_version |  |
| `outbox_event` | `ix_outbox_event_pending` | index | created_at) | `(published_at IS NULL)` |

### Schema `csh`

| Table | Index | Kind | Columns | Condition |
|---|---|---|---|---|
| `business_day` | `ix_business_day_branch_date` | index | tenant_id, branch_id, business_date DESC |  |
| `business_day` | `uq_business_day_branch_id` | unique | tenant_id, branch_id, id |  |
| `business_day` | `uq_business_day_current` | unique | tenant_id, branch_id) | `(status <> 'CLOSED'::text)` |
| `business_day` | `uq_business_day_date` | unique | tenant_id, branch_id, business_date) | `(NOT is_training)` |
| `business_day` | `uq_business_day_tenant_id` | unique | tenant_id, id |  |
| `business_day_carry_over` | `uq_business_day_carry_over_order` | unique | tenant_id, business_day_id, order_id |  |
| `cash_count` | `ix_cash_count_shift` | index | tenant_id, shift_id, occurred_at |  |
| `cash_count` | `uq_cash_count_tenant_id` | unique | tenant_id, id |  |
| `cash_movement` | `ix_cash_movement_day_kind` | index | tenant_id, business_day_id, kind |  |
| `cash_movement` | `ix_cash_movement_shift` | index | tenant_id, shift_id, occurred_at |  |
| `cash_movement` | `uq_cash_movement_payment` | unique | tenant_id, payment_id, kind) | `(payment_id IS NOT NULL)` |
| `cash_movement` | `uq_cash_movement_refund` | unique | tenant_id, refund_id) | `(refund_id IS NOT NULL)` |
| `cash_movement` | `uq_cash_movement_reverses` | unique | tenant_id, reverses_movement_id) | `(reverses_movement_id IS NOT NULL)` |
| `cash_movement` | `uq_cash_movement_tenant_id` | unique | tenant_id, id |  |
| `register` | `uq_register_branch_id` | unique | tenant_id, branch_id, id |  |
| `register` | `uq_register_code` | unique | tenant_id, branch_id, code |  |
| `register` | `uq_register_device` | unique | tenant_id, device_id) | `(device_id IS NOT NULL)` |
| `register` | `uq_register_tenant_id` | unique | tenant_id, id |  |
| `shift` | `ix_shift_business_day` | index | tenant_id, business_day_id, status |  |
| `shift` | `ix_shift_cashier` | index | tenant_id, cashier_user_id, opened_at DESC |  |
| `shift` | `uq_shift_branch_id` | unique | tenant_id, branch_id, id |  |
| `shift` | `uq_shift_register_open` | unique | tenant_id, register_id) | `(status <> 'CLOSED'::text)` |
| `shift` | `uq_shift_tenant_id` | unique | tenant_id, id |  |
| `z_report` | `uq_z_report_no` | unique | tenant_id, register_id, z_no) | `(z_no IS NOT NULL)` |
| `z_report` | `uq_z_report_shift` | unique | tenant_id, shift_id |  |

### Schema `cus`

| Table | Index | Kind | Columns | Condition |
|---|---|---|---|---|
| `consent` | `ix_consent_customer` | index | tenant_id, customer_id, purpose, occurred_at DESC |  |
| `customer_profile` | `uq_customer_profile_phone` | unique | tenant_id, phone_e164) | `(status = 'ACTIVE'::text)` |
| `customer_profile` | `uq_customer_profile_tenant_id` | unique | tenant_id, id |  |
| `data_subject_request` | `ix_data_subject_request_open` | index | tenant_id, due_at) | `(status <> ALL (ARRAY['COMPLETED'::text, 'REJECTED'::text]))` |

### Schema `iam`

| Table | Index | Kind | Columns | Condition |
|---|---|---|---|---|
| `app_user` | `uq_app_user_email` | unique | tenant_id, lower(email)) | `(email IS NOT NULL)` |
| `app_user` | `uq_app_user_owner` | unique | tenant_id | `is_tenant_owner` |
| `app_user` | `uq_app_user_phone` | unique | tenant_id, phone) | `(phone IS NOT NULL)` |
| `app_user` | `uq_app_user_tenant_id` | unique | tenant_id, id |  |
| `approval` | `ix_approval_approver` | index | tenant_id, approver_user_id, occurred_at |  |
| `approval` | `ix_approval_self` | index | tenant_id, occurred_at | `is_self_approved` |
| `approval` | `uq_approval_command` | unique | tenant_id, command_id |  |
| `approval` | `uq_approval_tenant_id` | unique | tenant_id, id |  |
| `device_user_session` | `ix_device_user_session_open` | index | tenant_id, device_id) | `(ended_at IS NULL)` |
| `device_user_session` | `ix_device_user_session_user` | index | tenant_id, user_id) | `(ended_at IS NULL)` |
| `device_user_session` | `uq_device_user_session_tenant_id` | unique | tenant_id, id |  |
| `mfa_factor` | `uq_mfa_factor_active` | unique | tenant_id, user_id) | `(status = 'ACTIVE'::text)` |
| `mfa_factor` | `uq_mfa_factor_tenant_id` | unique | tenant_id, id |  |
| `mfa_recovery_code` | `ix_mfa_recovery_code_user` | index | tenant_id, user_id) | `((used_at IS NULL) AND (revoked_at IS NULL))` |
| `permission` | `uq_permission_code` | unique | code |  |
| `role` | `uq_role_code` | unique | tenant_id, code |  |
| `role` | `uq_role_owner` | unique | tenant_id | `is_owner_role` |
| `role` | `uq_role_tenant_id` | unique | tenant_id, id |  |
| `role_assignment` | `ix_role_assignment_user` | index | tenant_id, user_id) | `(revoked_at IS NULL)` |
| `role_assignment` | `uq_role_assignment_live` | unique | tenant_id, user_id, role_id, scope_type, COALESCE(brand_id, '00000000-0000-0000-0000-000000000000'::uuid)) | `(revoked_at IS NULL)` |
| `role_assignment` | `uq_role_assignment_tenant_id` | unique | tenant_id, id |  |
| `role_template` | `uq_role_template_code` | unique | code |  |
| `role_template` | `uq_role_template_owner` | unique | is_owner | `is_owner` |
| `staff_branch_assignment` | `ix_staff_branch_assignment_branch` | index | tenant_id, branch_id |  |
| `staff_profile` | `uq_staff_profile_employee_code` | unique | tenant_id, employee_code |  |
| `staff_profile` | `uq_staff_profile_tenant_id` | unique | tenant_id, id |  |
| `staff_profile` | `uq_staff_profile_user` | unique | tenant_id, user_id |  |
| `staff_session` | `ix_staff_session_user` | index | tenant_id, user_id) | `(revoked_at IS NULL)` |
| `staff_session` | `uq_staff_session_token` | unique | token_hash |  |
| `user_action_token` | `uq_user_action_token_hash` | unique | token_hash |  |

### Schema `intg`

| Table | Index | Kind | Columns | Condition |
|---|---|---|---|---|
| `fiscal_device_port` | `uq_fiscal_device_port_branch` | unique | tenant_id, branch_id |  |
| `fiscal_device_port` | `uq_fiscal_device_port_tenant_id` | unique | tenant_id, id |  |
| `integration_account` | `uq_integration_account_merchant` | unique | provider, mode, merchant_ref) | `((merchant_ref IS NOT NULL) AND (archived_at IS NULL))` |
| `integration_account` | `uq_integration_account_tenant_id` | unique | tenant_id, id |  |
| `webhook_inbox` | `ix_webhook_inbox_pending` | index | tenant_id, received_at) | `(status = ANY (ARRAY['RECEIVED'::text, 'FAILED'::text]))` |
| `webhook_inbox` | `uq_webhook_inbox_dedupe` | unique | tenant_id, integration_account_id, provider_event_id |  |
| `webhook_inbox` | `uq_webhook_inbox_tenant_id` | unique | tenant_id, id |  |

### Schema `kit`

| Table | Index | Kind | Columns | Condition |
|---|---|---|---|---|
| `kitchen_ticket` | `ix_kitchen_ticket_order` | index | tenant_id, order_id |  |
| `kitchen_ticket` | `ix_kitchen_ticket_queue` | index | tenant_id, station_id, priority, fired_at) | `(status = ANY (ARRAY['NEW'::text, 'IN_PROGRESS'::text, 'RECALLED'::text]))` |
| `kitchen_ticket` | `ix_kitchen_ticket_recent_done` | index | tenant_id, station_id, done_at) | `(status = 'DONE'::text)` |
| `kitchen_ticket` | `ix_kitchen_ticket_session` | index | tenant_id, dining_session_id) | `((dining_session_id IS NOT NULL) AND (status <> 'CANCELLED'::text))` |
| `kitchen_ticket` | `uq_kitchen_ticket_branch_id` | unique | tenant_id, branch_id, id |  |
| `kitchen_ticket` | `uq_kitchen_ticket_fire_key` | unique | tenant_id, order_id, fire_no, station_id |  |
| `kitchen_ticket` | `uq_kitchen_ticket_tenant_id` | unique | tenant_id, id |  |
| `pickup_task` | `ix_pickup_task_queue` | index | tenant_id, branch_id, status, promised_at) | `(status = ANY (ARRAY['PENDING'::text, 'READY'::text]))` |
| `pickup_task` | `uq_pickup_task_order` | unique | tenant_id, order_id |  |
| `pickup_task` | `uq_pickup_task_tenant_id` | unique | tenant_id, id |  |
| `pickup_task` | `uq_pickup_task_token` | unique | tenant_id, branch_id, business_day_id, pickup_token |  |
| `print_job` | `ix_print_job_queue` | index | tenant_id, branch_id, created_at) | `(status = ANY (ARRAY['QUEUED'::text, 'SENT'::text, 'FAILED'::text]))` |
| `print_job` | `ix_print_job_source` | index | tenant_id, source_type, source_id |  |
| `print_job` | `uq_print_job_branch_id` | unique | tenant_id, branch_id, id |  |
| `print_job` | `uq_print_job_dedupe` | unique | tenant_id, dedupe_key |  |
| `print_job` | `uq_print_job_tenant_id` | unique | tenant_id, id |  |
| `ticket_event` | `ix_ticket_event_ticket` | index | tenant_id, ticket_id, created_at |  |
| `ticket_item` | `ix_ticket_item_order_item` | index | tenant_id, order_item_id |  |
| `ticket_item` | `ix_ticket_item_unacked` | index | tenant_id, ticket_id) | `(requires_ack AND (acknowledged_at IS NULL))` |
| `ticket_item` | `uq_ticket_item_branch_id` | unique | tenant_id, branch_id, id |  |
| `ticket_item` | `uq_ticket_item_line` | unique | tenant_id, ticket_id, order_item_id, component_key) | `(NOT is_change)` |
| `ticket_item` | `uq_ticket_item_tenant_id` | unique | tenant_id, id |  |

### Schema `ntf`

| Table | Index | Kind | Columns | Condition |
|---|---|---|---|---|
| `notification` | `ix_notification_branch_time` | index | tenant_id, branch_id, created_at DESC |  |
| `notification` | `ix_notification_escalation` | index | escalates_at) | `(escalates_at IS NOT NULL)` |
| `notification` | `uq_notification_dedupe` | unique | tenant_id, dedupe_key |  |
| `notification` | `uq_notification_tenant_id` | unique | tenant_id, id |  |
| `notification_recipient` | `ix_notification_recipient_inbox` | index | tenant_id, recipient_user_id, state) | `(state = ANY (ARRAY['PENDING'::text, 'DELIVERED'::text]))` |
| `notification_recipient` | `ix_notification_recipient_version` | index | tenant_id, inbox_version |  |
| `notification_recipient` | `uq_notification_recipient_device` | unique | tenant_id, notification_id, recipient_device_id) | `(recipient_device_id IS NOT NULL)` |
| `notification_recipient` | `uq_notification_recipient_tenant_id` | unique | tenant_id, id |  |
| `notification_recipient` | `uq_notification_recipient_user` | unique | tenant_id, notification_id, recipient_user_id) | `(recipient_user_id IS NOT NULL)` |
| `notification_type` | `uq_notification_type_code` | unique | code |  |

### Schema `ord`

| Table | Index | Kind | Columns | Condition |
|---|---|---|---|---|
| `dining_session` | `ix_dining_session_day` | index | tenant_id, branch_id, business_day_id |  |
| `dining_session` | `ix_dining_session_live` | index | tenant_id, branch_id, status) | `(status = ANY (ARRAY['OPEN'::text, 'BILL_REQUESTED'::text, 'SETTLED'::text]))` |
| `dining_session` | `ix_dining_session_waiter` | index | tenant_id, waiter_user_id) | `(status = ANY (ARRAY['OPEN'::text, 'BILL_REQUESTED'::text, 'SETTLED'::text]))` |
| `dining_session` | `uq_dining_session_branch_id` | unique | tenant_id, branch_id, id |  |
| `dining_session` | `uq_dining_session_tenant_id` | unique | tenant_id, id |  |
| `order` | `ix_order_awaiting_acceptance` | index | tenant_id, branch_id, submitted_at) | `(status = 'SUBMITTED'::text)` |
| `order` | `ix_order_customer` | index | tenant_id, customer_id, created_at) | `(customer_id IS NOT NULL)` |
| `order` | `ix_order_day_status` | index | tenant_id, branch_id, business_day_id, status |  |
| `order` | `ix_order_pickup_queue` | index | tenant_id, branch_id, promised_at) | `(((fulfillment_type)::text = ANY (ARRAY['TAKEAWAY'::text, 'SCHEDULED_PICKUP'::text])) AND (status = ANY (ARRAY['ACCEPTED'::text, 'IN_PROGRESS'::text, 'FULFILLED'::text])) AND (fulfillment_status = ANY (ARRAY['PENDING'::text, 'READY'::text])))` |
| `order` | `ix_order_session` | index | tenant_id, dining_session_id) | `(dining_session_id IS NOT NULL)` |
| `order` | `uq_order_branch_id` | unique | tenant_id, branch_id, id |  |
| `order` | `uq_order_external` | unique | tenant_id, external_source, external_order_ref) | `(external_source IS NOT NULL)` |
| `order` | `uq_order_no` | unique | tenant_id, branch_id, business_day_id, order_no) | `(order_no IS NOT NULL)` |
| `order` | `uq_order_pickup_token` | unique | tenant_id, branch_id, business_day_id, pickup_token) | `(pickup_token IS NOT NULL)` |
| `order` | `uq_order_session_round` | unique | tenant_id, dining_session_id, session_round_no) | `(dining_session_id IS NOT NULL)` |
| `order` | `uq_order_tenant_id` | unique | tenant_id, id |  |
| `order_event` | `ix_order_event_order` | index | tenant_id, order_id, created_at) | `(order_id IS NOT NULL)` |
| `order_event` | `ix_order_event_session` | index | tenant_id, dining_session_id, created_at) | `(dining_session_id IS NOT NULL)` |
| `order_item` | `ix_order_item_kitchen` | index | tenant_id, branch_id, prep_status) | `(prep_status = ANY (ARRAY['FIRED'::text, 'PREPARING'::text, 'READY'::text]))` |
| `order_item` | `ix_order_item_order` | index | tenant_id, order_id, line_no |  |
| `order_item` | `ix_order_item_product` | index | tenant_id, product_id, created_at |  |
| `order_item` | `ix_order_item_remake_of` | index | tenant_id, remake_of_item_id) | `(remake_of_item_id IS NOT NULL)` |
| `order_item` | `uq_order_item_branch_id` | unique | tenant_id, branch_id, id |  |
| `order_item` | `uq_order_item_tenant_id` | unique | tenant_id, id |  |
| `order_item_discount` | `ix_order_item_discount_item` | index | tenant_id, order_item_id) | `(removed_at IS NULL)` |
| `order_item_modifier` | `ix_order_item_modifier_item` | index | tenant_id, order_item_id) | `(removed_at IS NULL)` |
| `order_item_tax` | `uq_order_item_tax_type` | unique | tenant_id, order_item_id, tax_type |  |
| `service_request` | `ix_service_request_open` | index | tenant_id, branch_id, raised_at) | `(status = ANY (ARRAY['OPEN'::text, 'ACKNOWLEDGED'::text]))` |
| `service_request` | `uq_service_request_active_presession` | unique | tenant_id, table_id, request_type) | `((dining_session_id IS NULL) AND (status = ANY (ARRAY['OPEN'::text, 'ACKNOWLEDGED'::text])))` |
| `service_request` | `uq_service_request_active_type` | unique | tenant_id, dining_session_id, request_type) | `(status = ANY (ARRAY['OPEN'::text, 'ACKNOWLEDGED'::text]))` |
| `session_guest_token` | `ix_session_guest_token_session` | index | tenant_id, dining_session_id) | `(revoked_at IS NULL)` |
| `session_guest_token` | `uq_session_guest_token_hash` | unique | token_sha256 |  |
| `session_guest_token` | `uq_session_guest_token_tenant_id` | unique | tenant_id, id |  |
| `session_table` | `ix_session_table_table_active` | index | tenant_id, table_id) | `(left_at IS NULL)` |
| `session_table` | `uq_session_table_active` | unique | tenant_id, dining_session_id, table_id) | `(left_at IS NULL)` |
| `session_table` | `uq_session_table_primary` | unique | tenant_id, dining_session_id) | `(is_primary AND (left_at IS NULL))` |

### Schema `org`

| Table | Index | Kind | Columns | Condition |
|---|---|---|---|---|
| `branch` | `uq_branch_code` | unique | tenant_id, code |  |
| `branch` | `uq_branch_tenant_id` | unique | tenant_id, id |  |
| `branch_brand` | `uq_branch_brand_primary` | unique | tenant_id, branch_id) | `(is_primary AND (removed_at IS NULL))` |
| `branch_holiday` | `uq_branch_holiday_day` | unique | tenant_id, branch_id, holiday_on |  |
| `branch_operating_hours` | `ix_branch_operating_hours_branch` | index | tenant_id, branch_id, day_of_week |  |
| `brand` | `uq_brand_code` | unique | tenant_id, code |  |
| `brand` | `uq_brand_tenant_id` | unique | tenant_id, id |  |
| `channel_closure` | `ix_channel_closure_open` | index | tenant_id, branch_id) | `(ended_at IS NULL)` |
| `device` | `uq_device_branch_id` | unique | tenant_id, branch_id, id |  |
| `device` | `uq_device_tenant_id` | unique | tenant_id, id |  |
| `device_credential` | `uq_device_credential_live` | unique | tenant_id, device_id) | `(revoked_at IS NULL)` |
| `device_credential` | `uq_device_credential_token` | unique | token_hash |  |
| `device_pairing_code` | `uq_device_pairing_code_live` | unique | code_hash) | `((used_at IS NULL) AND (invalidated_at IS NULL))` |
| `dining_table` | `ix_dining_table_floor` | index | tenant_id, floor_id) | `(archived_at IS NULL)` |
| `dining_table` | `uq_dining_table_branch_id` | unique | tenant_id, branch_id, id |  |
| `dining_table` | `uq_dining_table_label` | unique | tenant_id, branch_id, lower(label)) | `(archived_at IS NULL)` |
| `dining_table` | `uq_dining_table_tenant_id` | unique | tenant_id, id |  |
| `edge_agent` | `uq_edge_agent_branch_active` | unique | tenant_id, branch_id) | `(retired_at IS NULL)` |
| `edge_agent` | `uq_edge_agent_device` | unique | tenant_id, device_id |  |
| `edge_agent` | `uq_edge_agent_hostname` | unique | hostname_label |  |
| `edge_agent` | `uq_edge_agent_tenant_id` | unique | tenant_id, id |  |
| `floor` | `uq_floor_branch_id` | unique | tenant_id, branch_id, id |  |
| `floor` | `uq_floor_tenant_id` | unique | tenant_id, id |  |
| `legal_entity` | `uq_legal_entity_tenant_id` | unique | tenant_id, id |  |
| `printer` | `uq_printer_branch_id` | unique | tenant_id, branch_id, id |  |
| `printer` | `uq_printer_tenant_id` | unique | tenant_id, id |  |
| `station` | `uq_station_branch_id` | unique | tenant_id, branch_id, id |  |
| `station` | `uq_station_tenant_id` | unique | tenant_id, id |  |
| `station` | `uq_station_type_per_branch` | unique | tenant_id, branch_id, station_type_id) | `(is_active AND (archived_at IS NULL))` |
| `station_device` | `ix_station_device_device` | index | tenant_id, device_id |  |
| `station_type` | `uq_station_type_code` | unique | tenant_id, code |  |
| `station_type` | `uq_station_type_tenant_id` | unique | tenant_id, id |  |
| `zone` | `uq_zone_branch_id` | unique | tenant_id, branch_id, id |  |
| `zone` | `uq_zone_floor_id` | unique | tenant_id, floor_id, id |  |
| `zone` | `uq_zone_tenant_id` | unique | tenant_id, id |  |

### Schema `pay`

| Table | Index | Kind | Columns | Condition |
|---|---|---|---|---|
| `payment` | `ix_payment_business_day` | index | tenant_id, business_day_id, method_type |  |
| `payment` | `ix_payment_check` | index | tenant_id, check_id |  |
| `payment` | `ix_payment_shift` | index | tenant_id, shift_id) | `(shift_id IS NOT NULL)` |
| `payment` | `ix_payment_to_verify` | index | tenant_id, branch_id, occurred_at | `is_verification_required` |
| `payment` | `uq_payment_command` | unique | tenant_id, command_id |  |
| `payment` | `uq_payment_provider_txn` | unique | tenant_id, provider, provider_txn_id) | `((provider_txn_id IS NOT NULL) AND (NOT is_training))` |
| `payment` | `uq_payment_tenant_id` | unique | tenant_id, id |  |
| `payment_method` | `uq_payment_method_code` | unique | tenant_id, code |  |
| `payment_method` | `uq_payment_method_tenant_id` | unique | tenant_id, id |  |
| `payment_status_event` | `ix_payment_status_event_payment` | index | tenant_id, payment_id, seq DESC |  |
| `payment_status_event` | `uq_payment_status_event_seq` | unique | tenant_id, payment_id, seq |  |
| `payment_status_event` | `uq_payment_status_event_status` | unique | tenant_id, payment_id, to_status |  |
| `payment_verification` | `ix_payment_verification_payment` | index | tenant_id, payment_id |  |
| `payment_verification` | `uq_payment_verification_verified` | unique | tenant_id, payment_id) | `(outcome = 'VERIFIED'::text)` |
| `refund` | `ix_refund_check` | index | tenant_id, check_id |  |
| `refund` | `ix_refund_invoice` | index | tenant_id, invoice_id |  |
| `refund` | `uq_refund_command` | unique | tenant_id, command_id |  |
| `refund` | `uq_refund_tenant_id` | unique | tenant_id, id |  |
| `refund_allocation` | `ix_refund_allocation_payment` | index | tenant_id, payment_id |  |
| `refund_status_event` | `ix_refund_status_event_refund` | index | tenant_id, refund_id, seq DESC |  |
| `refund_status_event` | `uq_refund_status_event_completed` | unique | tenant_id, refund_id) | `(to_status = 'COMPLETED'::text)` |
| `refund_status_event` | `uq_refund_status_event_seq` | unique | tenant_id, refund_id, seq |  |

### Schema `plt`

| Table | Index | Kind | Columns | Condition |
|---|---|---|---|---|
| `entitlement_override` | `ix_entitlement_override_active` | index | tenant_id, feature_code) | `(revoked_at IS NULL)` |
| `entitlement_override` | `uq_entitlement_override_tenant_id` | unique | tenant_id, id |  |
| `entitlement_snapshot` | `uq_entitlement_snapshot_tenant_id` | unique | tenant_id, id |  |
| `entitlement_snapshot` | `uq_entitlement_snapshot_version` | unique | tenant_id, snapshot_version |  |
| `feature` | `uq_feature_code` | unique | code |  |
| `plan` | `uq_plan_code` | unique | code |  |
| `plan_version` | `uq_plan_version_no` | unique | plan_id, version_no |  |
| `plan_version` | `uq_plan_version_one_published` | unique | plan_id) | `(status = 'PUBLISHED'::text)` |
| `platform_session` | `ix_platform_session_user` | index | platform_user_id) | `(revoked_at IS NULL)` |
| `platform_session` | `uq_platform_session_token` | unique | token_hash |  |
| `platform_user` | `uq_platform_user_email` | unique | lower(email) |  |
| `subscription` | `uq_subscription_live` | unique | tenant_id) | `(status = ANY (ARRAY['TRIAL'::text, 'ACTIVE'::text, 'PAST_DUE'::text, 'GRACE'::text]))` |
| `subscription` | `uq_subscription_tenant_id` | unique | tenant_id, id |  |
| `support_access_grant` | `ix_support_access_grant_active` | index | tenant_id, expires_at) | `(status = 'APPROVED'::text)` |
| `support_access_grant` | `uq_support_access_grant_tenant_id` | unique | tenant_id, id |  |
| `tenant` | `uq_tenant_slug` | unique | slug |  |

### Schema `prc`

| Table | Index | Kind | Columns | Condition |
|---|---|---|---|---|
| `branch_tax_profile` | `uq_branch_tax_profile_from` | unique | tenant_id, branch_id, effective_from |  |
| `charge_rule` | `ix_charge_rule_branch` | index | tenant_id, branch_id, kind) | `(archived_at IS NULL)` |
| `charge_rule` | `uq_charge_rule_tenant_id` | unique | tenant_id, id |  |
| `price_list` | `ix_price_list_scope` | index | tenant_id, scope_kind, brand_id, branch_id) | `(archived_at IS NULL)` |
| `price_list` | `uq_price_list_tenant_id` | unique | tenant_id, id |  |
| `price_list_entry` | `ix_price_list_entry_target` | index | tenant_id, target_kind, target_id) | `(removed_at IS NULL)` |
| `price_list_entry` | `uq_price_list_entry_target` | unique | tenant_id, price_list_id, target_kind, target_id |  |
| `price_mode_period` | `uq_price_mode_period_from` | unique | tenant_id, effective_from |  |
| `pricing_snapshot` | `uq_pricing_snapshot_no` | unique | tenant_id, branch_id, snapshot_no |  |
| `pricing_snapshot` | `uq_pricing_snapshot_published` | unique | tenant_id, branch_id) | `(status = 'PUBLISHED'::text)` |
| `pricing_snapshot` | `uq_pricing_snapshot_tenant_id` | unique | tenant_id, id |  |
| `tax_category` | `uq_tax_category_code` | unique | tenant_id, code |  |
| `tax_category` | `uq_tax_category_tenant_id` | unique | tenant_id, id |  |
| `tax_profile` | `uq_tax_profile_code` | unique | tenant_id, code |  |
| `tax_profile` | `uq_tax_profile_tenant_id` | unique | tenant_id, id |  |
| `tax_profile_template` | `uq_tax_profile_template_code` | unique | code |  |
| `tax_profile_template` | `uq_tax_profile_template_default` | unique | is_default | `is_default` |
| `tax_profile_template_rule` | `ix_tax_profile_template_rule_template` | index | template_id |  |
| `tax_rule` | `ix_tax_rule_profile` | index | tenant_id, tax_profile_id, tax_category_id, effective_from |  |
| `tax_rule` | `uq_tax_rule_tenant_id` | unique | tenant_id, id |  |

### Schema `rpt`

| Table | Index | Kind | Columns | Condition |
|---|---|---|---|---|
| `business_day` | `ix_rpt_business_day_date` | index | tenant_id, branch_id, business_date |  |
| `export_job` | `ix_export_job_user` | index | tenant_id, requested_by_user_id, requested_at DESC |  |
| `metric_definition` | `uq_metric_definition_effective` | unique | code, effective_from |  |
| `metric_definition` | `uq_metric_definition_version` | unique | code, version |  |
| `sales_summary` | `ix_sales_summary_day` | index | tenant_id, business_day_id |  |
| `self_approval_exception` | `ix_self_approval_exception_date` | index | tenant_id, business_date |  |
| `shift_summary` | `ix_shift_summary_cashier` | index | tenant_id, cashier_user_id, opened_at |  |
| `shift_summary` | `ix_shift_summary_day` | index | tenant_id, business_day_id |  |
| `tax_document` | `ix_tax_document_period` | index | tenant_id, tax_period, document_type |  |
| `tax_document` | `ix_tax_document_series` | index | tenant_id, series_prefix, seq |  |
| `tax_summary` | `ix_tax_summary_period` | index | tenant_id, tax_period |  |
| `value_reduction_entry` | `ix_value_reduction_entry_actor` | index | tenant_id, actor_user_id, occurred_at |  |
| `value_reduction_entry` | `ix_value_reduction_entry_day` | index | tenant_id, business_day_id, kind |  |

### Schema `syn`

| Table | Index | Kind | Columns | Condition |
|---|---|---|---|---|
| `agent_release` | `uq_agent_release_version` | unique | version |  |
| `agent_update` | `uq_agent_update_live` | unique | tenant_id, edge_agent_id) | `(status = ANY (ARRAY['PENDING'::text, 'DOWNLOADING'::text, 'APPLYING'::text]))` |
| `agent_update` | `uq_agent_update_tenant_id` | unique | tenant_id, id |  |
| `conflict_case` | `ix_conflict_case_branch_time` | index | tenant_id, branch_id, created_at DESC |  |
| `conflict_case` | `ix_conflict_case_open` | index | tenant_id, branch_id, business_day_id) | `(status = 'OPEN'::text)` |
| `conflict_case` | `uq_conflict_case_tenant_id` | unique | tenant_id, id |  |
| `connectivity_episode` | `ix_connectivity_episode_open` | index | tenant_id, branch_id) | `(ended_at IS NULL)` |
| `connectivity_episode` | `uq_connectivity_episode_tenant_id` | unique | tenant_id, id |  |
| `device_command_log` | `ix_device_command_log_aggregate` | index | tenant_id, aggregate_type, aggregate_id) | `(aggregate_id IS NOT NULL)` |
| `device_command_log` | `ix_device_command_log_device_seq` | index | tenant_id, device_id, seq DESC |  |
| `device_command_log` | `ix_device_command_log_received` | index | received_at |  |
| `device_command_log` | `uq_device_command_log_seq` | unique | tenant_id, device_id, seq |  |
| `device_command_log` | `uq_device_command_log_tenant_id` | unique | tenant_id, id |  |
| `number_lease` | `ix_number_lease_active` | index | tenant_id, branch_id, business_day_id) | `(status = 'ACTIVE'::text)` |
| `number_lease` | `uq_number_lease_tenant_id` | unique | tenant_id, id |  |
| `offline_extension` | `uq_offline_extension_command` | unique | tenant_id, command_id |  |
| `offline_extension` | `uq_offline_extension_tenant_id` | unique | tenant_id, id |  |

## 4. Foreign keys without a supporting index

PostgreSQL does not index FK columns automatically. An FK counts as covered when an index's leading columns include its key column(s); `tenant_id`/`branch_id` are ignored because the referenced uuid is unique on its own. Parents are never deleted (rows are archived) and keys never change, so an uncovered FK costs nothing on writes; it only matters for joins *from* the parent.

### 4.1 Attribution references (156) — intentionally unindexed

Columns that record *who/what* did something (`*_by_user_id`, `device_id`, `approval_id`, `support_grant_id`). Queries by actor go through `aud.audit_entry` and the `rpt` projections, which are indexed for it.

`accepted_by_user_id` · `acknowledged_by_user_id` · `acknowledged_device_id` · `actor_platform_user_id` · `actor_user_id` · `applied_by_platform_user_id` · `applied_by_user_id` · `approval_id` · `approved_by_user_id` · `approver_user_id` · `assigned_user_id` · `cancel_approval_id` · `cancelled_by_user_id` · `captured_by_user_id` · `changed_by_platform_user_id` · `changed_by_user_id` · `closed_by_user_id` · `closed_device_id` · `closing_started_by_user_id` · `collected_by_user_id` · `collected_device_id` · `completed_by_user_id` · `counted_by_user_id` · `created_by_platform_user_id` · `created_by_user_id` · `decided_by_user_id` · `default_waiter_user_id` · `device_id` · `emergency_approver_platform_user_id` · `ended_by_user_id` · `evaluated_by_user_id` · `extended_by_user_id` · `generated_by_user_id` · `granted_by_user_id` · `holder_device_id` · `host_device_id` · `issued_by_user_id` · `issued_device_id` · `opened_by_device_id` · `opened_by_user_id` · `opened_device_id` · `platform_user_id` · `printed_by_user_id` · `raised_by_user_id` · `recipient_device_id` · `recorded_by_user_id` · `rejected_by_user_id` · `remake_approval_id` · `removed_by_user_id` · `requested_by_device_id` · `requested_by_platform_user_id` · `requested_by_user_id` · `resolved_by_user_id` · `revoked_by_platform_user_id` · `revoked_by_user_id` · `served_by_user_id` · `service_charge_waive_approval_id` · `service_charge_waived_by_user_id` · `set_by_device_id` · `set_by_user_id` · `source_device_id` · `start_approval_id` · `started_by_user_id` · `support_grant_id` · `target_device_id` · `target_user_id` · `updated_by_user_id` · `user_id` · `variance_approval_id` · `verified_by_user_id` · `void_approval_id` · `voided_by_user_id` · `went_live_by_user_id` · `witness_user_id` · `write_off_approval_id` · `written_off_approval_id` · `written_off_by_user_id`

### 4.2 Other references (102) — review with measured plans in Phase 3

| Table | Constraint | Columns |
|---|---|---|
| `aud.audit_entry` | `fk_audit_entry_device_user_session` | tenant_id, device_user_session_id |
| `aud.audit_entry` | `fk_audit_entry_reason_code` | tenant_id, reason_code_id |
| `bil.check` | `fk_check_merged_into` | tenant_id, branch_id, merged_into_check_id |
| `bil.check` | `fk_check_split_from` | tenant_id, branch_id, split_from_check_id |
| `bil.check_discount` | `fk_check_discount_line` | tenant_id, check_line_id |
| `bil.credit_note` | `fk_credit_note_replacement` | tenant_id, replacement_invoice_id |
| `bil.credit_note_line` | `fk_credit_note_line_invoice_line` | tenant_id, invoice_line_id |
| `bil.invoice_line` | `fk_invoice_line_check_charge` | tenant_id, check_charge_id |
| `bil.invoice_line` | `fk_invoice_line_check_line` | tenant_id, check_line_id |
| `bil.invoice_number_exception` | `fk_invoice_number_exception_invoice` | tenant_id, invoice_id |
| `bil.invoice_number_exception` | `fk_invoice_number_exception_series` | tenant_id, branch_id, series_id |
| `bil.invoice_series` | `fk_invoice_series_edge_agent` | tenant_id, edge_agent_id |
| `bil.receipt_print_log` | `fk_receipt_print_log_check` | tenant_id, check_id |
| `bil.receipt_print_log` | `fk_receipt_print_log_credit_note` | tenant_id, credit_note_id |
| `bil.receipt_print_log` | `fk_receipt_print_log_invoice` | tenant_id, invoice_id |
| `bil.receipt_print_log` | `fk_receipt_print_log_printer` | tenant_id, branch_id, printer_id |
| `cat.availability_rule` | `fk_availability_rule_variant` | tenant_id, variant_id |
| `cat.catalog_publication` | `fk_catalog_publication_brand` | tenant_id, brand_id |
| `cat.catalog_publication` | `fk_catalog_publication_rollback` | tenant_id, rollback_of_version_id |
| `cat.catalog_version` | `fk_catalog_version_brand` | tenant_id, brand_id |
| `cat.catalog_version` | `fk_catalog_version_publication` | tenant_id, publication_id |
| `cat.catalog_version` | `fk_catalog_version_source` | tenant_id, source_version_id |
| `cat.category` | `fk_category_parent` | tenant_id, parent_category_id |
| `cat.modifier` | `fk_modifier_station_type` | tenant_id, station_type_id |
| `cat.modifier_group` | `fk_modifier_group_brand` | tenant_id, brand_id |
| `cat.product` | `fk_product_course` | tenant_id, default_course_id |
| `cat.product` | `fk_product_station_type` | tenant_id, default_station_type_id |
| `cat.product_component_route` | `fk_product_component_route_type` | tenant_id, station_type_id |
| `cat.sold_out_state` | `fk_sold_out_state_modifier` | tenant_id, modifier_id |
| `cat.sold_out_state` | `fk_sold_out_state_product` | tenant_id, product_id |
| `cat.sold_out_state` | `fk_sold_out_state_variant` | tenant_id, variant_id |
| `cat.station_routing` | `fk_station_routing_category` | tenant_id, category_id |
| `cat.station_routing` | `fk_station_routing_product` | tenant_id, product_id |
| `cat.station_routing` | `fk_station_routing_station` | tenant_id, branch_id, station_id |
| `cfg.dependency_check` | `fk_dependency_check_definition` | setting_key |
| `cfg.drain_operation` | `fk_drain_operation_definition` | setting_key |
| `cfg.platform_setting_value` | `fk_platform_setting_value_plan_version` | plan_version_id |
| `cfg.setting_definition` | `fk_setting_definition_feature` | requires_feature_code |
| `cfg.setting_value` | `fk_setting_value_brand` | tenant_id, brand_id |
| `cfg.setting_value` | `fk_setting_value_definition` | setting_key |
| `cfg.setting_value` | `fk_setting_value_rollback` | tenant_id, rolled_back_to_revision_id |
| `cfg.setting_value` | `fk_setting_value_template_application` | tenant_id, template_application_id |
| `cfg.template_application` | `fk_template_application_brand` | tenant_id, brand_id |
| `cfg.template_application` | `fk_template_application_template` | business_template_id |
| `core.outbox_dead_letter` | `fk_outbox_dead_letter_event` | outbox_event_id |
| `csh.cash_movement` | `fk_cash_movement_register` | tenant_id, branch_id, register_id |
| `csh.register` | `fk_register_drawer_printer` | tenant_id, branch_id, drawer_printer_id |
| `csh.shift` | `fk_shift_closing_count` | tenant_id, closing_count_id |
| `csh.shift` | `fk_shift_opening_count` | tenant_id, opening_count_id |
| `csh.z_report` | `fk_z_report_business_day` | tenant_id, branch_id, business_day_id |
| `cus.customer_profile` | `fk_customer_profile_branch` | tenant_id, first_seen_branch_id |
| `cus.data_subject_request` | `fk_data_subject_request_customer` | tenant_id, customer_id |
| `iam.approval` | `fk_approval_permission` | permission_code |
| `iam.mfa_recovery_code` | `fk_mfa_recovery_code_factor` | tenant_id, factor_id |
| `iam.role` | `fk_role_template` | source_template_id |
| `iam.role_assignment` | `fk_role_assignment_brand` | tenant_id, brand_id |
| `iam.role_assignment` | `fk_role_assignment_role` | tenant_id, role_id |
| `iam.role_permission` | `fk_role_permission_permission` | permission_code |
| `iam.role_template_permission` | `fk_role_template_permission_permission` | permission_code |
| `intg.fiscal_device_port` | `fk_fiscal_device_port_account` | tenant_id, integration_account_id |
| `kit.kitchen_ticket` | `fk_kitchen_ticket_station_type` | tenant_id, station_type_id |
| `kit.print_job` | `fk_print_job_agent` | tenant_id, spooled_by_agent_id |
| `kit.print_job` | `fk_print_job_printer` | tenant_id, branch_id, printer_id |
| `kit.print_job` | `fk_print_job_reprint_of` | tenant_id, branch_id, reprint_of_job_id |
| `kit.ticket_event` | `fk_ticket_event_item` | tenant_id, branch_id, ticket_item_id |
| `kit.ticket_item` | `fk_ticket_item_change_of` | tenant_id, branch_id, change_of_ticket_item_id |
| `ntf.notification` | `fk_notification_escalated_from` | tenant_id, escalated_from_id |
| `ntf.notification` | `fk_notification_target_role` | tenant_id, target_role_code |
| `ntf.notification` | `fk_notification_target_station` | tenant_id, branch_id, target_station_id |
| `ntf.notification` | `fk_notification_type` | notification_type_code |
| `ord.order` | `fk_order_guest_token` | tenant_id, created_by_guest_token_id |
| `ord.order` | `fk_order_merged_into` | tenant_id, branch_id, merged_into_order_id |
| `ord.order` | `fk_order_source_table` | tenant_id, branch_id, source_table_id |
| `ord.order_event` | `fk_order_event_guest` | tenant_id, actor_guest_token_id |
| `ord.order_item` | `fk_order_item_guest_token` | tenant_id, created_by_guest_token_id |
| `ord.order_item` | `fk_order_item_transferred_from` | tenant_id, branch_id, transferred_from_order_id |
| `ord.service_request` | `fk_service_request_guest` | tenant_id, raised_by_guest_token_id |
| `ord.session_guest_token` | `fk_session_guest_token_table` | tenant_id, branch_id, table_id |
| `org.branch` | `fk_branch_legal_entity` | tenant_id, legal_entity_id |
| `org.branch_brand` | `fk_branch_brand_brand` | tenant_id, brand_id |
| `org.device` | `fk_device_receipt_printer` | tenant_id, branch_id, receipt_printer_id |
| `org.dining_table` | `fk_dining_table_zone` | tenant_id, floor_id, zone_id |
| `org.station` | `fk_station_backup_printer` | tenant_id, branch_id, backup_printer_id |
| `org.station` | `fk_station_fallback` | tenant_id, branch_id, fallback_station_id |
| `org.station` | `fk_station_kot_printer` | tenant_id, branch_id, kot_printer_id |
| `org.station` | `fk_station_type` | tenant_id, station_type_id |
| `pay.payment` | `fk_payment_method` | tenant_id, payment_method_id |
| `plt.entitlement_override` | `fk_entitlement_override_feature` | feature_code |
| `plt.entitlement_snapshot` | `fk_entitlement_snapshot_subscription` | tenant_id, subscription_id |
| `plt.plan_version_feature` | `fk_plan_version_feature_feature` | feature_code |
| `plt.subscription` | `fk_subscription_plan_version` | plan_version_id |
| `plt.tenant_usage_counter` | `fk_tenant_usage_counter_feature` | feature_code |
| `prc.branch_tax_profile` | `fk_branch_tax_profile_profile` | tenant_id, tax_profile_id |
| `prc.charge_rule` | `fk_charge_rule_tax_category` | tenant_id, tax_category_id |
| `prc.price_list` | `fk_price_list_brand` | tenant_id, brand_id |
| `prc.tax_profile` | `fk_tax_profile_template` | template_id |
| `prc.tax_rule` | `fk_tax_rule_category` | tenant_id, tax_category_id |
| `syn.agent_update` | `fk_agent_update_release` | agent_release_id |
| `syn.device_command_log` | `fk_device_command_log_agent` | tenant_id, relayed_by_edge_agent_id |
| `syn.device_command_log` | `fk_device_command_log_session` | tenant_id, device_user_session_id |
| `syn.number_lease` | `fk_number_lease_parent` | tenant_id, parent_lease_id |
| `syn.offline_extension` | `fk_offline_extension_episode` | tenant_id, connectivity_episode_id |
