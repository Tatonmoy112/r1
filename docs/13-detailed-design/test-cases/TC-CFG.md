# Test Cases — CFG (Configuration: settings, enablement, dependencies, templates, theming, localization)

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [test-cases README](README.md), [FR-CFG](../../04-requirements/functional/FR-CFG.md), [edge-cases](../../10-quality/edge-cases.md)

Execution fields for every row: Actual result: — · Status: Not run · Last run: —

### FR-CFG-001 — Hierarchical settings resolution: platform → plan → tenant → brand → branch → channel → device

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-CFG-001-01 | FR-CFG-001 AC-1 | none | The most specific level wins: branch/channel override over tenant | Unit | Decision table | `ordering.acceptance_mode` MANUAL at tenant, AUTO at branch B for QR | 1. Resolve for B/QR. 2. For C/QR. 3. For B/POS. | 1. AUTO. 2. MANUAL. 3. MANUAL | `cfg_getEffectiveConfig` | P0 | S1 | To automate (unit) | CI |
| TC-CFG-001-02 | FR-CFG-001 AC-2 | none | With no tenant-level value the platform default is returned | Unit | Positive | Key with platform default only | 1. Resolve for any context. | Platform default; source level PLATFORM | `cfg_getEffectiveConfig` | P0 | S2 | To automate (unit) | CI |
| TC-CFG-001-03 | FR-CFG-001 AC-3 | none | A value of the wrong type is rejected | Integration | Negative | Integer key `offline.max_hours` | 1. Save the string "twelve". 2. Save an unknown key. | 1. 422 `SETTING_VALUE_INVALID`. 2. 404/400 `SETTING_UNKNOWN` | `cfg_setTenantSetting` | P0 | S2 | To automate (integration) | CI |
| TC-CFG-001-04 | FR-CFG-001 AC-4 | none | Cached resolution is p95 ≤ 5 ms | Performance | Boundary | `fx-volume-pilot` · warm cache · 10,000 resolutions | 1. Resolve mixed keys and contexts. | p95 ≤ 5 ms; cache invalidated when the config version bumps | `cfg_getEffectiveConfig` `config.settings.changed` | P0 | S2 | To automate (perf) | Staging |

### FR-CFG-002 — Each setting declares which levels may override it, and higher levels can lock it

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-CFG-002-01 | FR-CFG-002 AC-1 | EC-066 | A key locked at tenant cannot be overridden at branch | Integration | Negative | `pricing.max_manual_discount_percent` locked at tenant = 10 | 1. BRANCH_MANAGER sets 20 at branch. 2. Read effective config. | 1. 422 `SETTING_LOCKED`. 2. Shows 10 with source tenant, locked | `cfg_lockSetting` `cfg_setBranchSetting` `cfg_getEffectiveConfig` | P0 | S1 | To automate (integration) | CI |
| TC-CFG-002-02 | FR-CFG-002 AC-1 | EC-066 | A branch value set before the lock is ignored after the lock | Unit | State transition | Branch value 20 exists; then tenant locks 10 | 1. Resolve for the branch. | 10 (locked source); branch value ignored and shown as overridden | `cfg_getEffectiveConfig` | P0 | S1 | To automate (unit) | CI |
| TC-CFG-002-03 | FR-CFG-002 AC-2 | none | A key not allowed at device level cannot be set for a device | Integration | Negative | Tax key with allowed levels tenant, branch | 1. Set it for a device. | 422 `LEVEL_NOT_ALLOWED` | `cfg_setBranchSetting` | P0 | S2 | To automate (integration) | CI |
| TC-CFG-002-04 | FR-CFG-002 AC-1 | none | Only `config.setting.lock` holders can lock or unlock | Security | Negative | BRANCH_MANAGER without the permission | 1. Lock a key. 2. Unlock a key. | 403 `PERMISSION_DENIED` for both | `cfg_lockSetting` `cfg_unlockSetting` | P0 | S1 | To automate (security) | CI |

### FR-CFG-003 — "Effective configuration" view that shows each value and its source level

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-CFG-003-01 | FR-CFG-003 AC-1 | EC-066 | Each setting shows value, source level, lock and last change | Integration | Positive | Branch B with an AUTO override set by a synthetic user | 1. Open effective configuration for B. | Row "AUTO (branch override, set by <user> on <date>)"; locked keys show the locking level | `cfg_getEffectiveConfig` `cfg_listSettingRevisions` | P1 | S3 | To automate (integration) | CI |
| TC-CFG-003-02 | FR-CFG-003 AC-1 | none | Support sees effective configuration only under an audited grant and read-only | Security | Negative | PLATFORM_SUPPORT with and without a read-only grant | 1. View without grant. 2. View with grant. 3. Edit with grant. | 1. 403. 2. 200 and audited. 3. 403 `SUPPORT_GRANT_READ_ONLY` | `cfg_getEffectiveConfig` `cfg_setBranchSetting` | P1 | S1 | To automate (security) | CI |

### FR-CFG-004 — Channel enablement per branch (QR mode, POS, waiter, kiosk, online, takeaway, delivery) within entitlements

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-CFG-004-01 | FR-CFG-004 AC-1 | none | Enablement is enforced per branch on every command | Integration | Positive | Tenant entitled to the WAITER channel · enabled in Branch 3 only | 1. Enable the channel for Branch 3. 2. Submit from a Branch 3 device. 3. Submit from a Branch 4 device. | 2. Accepted. 3. 403 `CHANNEL_DISABLED` | `cfg_setEnablement` `ord_submitOrder` `config.enablement.enabled` | P0 | S1 | To automate (integration) | CI |
| TC-CFG-004-02 | FR-CFG-004 AC-2 | none | Enabling a non-entitled channel is refused | Integration | Negative | Plan without KIOSK | 1. Enable KIOSK for a branch. | 403 `NOT_ENTITLED` | `cfg_setEnablement` | P0 | S1 | To automate (integration) | CI |
| TC-CFG-004-03 | FR-CFG-004 AC-3 | none | MENU_ONLY rejects guest orders server-side | Security | Negative | `channel.qr.mode`=MENU_ONLY · guest calls the order API directly | 1. Submit a guest order by API. | 403 `CHANNEL_DISABLED` (or the mode code in the contract); no order; menu still served with `canOrder`=false | `ord_submitGuestOrder` `cat_getGuestMenu` | P0 | S1 | To automate (security) | CI |
| TC-CFG-004-04 | FR-CFG-004 AC-4 | none | A disabled fulfillment type is rejected by the API | Integration | Equivalence | `fulfillment.takeaway.enabled`=false, dine-in enabled | 1. Submit a takeaway order. 2. Submit a dine-in order. | 1. `FULFILLMENT_NOT_ALLOWED`. 2. Accepted | `ord_submitOrder` | P0 | S2 | To automate (integration) | CI |

### FR-CFG-005 — Module enablement per branch within entitlements

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-CFG-005-01 | FR-CFG-005 AC-1 | none | With `module.kds` off, orders print KOTs only | Integration | Positive | Branch 2 with `module.kds` disabled, KOT printers configured | 1. Submit and fire an order. | KOT print jobs queued per station; no KDS display tickets expected; KDS endpoints return `MODULE_NOT_ENABLED` | `ord_fireItems` `kit_listPrintJobs` `kit_listTickets` | P0 | S2 | To automate (integration) | CI |
| TC-CFG-005-02 | FR-CFG-005 AC-2 | none | Enabling a non-entitled module is refused | Integration | Negative | Plan without inventory | 1. Enable `module.inventory`. | 403 `NOT_ENTITLED` | `cfg_setEnablement` | P0 | S2 | To automate (integration) | CI |

### FR-CFG-006 — Module/channel dependency validation (e.g. QR ordering requires tables and dining sessions)

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-CFG-006-01 | FR-CFG-006 AC-1 | none | QR ORDER without tables fails with the missing dependency | Integration | Negative | Branch 2 without tables | 1. Set `channel.qr.mode`=ORDER. | 422 `DEPENDENCY_MISSING` with detail "tables" | `cfg_setEnablement` `cfg_checkDependencies` | P0 | S2 | To automate (integration) | CI |
| TC-CFG-006-02 | FR-CFG-006 AC-2 | none | With all dependencies met enabling succeeds and the check is logged | Integration | Positive | Tables with QR, dine-in on, accept permission held | 1. Enable QR ORDER. | 200; `config.enablement.enabled`; dependency result logged | `cfg_setEnablement` `config.enablement.enabled` | P0 | S2 | To automate (integration) | CI |
| TC-CFG-006-03 | FR-CFG-006 AC-1 | none | Each R1 dependency rule is enforced (decision table) | Unit | Decision table | Rules: QR ORDER, KDS module, offline mode (agent paired) | 1. Evaluate each rule with the dependency missing and present. | Missing → `DEPENDENCY_MISSING: <dependency>`; present → pass | `cfg_checkDependencies` | P0 | S2 | To automate (unit) | CI |
| TC-CFG-006-04 | FR-CFG-006 AC-1 | none | Dependencies are re-validated at catalog publish | Integration | Negative | QR ORDER on; all tables archived later | 1. Publish the catalog. | Publish blocked or warned with the missing dependency | `cat_publishCatalog` | P1 | S2 | To automate (integration) | CI |

### FR-CFG-007 — Configuration changes are versioned, audited, and can be scheduled

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-CFG-007-01 | FR-CFG-007 AC-1 | none | A scheduled change resolves only from its effective time | Integration | Boundary | Change with `effectiveFrom` 2027-02-01 04:00 · controllable clock | 1. Resolve at 03:59. 2. At 04:00. | 1. Old value. 2. New value; devices receive the delta | `cfg_setTenantSetting` `cfg_getEffectiveConfig` `config.settings.changed` | P1 | S2 | To automate (integration) | CI |
| TC-CFG-007-02 | FR-CFG-007 AC-2 | none | Every change is audited with user, scope, key, old and new value | Integration | Positive | Any setting change | 1. Change `cash.shift_variance_approval_threshold`. 2. List revisions and audit. | Revision and audit entry contain all five fields | `cfg_setBranchSetting` `cfg_listSettingRevisions` `aud_listAuditEntries` | P1 | S2 | To automate (integration) | CI |
| TC-CFG-007-03 | FR-CFG-007 AC-3 | none | Rollback restores the old value as a new version and devices receive it | Integration | State transition | Versions v1 → v2 | 1. Roll back to v1. 2. Device pulls the config stream. 3. Roll back to an unknown version. | New version v3 = v1 value; delivered to devices. 3. `ROLLBACK_TARGET_INVALID` | `cfg_rollbackSetting` `syn_pullChanges` `config.settings.changed` | P1 | S2 | To automate (integration) | CI |

### FR-CFG-008 — Business-rule parameters (approval thresholds, QR auto-accept, payment timing per channel, offline limits)

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-CFG-008-01 | FR-CFG-008 AC-1 | none | Payment timing per channel is resolved and enforced (R1 channels POSTPAY) | Unit | Decision table | Seed defaults: QR, POS dine-in, POS takeaway, PHONE = POSTPAY; KIOSK PREPAY (R2 key only) | 1. Resolve `payment.timing.<channel>` for each channel. 2. Fire a POS takeaway order unpaid. | 1. Values as seeded. 2. Fires on send (Q-107); server and device resolve the same value | `cfg_getEffectiveConfig` `ord_fireItems` | P0 | S2 | To automate (unit) | CI |
| TC-CFG-008-02 | FR-CFG-008 AC-2 | none | Values outside their range are rejected | Integration | Boundary | `offline.max_hours` max 48 | 1. Save 48. 2. Save 49. 3. Save 100. | 1. Saved. 2–3. 422 `SETTING_VALUE_INVALID` | `cfg_setBranchSetting` | P0 | S2 | To automate (integration) | CI |
| TC-CFG-008-03 | FR-CFG-008 AC-2 | none | The R1 parameter set exists with its seeded defaults and allowed levels | Integration | Positive | CASUAL_DINING applied | 1. List setting definitions. | Every key of the FR-CFG-008 table (and CR-C16 keys) exists with type, default and allowed levels; [Proposed] defaults flagged for pilot confirmation | `cfg_listSettingDefinitions` | P0 | S2 | To automate (integration) | CI |

### FR-CFG-009 — Receipt, KOT and invoice templates per branch

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-CFG-009-01 | FR-CFG-009 AC-1 | EC-071 | A Bangla footer and long Bangla names print correctly | Hardware | Positive | Hardware lab · footer "ধন্যবাদ" · product with a 40-character Bangla name with conjuncts · 80 mm and 58 mm | 1. Print a receipt and a KOT on each printer. | Footer and names wrap at word boundaries; conjuncts intact (raster); prices aligned | `cfg_updateDocumentTemplate` `bil_reprintInvoice` | P0 | S2 | Manual by design | Hardware lab |
| TC-CFG-009-02 | FR-CFG-009 AC-2 | none | Mandatory legal fields on the VAT invoice cannot be disabled | Integration | Negative | VAT_INVOICE template | 1. Disable the BIN field. | 422 `TEMPLATE_FIELD_LOCKED`; template unchanged | `cfg_updateDocumentTemplate` | P0 | S1 | To automate (integration) | CI |
| TC-CFG-009-03 | FR-CFG-009 AC-1 | EC-071 | Receipt rendering wraps long Bangla text in tests | Localization | Boundary | Render test with the 40-character Bangla name at 32 and 48 columns | 1. Render the receipt. | No clipped glyphs; columns aligned; snapshot matches | `cfg_getDeviceConfig` | P1 | S3 | To automate (l10n) | CI |
| TC-CFG-009-04 | FR-CFG-009 AC-2 | none | Template kinds include CREDIT_NOTE and TEST (CR-C15) | Integration | Positive | Branch templates | 1. Create CREDIT_NOTE and TEST templates. | Created; `config.document_template.changed` emitted | `cfg_createDocumentTemplate` `config.document_template.changed` | P1 | S3 | To automate (integration) | CI |
| TC-CFG-009-05 | FR-CFG-009 | none | Template preview renders the unsaved template without writing anything | Integration | Positive | Receipt template being edited (footer changed, not saved) | 1. Preview with sample data in bn. 2. Preview a VAT invoice with the BIN field removed. 3. Read the template. | 1: image and text lines with the new footer and Bangla names. 2: 422 `TEMPLATE_FIELD_LOCKED`. 3: unchanged (nothing saved) | `cfg_previewDocumentTemplate` `cfg_listDocumentTemplates` | P1 | S3 | To automate (integration) | CI |
| TC-CFG-009-06 | FR-CFG-009 | none | A template test print prints that template on the chosen printer | Hardware | Positive | Branch with edge agent; 80 mm receipt printer; 80 mm and 58 mm templates | 1. Test print the 80 mm template. 2. Test print the 58 mm template on the same printer. | 1: TEST job printed with the template's header, footer and sample lines. 2: 422 `TEMPLATE_PAPER_MISMATCH` | `intg_testPrint` `org.printer.changed` | P1 | S3 | Manual by design | Hardware lab |

### FR-CFG-010 — Business templates (preset configuration bundles per business type)

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-CFG-010-01 | FR-CFG-010 AC-1 | none | CASUAL_DINING enables the pilot channels, service charge and standard roles | Integration | Positive | New tenant entitled to QR, WAITER, POS, KDS, TAKEAWAY | 1. Apply CASUAL_DINING. | Channels enabled; QR mode ORDER; dine-in service charge rule present (0 %, configurable); standard roles created; `config.template.applied` | `cfg_applyBusinessTemplate` `config.template.applied` | P1 | S2 | To automate (integration) | CI |
| TC-CFG-010-02 | FR-CFG-010 AC-2 | none | Non-entitled parts are skipped and reported | Integration | Negative | Tenant not entitled to KDS | 1. Apply CASUAL_DINING. | KDS part skipped and listed in the application report; nothing exceeds entitlements | `cfg_applyBusinessTemplate` | P1 | S2 | To automate (integration) | CI |
| TC-CFG-010-03 | FR-CFG-010 AC-1 | none | Existing values are kept unless "overwrite" is chosen | Integration | Decision table | Tenant value `offline.max_hours`=8 | 1. Apply without overwrite. 2. Apply with overwrite. | 1. Stays 8. 2. Template value | `cfg_applyBusinessTemplate` | P1 | S2 | To automate (integration) | CI |

### FR-CFG-011 — Tenant/brand theming (colors, logo) applied across customer and staff apps

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-CFG-011-01 | FR-CFG-011 AC-1 | none | Brand primary #C0392B is applied to QR buttons and passes contrast | E2E | Positive | Brand theme primary #C0392B | 1. Save the theme. 2. Open the QR menu. | Saved (white text ≥ 4.5:1); QR buttons use the colour; theme delivered from server config | `org_setBrandTheme` `cat_getGuestMenu` `org.brand.changed` | P1 | S3 | To automate (e2e) | Test |
| TC-CFG-011-02 | FR-CFG-011 AC-2 | none | A primary colour with insufficient contrast is rejected with a suggestion | Integration | Boundary | Colours #F5A623 (fails), #486AB8 (passes) | 1. Save each. | #F5A623 → 422 `CONTRAST_TOO_LOW` with a suggested darker tone; #486AB8 saved | `org_setBrandTheme` | P1 | S3 | To automate (integration) | CI |

### FR-CFG-013 — Localization settings: enabled languages, default language, number/date/currency format

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-CFG-013-01 | FR-CFG-013 AC-1 | none | A missing Bangla name falls back to English, never empty | Localization | Negative | Product with only an English name | 1. Show the QR menu in Bangla. | English name displayed; no empty label | `cat_getGuestMenu` | P0 | S3 | To automate (l10n) | CI |
| TC-CFG-013-02 | FR-CFG-013 AC-2 | none | BDT amounts display as ৳1,250.00 (or Bangla digits when enabled) | Unit | Equivalence | Amount 125000 minor units · digit setting Latin and Bengali | 1. Format in EN. 2. Format in BN with Bengali digits. | 1. "৳1,250.00". 2. "৳১,২৫০.০০" | `cfg_getDeviceConfig` | P0 | S3 | To automate (unit) | CI |

### FR-CFG-014 — Disabling a module or channel drains active transactions safely

| TC | Covers | EC | Objective | Level | Technique | Preconditions · data | Steps | Expected | Contract | Pri | Sev | Automation | Env |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TC-CFG-014-01 | FR-CFG-014 AC-1 | EC-023 | Disabling QR drains: new submissions fail, 3 open orders finish | E2E | State transition | `fx-open-service` · 3 open QR orders | 1. Disable QR (admin sees 3 active before confirming). 2. Guest submits a new order. 3. Fire, serve and pay the 3 orders. | 1. DRAINING; `config.enablement.draining`. 2. 403 `CHANNEL_DISABLED`. 3. All succeed | `cfg_setEnablement` `ord_submitGuestOrder` `ord_fireItems` `pay_recordPayment` `config.enablement.draining` | P0 | S1 | To automate (e2e) | Test |
| TC-CFG-014-02 | FR-CFG-014 AC-2 | EC-023 | The drain completes to DISABLED and is audited | Integration | State transition | QR DRAINING with 0 active orders | 1. Let the drain job run (or confirm). | DISABLED; `config.enablement.disabled`; audit entry | `cfg_listDrainOperations` `cfg_confirmDrain` `config.enablement.disabled` | P0 | S2 | To automate (integration) | CI |
| TC-CFG-014-03 | FR-CFG-014 AC-2 | none | Cancelling a drain restores the channel; confirming an inactive drain fails | Integration | Negative | QR DRAINING | 1. Cancel the drain. 2. Confirm the same drain. | 1. Enabled again. 2. 409 `DRAIN_NOT_ACTIVE` | `cfg_cancelDrain` `cfg_confirmDrain` | P1 | S3 | To automate (integration) | CI |
