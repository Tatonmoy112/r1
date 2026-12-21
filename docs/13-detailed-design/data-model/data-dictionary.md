# Data Dictionary (generated)

> Status: Draft v0.1 · Lifecycle stage: 2 — Document (Phase 2, D-02) · **Generated** from the DDL in [sql/](sql/) by `tools/doc-qa/gen-data-dictionary.mjs`. Do not edit by hand: change the `COMMENT ON` in the SQL and regenerate.

Tables: **178** · with row-level security: **159**.

## Schema `aud`

### `aud.audit_entry` · RLS

[FR-AUD-001, FR-AUD-002, FR-AUD-003, FR-AUD-006, BR-AUD-001, BR-AUD-002, BR-AUD-003, BR-AUD-004, BR-AUD-008, FR-PLT-011] Append-only tenant audit trail: who (actor, approver, support grant), what (action context.resource.action, resource, masked before/after field diff), when (server occurred_at, device client_time), where (branch, device, IP), why (reason code + note). Financial entries are inserted in the same transaction as the change (BR-AUD-002). Platform actions that concern one tenant (suspension, support access, DLQ replay of its events) are written here too, so the owner sees them. Partitioned by month on occurred_at; partitions are created ahead by aud.ensure_audit_partitions(). No UPDATE/DELETE/TRUNCATE for application roles.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | null |  |  |
| `occurred_at` | timestamp with time zone | NOT NULL | `now()` | Server time of the action (partition key). For replayed offline commands it is the replay time; client_time holds the device time (BR-SYN-013). |
| `client_time` | timestamp with time zone | null |  |  |
| `is_offline` | boolean | NOT NULL | `false` |  |
| `actor_kind` | text | NOT NULL |  | USER (tenant staff) \| DEVICE (device acting without a user, e.g. kiosk) \| PLATFORM_USER (platform staff, under a support grant or from the console) \| SYSTEM (scheduled job; actor_label = job name) \| INTEGRATION (provider callback; actor_label = provider) \| GUEST (QR guest session; actor_label = session ref). |
| `actor_user_id` | uuid | null |  |  |
| `actor_platform_user_id` | uuid | null |  |  |
| `actor_label` | text | null |  |  |
| `device_id` | uuid | null |  |  |
| `device_user_session_id` | uuid | null |  |  |
| `approver_user_id` | uuid | null |  |  |
| `approval_id` | uuid | null |  |  |
| `is_self_approved` | boolean | NOT NULL | `false` | Copied from iam.approval: actor = approver (OWNER / BRANCH_MANAGER exception, Q-104); listed in the daily exceptions report (FR-RPT-005). |
| `support_grant_id` | uuid | null |  | Set on every entry written under a support grant (FR-AUD-006); the "Support access" filter uses it. Entries of support reads set is_sensitive_read. |
| `action` | text | NOT NULL |  |  |
| `outcome` | text | NOT NULL | `'SUCCESS'::text` |  |
| `resource_type` | text | null |  |  |
| `resource_id` | uuid | null |  |  |
| `resource_ref` | text | null |  |  |
| `before` | jsonb | null |  | Field diff before the change, sensitive values masked. Never contains secrets, passwords, PINs, tokens or card data (BR-AUD-003). |
| `after` | jsonb | null |  |  |
| `reason_code_id` | uuid | null |  |  |
| `reason_code` | text | null |  | Snapshot of the reason code chosen (aud.reason_code.code); OTHER requires a note (BR-AUD-005, service-enforced). |
| `note` | text | null |  |  |
| `correlation_id` | uuid | null |  |  |
| `command_id` | uuid | null |  | Idempotency-Key / offline commandId of the command that caused the entry (cross-context ref syn.device_command_log, no FK). |
| `ip` | inet | null |  |  |
| `is_sensitive_read` | boolean | NOT NULL | `false` |  |
| `is_training` | boolean | NOT NULL | `false` | Action taken while the branch was in TRAINING (FR-PLT-016). Training audit entries are kept (audit is never purged with training data) but filtered out of exception reports. |
| `chain_seq` | bigint | null |  | R2 hash chain (FR-AUD-004, BR-AUD-006): position in the tenant chain. NULL in R1. |
| `prev_hash` | bytea | null |  |  |
| `entry_hash` | bytea | null |  | R2: H(prev_hash ‖ canonical(entry)). NULL in R1; checkpoints will be stored outside the primary database. |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `aud.audit_export` · RLS

[FR-AUD-002, BR-AUD-004, BR-PLT-015] Audit-log export job (CSV) with the filters and branch scope used. Visibility follows the requester's role scope (scope_branch_ids NULL = whole tenant). The file is stored in object storage (file_ref) behind a signed link that expires after ≤ 24 h. Requesting and downloading an export each write an audit entry (audit.log.export).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `requested_by_user_id` | uuid | null |  |  |
| `requested_by_platform_user_id` | uuid | null |  |  |
| `support_grant_id` | uuid | null |  |  |
| `filters` | jsonb | NOT NULL |  |  |
| `scope_branch_ids` | uuid[] | null |  |  |
| `format` | text | NOT NULL | `'CSV'::text` |  |
| `status` | text | NOT NULL | `'REQUESTED'::text` |  |
| `row_count` | integer | null |  |  |
| `file_ref` | text | null |  | Object-storage key of the generated file (never a public URL). |
| `file_sha256` | bytea | null |  |  |
| `download_expires_at` | timestamp with time zone | null |  |  |
| `error` | text | null |  |  |
| `requested_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `completed_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `aud.platform_audit_entry`

[FR-AUD-001, FR-IAM-012, FR-PLT-003, BR-AUD-001] PLATFORM-GLOBAL: append-only audit of platform actions that concern no single tenant (platform user login and MFA events, plan and feature catalog edits, platform setting values, business templates, agent releases). Actions on one tenant go to aud.audit_entry of that tenant instead. app_platform only.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `occurred_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `actor_kind` | text | NOT NULL |  |  |
| `actor_platform_user_id` | uuid | null |  |  |
| `actor_label` | text | null |  |  |
| `action` | text | NOT NULL |  |  |
| `outcome` | text | NOT NULL | `'SUCCESS'::text` |  |
| `resource_type` | text | null |  |  |
| `resource_id` | uuid | null |  |  |
| `resource_ref` | text | null |  |  |
| `before` | jsonb | null |  |  |
| `after` | jsonb | null |  |  |
| `reason` | text | null |  |  |
| `correlation_id` | uuid | null |  |  |
| `ip` | inet | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `aud.reason_code` · RLS

[FR-AUD-003, BR-AUD-005, FR-ORD-009, FR-PRC-008, FR-PAY-010, FR-CSH-004] Tenant-configurable reason lists per sensitive action type, seeded from the business template at onboarding. Every list has the system code OTHER, which requires a note. Codes are archived, never deleted, so old audit entries stay readable. This is the single reason list of the system (no per-context copies): orders, items, discounts, cash, payments and pickup store the chosen code as a snapshot. Discount reasons are managed with pricing.discount_reason.manage, all other lists with audit.reason_code.manage.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `action_type` | text | NOT NULL |  |  |
| `code` | text | NOT NULL |  |  |
| `label` | core.i18n_text | NOT NULL |  |  |
| `requires_note` | boolean | NOT NULL | `false` |  |
| `is_system` | boolean | NOT NULL | `false` | Platform-required code (OTHER); cannot be archived or renamed. |
| `customer_message` | core.i18n_text | null |  |  |
| `is_waste` | boolean | NOT NULL | `false` |  |
| `is_comp` | boolean | NOT NULL | `false` |  |
| `applies_to` | text | null |  |  |
| `sort_order` | integer | NOT NULL | `0` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

## Schema `bil`

### `bil.check` · RLS

[FR-BIL-001, FR-BIL-002, FR-BIL-003, FR-BIL-012, BR-BIL-002, BR-BIL-005, BR-BIL-008, BR-BIL-011, BR-PAY-005, Q-251, Q-262] A bill, separate from orders: one dining session can produce many checks, an order can be split across checks (whole units only) and a check can cover several orders. OPEN → PARTIALLY_PAID → PAID, or OPEN → VOIDED (zero captured payments). Totals are always computed by the server-side calculator from order snapshots (clients never submit totals). Equal and custom-amount splits are split tender on ONE check (no new checks), so a PAID check yields exactly one invoice. Refunds after PAID do not reopen the check; they produce credit notes. Mutable aggregate (version); no edits once PAID.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  | ref csh.business_day (cross-context, no FK). Business day the check was opened on; revenue falls on the business day the check is settled (Q-221), taken from the invoice. |
| `dining_session_id` | uuid | null |  | ref ord.dining_session (cross-context, no FK). Set for dine-in checks. |
| `order_id` | uuid | null |  | ref ord.order (cross-context, no FK). Set for a check of a single order without a session (takeaway, counter). |
| `status` | text | NOT NULL | `'OPEN'::text` |  |
| `seat_no` | smallint | null |  | Seat whose items this check holds after a split by seat (FR-BIL-002); NULL = whole table or the "shared" check. |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `subtotal_minor` | bigint | NOT NULL | `0` | Σ active line gross amounts (unit price incl. modifiers × whole quantity), tax-exclusive, before discounts. |
| `discount_minor` | bigint | NOT NULL | `0` | Σ active line discounts (item discounts and order/check discounts allocated pro-rata to lines, ADR-009). |
| `charges_minor` | bigint | NOT NULL | `0` | Σ active charges except cash rounding (service charge, packaging, delivery fee) — bil.check_charge. |
| `taxable_base_minor` | bigint | NOT NULL | `0` | VAT base = discounted subtotal + charges that are in the VAT base (service charge, Q-113). |
| `vat_minor` | bigint | NOT NULL | `0` |  |
| `sd_minor` | bigint | NOT NULL | `0` |  |
| `tax_minor` | bigint | NOT NULL | `0` |  |
| `total_minor` | bigint | NOT NULL | `0` | Exact total incl. VAT and SD, before cash rounding: subtotal − discount + charges + tax (chk_check_total). Equals the invoice total. |
| `rounding_minor` | bigint | NOT NULL | `0` | Cash rounding adjustment applied at payment (FR-PRC-011), outside the VAT base; shown as a separate "Rounding" line after the invoice total (Q-155). = Σ active ROUNDING_ADJUSTMENT charges. |
| `payable_minor` | bigint | NOT NULL | `(total_minor + rounding_minor)` | Amount the payments must cover = total_minor + rounding_minor (generated). |
| `paid_minor` | bigint | NOT NULL | `0` | Σ CAPTURED, not VOIDED payments allocated to the check (cache maintained in the payment transaction; truth = pay.payment + pay.payment_status_event). Refunds do not reduce it. |
| `written_off_minor` | bigint | NOT NULL | `0` | [EC-017, FR-BIL-012, CR-C28] Unpaid balance written off by a manager (walk-out): reason code of action type WRITE_OFF and an approval for billing.check.write_off. The check becomes PAID (settled), the invoice is issued for the full total (the supply happened) from the branch default register series, and the amount is reported as a loss, never as a payment or a discount. |
| `pricing_rule_version` | text | null |  |  |
| `calculated_at` | timestamp with time zone | null |  |  |
| `buyer_name` | text | null |  |  |
| `buyer_address` | text | null |  |  |
| `buyer_bin` | text | null |  | Buyer BIN for the invoice on request (FR-BIL-008): 13 digits (checksum [Verify] G-TAX). Buyer details are mandatory above the configured threshold (billing.buyer_details_threshold). |
| `split_from_check_id` | uuid | null |  |  |
| `merged_into_check_id` | uuid | null |  |  |
| `paid_at` | timestamp with time zone | null |  |  |
| `paying_register_id` | uuid | null |  | ref csh.register (cross-context, no FK). Register whose payment made the check PAID; its series numbers the invoice (BR-BIL-012). |
| `voided_at` | timestamp with time zone | null |  |  |
| `void_reason` | text | null |  |  |
| `voided_by_user_id` | uuid | null |  |  |
| `void_approval_id` | uuid | null |  | Approval for VoidCheck (billing.check.void, reason required). |
| `service_charge_waived_at` | timestamp with time zone | null |  | [FR-PRC-005 AC-3, CR-C28] The service charge is waived for this check (pricing.service_charge.waive, or an approval). The calculator then omits SERVICE_CHARGE rows on every recalculation, also after splits. |
| `service_charge_waive_reason_code` | text | null |  |  |
| `service_charge_waived_by_user_id` | uuid | null |  |  |
| `service_charge_waive_approval_id` | uuid | null |  |  |
| `written_off_at` | timestamp with time zone | null |  |  |
| `write_off_reason_code` | text | null |  |  |
| `written_off_by_user_id` | uuid | null |  |  |
| `write_off_approval_id` | uuid | null |  |  |
| `opened_by_user_id` | uuid | null |  |  |
| `device_id` | uuid | null |  |  |
| `channel` | core.channel | null |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `bil.check_charge` · RLS

[FR-BIL-001, FR-PRC-005, FR-PRC-006, FR-PRC-011, Q-113, Q-155] Check-level charges computed by the calculator: service charge on the discounted subtotal (in the VAT base, pilot default 0%), packaging, delivery fee (R2), and the cash ROUNDING_ADJUSTMENT recorded with the payment that applied it (outside the VAT base, never taxed). Recomputed per check after splits and merges; superseded rows are released, not edited.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `check_id` | uuid | NOT NULL |  |  |
| `kind` | text | NOT NULL |  |  |
| `description` | core.i18n_text | NOT NULL |  |  |
| `rate_percent` | core.percent | null |  |  |
| `base_minor` | bigint | null |  |  |
| `amount_minor` | bigint | NOT NULL |  |  |
| `is_in_vat_base` | boolean | NOT NULL |  |  |
| `vat_rate_percent` | core.percent | NOT NULL | `0` |  |
| `vat_minor` | bigint | NOT NULL | `0` |  |
| `sd_minor` | bigint | NOT NULL | `0` |  |
| `charge_rule_id` | uuid | null |  | ref prc charge rule (cross-context, no FK) that produced the charge. |
| `payment_id` | uuid | null |  | ref pay.payment (cross-context, no FK): the cash payment that applied the rounding (ROUNDING_ADJUSTMENT only). |
| `released_at` | timestamp with time zone | null |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `bil.check_discount` · RLS

[FR-BIL-001, FR-PRC-007, FR-PRC-008, FR-RPT-005, Q-227] A discount applied at billing time to the whole check (check_line_id NULL, allocated pro-rata to lines by the calculator) or to one line. Who applied it, the reason and the approval (above the role limit, e.g. CASHIER ≤ 10%) are kept for the value-reduction report. Discounts given while ordering live on the ord order items and arrive in the line snapshot.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `check_id` | uuid | NOT NULL |  |  |
| `check_line_id` | uuid | null |  |  |
| `discount_type` | text | NOT NULL |  |  |
| `rate_percent` | core.percent | null |  |  |
| `amount_minor` | bigint | NOT NULL |  |  |
| `promotion_id` | uuid | null |  | ref prc promotion (cross-context, no FK). |
| `reason_code` | text | null |  |  |
| `applied_by_user_id` | uuid | NOT NULL |  |  |
| `approval_id` | uuid | null |  |  |
| `device_id` | uuid | null |  |  |
| `occurred_at` | timestamp with time zone | NOT NULL |  |  |
| `released_at` | timestamp with time zone | null |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `bil.check_line` · RLS

[FR-BIL-001, FR-BIL-002, BR-BIL-001, BR-BIL-003, Q-251, FR-PRC-013] Allocation of a whole number of units of one order item to a check, with the price/tax snapshot copied from the order item (never from the current catalog). Lines are inserted and released, never edited: moving 1 of 3 burgers releases the qty-3 line and inserts qty-2 and qty-1 lines on the two checks. Across all active lines of an order item Σ alloc_qty ≤ the item quantity, and voided items are never billable (service-enforced against ord, SI-BIL-01/02).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `check_id` | uuid | NOT NULL |  |  |
| `order_id` | uuid | NOT NULL |  | ref ord.order (cross-context, no FK). |
| `order_item_id` | uuid | NOT NULL |  | ref ord.order_item (cross-context, no FK). At most one active line per item per check (uq_check_line_item_active). |
| `alloc_qty` | integer | NOT NULL |  |  |
| `seat_no` | smallint | null |  |  |
| `item_channel` | core.channel | NOT NULL |  | Channel that created the order item (FR-ORD-021); drives sales-by-channel attribution (FR-RPT-002). |
| `description` | core.i18n_text | NOT NULL |  |  |
| `modifiers_snapshot` | jsonb | NOT NULL | `'[]'::jsonb` |  |
| `tax_category_code` | text | NOT NULL |  | ref prc tax category code (cross-context, no FK), snapshot. |
| `unit_price_minor` | bigint | NOT NULL |  |  |
| `gross_minor` | bigint | NOT NULL |  |  |
| `discount_minor` | bigint | NOT NULL | `0` | Item discount plus the pro-rata share of order/check discounts (ADR-009). |
| `net_minor` | bigint | NOT NULL |  |  |
| `vat_rate_percent` | core.percent | NOT NULL | `0` |  |
| `vat_minor` | bigint | NOT NULL | `0` |  |
| `sd_rate_percent` | core.percent | NOT NULL | `0` |  |
| `sd_minor` | bigint | NOT NULL | `0` |  |
| `line_total_minor` | bigint | NOT NULL |  |  |
| `released_at` | timestamp with time zone | null |  | Set when the allocation stops being active (moved, merged, check voided, item voided before payment, reallocated). Released lines are history; totals use active lines only. |
| `release_reason` | text | null |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `bil.credit_note` · RLS

[FR-BIL-006, FR-BIL-008, FR-PAY-010, BR-BIL-009, BR-PAY-013, Q-206, Q-160] Immutable Mushak 6.7 credit note referencing the original invoice, with its own gap-free sequence (CLOUD series per branch). Issued when a refund COMPLETES (amount incl. proportional VAT, computed by the calculator) or for a buyer-details correction (full amount, paired with the replacement invoice). Refunds complete online only, so credit notes are always numbered by the cloud. Σ credit notes of an invoice ≤ its total (SI-BIL-10).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `invoice_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  | ref csh.business_day (cross-context, no FK). Day the credit note is issued: refunds reduce figures on that day (Q-221). |
| `series_id` | uuid | null |  |  |
| `seq` | bigint | null |  |  |
| `credit_note_no` | text | null |  |  |
| `document_form` | text | NOT NULL |  |  |
| `reason_kind` | text | NOT NULL |  |  |
| `reason_code` | text | NOT NULL |  |  |
| `reason_text` | text | null |  |  |
| `refund_id` | uuid | null |  | ref pay.refund (cross-context, no FK). One credit note per refund (uq_credit_note_refund). |
| `replacement_invoice_id` | uuid | null |  |  |
| `issued_at` | timestamp with time zone | NOT NULL |  |  |
| `issued_by_user_id` | uuid | NOT NULL |  |  |
| `approval_id` | uuid | null |  |  |
| `device_id` | uuid | null |  |  |
| `template_code` | text | NOT NULL |  |  |
| `template_version` | integer | NOT NULL |  |  |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `value_excl_vat_minor` | bigint | NOT NULL |  |  |
| `vat_minor` | bigint | NOT NULL |  |  |
| `sd_minor` | bigint | NOT NULL | `0` |  |
| `total_incl_vat_minor` | bigint | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `bil.credit_note_line` · RLS

[FR-BIL-006, FR-PAY-010, Q-206] Immutable Mushak 6.7 line: what is credited against which invoice line (item-based refunds) or a single proportional line (amount refunds). Σ lines = credit_note totals (SI-BIL-09).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `credit_note_id` | uuid | NOT NULL |  |  |
| `line_no` | smallint | NOT NULL |  |  |
| `invoice_line_id` | uuid | null |  |  |
| `description` | core.i18n_text | NOT NULL |  |  |
| `quantity` | integer | NOT NULL |  |  |
| `value_excl_vat_minor` | bigint | NOT NULL |  |  |
| `tax_category_code` | text | null |  |  |
| `vat_rate_percent` | core.percent | NOT NULL | `0` |  |
| `vat_minor` | bigint | NOT NULL | `0` |  |
| `sd_rate_percent` | core.percent | NOT NULL | `0` |  |
| `sd_minor` | bigint | NOT NULL | `0` |  |
| `total_incl_vat_minor` | bigint | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `bil.invoice` · RLS

[FR-BIL-005, FR-BIL-006, FR-BIL-008, FR-PAY-004, BR-BIL-007, BR-BIL-008, BR-BIL-009, BR-BIL-012, Q-115, Q-116, Q-155, Q-262, FR-PLT-016] Immutable VAT invoice (superset Mushak 6.3), issued exactly once when a check becomes PAID, numbered from the paying register's series at the moment of issue, online or offline — always final, never provisional. Snapshot of supplier (legal name, address, BIN), optional buyer (name, address, BIN; mandatory above the configured threshold), issue date AND time, totals (value excl. VAT, VAT, SD, total incl. VAT) and the cash rounding as a separate line after the total, outside the VAT base. A buyer-details correction issues a full Mushak 6.7 credit note and a re-issue (reissue_no + 1, replaces_invoice_id) with the next number (FR-BIL-008 AC-3). Training checks get an unnumbered TRAINING_RECEIPT row ("TRAINING — NOT A TAX INVOICE"). Corrections are credit notes; no UPDATE/DELETE.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `check_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  | ref csh.business_day (cross-context, no FK). Business day of issue = settlement day: revenue falls here (Q-221). |
| `reissue_no` | smallint | NOT NULL | `0` |  |
| `replaces_invoice_id` | uuid | null |  |  |
| `series_id` | uuid | null |  |  |
| `register_id` | uuid | null |  | ref csh.register (cross-context, no FK). Paying register whose series numbered the invoice. |
| `seq` | bigint | null |  | Sequence in the series; gap-free per series (gaps and duplicates detected on sync go to bil.invoice_number_exception). |
| `invoice_no` | text | null |  | Printed number = series prefix-<zero-padded seq>, e.g. DHK1-R2-000123. |
| `is_number_conflict` | boolean | NOT NULL | `false` | TRUE only when an offline-issued invoice arrives with a number the cloud already holds: the fact is accepted unchanged (the guest has the paper), excluded from the uniqueness index and a DUPLICATE exception is opened for review (FR-BIL-005 AC-4). Set at insert; never set online. |
| `document_form` | text | NOT NULL |  |  |
| `issued_at` | timestamp with time zone | NOT NULL |  | Date and time of issue as printed (device clock at the moment of supply; FR-SYN-008 occurred_at semantics). created_at is when the cloud received it. |
| `issued_by_user_id` | uuid | NOT NULL |  |  |
| `issued_device_id` | uuid | NOT NULL |  |  |
| `connectivity_mode` | text | NOT NULL |  | Mode of the issuing device at issue (ONLINE, LAN_ONLY, DEVICE_ONLY), for review of offline-issued numbers. |
| `template_code` | text | NOT NULL |  |  |
| `template_version` | integer | NOT NULL |  |  |
| `supplier_legal_name` | text | NOT NULL |  |  |
| `supplier_trade_name` | text | null |  |  |
| `supplier_bin` | text | null |  | Snapshot of org.branch.vat_bin, else org.legal_entity.vat_bin. NULL only for a NOT_REGISTERED legal entity (different template, [Verify] G-TAX). |
| `supplier_address` | text | NOT NULL |  |  |
| `buyer_name` | text | null |  | Buyer details: personal data kept as legally required on invoices even after a customer erasure (BR-CUS-003). |
| `buyer_address` | text | null |  |  |
| `buyer_bin` | text | null |  |  |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `gross_minor` | bigint | NOT NULL |  |  |
| `discount_minor` | bigint | NOT NULL |  |  |
| `value_excl_vat_minor` | bigint | NOT NULL |  |  |
| `vat_minor` | bigint | NOT NULL |  |  |
| `sd_minor` | bigint | NOT NULL |  |  |
| `total_incl_vat_minor` | bigint | NOT NULL |  |  |
| `rounding_minor` | bigint | NOT NULL | `0` | Cash rounding printed as a separate "Rounding" line after the invoice total, outside the VAT base (Q-155). |
| `payable_minor` | bigint | NOT NULL |  |  |
| `payments_snapshot` | jsonb | NOT NULL | `'[]'::jsonb` | Payments that settled the check, each listed separately on the invoice (FR-PAY-004 AC-2): [{"paymentId","method","amountMinor","reference"}]. Snapshot document; payments themselves live in pay. |
| `fiscal_ref` | text | null |  | Fiscal device reference/QR when an EFD/SDC is enabled (FR-BIL-011, R2); NULL in R1 (adapter disabled). Submission tracking lives in intg. |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `bil.invoice_line` · RLS

[FR-BIL-005, Q-115, BR-RPT-001] Immutable Mushak 6.3 line snapshot: description (EN/BN), quantity, unit price, value excl. VAT, VAT rate and amount, SD amount. ITEM lines come from check lines; CHARGE lines from VAT-base charges (service charge, packaging). Cash rounding is not a line (invoice.rounding_minor, printed after the total).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `invoice_id` | uuid | NOT NULL |  |  |
| `line_no` | smallint | NOT NULL |  |  |
| `line_kind` | text | NOT NULL |  |  |
| `check_line_id` | uuid | null |  |  |
| `check_charge_id` | uuid | null |  |  |
| `order_item_id` | uuid | null |  | ref ord.order_item (cross-context, no FK), for item-based refunds and product reports. |
| `description` | core.i18n_text | NOT NULL |  |  |
| `quantity` | integer | NOT NULL |  |  |
| `unit_price_minor` | bigint | NOT NULL |  |  |
| `discount_minor` | bigint | NOT NULL | `0` |  |
| `value_excl_vat_minor` | bigint | NOT NULL |  |  |
| `tax_category_code` | text | null |  |  |
| `vat_rate_percent` | core.percent | NOT NULL | `0` |  |
| `vat_minor` | bigint | NOT NULL | `0` |  |
| `sd_rate_percent` | core.percent | NOT NULL | `0` |  |
| `sd_minor` | bigint | NOT NULL | `0` |  |
| `total_incl_vat_minor` | bigint | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `bil.invoice_number_exception` · RLS

[FR-BIL-005, BR-BIL-007, BR-BIL-012, FR-SYN-009, NFR-AUD-001] Review queue for invoice-numbering anomalies: GAP (missing seq range, e.g. a crash; AUTO_RESOLVED if the missing invoices arrive later by sync), DUPLICATE (an offline invoice re-used a number; the invoice is stored with is_number_conflict), COUNTER_LOST (a register counter could not be recovered and a new sub-series was started). Every exception raises an alert; explanation is mandatory to close it and is also written to the audit log.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `series_id` | uuid | NOT NULL |  |  |
| `kind` | text | NOT NULL |  |  |
| `seq_from` | bigint | null |  |  |
| `seq_to` | bigint | null |  |  |
| `invoice_id` | uuid | null |  |  |
| `detected_at` | timestamp with time zone | NOT NULL |  |  |
| `status` | text | NOT NULL | `'OPEN'::text` |  |
| `explanation` | text | null |  |  |
| `resolved_by_user_id` | uuid | null |  |  |
| `resolved_at` | timestamp with time zone | null |  |  |
| `conflict_case_id` | uuid | null |  | ref syn conflict case (cross-context, no FK) when the anomaly came from an offline replay; open cases block day close (BR-SYN-019). |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `bil.invoice_series` · RLS

[FR-BIL-005, FR-BIL-006, FR-SYN-006, BR-BIL-007, BR-BIL-012, Q-116, Q-206, R-502] A gap-free numbering series. Invoices: one ACTIVE series per POS register, prefix <branch code>-<register code>; the paying register issues the next number at the moment of issue, online or offline, and the counter is persisted on the device and mirrored to the edge agent. On re-pair numbering resumes from max(cloud last_issued_seq, mirrored_seq, device); a lost counter closes the series (COUNTER_LOST) and a manager starts the next sub-series (audited approval). Fallbacks: EDGE_AGENT single branch series if G-TAX rejects per-register series (R-502); FISCAL_DEVICE when an EFD/SDC governs numbering (R2). Credit notes (Mushak 6.7, own sequence, Q-206) use one CLOUD series per branch because refunds complete online only (Q-160). Training never uses a series (FR-PLT-016). Configuration, not operational data: no training flag.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `document_type` | text | NOT NULL |  |  |
| `issuer_kind` | text | NOT NULL |  |  |
| `register_id` | uuid | null |  | ref csh.register (cross-context, no FK). One ACTIVE invoice series per register (uq_invoice_series_register_active). |
| `edge_agent_id` | uuid | null |  |  |
| `prefix` | text | NOT NULL |  | Printed prefix: <branch code>-<register code> for sub-series 1 (e.g. DHK1-R2); later sub-series append -S<n> (DHK1-R2-S2); a fiscal-year reset (config, 1 July) appends the period (DHK1-R2-2627). Credit notes: <branch code>-CN. Number = prefix-<zero-padded seq>. Format [Verify] G-TAX. |
| `sub_series` | integer | NOT NULL | `1` |  |
| `period_label` | text | null |  | Fiscal year (e.g. 2026-27) when the optional yearly reset on 1 July is configured; NULL = no reset (default, Q-206). |
| `number_width` | smallint | NOT NULL | `6` |  |
| `status` | text | NOT NULL | `'ACTIVE'::text` |  |
| `last_issued_seq` | bigint | NOT NULL | `0` | Highest sequence the cloud has accepted. Online issue takes the next number under a row lock; offline-issued numbers are accepted unchanged on sync and raise the max; gaps and duplicates go to bil.invoice_number_exception. |
| `last_issued_at` | timestamp with time zone | null |  |  |
| `mirrored_seq` | bigint | null |  | Last sequence the edge agent reported in its mirror of the register counter (FR-SYN-006). |
| `mirrored_at` | timestamp with time zone | null |  |  |
| `started_reason` | text | null |  |  |
| `started_by_user_id` | uuid | null |  |  |
| `start_approval_id` | uuid | null |  |  |
| `closed_at` | timestamp with time zone | null |  |  |
| `closed_reason` | text | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `bil.invoice_tax_line` · RLS

[FR-BIL-005, FR-RPT-006, Q-112, Q-221] Immutable tax breakdown of an invoice per component (VAT, SD) and tax category/rate: taxable base and tax. Σ tax_minor per component = invoice.vat_minor / sd_minor (SI-BIL-08). Source of the Mushak 9.1-ready VAT summary.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `invoice_id` | uuid | NOT NULL |  |  |
| `tax_component` | text | NOT NULL |  |  |
| `tax_category_code` | text | NOT NULL |  |  |
| `rate_percent` | core.percent | NOT NULL |  |  |
| `taxable_base_minor` | bigint | NOT NULL |  |  |
| `tax_minor` | bigint | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `bil.receipt_print_log` · RLS

[FR-BIL-004, FR-BIL-009, BR-BIL-010, Q-115] Append-only log of every print of a guest check (pre-bill, "not a tax invoice"), invoice, credit note or payment slip (partial payer, FR-BIL-002). copy_no 0 = original; ≥ 1 = reprint, printed "COPY / প্রতিলিপি" with the count, requires billing.receipt.reprint and is also audited (aud).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `document_type` | text | NOT NULL |  |  |
| `check_id` | uuid | null |  |  |
| `invoice_id` | uuid | null |  |  |
| `credit_note_id` | uuid | null |  |  |
| `payment_id` | uuid | null |  | ref pay.payment (cross-context, no FK) for PAYMENT_SLIP. |
| `copy_no` | integer | NOT NULL |  |  |
| `language` | text | NOT NULL | `'en'::text` |  |
| `printed_by_user_id` | uuid | NOT NULL |  |  |
| `device_id` | uuid | NOT NULL |  |  |
| `printer_id` | uuid | null |  |  |
| `printed_at` | timestamp with time zone | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

## Schema `cat`

### `cat.availability_rule` · RLS

[FR-CAT-009, BR-CAT-011] Where a product (or one variant) may be sold. Per dimension (branch, channel, fulfillment): if any INCLUDE rule exists the product is sold only where an INCLUDE matches; any matching EXCLUDE removes it. Evaluated at publish (a product excluded from a branch is not in that branch's version) and at order validation (FULFILLMENT_NOT_ALLOWED / ITEM_UNAVAILABLE). Soft-removed with removed_at.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `product_id` | uuid | NOT NULL |  |  |
| `variant_id` | uuid | null |  |  |
| `effect` | text | NOT NULL |  |  |
| `branch_id` | uuid | null |  |  |
| `channel` | core.channel | null |  |  |
| `fulfillment_type` | core.fulfillment_type | null |  |  |
| `removed_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `created_by_user_id` | uuid | null |  |  |

### `cat.catalog_publication` · RLS

[FR-CAT-012, BR-CAT-013, BR-CAT-014, BR-PRC-002] One publish (or scheduled publish, or rollback) request for a brand draft. Validation covers tax categories, routing, modifier rules, price-list ambiguity (prc), translations (warnings) and images. All-or-nothing: SUCCEEDED creates one catalog_version per affected branch in the same transaction; FAILED stores the per-item error list and publishes nothing.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `brand_id` | uuid | NOT NULL |  |  |
| `status` | text | NOT NULL | `'PENDING'::text` |  |
| `scheduled_for` | timestamp with time zone | null |  |  |
| `rollback_of_version_id` | uuid | null |  | Rollback: republishes the content of an earlier cat.catalog_version as a new version (AC-4: rollback to 12 creates 15 with the content of 12). |
| `validation_errors` | jsonb | null |  |  |
| `validation_warnings` | jsonb | null |  |  |
| `requested_by_user_id` | uuid | NOT NULL |  |  |
| `requested_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `completed_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cat.catalog_version` · RLS

[FR-CAT-012, BR-CAT-013, BR-CAT-014, FR-SYN-010, BR-ORD-007] Immutable published catalog of one branch: version number increments per branch; content is the full device-ready snapshot (menus, schedules, categories, products, variants, modifier groups, tags, availability and resolved routing for that branch). Exactly one PUBLISHED version per branch; publishing a new one marks the previous SUPERSEDED. Orders record the version they were validated against. Content and identity never change (trigger cat.guard_catalog_version).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `brand_id` | uuid | NOT NULL |  |  |
| `version_no` | integer | NOT NULL |  |  |
| `publication_id` | uuid | NOT NULL |  |  |
| `source_version_id` | uuid | null |  | For a rollback: the earlier version whose content was republished. |
| `status` | text | NOT NULL | `'PUBLISHED'::text` |  |
| `content` | jsonb | NOT NULL |  | Device-ready snapshot document (schema_version 1, defined with the D-03 API Catalog schema). Not queried relationally. |
| `content_sha256` | bytea | NOT NULL |  | SHA-256 of the canonical content; devices compare it after sync. |
| `schema_version` | smallint | NOT NULL | `1` |  |
| `published_at` | timestamp with time zone | NOT NULL |  |  |
| `superseded_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cat.category` · RLS

[FR-CAT-002, BR-CAT-002] Product category of a brand: EN/BN name, image, sort order, optional schedule (cat.schedule_window when has_schedule) and per-channel visibility. One level of subcategories (parent must itself be top-level, service-enforced). A category hidden on a channel hides all its products there.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `brand_id` | uuid | NOT NULL |  |  |
| `parent_category_id` | uuid | null |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `description` | core.i18n_text | null |  |  |
| `image_key` | text | null |  | Object-storage key of the category image (resized variants derived by the media pipeline). |
| `sort_order` | integer | NOT NULL | `0` |  |
| `hidden_channels` | text[] | NOT NULL | `'{}'::text[]` | Channels on which the category (and therefore its products) is hidden (BR-CAT-002). |
| `has_schedule` | boolean | NOT NULL | `false` |  |
| `is_active` | boolean | NOT NULL | `true` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cat.course` · RLS

[FR-CAT-016, BR-CAT-018, FR-ORD-007] Tenant course list with fire order (default DRINK 1, STARTER 2, MAIN 3, DESSERT 4, seeded by the onboarding template). Products carry a default course; order lines may override it; hold/fire works per course.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `code` | text | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `fire_order` | smallint | NOT NULL |  | Course fire sequence (BR-CAT-018): lower fires first. Unique among active courses (uq_course_fire_order). |
| `archived_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cat.menu` · RLS

[FR-CAT-001, BR-CAT-001] A brand menu (e.g. Lunch, Dinner, Drinks) with channels and a weekly schedule (cat.schedule_window) in branch time; overnight ranges allowed. An item is orderable when at least one active menu containing it is active at the business time. is_always_on menus ignore schedules.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `brand_id` | uuid | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `description` | core.i18n_text | null |  |  |
| `channels` | text[] | NOT NULL | `ARRAY['QR'::text, 'KIOSK'::text, 'POS'::text, 'WAITER'::text, 'ONLINE'::text, 'PHONE'::text]` | Channels that show this menu (canonical channel values). |
| `is_always_on` | boolean | NOT NULL | `false` |  |
| `sort_order` | integer | NOT NULL | `0` |  |
| `is_active` | boolean | NOT NULL | `true` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cat.menu_branch` · RLS

[FR-CAT-001, FR-CAT-009] Branches a menu is published to. No active rows = every branch that serves the menu brand (org.branch_brand). Removal sets removed_at (app_runtime has no DELETE); re-adding clears it.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `menu_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `removed_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cat.menu_category` · RLS

[FR-CAT-001, FR-CAT-002] Categories shown in a menu, in menu order. A product is in a menu through its category; a category (hence product) may be in several menus. Menu and category belong to the same brand (service-enforced). Soft-removed with removed_at.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `menu_id` | uuid | NOT NULL |  |  |
| `category_id` | uuid | NOT NULL |  |  |
| `sort_order` | integer | NOT NULL | `0` |  |
| `removed_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cat.modifier` · RLS

[FR-CAT-005, BR-CAT-007, FR-KIT-002] One option of a modifier group: name, kitchen name, price delta (poisha; negative only if the group allows it and the line stays ≥ 0, BR-CAT-007), default flag (preselected; printed on KOT only if kitchen.print_default_modifiers), removal flag (rendered "NO …" on KDS/KOT) and optional station override.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `modifier_group_id` | uuid | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `kitchen_name` | core.i18n_text | null |  |  |
| `price_delta_minor` | bigint | NOT NULL | `0` |  |
| `is_default` | boolean | NOT NULL | `false` |  |
| `is_removal` | boolean | NOT NULL | `false` | Removal of an ingredient ("No onion"); KDS/KOT render it visually distinct (FR-KIT-002 AC-1). |
| `station_type_id` | uuid | null |  |  |
| `sort_order` | integer | NOT NULL | `0` |  |
| `is_active` | boolean | NOT NULL | `true` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cat.modifier_group` · RLS

[FR-CAT-005, BR-CAT-006, BR-CAT-007] Reusable choice group ("Choose your sauce", min 1 / max 1; "Add-ons", max 3). required = min_select > 0. allow_quantity lets the same modifier be chosen more than once; allow_negative_delta permits "No cheese −৳10" style deltas. The same validation runs on client and server (packages/domain).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `brand_id` | uuid | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `min_select` | smallint | NOT NULL | `0` |  |
| `max_select` | smallint | NOT NULL | `1` |  |
| `allow_quantity` | boolean | NOT NULL | `false` |  |
| `allow_negative_delta` | boolean | NOT NULL | `false` |  |
| `sort_order` | integer | NOT NULL | `0` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cat.product` · RLS

[FR-CAT-003, FR-CAT-004, BR-CAT-003, BR-CAT-004, FR-PRC-006] A sellable dish defined once per brand and sold on every channel: EN/BN names and descriptions, kitchen display name, SKU (unique per brand), base price (fallback when no price list matches, FR-PRC-001), tax category, default station type, default course, packaging-unit flag, up to 5 images. Draft master data: changes reach channels only through publishing (FR-CAT-012).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `brand_id` | uuid | NOT NULL |  |  |
| `category_id` | uuid | NOT NULL |  |  |
| `sku` | text | NOT NULL |  |  |
| `barcode` | text | null |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `short_description` | core.i18n_text | null |  |  |
| `long_description` | core.i18n_text | null |  |  |
| `kitchen_name` | core.i18n_text | null |  | Short name for KDS/KOT; falls back to name (FR-KIT-002). |
| `base_price_minor` | bigint | null |  | Base price in poisha (tenant currency). NULL when the product is sold only through variants (each variant has its own price). |
| `tax_category_id` | uuid | null |  | ref prc.tax_category (cross-context, no FK). Nullable in the draft; required to publish (BR-CAT-003, BR-PRC-005). |
| `default_station_type_id` | uuid | null |  | Default routing (FR-KIT-001 step 3). Required to publish (BR-CAT-003). Branch overrides: cat.station_routing. |
| `default_course_id` | uuid | null |  |  |
| `is_packaging_unit` | boolean | NOT NULL | `false` |  |
| `images` | jsonb | NOT NULL | `'[]'::jsonb` | Up to 5 images: [{"key": "<object key>", "alt": {"en": "…"}}]. Resized variants are derived by the media pipeline. |
| `prep_minutes` | smallint | null |  | Preparation estimate (FR-CAT-013, R2); optional in R1. |
| `sort_order` | integer | NOT NULL | `0` |  |
| `is_active` | boolean | NOT NULL | `true` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cat.product_component_route` · RLS

[FR-KIT-001] Component routing: additional station types a product is also prepared at (e.g. burger at GRILL plus its fries at FRY). Without active rows the product goes to exactly one station. Soft-removed with removed_at.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `product_id` | uuid | NOT NULL |  |  |
| `station_type_id` | uuid | NOT NULL |  |  |
| `component_name` | core.i18n_text | NOT NULL |  |  |
| `sort_order` | integer | NOT NULL | `0` |  |
| `removed_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cat.product_modifier_group` · RLS

[FR-CAT-005] Links a reusable modifier group to a product, with optional per-product min/max override. Soft-removed with removed_at.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `product_id` | uuid | NOT NULL |  |  |
| `modifier_group_id` | uuid | NOT NULL |  |  |
| `sort_order` | integer | NOT NULL | `0` |  |
| `min_select_override` | smallint | null |  |  |
| `max_select_override` | smallint | null |  |  |
| `removed_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cat.product_tag` · RLS

[FR-CAT-008] Allergen and dietary tags of a product (filters such as "Vegetarian" on the QR menu). Soft-removed with removed_at.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `product_id` | uuid | NOT NULL |  |  |
| `tag_id` | uuid | NOT NULL |  |  |
| `removed_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cat.schedule_window` · RLS

[FR-CAT-001, FR-CAT-002, FR-CAT-011, BR-CAT-001] Weekly time window of a menu, a category or (R2) a product, in the branch time zone. ends_at ≤ starts_at crosses midnight and belongs to the day it starts (22:00–02:00 on Friday is active at 01:30 Saturday). Soft-removed with removed_at.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `menu_id` | uuid | null |  |  |
| `category_id` | uuid | null |  |  |
| `product_id` | uuid | null |  |  |
| `day_of_week` | smallint | NOT NULL |  | ISO day of week (1 = Monday … 7 = Sunday) on which the window starts. |
| `starts_at` | time without time zone | NOT NULL |  |  |
| `ends_at` | time without time zone | NOT NULL |  |  |
| `removed_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cat.sold_out_state` · RLS

[FR-CAT-010, BR-CAT-012, FR-POS-011, FR-SYN-010] Current sold-out ("86") state of a product, variant or modifier at one branch (one row per target, upserted; history in the order of catalog.availability.changed events and the audit log). Toggling needs no republish and propagates within 5 s online / over the LAN offline. reset_at_day_close (default true) clears it at business-day close; until_at clears it at a time. reason STOCK is R3 (FR-CAT-017).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `product_id` | uuid | null |  |  |
| `variant_id` | uuid | null |  |  |
| `modifier_id` | uuid | null |  |  |
| `is_sold_out` | boolean | NOT NULL |  |  |
| `until_at` | timestamp with time zone | null |  |  |
| `reset_at_day_close` | boolean | NOT NULL | `true` |  |
| `reason` | text | NOT NULL | `'MANUAL'::text` |  |
| `note` | text | null |  |  |
| `set_by_user_id` | uuid | null |  |  |
| `set_by_device_id` | uuid | null |  |  |
| `set_at` | timestamp with time zone | NOT NULL |  | When the toggle happened (device time for offline toggles, FR-SYN-008). |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cat.station_routing` · RLS

[FR-KIT-001, BR-KIT-001, FR-CAT-003] Branch routing overrides. Resolution: branch product override → branch category override → product default station type (mapped to the branch station of that type) → branch default station (target BRANCH_DEFAULT). The resolved routing is snapshotted on the order item at submission and on the ticket item at fire (BR-KIT-002). Soft-removed with removed_at.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `target_kind` | text | NOT NULL |  |  |
| `product_id` | uuid | null |  |  |
| `category_id` | uuid | null |  |  |
| `station_id` | uuid | NOT NULL |  |  |
| `removed_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cat.tag` · RLS

[FR-CAT-008, BR-CAT-010, NFR-A11Y-001] Allergen and dietary tags. The default allergen set (gluten, crustaceans, eggs, fish, peanuts, soy, milk, nuts, celery, mustard, sesame, sulphites, lupin, molluscs) and dietary tags (vegetarian, vegan, spicy levels) are copied in at onboarding; HALAL is [Open Q-166]. Shown with text labels, never colour only. Restaurant-declared: customer channels show a disclaimer.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `kind` | text | NOT NULL |  |  |
| `code` | text | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `icon_key` | text | null |  |  |
| `spice_level` | smallint | null |  | Optional spicy level 1–5 for DIETARY spice tags. |
| `sort_order` | integer | NOT NULL | `0` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cat.variant` · RLS

[FR-CAT-004, BR-CAT-005] Size/variant with its own price (e.g. Regular ৳250 / Large ৳350). A product has zero or ≥ 2 active variants with exactly one default (count rule service-enforced; at most one default by index). An order line for a product with variants must name one (VARIANT_REQUIRED).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `product_id` | uuid | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `kitchen_name` | core.i18n_text | null |  |  |
| `sku_suffix` | text | null |  |  |
| `price_minor` | bigint | NOT NULL |  |  |
| `is_default` | boolean | NOT NULL | `false` |  |
| `sort_order` | integer | NOT NULL | `0` |  |
| `is_active` | boolean | NOT NULL | `true` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

## Schema `cfg`

### `cfg.business_template`

[FR-CFG-010, FR-PLT-012, BR-CFG-010, ADR-013 §8] PLATFORM-GLOBAL: platform-defined preset bundles per business type (CASUAL_DINING pilot; QSR, CAFE, CLOUD_KITCHEN later; FINE_DINING R3), versioned and shared by all tenants. Content: setting values, role template codes, sample stations and categories, document template defaults, reason codes. Applying one is a starting point, not a live link.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `code` | text | NOT NULL |  |  |
| `version_no` | integer | NOT NULL |  |  |
| `status` | text | NOT NULL | `'DRAFT'::text` |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `release` | text | NOT NULL |  |  |
| `content` | jsonb | NOT NULL |  | {"settings": [{"key", "level": "TENANT", "value"}], "role_templates": ["OWNER", …], "sample_station_types": [{"code", "name"}], "sample_categories": [{"en","bn"}], "document_templates": [{"kind", "paper_width_mm", "language_mode"}], "reason_codes": [{"action_type", "code", "label", "requires_note"}]}. Keys must exist in cfg.setting_definition (service-checked). |
| `published_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cfg.config_version` · RLS

[FR-CFG-007, FR-SYN-010, BR-SYN-015] Monotonic configuration version of a tenant. Every configuration change (setting value, document template, template application, enablement drain completion) increments it in the same transaction (UPDATE … RETURNING under the row lock) and stamps the new number on the changed rows; the outbox event config.settings.changed (name fixed in D-04) carries it. Devices and the edge agent keep it as their CONFIG cursor (syn.sync_cursor) and pull the delta of rows with a higher number.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `current_version` | bigint | NOT NULL | `0` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cfg.dependency_check` · RLS

[FR-CFG-006, BR-CFG-007, FR-PLT-012, FR-PLT-016, BR-PLT-014] Append-only log of dependency validations: on save of a setting with dependency rules, on catalog/branch publish, on template application, and of the go-live checklist (GO_LIVE_CHECKLIST, nine items). ORG's go-live command switches org.branch.operating_mode only after a PASS row for that branch in the same transaction; CFG stores no mode itself.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | null |  |  |
| `trigger_kind` | text | NOT NULL |  |  |
| `setting_key` | text | null |  |  |
| `proposed_value` | jsonb | null |  |  |
| `result` | text | NOT NULL |  |  |
| `items` | jsonb | NOT NULL |  | One element per rule or checklist item: {"code": "QR_ORDER_REQUIRES_TABLES" \| "GO_LIVE_5_PRINTERS_TESTED", "status": "PASS\|FAIL\|WARN", "message": {"en","bn"}, "fix_link": "/admin/…", "evidence": {…}}. FAIL items name what is missing (DEPENDENCY_MISSING: tables). |
| `rules_version` | text | NOT NULL |  | Version of the code-defined rule set (packages/domain/config) that produced the result. |
| `evaluated_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `evaluated_by_user_id` | uuid | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cfg.document_template` · RLS

[FR-CFG-009, BR-CFG-009, FR-BIL-005, FR-INT-001, FR-PLT-016] Editable parts of a printed document per tenant (branch_id NULL) or branch: header/footer text (EN/BN), logo, option toggles, paper width and language. The layout itself is code (layout_version, rendered by the edge agent, Bangla as raster). Mandatory legal fields of the VAT invoice (Mushak 6.3, [Verify] G-TAX) are listed in locked_fields and cannot be removed (FR-CFG-009 AC-2). Training receipts get the TRAINING marker from the renderer, not from the template.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | null |  |  |
| `kind` | text | NOT NULL |  |  |
| `paper_width_mm` | smallint | NOT NULL | `80` |  |
| `language_mode` | text | NOT NULL | `'BILINGUAL'::text` |  |
| `header_text` | core.i18n_text | null |  |  |
| `footer_text` | core.i18n_text | null |  |  |
| `logo_url` | text | null |  |  |
| `options` | jsonb | NOT NULL | `'{}'::jsonb` | Field toggles, e.g. {"show_table": true, "show_waiter": true, "show_qr_feedback": false, "show_customer_name": true}; toggles for locked fields are ignored. |
| `locked_fields` | text[] | NOT NULL | `'{}'::text[]` | Fields that must always print. The VAT_INVOICE CHECK guarantees the minimum set; the full legal list is fixed at G-TAX ([Verify]). |
| `layout_version` | text | NOT NULL |  |  |
| `is_active` | boolean | NOT NULL | `true` |  |
| `config_version_no` | bigint | NOT NULL |  |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `updated_by_user_id` | uuid | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cfg.drain_operation` · RLS

[FR-CFG-014, BR-CFG-014, FR-PLT-007, BR-PLT-009] Disabling a channel, module or fulfillment type (its *.enabled key set to false at branch or tenant level) starts a drain: new intake is rejected at once (CHANNEL_DISABLED / MODULE_NOT_ENABLED), in-flight orders, sessions and payments finish their lifecycle. DRAINING → DISABLED when nothing remains (AUTO_EMPTY) or an admin confirms (ADMIN_CONFIRMED), audited; re-enabling cancels it. Subscription expiry starts drains at the next business-day close (cause ENTITLEMENT_EXPIRED, system actor).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | null |  | Branch being drained; NULL = tenant-wide disable. |
| `setting_key` | text | NOT NULL |  |  |
| `cause` | text | NOT NULL |  |  |
| `status` | text | NOT NULL | `'DRAINING'::text` |  |
| `completion` | text | null |  |  |
| `in_flight_at_start` | jsonb | NOT NULL | `'{}'::jsonb` | Drain report counts when the drain started, e.g. {"orders": 3, "sessions": 2, "pending_payments": 0} (ADR-013 §7 drain report). |
| `in_flight_remaining` | jsonb | NOT NULL | `'{}'::jsonb` |  |
| `started_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `started_by_user_id` | uuid | null |  |  |
| `ended_at` | timestamp with time zone | null |  |  |
| `ended_by_user_id` | uuid | null |  |  |
| `config_version_no` | bigint | NOT NULL |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cfg.platform_setting_value`

[FR-CFG-001, FR-CFG-002, FR-CFG-007, ADR-013] PLATFORM-GLOBAL: append-only revisions of platform-level overrides of a default (incl. compliance locks) and plan-level values (plan defaults per plt.plan_version). Platform data shared by all tenants; written only by app_platform, audited in aud.platform_audit_entry. The current value per (key, level, plan version) is the latest revision whose effective_from ≤ now(); CLEAR removes the override.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `setting_key` | text | NOT NULL |  |  |
| `level` | text | NOT NULL |  |  |
| `plan_version_id` | uuid | null |  |  |
| `revision_no` | integer | NOT NULL |  |  |
| `change_kind` | text | NOT NULL | `'SET'::text` |  |
| `value` | jsonb | null |  |  |
| `is_locked` | boolean | NOT NULL | `false` | Compliance lock: no tenant level may override the key (FR-CFG-002 "Platform can lock keys for compliance"). |
| `effective_from` | timestamp with time zone | NOT NULL | `now()` |  |
| `reason` | text | NOT NULL |  |  |
| `changed_by_platform_user_id` | uuid | NOT NULL |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cfg.setting_definition`

[FR-CFG-001, FR-CFG-002, FR-CFG-008, BR-CFG-001, BR-CFG-003, ADR-013] PLATFORM-GLOBAL: the code-defined setting registry is identical for every tenant (key, type and schema, platform default, allowed and lockable levels, entitlement, dependencies, sensitivity, offline relevance, effective timing). Seeded by migrations; app_runtime reads only. Every key cites the requirement that needs it (ADR-013 sprawl control).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `key` | text | NOT NULL |  | Dotted snake_case key, e.g. ordering.acceptance_mode, channel.qr.enabled, payment.timing.kiosk. Names from FR-CFG-008 are authoritative; channel codes inside keys are lower-case (seed.md §3). |
| `owner_context` | text | NOT NULL |  | Context whose behaviour the key parameterises (permission prefix, e.g. ordering, cash, offline); that context reads the resolved value. |
| `name` | core.i18n_text | NOT NULL |  |  |
| `description` | text | null |  |  |
| `value_type` | text | NOT NULL |  |  |
| `value_schema` | jsonb | NOT NULL | `'{}'::jsonb` | JSON Schema (2020-12 subset) of the value: enum, minimum/maximum, items. Values are validated against it on save and again by the resolver (FR-CFG-001 AC-3). |
| `default_value` | jsonb | NOT NULL |  | Platform default (level PLATFORM), returned when no level sets a value (FR-CFG-001 AC-2). MONEY values are integer minor units (poisha). |
| `allowed_levels` | text[] | NOT NULL |  | Levels where a value may be written (BR-CFG-003); others get LEVEL_NOT_ALLOWED (FR-CFG-002 AC-2). |
| `lockable_levels` | text[] | NOT NULL | `'{}'::text[]` | Levels at which a value may be locked so that lower levels cannot override it (FR-CFG-002). PLATFORM = compliance lock by the platform. |
| `requires_feature_code` | text | null |  | Entitlement needed to set or use the key (plt.feature.code). Not entitled ⇒ the resolver returns the disabled value with source ENTITLEMENT (ADR-013 §3, BR-CFG-005). |
| `dependency_rules` | text[] | NOT NULL | `'{}'::text[]` | Codes of the code-defined dependency rules (FR-CFG-006) evaluated when the key is saved, e.g. QR_ORDER_REQUIRES_TABLES. Results are logged in cfg.dependency_check. |
| `sensitivity` | text | NOT NULL | `'NORMAL'::text` | NORMAL \| FINANCIAL \| SECURITY. FINANCIAL and SECURITY changes are applied on devices only at safe points (new order / new check) and always audited with before/after. |
| `is_offline_relevant` | boolean | NOT NULL | `false` | TRUE ⇒ included in the device and edge-agent config snapshot (FR-SYN-001, FR-SYN-010). |
| `applies_to` | text[] | NOT NULL | `'{SERVER}'::text[]` |  |
| `effective_timing` | text | NOT NULL | `'IMMEDIATE'::text` | IMMEDIATE \| NEXT_BUSINESS_DAY (applied from the next business-day open of the branch) \| SCHEDULED (effective_from required). |
| `fr_refs` | text[] | NOT NULL |  |  |
| `introduced_in` | text | NOT NULL | `'R1'::text` |  |
| `deprecated_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cfg.setting_value` · RLS

[FR-CFG-001, FR-CFG-002, FR-CFG-004, FR-CFG-005, FR-CFG-007, FR-CFG-008, BR-CFG-002, BR-CFG-003, BR-CFG-008, ADR-013] Append-only revisions of a tenant's setting values at TENANT, BRAND, BRANCH, CHANNEL (per branch) or DEVICE level. The value of a (key, level, scope) is its latest revision with effective_from ≤ now(); CLEAR removes the override, ROLLBACK restores an earlier value as a new revision (FR-CFG-007 AC-3). Resolution walks platform → plan → tenant → brand → branch → channel → device and stops at a locked value (BR-CFG-002). Before/after values are also written to aud.audit_entry in the same transaction (BR-CFG-008).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `setting_key` | text | NOT NULL |  |  |
| `level` | text | NOT NULL |  |  |
| `brand_id` | uuid | null |  |  |
| `branch_id` | uuid | null |  |  |
| `channel` | core.channel | null |  | CHANNEL level: the channel within branch_id (channel settings are per branch, e.g. ordering.acceptance_mode for QR in branch B, FR-CFG-001 AC-1). |
| `device_id` | uuid | null |  | DEVICE level: device of branch_id (composite FK keeps device and branch consistent). |
| `revision_no` | integer | NOT NULL |  |  |
| `change_kind` | text | NOT NULL | `'SET'::text` |  |
| `value` | jsonb | null |  | Typed JSON value, validated against setting_definition.value_schema; NULL only for CLEAR. MONEY = integer poisha; ROLE_MAP = {"<role code>": number \| null (unlimited)}. |
| `is_locked` | boolean | NOT NULL | `false` | Locks the key for all lower levels (FR-CFG-002); allowed only at the definition's lockable_levels and with config.setting.lock. |
| `effective_from` | timestamp with time zone | NOT NULL | `now()` | Scheduled activation (FR-CFG-007 AC-1); default now(). Scheduled revisions are shipped to devices with the delta and resolved by time on the device (same pure resolver as the server). |
| `config_version_no` | bigint | NOT NULL |  | cfg.config_version.current_version after this change; devices pull revisions above their cursor. |
| `rolled_back_to_revision_id` | uuid | null |  |  |
| `template_application_id` | uuid | null |  | Set when written by applying a business template (cfg.template_application). The FK is DEFERRABLE INITIALLY DEFERRED so the application row, whose result lists what was applied, may be inserted after its values in the same transaction. |
| `reason` | text | null |  |  |
| `changed_by_user_id` | uuid | null |  |  |
| `changed_by_platform_user_id` | uuid | null |  | Platform support writing under an approved READ_WRITE grant (support_grant_id required, FR-PLT-011). |
| `support_grant_id` | uuid | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cfg.template_application` · RLS

[FR-CFG-010, BR-CFG-010, FR-PLT-012] Append-only record of applying a business template to a tenant (or brand): existing values are kept unless is_overwrite; non-entitled parts are skipped and reported (FR-CFG-010 AC-2). Platform support may apply templates during onboarding under a grant.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `business_template_id` | uuid | NOT NULL |  |  |
| `level` | text | NOT NULL | `'TENANT'::text` |  |
| `brand_id` | uuid | null |  |  |
| `is_overwrite` | boolean | NOT NULL | `false` |  |
| `result` | jsonb | NOT NULL |  | Report: {"applied": [keys/items], "kept_existing": […], "skipped_not_entitled": […], "roles_created": […]}. |
| `config_version_no` | bigint | NOT NULL |  |  |
| `applied_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `applied_by_user_id` | uuid | null |  |  |
| `applied_by_platform_user_id` | uuid | null |  |  |
| `support_grant_id` | uuid | null |  |  |

## Schema `core`

### `core.consumer_inbox` · RLS

[NFR-REL-001, ADR-010, ADR-011] Inbox for idempotent event consumers (kitchen routing, notifications, sync fan-out, …). A consumer inserts (consumer, event_id) in the same transaction as its effect; a redelivered event hits the primary key and is skipped. Reporting projections use rpt.processed_event instead. Retention class E: 30 days, purged by app_platform.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `consumer` | text | NOT NULL |  | Stable consumer name, e.g. kitchen.ticket-router, notifications.dispatcher. |
| `event_id` | uuid | NOT NULL |  |  |
| `event_type` | text | NOT NULL |  |  |
| `processed_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `core.idempotency_record` · RLS

[FR-ORD-002, NFR-REL-002, ADR-008, CAND-18] Stored outcome per Idempotency-Key. Same key + different request_hash => 422 IDEMPOTENCY_KEY_REUSED; IN_PROGRESS => 409 REQUEST_IN_PROGRESS. Retained >= 72 h, then purged by a retention job (app_platform).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `principal_id` | uuid | NOT NULL |  |  |
| `idempotency_key` | uuid | NOT NULL |  | Client-supplied Idempotency-Key (= commandId for offline commands, sync/command-envelope.schema.json). |
| `operation_id` | text | NOT NULL |  |  |
| `request_hash` | bytea | NOT NULL |  |  |
| `status` | text | NOT NULL | `'IN_PROGRESS'::text` |  |
| `response_status` | integer | null |  |  |
| `response_body` | jsonb | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `completed_at` | timestamp with time zone | null |  |  |
| `expires_at` | timestamp with time zone | NOT NULL | `(now() + '72:00:00'::interval)` |  |

### `core.outbox_dead_letter` · RLS

[FR-PLT-010, CAND-10] Events a consumer could not process after retries; platform operators view and replay them (permission platform.event.replay, audited). Platform-only (app_platform).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `outbox_event_id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | null |  |  |
| `consumer` | text | NOT NULL |  |  |
| `failed_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `error` | text | NOT NULL |  |  |
| `replayed_at` | timestamp with time zone | null |  |  |
| `replayed_by_user_id` | uuid | null |  |  |

### `core.outbox_event` · RLS

[NFR-REL-001, ADR-010, FR-PLT-010] Transactional outbox: domain events written atomically with state changes and relayed to BullMQ/realtime by the worker (app_platform). Envelope = events/envelope.schema.json.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | null |  | Owning tenant; ref plt.tenant (no FK: core loads first). NULL only for platform-level events. |
| `branch_id` | uuid | null |  |  |
| `event_type` | text | NOT NULL |  |  |
| `event_version` | integer | NOT NULL | `1` |  |
| `aggregate_type` | text | NOT NULL |  |  |
| `aggregate_id` | uuid | NOT NULL |  |  |
| `aggregate_version` | integer | NOT NULL |  | Version of the aggregate after the change; consumers use it to drop duplicates and detect gaps (ADR-011). |
| `occurred_at` | timestamp with time zone | NOT NULL |  |  |
| `correlation_id` | uuid | null |  |  |
| `causation_id` | uuid | null |  |  |
| `payload` | jsonb | NOT NULL |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `published_at` | timestamp with time zone | null |  | Set by the relay after successful publish; NULL = pending. |
| `publish_attempts` | integer | NOT NULL | `0` |  |
| `last_error` | text | null |  |  |

## Schema `csh`

### `csh.business_day` · RLS

[FR-ORD-017, FR-CSH-008, BR-CSH-007, BR-SYN-019, BR-RPT-002, Q-404] Trading day of a branch, independent of calendar midnight. OPEN → CLOSING → CLOSED (CLOSING → OPEN on abort). At most one non-CLOSED day per branch (uq_business_day_current), so orders created while the previous day is still OPEN belong to it. Every order, check, payment, shift and movement is stamped with business_day_id. Close is blocked until all shifts are CLOSED, no payment is PENDING, every order is settled, voided or carried over (csh.business_day_carry_over), takeaway is resolved, and no sync conflict case is open (checked by the service across contexts). Figures of a CLOSED day are final.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_date` | date | NOT NULL |  | Calendar date the trading day is named after (branch time zone). Unique per branch for LIVE days. |
| `status` | text | NOT NULL | `'OPEN'::text` |  |
| `cutover_time` | time without time zone | NOT NULL | `'04:00:00'::time without time zone` | Snapshot of business_day.cutover_time (default 04:00 local) used to auto-select or auto-open the day and to carry over dine-in sessions that cross it (Q-404). |
| `opened_at` | timestamp with time zone | NOT NULL |  |  |
| `opened_by_user_id` | uuid | null |  |  |
| `is_auto_opened` | boolean | NOT NULL | `false` |  |
| `closing_started_at` | timestamp with time zone | null |  |  |
| `closing_started_by_user_id` | uuid | null |  |  |
| `closed_at` | timestamp with time zone | null |  |  |
| `closed_by_user_id` | uuid | null |  |  |
| `is_auto_closed` | boolean | NOT NULL | `false` |  |
| `close_summary` | jsonb | null |  | Day-close summary snapshot (printable/exportable, FR-CSH-008 AC-3): shift list, carried-over orders, acknowledged sync backlog, totals. Settings-style document, not queried relationally. |
| `is_training` | boolean | NOT NULL | `false` | Copied from org.branch.operating_mode = TRAINING (FR-PLT-016). The branch must have no non-CLOSED training day when it goes LIVE (purged or closed first). |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `csh.business_day_carry_over` · RLS

[FR-CSH-008, Q-404, Q-221] Append-only list of orders carried over at day close: dine-in sessions that cross the cutoff carry over automatically; unpaid takeaway or other open orders only with a manager reason. The order keeps its original business_day_id; its revenue falls on the business day its check is settled (Q-221). Listed on the day-close summary.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  | The day being closed (the day the order is carried over FROM). |
| `order_id` | uuid | NOT NULL |  | ref ord.order (cross-context, no FK). |
| `dining_session_id` | uuid | null |  | ref ord.dining_session (cross-context, no FK); set for AUTO_DINE_IN_SESSION. |
| `kind` | text | NOT NULL |  |  |
| `reason` | text | null |  |  |
| `decided_by_user_id` | uuid | null |  |  |
| `approval_id` | uuid | null |  |  |
| `occurred_at` | timestamp with time zone | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `csh.cash_count` · RLS

[FR-CSH-002, FR-CSH-005, Q-006] Append-only drawer count: opening float, closing count, or a recount after a cancelled close. A recount is a new row; csh.shift.opening_count_id / closing_count_id point at the count that was used. Closing counts also carry the card terminal settlement-slip total and the MFS total for non-cash variance.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `shift_id` | uuid | NOT NULL |  |  |
| `count_kind` | text | NOT NULL |  |  |
| `count_method` | text | NOT NULL |  | DENOMINATION (lines in csh.denomination_count, which must sum to cash_total_minor) or TOTAL, per configuration (FR-CSH-002 AC-3). |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `cash_total_minor` | bigint | NOT NULL |  |  |
| `card_slip_total_minor` | bigint | null |  | Total printed on the standalone terminal's settlement slip (Q-006). |
| `mfs_total_minor` | bigint | null |  |  |
| `left_in_drawer_minor` | bigint | null |  | Cash left in the drawer for the next shift (becomes its previous_left_in_drawer_minor). |
| `counted_by_user_id` | uuid | NOT NULL |  |  |
| `device_id` | uuid | NOT NULL |  |  |
| `note` | text | null |  |  |
| `occurred_at` | timestamp with time zone | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `csh.cash_movement` · RLS

[FR-CSH-003, FR-CSH-004, FR-CSH-009, FR-PAY-002, FR-PAY-010, FR-PAY-011, BR-CSH-002, BR-CSH-003, ADR-009] Append-only, signed record of every cash change in a drawer: opening float, cash sale (the applied amount, never the change), cash-sale void, cash refund, paid-in, paid-out, drop to safe, no-sale drawer open (amount 0) and corrections (opposite movement with a reason). Expected cash of a shift = Σ amount_minor. Mistakes are never edited: a CORRECTION references the movement it reverses.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `shift_id` | uuid | NOT NULL |  |  |
| `register_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  |  |
| `kind` | text | NOT NULL |  |  |
| `amount_minor` | bigint | NOT NULL |  | Signed poisha: positive = into the drawer, negative = out of it; 0 only for NO_SALE (chk_cash_movement_sign). |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `reason_code` | text | null |  | Configurable reason list (FR-CSH-003 AC-1, FR-AUD-003); required for paid-in/out, drop, no-sale, void and correction. |
| `note` | text | null |  |  |
| `payment_id` | uuid | null |  | ref pay.payment (cross-context, no FK). One CASH_SALE and at most one CASH_SALE_VOID per payment (uq_cash_movement_payment). |
| `refund_id` | uuid | null |  | ref pay.refund (cross-context, no FK). Cash refunds need an OPEN shift and are executed online only (Q-160). |
| `reverses_movement_id` | uuid | null |  |  |
| `approval_id` | uuid | null |  | Manager override, e.g. paid-out above the threshold (pilot default ৳500 per entry for CASHIER, Q-227) or no-sale by a role without cash.drawer.no_sale. |
| `witness_user_id` | uuid | null |  | Second user witnessing a drop to safe (FR-CSH-009, R2). |
| `created_by_user_id` | uuid | NOT NULL |  |  |
| `device_id` | uuid | NOT NULL |  |  |
| `occurred_at` | timestamp with time zone | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `csh.denomination_count` · RLS

[FR-CSH-002, FR-CSH-005] Append-only lines of a DENOMINATION count: BDT notes 2, 5, 10, 20, 50, 100, 200, 500, 1000 and coins 1, 2, 5 ([Verify] current legal tender; the list is configuration, not schema). Σ amount_minor = csh.cash_count.cash_total_minor (SI-CSH-05).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `cash_count_id` | uuid | NOT NULL |  |  |
| `denomination_minor` | bigint | NOT NULL |  | Face value in poisha (৳500 note = 50000). |
| `kind` | text | NOT NULL |  |  |
| `quantity` | integer | NOT NULL |  |  |
| `amount_minor` | bigint | NOT NULL | `(denomination_minor * quantity)` |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `csh.register` · RLS

[FR-CSH-001, FR-BIL-005, BR-BIL-012, BR-PAY-002] A cash drawer of a branch, bound to at most one POS device at a time. The register code is part of the invoice-series prefix <branch code>-<register code> (bil.invoice_series), so it never changes once an invoice was issued (service-enforced). A device without a register can take orders but not cash. Master data: no training flag.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `code` | text | NOT NULL |  | Short register code, unique per branch (e.g. R1, R2). Immutable after the first invoice of its series (SI-CSH-02). |
| `name` | text | NOT NULL |  |  |
| `device_id` | uuid | null |  | Currently bound POS device (role mode POS, same branch by composite FK). One active binding per device (uq_register_device); rebinding requires unbinding first (FR-CSH-001 AC-1). Binding changes are audited. |
| `bound_at` | timestamp with time zone | null |  |  |
| `drawer_printer_id` | uuid | null |  | Receipt printer that kicks this drawer (FR-INT-002, Q-312: drawer via receipt printer); same branch. |
| `is_active` | boolean | NOT NULL | `true` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `csh.shift` · RLS

[FR-CSH-002, FR-CSH-005, FR-CSH-006, BR-CSH-001, BR-CSH-004, BR-CSH-005, Q-210, Q-227, Q-006] One cashier's accountability period on one register: OPEN → CLOSING → CLOSED, or CLOSING → PENDING_APPROVAL → CLOSED when a variance exceeds the threshold (CLOSING → OPEN on cancel). At most one non-CLOSED shift per register (uq_shift_register_open). Default mode SINGLE_CASHIER: one drawer, one cashier; handover = count + close, then the next cashier opens a new shift. Expected cash = Σ csh.cash_movement.amount_minor of the shift (opening float included). Closed offline: the server recomputes the variance on sync and raises a conflict case on any difference (FR-CSH-005 AC-4).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `register_id` | uuid | NOT NULL |  | Register (same branch). Cash payments require an OPEN shift on the capturing device's register (BR-PAY-002). |
| `business_day_id` | uuid | NOT NULL |  |  |
| `cashier_user_id` | uuid | NOT NULL |  | Accountable cashier. In SHARED_DRAWER mode (config cash.shift_mode, default off) further cashiers are listed in csh.shift_member. |
| `shift_mode` | text | NOT NULL | `'SINGLE_CASHIER'::text` | Snapshot of cash.shift_mode at open (Q-210: SINGLE_CASHIER default). |
| `status` | text | NOT NULL | `'OPEN'::text` |  |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `opened_at` | timestamp with time zone | NOT NULL |  |  |
| `opened_device_id` | uuid | NOT NULL |  |  |
| `opening_count_id` | uuid | null |  |  |
| `opening_float_minor` | bigint | NOT NULL |  |  |
| `previous_left_in_drawer_minor` | bigint | null |  | Amount the previous shift of this register left in the drawer; differences to the opening count are recorded as opening_variance_minor (FR-CSH-002). |
| `opening_variance_minor` | bigint | null |  |  |
| `closing_started_at` | timestamp with time zone | null |  |  |
| `closing_count_id` | uuid | null |  |  |
| `expected_cash_minor` | bigint | null |  | Server-computed expected cash at count time = Σ cash_movement.amount_minor (float + cash sales − voids − cash refunds + paid-ins − paid-outs − drops). Hidden from the cashier until submitted when is_blind_close (FR-CSH-010, R2). |
| `counted_cash_minor` | bigint | null |  |  |
| `cash_variance_minor` | bigint | null |  |  |
| `expected_card_minor` | bigint | null |  | Σ CARD_EXTERNAL payments captured in this shift (not voided); compared with card_slip_total_minor from the terminal settlement slip (Q-006, FR-CSH-005 AC-5). |
| `card_slip_total_minor` | bigint | null |  |  |
| `card_variance_minor` | bigint | null |  |  |
| `left_in_drawer_minor` | bigint | null |  |  |
| `variance_threshold_minor` | bigint | NOT NULL | `10000` | Snapshot of the variance threshold applied (pilot default ±৳100 = 10000 poisha, Q-227). \|variance\| above it needs variance_approval_id (cash.shift.approve_variance; approver ≠ cashier unless self-approval allowed, flagged in iam.approval). |
| `variance_note` | text | null |  |  |
| `variance_approval_id` | uuid | null |  | iam.approval of the manager who approved the variance (PENDING_APPROVAL → CLOSED, event cash.shift.variance_approved). |
| `is_blind_close` | boolean | NOT NULL | `false` |  |
| `closed_at` | timestamp with time zone | null |  |  |
| `closed_by_user_id` | uuid | null |  |  |
| `closed_device_id` | uuid | null |  |  |
| `is_closed_offline` | boolean | NOT NULL | `false` |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `csh.shift_member` · RLS

[FR-CSH-002, Q-210] Additional cashiers of a SHARED_DRAWER shift (mode off by default). Empty in SINGLE_CASHIER mode (service-enforced).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `shift_id` | uuid | NOT NULL |  |  |
| `user_id` | uuid | NOT NULL |  |  |
| `joined_at` | timestamp with time zone | NOT NULL |  |  |
| `left_at` | timestamp with time zone | null |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `csh.z_report` · RLS

[FR-CSH-007, FR-RPT-007, FR-RPT-014] Append-only Z report produced when a shift closes: gross/net sales, discounts, voids, refunds, VAT, service charge, payments by method, expected/counted cash and variance, paid-ins/outs, no-sale count, orders and guests, using the published metric definitions (FR-RPT-014). Numbered sequentially per register (training reports are unnumbered). X reports are computed on demand and not stored. Reprints are marked COPY and audited (aud), not stored here.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `register_id` | uuid | NOT NULL |  |  |
| `shift_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  |  |
| `z_no` | integer | null |  |  |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `totals` | jsonb | NOT NULL |  | Snapshot of the Z figures (keys = metric codes of rpt.metric_definition). Must equal the sum of the shift's payments and movements (FR-CSH-007 AC-1, SI-CSH-09). |
| `metric_definitions_version` | text | NOT NULL |  |  |
| `generated_at` | timestamp with time zone | NOT NULL |  |  |
| `generated_by_user_id` | uuid | NOT NULL |  |  |
| `device_id` | uuid | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

## Schema `cus`

### `cus.consent` · RLS

[FR-CUS-008, BR-CUS-002, NFR-PRIV-001] Append-only consent history per purpose: granted or withdrawn, when, through which channel, and the version of the wording shown. Current consent = latest row per (customer, purpose); no row = not consented. Operational messages (OTP, order ready) need no marketing consent ([Verify] BD law). Consent changes are also audited (aud). Contains no personal data itself, so it survives anonymization.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `customer_id` | uuid | NOT NULL |  |  |
| `purpose` | text | NOT NULL |  | MARKETING_SMS, MARKETING_EMAIL (R1 capture; campaigns R4), RECEIPT_SMS (digital receipt, R2). |
| `is_granted` | boolean | NOT NULL |  |  |
| `source_channel` | text | NOT NULL |  |  |
| `wording_version` | text | NOT NULL |  |  |
| `recorded_by_user_id` | uuid | null |  |  |
| `device_id` | uuid | null |  |  |
| `occurred_at` | timestamp with time zone | NOT NULL |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cus.customer_profile` · RLS

[FR-CUS-001, FR-CUS-002, FR-CUS-008, BR-CUS-001, BR-CUS-003, NFR-PRIV-002, NFR-PRIV-003, Q-219] A customer known to ONE tenant (the same phone at two tenants = two profiles). Phone normalized to E.164 and unique per tenant among active profiles. R1 keeps the minimum: phone, optional name, e-mail, language and notes (e.g. allergies; visible only with permission). Orders reference the profile (ord, cross-context). Erasure anonymizes the row in place (status ANONYMIZED, personal fields NULL); financial records keep only legally required buyer fields (BR-CUS-003). Customer authentication (OTP accounts) is IAM and R2.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `phone_e164` | text | null |  | PII (classification: personal-contact). E.164, e.g. +8801712345678; "01712-345678" normalizes to the same value (FR-CUS-001 AC-1). |
| `display_name` | text | null |  | PII (personal-contact). Optional. |
| `email` | text | null |  | PII (personal-contact). Optional. |
| `preferred_locale` | text | null |  |  |
| `notes` | text | null |  | PII (personal-sensitive: may contain allergies/health notes). Readable only with customers.profile.edit/view_history; never exported without customers.data.export. |
| `status` | text | NOT NULL | `'ACTIVE'::text` |  |
| `first_seen_branch_id` | uuid | null |  |  |
| `source_channel` | core.channel | null |  |  |
| `created_by_user_id` | uuid | null |  |  |
| `anonymized_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `cus.data_subject_request` · RLS

[FR-CUS-008, BR-CUS-003, NFR-PRIV-002, FR-AUD-001] A customer's erasure or export request, handled within the SLA (due_at, NFR-PRIV-002) by OWNER/ORG_ADMIN (customers.data.erase / customers.data.export, audited). ERASURE anonymizes the profile and asks every context holding the customer reference (ord takeaway name/phone, bil buyer fields where not legally required, ntf) to anonymize; financial records keep non-personal data. RECEIVED → VERIFIED → IN_PROGRESS → COMPLETED, or REJECTED.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `customer_id` | uuid | null |  |  |
| `request_type` | text | NOT NULL |  |  |
| `status` | text | NOT NULL | `'RECEIVED'::text` |  |
| `requester_phone_e164` | text | null |  | PII (personal-contact): contact of the requester while the request is open; cleared on completion (chk_data_subject_request_completed). |
| `received_via` | text | NOT NULL |  |  |
| `received_at` | timestamp with time zone | NOT NULL |  |  |
| `due_at` | timestamp with time zone | NOT NULL |  |  |
| `recorded_by_user_id` | uuid | NOT NULL |  |  |
| `verified_by_user_id` | uuid | null |  |  |
| `verified_at` | timestamp with time zone | null |  |  |
| `completed_by_user_id` | uuid | null |  |  |
| `completed_at` | timestamp with time zone | null |  |  |
| `rejection_reason` | text | null |  |  |
| `result` | jsonb | null |  | Per-context outcome {"ord": "ANONYMIZED", "bil": "RETAINED_LEGAL", …}; no personal data. |
| `export_object_key` | text | null |  | Object-store key of the export file (encrypted, short-lived link); EXPORT only. |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

## Schema `iam`

### `iam.app_user` · RLS

[FR-IAM-001, FR-IAM-007, FR-IAM-013, BR-PLT-001, BR-IAM-011, BR-IAM-012, BR-IAM-017] A tenant staff identity. Login identifier is email or phone (E.164), each unique within the tenant; PIN-only users have neither. Users are deactivated, never deleted, once referenced (BR-IAM-017); deactivation revokes all sessions. Exactly one OWNER per tenant (is_tenant_owner; ownership transfer needs the platform). Credentials live in separate tables so that app_readonly never sees secrets. Counted against limit.users (FR-PLT-006).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `email` | text | null |  | Login e-mail, unique per tenant (case-insensitive). The same e-mail may exist in other tenants (identities are per tenant, Q-167). |
| `phone` | text | null |  |  |
| `preferred_locale` | text | null |  |  |
| `status` | text | NOT NULL | `'ACTIVE'::text` |  |
| `is_tenant_owner` | boolean | NOT NULL | `false` | TRUE for the single OWNER account (BR-PLT-001); at most one per tenant by index, at least one by the service. |
| `failed_login_count` | integer | NOT NULL | `0` |  |
| `locked_until` | timestamp with time zone | null |  | Web-login lockout: 5 failures → 15 min with exponential backoff (FR-IAM-007). PIN lockouts are per device: iam.device_pin_lockout. |
| `last_login_at` | timestamp with time zone | null |  |  |
| `deactivated_at` | timestamp with time zone | null |  |  |
| `deactivation_reason` | text | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `iam.approval` · RLS

[FR-IAM-006, BR-IAM-009, BR-IAM-010, Q-104] Append-only record of a manager override: who approved which permission for which exact command (command_id = Idempotency-Key, command_hash = SHA-256 of the canonical request) and why. Written in the same transaction as the approved command, so it is single-use by construction (unique tenant_id + command_id). Self-approval (OWNER/BRANCH_MANAGER, approvals.self_approval_allowed) is flagged is_self_approved and listed in the exceptions report. Failed approval attempts go to the audit log only.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | null |  |  |
| `requested_by_user_id` | uuid | NOT NULL |  |  |
| `approver_user_id` | uuid | NOT NULL |  |  |
| `permission_code` | text | NOT NULL |  |  |
| `command_id` | uuid | NOT NULL |  |  |
| `command_type` | text | NOT NULL |  | OpenAPI operationId of the approved command (e.g. ord_voidItem). |
| `command_hash` | bytea | NOT NULL |  |  |
| `target_type` | text | null |  |  |
| `target_id` | uuid | null |  | Aggregate the command acts on (cross-context ref, no FK), e.g. ord.order_item, bil.check. |
| `reason` | text | NOT NULL |  |  |
| `verification_method` | text | NOT NULL |  |  |
| `device_id` | uuid | null |  |  |
| `is_self_approved` | boolean | NOT NULL |  |  |
| `occurred_at` | timestamp with time zone | NOT NULL |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `iam.device_pin_lockout` · RLS

[FR-IAM-002, BR-IAM-004] Failed PIN attempts of one user on one device: 5 failures lock that user on that device for 5 minutes and alert the manager. Offline failures are enforced on the device and reported on sync.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `user_id` | uuid | NOT NULL |  |  |
| `device_id` | uuid | NOT NULL |  |  |
| `failed_count` | integer | NOT NULL | `0` |  |
| `last_failed_at` | timestamp with time zone | null |  |  |
| `locked_until` | timestamp with time zone | null |  |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `iam.device_user_session` · RLS

[FR-IAM-002, FR-IAM-008, BR-IAM-003, FR-ORD-021] A PIN sign-in of one user on one registered device (device credential + PIN = two factors). The id is a client UUIDv7, so sessions started offline sync without collision; started_at is the device time (design-conventions §1.4 occurred_at). Requests carry the device credential plus this session id; operational records attribute user_id and device_id from it. Auto-lock after device.auto_lock_minutes ends or locks the session on the device.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `device_id` | uuid | NOT NULL |  |  |
| `user_id` | uuid | NOT NULL |  |  |
| `started_at` | timestamp with time zone | NOT NULL |  |  |
| `started_connectivity` | text | NOT NULL | `'ONLINE'::text` |  |
| `last_activity_at` | timestamp with time zone | NOT NULL |  |  |
| `ended_at` | timestamp with time zone | null |  |  |
| `end_reason` | text | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `iam.login_challenge` · RLS

[FR-IAM-009, FR-IAM-007] Second login step after a correct password for a user with ACTIVE MFA: valid 5 minutes, void after 5 wrong codes (each also counts towards the FR-IAM-007 lockout). Single use. Retention: deleted 24 h after expiry.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `user_id` | uuid | NOT NULL |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `expires_at` | timestamp with time zone | NOT NULL |  |  |
| `failed_count` | integer | NOT NULL | `0` |  |
| `completed_at` | timestamp with time zone | null |  |  |

### `iam.mfa_factor` · RLS

[FR-IAM-009, BR-IAM-013, BR-IAM-020] TOTP factor of a tenant admin-web user (CR-007): mandatory for OWNER and ORG_ADMIN from R1, optional for others. PENDING until the first code is confirmed (enrolment expires after 15 min); at most one ACTIVE factor per user. last_used_step blocks replay of a code within its 30 s step. Not readable by app_readonly.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `user_id` | uuid | NOT NULL |  |  |
| `kind` | text | NOT NULL | `'TOTP'::text` |  |
| `status` | text | NOT NULL | `'PENDING'::text` |  |
| `totp_secret_enc` | bytea | NOT NULL |  | TOTP seed encrypted with a KMS data key (envelope encryption, as plt.platform_mfa_factor); the plaintext seed is shown once at enrolment and never stored. |
| `last_used_step` | bigint | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `confirmed_at` | timestamp with time zone | null |  |  |
| `revoked_at` | timestamp with time zone | null |  |  |
| `revoke_reason` | text | null |  |  |

### `iam.mfa_recovery_code` · RLS

[FR-IAM-009, BR-IAM-020] Ten single-use recovery codes per enrolment, stored as argon2id hashes (the codes are shown once). Regenerating or resetting MFA revokes every unused code of the user. Not readable by app_readonly.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `user_id` | uuid | NOT NULL |  |  |
| `factor_id` | uuid | NOT NULL |  |  |
| `code_hash` | text | NOT NULL |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `used_at` | timestamp with time zone | null |  |  |
| `revoked_at` | timestamp with time zone | null |  |  |

### `iam.password_credential` · RLS

[FR-IAM-001, FR-IAM-007, BR-IAM-011] Password verifier of a web user (argon2id PHC string). Length ≥ 10 and blocklist are checked by the service before hashing; no forced rotation (NIST-aligned). Not readable by app_readonly.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `user_id` | uuid | NOT NULL |  |  |
| `password_hash` | text | NOT NULL |  |  |
| `changed_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `must_change` | boolean | NOT NULL | `false` |  |

### `iam.permission`

[FR-IAM-003, FR-IAM-005, BR-IAM-008] PLATFORM-GLOBAL: the code-defined, versioned permission catalog (permissions-matrix) is identical for every tenant and is seeded by migrations. Tenant roles reference it by code. PLATFORM-realm permissions (platform.*) can never be granted to tenant roles.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `code` | text | NOT NULL |  |  |
| `context` | text | NOT NULL |  |  |
| `description` | core.i18n_text | NOT NULL |  |  |
| `realm` | text | NOT NULL | `'TENANT'::text` |  |
| `introduced_in` | text | NOT NULL |  | Application release that introduced the permission; new permissions default to OFF for custom roles (FR-IAM-003). |
| `deprecated_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `iam.pin_credential` · RLS

[FR-IAM-002, BR-IAM-003, BR-IAM-004, FR-SYN-001] Device PIN verifier (4–6 digits) as a slow salted argon2id hash. The verifier (never the PIN) is cached on ACTIVE devices of the user's branches for offline sign-in. PIN uniqueness across users is not enforced (Q-170 open; salted hashes cannot be compared). Revoking a device sets must_change for every user whose verifier was cached on it and their old PIN is refused (BR-IAM-018); approvers need ≥ 6 digits (BR-IAM-019, service-checked). Not readable by app_readonly.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `user_id` | uuid | NOT NULL |  |  |
| `pin_hash` | text | NOT NULL |  |  |
| `set_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `set_by_user_id` | uuid | null |  |  |
| `must_change` | boolean | NOT NULL | `false` |  |

### `iam.role` · RLS

[FR-IAM-003, BR-IAM-005, BR-IAM-006] A tenant role: a copy of a platform template or a custom role. The OWNER role cannot be archived or edited away (BR-PLT-001). Users may hold several roles; effective permissions are the union.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `code` | text | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `source_template_id` | uuid | null |  |  |
| `is_owner_role` | boolean | NOT NULL | `false` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `iam.role_assignment` · RLS

[FR-IAM-004, BR-IAM-005, BR-IAM-006, BR-IAM-007] A role held by a user within a scope: whole TENANT, one BRAND, or listed BRANCHES (iam.role_assignment_branch). Authorization = permission ∧ scope; queries are filtered to the scope in the application, RLS adds tenant isolation. Revoked, never deleted.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `user_id` | uuid | NOT NULL |  |  |
| `role_id` | uuid | NOT NULL |  |  |
| `scope_type` | text | NOT NULL |  |  |
| `brand_id` | uuid | null |  |  |
| `granted_by_user_id` | uuid | null |  |  |
| `granted_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `revoked_at` | timestamp with time zone | null |  |  |
| `revoked_by_user_id` | uuid | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `iam.role_assignment_branch` · RLS

[FR-IAM-004, BR-ORG-014] Branches of a BRANCHES-scoped role assignment (only for scope_type = BRANCHES, service-enforced). Branch groups (R4) will resolve to these concrete branch IDs.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `role_assignment_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `removed_at` | timestamp with time zone | null |  | Set when the link is removed (app_runtime has no DELETE). NULL = active. Re-adding the same link clears it (upsert on the primary key); the change history is in aud.audit_entry. |

### `iam.role_permission` · RLS

[FR-IAM-003, BR-IAM-006] Permissions granted to a tenant role. A user cannot grant a permission they do not hold; PLATFORM-realm permissions are rejected (service-enforced).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `role_id` | uuid | NOT NULL |  |  |
| `permission_code` | text | NOT NULL |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `removed_at` | timestamp with time zone | null |  | Set when the link is removed (app_runtime has no DELETE). NULL = active. Re-adding the same link clears it (upsert on the primary key); the change history is in aud.audit_entry. |

### `iam.role_template`

[FR-IAM-003] PLATFORM-GLOBAL: platform-maintained role templates (OWNER, ORG_ADMIN, BRANCH_MANAGER, SUPERVISOR, CASHIER, WAITER, HOST, KITCHEN_MANAGER, KITCHEN_STAFF, BARTENDER, EXPO, PACKER, …) shared by all tenants; tenants copy them into iam.role.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `code` | text | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `description` | text | null |  |  |
| `is_owner` | boolean | NOT NULL | `false` |  |
| `sort_order` | integer | NOT NULL | `0` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `iam.role_template_permission`

[FR-IAM-003] PLATFORM-GLOBAL: default permissions of each platform role template (the permissions-matrix defaults), shared by all tenants.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `role_template_id` | uuid | NOT NULL |  |  |
| `permission_code` | text | NOT NULL |  |  |

### `iam.staff_branch_assignment` · RLS

[FR-IAM-013, BR-IAM-003] Branches a staff member works at. PIN sign-in is accepted only on ACTIVE devices of these branches, and PIN verifiers are cached only on those devices. Separate from role-assignment scope (what they may do).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `user_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `removed_at` | timestamp with time zone | null |  | Set when the link is removed (app_runtime has no DELETE). NULL = active. Re-adding the same link clears it (upsert on the primary key); the change history is in aud.audit_entry. |

### `iam.staff_profile` · RLS

[FR-IAM-013, BR-IAM-017] Staff details for a user: full name, short display name (KDS, receipts, audit views), employee code (unique per tenant), photo. Active status lives on iam.app_user. Attendance and HR fields are EMP R2+.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `user_id` | uuid | NOT NULL |  |  |
| `full_name` | text | NOT NULL |  |  |
| `display_name` | text | NOT NULL |  |  |
| `employee_code` | text | null |  |  |
| `photo_url` | text | null |  |  |
| `job_title` | text | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `iam.staff_session` · RLS

[FR-IAM-001, FR-IAM-008, BR-IAM-002, BR-IAM-012] Admin-web session behind an HttpOnly, Secure, SameSite cookie (only the SHA-256 of the token stored). Idle timeout 30 min, absolute 12 h by default (configurable within bounds, hard cap 24 h). The cookie is scoped to the tenant subdomain, so lookup runs in the tenant context. Permissions are resolved server-side per request, never stored in the client. mfa_verified_at is set when the login passed the MFA step (FR-IAM-009); enrolment_only = true limits a mandatory-MFA user without a factor to the enrolment operations (MFA_ENROLMENT_REQUIRED elsewhere).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `user_id` | uuid | NOT NULL |  |  |
| `token_hash` | bytea | NOT NULL |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `last_seen_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `idle_expires_at` | timestamp with time zone | NOT NULL |  |  |
| `absolute_expires_at` | timestamp with time zone | NOT NULL |  |  |
| `revoked_at` | timestamp with time zone | null |  |  |
| `revoke_reason` | text | null |  |  |
| `mfa_verified_at` | timestamp with time zone | null |  |  |
| `enrolment_only` | boolean | NOT NULL | `false` |  |
| `ip` | inet | null |  |  |
| `user_agent` | text | null |  |  |

### `iam.user_action_token` · RLS

[FR-IAM-007, FR-PLT-001, FR-NTF-003] Single-use invitation and password-reset tokens (only the SHA-256 stored). Reset links are valid 30 minutes; a successful reset revokes all sessions. Invitations (manual link in R1) are valid ≤ 7 days. The link carries the tenant subdomain, so lookup runs in the tenant context.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `user_id` | uuid | NOT NULL |  |  |
| `purpose` | text | NOT NULL |  |  |
| `token_hash` | bytea | NOT NULL |  |  |
| `delivery_channel` | text | NOT NULL |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `expires_at` | timestamp with time zone | NOT NULL |  |  |
| `used_at` | timestamp with time zone | null |  |  |

## Schema `intg`

### `intg.fiscal_device_port` · RLS

[FR-INT-013, FR-BIL-011, Q-317, Q-008] Per-branch configuration of the FiscalPort (EFD/SDC). R1 ships the port with the adapter disabled: the CHECK chk_fiscal_device_port_r1_disabled keeps is_enabled false until the R2 migration (device integration, G-TAX) drops it. When enabled, the fiscal device's number governs the invoice number (offline-and-sync §9.1).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `integration_account_id` | uuid | null |  |  |
| `device_kind` | text | NOT NULL | `'NONE'::text` |  |
| `is_enabled` | boolean | NOT NULL | `false` |  |
| `device_serial` | text | null |  |  |
| `host_device_id` | uuid | null |  | Device the fiscal unit is attached to (normally the edge agent host), same branch. |
| `notes` | text | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `intg.integration_account` · RLS

[FR-INT-013, BR-INT-002, FR-INT-004, FR-INT-005, FR-INT-006, FR-INT-007, Q-223] A tenant's (optionally branch-specific) account with an external provider. Credentials live only in the secret manager; this row holds a secret_ref, never a secret, and no API ever returns secret material. In R1 only the fiscal-device account kind is used (disabled); payment gateways, SMS and email arrive in R2. Managed with integrations.account.manage (sensitive, audited).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | null |  |  |
| `kind` | text | NOT NULL |  |  |
| `provider` | text | NOT NULL |  | Provider code, e.g. SSLCOMMERZ, BKASH, NAGAD, SMS provider code ([Open Q-222]), FISCAL_EFD. Vendor API facts are [Verify]. |
| `mode` | text | NOT NULL | `'SANDBOX'::text` |  |
| `status` | text | NOT NULL | `'DRAFT'::text` |  |
| `display_name` | text | NOT NULL |  |  |
| `merchant_ref` | text | null |  | Provider-side merchant / store identifier (not secret). Used to route inbound callbacks to the tenant before a tenant context exists (intg.resolve_integration_account). |
| `secret_ref` | text | null |  | Reference to the secret in the secret manager, e.g. secret://tenants/<tenant-id>/bkash/live. The CHECK rejects anything that is not a reference URI. |
| `public_config` | jsonb | NOT NULL | `'{}'::jsonb` | Non-secret adapter settings (endpoints, timeouts, circuit-breaker thresholds, sender ID). Never keys, passwords or tokens. |
| `last_verified_at` | timestamp with time zone | null |  |  |
| `last_error` | text | null |  |  |
| `created_by_user_id` | uuid | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `intg.webhook_inbox` · RLS

[FR-INT-013, BR-INT-003, FR-PAY-006, FR-NTF-006] Inbound provider callbacks (payment IPN, SMS delivery receipts — R2). The receiver resolves the tenant from the merchant reference (intg.resolve_integration_account), verifies the signature or validates server-side, and inserts once per provider event id (unique key = dedupe); only then does the owning context act, idempotently. Invalid signatures are stored as IGNORED for forensics and never processed.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `integration_account_id` | uuid | NOT NULL |  |  |
| `provider` | text | NOT NULL |  |  |
| `provider_event_id` | text | NOT NULL |  | Provider transaction / event id used for deduplication (e.g. gateway val_id or trxID). |
| `event_kind` | text | NOT NULL |  |  |
| `payload_sha256` | bytea | NOT NULL |  |  |
| `payload` | jsonb | NOT NULL |  | Callback body with card data, secrets and full phone numbers redacted before storage (FR-INT-013 AC-2). |
| `is_signature_valid` | boolean | NOT NULL |  |  |
| `status` | text | NOT NULL | `'RECEIVED'::text` |  |
| `attempts` | integer | NOT NULL | `0` |  |
| `last_error` | text | null |  |  |
| `received_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `processed_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

## Schema `kit`

### `kit.kitchen_ticket` · RLS

[FR-KIT-001, FR-KIT-002, FR-KIT-003, FR-KIT-004, FR-KIT-007, FR-KIT-011, FR-KIT-015, BR-KIT-004, BR-KIT-010, BR-KIT-012] One preparation ticket per (order, fire event, station): fire_key unique (tenant, order, fire_no, station), so a duplicate ItemsFired delivery or an offline replay returns the existing ticket. Created by the cloud from ordering.item.fired or by the edge agent while LAN_ONLY (same identity, reconciled on reconnect). NEW → IN_PROGRESS → DONE → RECALLED → IN_PROGRESS, or CANCELLED when all items are voided. Header fields are display snapshots (order number, token, table, channel, fulfillment, course, guest count); table_label is updated on a session transfer (FR-DIN-004). No prices or payment data (BR-KIT-003).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  | ref csh.business_day (cross-context, no FK). |
| `order_id` | uuid | NOT NULL |  | ref ord.order (cross-context, no FK). |
| `fire_no` | smallint | NOT NULL |  | ord.order_item.fire_no of the fired items: the "round_no" of FR-KIT-011 (fire event within the order, e.g. starters 1, mains 2). |
| `station_id` | uuid | NOT NULL |  |  |
| `station_type_id` | uuid | NOT NULL |  |  |
| `dining_session_id` | uuid | null |  | ref ord.dining_session (cross-context, no FK); used to retitle tickets on a table transfer. |
| `order_no` | text | NOT NULL |  |  |
| `pickup_token` | text | null |  |  |
| `table_label` | text | null |  |  |
| `channel` | core.channel | NOT NULL |  |  |
| `fulfillment_type` | core.fulfillment_type | NOT NULL |  |  |
| `course_code` | text | null |  |  |
| `guest_count` | smallint | null |  |  |
| `promised_at` | timestamp with time zone | null |  |  |
| `priority` | text | NOT NULL | `'NORMAL'::text` |  |
| `status` | text | NOT NULL | `'NEW'::text` |  |
| `created_via` | text | NOT NULL | `'CLOUD'::text` | CLOUD, or EDGE when the edge agent built the ticket during LAN_ONLY operation (FR-KIT-015). |
| `source_event_id` | uuid | null |  | eventId of the ordering.item.fired event (or offline commandId) that created the ticket; consumers are idempotent on it (FR-KIT-011 AC-3). |
| `fired_at` | timestamp with time zone | NOT NULL |  |  |
| `started_at` | timestamp with time zone | null |  |  |
| `done_at` | timestamp with time zone | null |  |  |
| `recalled_at` | timestamp with time zone | null |  |  |
| `recall_count` | smallint | NOT NULL | `0` | Number of recalls; recalled tickets are reported separately (FR-KIT-014 AC-2). |
| `cancelled_at` | timestamp with time zone | null |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `kit.pickup_task` · RLS

[FR-TKW-001, FR-TKW-002, FR-TKW-003, FR-TKW-006, FR-TKW-007, FR-KIT-013, BR-TKW-002, BR-TKW-003, BR-TKW-005] Handover of a takeaway / scheduled-pickup order: token, optional first name (customer display shows only token and first name, BR-KIT-014), promised time, packing note, ready and collection facts. COLLECTED is set once (a second collect is rejected showing who and when); early handover before READY needs confirmation, a reason and is audited; WRITTEN_OFF (R2) needs a manager approval. The order's fulfillment status (ord) remains the source of truth; collection emits kitchen.pickup.collected, which ordering applies.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  | ref csh.business_day (cross-context, no FK). |
| `order_id` | uuid | NOT NULL |  | ref ord.order (cross-context, no FK); one task per order. |
| `order_no` | text | NOT NULL |  |  |
| `pickup_token` | text | NOT NULL |  | Snapshot of ord.order.pickup_token (unique per branch per business day, BR-TKW-002). |
| `channel` | core.channel | NOT NULL |  |  |
| `fulfillment_type` | core.fulfillment_type | NOT NULL |  |  |
| `customer_display_name` | text | null |  |  |
| `promised_at` | timestamp with time zone | null |  |  |
| `packing_note` | text | null |  |  |
| `status` | text | NOT NULL | `'PENDING'::text` |  |
| `ready_at` | timestamp with time zone | null |  |  |
| `collected_at` | timestamp with time zone | null |  |  |
| `collected_by_user_id` | uuid | null |  |  |
| `collected_device_id` | uuid | null |  |  |
| `verification_method` | text | null |  |  |
| `is_early_handover` | boolean | NOT NULL | `false` |  |
| `early_handover_reason_code` | text | null |  |  |
| `written_off_at` | timestamp with time zone | null |  |  |
| `written_off_approval_id` | uuid | null |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `kit.print_job` · RLS

[FR-KIT-006, FR-SYN-005, FR-POS-007, FR-BIL-004, FR-CFG-009, BR-KIT-008, BR-KIT-009, Q-201] Spooled print document for an ESC/POS printer of the branch: KOT, change KOT, receipt, pre-bill, VAT invoice, credit note, token, X/Z report, test page. The dedupe_key is deterministic (kind:source_id:source_version[:reprint n]), so automatic retries never print twice; a manual reprint is a new job labelled REPRINT, linked to the original and audited. The edge agent pulls QUEUED jobs, renders Bangla as raster images (org.printer.bangla_render_mode) and reports SENT/PRINTED/FAILED; failed jobs retry until printed or cancelled. Training jobs print with a TRAINING watermark. Legal copy numbering of pre-bills, invoices, credit notes and payment slips is bil.receipt_print_log (copy_no); this table is the technical spool.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | null |  |  |
| `printer_id` | uuid | NOT NULL |  |  |
| `kind` | text | NOT NULL |  |  |
| `source_type` | text | NOT NULL |  |  |
| `source_id` | uuid | NOT NULL |  | Printed object: kit.kitchen_ticket / ticket_item, or (cross-context, no FK) bil check/invoice/credit note, pay payment, csh shift, kit.pickup_task, org.printer (test). |
| `source_version` | integer | NOT NULL | `1` |  |
| `dedupe_key` | text | NOT NULL |  | Deterministic job identity (BR-KIT-008), e.g. "KOT:<ticket id>:<ticket version>" or "VAT_INVOICE:<invoice id>:1:reprint:2". |
| `is_reprint` | boolean | NOT NULL | `false` |  |
| `reprint_no` | smallint | NOT NULL | `0` |  |
| `reprint_of_job_id` | uuid | null |  |  |
| `template_id` | uuid | null |  | ref cfg.document_template used to render the payload (cross-context, no FK); NULL for TEST pages. |
| `template_version` | integer | null |  |  |
| `language` | text | NOT NULL | `'en'::text` |  |
| `payload` | jsonb | NOT NULL |  | Rendered document model (lines, totals, QR codes) produced from the CFG template; contains no secrets and only the minimal customer snapshot. |
| `status` | text | NOT NULL | `'QUEUED'::text` |  |
| `attempts` | smallint | NOT NULL | `0` |  |
| `last_error` | text | null |  |  |
| `last_attempt_at` | timestamp with time zone | null |  |  |
| `printed_at` | timestamp with time zone | null |  |  |
| `cancelled_at` | timestamp with time zone | null |  |  |
| `cancelled_by_user_id` | uuid | null |  |  |
| `spooled_by_agent_id` | uuid | null |  |  |
| `requested_by_user_id` | uuid | null |  |  |
| `requested_by_device_id` | uuid | null |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `kit.ticket_event` · RLS

[FR-KIT-003, FR-KIT-004, FR-KIT-005, FR-KIT-014, BR-KIT-005] Append-only history of ticket and ticket-item status changes, bumps, recalls, priority changes, change acknowledgements and reprint requests, with actor, device, device time (occurred_at) and offline flag. Idempotent bumps write no event (BR-KIT-005). Feeds prep-time and late-ticket metrics (FR-KIT-014) and offline/online reconciliation.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `ticket_id` | uuid | NOT NULL |  |  |
| `ticket_item_id` | uuid | null |  |  |
| `event_type` | text | NOT NULL |  | Kitchen event name: kitchen.ticket.created/started/bumped/recalled/cancelled/prioritized, kitchen.item.started/readied/acknowledged. |
| `from_status` | text | null |  |  |
| `to_status` | text | null |  |  |
| `actor_user_id` | uuid | null |  |  |
| `device_id` | uuid | null |  |  |
| `command_id` | uuid | null |  |  |
| `is_offline` | boolean | NOT NULL | `false` |  |
| `occurred_at` | timestamp with time zone | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `kit.ticket_item` · RLS

[FR-KIT-001, FR-KIT-002, FR-KIT-003, FR-KIT-005, FR-ORD-026, BR-KIT-002, BR-KIT-003, BR-KIT-005, BR-KIT-007] One order item (or one component of it) on a ticket, with the display snapshot (kitchen name, variant, modifiers incl. "NO …", note, seat, allergy/allergen flags, course; never prices) and the routing decision taken at fire time. Status FIRED → PREPARING → READY (→ SERVED mirrored from ordering) or VOIDED. A void or modification of a fired item appends a change row (is_change, VOID/CHANGE) that must be acknowledged on the KDS and prints a change KOT; the original row is struck through, never rewritten. Remakes are flagged REMAKE.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `ticket_id` | uuid | NOT NULL |  |  |
| `order_item_id` | uuid | NOT NULL |  | ref ord.order_item (cross-context, no FK). |
| `component_key` | text | NOT NULL | `''::text` | Station-type id of a routed component (cat.product_component_route), or empty for the whole item; one non-change row per (ticket, order item, component). |
| `quantity` | integer | NOT NULL |  |  |
| `display_snapshot` | jsonb | NOT NULL |  | KDS/KOT rendering snapshot: {"name": {"en","bn"}, "variant", "modifiers": [{"name", "qty", "isRemoval"}], "note", "seat", "isAllergy", "allergens": [], "course"}. No prices (BR-KIT-003). |
| `routing_source` | text | NOT NULL |  |  |
| `status` | text | NOT NULL | `'FIRED'::text` |  |
| `is_change` | boolean | NOT NULL | `false` |  |
| `change_kind` | text | null |  |  |
| `change_of_ticket_item_id` | uuid | null |  |  |
| `is_remake` | boolean | NOT NULL | `false` |  |
| `requires_ack` | boolean | NOT NULL | `false` |  |
| `acknowledged_at` | timestamp with time zone | null |  |  |
| `acknowledged_by_user_id` | uuid | null |  |  |
| `started_at` | timestamp with time zone | null |  |  |
| `ready_at` | timestamp with time zone | null |  |  |
| `served_at` | timestamp with time zone | null |  |  |
| `voided_at` | timestamp with time zone | null |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

## Schema `ntf`

### `ntf.notification` · RLS

[FR-NTF-001, BR-NTF-001, BR-NTF-002, FR-KIT-012, BR-KIT-013] A staff notification intent published by a producer context (QR order to accept, item ready, service request, printer failure, conflict raised, support access requested, …), scoped to the tenant and branch and resolved to recipients at creation (ntf.notification_recipient). Delivered over the realtime channel (or the edge agent LAN when offline for LAN-capable types). Idempotent per (type, subject, recipient) via dedupe_key (BR-NTF-002). Unacknowledged high-priority notifications escalate by creating a linked notification at the next level (escalated_from_id).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | null |  |  |
| `notification_type_code` | text | NOT NULL |  |  |
| `priority` | text | NOT NULL |  |  |
| `target_kind` | text | NOT NULL |  |  |
| `target_user_id` | uuid | null |  |  |
| `target_role_code` | text | null |  | ROLE_IN_BRANCH: tenant role code (iam.role.code) whose holders in branch_id receive it; recipients are filtered by permission and branch scope (BR-NTF-001). |
| `target_device_id` | uuid | null |  |  |
| `target_station_id` | uuid | null |  |  |
| `title` | core.i18n_text | NOT NULL |  |  |
| `body` | core.i18n_text | NOT NULL |  |  |
| `subject_type` | text | null |  |  |
| `subject_id` | uuid | null |  | Entity the notification is about (cross-context ref, no FK), e.g. ord.order, kit.kitchen_ticket, syn.conflict_case. |
| `data` | jsonb | NOT NULL | `'{}'::jsonb` | Small display/navigation payload (ids, table label, order number). No PII beyond what the recipient may already see; no secrets. |
| `dedupe_key` | text | NOT NULL |  | "<type>:<subject_id>:<target>" (BR-NTF-002); a repeated intent returns the existing notification. |
| `source_event_id` | uuid | null |  | Outbox event that produced the intent (core.outbox_event.id), for tracing. |
| `escalation_level` | smallint | NOT NULL | `0` |  |
| `escalates_at` | timestamp with time zone | null |  |  |
| `escalated_from_id` | uuid | null |  |  |
| `expires_at` | timestamp with time zone | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `ntf.notification_recipient` · RLS

[FR-NTF-001, BR-NTF-001] Inbox entry of one recipient (a user on all their active devices, or one device/station screen): PENDING → DELIVERED → ACKNOWLEDGED \| DISMISSED, or EXPIRED. Acknowledging on one device marks it acknowledged everywhere (AC-2). inbox_version orders changes per tenant so a reconnecting device fetches what it missed since its NOTIFICATIONS cursor (AC-3, syn.sync_cursor).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `notification_id` | uuid | NOT NULL |  |  |
| `recipient_user_id` | uuid | null |  |  |
| `recipient_device_id` | uuid | null |  |  |
| `state` | text | NOT NULL | `'PENDING'::text` |  |
| `delivered_at` | timestamp with time zone | null |  |  |
| `acknowledged_at` | timestamp with time zone | null |  |  |
| `acknowledged_device_id` | uuid | null |  |  |
| `inbox_version` | bigint | NOT NULL |  | Tenant-wide monotonic change number (from a sequence in the service) set on insert and on every state change; devices resync by version. |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `ntf.notification_type`

[FR-NTF-001, FR-NTF-004, FR-KIT-012, FR-ORD-004, FR-DIN-007] PLATFORM-GLOBAL: code-defined catalog of staff notification types shared by all tenants, with platform default EN/BN texts ({placeholders}), default priority and target, acknowledgement and escalation policy, and whether the edge agent can raise it on the LAN while offline. Seeded by migrations; tenant overrides of texts are R2 (FR-NTF-004).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `code` | text | NOT NULL |  |  |
| `producer_context` | text | NOT NULL |  |  |
| `default_priority` | text | NOT NULL | `'NORMAL'::text` |  |
| `default_target_kind` | text | NOT NULL |  |  |
| `title_template` | core.i18n_text | NOT NULL |  |  |
| `body_template` | core.i18n_text | NOT NULL |  |  |
| `requires_ack` | boolean | NOT NULL | `false` |  |
| `escalation_setting_key` | text | null |  | ref cfg.setting_definition.key (cross-context, no FK). Setting that holds the escalation delay (e.g. qr.approval_escalation, dining.service_request_escalation_seconds, kitchen.ready_escalation_minutes); NULL = no escalation. |
| `is_lan_capable` | boolean | NOT NULL | `false` | TRUE for types the edge agent can produce in LAN_ONLY (item ready, staff service request; FR-NTF-001). |
| `ttl_minutes` | integer | NOT NULL | `720` |  |
| `fr_refs` | text[] | NOT NULL |  |  |
| `introduced_in` | text | NOT NULL | `'R1'::text` |  |
| `deprecated_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

## Schema `ord`

### `ord.dining_session` · RLS

[FR-DIN-002, FR-DIN-003, FR-DIN-007, FR-QR-004, BR-DIN-002, BR-DIN-003, BR-DIN-009, BR-DIN-017, Q-213] One party's visit: parent of its rounds (orders), service requests, guest tokens and (in bil) checks. OPEN → BILL_REQUESTED ⇄ OPEN → SETTLED (derived: every live item allocated and all checks PAID) → CLOSED; OPEN → CANCELLED when it has no live orders. Opened by staff or auto-opened by the first QR scan (dining.qr_auto_open_session, default true); the first QR round always needs staff acceptance. Sessions still open at business-day close carry over automatically; carry-over decisions are recorded by csh.business_day_carry_over (Q-254).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  | ref csh.business_day in which the session opened (cross-context, no FK). Revenue falls on the day the check is settled (BR-DIN-017). |
| `status` | text | NOT NULL | `'OPEN'::text` |  |
| `share_label` | text | null |  | Suffix when several sessions share one table (5-A, 5-B; FR-DIN-005); NULL for an unshared table. |
| `guest_count` | smallint | NOT NULL |  |  |
| `waiter_user_id` | uuid | null |  |  |
| `opened_via` | text | NOT NULL |  |  |
| `opened_at` | timestamp with time zone | NOT NULL |  |  |
| `opened_by_user_id` | uuid | null |  |  |
| `opened_by_device_id` | uuid | null |  |  |
| `reservation_id` | uuid | null |  | ref ord reservation (R3, FR-DIN-010); not modelled in R1. |
| `first_qr_round_accepted_at` | timestamp with time zone | null |  | Set when staff accept the first QR round (BR-QR-005): confirms a guest is physically present; later QR rounds follow ordering.acceptance_mode. |
| `pin_sha256` | bytea | null |  | Optional session PIN (qr.session_pin_enabled, default off): SHA-256 of tenant-salted PIN; checked by the guest-token flow (5 failures lock the browser). |
| `bill_requested_at` | timestamp with time zone | null |  |  |
| `settled_at` | timestamp with time zone | null |  |  |
| `closed_at` | timestamp with time zone | null |  |  |
| `closed_by_user_id` | uuid | null |  |  |
| `close_kind` | text | null |  |  |
| `cancelled_at` | timestamp with time zone | null |  |  |
| `cancel_reason_code` | text | null |  |  |
| `last_activity_at` | timestamp with time zone | NOT NULL | `now()` | Last order, request or token activity; feeds idle warnings (FR-DIN-012, R2) and auto-close. |
| `is_training` | boolean | NOT NULL | `false` |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `ord.order` · RLS

[FR-ORD-001, FR-ORD-004, FR-ORD-005, FR-ORD-006, FR-ORD-016, FR-ORD-017, FR-ORD-019, FR-ORD-022, FR-PRC-012, FR-PRC-014, BR-ORD-001, BR-ORD-002, BR-ORD-009, BR-ORD-012, BR-ORD-025, BR-ORD-030, BR-QR-005] One order: a dine-in round under a dining session (every QR/waiter/POS submission is its own round) or a standalone takeaway/phone/kiosk/online order. Exactly one channel and fulfillment type, fixed after submission. Commercial status and fulfillment status are separate machines; kitchen status and payment status are derived (never stored). Holds the pricing context (price mode, catalog version, pricing snapshot, calculator version) and the item-level totals snapshot; check-level charges (service, packaging), order-level discounts and rounding live in bil.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  | ref csh.business_day (cross-context, no FK): the branch's OPEN business day at creation (BR-ORD-025); never changes. Carried-over orders keep it; carry-over is recorded in csh.business_day_carry_over (Q-254). |
| `dining_session_id` | uuid | null |  |  |
| `session_round_no` | smallint | null |  | Round number within the dining session (1, 2, …), allocated at submission; unique per session. |
| `order_no` | text | null |  | Display number per branch per business day (FR-ORD-016): cloud sequence ("42"), offline lease from syn.number_lease ("A-5001") or device-prefixed fallback ("P1-0001"). NULL while DRAFT; never reused within the day (BR-ORD-023). |
| `printed_order_no` | text | null |  | Set only when an offline order number collided on replay (misconfigured lease reuse): the number printed on the ticket and receipt, while order_no carries the suffixed number assigned by the cloud (sync protocol §6 row 17, NUMBER_COLLISION INFO case). NULL otherwise. |
| `order_seq` | integer | null |  |  |
| `number_source` | text | null |  |  |
| `number_lease_id` | uuid | null |  | ref syn.number_lease that supplied an offline number (cross-context, no FK); NULL for cloud and device-prefixed numbers. |
| `pickup_token` | text | null |  | Takeaway/pickup token (FR-TKW-002): the order number or a separate token series when ordering.token_sequence is enabled (Q-203); unique per branch per business day. |
| `channel` | core.channel | NOT NULL |  |  |
| `fulfillment_type` | core.fulfillment_type | NOT NULL |  |  |
| `status` | text | NOT NULL |  |  |
| `fulfillment_status` | text | NOT NULL | `'PENDING'::text` |  |
| `acceptance_required` | boolean | NOT NULL | `false` |  |
| `acceptance_reason` | text | null |  | Why staff acceptance is needed: FIRST_QR_ROUND (BR-QR-005, always), ACCEPTANCE_MODE_MANUAL (ordering.acceptance_mode), VALUE_CAP / QUANTITY_CAP (BR-QR-004). |
| `escalation_level` | smallint | NOT NULL | `0` | QR approval escalation step reached (FR-QR-017): 0 none, 1 waiter re-alert (2 min), 2 supervisor/POS (4 min), 3 guest message (5 min). Each step also writes an order_event. |
| `last_escalated_at` | timestamp with time zone | null |  |  |
| `source_table_id` | uuid | null |  | Table the round was ordered from (QR scan or staff selection), for KDS headers and attribution; the session's current tables are in ord.session_table. |
| `table_tent_no` | text | null |  | Table-tent number entered on a kiosk dine-in order without a session (FR-KSK-006, R2). |
| `customer_id` | uuid | null |  | ref cus.customer (cross-context, no FK). Phone orders require a customer phone (BR-ORD-032); phone search resolves via cus. |
| `customer_snapshot` | jsonb | null |  | Minimal customer snapshot {"displayName": "…", "phoneMasked": "+8801•••••678"}; no other PII (conceptual-erd §1, NFR-PRIV-002). |
| `note` | text | null |  |  |
| `packing_note` | text | null |  |  |
| `promised_at` | timestamp with time zone | null |  | Promised pickup time (FR-TKW-003, same business day in R1) or scheduled time (FR-ORD-018, R2). |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `price_mode` | text | NOT NULL |  | Tenant price mode in force at submission (prc.price_mode_period). |
| `catalog_version_id` | uuid | null |  | ref cat.catalog_version the order was validated against (FR-CAT-012, BR-ORD-007; cross-context, no FK). |
| `pricing_snapshot_id` | uuid | null |  | ref prc.pricing_snapshot used for the calculation (cross-context, no FK). |
| `calculator_version` | text | null |  | packages/domain calculator version that priced the order (BR-PRC-019). |
| `client_quote_sha256` | bytea | null |  | Hash of the quote the client confirmed (customer channels resubmit with it after PRICE_CHANGED, FR-PRC-014 AC-3). |
| `price_changed` | boolean | NOT NULL | `false` | Staff channel: the server price differed from the client quote and was auto-applied (FR-PRC-014). Offline replay keeps the device snapshot and raises PRICE_MISMATCH in syn instead. |
| `items_gross_minor` | bigint | NOT NULL | `0` | Σ order_item.gross_minor of live (non-VOIDED) items. |
| `discount_minor` | bigint | NOT NULL | `0` | Σ live item discounts (item-level manual, comp and allocations of order-level discounts). |
| `net_minor` | bigint | NOT NULL | `0` |  |
| `tax_minor` | bigint | NOT NULL | `0` | Σ live item tax lines (exclusive: added on top; inclusive: contained in net). |
| `total_minor` | bigint | NOT NULL | `0` | Item total of the order: net + tax (exclusive) or net (inclusive). Check-level charges, their tax and cash rounding are added in bil. |
| `submitted_at` | timestamp with time zone | null |  |  |
| `accepted_at` | timestamp with time zone | null |  |  |
| `accepted_by_user_id` | uuid | null |  |  |
| `rejected_at` | timestamp with time zone | null |  |  |
| `rejected_by_user_id` | uuid | null |  |  |
| `reject_reason_code` | text | null |  |  |
| `reject_note` | text | null |  |  |
| `started_at` | timestamp with time zone | null |  |  |
| `ready_at` | timestamp with time zone | null |  |  |
| `fulfilled_at` | timestamp with time zone | null |  |  |
| `closed_at` | timestamp with time zone | null |  |  |
| `cancelled_at` | timestamp with time zone | null |  |  |
| `cancelled_by_user_id` | uuid | null |  |  |
| `cancel_reason_code` | text | null |  |  |
| `cancel_note` | text | null |  |  |
| `cancel_approval_id` | uuid | null |  | Manager override for cancelling an IN_PROGRESS order (FR-ORD-010). |
| `merged_into_order_id` | uuid | null |  | Merge target (FR-ORD-014); the source order is CANCELLED with reason MERGED. |
| `created_by_user_id` | uuid | null |  |  |
| `created_by_guest_token_id` | uuid | null |  |  |
| `source_device_id` | uuid | null |  |  |
| `connectivity_mode` | text | NOT NULL | `'ONLINE'::text` | Mode in which the order was created (offline orders replay with their device snapshot, FR-SYN-008). |
| `occurred_at` | timestamp with time zone | NOT NULL |  | Creation time on the originating device (differs from created_at for offline replays). |
| `external_source` | text | null |  |  |
| `external_order_ref` | text | null |  | Aggregator order id (FR-ORD-025, R3); idempotent per source (BR-ORD-033). |
| `is_training` | boolean | NOT NULL | `false` |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `ord.order_event` · RLS

[FR-ORD-015, FR-ORD-004, FR-ORD-013, FR-QR-017, FR-DIN-004, BR-ORD-022] Append-only timeline of orders and dining sessions: every command (created, submitted, accepted/rejected, items added/edited/voided/transferred, fired, served, state changes, notes, discounts, escalation steps, session transfer/combine/close, references from BIL/PAY events) with actor, approver, device, channel, client time (occurred_at), server time (created_at), offline flag and reason. Never updated or deleted (core.forbid_update_delete); sensitive actions are also written to aud.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `order_id` | uuid | null |  |  |
| `dining_session_id` | uuid | null |  |  |
| `order_item_ids` | uuid[] | null |  |  |
| `event_type` | text | NOT NULL |  | Timeline entry type, using the domain event name where one exists (ordering.order.accepted, ordering.item.voided, ordering.session.transferred) and ordering.<aggregate>.<verb> otherwise (ordering.order.escalated, ordering.order.note_changed, ordering.item.discounted). |
| `from_status` | text | null |  |  |
| `to_status` | text | null |  |  |
| `actor_kind` | text | NOT NULL |  |  |
| `actor_user_id` | uuid | null |  |  |
| `actor_guest_token_id` | uuid | null |  |  |
| `approver_user_id` | uuid | null |  |  |
| `approval_id` | uuid | null |  |  |
| `device_id` | uuid | null |  |  |
| `channel` | core.channel | null |  |  |
| `command_id` | uuid | null |  | Idempotency-Key / offline commandId of the command that caused the entry. |
| `correlation_id` | uuid | null |  |  |
| `reason_code` | text | null |  |  |
| `note` | text | null |  |  |
| `payload` | jsonb | NOT NULL | `'{}'::jsonb` |  |
| `is_offline` | boolean | NOT NULL | `false` |  |
| `connectivity_mode` | text | null |  |  |
| `occurred_at` | timestamp with time zone | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `ord.order_item` · RLS

[FR-ORD-001, FR-ORD-007, FR-ORD-008, FR-ORD-009, FR-ORD-011, FR-ORD-012, FR-ORD-013, FR-ORD-021, FR-ORD-026, FR-PRC-013, BR-ORD-013, BR-ORD-014, BR-ORD-015, BR-ORD-016, BR-ORD-019, BR-ORD-029, BR-ORD-035, BR-PRC-020, ADR-009] One order line with its full snapshot at submission: product/variant/category/SKU, EN/BN and kitchen names, unit price and modifier deltas, price source and list, tax category, course, seat, note/allergy flag, routing, and source attribution (channel, device, user or guest). Preparation status PENDING → HELD → FIRED → PREPARING → READY → SERVED, or VOIDED (kept for audit, excluded from totals and bills). Snapshot columns are frozen once fired (trigger ord.guard_order_item); a change after fire is void + re-add. Remakes are new ৳0 lines linked to the original; comps are 100% item discounts.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `order_id` | uuid | NOT NULL |  |  |
| `line_no` | smallint | NOT NULL |  |  |
| `product_id` | uuid | NOT NULL |  | ref cat.product (cross-context, no FK); reports group by product id (FR-PRC-013 AC-2). |
| `variant_id` | uuid | null |  | ref cat.variant (cross-context, no FK); required when the product has variants (VARIANT_REQUIRED). |
| `category_id` | uuid | null |  | ref cat.category at submission (cross-context, no FK), for category reports. |
| `sku_snapshot` | text | NOT NULL |  |  |
| `name_snapshot` | core.i18n_text | NOT NULL |  |  |
| `variant_name_snapshot` | core.i18n_text | null |  |  |
| `kitchen_name_snapshot` | core.i18n_text | null |  |  |
| `quantity` | integer | NOT NULL |  |  |
| `unit_price_minor` | bigint | NOT NULL |  |  |
| `modifiers_unit_minor` | bigint | NOT NULL | `0` | Σ selected modifier deltas × modifier quantity, per unit of the line (may be negative, BR-CAT-007). |
| `gross_minor` | bigint | NOT NULL |  | (unit_price_minor + modifiers_unit_minor) × quantity, poisha. |
| `discount_minor` | bigint | NOT NULL | `0` |  |
| `net_minor` | bigint | NOT NULL |  |  |
| `tax_minor` | bigint | NOT NULL | `0` |  |
| `total_minor` | bigint | NOT NULL |  | net + tax (TAX_EXCLUSIVE) or net (TAX_INCLUSIVE, tax contained) per the order price mode. |
| `price_source` | text | NOT NULL |  |  |
| `price_list_id` | uuid | null |  | ref prc.price_list that supplied the price (cross-context, no FK); NULL = catalog base price (FR-PRC-001). |
| `tax_category_id` | uuid | null |  | ref prc.tax_category (cross-context, no FK); code snapshotted in tax_category_code. |
| `tax_category_code` | text | null |  |  |
| `course_id` | uuid | null |  | ref cat.course (cross-context, no FK); code and fire order snapshotted (FR-CAT-016). |
| `course_code` | text | null |  |  |
| `course_fire_order` | smallint | null |  |  |
| `seat_no` | smallint | NOT NULL | `0` | 0 = shared; 1..guest count of the session (BR-ORD-019, service-enforced against the session). |
| `note` | text | null |  |  |
| `is_allergy` | boolean | NOT NULL | `false` |  |
| `is_hold` | boolean | NOT NULL | `false` | Item held on acceptance (explicit hold or held course); moves to HELD instead of FIRED (FR-ORD-007). |
| `prep_status` | text | NOT NULL | `'PENDING'::text` |  |
| `fire_no` | smallint | null |  | Fire event of the order that sent this item to the kitchen (1, 2, … per order). With the station it is the kitchen ticket identity (FR-KIT-011 "round_no"); firing is once per item (BR-ORD-013). |
| `routing_snapshot` | jsonb | NOT NULL |  | Resolved routing at submission: [{"stationTypeId", "stationId", "component": {"en": …} \| null, "source": "PRODUCT_OVERRIDE\|CATEGORY_OVERRIDE\|PRODUCT_DEFAULT\|BRANCH_DEFAULT"}] (FR-KIT-001, BR-KIT-002). The kitchen copies it onto ticket items. |
| `source_channel` | core.channel | NOT NULL |  | Channel that added the item (FR-ORD-021); kept through transfers and merges. |
| `source_device_id` | uuid | null |  |  |
| `created_by_user_id` | uuid | null |  |  |
| `created_by_guest_token_id` | uuid | null |  |  |
| `occurred_at` | timestamp with time zone | NOT NULL |  |  |
| `is_remake` | boolean | NOT NULL | `false` |  |
| `remake_of_item_id` | uuid | null |  |  |
| `remake_reason_code` | text | null |  |  |
| `remake_approval_id` | uuid | null |  |  |
| `is_waste_candidate` | boolean | NOT NULL | `false` | Prepared food not sold: voided from PREPARING/READY, or the original of a remake (BR-ORD-016, BR-ORD-035; used by INV in R3). |
| `held_at` | timestamp with time zone | null |  |  |
| `fired_at` | timestamp with time zone | null |  |  |
| `preparing_at` | timestamp with time zone | null |  |  |
| `ready_at` | timestamp with time zone | null |  |  |
| `served_at` | timestamp with time zone | null |  |  |
| `served_by_user_id` | uuid | null |  |  |
| `voided_at` | timestamp with time zone | null |  |  |
| `voided_by_user_id` | uuid | null |  |  |
| `voided_from_status` | text | null |  |  |
| `void_reason_code` | text | null |  |  |
| `void_note` | text | null |  |  |
| `void_approval_id` | uuid | null |  | Manager override for a void (always for PREPARING/READY; for FIRED when ordering.void_fired_requires_approval, default true). |
| `transferred_from_order_id` | uuid | null |  | Last source order of a transfer/merge/split (FR-ORD-013/014); the full path is in ord.order_event. |
| `transferred_at` | timestamp with time zone | null |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `ord.order_item_discount` · RLS

[FR-PRC-008, FR-PRC-013, FR-ORD-026, BR-PRC-008, BR-PRC-013, BR-PRC-014, BR-ORD-035] Discounts on an order line: MANUAL item discount (reason code; approval above the role limit), COMP (100% with comp reason and manager approval), ORDER_ALLOCATION (pro-rata share of an order/check-level discount, remainder poisha to the largest line) and PROMOTION (R3). Removal sets removed_at (audited); active rows sum to order_item.discount_minor, which never exceeds the gross (no negative line).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `order_item_id` | uuid | NOT NULL |  |  |
| `kind` | text | NOT NULL |  |  |
| `calc_method` | text | NOT NULL |  |  |
| `rate_percent` | core.percent | null |  |  |
| `amount_minor` | bigint | NOT NULL |  |  |
| `reason_code` | text | null |  | aud.reason_code code with action_type DISCOUNT (snapshot; cross-context, no FK). |
| `reason_name_snapshot` | core.i18n_text | null |  |  |
| `source_discount_id` | uuid | null |  | For ORDER_ALLOCATION: the order/check-level discount allocated (ref bil check discount, cross-context, no FK). |
| `applied_by_user_id` | uuid | null |  |  |
| `approval_id` | uuid | null |  |  |
| `applied_at` | timestamp with time zone | NOT NULL |  |  |
| `is_offline` | boolean | NOT NULL | `false` |  |
| `removed_at` | timestamp with time zone | null |  |  |
| `removed_by_user_id` | uuid | null |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `ord.order_item_modifier` · RLS

[FR-CAT-005, FR-PRC-013, FR-KIT-002] Modifier selections of an order line, snapshotted (group and option names EN/BN, kitchen name, delta per unit, quantity, default/removal flags). Selections change only while the item is PENDING/HELD (service-enforced): a removed selection gets removed_at (app_runtime has no DELETE); active rows are those with removed_at NULL.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `order_item_id` | uuid | NOT NULL |  |  |
| `modifier_id` | uuid | NOT NULL |  | ref cat.modifier (cross-context, no FK). |
| `modifier_group_id` | uuid | NOT NULL |  | ref cat.modifier_group (cross-context, no FK). |
| `group_name_snapshot` | core.i18n_text | NOT NULL |  |  |
| `name_snapshot` | core.i18n_text | NOT NULL |  |  |
| `kitchen_name_snapshot` | core.i18n_text | null |  |  |
| `quantity` | smallint | NOT NULL | `1` |  |
| `price_delta_minor` | bigint | NOT NULL |  |  |
| `is_default` | boolean | NOT NULL | `false` |  |
| `is_removal` | boolean | NOT NULL | `false` |  |
| `sort_order` | smallint | NOT NULL | `0` |  |
| `removed_at` | timestamp with time zone | null |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `ord.order_item_tax` · RLS

[FR-PRC-003, FR-PRC-011, FR-PRC-013, BR-PRC-017, ADR-009] Tax lines of an order line, one per component (VAT, SD): rate, taxable base and amount rounded half-up to poisha. Recomputed only when discounts/comps change the line net; the rate and rule never change after submission.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `order_item_id` | uuid | NOT NULL |  |  |
| `tax_type` | text | NOT NULL |  |  |
| `tax_rule_id` | uuid | null |  | ref prc.tax_rule applied (cross-context, no FK). |
| `rate_percent` | core.percent | NOT NULL |  |  |
| `is_inclusive` | boolean | NOT NULL |  |  |
| `taxable_base_minor` | bigint | NOT NULL |  |  |
| `amount_minor` | bigint | NOT NULL |  |  |
| `calc_order` | smallint | NOT NULL | `1` |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `ord.order_number_counter` · RLS

[FR-ORD-016, FR-TKW-002, BR-ORD-023] Cloud display-number sequence per branch, business day and kind (ORDER; TOKEN when ordering.token_sequence is on). Starts at ordering.number_start (default 1) and restarts with each business day. Incremented under a row lock (SELECT … FOR UPDATE) at submission; DRAFTs never take a number. Offline blocks are leased by syn.number_lease (FR-SYN-006); the counter skips any number inside a lease of the same branch and day, so cloud and offline numbers never collide.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  | ref csh.business_day (cross-context, no FK). |
| `sequence_kind` | text | NOT NULL |  |  |
| `next_value` | integer | NOT NULL |  |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `ord.service_request` · RLS

[FR-DIN-008, FR-DIN-009, FR-QR-010, BR-DIN-011, BR-DIN-012, BR-DIN-013] Guest or waiter request (types configurable; defaults CALL_WAITER, WATER, CUTLERY, BILL, OTHER with note ≤ 100). OPEN → ACKNOWLEDGED → RESOLVED, or CANCELLED. Routed to the assigned waiter, then the section, then all floor staff (escalation_level). At most one active (OPEN/ACKNOWLEDGED) request per type per session. Timestamps are immutable once recorded and feed response-time reports (FR-RPT-010). CR-C32: before a session exists (STAFF_OPENS), a guest holding only the table-token cookie may raise CALL_WAITER; such a row has no session and no raiser (one active per table) and is attached to the session when staff open it.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `dining_session_id` | uuid | null |  | NULL only for a CALL_WAITER raised with the table-token cookie before a session opened (CR-C32); set once when the session opens, never changed after. |
| `table_id` | uuid | NOT NULL |  |  |
| `request_type` | text | NOT NULL |  | Request type code from the branch list (setting); BILL also triggers the bill request (FR-BIL-010). |
| `note` | text | null |  |  |
| `status` | text | NOT NULL | `'OPEN'::text` |  |
| `raised_by_guest_token_id` | uuid | null |  |  |
| `raised_by_user_id` | uuid | null |  |  |
| `raised_at` | timestamp with time zone | NOT NULL |  |  |
| `assigned_user_id` | uuid | null |  |  |
| `escalation_level` | smallint | NOT NULL | `0` |  |
| `escalated_at` | timestamp with time zone | null |  |  |
| `acknowledged_at` | timestamp with time zone | null |  |  |
| `acknowledged_by_user_id` | uuid | null |  |  |
| `resolved_at` | timestamp with time zone | null |  |  |
| `resolved_by_user_id` | uuid | null |  |  |
| `cancelled_at` | timestamp with time zone | null |  |  |
| `cancel_source` | text | null |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `ord.session_guest_token` · RLS

[FR-QR-004, FR-QR-005, FR-QR-006, BR-QR-002, BR-QR-003, BR-DIN-010, ADR-012] Dining-session token of one guest browser: an opaque random value in an HttpOnly cookie, stored only as SHA-256. Issued after a valid signed table-token scan (org.dining_table.qr_token_version) when the table has an OPEN session (or one is auto-opened). Sliding idle expiry; revoked at once when the session closes or is cancelled, when the QR is regenerated, or after 5 wrong PINs. Resolved before any tenant context by ord.resolve_guest_token().

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `dining_session_id` | uuid | NOT NULL |  |  |
| `token_sha256` | bytea | NOT NULL |  |  |
| `table_id` | uuid | NOT NULL |  |  |
| `qr_token_version` | integer | NOT NULL |  | Table QR version of the scan; a regenerated QR revokes tokens with an older version (QR_REGENERATED). |
| `browser_fingerprint_sha256` | bytea | null |  |  |
| `guest_label` | text | NOT NULL |  | "Guest 1", "Guest 2"… shown to the table on submitted rounds (FR-QR-006). |
| `display_name` | text | null |  |  |
| `issued_at` | timestamp with time zone | NOT NULL |  |  |
| `last_seen_at` | timestamp with time zone | NOT NULL |  |  |
| `idle_expires_at` | timestamp with time zone | NOT NULL |  | Sliding expiry: last_seen_at + idle timeout (30 min per FR-QR-005, ADR-012 and security-architecture, CR-003). Extended at most once a minute. |
| `pin_failed_attempts` | smallint | NOT NULL | `0` |  |
| `pin_verified_at` | timestamp with time zone | null |  |  |
| `revoked_at` | timestamp with time zone | null |  |  |
| `revoke_reason` | text | null |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `ord.session_table` · RLS

[FR-DIN-002, FR-DIN-004, FR-DIN-005, BR-DIN-002, BR-DIN-005, BR-DIN-006, BR-DIN-007] Tables occupied by a session over time (combined tables = several active rows; transfer = close the old row, open a new one). Same-branch by composite FK. Active rows (left_at NULL) drive the derived table display state; the per-table session limit (dining.max_sessions_per_table) is service-enforced.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `dining_session_id` | uuid | NOT NULL |  |  |
| `table_id` | uuid | NOT NULL |  |  |
| `is_primary` | boolean | NOT NULL | `false` |  |
| `joined_at` | timestamp with time zone | NOT NULL |  |  |
| `left_at` | timestamp with time zone | null |  |  |
| `left_reason` | text | null |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

## Schema `org`

### `org.branch` · RLS

[FR-ORG-002, FR-PLT-016, BR-ORG-002, BR-PLT-014, BR-PLT-018] A restaurant location. status = lifecycle SETUP → LIVE → TEMPORARILY_CLOSED → INACTIVE (SETUP is invisible to customer channels). operating_mode = TRAINING \| LIVE (new branches start in TRAINING; records created in TRAINING carry training = true and never consume legal invoice numbers). Branch count is limited by entitlement (limit.branches, FR-PLT-006).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `legal_entity_id` | uuid | null |  |  |
| `code` | text | NOT NULL |  | Short branch code, unique per tenant; used in device names, register and invoice-series prefixes. |
| `name` | core.i18n_text | NOT NULL |  |  |
| `address` | jsonb | NOT NULL | `'{}'::jsonb` | Display address {"line1","line2","area","city","district","postcode"} (+ optional "bn" variants). Not queried relationally. |
| `geo_lat` | numeric(9,6) | null |  |  |
| `geo_lng` | numeric(9,6) | null |  |  |
| `phone` | text | null |  |  |
| `email` | text | null |  |  |
| `vat_bin` | text | null |  | Branch (unit) BIN when the branch is registered separately; else the legal entity BIN applies. Required before VAT invoices are issued (FR-ORG-002, go-live checklist item 3). Format [Verify] G-TAX. |
| `time_zone` | text | NOT NULL | `'Asia/Dhaka'::text` | IANA zone; default Asia/Dhaka. Business-day and operating-hour calculations use it (design-conventions §1.5). |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `status` | text | NOT NULL | `'SETUP'::text` |  |
| `operating_mode` | text | NOT NULL | `'TRAINING'::text` | TRAINING \| LIVE (FR-PLT-016). Switched by the ORG go-live command (permissions config.branch.go_live, config.training_mode.manage) after CFG dependency validation passes; LIVE → TRAINING needs OWNER approval and no OPEN shift. Every operational context stamps training = true on records created while TRAINING. |
| `went_live_at` | timestamp with time zone | null |  |  |
| `went_live_by_user_id` | uuid | null |  |  |
| `site_survey_completed_at` | timestamp with time zone | null |  | Go-live checklist item 9: site survey recorded for pilot branches (gate G-SITE, templates/site-survey-checklist.md). |
| `site_survey_ref` | text | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `org.branch_brand` · RLS

[FR-ORG-002, FR-ORG-011] Brands served by a branch; exactly one primary brand (receipts, QR pages). Several brands per branch (shared kitchen) is R3 (FR-ORG-011); R1 has one row per branch.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `brand_id` | uuid | NOT NULL |  |  |
| `is_primary` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `removed_at` | timestamp with time zone | null |  | Set when the link is removed (app_runtime has no DELETE). NULL = active. Re-adding the same link clears it (upsert on the primary key); the change history is in aud.audit_entry. |

### `org.branch_holiday` · RLS

[FR-ORG-002] Holiday calendar per branch: closed all day, or special hours that replace the weekly hours for that date (e.g. Eid).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `holiday_on` | date | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `is_closed` | boolean | NOT NULL | `true` |  |
| `opens_at` | time without time zone | null |  |  |
| `closes_at` | time without time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `removed_at` | timestamp with time zone | null |  | Set when the link is removed (app_runtime has no DELETE). NULL = active. Re-adding the same link clears it (upsert on the primary key); the change history is in aud.audit_entry. |

### `org.branch_operating_hours` · RLS

[FR-ORG-002, BR-ORG-003] Weekly opening ranges; several ranges per day allowed. A range whose closes_at ≤ opens_at crosses midnight and belongs to the day it starts. Overlap between ranges of the same day is rejected by the service.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `day_of_week` | smallint | NOT NULL |  | ISO day of week: 1 = Monday … 7 = Sunday (Friday = 5), in the branch time zone. |
| `opens_at` | time without time zone | NOT NULL |  |  |
| `closes_at` | time without time zone | NOT NULL |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `removed_at` | timestamp with time zone | null |  | Set when the link is removed (app_runtime has no DELETE). NULL = active. Re-adding the same link clears it (upsert on the primary key); the change history is in aud.audit_entry. |

### `org.brand` · RLS

[FR-ORG-001, BR-ORG-001] Customer-facing brand (EN/BN name, logo, theme, contact). A tenant has ≥ 1 active brand; a brand with active branches cannot be archived (service-enforced).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `code` | text | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `logo_url` | text | null |  |  |
| `theme` | jsonb | NOT NULL | `'{}'::jsonb` | Theme reference for customer channels and receipts: {"primary": "#…", "accent": "#…", "font": "…"} (design-system tokens, D-07). Settings value, not queried relationally. |
| `contact_phone` | text | null |  |  |
| `contact_email` | text | null |  |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `org.channel_closure` · RLS

[FR-ORG-003, BR-ORG-004] Temporary pause of a whole branch (channel NULL) or one channel, with reason and optional automatic reopen time. New orders on a closed channel get CHANNEL_PAUSED; in-flight orders continue. A closure is active when starts_at ≤ now() and neither ended_at nor reopens_at has passed. Audited.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `channel` | core.channel | null |  | Closed channel; NULL = the whole branch. |
| `reason` | text | NOT NULL |  |  |
| `starts_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `reopens_at` | timestamp with time zone | null |  |  |
| `ended_at` | timestamp with time zone | null |  |  |
| `created_by_user_id` | uuid | NOT NULL |  |  |
| `ended_by_user_id` | uuid | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `org.device` · RLS

[FR-ORG-007, FR-ORG-008, FR-ORG-009, BR-ORG-009, BR-ORG-011] A registered device slot bound to exactly one branch and one role mode (POS, WAITER, KDS, EXPO, ORDER_DISPLAY, KIOSK, EDGE_AGENT). PENDING_PAIRING → ACTIVE ⇄ SUSPENDED → REVOKED (terminal). Device profile settings (language, auto-lock, …) are CFG values at DEVICE scope (BR-ORG-010). Count limited per role mode by entitlement (FR-PLT-006).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `name` | text | NOT NULL |  |  |
| `role_mode` | text | NOT NULL |  |  |
| `status` | text | NOT NULL | `'PENDING_PAIRING'::text` |  |
| `receipt_printer_id` | uuid | null |  | Default receipt printer of a POS device (FR-ORG-008); same branch (composite FK). |
| `fingerprint` | text | null |  | Device/browser fingerprint recorded at pairing (FR-ORG-007), used for anomaly detection only. |
| `app_version` | text | null |  |  |
| `os_platform` | text | null |  |  |
| `paired_at` | timestamp with time zone | null |  |  |
| `suspended_at` | timestamp with time zone | null |  |  |
| `suspend_reason` | text | null |  |  |
| `revoked_at` | timestamp with time zone | null |  |  |
| `revoke_reason` | text | null |  |  |
| `revoked_by_user_id` | uuid | null |  |  |
| `wiped_at` | timestamp with time zone | null |  | Set when the device confirms the local wipe after uploading its unsynced outbox (BR-ORG-011). |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `org.device_credential` · RLS

[FR-ORG-007, FR-ORG-009, FR-IAM-008, ADR-012, BR-ORG-011] Device credential issued at pairing: opaque bearer token (only its SHA-256 stored) bound to device, branch and tenant, plus the device public key used to verify signed commands. Rotated every 30 days; a revoked credential is never accepted again. Resolved before any tenant context by org.resolve_device_credential().

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `device_id` | uuid | NOT NULL |  |  |
| `token_hash` | bytea | NOT NULL |  |  |
| `public_key` | bytea | NOT NULL |  |  |
| `issued_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `rotate_after` | timestamp with time zone | NOT NULL |  |  |
| `revoked_at` | timestamp with time zone | null |  |  |
| `revoke_reason` | text | null |  |  |

### `org.device_pairing_code` · RLS

[FR-ORG-007, BR-ORG-008] One-time pairing code for a device slot: 8 characters, valid ≤ 15 minutes, single use. Only the SHA-256 of the normalised code is stored. Exchanged (via org.resolve_pairing_code) for an org.device_credential. Per-IP rate limiting (5 failures) is done in the API gateway.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `device_id` | uuid | NOT NULL |  |  |
| `code_hash` | bytea | NOT NULL |  |  |
| `expires_at` | timestamp with time zone | NOT NULL |  |  |
| `used_at` | timestamp with time zone | null |  |  |
| `failed_attempts` | integer | NOT NULL | `0` |  |
| `invalidated_at` | timestamp with time zone | null |  | Set when a newer code is generated for the same device or the slot is revoked. |
| `created_by_user_id` | uuid | NOT NULL |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `org.device_status` · RLS

[FR-ORG-009, FR-SYN-001, FR-PLT-010] Latest heartbeat per device (one row, upserted). Heartbeats arrive every 30 s; the API writes this row at most once a minute or on change (HOT updates, fillfactor 70). ONLINE / STALE (> 2 min) / OFFLINE (> 10 min) is computed from last_heartbeat_at, never stored.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `device_id` | uuid | NOT NULL |  |  |
| `last_heartbeat_at` | timestamp with time zone | NOT NULL |  |  |
| `app_version` | text | null |  |  |
| `connectivity_mode` | text | null |  |  |
| `outbox_size` | integer | null |  |  |
| `outbox_oldest_at` | timestamp with time zone | null |  |  |
| `battery_percent` | smallint | null |  |  |
| `lna_permission_state` | text | NOT NULL | `'UNKNOWN'::text` | Chrome Local Network Access permission for the edge agent host as last reported by the device (granted at pairing, Q-357). DENIED blocks LAN mode and shows in the go-live checklist. |
| `printer_status` | jsonb | null |  | Per-printer status reported via the agent: {"<printer_id>": "OK\|ERROR\|OFFLINE\|PAPER_OUT"}. |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `org.dining_table` · RLS

[FR-ORG-005, FR-QR-001, BR-ORG-005, BR-ORG-006] A physical table: label (unique per branch among non-archived tables), capacity, zone, floor-plan geometry, combinable/active/out-of-service flags and the current QR token version. Deactivation with an OPEN dining session is rejected (TABLE_IN_USE, checked by the service against ord). The derived display status is computed, never stored.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `floor_id` | uuid | NOT NULL |  |  |
| `zone_id` | uuid | null |  | Optional zone; must be on the same floor as the table (composite FK on floor_id), hence in the same branch. |
| `label` | text | NOT NULL |  |  |
| `capacity` | smallint | NOT NULL |  |  |
| `shape` | text | NOT NULL | `'SQUARE'::text` |  |
| `pos_x` | numeric(8,2) | NOT NULL | `0` |  |
| `pos_y` | numeric(8,2) | NOT NULL | `0` |  |
| `width` | numeric(8,2) | NOT NULL | `80` |  |
| `height` | numeric(8,2) | NOT NULL | `80` |  |
| `rotation_deg` | smallint | NOT NULL | `0` |  |
| `is_combinable` | boolean | NOT NULL | `true` |  |
| `is_active` | boolean | NOT NULL | `true` |  |
| `is_out_of_service` | boolean | NOT NULL | `false` |  |
| `out_of_service_reason` | text | null |  |  |
| `cleaning_since` | timestamp with time zone | null |  | CLEANING flag (state-machines §Table): set when a session on the table closes or moves away, cleared by MarkTableClean (ord_setTableState, FR-DIN-007 AC-3). The display state is computed (OUT_OF_SERVICE > OCCUPIED > CLEANING > AVAILABLE). The dining module sets this flag and is_out_of_service through the ORG module's table-status service. |
| `qr_token_version` | integer | NOT NULL | `1` | Version embedded in the signed QR table token (tenant, branch, table, version; HMAC key in the secrets store, FR-QR-001). Regenerate increments it, so older printed codes resolve to "no longer valid". The token itself is not stored. |
| `qr_token_rotated_at` | timestamp with time zone | null |  |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `org.edge_agent` · RLS

[FR-SYN-001, FR-ORG-007, NFR-SEC-007, ADR-007] Identity of a branch edge agent (a device with role mode EDGE_AGENT): DNS label for wss://<hostname_label>.edge.<platform-domain>, reported LAN IP, DNS record status and certificate metadata (ACME DNS-01, publicly trusted, Q-357). The private key is never stored in the database. Sync state (cursors, command log, leases) belongs to syn. One active agent per branch in R1.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `device_id` | uuid | NOT NULL |  |  |
| `hostname_label` | text | NOT NULL |  | Random DNS label (globally unique) of the agent host; never derived from tenant or branch names. |
| `lan_ip` | inet | null |  |  |
| `lan_ip_reported_at` | timestamp with time zone | null |  |  |
| `dns_status` | text | NOT NULL | `'PENDING'::text` |  |
| `certificate_serial` | text | null |  |  |
| `certificate_sha256` | bytea | null |  |  |
| `certificate_not_before` | timestamp with time zone | null |  |  |
| `certificate_not_after` | timestamp with time zone | null |  | Certificate expiry; renewal starts 30 days before, monitored by the platform ops view. |
| `image_version` | text | null |  |  |
| `retired_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `org.floor` · RLS

[FR-ORG-004, BR-ORG-005] A floor/room of a branch with its floor-plan canvas. Archived, never deleted, once used (BR-ORG-005).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `sort_order` | integer | NOT NULL | `0` |  |
| `background_image_url` | text | null |  |  |
| `canvas_width` | integer | NOT NULL | `1200` |  |
| `canvas_height` | integer | NOT NULL | `800` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `org.legal_entity` · RLS

[FR-ORG-002, FR-BIL-005, FR-PLT-001] The registered business (VAT payer) that issues invoices for one or more branches. Holds the central VAT BIN; a branch may carry its own unit BIN (org.branch.vat_bin). Registration kind and BIN format rules are [Verify] under gate G-TAX.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `legal_name` | text | NOT NULL |  |  |
| `trade_name` | text | null |  |  |
| `vat_bin` | text | null |  | Business Identification Number (NBR). Format validated by the service ([Verify] G-TAX); snapshotted onto every invoice by BIL. |
| `vat_registration_kind` | text | NOT NULL | `'VAT'::text` | VAT \| TURNOVER_TAX \| NOT_REGISTERED; drives which invoice template applies ([Verify] G-TAX). |
| `registered_address` | jsonb | NOT NULL | `'{}'::jsonb` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `org.printer` · RLS

[FR-ORG-010, FR-INT-001, BR-ORG-012] Printer registry: connection (NETWORK ip:port; USB on the agent host; BLUETOOTH reserved R3), ESC/POS, 58/80 mm paper, roles. Bangla is rendered as raster images by the edge agent by default (Q-169, gate G-SITE). Live status comes from org.device_status.printer_status.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `name` | text | NOT NULL |  |  |
| `connection_type` | text | NOT NULL | `'NETWORK'::text` |  |
| `network_host` | text | null |  |  |
| `network_port` | integer | null |  |  |
| `host_device_id` | uuid | null |  | Device the printer is attached to (USB on the edge agent host or a POS); same branch. |
| `protocol` | text | NOT NULL | `'ESC_POS'::text` |  |
| `paper_width_mm` | smallint | NOT NULL | `80` |  |
| `bangla_render_mode` | text | NOT NULL | `'RASTER'::text` | RASTER (default: agent prints Bangla as GS v 0 raster images, printer fonts irrelevant, Q-169) \| PRINTER_FONT (only for printers verified on site). |
| `role_kinds` | text[] | NOT NULL | `'{}'::text[]` |  |
| `is_active` | boolean | NOT NULL | `true` |  |
| `last_test_print_at` | timestamp with time zone | null |  | Last test print (EN + BN) through the agent; go-live checklist item 5 needs a successful test on every active printer (FR-PLT-016). |
| `last_test_print_ok` | boolean | null |  |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `org.station` · RLS

[FR-ORG-006, FR-KIT-001, BR-ORG-007, BR-ORG-012] A preparation station of a branch: its type, KOT printer, backup printer and fallback station (used for new items when deactivated, else NO_ROUTE). KDS devices bind via org.station_device. Each station needs a KDS or a KOT printer (dependency validation, FR-CFG-006). Several stations may share a printer (warning only).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `station_type_id` | uuid | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `output_mode` | text | NOT NULL | `'KDS_AND_PRINT'::text` | How the station receives tickets (FR-KIT-006): KDS screen, printed KOT, or both. PRINT_ONLY and KDS_AND_PRINT need kot_printer_id (service-enforced, so a station can be created before its printer). |
| `kot_printer_id` | uuid | null |  |  |
| `backup_printer_id` | uuid | null |  |  |
| `fallback_station_id` | uuid | null |  |  |
| `is_active` | boolean | NOT NULL | `true` |  |
| `sort_order` | integer | NOT NULL | `0` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `org.station_device` · RLS

[FR-ORG-006, FR-ORG-008, FR-KIT-002] Binding of KDS/EXPO devices to the stations they display (a KDS may show several stations in a small kitchen). Role mode must be KDS or EXPO (service-enforced).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `station_id` | uuid | NOT NULL |  |  |
| `device_id` | uuid | NOT NULL |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `removed_at` | timestamp with time zone | null |  | Set when the link is removed (app_runtime has no DELETE). NULL = active. Re-adding the same link clears it (upsert on the primary key); the change history is in aud.audit_entry. |

### `org.station_type` · RLS

[FR-ORG-006, FR-KIT-001, BR-ORG-007] Tenant-wide list of preparation station types (e.g. GRILL, BAR, DESSERT, EXPO). Catalog products route to a station type; each branch maps each type to one active station.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `code` | text | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `is_expo` | boolean | NOT NULL | `false` |  |
| `sort_order` | integer | NOT NULL | `0` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `org.zone` · RLS

[FR-ORG-004, FR-WTR-001] A section of a floor (e.g. "Terrace") with an optional default waiter used for table assignment.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `floor_id` | uuid | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `default_waiter_user_id` | uuid | null |  | Default waiter for tables in the zone; composite FK to iam.app_user added in 030_iam.sql. |
| `sort_order` | integer | NOT NULL | `0` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

## Schema `pay`

### `pay.payment` · RLS

[FR-PAY-002, FR-PAY-003, FR-PAY-004, FR-PAY-005, FR-PAY-007, FR-PAY-008, BR-PAY-002, BR-PAY-003, BR-PAY-004, BR-PAY-005, BR-PAY-008, BR-PAY-009, BR-PAY-015, ADR-009] Immutable fact of one tender against one check (split tender = several payments on one check). id is the client-generated payment id (UUIDv7) and command_id the Idempotency-Key, so retries and offline replays create exactly one payment. Status lives in pay.payment_status_event (current = highest seq): synchronous methods (cash, external card, manual MFS) are created with a single CAPTURED event; gateway payments (R2) start INITIATED. Never updated or deleted; a void is a VOIDED status event plus, for cash, a CASH_SALE_VOID movement. No card number is ever stored (BR-PAY-004).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  | ref csh.business_day (cross-context, no FK). |
| `check_id` | uuid | NOT NULL |  | ref bil.check (cross-context, no FK). R1: one payment pays one check; order prepayment allocations (kiosk/online) are R2 (pay.md §4). |
| `command_id` | uuid | NOT NULL |  |  |
| `payment_method_id` | uuid | NOT NULL |  |  |
| `method_type` | text | NOT NULL |  |  |
| `provider` | text | null |  |  |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `amount_minor` | bigint | NOT NULL |  | Amount applied to the check (≤ its balance, BR-PAY-005); for cash min(tendered, balance) — the excess is change, never stored as overpayment (BR-PAY-003). |
| `tendered_minor` | bigint | null |  |  |
| `change_minor` | bigint | null |  |  |
| `rounding_minor` | bigint | NOT NULL | `0` | Cash rounding applied with this payment (FR-PRC-011), outside the VAT base; mirrored as a bil.check_charge ROUNDING_ADJUSTMENT. amount_minor already includes it. |
| `tip_minor` | bigint | NOT NULL | `0` | Tip recorded with the payment, outside sales and VAT (FR-PAY-012, R2); 0 in R1. |
| `split_portion_no` | smallint | null |  | Portion k of an equal split in N (FR-BIL-002): the balance is divided on one check; the remainder poisha go to portion 1 (BR-BIL-004). |
| `split_portion_count` | smallint | null |  |  |
| `card_type` | text | null |  |  |
| `card_last4` | text | null |  | At most the last 4 digits; never a PAN (BR-PAY-004). |
| `approval_code` | text | null |  | Terminal approval/reference code (required when the method says so). The CHECK rejects any run of ≥ 12 digits so a card number cannot be stored by mistake. |
| `terminal_ref` | text | null |  |  |
| `provider_txn_id` | text | null |  | MFS TrxID (FR-PAY-007) or gateway transaction id (R2). Unique per provider within the tenant (uq_payment_provider_txn, BR-PAY-008). |
| `payer_hint` | text | null |  | Optional last digits of the sender's MFS number. |
| `shift_id` | uuid | null |  | ref csh.shift (cross-context, no FK). Required for CASH: the OPEN shift of the capturing device's register (BR-PAY-002); also stamped on non-cash payments so the shift close can reconcile card totals. |
| `register_id` | uuid | null |  | ref csh.register (cross-context, no FK). Register of the capturing device; if this payment makes the check PAID, its series numbers the invoice. |
| `device_id` | uuid | NOT NULL |  |  |
| `captured_by_user_id` | uuid | NOT NULL |  |  |
| `channel` | core.channel | NOT NULL | `'POS'::text` |  |
| `connectivity_mode` | text | NOT NULL |  | Device mode at capture. Card and MFS payments recorded while not ONLINE must be verified (Payments to verify, CAND-14). |
| `is_verification_required` | boolean | NOT NULL | `false` | TRUE for every MFS_MANUAL payment (reconciled against the merchant statement) and for CARD_EXTERNAL captured offline. Open until a VERIFIED row exists in pay.payment_verification. |
| `occurred_at` | timestamp with time zone | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `pay.payment_method` · RLS

[FR-PAY-001, BR-PAY-001, BR-PAY-015, Q-209] A payment method a tenant accepts: type (CASH, CARD_EXTERNAL, MFS_MANUAL, GATEWAY (R2), OTHER), provider (BKASH, NAGAD, ROCKET, … for MFS; gateway name for GATEWAY), EN/BN display name, enabled channels, whether a reference is required, whether it is allowed offline, whether it opens the drawer, and sort order. Offered and accepted only if also enabled for the branch (pay.payment_method_branch), entitled (FR-CFG-004) and, offline, on the offline allow-list (CASH, CARD_EXTERNAL, MFS_MANUAL per payments.mfs_manual_offline_allowed). The server re-validates on every payment.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `code` | text | NOT NULL |  |  |
| `method_type` | text | NOT NULL |  |  |
| `provider` | text | null |  | MFS provider or gateway code (e.g. BKASH, NAGAD, ROCKET, SSLCOMMERZ). TrxID patterns per provider are [Verify] (FR-PAY-007 AC-2) and live in configuration. |
| `display_name` | core.i18n_text | NOT NULL |  |  |
| `enabled_channels` | text[] | NOT NULL | `ARRAY['POS'::text]` |  |
| `is_reference_required` | boolean | NOT NULL | `false` |  |
| `is_allowed_offline` | boolean | NOT NULL | `false` | Offline allow-list flag (FR-SYN-007): never for GATEWAY; MFS_MANUAL follows payments.mfs_manual_offline_allowed (default on, Q-209). |
| `opens_drawer` | boolean | NOT NULL | `false` |  |
| `sort_order` | integer | NOT NULL | `0` |  |
| `is_active` | boolean | NOT NULL | `true` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `pay.payment_method_branch` · RLS

[FR-PAY-001, BR-PAY-001] Methods enabled per branch, optionally narrowing the channels (NULL = the method's channels).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `payment_method_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `is_enabled` | boolean | NOT NULL | `true` |  |
| `enabled_channels` | text[] | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `pay.payment_status_event` · RLS

[FR-PAY-006, FR-PAY-008, FR-PAY-009, FR-PAY-011, BR-PAY-006, BR-PAY-014, ADR-009, design-conventions §1.8] Append-only state transitions of a payment (state machine: INITIATED → PENDING → CAPTURED \| FAILED \| CANCELLED; CAPTURED → VOIDED). Current status = row with the highest seq. Each status is reached at most once; a late gateway capture after FAILED is accepted only through a supervisor-reviewed reconciliation case (RECONCILIATION + approval). A void needs a reason, the current OPEN shift and the payment not yet invoiced (service-enforced, BR-PAY-014); above the limit an approval.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `payment_id` | uuid | NOT NULL |  |  |
| `seq` | smallint | NOT NULL |  |  |
| `from_status` | text | null |  |  |
| `to_status` | text | NOT NULL |  |  |
| `source` | text | NOT NULL |  |  |
| `reason_code` | text | null |  |  |
| `note` | text | null |  |  |
| `approval_id` | uuid | null |  |  |
| `actor_user_id` | uuid | null |  |  |
| `device_id` | uuid | null |  |  |
| `shift_id` | uuid | null |  | ref csh.shift (cross-context, no FK): for VOIDED, the still-OPEN shift in which the void happens (BR-CSH-005). |
| `callback_inbox_id` | uuid | null |  | ref intg webhook inbox row (cross-context, no FK) that carried a verified gateway callback (R2, NFR-REL-003). |
| `connectivity_mode` | text | NOT NULL | `'ONLINE'::text` |  |
| `occurred_at` | timestamp with time zone | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `pay.payment_verification` · RLS

[FR-PAY-003, FR-PAY-007, FR-RPT-004, BR-PAY-015, Q-209, CAND-14] Append-only verification of a payment that requires it (pay.payment.is_verification_required): VERIFIED against the terminal slip or MFS statement (payments.payment.verify or payments.mfs.verify), or DISPUTED, which raises a sync conflict case (FR-SYN-009). A disputed payment can later be VERIFIED or resolved by refund. "Payments to verify" = required, not VERIFIED, captured offline; the reconciliation report also lists every unverified MFS payment.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `payment_id` | uuid | NOT NULL |  |  |
| `outcome` | text | NOT NULL |  |  |
| `evidence` | text | NOT NULL |  |  |
| `note` | text | null |  |  |
| `verified_by_user_id` | uuid | NOT NULL |  |  |
| `conflict_case_id` | uuid | null |  | ref syn conflict case (cross-context, no FK) raised for a DISPUTED payment; open cases block day close (BR-SYN-019). |
| `occurred_at` | timestamp with time zone | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `pay.refund` · RLS

[FR-PAY-010, FR-BIL-006, BR-PAY-011, BR-PAY-012, BR-PAY-013, BR-PAY-015, Q-160, Q-227] Immutable refund request: full, partial or item-based, against an invoiced check, with a mandatory reason code. Status lives in pay.refund_status_event: REQUESTED → APPROVED → COMPLETED \| FAILED (FAILED → APPROVED on retry), or REJECTED. Refunds requested offline arrive as REQUESTED only; approval and completion happen online (Q-160). Allocated to the original payments (pay.refund_allocation); cumulative refunds never exceed what was captured (BR-PAY-011, service-enforced). Completion issues a Mushak 6.7 credit note.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  | ref csh.business_day (cross-context, no FK): day the refund was requested. Reports use the credit note's day (Q-221). |
| `check_id` | uuid | NOT NULL |  | ref bil.check (cross-context, no FK). |
| `invoice_id` | uuid | NOT NULL |  | ref bil.invoice (cross-context, no FK). Refunds always follow an issued invoice; before issue a payment is voided instead (BR-PAY-014). |
| `command_id` | uuid | NOT NULL |  |  |
| `refund_kind` | text | NOT NULL |  |  |
| `destination` | text | NOT NULL |  | ORIGINAL_METHOD (gateway refund API in R2; MFS_MANUAL / CARD_EXTERNAL completed manually with a reference) or CASH from the current OPEN shift. |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `amount_minor` | bigint | NOT NULL |  | Refund amount incl. proportional VAT and charges (item refunds computed by the calculator). = Σ pay.refund_allocation.amount_minor (SI-PAY-08). |
| `reason_code` | text | NOT NULL |  |  |
| `reason_text` | text | null |  |  |
| `requested_by_user_id` | uuid | NOT NULL |  |  |
| `device_id` | uuid | null |  |  |
| `connectivity_mode` | text | NOT NULL |  |  |
| `occurred_at` | timestamp with time zone | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `pay.refund_allocation` · RLS

[FR-PAY-010, BR-PAY-011] Append-only split of a refund over the original payments it reverses. For every payment Σ allocations of non-REJECTED refunds ≤ its captured amount (service-enforced under a lock on the check).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `refund_id` | uuid | NOT NULL |  |  |
| `payment_id` | uuid | NOT NULL |  |  |
| `amount_minor` | bigint | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `pay.refund_item` · RLS

[FR-PAY-010] Append-only items of an ITEM refund: which invoice line and how many whole units, with the amount incl. proportional VAT and charges from the calculator. The credit-note lines are built from these.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `refund_id` | uuid | NOT NULL |  |  |
| `line_no` | smallint | NOT NULL |  |  |
| `invoice_line_id` | uuid | NOT NULL |  | ref bil.invoice_line (cross-context, no FK). |
| `order_item_id` | uuid | null |  | ref ord.order_item (cross-context, no FK); inventory effect (waste vs return) is R3. |
| `quantity` | integer | NOT NULL |  |  |
| `amount_minor` | bigint | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `pay.refund_status_event` · RLS

[FR-PAY-010, BR-PAY-012, BR-PAY-013, Q-160, Q-227, Q-104] Append-only refund transitions (current status = highest seq). APPROVED needs an iam.approval (payments.refund.approve within the approver's limit: BRANCH_MANAGER ≤ ৳5,000, above → OWNER; requester ≠ approver unless self-approval is allowed, flagged is_self_approved) or a configured auto-approval below a threshold. Every transition after REQUESTED is ONLINE only (no refunds executed offline). COMPLETED carries the credit note issued in the same transaction and, for cash, the shift and the CASH_REFUND movement.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `refund_id` | uuid | NOT NULL |  |  |
| `seq` | smallint | NOT NULL |  |  |
| `from_status` | text | null |  |  |
| `to_status` | text | NOT NULL |  |  |
| `is_auto_approved` | boolean | NOT NULL | `false` |  |
| `approval_id` | uuid | null |  |  |
| `actor_user_id` | uuid | null |  |  |
| `reason_code` | text | null |  |  |
| `completion_method` | text | null |  |  |
| `completion_ref` | text | null |  | Manual reference for refunds completed outside the system (MFS transfer id, terminal refund slip) or the gateway refund id (R2). |
| `shift_id` | uuid | null |  | ref csh.shift (cross-context, no FK): OPEN shift paying out a cash refund. |
| `cash_movement_id` | uuid | null |  | ref csh.cash_movement (cross-context, no FK): the CASH_REFUND movement. |
| `credit_note_id` | uuid | null |  | ref bil.credit_note (cross-context, no FK): Mushak 6.7 credit note issued on COMPLETED (BR-PAY-013). |
| `connectivity_mode` | text | NOT NULL | `'ONLINE'::text` |  |
| `occurred_at` | timestamp with time zone | NOT NULL |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

## Schema `plt`

### `plt.entitlement_override` · RLS

[FR-PLT-005, BR-PLT-007] Platform-granted per-tenant override of one feature (enable/disable a module or channel, or add to a limit, e.g. "+2 devices until 2027-03-01"), with reason and optional expiry. Written by the platform console (app_platform), audited.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `feature_code` | text | NOT NULL |  |  |
| `is_enabled` | boolean | null |  |  |
| `limit_delta` | integer | null |  |  |
| `reason` | text | NOT NULL |  |  |
| `starts_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `expires_at` | timestamp with time zone | null |  |  |
| `created_by_platform_user_id` | uuid | NOT NULL |  |  |
| `revoked_at` | timestamp with time zone | null |  |  |
| `revoked_by_platform_user_id` | uuid | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `plt.entitlement_snapshot` · RLS

[FR-PLT-005, BR-PLT-006, BR-PLT-007] Append-only, versioned resolution of a tenant's effective entitlements. The current snapshot is the highest snapshot_version. Consumers (isEntitled/limit) read it through a cache invalidated by the EntitlementsChanged event (≤ 60 s, FR-PLT-005 AC-3).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `snapshot_version` | integer | NOT NULL |  |  |
| `subscription_id` | uuid | null |  |  |
| `subscription_status` | text | null |  |  |
| `features` | jsonb | NOT NULL |  | Resolved map {"<feature_code>": {"enabled": bool, "limit": int\|null}} after plan ∪ add-ons (R2) ∪ overrides and subscription-state filtering. |
| `valid_until` | timestamp with time zone | null |  | Earliest override expiry or subscription boundary; the worker recomputes at that time. |
| `cause` | text | NOT NULL |  |  |
| `computed_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `plt.feature`

[FR-PLT-003, FR-PLT-005, FR-PLT-006] PLATFORM-GLOBAL: code-defined catalog of entitlement keys shared by all tenants (modules e.g. kds, channels e.g. channel.qr, limits e.g. limit.branches, limit.devices.pos, limit.users). Seeded by migrations; module dependency rules live in CFG (FR-CFG-006).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `code` | text | NOT NULL |  |  |
| `kind` | text | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `description` | text | null |  |  |
| `available_when_expired` | boolean | NOT NULL | `false` | TRUE for the read-only modules that stay available when the subscription is EXPIRED or the tenant SUSPENDED (reports, exports; FR-PLT-005, FR-PLT-007). |
| `deprecated_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `plt.plan`

[FR-PLT-003] PLATFORM-GLOBAL: the package catalog is defined by the platform and shared by all tenants. Content (features, limits, price) lives in plt.plan_version.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `code` | text | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `description` | text | null |  |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `plt.plan_version`

[FR-PLT-003, BR-PLT-005] PLATFORM-GLOBAL: immutable versions of a platform plan, shared by all tenants. Editing a published plan creates a new version; subscriptions keep their version until migrated. RETIRED = no longer sold, still valid for existing subscriptions.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `plan_id` | uuid | NOT NULL |  |  |
| `version_no` | integer | NOT NULL |  |  |
| `status` | text | NOT NULL | `'DRAFT'::text` |  |
| `trial_days` | integer | NOT NULL | `0` |  |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `monthly_price_minor` | bigint | null |  | List price, informational in R1 (platform billing is R2, FR-PLT-009). Billing basis per branch/terminal is [Open Q-168]. |
| `annual_price_minor` | bigint | null |  |  |
| `published_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `plt.plan_version_feature`

[FR-PLT-003, FR-PLT-005] PLATFORM-GLOBAL: modules, channels and limits included in a plan version (platform catalog data, no tenant data).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `plan_version_id` | uuid | NOT NULL |  |  |
| `feature_code` | text | NOT NULL |  |  |
| `limit_value` | integer | null |  | For LIMIT features: the maximum count (NULL = unlimited). NULL for MODULE/CHANNEL features (presence = included). |

### `plt.platform_mfa_factor`

[FR-IAM-012, BR-IAM-013] PLATFORM-GLOBAL: MFA factors of platform users (platform realm, no tenant). Tenant-user MFA (OWNER and ORG_ADMIN from R1, FR-IAM-009, CR-007) is iam.mfa_factor.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `platform_user_id` | uuid | NOT NULL |  |  |
| `kind` | text | NOT NULL |  |  |
| `label` | text | null |  |  |
| `totp_secret_enc` | bytea | null |  | TOTP seed encrypted with a KMS data key (envelope encryption); the plaintext seed is never stored. |
| `webauthn_credential_id` | bytea | null |  |  |
| `webauthn_public_key` | bytea | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `last_used_at` | timestamp with time zone | null |  |  |
| `revoked_at` | timestamp with time zone | null |  |  |

### `plt.platform_session`

[FR-IAM-012, FR-IAM-008, BR-IAM-002] PLATFORM-GLOBAL: platform-console sessions of platform users (platform realm, no tenant). Only the SHA-256 of the opaque cookie token is stored.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `platform_user_id` | uuid | NOT NULL |  |  |
| `token_hash` | bytea | NOT NULL |  |  |
| `mfa_verified_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `last_seen_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `idle_expires_at` | timestamp with time zone | NOT NULL |  |  |
| `absolute_expires_at` | timestamp with time zone | NOT NULL |  |  |
| `revoked_at` | timestamp with time zone | null |  |  |
| `revoke_reason` | text | null |  |  |
| `ip` | inet | null |  |  |
| `user_agent` | text | null |  |  |

### `plt.platform_user`

[FR-IAM-012, BR-IAM-016, BR-IAM-011, FR-PLT-011] PLATFORM-GLOBAL: platform staff (super admin, support, finance) belong to no tenant; they are a separate identity realm with their own login domain. No access for app_runtime/app_readonly. ACTIVE requires MFA enrolment (MFA mandatory for platform users from R1).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `email` | text | NOT NULL |  |  |
| `display_name` | text | NOT NULL |  |  |
| `role` | text | NOT NULL |  |  |
| `status` | text | NOT NULL | `'INVITED'::text` |  |
| `password_hash` | text | null |  | argon2id PHC string; never returned by any API. NULL until the invitation is accepted. |
| `mfa_enrolled_at` | timestamp with time zone | null |  |  |
| `failed_login_count` | integer | NOT NULL | `0` |  |
| `locked_until` | timestamp with time zone | null |  |  |
| `last_login_at` | timestamp with time zone | null |  |  |
| `deactivated_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `plt.subscription` · RLS

[FR-PLT-004, FR-PLT-007, BR-PLT-006, BR-PLT-009] A tenant's subscription to a plan version. States TRIAL → ACTIVE → PAST_DUE → GRACE (platform.grace_days, default 7) → EXPIRED; CANCELLED. Written by the platform console (app_platform); tenants read it. Every state change recomputes entitlements (new plt.entitlement_snapshot) and emits the EntitlementsChanged event (name fixed in D-04).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `plan_version_id` | uuid | NOT NULL |  |  |
| `term` | text | NOT NULL |  |  |
| `status` | text | NOT NULL |  |  |
| `billing_basis` | text | null |  | FLAT \| PER_BRANCH \| PER_TERMINAL; NULL until Q-168 (pricing basis) is decided. Informational in R1. |
| `starts_at` | timestamp with time zone | NOT NULL |  |  |
| `trial_ends_at` | timestamp with time zone | null |  |  |
| `current_period_ends_at` | timestamp with time zone | NOT NULL |  |  |
| `grace_ends_at` | timestamp with time zone | null |  | End of grace; EXPIRED channel closure then waits for the next business-day close (BR-PLT-009), done by the CFG draining job. |
| `is_auto_renew` | boolean | NOT NULL | `true` |  |
| `cancelled_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `plt.support_access_grant` · RLS

[FR-PLT-011, BR-PLT-012, BR-PLT-013, FR-AUD-006] Tenant-approved, time-boxed (≤ 24 h) access of platform support to one tenant. Requested in the platform console; approved/rejected/revoked by the tenant OWNER or ORG_ADMIN (tenant.support_access.approve) or, in an emergency, by a second platform approver (owner notified immediately). Every request made under a grant carries supportGrantId and is audited.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `requested_by_platform_user_id` | uuid | NOT NULL |  |  |
| `access_level` | text | NOT NULL |  |  |
| `branch_ids` | uuid[] | null |  | Branches in scope; NULL = all branches. ref org.branch (array, no FK); the service validates them against the tenant. |
| `reason` | text | NOT NULL |  |  |
| `ticket_ref` | text | NOT NULL |  |  |
| `requested_duration_minutes` | integer | NOT NULL |  |  |
| `status` | text | NOT NULL | `'REQUESTED'::text` |  |
| `is_emergency` | boolean | NOT NULL | `false` |  |
| `approved_by_user_id` | uuid | null |  | Tenant approver (OWNER/ORG_ADMIN); FK to iam.app_user added in 030_iam.sql. |
| `emergency_approver_platform_user_id` | uuid | null |  | Second platform approver for an emergency grant (BR-PLT-013); must differ from the requester. |
| `decided_at` | timestamp with time zone | null |  |  |
| `starts_at` | timestamp with time zone | null |  |  |
| `expires_at` | timestamp with time zone | null |  | Grant ends here; the API rejects requests after it (FR-PLT-011 AC-3) and a job sets status EXPIRED. |
| `owner_notified_at` | timestamp with time zone | null |  |  |
| `revoked_at` | timestamp with time zone | null |  |  |
| `revoked_by_user_id` | uuid | null |  |  |
| `revoked_by_platform_user_id` | uuid | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `plt.tenant` · RLS

[FR-PLT-001, FR-PLT-002, BR-PLT-001, BR-PLT-002, BR-PLT-003] PLATFORM-GLOBAL: the tenant registry is the root of tenancy, so it has no tenant_id column (id IS the tenant id). It still has RLS (policy tenant_self: a runtime session sees only its own tenant row); create/suspend/reactivate run as app_platform from the platform console. Tenant lookup by slug before a tenant context exists goes through plt.resolve_tenant_by_slug().

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `slug` | text | NOT NULL |  | Subdomain/tenant code used for tenant resolution at login (FR-IAM-001). Unique; immutable once slug_locked_at is set (BR-PLT-002, trigger plt.guard_tenant_slug). Reserved words (www, api, admin, edge, …) are rejected by the service. |
| `legal_name` | text | NOT NULL |  |  |
| `trade_name` | text | NOT NULL |  |  |
| `country_code` | character(2) | NOT NULL | `'BD'::bpchar` |  |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `time_zone` | text | NOT NULL | `'Asia/Dhaka'::text` |  |
| `default_locale` | text | NOT NULL | `'bn'::text` |  |
| `vat_bin` | text | null |  | Optional tenant-level VAT BIN (FR-PLT-001). The BIN printed on invoices comes from org.legal_entity / org.branch (FR-ORG-002); format rules [Verify] G-TAX. |
| `status` | text | NOT NULL | `'ACTIVE'::text` | TRIAL \| ACTIVE \| SUSPENDED (restricted mode, FR-PLT-002) \| OFFBOARDING \| OFFBOARDED (reserved, FR-PLT-014 R3). Subscription expiry restricted mode is derived from plt.subscription, not stored here. |
| `status_before_suspension` | text | null |  | State restored by reactivation (FR-PLT-002 "Reactivate restores the previous state"). |
| `suspended_at` | timestamp with time zone | null |  |  |
| `suspension_reason` | text | null |  |  |
| `slug_locked_at` | timestamp with time zone | null |  | Set when the first branch goes LIVE (FR-PLT-016); after that the slug cannot change (BR-PLT-002). |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `plt.tenant_usage_counter` · RLS

[FR-PLT-006, BR-PLT-008] Count of active (non-deactivated) branches, devices per role mode and users per tenant, one row per LIMIT feature. Creation commands lock the row (SELECT … FOR UPDATE) in the same transaction as the insert, so two requests for the last slot cannot both succeed (FR-PLT-006 AC-2).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `feature_code` | text | NOT NULL |  |  |
| `used_count` | integer | NOT NULL | `0` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

## Schema `prc`

### `prc.branch_tax_profile` · RLS

[FR-PRC-003, CAND-05, FR-PLT-016] Effective-dated assignment of a tax profile to a branch (branch time zone). Switching profile takes effect from effective_from and never re-prices existing lines. A branch needs a profile before go-live (checklist).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `tax_profile_id` | uuid | NOT NULL |  |  |
| `effective_from` | date | NOT NULL |  |  |
| `created_by_user_id` | uuid | NOT NULL |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `prc.charge_rule` · RLS

[FR-PRC-005, FR-PRC-006, FR-PRC-007, BR-PRC-010, BR-PRC-011, BR-PRC-012, FR-TKW-004] Check-level charges: SERVICE (percent or fixed; channel, fulfillment and min-guest filters; pilot default rate 0%), PACKAGING (per eligible item — product flag is_packaging_unit — or per order; never dine-in) and DELIVERY (R2, zone-based). branch_id NULL = every branch of the tenant. Taxable when tax_category_id is set (VAT on the service charge is the default, pricing.service_charge_taxable). Waiving a SERVICE charge needs pricing.service_charge.waive. Applied amounts are snapshotted on bil check charges.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | null |  |  |
| `kind` | text | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `calc_method` | text | NOT NULL |  |  |
| `rate_percent` | core.percent | null |  |  |
| `amount_minor` | bigint | null |  |  |
| `channels` | text[] | null |  | Channel filter; NULL = all channels. |
| `fulfillment_types` | text[] | null |  | Fulfillment filter; NULL = all (PACKAGING rules must not include DINE_IN, BR-PRC-011). |
| `min_guests` | smallint | null |  |  |
| `tax_category_id` | uuid | null |  |  |
| `is_waivable` | boolean | NOT NULL | `true` |  |
| `priority` | integer | NOT NULL | `0` |  |
| `valid_from` | timestamp with time zone | null |  |  |
| `valid_to` | timestamp with time zone | null |  |  |
| `is_active` | boolean | NOT NULL | `true` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `prc.price_list` · RLS

[FR-PRC-001, BR-PRC-001, BR-PRC-002] Price overrides for a scope (tenant, brand or branch) with optional channel and fulfillment filters, validity window and priority. Resolution: most specific scope (branch > brand > tenant; channel+fulfillment > channel > none) → priority → catalog base price. Equal specificity and priority is an ambiguity that blocks catalog publishing. The resolved list id is snapshotted on each order line. Time-of-day recurrence (happy hour) is R3.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `scope_kind` | text | NOT NULL |  |  |
| `brand_id` | uuid | null |  |  |
| `branch_id` | uuid | null |  |  |
| `channel` | core.channel | null |  |  |
| `fulfillment_type` | core.fulfillment_type | null |  |  |
| `priority` | integer | NOT NULL | `0` |  |
| `valid_from` | timestamp with time zone | null |  |  |
| `valid_to` | timestamp with time zone | null |  |  |
| `is_active` | boolean | NOT NULL | `true` |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `prc.price_list_entry` · RLS

[FR-PRC-001] Price of one product, variant or modifier (delta) in a price list, in poisha. Soft-removed with removed_at (re-adding clears it); published pricing snapshots carry history.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `price_list_id` | uuid | NOT NULL |  |  |
| `target_kind` | text | NOT NULL |  |  |
| `target_id` | uuid | NOT NULL |  | ref cat.product / cat.variant / cat.modifier according to target_kind (cross-context, no FK). Validated at catalog publish. |
| `price_minor` | bigint | NOT NULL |  |  |
| `removed_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `prc.price_mode_period` · RLS

[FR-PRC-003, BR-PRC-006, Q-114, Q-156] Tenant price mode over time: TAX_EXCLUSIVE (default; menus show "Prices exclude 5% VAT") or TAX_INCLUSIVE (tax extracted from the price). Inherited by every branch and channel. The mode in force at submission is snapshotted on each order; a change never re-prices submitted lines. A tenant with no row is TAX_EXCLUSIVE.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `price_mode` | text | NOT NULL |  |  |
| `effective_from` | timestamp with time zone | NOT NULL |  |  |
| `created_by_user_id` | uuid | NOT NULL |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `prc.pricing_snapshot` · RLS

[FR-PRC-012, BR-PRC-019, FR-PRC-014, FR-SYN-010, ADR-009] Immutable rulesSnapshot for one branch: price mode, resolved price lists, tax profile rules (with effective dates), charge rules and discount reasons, as consumed by calculate(input, rulesSnapshot) in packages/domain on the server and on offline devices. Rebuilt and published (one PUBLISHED per branch) whenever the catalog is published or a pricing input changes; orders record the snapshot and calculator version they were priced with. Content never changes (trigger prc.guard_pricing_snapshot).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `snapshot_no` | integer | NOT NULL |  |  |
| `status` | text | NOT NULL | `'PUBLISHED'::text` |  |
| `catalog_version_id` | uuid | null |  | ref cat.catalog_version the snapshot was built against (cross-context, no FK). |
| `content` | jsonb | NOT NULL |  |  |
| `content_sha256` | bytea | NOT NULL |  |  |
| `min_calculator_version` | text | NOT NULL |  | Lowest packages/domain calculator version able to evaluate this snapshot (semver); older devices must update (NFR-UPG-002). |
| `trigger_kind` | text | NOT NULL |  |  |
| `published_at` | timestamp with time zone | NOT NULL |  |  |
| `superseded_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `prc.tax_category` · RLS

[FR-PRC-003, BR-PRC-005] Tenant tax categories (e.g. STANDARD_FOOD, BEVERAGE, ZERO; SERVICE_CHARGE for charges). Every sellable product needs one to publish (cat.product.tax_category_id). Rates never sit on products: categories map to tax rules inside a tax profile.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `code` | text | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `prc.tax_profile` · RLS

[FR-PRC-003, BR-PRC-004, Q-153] A tenant tax profile (usually adopted from a platform template). Its components are effective-dated prc.tax_rule rows; branches are assigned to a profile by prc.branch_tax_profile.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `code` | text | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `template_id` | uuid | null |  |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `prc.tax_profile_template`

PLATFORM-GLOBAL: NBR-derived tax profiles maintained by the platform and copied into a tenant at onboarding. [FR-PRC-003, Q-007, Q-153, Q-112, G-TAX] Seeded: RESTAURANT_STANDARD (VAT 5%, default, pilot), HOTEL_BAR_RESTAURANT (VAT 15%, 3★+ hotel / bar restaurant), CATERING (VAT 15%); the SD component exists but is disabled in the pilot profile. Values are [Verify] at gate G-TAX and re-reviewed after each national budget.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `code` | text | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `description` | core.i18n_text | null |  |  |
| `is_default` | boolean | NOT NULL | `false` |  |
| `reviewed_on` | date | null |  | Date the rates were last reviewed against current NBR rules. |
| `source_ref` | text | null |  |  |
| `archived_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `prc.tax_profile_template_rule`

PLATFORM-GLOBAL: rules of a platform tax-profile template, keyed by tax-category code; copied to prc.tax_rule when a tenant adopts the template. [FR-PRC-003, Q-112]

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `template_id` | uuid | NOT NULL |  |  |
| `tax_category_code` | text | NOT NULL |  |  |
| `tax_type` | text | NOT NULL |  |  |
| `rate_percent` | core.percent | NOT NULL |  |  |
| `taxable_base` | text | NOT NULL | `'NET'::text` |  |
| `calc_order` | smallint | NOT NULL | `1` |  |
| `fulfillment_types` | text[] | null |  |  |
| `is_enabled` | boolean | NOT NULL | `true` |  |
| `effective_from` | date | NOT NULL |  |  |
| `effective_to` | date | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `prc.tax_rule` · RLS

[FR-PRC-003, FR-PRC-004, BR-PRC-004, BR-PRC-009, Q-112, CAND-05] One tax component (VAT or SD) of a category inside a profile, valid from effective_from (inclusive) to effective_to (exclusive), both dates in the branch time zone (AC-3: an order at 23:59 on the day before the change uses the old rate). taxable_base NET = discounted line/charge net; NET_PLUS_SD = net plus the SD amount (VAT on SD-inclusive value). Each component is stored as a separate ord.order_item_tax line. A rate change is a new row (close the old one with effective_to), never an edit of a used rate.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `tax_profile_id` | uuid | NOT NULL |  |  |
| `tax_category_id` | uuid | NOT NULL |  |  |
| `tax_type` | text | NOT NULL |  |  |
| `rate_percent` | core.percent | NOT NULL |  | Rate in percent, numeric(6,3) (5% = 5.000; equals 500 basis points). FR-PRC speaks of basis points and ADR-009 of numeric(9,4); see prc.md §4. |
| `taxable_base` | text | NOT NULL | `'NET'::text` |  |
| `calc_order` | smallint | NOT NULL | `1` |  |
| `fulfillment_types` | text[] | null |  | appliesToFulfillment filter; NULL = all fulfillment types. |
| `is_enabled` | boolean | NOT NULL | `true` | Component switched off without deleting it (the SD component of the pilot profile is OFF, Q-112). |
| `effective_from` | date | NOT NULL |  |  |
| `effective_to` | date | null |  |  |
| `created_by_user_id` | uuid | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

## Schema `rpt`

### `rpt.business_day` · RLS

[FR-ORD-017, FR-CSH-008, BR-RPT-002] Projection of csh.business_day (cash.business_day.* events): maps business_day_id to branch and date for grouping, and marks CLOSED days whose figures are final (later corrections land on the correction day with a reference).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_date` | date | NOT NULL |  |  |
| `status` | text | NOT NULL |  |  |
| `opened_at` | timestamp with time zone | NOT NULL |  |  |
| `closed_at` | timestamp with time zone | null |  |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `rpt.export_job` · RLS

[FR-RPT-013, FR-AUD-001] Background export (CSV/XLSX/PDF) of a report with its parameters; notifies on completion; the file is in the object store behind a short-lived link and expires. Personal-data columns only with customers.data.export (includes_personal_data). Every export is audited (reports.export).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `requested_by_user_id` | uuid | NOT NULL |  |  |
| `report_code` | text | NOT NULL |  |  |
| `parameters` | jsonb | NOT NULL | `'{}'::jsonb` |  |
| `format` | text | NOT NULL |  |  |
| `includes_personal_data` | boolean | NOT NULL | `false` |  |
| `status` | text | NOT NULL | `'QUEUED'::text` |  |
| `object_key` | text | null |  |  |
| `row_count` | integer | null |  |  |
| `error` | text | null |  |  |
| `requested_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `started_at` | timestamp with time zone | null |  |  |
| `completed_at` | timestamp with time zone | null |  |  |
| `expires_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `rpt.metric_definition`

PLATFORM-GLOBAL: identical published definitions for every tenant, changed only through change control. [FR-RPT-014, Q-221] Versioned definition of every report figure (gross_sales, discounts, net_sales, service_charge, vat, sd, total_billed, refunds, collected, tips, voids, cancellations, order_count, guest_count, aov, revenue_day). A changed definition gets a new version with its effective date; report columns link to it.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `code` | text | NOT NULL |  |  |
| `version` | integer | NOT NULL |  |  |
| `name` | core.i18n_text | NOT NULL |  |  |
| `definition` | core.i18n_text | NOT NULL |  |  |
| `effective_from` | date | NOT NULL |  |  |
| `change_ref` | text | null |  | Change request or decision that introduced this version (e.g. CR-001 / Q-221, later G-ACCT changes). |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `rpt.modifier_sales` · RLS

[FR-RPT-003] Modifier usage per business day: count and net price deltas, snapshot names.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  |  |
| `modifier_option_id` | uuid | NOT NULL |  | ref cat modifier option (cross-context, no FK). |
| `modifier_name` | core.i18n_text | NOT NULL |  |  |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `quantity` | integer | NOT NULL | `0` |  |
| `net_sales_minor` | bigint | NOT NULL | `0` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `rpt.payment_summary` · RLS

[FR-RPT-004, FR-PAY-007, Q-221] Collections per business day, method and provider: captured, voided, collected (= captured − voided, excl. tips), refunded, still-unverified (MFS and offline card) and tips. Drill-down to individual payments goes through the PAY API.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  |  |
| `method_type` | text | NOT NULL |  |  |
| `provider` | text | NOT NULL | `''::text` | MFS/gateway provider code; empty string for methods without a provider (part of the key). |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `captured_count` | integer | NOT NULL | `0` |  |
| `captured_minor` | bigint | NOT NULL | `0` |  |
| `voided_count` | integer | NOT NULL | `0` |  |
| `voided_minor` | bigint | NOT NULL | `0` |  |
| `collected_minor` | bigint | NOT NULL | `0` |  |
| `refunded_minor` | bigint | NOT NULL | `0` |  |
| `unverified_count` | integer | NOT NULL | `0` |  |
| `unverified_minor` | bigint | NOT NULL | `0` |  |
| `tips_minor` | bigint | NOT NULL | `0` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `rpt.processed_event` · RLS

[NFR-REL-001, ADR-010, ADR-011] Inbox of events already applied to a projection: consumers are idempotent on eventId (at-least-once delivery). Inserted in the same transaction as the projection change. Purged after 30 days (longer than any redelivery window).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `projection` | text | NOT NULL |  |  |
| `event_id` | uuid | NOT NULL |  |  |
| `event_type` | text | NOT NULL |  |  |
| `processed_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `rpt.product_sales` · RLS

[FR-RPT-003, BR-RPT-001] Quantity and net sales per product, variant and channel per business day, grouped by product id with the snapshot names at sale time (latest snapshot of the day kept for display).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  |  |
| `product_id` | uuid | NOT NULL |  | ref cat product (cross-context, no FK; ids are stable, names are snapshots). |
| `variant_id` | uuid | NOT NULL |  | ref cat variant; products without variants use the product's default variant id. |
| `channel` | core.channel | NOT NULL |  |  |
| `category_id` | uuid | null |  |  |
| `product_name` | core.i18n_text | NOT NULL |  |  |
| `variant_name` | core.i18n_text | null |  |  |
| `category_name` | core.i18n_text | null |  |  |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `quantity` | integer | NOT NULL | `0` |  |
| `gross_sales_minor` | bigint | NOT NULL | `0` |  |
| `discounts_minor` | bigint | NOT NULL | `0` |  |
| `net_sales_minor` | bigint | NOT NULL | `0` |  |
| `void_quantity` | integer | NOT NULL | `0` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `rpt.projection_freshness` · RLS

[FR-RPT-011, FR-SYN-011] Freshest data per branch and projection, shown on every dashboard tile ("as of …"); offline branches show "last synced at" from branch_last_synced_at.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `projection` | text | NOT NULL |  |  |
| `last_event_occurred_at` | timestamp with time zone | null |  |  |
| `last_processed_at` | timestamp with time zone | NOT NULL |  |  |
| `branch_last_synced_at` | timestamp with time zone | null |  |  |

### `rpt.sales_summary` · RLS

[FR-RPT-001, FR-RPT-002, FR-RPT-011, FR-RPT-014, BR-RPT-001, Q-221] Sales facts per branch, business day, local hour, channel (per item source, FR-ORD-021) and fulfillment type, using the published definitions: gross (before discounts/charges/tax, incl. post-fire voids), discounts, post-fire voids, net (= gross − discounts − post-fire voids; excl. VAT, SD, charges, tips), charges, VAT, SD, rounding, total billed (= Σ invoice totals), refunds (credit notes, on the day issued), orders, guests, cancellations. Revenue falls on the business day the check is settled (invoice day), incl. carried-over checks. Daily figures = Σ over hours; reconcile with Σ Z reports and Σ invoices − credit notes (FR-RPT-001 AC-2).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  |  |
| `hour_local` | smallint | NOT NULL |  | Hour of the invoice issue time (or of the void/cancel/refund event) in the branch time zone. |
| `channel` | core.channel | NOT NULL |  |  |
| `fulfillment_type` | core.fulfillment_type | NOT NULL |  |  |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `gross_sales_minor` | bigint | NOT NULL | `0` |  |
| `discounts_minor` | bigint | NOT NULL | `0` |  |
| `post_fire_voids_minor` | bigint | NOT NULL | `0` |  |
| `net_sales_minor` | bigint | NOT NULL | `0` |  |
| `service_charge_minor` | bigint | NOT NULL | `0` |  |
| `packaging_minor` | bigint | NOT NULL | `0` |  |
| `delivery_fee_minor` | bigint | NOT NULL | `0` |  |
| `vat_minor` | bigint | NOT NULL | `0` |  |
| `sd_minor` | bigint | NOT NULL | `0` |  |
| `rounding_minor` | bigint | NOT NULL | `0` |  |
| `total_billed_minor` | bigint | NOT NULL | `0` |  |
| `refunds_minor` | bigint | NOT NULL | `0` |  |
| `order_count` | integer | NOT NULL | `0` |  |
| `guest_count` | integer | NOT NULL | `0` |  |
| `cancelled_order_count` | integer | NOT NULL | `0` |  |
| `cancelled_value_minor` | bigint | NOT NULL | `0` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `rpt.self_approval_exception` · RLS

[FR-RPT-005, BR-PAY-012, BR-CSH-004, Q-104] Daily exceptions report: every approval flagged is_self_approved (OWNER or BRANCH_MANAGER approving their own action), with actor, action (permission and command), amount and reason. Fed by iam approval events.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `approval_id` | uuid | NOT NULL |  | ref iam.approval (anchor context; no FK so the projection can be rebuilt independently). |
| `branch_id` | uuid | null |  |  |
| `business_day_id` | uuid | null |  |  |
| `business_date` | date | NOT NULL |  |  |
| `permission_code` | text | NOT NULL |  |  |
| `command_type` | text | NOT NULL |  |  |
| `target_type` | text | null |  |  |
| `target_id` | uuid | null |  |  |
| `approver_user_id` | uuid | NOT NULL |  |  |
| `approver_name` | text | NOT NULL |  |  |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `amount_minor` | bigint | null |  |  |
| `reason` | text | NOT NULL |  |  |
| `occurred_at` | timestamp with time zone | NOT NULL |  |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `rpt.shift_summary` · RLS

[FR-RPT-007, FR-CSH-007, FR-RPT-004] Per-shift accountability figures (same definitions as the X/Z report) across shifts and dates: sales, refunds, collections by method, float, paid-ins/outs, drops, no-sales, expected vs counted cash, cash and card variance and who approved it. Snapshot names for cashier and approver.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `shift_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  |  |
| `register_id` | uuid | NOT NULL |  | ref csh.register (cross-context, no FK). |
| `register_code` | text | NOT NULL |  |  |
| `cashier_user_id` | uuid | NOT NULL |  |  |
| `cashier_name` | text | NOT NULL |  |  |
| `status` | text | NOT NULL |  |  |
| `opened_at` | timestamp with time zone | NOT NULL |  |  |
| `closed_at` | timestamp with time zone | null |  |  |
| `z_no` | integer | null |  |  |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `gross_sales_minor` | bigint | NOT NULL | `0` |  |
| `discounts_minor` | bigint | NOT NULL | `0` |  |
| `post_fire_voids_minor` | bigint | NOT NULL | `0` |  |
| `net_sales_minor` | bigint | NOT NULL | `0` |  |
| `service_charge_minor` | bigint | NOT NULL | `0` |  |
| `vat_minor` | bigint | NOT NULL | `0` |  |
| `refunds_minor` | bigint | NOT NULL | `0` |  |
| `cash_collected_minor` | bigint | NOT NULL | `0` |  |
| `card_collected_minor` | bigint | NOT NULL | `0` |  |
| `mfs_collected_minor` | bigint | NOT NULL | `0` |  |
| `other_collected_minor` | bigint | NOT NULL | `0` |  |
| `opening_float_minor` | bigint | NOT NULL | `0` |  |
| `paid_in_minor` | bigint | NOT NULL | `0` |  |
| `paid_out_minor` | bigint | NOT NULL | `0` |  |
| `drops_minor` | bigint | NOT NULL | `0` |  |
| `no_sale_count` | integer | NOT NULL | `0` |  |
| `expected_cash_minor` | bigint | null |  |  |
| `counted_cash_minor` | bigint | null |  |  |
| `cash_variance_minor` | bigint | null |  |  |
| `card_variance_minor` | bigint | null |  |  |
| `variance_approver_user_id` | uuid | null |  |  |
| `variance_approver_name` | text | null |  |  |
| `is_variance_self_approved` | boolean | NOT NULL | `false` |  |
| `order_count` | integer | NOT NULL | `0` |  |
| `guest_count` | integer | NOT NULL | `0` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `rpt.tax_document` · RLS

[FR-RPT-006, FR-BIL-005, FR-BIL-006, Q-221] Sales register: one row per issued invoice (Mushak 6.3) or credit note (Mushak 6.7) with number, series, date/time and amounts, listed per register series and tax period for the VAT return. No buyer personal data (only whether a buyer BIN was given).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `document_id` | uuid | NOT NULL |  |  |
| `document_type` | text | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  |  |
| `tax_period` | character(7) | NOT NULL |  |  |
| `series_prefix` | text | NOT NULL |  |  |
| `document_no` | text | NOT NULL |  |  |
| `seq` | bigint | NOT NULL |  |  |
| `issued_at` | timestamp with time zone | NOT NULL |  |  |
| `related_invoice_no` | text | null |  |  |
| `has_buyer_bin` | boolean | NOT NULL | `false` |  |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `value_excl_vat_minor` | bigint | NOT NULL |  |  |
| `vat_minor` | bigint | NOT NULL |  |  |
| `sd_minor` | bigint | NOT NULL |  |  |
| `total_incl_vat_minor` | bigint | NOT NULL |  |  |
| `is_number_conflict` | boolean | NOT NULL | `false` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `rpt.tax_summary` · RLS

[FR-RPT-006, Q-221, Q-112] VAT and SD per business day, tax period (month of the invoice/credit-note date) and tax category/rate, from invoice and credit-note tax lines. Summed by tax_period it gives the Mushak 9.1-ready monthly summary by tax profile ([Verify] at G-ACCT).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  |  |
| `tax_period` | character(7) | NOT NULL |  |  |
| `tax_component` | text | NOT NULL |  |  |
| `tax_category_code` | text | NOT NULL |  |  |
| `rate_percent` | core.percent | NOT NULL |  |  |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `taxable_base_minor` | bigint | NOT NULL | `0` |  |
| `tax_minor` | bigint | NOT NULL | `0` |  |
| `invoice_count` | integer | NOT NULL | `0` |  |
| `credit_base_minor` | bigint | NOT NULL | `0` |  |
| `credit_tax_minor` | bigint | NOT NULL | `0` |  |
| `credit_note_count` | integer | NOT NULL | `0` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `rpt.value_reduction_entry` · RLS

[FR-RPT-005, FR-AUD-003, Q-104, Q-227] One row per value-reducing action — discount, post-fire item void, comp/remake, order cancellation, check void, payment void, refund, paid-out, no-sale — with actor, approver, reason, amount, time, device and order/check link; filterable by user and reason.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `id` | uuid | NOT NULL |  | Event id that produced the row (idempotent upsert). |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  |  |
| `kind` | text | NOT NULL |  |  |
| `currency` | core.currency_code | NOT NULL | `'BDT'::bpchar` |  |
| `amount_minor` | bigint | NOT NULL | `0` |  |
| `reason_code` | text | null |  |  |
| `actor_user_id` | uuid | null |  |  |
| `actor_name` | text | null |  |  |
| `approver_user_id` | uuid | null |  |  |
| `approver_name` | text | null |  |  |
| `is_self_approved` | boolean | NOT NULL | `false` |  |
| `device_id` | uuid | null |  |  |
| `order_id` | uuid | null |  |  |
| `check_id` | uuid | null |  |  |
| `source_id` | uuid | NOT NULL |  | Id of the source record (order item, check discount, payment, refund, cash movement…), cross-context, no FK. |
| `occurred_at` | timestamp with time zone | NOT NULL |  |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

## Schema `syn`

### `syn.agent_release`

[FR-SYN-012, BR-SYN-017, NFR-UPG-002] PLATFORM-GLOBAL: signed edge-agent releases offered to all tenants' agents through staged rollout (CANARY → PILOT → STABLE, rollout_percent). The agent refuses an artifact whose signature does not verify (FR-SYN-012 AC-2). Written by the platform (app_platform); agents read it.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `version` | text | NOT NULL |  |  |
| `channel` | text | NOT NULL | `'STABLE'::text` |  |
| `artifact_sha256` | bytea | NOT NULL |  |  |
| `signature` | bytea | NOT NULL |  |  |
| `signing_key_id` | text | NOT NULL |  |  |
| `min_device_app_version` | text | null |  |  |
| `status` | text | NOT NULL | `'DRAFT'::text` |  |
| `rollout_percent` | smallint | NOT NULL | `0` |  |
| `released_at` | timestamp with time zone | null |  |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `syn.agent_update` · RLS

[FR-SYN-012, BR-SYN-017] One update attempt of a branch edge agent to a release: applied only when the upstream queue is empty and outside peak hours (scheduled_after); a failed health check rolls back and reports (FR-SYN-012 AC-3); a bad signature is REFUSED (AC-2).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `edge_agent_id` | uuid | NOT NULL |  |  |
| `agent_release_id` | uuid | NOT NULL |  |  |
| `from_version` | text | null |  |  |
| `status` | text | NOT NULL | `'PENDING'::text` |  |
| `failure_reason` | text | null |  |  |
| `scheduled_after` | timestamp with time zone | null |  |  |
| `started_at` | timestamp with time zone | null |  |  |
| `finished_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `syn.conflict_case` · RLS

[FR-SYN-008, FR-SYN-009, BR-SYN-012, BR-SYN-014, BR-SYN-019, BR-SYN-021, FR-CSH-008, Q-305, Q-404, CAND-04, CAND-17] Manager review queue entry for a discrepancy found when offline work is replayed: OPEN → RESOLVED with resolution, user and note (audited). Any OPEN case of the branch blocks business-day close (BR-SYN-019); INFO cases (e.g. AVAILABILITY_MISMATCH) may be bulk-acknowledged. PRICE_MISMATCH keeps the device snapshot price and records the pricing variance (variance_minor, device − server, CAND-04).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | null |  | Business day the case blocks (ref csh.business_day, cross-context, no FK). |
| `kind` | text | NOT NULL |  | FR-SYN-009 classes plus the offline-and-sync §7 cases: REVOKED_ACTOR (BR-SYN-021), SESSION_CONFLICT (two sessions on one table), NUMBER_COLLISION (display number reassigned, original kept as offline number), SHIFT_RECONCILIATION (provisional Z changed after sync). |
| `severity` | text | NOT NULL |  | INFO = informational, may be bulk-acknowledged (resolution ACKNOWLEDGED); REVIEW = needs a decision with a note. |
| `is_money_involved` | boolean | NOT NULL | `false` | TRUE when resolution affects money (price, payment, cash): requires SUPERVISOR or above (SoD-6) and sync.conflict.resolve. |
| `status` | text | NOT NULL | `'OPEN'::text` |  |
| `command_id` | uuid | null |  | Command that raised the case (syn.device_command_log.id). No FK: the command log is purged after 90 days, the case is kept with the business day; the facts needed for review are copied into details. |
| `device_id` | uuid | null |  |  |
| `actor_user_id` | uuid | null |  |  |
| `aggregate_type` | text | null |  |  |
| `aggregate_id` | uuid | null |  | Affected aggregate (cross-context ref, no FK), e.g. ord.order, pay.payment, csh.shift. |
| `details` | jsonb | NOT NULL | `'{}'::jsonb` | Both versions and context: {"device": {…}, "cloud": {…}, "rules_version": "…", "actor_revoked_at": "…"}. |
| `variance_minor` | bigint | null |  | PRICE_MISMATCH: device total − server recomputation in poisha (e.g. −3000 for ৳350 vs ৳380); feeds the pricing variance report. |
| `currency` | core.currency_code | null |  |  |
| `suggested_action` | text | null |  |  |
| `resolution` | text | null |  |  |
| `resolution_note` | text | null |  |  |
| `resolution_command_id` | uuid | null |  | Correcting command issued by the resolver (Idempotency-Key), if any (resolution CORRECTED / MERGED). |
| `resolved_by_user_id` | uuid | null |  |  |
| `resolved_at` | timestamp with time zone | null |  |  |
| `is_training` | boolean | NOT NULL | `false` |  |
| `version` | integer | NOT NULL | `1` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `syn.connectivity_episode` · RLS

[FR-SYN-002, FR-SYN-007, FR-SYN-011, BR-SYN-011] A period during which a device (or the agent) was not ONLINE, as reported on reconnect or by the agent: mode, start/end, and the offline deadline max_until = last cloud sync + offline.max_hours (+ extensions). Feeds the sync dashboard and the "branch in LAN_ONLY > 15 min / > 2 h" alerts. The device enforces the deadline locally; the cloud checks replayed commands against it.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `device_id` | uuid | NOT NULL |  |  |
| `mode` | text | NOT NULL |  |  |
| `started_at` | timestamp with time zone | NOT NULL |  |  |
| `ended_at` | timestamp with time zone | null |  |  |
| `last_cloud_sync_at` | timestamp with time zone | null |  |  |
| `max_until` | timestamp with time zone | NOT NULL |  |  |
| `commands_queued` | integer | NOT NULL | `0` |  |
| `reported_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `version` | integer | NOT NULL | `1` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `syn.device_command_log` · RLS

[FR-SYN-003, FR-SYN-004, FR-SYN-008, BR-SYN-004, BR-SYN-005, BR-SYN-012, BR-SYN-013, BR-SYN-020, BR-SYN-021, ADR-008] Append-only intake log of device command envelopes (sync/command-envelope.schema.json): id = commandId = Idempotency-Key (unique per tenant), per-device seq (unique, applied in order), operationId, both device time and server receive time, path (direct or relayed by the agent) and the outcome. Written once, in its final state: in the command's own transaction when applied, in a separate transaction when rejected. A duplicate envelope finds the existing row and core.idempotency_record and changes nothing (FR-SYN-008 AC-3). Kept 90 days, then purged by the retention job.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  | = commandId of the envelope (= Idempotency-Key, UUIDv7 from the device). |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `device_id` | uuid | NOT NULL |  |  |
| `user_id` | uuid | null |  |  |
| `device_user_session_id` | uuid | null |  |  |
| `seq` | bigint | NOT NULL |  | Monotonic per-device sequence (envelope seq). The cloud applies a device's commands in seq order; a gap holds later commands until the missing one arrives or the device reports it lost (syn.sync_cursor stream COMMAND_SEQ). |
| `command_type` | text | NOT NULL |  | OpenAPI operationId of the command (e.g. ord_submitOrder); the same business contract online and offline (design-conventions §4). |
| `aggregate_type` | text | null |  |  |
| `aggregate_id` | uuid | null |  |  |
| `base_version` | integer | null |  |  |
| `depends_on` | uuid[] | null |  |  |
| `connectivity_mode` | text | NOT NULL |  |  |
| `path` | text | NOT NULL |  |  |
| `relayed_by_edge_agent_id` | uuid | null |  |  |
| `agent_applied_at` | timestamp with time zone | null |  |  |
| `app_version` | text | null |  |  |
| `approval_id` | uuid | null |  |  |
| `client_created_at` | timestamp with time zone | NOT NULL |  | Device clock at creation (envelope createdAt). Authorization of replayed commands uses the actor's permissions as of this time (BR-SYN-020). |
| `received_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `business_day_id` | uuid | null |  | Business day assigned on the device/agent (ref csh.business_day, cross-context, no FK); used instead of raw timestamps for day assignment (offline-and-sync §5.2). |
| `outcome` | text | NOT NULL |  | APPLIED \| APPLIED_WITH_CONFLICT (a syn.conflict_case was raised) \| REJECTED (malformed or impossible; also raises a REJECTED_COMMAND conflict case, never dropped silently). |
| `result_code` | text | null |  |  |
| `response_status` | integer | null |  |  |
| `payload_sha256` | bytea | NOT NULL |  |  |
| `payload` | jsonb | null |  | Command payload kept for conflict review (both versions). Customer PII is masked; purged with the row after 90 days. |
| `is_actor_revoked` | boolean | NOT NULL | `false` | TRUE when the user was revoked or deactivated after client_created_at: the command is accepted as fact and flagged for review (BR-SYN-021, CAND-17). |
| `is_training` | boolean | NOT NULL | `false` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `syn.edge_agent_sync_state` · RLS

[FR-SYN-004, FR-SYN-008, FR-SYN-011, FR-SYN-012, BR-SYN-017] Sync-side state of a branch edge agent, upserted from its telemetry: upstream (LAN_ONLY) queue depth and oldest command, replay progress, applied catalog/config versions, print queue. Heartbeat time and app version are on org.device_status, not repeated here. Drives the sync dashboard and alerts (replay stuck > 30 min after reconnect, offline-and-sync §11). Agent updates are applied only with an empty upstream queue (BR-SYN-017).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `edge_agent_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `connectivity_mode` | text | NOT NULL | `'ONLINE'::text` |  |
| `upstream_queue_depth` | integer | NOT NULL | `0` |  |
| `upstream_oldest_at` | timestamp with time zone | null |  |  |
| `replay_status` | text | NOT NULL | `'IDLE'::text` | IDLE \| REPLAYING \| STUCK (oldest command not acknowledged 30 min after reconnect → alert). |
| `replay_started_at` | timestamp with time zone | null |  |  |
| `replay_completed_at` | timestamp with time zone | null |  |  |
| `last_upload_at` | timestamp with time zone | null |  |  |
| `catalog_version_applied` | bigint | null |  |  |
| `config_version_applied` | bigint | null |  |  |
| `print_queue_depth` | integer | NOT NULL | `0` |  |
| `disk_free_percent` | smallint | null |  |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `syn.invoice_counter_mirror` · RLS

[FR-SYN-006, BR-BIL-012, Q-116, R-502] Last invoice sequence of a register's invoice series as reported by the issuing POS device (DEVICE) and by the edge agent's mirror (AGENT). The cloud value is the highest issued invoice in bil. On re-pair the next number is max(cloud, agent, device) + 1 (FR-SYN-006 AC-5); if none can be recovered, issuing is blocked until a manager opens a new sub-series in bil (AC-6). Values only move forward (trigger guard). Training invoices never consume a number, so never appear here.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `invoice_series_id` | uuid | NOT NULL |  | ref bil.invoice_series (cross-context, no FK). |
| `register_id` | uuid | NOT NULL |  | ref csh.register (cross-context, no FK). |
| `reporter_kind` | text | NOT NULL |  |  |
| `reporter_device_id` | uuid | NOT NULL |  |  |
| `last_issued_seq` | bigint | NOT NULL |  |  |
| `last_issued_at` | timestamp with time zone | null |  |  |
| `reported_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `syn.number_lease` · RLS

[FR-SYN-006, FR-ORD-016, BR-SYN-009, BR-ORD-023, BR-ORD-024] Block of offline display/kitchen order numbers leased per business day to the edge agent (e.g. 5000–5999) or sub-leased by the agent to a POS device for DEVICE_ONLY (parent_lease_id). Not used while ONLINE; unused numbers are released at day close (gaps expected). When a lease is exhausted the device falls back to a device-prefixed number. Order numbers are never invoice numbers.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `business_day_id` | uuid | NOT NULL |  | Business day the lease belongs to (ref csh.business_day, cross-context, no FK). |
| `holder_device_id` | uuid | NOT NULL |  | Holder: the edge agent's device (role EDGE_AGENT) or a POS device; same branch. |
| `parent_lease_id` | uuid | null |  |  |
| `range_start` | integer | NOT NULL |  |  |
| `range_end` | integer | NOT NULL |  |  |
| `display_prefix` | text | NOT NULL | `'A'::text` | Prefix that makes the offline origin visible, e.g. A-5023 (offline-and-sync §9). |
| `status` | text | NOT NULL | `'ACTIVE'::text` |  |
| `last_used_number` | integer | null |  |  |
| `allocated_at` | timestamp with time zone | NOT NULL | `now()` |  |
| `released_at` | timestamp with time zone | null |  |  |
| `version` | integer | NOT NULL | `1` |  |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `syn.offline_extension` · RLS

[FR-SYN-007, BR-SYN-011, FR-AUD-001] Append-only record of a manager extending the maximum offline duration (sync.offline.extend), usually taken offline with the cached manager PIN and replayed later: who, for which device (NULL = whole branch), from which deadline to which, reason. Also audited. One extension adds at most 24 h.

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `id` | uuid | NOT NULL |  |  |
| `tenant_id` | uuid | NOT NULL |  |  |
| `branch_id` | uuid | NOT NULL |  |  |
| `device_id` | uuid | null |  |  |
| `connectivity_episode_id` | uuid | null |  |  |
| `extended_by_user_id` | uuid | NOT NULL |  |  |
| `approval_id` | uuid | null |  |  |
| `previous_max_until` | timestamp with time zone | NOT NULL |  |  |
| `new_max_until` | timestamp with time zone | NOT NULL |  |  |
| `reason_code` | text | NOT NULL |  |  |
| `note` | text | null |  |  |
| `command_id` | uuid | NOT NULL |  | Idempotency-Key of the extension command (unique: replays never extend twice). |
| `occurred_at` | timestamp with time zone | NOT NULL |  |  |
| `is_offline` | boolean | NOT NULL | `true` |  |
| `created_at` | timestamp with time zone | NOT NULL | `now()` |  |

### `syn.sync_cursor` · RLS

[FR-SYN-010, FR-SYN-011, FR-NTF-001, BR-SYN-005, BR-SYN-015] Position of one device (or edge agent) in each sync stream: the catalog version (CAT), config version (cfg.config_version), sold-out stream, staff/PIN-verifier set, open orders, notifications, and COMMAND_SEQ = highest contiguous command seq applied from the device. Cursors only move forward (BR-SYN-015, trigger guard); a device too far behind gets a full snapshot and its cursor reset with full_snapshot_at (FR-SYN-010 AC-2).

| Column | Type | Null | Default | Description |
|---|---|---|---|---|
| `tenant_id` | uuid | NOT NULL |  |  |
| `device_id` | uuid | NOT NULL |  |  |
| `stream` | text | NOT NULL |  |  |
| `applied_version` | bigint | NOT NULL | `0` |  |
| `applied_at` | timestamp with time zone | null |  |  |
| `full_snapshot_at` | timestamp with time zone | null |  |  |
| `gap_detected_at` | timestamp with time zone | null |  | COMMAND_SEQ only: set while a seq gap holds later commands (alert after 30 min). |
| `updated_at` | timestamp with time zone | NOT NULL | `now()` |  |
